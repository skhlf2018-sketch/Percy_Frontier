extends TestCase
## 8지역 「에#$이21^티*&!」을 진짜 플레이어 몸(앞으로 걷기 키 + 시선)으로 걸어 본다(주임 QA).
## 끼거나 막히면 그 자리를 알려 준다. 몬스터·보스는 치워 걷기만 본다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_bug8_walk"
const SEVEN: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang",
	&"warden_chief"]

var game: Game
var _prev_dir := ""
var stuck_at := ""


func before_each() -> void:
	Settings.load_settings("user://test_bug8_walk.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	for a in [&"move_forward", &"crouch", &"sprint", &"jump"]:
		Input.action_release(a)
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_bug8_walk.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(checkpoint: String, defeated: Array[StringName] = SEVEN) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = preload("res://tests/integration/test_city.gd").doc_with(defeated, RegionDB.BUG, checkpoint)
	runner.add_child(game)
	await wait_physics_frames(4)
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if is_instance_valid(n):
			(n as Node).queue_free()
	game.bugworld.encounters_node.process_mode = Node.PROCESS_MODE_DISABLED
	game.player.story_lock = true
	await wait_frames(2)


func _put(at: Vector2, yaw: float = 0.0, dy: float = 0.1) -> void:
	var p := game.player
	p.global_position = Vector3(at.x, game.bugworld.ground_point(at).y + dy, at.y)
	p.yaw = yaw
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()


## 한 지점까지 걷는다. 막히면 옆으로 돌아 본다(나무를 피하는 사람처럼). 끝내 못 가면 false.
func _walk_to(goal: Vector2, label: String, timeout: float = 90.0, reach: float = 1.2, detour: bool = true, sprint: bool = false) -> bool:
	var p := game.player
	if sprint:
		Input.action_press(&"sprint")
	Input.action_press(&"move_forward")
	var t := 0.0
	var best := INF
	var since := 0.0
	var side := 1.0
	var detour_left := 0.0
	var ok := false
	while t < timeout:
		var here := Vector2(p.global_position.x, p.global_position.z)
		var d := goal - here
		if d.length() <= reach:
			ok = true
			break
		var heading := atan2(-d.x, -d.y)
		if detour_left > 0.0:
			heading += side * deg_to_rad(75.0)
			detour_left -= 1.0 / 60.0
		p.yaw = heading
		await wait_physics_frames(1)
		t += 1.0 / 60.0
		var now := Vector2(p.global_position.x, p.global_position.z).distance_to(goal)
		if now < best - 0.04:
			best = now
			since = 0.0
		else:
			since += 1.0 / 60.0
			if since > 0.6 and detour and detour_left <= 0.0:
				detour_left = 1.2
				side = -side
				since = 0.0
			elif since > 8.0:
				break
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	if not ok:
		var at := p.global_position
		stuck_at = "%s: 막힘 (%.1f, %.1f, 높이 %.2f) 목표 (%.1f, %.1f) 남은 %.1f m" % [label, at.x, at.z, at.y, goal.x, goal.y,
			Vector2(at.x, at.z).distance_to(goal)]
		print("[걷기] ", stuck_at)
	return ok


func test_walk_village_to_arena_front_and_into_room_and_back_out() -> void:
	await _start("Supply_broken_plain")
	var bw := game.bugworld
	var ar := bw.arena
	# 도착 지점에서 시작: 저장 마을 → 깨진 평원 → 오류의 방 앞 거점
	var arrive := bw.default_respawn().origin
	_put(Vector2(arrive.x, arrive.z))
	var legs := [["평원 거점", BugLayout.BEACONS[&"broken_plain"]], ["평원 가운데", Vector2(0, -20)], ["방 앞 거점", BugLayout.BEACONS[&"error_front"]],
		["방 문 앞", BugLayout.ARENA_FRONT]]
	var t0 := Time.get_ticks_msec()
	for leg in legs:
		var ok := await _walk_to(leg[1], String(leg[0]), 120.0, 2.0, true, true)
		assert_true(ok, stuck_at)
		if not ok:
			return
	print("[걷기] 마을 → 방 앞 도착 (%.1f, %.1f), 걸린 실제 시간 %.1f초" % [game.player.global_position.x, game.player.global_position.z,
		float(Time.get_ticks_msec() - t0) / 1000.0])
	# 문 안으로: 철창 문이 열려 있고 사람이 지나갈 수 있다
	assert_false(ar.is_gate_locked(), "싸움이 아니면 철창이 열려 있다")
	var ok_in := await _walk_to(Vector2(BugLayout.ARENA_GATE.x, BugLayout.ARENA_GATE.y - 4.0), "문 통과", 30.0, 1.0, false)
	assert_true(ok_in, "문을 걸어서 통과한다: " + stuck_at)
	assert_true(ar.contains(game.player.global_position, 0.0), "문 안쪽(방 안)에 들어섰다")
	# 이 시험에서는 보스가 깨어나지 않게 싸움을 막는다(처음으로 돌려 둔다)
	ar.reset_fight()
	# 다시 나온다
	var ok_out := await _walk_to(BugLayout.ARENA_FRONT, "문 밖으로 되돌아 나감", 40.0, 1.5, false)
	assert_true(ok_out, "문을 걸어서 되돌아 나온다: " + stuck_at)


func test_walk_maze_safe_route_with_real_body_and_pass_walls() -> void:
	await _start("Supply_clip_maze")
	var bw := game.bugworld
	var d := bw.decor
	# 뚫리지 않는 벽만 따라가는 길(손으로 정한 길, test_bugworld와 같다)을 진짜 몸으로 걷는다.
	_put(Vector2(-180, -150), 0.0)
	var path := [Vector2(-180, -158), Vector2(-174, -158), Vector2(-174, -186), Vector2(-155, -186), Vector2(-155, -215),
		Vector2(-176, -215), Vector2(-176, -240), Vector2(-225, -240), Vector2(-225, -250.5)]
	for i in path.size():
		var ok := await _walk_to(path[i], "미로 안전한 길 #%d" % i, 40.0, 0.8, false)
		assert_true(ok, stuck_at)
		if not ok:
			return
	assert_lt(Vector2(game.player.global_position.x, game.player.global_position.z).distance_to(BugWorld.MAZE_EXIT), 6.0, "미로 북쪽 출구에 닿았다")
	bw.check_device_rewards(game.player)
	assert_true(GameState.story_flag(BugWorld.MAZE_FLAG), "걸어서 나오면 미로 출구 보상을 받는다")
	# 뚫리는 벽(몸 없음)은 진짜 몸으로도 지나간다 / 뚫리지 않는 벽은 막는다
	_put(Vector2(-174, -194), 0.0)
	var before := game.player.global_position.z
	Input.action_press(&"move_forward")
	await wait_seconds(2.4)
	Input.action_release(&"move_forward")
	print("[걷기] 뚫리는 벽 지나가기: z %.1f → %.1f (벽 z=-200)" % [before, game.player.global_position.z])
	assert_lt(game.player.global_position.z, -204.0, "뚫리는 벽을 걸어서 지나간다")
	# 뚫리지 않는 벽: (-196, -178) 가로 벽 x -214..-178. 남쪽에서 북쪽으로 걸으면 막힌다.
	_put(Vector2(-196, -175), 0.0)
	Input.action_press(&"move_forward")
	await wait_seconds(1.5)
	Input.action_release(&"move_forward")
	print("[걷기] 단단한 벽: z %.1f (벽 z=-178)" % game.player.global_position.z)
	assert_gt(game.player.global_position.z, -178.0, "뚫리지 않는 벽은 막는다")


# --- 좌표가 튀는 발판 ---

func _pad_state(bw: BugWorld) -> String:
	var s := ""
	for pad in bw.decor.hop_pads:
		s += "[%s %.1f,%.1f,%.1f] " % ["B" if pad.at_b else "A", pad.global_position.x, pad.global_position.y, pad.global_position.z]
	return s


## 발판이 서 있는 사람 몸 위로 튀어 들어오면 끼는가(발판 밑 땅에 서 있을 때).
func test_hop_pad_arriving_on_top_of_player_does_not_trap() -> void:
	await _start("Supply_hop_field")
	var bw := game.bugworld
	var p := game.player
	# 발판 0이 A에 있는 때 B 자리(발판이 곧 올 자리) 밑의 땅에 선다.
	var spots := BugLayout.hop_spots(0)
	var b := Vector2(spots[1].x, spots[1].z)
	bw.hop_clock = 0.05
	bw.decor.update_hops(0.05)
	await wait_physics_frames(2)
	assert_false(bw.decor.hop_pads[0].at_b)
	_put(b, 0.0, 0.05)
	await wait_physics_frames(10)
	var y0 := p.global_position.y
	print("[발판] 서 있는 곳 (%.2f, %.2f, %.2f) 땅 높이 %.2f" % [p.global_position.x, y0, p.global_position.z, bw.ground_point(b).y])
	# 튀는 순간(HOP_PERIOD)까지 시계를 맞춘다
	bw.hop_clock = BugLayout.HOP_PERIOD - 0.03
	await wait_physics_frames(8)
	assert_true(bw.decor.hop_pads[0].at_b, "발판이 B 자리로 튀었다")
	await wait_physics_frames(30)
	var pad := bw.decor.hop_pads[0]
	print("[발판] 튄 뒤 플레이어 (%.2f, %.2f, %.2f) 발판 (%.2f, %.2f, %.2f) 바닥 위: %s" % [p.global_position.x, p.global_position.y,
		p.global_position.z, pad.global_position.x, pad.global_position.y, pad.global_position.z, p.is_on_floor()])
	# 어디로 밀려났든 곧바로 걸어서 벗어날 수 있어야 한다(끼면 안 된다).
	var start := p.global_position
	Input.action_press(&"move_forward")
	await wait_seconds(1.0)
	Input.action_release(&"move_forward")
	var moved := p.global_position.distance_to(start)
	print("[발판] 1초 걸은 거리 %.2f m" % moved)
	assert_gt(moved, 2.0, "발판이 몸 위로 튀어 들어와도 걸어서 빠져나온다(끼지 않는다)")
	assert_gt(p.global_position.y, bw.ground_point(Vector2(p.global_position.x, p.global_position.z)).y - 0.5, "땅 밑으로 빠지지 않는다")
