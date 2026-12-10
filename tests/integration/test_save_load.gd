extends TestCase
## 캐릭터 생성·도입부·저장·불러오기(기획서 §3.2, §20).

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves"

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_save.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	Game.next_new_game = {}
	Game.next_load = {}
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(config := {}, doc := {}) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.new_game_config = config
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)


func test_save_file_round_trip_and_backup() -> void:
	assert_eq(SaveSystem.write("1", {"state": {"x": 1}}, {"name": "가"}), OK)
	assert_eq(SaveSystem.write("1", {"state": {"x": 2}}, {"name": "나"}), OK)
	var doc := SaveSystem.read("1")
	assert_eq(int(doc.game.state.x), 2)
	assert_eq(int(doc.version), SaveSystem.VERSION)
	# 본 파일이 깨지면 백업(직전 저장)을 읽는다.
	var f := FileAccess.open(SaveSystem.path_for("1"), FileAccess.WRITE)
	f.store_string("{ 깨진 파일")
	f.close()
	doc = SaveSystem.read("1")
	assert_eq(int(doc.game.state.x), 1, "백업에서 되살린다")
	assert_eq(SaveSystem.latest_slot(), "1")


## 「봉합」·「정화」가 있던 예전 저장: 남은 개수를 예전 시장가치(봉합 175, 정화 250)로 은화로 돌려준다(한 번만).
func test_old_save_consumables_become_silver() -> void:
	await _start({"name": "서린"})
	game.intro.skip()
	await wait_seconds(IntroSequence.FADE_TIME + 0.3)
	GameState.silver = 1000
	assert_true(game.save_to("1"))
	var doc := SaveSystem.read("1")
	doc.game.player["consumables"] = {"field_suture": 2, "purge_ampoule": 1}
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start({}, doc)
	assert_eq(GameState.silver, 1000 + 2 * 175 + 250, "봉합 2·정화 1 → 은화 600")
	assert_true(game.save_to("1"))
	assert_false(SaveSystem.read("1").game.player.has("consumables"), "다시 저장하면 소모품 기록이 없어진다(돌려주기는 한 번)")


func test_new_character_plays_intro_and_blocks_input() -> void:
	await _start({"name": "하람", "origin": &"blade", "appearance": {"hair_color": 3}})
	assert_eq(GameState.progress.character_name, "하람")
	assert_eq(GameState.progress.origin, &"blade")
	assert_eq(int(GameState.appearance.hair_color), 3)
	assert_true(game.is_intro_playing(), "도입부가 나온다")
	assert_false(game.player.input_enabled, "도입부 중에는 조작하지 않는다")
	assert_ne(game.save_block_reason(), "", "도입부 중에는 저장하지 않는다")
	game.intro.skip()
	await wait_seconds(IntroSequence.FADE_TIME + 0.3)
	assert_false(game.is_intro_playing())
	assert_true(game.player.input_enabled)


func test_save_and_load_restores_progress_and_place() -> void:
	await _start({"name": "서린", "origin": &"marksman", "appearance": {}})
	game.intro.skip()
	await wait_seconds(IntroSequence.FADE_TIME + 0.3)
	# 레벨마다 능력 포인트 1이라 Lv 3까지 올려 두 포인트를 나눈다(장소 발견 경험치로 더 오를 수 있으니 저장할 때의 레벨과 비교한다).
	GameState.grant_xp(PlayerProgress.total_xp_to(3) + 7, "시험")
	assert_true(GameState.progress.allocate(PlayerProgress.Stat.DEX, 2), "포인트 둘을 나눈다")
	GameState.complete_all_analysis()
	var target := game.field.terrain.point_at(FieldLayout.CAMP + Vector2(5, 5))
	game.player.global_position = target + Vector3.UP * 0.2
	game.player.reset_physics_interpolation()
	game.field.day_night.advance_to(21.5)
	game.player.ammo.counts[&"rifle"] = 42
	await wait_physics_frames(10)
	var camp := game.field.supply_point_by_name("Supply_camp")
	game.rest_at(game.player, camp)
	await wait_frames(2)
	assert_true(SaveSystem.exists(SaveSystem.AUTO), "휴식하면 자동 저장된다")
	game.player.ammo.counts[&"rifle"] = 42
	GameState.debug_set_skill_stage(&"frost_pulse", 2)
	GameState.debug_set_skill_stage(GameState.HEAL_SKILL, 1)
	assert_true(game.save_to("2"), "수동 저장")
	var saved_pos := game.player.global_position
	var saved_level := GameState.progress.level
	assert_ge(saved_level, 3)
	var doc := SaveSystem.read("2")
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start({}, doc)
	await wait_physics_frames(20)
	assert_eq(GameState.progress.character_name, "서린")
	assert_eq(GameState.progress.level, saved_level)
	assert_eq(GameState.progress.stat(PlayerProgress.Stat.DEX), PlayerProgress.BASE_STAT + 2 + 2)
	assert_true(GameState.is_skill_unlocked(&"ambush_leap"), "해금한 스킬이 남는다")
	assert_near(game.player.global_position.distance_to(saved_pos), 0.0, 0.6, "저장한 곳에서 다시 시작한다")
	assert_near(game.field.day_night.hour, 21.5, 0.2, "시각도 이어진다")
	assert_eq(game.player.ammo.get_count(&"rifle"), 42)
	assert_eq(GameState.skill_stage(&"frost_pulse"), 2, "스킬 진화 단계가 남는다")
	assert_eq(GameState.skill_stage(GameState.HEAL_SKILL), 1)
	assert_eq(GameState.skill_stage(&"parry"), 0)
	assert_false(doc.game.player.has("consumables"), "소모품은 더 저장하지 않는다")
	assert_eq(String(game.checkpoint_point.name), "Supply_camp", "마지막 거점이 부활 지점이다")
	assert_false(game.is_intro_playing(), "불러오면 도입부가 없다")


## 지역 레벨을 넓히기 전(최고 Lv 30, 레벨마다 포인트 3)의 저장 파일도 깨지지 않고 열린다:
## 레벨은 지역 보스 레벨끼리 맞춰 옮기고(예전 Lv 12 → 30), 플레이어 HP는 옮긴 레벨의 최대 HP로 찬다.
func test_legacy_level_save_file_opens() -> void:
	await _start({"name": "예전", "origin": &"survivor", "appearance": {}})
	game.intro.skip()
	await wait_seconds(IntroSequence.FADE_TIME + 0.3)
	assert_true(game.save_to("3"), "수동 저장")
	var doc := SaveSystem.read("3")
	# 예전 판의 저장처럼 고친다: 곡선 판(curve)이 없고, 예전 Lv 12에 포인트 33(나눈 것 30 + 남은 3)
	var pr: Dictionary = doc.game.state.progress
	pr.erase("curve")
	pr.level = 12
	pr.xp = 0
	pr.total_xp = 9316
	pr.unspent = 3
	pr.allocated = [20, 10, 0, 0, 0, 0, 0]
	doc.summary.level = 12
	var f := FileAccess.open(SaveSystem.path_for("3"), FileAccess.WRITE)
	f.store_string(JSON.stringify(doc))
	f.close()
	doc = SaveSystem.read("3")
	assert_true(SaveSystem.describe(doc).contains("Lv 30"), "목록에도 옮긴 레벨: %s" % SaveSystem.describe(doc))
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start({}, doc)
	await wait_physics_frames(20)
	assert_eq(GameState.progress.character_name, "예전")
	assert_eq(GameState.progress.level, 30, "예전 Lv 12 → Lv 30")
	assert_eq(GameState.progress.allocated, [20, 10, 0, 0, 0, 0, 0], "나눈 능력치는 그대로")
	assert_eq(GameState.progress.unspent_points, 29 * PlayerProgress.POINTS_PER_LEVEL - 30, "Lv 30까지 얻었을 포인트 − 나눈 30")
	var want_hp := PlayerProgress.BASE_HP + 29 * PlayerProgress.HP_PER_LEVEL + (2 + 20) * 4.0
	assert_near(GameState.progress.max_hp(), want_hp, 0.01)
	assert_near(game.player.stats.max_hp, want_hp, 0.01, "플레이어 최대 HP")
	assert_true(game.player.alive)
	assert_true(game.save_to("3"), "다시 저장")
	assert_eq(int(SaveSystem.progress_of(SaveSystem.read("3")).curve), PlayerProgress.CURVE_VERSION, "다시 저장하면 지금 곡선")


func test_cannot_save_in_combat_or_training() -> void:
	await _start()
	game.player.mark_combat()
	assert_eq(game.save_block_reason(), "전투 중에는 저장할 수 없습니다.")
	assert_false(game.save_to("1"))
	game.queue_free()
	await wait_frames(2)
	game = GAME.instantiate()
	game.mode = Game.Mode.TRAINING
	runner.add_child(game)
	await wait_physics_frames(3)
	assert_ne(game.save_block_reason(), "")


func test_pause_menu_shows_save_state() -> void:
	await _start()
	game.open_pause()
	await wait_frames(2)
	assert_true(game.menus.pause_menu._save_button.visible)
	assert_false(game.menus.pause_menu._save_button.disabled)
	game.menus.pause_menu.save_requested.emit()
	await wait_frames(2)
	assert_true(game.menus.save_menu.visible)
	game.menus.save_menu.save_requested.emit("3")
	await wait_frames(1)
	assert_true(SaveSystem.exists("3"))
	game.menus.close_all()


func test_character_creation_builds_config() -> void:
	var cc := CharacterCreation.new()
	runner.add_child(cc)
	await wait_frames(2)
	cc._name_edit.text = "  리온 "
	cc._step("hair_style", HumanoidModel.HAIR_STYLES.size(), 1)
	cc.origin = &"survivor"
	var cfg := cc.config()
	assert_eq(cfg.name, "리온")
	assert_eq(cfg.origin, &"survivor")
	assert_eq(int(cfg.appearance.hair_style), 1)
	cc._name_edit.text = "   "
	cc._refresh()
	assert_true(cc._start_button.disabled, "이름이 없으면 시작할 수 없다")
	cc.queue_free()
