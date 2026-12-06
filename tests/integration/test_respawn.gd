extends TestCase
## 다 쓰러진 무리가 다시 생기는 규칙(사장님 결정: 리스폰은 느리게).
## - 시간은 EncounterGroup.RESPAWN_SECONDS 한 곳: 일반 10분, 강화·정예 15분, 희귀 30분(무리에서 가장 높은 등급).
## - 플레이어가 가까이 있거나 그 자리를 바라보고 있으면(벽·지형에 가리지 않으면) 눈앞에서 다시 생기지 않는다.
## - 다 쓰러진 기록은 지역을 떠났다 와도, 저장을 불러와도 이어진다. 휴식하면 모두 다시 생긴다(예전 규칙 그대로).
## - 낮·밤이 바뀌어도 쓰러뜨린 무리는 곧바로 다시 생기지 않는다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_respawn"

var game: Game
var world: TestWorld
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_respawn.cfg")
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
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_respawn.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(doc := {}) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(6)


func _defeated_doc() -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "모래"
	GameState.record_boss(&"mire_maw", "seen")
	GameState.record_boss(&"mire_maw", "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(RegionDB.SEDIA),
		"state": GameState.to_dict(), "player": {}, "checkpoint": "Supply_sedia_gate", "time": 10.0}}
	GameState.reset_session()
	return doc


func _kill_all(g: EncounterGroup) -> void:
	for e in g.members:
		if is_instance_valid(e) and e.is_alive():
			e._apply_damage(e.hp + 10.0, null, Hurtbox.Zone.NORMAL)


func _place(p: Player, at: Vector3, yaw: float) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.yaw = yaw
	p.pitch = 0.0
	p.reset_physics_interpolation()


func _hold(p: Player, frames: int) -> void:
	for i in frames:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp


func test_respawn_time_comes_from_one_table_by_tier() -> void:
	var cases := [
		[[[&"desert_goblin", 3]], 600.0, "일반 10분"],
		[[[&"chest_mimic", 1]], 900.0, "강화 15분"],
		[[[&"stone_guardian", 1]], 900.0, "정예 15분"],
		[[[&"mummy_priest", 1], [&"bandage_mummy", 2]], 1800.0, "희귀가 섞이면 30분"],
		[[[&"bandage_mummy", 2], [&"gloom_owl", 1, "night"]], 600.0, "밤 구성도 센다"],
	]
	for c: Array in cases:
		var g := EncounterGroup.new()
		g.mix = c[0]
		assert_near(g.respawn_seconds(), float(c[1]), 0.01, String(c[2]))
		g.free()
	assert_ge(float(EncounterGroup.RESPAWN_SECONDS[EnemyData.ThreatTier.NORMAL]), 540.0, "일반은 약 10분")
	assert_ge(float(EncounterGroup.RESPAWN_SECONDS[EnemyData.ThreatTier.RARE]), 1700.0, "희귀는 약 30분")


func test_wiped_group_waits_and_never_pops_up_in_view() -> void:
	world = TestWorld.create(runner, 400.0)
	var p := world.spawn_player(Vector3(0, 0, 0), 0.0)
	var g := EncounterGroup.new()
	g.mix = [[&"desert_goblin", 2]]
	g.position = Vector3(0, 0, -120)
	g.drop_height = 1.5
	world.root.add_child(g)
	await _hold(p, 4)
	assert_eq(g.alive_count(), 2)
	_kill_all(g)
	await _hold(p, 2)
	var t0 := GameState.play_time
	g.update_wiped(t0)
	assert_true(g.is_wiped(), "다 쓰러졌다")
	assert_false(g.is_pristine(), "다 쓰러진 무리는 치웠다 다시 만들 무리가 아니다")
	assert_false(g.respawn_due(t0 + 599.0), "10분이 지나기 전에는 다시 생기지 않는다")
	assert_true(g.respawn_due(t0 + 601.0), "10분이 지나면 다시 생길 때")
	# 눈에 띄는지: 120m 앞을 바라보고 있으면 보인다 → 미룬다.
	assert_true(g.seen_by(p, 90.0), "바라보는 쪽 120m(가리는 것 없음)는 보인다")
	# 등을 돌리면 보이지 않는다.
	p.yaw = PI
	assert_false(g.seen_by(p, 90.0), "등 뒤는 보이지 않는다")
	# 벽에 가리면 보이지 않는다.
	p.yaw = 0.0
	world.add_box(Vector3(0, 2.0, -40), Vector3(20, 4.0, 1.0))
	await _hold(p, 2)
	assert_false(g.seen_by(p, 90.0), "벽 너머는 보이지 않는다")
	# 가까우면 어느 쪽을 보든 미룬다.
	_place(p, Vector3(0, 0, -70), PI)
	await _hold(p, 2)
	assert_true(g.seen_by(p, 90.0), "가까우면 다시 생기지 않는다")
	g.reset()
	await _hold(p, 2)
	assert_false(g.is_wiped(), "다시 생겼다")
	assert_eq(g.alive_count(), 2)


## 대피라미드 미로: 다 쓰러뜨린 무리는 지역을 떠났다 와도, 저장을 불러와도 그대로 비어 있다가 시간이 지나야 다시 생긴다.
func test_pyramid_cleared_group_stays_cleared_across_region_change_and_load() -> void:
	await _start(_defeated_doc())
	game.change_region(RegionDB.PYRAMID)
	await wait_physics_frames(10)
	var g := game.pyramid.get_node("Enc_2_8") as EncounterGroup
	assert_not_null(g, "미로의 사막 고블린 무리")
	assert_gt(float(g.alive_count()), 0.0)
	var key := g.memory_key
	assert_ne(key, "", "기록 이름")
	_kill_all(g)
	await _hold(game.player, 80)
	assert_true(g.is_wiped(), "다 쓰러진 것을 적어 둔다")
	assert_ge(GameState.wiped_time(key), 0.0, "기록이 남는다")
	# 사막으로 나갔다가 다시 들어와도 비어 있다(예전에는 들어올 때마다 모두 다시 생겼다).
	game.change_region(RegionDB.SEDIA)
	await wait_physics_frames(6)
	game.change_region(RegionDB.PYRAMID)
	await wait_physics_frames(10)
	var g2 := game.pyramid.get_node("Enc_2_8") as EncounterGroup
	assert_true(g2.is_wiped(), "다시 들어와도 다 쓰러진 채")
	assert_eq(g2.alive_count(), 0, "다시 생기지 않았다")
	# 저장을 불러와도 그대로
	var doc := {"version": SaveSystem.VERSION, "game": game.collect_save()}
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc)
	await wait_physics_frames(10)
	var g3 := game.pyramid.get_node("Enc_2_8") as EncounterGroup
	assert_true(g3.is_wiped(), "불러와도 다 쓰러진 채")
	assert_eq(g3.alive_count(), 0)
	# 시간이 지나도 플레이어가 가까이 있으면 미룬다.
	var spot := g3.global_position
	_place(game.player, spot + Vector3(1.0, 0.2, 1.0), 0.0)
	GameState.play_time += 700.0
	await _hold(game.player, 80)
	assert_eq(g3.alive_count(), 0, "눈앞에서 다시 생기지 않는다")
	# 멀리(입구 큰방) 가서 등을 돌리면 다시 생긴다.
	var hall := game.pyramid.gate_supply.respawn_transform().origin
	_place(game.player, hall + Vector3.UP * 0.2, PI)
	await _hold(game.player, 80)
	assert_gt(float(g3.alive_count()), 0.0, "시간이 지나고 보지 않을 때 다시 생긴다")
	assert_false(g3.is_wiped())
	assert_lt(GameState.wiped_time(key), 0.0, "기록이 지워진다")
	# 휴식하면 모두 다시 생긴다(예전 규칙): 다른 지역의 기록도 지운다.
	_kill_all(g3)
	GameState.remember_wiped("sedia:Encounters/Enc_test_0", GameState.play_time)
	await _hold(game.player, 80)
	assert_true(g3.is_wiped())
	game.world.reset_all_encounters()
	await _hold(game.player, 3)
	assert_gt(float(g3.alive_count()), 0.0, "휴식하면 다시 생긴다")
	assert_true(GameState.wiped_groups.is_empty(), "다른 지역의 기록도 지운다")


## 세디아 야외 무리(가까이 오면 생기는 무리): 다 쓰러뜨리면 낮·밤이 바뀌어도, 멀어졌다 돌아와도 곧바로 다시 생기지 않는다.
func test_desert_cleared_group_ignores_day_night_and_distance() -> void:
	await _start(_defeated_doc())
	await wait_physics_frames(20)
	var enc: RegionEncounters = game.desert.encounters_node
	var p := game.player
	var g: EncounterGroup = null
	var best := INF
	for c in enc.groups:
		if c.spawned and c.alive_count() > 0:
			var d := c.global_position.distance_to(p.global_position)
			if d < best:
				best = d
				g = c
	assert_not_null(g, "가까운 야외 무리")
	_kill_all(g)
	await _hold(p, 50)
	assert_true(g.is_wiped(), "다 쓰러졌다")
	# 낮·밤이 바뀌어 새 구성으로 바꾸려 해도 쓰러뜨린 무리는 그대로 둔다.
	enc._stale[g] = true
	await _hold(p, 50)
	assert_eq(g.alive_count(), 0, "낮·밤이 바뀌어도 곧바로 다시 생기지 않는다")
	assert_true(g.is_wiped())
	# 멀리 갔다 돌아와도(치웠다 다시 만들지 않는다)
	var home := p.global_position
	# 지도 가운데 쪽으로 멀어진다(가장자리 밖으로 나가지 않게).
	var inward := Vector3(-g.global_position.x, 0.0, -g.global_position.z)
	inward = inward.normalized() if inward.length_squared() > 1.0 else Vector3.RIGHT
	var far := g.global_position + inward * 300.0
	_place(p, game.desert.ground_point(Vector2(far.x, far.z)) + Vector3.UP * 0.5, 0.0)
	await _hold(p, 50)
	_place(p, home + Vector3.UP * 0.3, 0.0)
	await _hold(p, 50)
	assert_eq(g.alive_count(), 0, "돌아와도 다시 생기지 않는다")
	# 10분(등급에 맞는 시간)이 지나고 멀리서 등을 돌리고 있으면 다시 생긴다.
	GameState.play_time += g.respawn_seconds() + 1.0
	var away := g.global_position + inward * 150.0
	var to_group := g.global_position - away
	_place(p, game.desert.ground_point(Vector2(away.x, away.z)) + Vector3.UP * 0.5, atan2(to_group.x, to_group.z))
	await _hold(p, 50)
	assert_false(g.is_wiped(), "시간이 지나면 다시 생긴다")
