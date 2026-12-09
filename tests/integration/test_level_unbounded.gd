extends TestCase
## 레벨 무제한 QA(주임): 실제 게임 장면에서 Lv 120 예전 저장이 불러와지고, 120을 넘어도 레벨업 보상(포인트 3·체력 +6)·HUD·상태창·저장이 멀쩡하다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_level_unbounded"
const FIVE: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko"]

var game: Game
var _prev_dir := ""
var _banners: Array[String] = []


func before_each() -> void:
	Settings.load_settings("user://test_level_unbounded.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()
	_banners.clear()
	if not GameEvents.announcement.is_connected(_on_banner):
		GameEvents.announcement.connect(_on_banner)


func after_each() -> void:
	if GameEvents.announcement.is_connected(_on_banner):
		GameEvents.announcement.disconnect(_on_banner)
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_level_unbounded.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _on_banner(title: String, subtitle: String, _kind: int) -> void:
	_banners.append("%s | %s" % [title, subtitle])


func test_old_lv120_save_loads_and_levels_past_120() -> void:
	GameState.reset_session()
	GameState.progress.character_name = "네온"
	GameState.progress.from_dict({"name": "네온", "level": 120, "xp": 0, "total_xp": PlayerProgress.total_xp_to(120),
		"unspent": 7, "allocated": [10, 0, 0, 0, 0, 0, 0], "curve": 2})
	for b in FIVE:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": "sikcity", "state": GameState.to_dict(),
		"player": {}, "checkpoint": "Supply_hut_village", "time": 10.0}}
	GameState.reset_session()
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(12)
	var pr := GameState.progress
	assert_eq(pr.level, 120, "Lv 120 저장이 그대로 불러와진다")
	assert_eq(pr.unspent_points, 7)
	assert_eq(pr.allocated[0], 10)
	var hp0 := game.player.stats.max_hp
	var pts0 := pr.unspent_points
	_banners.clear()
	GameState.grant_xp(PlayerProgress.xp_to_next(120), "시험")
	await wait_physics_frames(6)
	assert_eq(pr.level, 121, "Lv 121")
	assert_eq(pr.unspent_points - pts0, 3, "포인트 3")
	assert_near(game.player.stats.max_hp - hp0, 6.0, 0.01, "최대 HP +6")
	assert_true(game.hud._level_label.text.begins_with("Lv 121"), "HUD: %s" % game.hud._level_label.text)
	assert_true("\n".join(_banners).contains("레벨 업 · Lv 121"), "레벨 업 알림: %s" % str(_banners))
	# 아주 높은 레벨도 화면·저장이 멀쩡하다.
	pr.level = 5000
	pr.xp = 0
	GameState.grant_xp(PlayerProgress.xp_to_next(5000) * 2, "시험")
	await wait_physics_frames(6)
	assert_ge(pr.level, 5001)
	assert_true(game.hud._level_label.text.begins_with("Lv %d" % pr.level), "HUD: %s" % game.hud._level_label.text)
	game.menus.open_status(StatusWindow.TAB_STATUS)
	await wait_frames(3)
	game.menus.close_all()
	var saved := game.collect_save()
	var back := PlayerProgress.new()
	back.from_dict((saved.state as Dictionary).progress)
	assert_eq(back.level, pr.level, "저장·불러오기")
	# 지역 몬스터 경험치로도 오른다: 식시티 몬스터 하나를 쓰러뜨린 경험치가 정수 범위를 넘치지 않는다.
	var d := GameDB.enemy(&"cho_gochujang")
	assert_gt(d.xp_reward, 0)
	var lv := pr.level
	GameState.grant_xp(d.xp_reward, "시험")
	assert_ge(pr.level, lv)
