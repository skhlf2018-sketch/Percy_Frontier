extends TestCase
## 스핑크스 돌진 기절(사장님 결정: 1초): apply_snare(1.0, 0.0)을 맞은 플레이어가 정말 1초 동안 걷지 못하는지,
## 구르기와 사격은 되는지를 본다(주임 QA — 되는지 안 되는지만 확인한다).

const STUN_TIME := 1.0  # Sphinx.POUNCE_STUN

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_stun_qa.cfg")
	world = TestWorld.create(runner, 80.0)


func after_each() -> void:
	for a in [&"move_forward", &"fire"]:
		Input.action_release(a)
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_stun_qa.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_pounce_stun_freezes_walking_for_one_second_but_roll_and_fire_work() -> void:
	var p := world.spawn_player(Vector3(0, 0.1, 0))
	await wait_physics_frames(10)
	p.yaw = 0.0
	# 1. 기절 중에는 걷지 못한다(1초).
	p.status.apply_snare(STUN_TIME, 0.0)
	var p0 := p.global_position
	Input.action_press(&"move_forward")
	await wait_seconds(0.9)
	var moved_during := _flat(p.global_position, p0)
	Input.action_release(&"move_forward")
	print("[기절] 기절 0.9초 동안 걸은 거리 %.2fm (남은 기절 %.2f초)" % [moved_during, p.status.snare_time])
	assert_lt(moved_during, 0.3, "기절 중에는 걸어도 거의 못 나간다")
	# 2. 기절이 풀리면 다시 걷는다.
	await wait_seconds(0.4)
	var p1 := p.global_position
	Input.action_press(&"move_forward")
	await wait_seconds(0.6)
	Input.action_release(&"move_forward")
	var moved_after := _flat(p.global_position, p1)
	print("[기절] 풀린 뒤 0.6초 걸은 거리 %.2fm" % moved_after)
	assert_gt(moved_after, 1.5, "기절이 풀리면 걷는다")
	await wait_seconds(0.8)
	# 3. 기절 중에도 구르기는 되는가(되는지만 본다)
	p.stats.stamina = p.stats.max_stamina
	p._dodge_cooldown = 0.0
	p.status.apply_snare(STUN_TIME, 0.0)
	var p2 := p.global_position
	var rolled := p.try_dodge()
	await wait_seconds(0.4)
	var roll_dist := _flat(p.global_position, p2)
	print("[기절] 기절 중 구르기: 시작 %s, 구른 거리 %.2fm" % [rolled, roll_dist])
	# 4. 기절 중에도 사격은 되는가(기절이 없을 때와 비교한다)
	await wait_seconds(0.8)
	var base := await _shots(p, false)
	await wait_seconds(0.5)
	var stunned := await _shots(p, true)
	print("[기절] 사격: 기절 없을 때 %d발, 기절 중 %d발" % [base, stunned])
	assert_gt(float(base), 0.0, "(시험 확인) 기절이 없으면 쏜다")
	assert_gt(float(stunned), 0.0, "기절 중에도 쏜다")


func _shots(p: Player, stun: bool) -> int:
	if stun:
		p.status.apply_snare(STUN_TIME, 0.0)
	var shots := [0]
	var cb := func(_d: WeaponData) -> void: shots[0] += 1
	p.weapons.fired.connect(cb)
	var ev := InputEventAction.new()
	ev.action = &"fire"
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.action_press(&"fire")
	await wait_seconds(0.5)
	Input.action_release(&"fire")
	var up := InputEventAction.new()
	up.action = &"fire"
	up.pressed = false
	Input.parse_input_event(up)
	await wait_physics_frames(2)
	p.weapons.fired.disconnect(cb)
	return shots[0]
