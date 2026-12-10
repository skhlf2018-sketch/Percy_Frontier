extends TestCase
## 세비(감옥)를 진짜 조작(앞으로 걷기·웅크리기 키)으로 걸어 본다: 감방에서 정문 앞 광장 철문까지, 큰길과 환기구 돌아가는 길 둘 다.
## 걷는 도중 끼거나 막히면(몇 초 동안 한 걸음도 못 나가면) 그 자리를 알려 준다. 교도관·탐조등은 치워 걷기만 본다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_prison_walk"
const SIX: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang"]

var game: Game
var _prev_dir := ""
var stuck_at := ""


func before_each() -> void:
	Settings.load_settings("user://test_prison_walk.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	for a in [&"move_forward", &"crouch", &"sprint"]:
		Input.action_release(a)
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_prison_walk.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start() -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = preload("res://tests/integration/test_city.gd").doc_with(SIX, RegionDB.PRISON, "Supply_prison_cell")
	runner.add_child(game)
	await wait_physics_frames(4)
	# 걷기만 보게: 교도관·탐조등을 치우고, 맞아도 다치지 않게 한다.
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if is_instance_valid(n) and n is PrisonGuard:
			(n as Node).queue_free()
	for sl in game.prison.searchlights:
		sl.process_mode = Node.PROCESS_MODE_DISABLED
	game.prison.arena.process_mode = Node.PROCESS_MODE_DISABLED
	game.prison.chase.enabled = false
	game.prison.rush.enabled = false
	game.player.story_lock = true
	await wait_frames(2)


func _cc(c: Vector2i, off: Vector2 = Vector2.ZERO) -> Vector2:
	return PrisonLayout.cell_center(c) + off


## 한 지점까지 걷는다(앞으로 걷기 키만 누르고 그쪽을 본다). 끼면 false.
func _walk_to(goal: Vector2, label: String, crouch: bool = false, timeout: float = 25.0, reach: float = 0.7) -> bool:
	var p := game.player
	if crouch:
		Input.action_press(&"crouch")
	else:
		Input.action_release(&"crouch")
	Input.action_press(&"move_forward")
	var t := 0.0
	var best := INF
	var since_progress := 0.0
	var ok := false
	while t < timeout:
		var here := Vector2(p.global_position.x, p.global_position.z)
		var d := goal - here
		if d.length() <= reach:
			ok = true
			break
		p.yaw = atan2(-d.x, -d.y)
		await wait_physics_frames(1)
		t += 1.0 / 60.0
		var now := Vector2(p.global_position.x, p.global_position.z).distance_to(goal)
		if now < best - 0.05:
			best = now
			since_progress = 0.0
		else:
			since_progress += 1.0 / 60.0
			if since_progress > 2.5:
				break
	Input.action_release(&"move_forward")
	if not ok:
		var at := p.global_position
		stuck_at = "%s: 막힘 (%.1f, %.1f, 높이 %.2f) 목표 (%.1f, %.1f) 칸 %s" % [label, at.x, at.z, at.y, goal.x, goal.y,
			PrisonLayout.cell_at(Vector2(at.x, at.z))]
		print("[걷기] ", stuck_at)
	return ok


func _route(label: String, points: Array, crouch_from: int = -1, crouch_to: int = -1) -> bool:
	for i in points.size():
		var crouch := crouch_from >= 0 and i >= crouch_from and i <= crouch_to
		if not await _walk_to(points[i], "%s #%d" % [label, i], crouch):
			assert_true(false, stuck_at)
			return false
	print("[걷기] %s 끝 — 도착 (%.1f, %.1f) 칸 %s" % [label, game.player.global_position.x, game.player.global_position.z,
		PrisonLayout.cell_at(Vector2(game.player.global_position.x, game.player.global_position.z))])
	return true


func _from_cell_to_corridor() -> Array:
	var s := PrisonLayout.cell_center(PrisonLayout.START)
	# 휘어진 창살 틈(PrisonLayout.cell_gap_point)을 지나 복도로 나간다.
	var gap := PrisonLayout.cell_gap_point(PrisonLayout.START)
	return [Vector2(gap.x, s.y), Vector2(gap.x, gap.y - 0.8), _cc(Vector2i(6, 19)), _cc(Vector2i(7, 19))]


## 처음 6m 칸 기준으로 적은 자리를 지금 칸 크기에 맞춘다.
func _k(v: Vector2) -> Vector2:
	return v * PrisonLayout.SCALE


## 큰길: 감방 복도 → 식당 → (식당 북쪽 문) → 마당 → 곧은 정문 길 → 철문 앞
func test_walk_main_road_cell_to_gate() -> void:
	await _start()
	var s := PrisonLayout.cell_center(PrisonLayout.START)
	game.player.global_position = Vector3(s.x, 0.15, s.y + 1.0)
	game.player.reset_physics_interpolation()
	var pts: Array = _from_cell_to_corridor()
	pts.append_array([_cc(Vector2i(7, 18)), _cc(Vector2i(7, 17)), _cc(Vector2i(3, 17)), _cc(Vector2i(3, 16)), _cc(Vector2i(3, 15)),
		_cc(Vector2i(3, 14)), _cc(Vector2i(3, 13), Vector2(0, 1.0)), _cc(Vector2i(3, 12)), _cc(Vector2i(3, 11)),
		_cc(Vector2i(5, 11)), _cc(Vector2i(7, 11)), _cc(Vector2i(7, 9)), PrisonLayout.cell_center(PrisonLayout.GATE_FRONT)])
	assert_true(await _route("큰길", pts))


## 큰길 안에서 식당 → 작업장 옆문 → 작업장 → 마당 문으로도 마당에 닿는다(식당 북쪽 문이 막혀도 큰길이 끊기지 않는지).
func test_walk_mess_to_workshop_to_yard() -> void:
	await _start()
	game.player.global_position = Vector3(_cc(Vector2i(3, 16)).x, 0.15, _cc(Vector2i(3, 16)).y)
	game.player.reset_physics_interpolation()
	var pts: Array = [_cc(Vector2i(3, 15)), _k(Vector2(-24, 28)), _k(Vector2(-12, 28)), _k(Vector2(-9, 21)), _cc(Vector2i(6, 14)),
		_cc(Vector2i(7, 14), _k(Vector2(0, 3))), _k(Vector2(12, 21)), _k(Vector2(22, 17)), _cc(Vector2i(11, 13)), _cc(Vector2i(11, 12))] + _yard_to_gate_front()
	assert_true(await _route("식당-작업장", pts))


## 마당(문 (11, 12) 앞)에서 곧은 정문 길을 지나 철문 앞까지(마당 상자를 비켜 간다)
func _yard_to_gate_front() -> Array:
	return [_cc(Vector2i(11, 11), Vector2(-3.6, -2.2)), _cc(Vector2i(10, 11), Vector2(0, -1.0)), _cc(Vector2i(8, 11)), _cc(Vector2i(7, 11)),
		_cc(Vector2i(7, 9)), PrisonLayout.cell_center(PrisonLayout.GATE_FRONT)]


## 환기구 돌아가는 길: 감방 복도 끝 → 환기구(웅크린다) → 작업장 → 마당 문 → 마당 → 정문 길
func test_walk_vent_route_cell_to_gate() -> void:
	await _start()
	var s := PrisonLayout.cell_center(PrisonLayout.START)
	game.player.global_position = Vector3(s.x, 0.15, s.y + 1.0)
	game.player.reset_physics_interpolation()
	var pts: Array = _from_cell_to_corridor()
	var n := pts.size()
	pts.append_array([_cc(Vector2i(8, 19)), _cc(Vector2i(9, 19)), _cc(Vector2i(9, 18)), _cc(Vector2i(9, 17)), _cc(Vector2i(9, 16)),
		_cc(Vector2i(9, 15))])
	# 환기구(웅크린 채): 복도 끝(7,19) 다음부터 작업장(9,15) 직전까지
	var ok := await _route("환기구", pts, n, n + 4)
	assert_true(ok)
	if not ok:
		return
	var pts2: Array = [_k(Vector2(10.5, 24)), _k(Vector2(14, 19)), _k(Vector2(22, 17)), _cc(Vector2i(11, 13)), _cc(Vector2i(11, 12))] + _yard_to_gate_front()
	assert_true(await _route("환기구 뒤", pts2))


## 환기구는 서 있으면 못 들어간다(웅크려야).
func test_vent_needs_crouch() -> void:
	await _start()
	game.player.global_position = Vector3(_cc(Vector2i(7, 19)).x, 0.15, _cc(Vector2i(7, 19)).y)
	game.player.reset_physics_interpolation()
	await wait_physics_frames(2)
	var ok := await _walk_to(_cc(Vector2i(9, 19)), "환기구 서서", false, 6.0)
	assert_false(ok, "서서는 환기구에 못 들어간다")
	stuck_at = ""
	game.player.global_position = Vector3(_cc(Vector2i(7, 19)).x, 0.15, _cc(Vector2i(7, 19)).y)
	game.player.reset_physics_interpolation()
	await wait_physics_frames(2)
	assert_true(await _walk_to(_cc(Vector2i(9, 19)), "환기구 웅크려", true, 10.0), "웅크리면 들어간다")


## 은신처(휴식·저장) 가는 길: 환기구 → 은신처
func test_walk_to_hideout() -> void:
	await _start()
	game.player.global_position = Vector3(_cc(Vector2i(8, 19)).x, 0.15, _cc(Vector2i(8, 19)).y)
	game.player.reset_physics_interpolation()
	await wait_physics_frames(2)
	assert_true(await _route("은신처", [_cc(Vector2i(9, 19)), _cc(Vector2i(9, 18)), _cc(Vector2i(10, 18)), _cc(Vector2i(11, 18)),
		PrisonLayout.HIDEOUT_CENTER], 0, 3))


## 교도관이 다니는 길(길 찾기 지도)이 문마다 이어져 있는지: 식당 북쪽 문처럼 가구가 문을 막으면 교도관도 못 지나간다.
func test_nav_connects_every_door() -> void:
	await _start()
	var pr := game.prison
	var waited := 0
	while not pr.is_baked() and waited < 600:
		await wait_physics_frames(1)
		waited += 1
	assert_true(pr.is_baked(), "길 찾기 지도가 만들어진다")
	# 구운 지도가 길찾기 서버에 올라갈 때까지 넉넉히 기다린다(컴퓨터가 바쁘면 몇 프레임 늦는다).
	await wait_physics_frames(30)
	var map := pr.nav_region.get_navigation_map()
	var pairs := [
		["복도→식당 문", Vector2i(7, 17), Vector2i(3, 15)],
		["식당→마당 문(북쪽)", Vector2i(3, 14), Vector2i(3, 11)],
		["식당→작업장 옆문", Vector2i(5, 14), Vector2i(7, 14)],
		["작업장→마당 문", Vector2i(11, 14), Vector2i(11, 11)],
		["마당→곧은 정문 길", Vector2i(5, 11), Vector2i(7, 6)],
		["동쪽 마당→곧은 정문 길", Vector2i(9, 11), Vector2i(7, 7)],
	]
	for pair: Array in pairs:
		var a := PrisonLayout.cell_point(pair[1])
		var b := PrisonLayout.cell_point(pair[2])
		var path := NavigationServer3D.map_get_path(map, a, b, true)
		var reached := path.size() > 0 and path[path.size() - 1].distance_to(b) < 2.5
		if not reached:
			print("[길찾기] %s 끊김 (경로 %d점)" % [pair[0], path.size()])
		assert_true(reached, "%s: 교도관이 지나갈 수 있다" % pair[0])
		# 문이 막혀 있으면 멀리 돌아가는 길로 이어지므로, 곧장 가는 거리의 1.7배(+6m)를 넘으면 막힌 것으로 본다.
		var length := 0.0
		for i in range(1, path.size()):
			length += path[i].distance_to(path[i - 1])
		var limit := a.distance_to(b) * 1.7 + 6.0
		if reached and length > limit:
			print("[길찾기] %s 돌아간다 (경로 %.1fm, 곧장 %.1fm)" % [pair[0], length, a.distance_to(b)])
		assert_le(length, limit, "%s: 문이 막혀 멀리 돌아가면 안 된다" % pair[0])
