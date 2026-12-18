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


# --- 튀는 발판 오르기: 진짜 플레이어 몸을 단순한 봇 입력(앞으로 걷기·점프 키)으로 (수석) ---

## 오를 자리들: 발판 0~4의 A 자리(지역 좌표, 윗면 높이), 마지막은 꼭대기 판
func _hop_targets(bw: BugWorld) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for pad in bw.decor.hop_pads:
		out.append(pad.spot_a)
	out.append(bw.decor.hop_top.global_position)
	return out


## 다음 발판으로 뛰어도 되는 때(사람이 보는 것): 다음 발판이 와 있고(A 자리) 그 발판에 튈 윤곽이 안 보인다.
func _hop_window(bw: BugWorld, k: int) -> bool:
	if k >= bw.decor.hop_pads.size():
		return true
	var pad := bw.decor.hop_pads[k]
	return not pad.at_b and not pad.preview_shown()


func _press_jump() -> void:
	var ev := InputEventAction.new()
	ev.action = &"jump"
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_physics_frames(2)
	var up := InputEventAction.new()
	up.action = &"jump"
	up.pressed = false
	Input.parse_input_event(up)


## 단순한 봇이 한 번 오른다. react: 뛰어도 될 때가 된 뒤 움직이기까지 걸리는 시간(사람의 반응),
## jump_at: 다음 자리 가운데까지 이만큼 남으면 점프 키를 누른다(발판 한 칸 기준, 꼭대기는 판이 큰 만큼 더 멀리서),
## yaw_err: 방향을 이만큼(도) 틀리게 잡는다. 닿은 칸 수를 돌려준다(꼭대기까지면 targets.size()).
func _bot_try(bw: BugWorld, react: float, jump_at: float, yaw_err: float) -> int:
	var p := game.player
	var targets := _hop_targets(bw)
	var dir := Vector2(BugLayout.HOP_STEP.x, BugLayout.HOP_STEP.z).normalized()
	var start := Vector2(targets[0].x, targets[0].z) - dir * Vector2(BugLayout.HOP_STEP.x, BugLayout.HOP_STEP.z).length()
	_put(start, atan2(-dir.x, -dir.y))
	await wait_physics_frames(6)
	var reached := 0
	for k in targets.size():
		var goal := targets[k]
		var goal2 := Vector2(goal.x, goal.z)
		var half := (BugLayout.HOP_TOP_SIZE if k == targets.size() - 1 else BugLayout.HOP_PAD_SIZE) * 0.5
		var extra := (BugLayout.HOP_TOP_SIZE - BugLayout.HOP_PAD_SIZE) * 0.5 * sqrt(2.0) if k == targets.size() - 1 else 0.0
		# 뛰어도 될 때를 기다린다(반응 시간 뒤에도 그때여야 움직인다)
		var waited := 0.0
		while waited < 12.0:
			if _hop_window(bw, k):
				await wait_seconds(react)
				waited += react
				if _hop_window(bw, k):
					break
			await wait_physics_frames(1)
			waited += 1.0 / 60.0
		var from_y := p.global_position.y
		Input.action_press(&"move_forward")
		var presses := 0
		var t := 0.0
		var stall := 0.0
		var off_floor := 0.0
		var since_press := 0.0
		var landed := false
		while t < 3.0:
			var here := Vector2(p.global_position.x, p.global_position.z)
			var d := goal2 - here
			p.yaw = atan2(-d.x, -d.y) + deg_to_rad(yaw_err)
			var press := false
			if presses == 0:
				# 가까워지면 뛴다. 늦게 뛰는 사람은 가장자리에서 발이 떨어지는 순간에 누른다(코요테 시간 안).
				press = (p.is_on_floor() and d.length() <= jump_at + extra) or (off_floor > 0.0 and off_floor < 0.08)
			elif presses < 4 and since_press > 0.15:
				# 사람처럼 다시 누른다: 공중에서 옆면에 막혔을 때, 또는 못 오르고 제자리에 다시 섰을 때
				press = (not p.is_on_floor() and stall > 0.1) or p.is_on_floor()
			if press:
				await _press_jump()
				presses += 1
				since_press = 0.0
				t += 2.0 / 60.0
				continue
			var before := here
			await wait_physics_frames(1)
			t += 1.0 / 60.0
			since_press += 1.0 / 60.0
			off_floor = 0.0 if p.is_on_floor() else off_floor + 1.0 / 60.0
			var moved := Vector2(p.global_position.x, p.global_position.z).distance_to(before)
			stall = stall + 1.0 / 60.0 if moved < 0.02 and not p.is_on_floor() else 0.0
			var on := absf(p.global_position.x - goal.x) <= half and absf(p.global_position.z - goal.z) <= half
			if p.is_on_floor() and on and p.global_position.y > goal.y - 0.3:
				landed = true
				break
			if p.global_position.y < from_y - 0.6:
				break
		Input.action_release(&"move_forward")
		if not landed:
			print("    [튀는 발판 봇] 못 오른 칸 k=%d: 위치 %s 목표 %s 속도 %s 점프 %d 바닥 %s t=%.2f 박자 %.2f 발판 %s" % [k, p.global_position, goal, p.velocity, presses,
				p.is_on_floor(), t, fmod(bw.hop_clock, BugLayout.HOP_PERIOD * 2.0), _pad_state(bw)])
			return reached
		reached = k + 1
		await wait_physics_frames(4)
	return reached


func test_hop_pads_simple_bot_reaches_the_top_in_a_few_tries() -> void:
	await _start("Supply_hop_field")
	var bw := game.bugworld
	var p := game.player
	# 서툰 정도가 다른 봇 셋: 반응이 빠르거나 느리고, 일찍·늦게 뛰고, 방향이 조금 틀린다.
	var bots := [[0.25, 4.1, 0.0], [0.55, 3.2, 6.0], [0.4, 2.8, -8.0]]
	var rows: Array[String] = []
	for b: Array in bots:
		GameState.story_flags.erase(BugWorld.HOP_FLAG)
		var tries := 0
		var best := 0
		var ok := false
		while tries < 4 and not ok:
			tries += 1
			var got: int = await _bot_try(bw, float(b[0]), float(b[1]), float(b[2]))
			best = maxi(best, got)
			ok = got >= BugLayout.HOP_COUNT + 1
		rows.append("반응 %.2f초 · %.1fm에서 점프 · 방향 %+d도 → %s (%d번째, 가장 높이 %d칸)" % [float(b[0]), float(b[1]), int(b[2]),
			"꼭대기" if ok else "못 오름", tries, best])
		assert_true(ok, "보통 사람처럼 서툰 봇도 몇 번 만에 꼭대기에 오른다: " + rows[-1])
		if ok:
			assert_gt(p.global_position.y, BugLayout.hop_top().y + bw.ground_point(Vector2(BugLayout.hop_top().x, BugLayout.hop_top().z)).y - 0.4,
				"꼭대기 높이(%.2f m)" % p.global_position.y)
			await wait_seconds(0.7)
			assert_true(GameState.story_flag(BugWorld.HOP_FLAG), "꼭대기 보상을 받는다")
	print("[튀는 발판 봇]\n  " + "\n  ".join(rows))


## 서 있는 발판은 한 박자만 더 기다린다: 다른 발판이 튈 때 내 발판은 남고(윤곽도 안 보인다), 다음 박자에 다시 같은 박자가 되며,
## 계속 서 있으면 그다음 박자에는 튄다. 내려서면 곧바로 같은 박자 자리로 돌아간다.
func test_hop_pad_under_feet_waits_exactly_one_beat() -> void:
	await _start("Supply_hop_field")
	var bw := game.bugworld
	var p := game.player
	var d := bw.decor
	var period := BugLayout.HOP_PERIOD
	bw.hop_clock = 0.2
	await wait_physics_frames(3)
	var pad := d.hop_pads[2]
	assert_false(pad.at_b)
	p.global_position = pad.spot_a + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	await wait_physics_frames(10)
	assert_true(p.is_on_floor(), "발판 위에 섰다")
	assert_true(pad.carries(p))
	# 박자 1초 전: 다른 발판은 윤곽이 보이고, 내 발판은 기다려 줄 것이라 윤곽이 없다
	bw.hop_clock = period - 0.5
	await wait_physics_frames(2)
	assert_true(d.hop_pads[0].preview_shown(), "다른 발판은 튀기 전에 윤곽이 보인다")
	assert_false(pad.preview_shown(), "기다려 줄 발판은 윤곽을 보이지 않는다(윤곽은 진짜로 튈 때만)")
	# 첫 박자: 다른 발판은 튀고 내 발판은 남는다
	await wait_seconds(0.6)
	assert_true(d.hop_pads[0].at_b, "다른 발판은 같은 박자로 튀었다")
	assert_false(pad.at_b, "서 있는 발판은 한 박자 더 남는다")
	assert_true(pad.held)
	assert_true(p.is_on_floor(), "떨어지지 않았다")
	# 다음 박자: 다른 발판이 돌아와 다시 같은 박자
	bw.hop_clock = period * 2.0 - 0.3
	await wait_seconds(0.5)
	assert_false(d.hop_pads[0].at_b)
	assert_false(pad.at_b)
	assert_false(pad.held, "다시 같은 박자")
	# 그다음 박자 1초 전: 이번에는 기다려 주지 않으니 윤곽이 보이고, 박자에 튄다
	bw.hop_clock = period * 3.0 - 0.5
	await wait_physics_frames(2)
	assert_true(pad.preview_shown(), "이번에는 진짜로 튀니 윤곽이 보인다")
	await wait_seconds(0.6)
	assert_true(pad.at_b, "계속 서 있으면 그다음 박자에는 튄다(끝없이 기다리지 않는다)")
	# 내려섰다 다시 올라서면 다시 한 박자를 기다려 준다 / 기다리던 발판에서 내리면 곧 같은 박자 자리로 간다
	bw.hop_clock = period * 4.0 + 0.2
	await wait_physics_frames(3)
	assert_false(pad.at_b)
	p.global_position = pad.spot_a + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	await wait_physics_frames(6)
	bw.hop_clock = period * 5.0 - 0.1
	await wait_seconds(0.3)
	assert_true(pad.held, "다시 올라서면 다시 기다려 준다")
	_put(Vector2(pad.spot_a.x, pad.spot_a.z) + Vector2(-6.0, 6.0))
	await wait_physics_frames(3)
	assert_true(pad.at_b, "내려서면 기다리던 발판은 곧 같은 박자 자리로 간다")
	assert_false(pad.held)
