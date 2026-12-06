extends TestCase
## (임시 점검, 커밋하지 않음) 정글투숭이 짝 규칙(리스폰·저장·짝 죽은 뒤)과 리스폰 시간

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_qa7d"

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_qa7d.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	Input.action_release(&"move_forward")
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_qa7d.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _doc() -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "초록"
	for b in [&"mire_maw", &"sphinx"]:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(RegionDB.JUNGLE), "state": GameState.to_dict(),
		"player": {}, "checkpoint": "Supply_jungle_gate", "time": 10.0}}
	GameState.reset_session()
	return doc


func _start(doc: Dictionary) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(8)


func _place_near(p: Player, at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func _monkey_groups() -> Array[EncounterGroup]:
	var out: Array[EncounterGroup] = []
	for g in game.jungle.encounters_node.groups:
		if g.mix.size() > 0 and (g.mix[0] as Array)[0] == &"jungle_monkey":
			out.append(g)
	return out


func _nearest_group(p: Player) -> EncounterGroup:
	var best: EncounterGroup = null
	var bd := 1e9
	for g in _monkey_groups():
		var d := g.global_position.distance_to(p.global_position)
		if d < bd:
			bd = d
			best = g
	return best


func _describe(g: EncounterGroup) -> String:
	var parts: Array[String] = []
	for m in g.members:
		if is_instance_valid(m):
			var mk := m as JungleMonkey
			parts.append("%s(alive=%s partner=%s enraged=%s)" % [m.name, m.is_alive(), "yes" if mk.has_partner() else "no", mk.enraged])
	return "spawned=%s wiped_at=%.1f members=[%s]" % [g.spawned, g.wiped_at, ", ".join(parts)]


func _pair_ok(g: EncounterGroup) -> bool:
	var alive: Array[JungleMonkey] = []
	for m in g.members:
		if is_instance_valid(m) and m.is_alive():
			alive.append(m as JungleMonkey)
	if alive.size() != 2:
		return false
	return alive[0].partner == alive[1] and alive[1].partner == alive[0]


func _kill(m: Enemy, p: Player) -> void:
	m.receive_hit(DamageInfo.create(m.hp * 5.0, DamageInfo.Kind.GUN, p), null)


func test_monkey_pair_lifecycle() -> void:
	await _start(_doc())
	var j := game.jungle
	var p := game.player
	var enc := j.encounters_node
	# 가장 가까운 한 쌍 무리 옆으로 간다.
	var g := _nearest_group(p)
	assert_not_null(g)
	var gp := g.global_position
	_place_near(p, gp + Vector3(25, 3, 25))
	enc.fill_now()
	await wait_physics_frames(10)
	enc.fill_now()
	await wait_physics_frames(10)
	print("QA 1 group at %s  %s" % [gp, _describe(g)])
	assert_true(g.spawned)
	assert_true(_pair_ok(g), "처음: 둘이 서로 짝")
	var a := g.members[0] as JungleMonkey
	var b := g.members[1] as JungleMonkey
	print("QA 1b distance between pair=%.2f" % a.global_position.distance_to(b.global_position))
	# 하나를 쓰러뜨린다
	_kill(a, p)
	await wait_physics_frames(5)
	print("QA 2 after one killed: %s" % _describe(g))
	assert_true(b.enraged, "짝이 죽으면 분노")
	assert_false(b.has_partner())
	# 둘 다 쓰러뜨리고 전멸 기록
	_kill(b, p)
	await wait_seconds(1.2)
	print("QA 3 both dead: %s key=%s wiped_time=%.1f play_time=%.1f respawn_s=%.0f" % [_describe(g), g.memory_key, GameState.wiped_time(g.memory_key), GameState.play_time, g.respawn_seconds()])
	assert_true(g.is_wiped(), "전멸 기록")
	assert_eq(g.respawn_seconds(), 600.0, "일반 몬스터는 10분")
	# 5분 지남: 아직 안 나온다(플레이어 멀리, 안 보는 곳)
	_place_near(p, gp + Vector3(0, 3, 150))
	p.yaw = PI  # 반대쪽
	GameState.play_time += 300.0
	await wait_seconds(1.5)
	print("QA 4 +300s far: %s" % _describe(g))
	assert_true(g.is_wiped(), "5분 뒤에도 아직 비어 있다")
	# 601초: 다시 생긴다
	GameState.play_time += 310.0
	await wait_seconds(1.5)
	print("QA 5 +610s far: %s" % _describe(g))
	assert_true(g.spawned and g.alive_count() == 2, "10분 뒤 두 마리로 다시 생긴다")
	assert_true(_pair_ok(g), "다시 생긴 둘도 서로 짝")
	# 한 마리만 쓰러뜨리고 저장 → 불러오기
	var a2 := g.members[0] as JungleMonkey
	_place_near(p, gp + Vector3(25, 3, 25))
	await wait_physics_frames(5)
	_kill(a2, p)
	await wait_physics_frames(5)
	var key := g.memory_key
	var doc := {"version": SaveSystem.VERSION, "game": game.collect_save()}
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc)
	var g2: EncounterGroup = null
	for gg in game.jungle.encounters_node.groups:
		if gg.memory_key == key:
			g2 = gg
	_place_near(game.player, g2.global_position + Vector3(25, 3, 25))
	game.jungle.encounters_node.fill_now()
	await wait_physics_frames(15)
	game.jungle.encounters_node.fill_now()
	await wait_physics_frames(10)
	print("QA 6 after load (one was dead): %s" % _describe(g2))
	assert_true(g2.spawned and _pair_ok(g2), "한 마리 죽이고 불러오면: 다시 온전한 한 쌍")
	# 둘 다 쓰러뜨리고 저장 → 불러오기 → 시간이 흐르면 한 쌍으로
	_kill(g2.members[0], game.player)
	_kill(g2.members[1], game.player)
	await wait_seconds(1.2)
	assert_true(g2.is_wiped())
	var doc2 := {"version": SaveSystem.VERSION, "game": game.collect_save()}
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc2)
	var g3: EncounterGroup = null
	for gg in game.jungle.encounters_node.groups:
		if gg.memory_key == key:
			g3 = gg
	_place_near(game.player, g3.global_position + Vector3(0, 3, 150))
	game.jungle.encounters_node.fill_now()
	await wait_seconds(1.0)
	print("QA 7 after load (wiped): %s play_time=%.1f" % [_describe(g3), GameState.play_time])
	assert_true(g3.is_wiped(), "불러와도 전멸 상태 유지")
	GameState.play_time += 700.0
	game.player.yaw = PI
	await wait_seconds(1.5)
	print("QA 8 after load + time: %s" % _describe(g3))
	assert_true(g3.spawned and _pair_ok(g3), "시간이 지나면 한 쌍으로")
	# 멀리 갔다 오기(치웠다 다시 만들기)
	_place_near(game.player, g3.global_position + Vector3(500, 3, 0))
	await wait_seconds(1.5)
	print("QA 9 far away: %s" % _describe(g3))
	_place_near(game.player, g3.global_position + Vector3(25, 3, 25))
	game.jungle.encounters_node.fill_now()
	await wait_seconds(1.5)
	print("QA 10 back: %s" % _describe(g3))
	assert_true(g3.spawned and _pair_ok(g3), "멀리 갔다 와도 한 쌍")
