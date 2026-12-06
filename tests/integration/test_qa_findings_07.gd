extends TestCase
## 주임 점검(0.7.0 묶음, 합친 뒤 실제 플레이)에서 찾은 고장을 못 박아 둔 테스트. 고쳐지기 전에는 실패한다.
## - 보물상자 미믹: 깨어난 뒤·맞은 뒤에도 체력바가 보인다(사장님 결정: 이름표·체력바를 아예 보여 주지 않는다)
## - 밀림: 나무 위에서 쓰러진 새의 전리품(무기·은화·재료)이 나무 밑동 충돌체(6m) 윗면에 놓여 공중에 뜬다
## - 밀림 보스 첫 처치 알림이 은화를 새 화폐 표기(Money.text) 없이 "은화 3500"으로 적는다

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_qa07"

var game: Game
var world: TestWorld
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_qa07.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	world = null
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		n.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_qa07.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


## 스핑크스까지 쓰러뜨린 캐릭터의 저장(밀림 관문에서 시작)
func _jungle_doc() -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "초록"
	for b in [&"mire_maw", &"sphinx"]:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(RegionDB.JUNGLE),
		"state": GameState.to_dict(), "player": {}, "checkpoint": "Supply_jungle_gate", "time": 10.0}}
	GameState.reset_session()
	return doc


func _start_jungle() -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = _jungle_doc()
	runner.add_child(game)
	await wait_physics_frames(6)


# --- 미믹 ---

func test_awake_mimic_never_shows_a_health_bar() -> void:
	# CLAUDE.md(사장님 결정): 미믹은 이름표·체력바를 아예 보여 주지 않는다(진짜 상자처럼). 깨어난 뒤에도,
	# 맞은 뒤에도, 쫓아오는 동안에도 마찬가지다. 지금은 깨어나면 shows_overhead_health()가 true라
	# EnemyOverlay가 맞은 뒤·쫓는 동안 머리 위에 빨간 체력바를 그린다(스크린샷으로 확인).
	# 고칠 때: ChestMimic.shows_overhead_health()를 false로 하고, test_combat_fixes의
	# test_mimic_shows_nothing_on_hud_until_it_wakes_then_only_health(깨어나면 체력바)도 새 결정에 맞게 고친다.
	GameState.reset_session()
	world = TestWorld.create(runner, 120.0)
	var p := world.spawn_player(Vector3(0, 0, 10))
	var m := world.spawn_species(&"chest_mimic", Vector3(0, 0, 0), 0.0) as ChestMimic
	world.bake()
	await wait_physics_frames(6)
	assert_false(m.shows_overhead_health(), "상자인 척하는 동안 체력바 없음")
	m.wake(p)
	await wait_physics_frames(3)
	assert_false(m.shows_name_tag(), "깨어난 뒤 이름표 없음")
	assert_false(m.shows_overhead_health(), "깨어난 뒤에도 체력바 없음")
	m.receive_hit(DamageInfo.create(10.0, DamageInfo.Kind.GUN, p), null)
	await wait_physics_frames(3)
	assert_lt(m.health_ratio(), 1.0, "맞았다")
	assert_true(m.recently_damaged(), "맞은 직후(체력바가 뜨는 조건)")
	assert_false(m.shows_overhead_health(), "맞은 뒤에도 체력바 없음")
	assert_true(m.is_engaged(), "쫓아오는 중(체력바가 뜨는 조건)")


# --- 밀림에서 공중에서 쓰러진 새 ---

func test_bird_killed_above_a_jungle_tree_drops_loot_on_the_ground() -> void:
	# 밀림 나무 밑동의 충돌체(원기둥, 높이 JungleScatter.TRUNK_HEIGHT = 6m)가 WORLD 층이라, 나무 바로 위에서 쓰러진 새의
	# 전리품이 그 윗면(땅 위 약 5.8m)에 놓여 공중에 뜬다(Pickup.ground_below가 첫 충돌면을 땅으로 본다).
	# 새 자신도 그 윗면 위로 날아(Enemy._fly) 약 10~12m 높이에서 쓰러진다. 사막·퍼시 외곽권·맨땅 위에서는 땅에 놓인다.
	await _start_jungle()
	var j := game.jungle
	var p := game.player
	await wait_physics_frames(20)
	var rect := Rect2(JungleLayout.GATE - Vector2(70, 70), Vector2(140, 140))
	var trunk := Vector4.ZERO
	for o in j.scatter.obstacles_in(rect):
		if (o as Vector4).w < 1.0 and (o as Vector4).w > 0.2:
			trunk = o
			break
	assert_gt(trunk.w, 0.0, "관문 둘레에 나무가 있다")
	var gy := j.ground_point(Vector2(trunk.x, trunk.z)).y
	var bird := EnemyBody.create(&"great_beak")
	j.add_child(bird)
	bird.global_position = Vector3(trunk.x, gy + 6.0, trunk.z)
	bird.home_position = bird.global_position
	await wait_physics_frames(40)
	var air := bird.global_position
	var weapon := bird._drop_weapon(WeaponItem.create(&"hand_axe"), air)
	bird.receive_hit(DamageInfo.create(bird.hp * 5.0, DamageInfo.Kind.GUN, p), null)
	await wait_seconds(2.5)
	assert_not_null(weapon)
	var wy := weapon.global_position.y - j.ground_point(Vector2(weapon.global_position.x, weapon.global_position.z)).y
	assert_lt(wy, 1.0, "무기가 땅에 놓인다(땅 위 %.2fm, 새는 땅 위 %.1fm에서 쓰러졌다)" % [wy, air.y - gy])
	var worst := 0.0
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		var pk := n as Node3D
		if Vector2(pk.global_position.x, pk.global_position.z).distance_to(Vector2(air.x, air.z)) < 3.5:
			worst = maxf(worst, pk.global_position.y - j.ground_point(Vector2(pk.global_position.x, pk.global_position.z)).y)
	assert_lt(worst, 1.0, "은화·재료도 땅에 놓인다(땅 위 %.2fm)" % worst)


# --- 밀림 보스 첫 처치 알림의 화폐 표기 ---

func test_jungle_boss_first_kill_announcement_uses_currency_text() -> void:
	# 늪턱 구렁·스핑크스는 Money.text(FIRST_KILL_SILVER)로 적는데, 동물의 왕-국은 "은화 %d"로 적어 "은화 3500"이 뜬다
	# (등급·화폐 작업과 따로 만든 브랜치를 합치며 새 표기를 못 따랐다). beast_king_arena.gd _grant_first_kill의 알림 글.
	await _start_jungle()
	var arena := game.jungle.arena
	var subtitles: Array[String] = []
	GameEvents.announcement.connect(func(_title: String, subtitle: String, _kind: int) -> void: subtitles.append(subtitle))
	arena._grant_first_kill()
	await wait_frames(2)
	assert_eq(subtitles.size(), 1, "처치 알림이 한 번 뜬다")
	if not subtitles.is_empty():
		assert_true(subtitles[0].contains(Money.text(BeastKingArena.FIRST_KILL_SILVER)),
			"은화를 새 화폐 표기로 적는다(%s): %s" % [Money.text(BeastKingArena.FIRST_KILL_SILVER), subtitles[0]])
