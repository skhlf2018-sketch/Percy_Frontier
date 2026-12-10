extends TestCase
## 1인칭 몸(FirstPersonBody): 머리·팔을 그리지 않음, 설정으로 끔, 달릴 때 팔 흔들림, 발이 미끄러지지 않음,
## 규칙 숫자 불변, 이야기 연출·쓰러짐 중 숨김, 외형 반영.

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_fp_body_settings.cfg")
	world = TestWorld.create(runner)


func after_each() -> void:
	for a: StringName in [&"move_forward", &"sprint", &"move_right"]:
		Input.action_release(a)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_fp_body_settings.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _main_bone(bones: PackedInt32Array, weights: PackedFloat32Array, v: int) -> int:
	return bones[v * 4] if weights[v * 4] >= weights[v * 4 + 1] else bones[v * 4 + 1]


func test_visible_body_has_no_head_neck_or_arms() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_frames(3)
	var body := p.fp_body
	assert_not_null(body, "1인칭 몸이 있다")
	var vis: RigTemplate = FirstPersonBody.parts_for(GameState.appearance, FirstPersonBody.detail_level()).visible
	var banned := {}
	for i in vis.names.size():
		var n := String(vis.names[i])
		if n == "head" or n.begins_with("arm_") or n.begins_with("hand_"):
			banned[i] = true
	var top := -INF
	var bad := 0
	for s in vis.mesh.get_surface_count():
		var arrays := vis.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for v in verts.size():
			top = maxf(top, verts[v].y)
			if banned.has(_main_bone(bones, weights, v)):
				bad += 1
	assert_eq(bad, 0, "보이는 몸에는 머리·팔·손 면이 없다(팔은 1인칭 무기 손 한 벌)")
	assert_lt(top, Player.STAND_EYE - 0.05, "보이는 몸은 눈높이보다 아래에서 끝난다(머리 안쪽을 그리지 않는다)")
	assert_eq(body.shadow_mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,
		"머리·팔은 그림자로만 쓴다")
	assert_eq(body.body_mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "몸은 땅에 그림자를 드리운다")
	assert_eq(body.body_mesh.layers, FirstPersonBody.RENDER_LAYER, "1인칭 몸 전용 렌더 층")
	assert_true(body.visible, "기본은 켜짐")


func test_setting_turns_body_off() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_frames(3)
	assert_true(p.fp_body.visible)
	Settings.set_value(&"fp_body", false, false)
	await wait_frames(2)
	assert_false(p.fp_body.visible, "설정 「1인칭 몸 보이기」를 끄면 몸이 사라진다")
	Settings.set_value(&"fp_body", true, false)
	await wait_frames(2)
	assert_true(p.fp_body.visible, "다시 켜면 보인다")


func test_sprint_swings_arms_and_moves_legs() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(5)
	assert_near(p.weapons.run_pose, 0.0, 0.01, "서 있으면 달리기 자세가 아니다")
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await wait_seconds(0.8)
	assert_true(p.sprinting, "달린다")
	assert_gt(p.weapons.run_pose, 0.8, "달리면 무기 손이 달리기 자세(가슴 앞에 비스듬히, 걸음마다 흔들림)가 된다")
	assert_gt(p.fp_body.run_blend, 0.8, "몸도 달리기 자세")
	var ph0 := p.fp_body.gait_phase
	await wait_frames(5)
	assert_ne(p.fp_body.gait_phase, ph0, "걸음 위상이 흐른다(다리·팔이 번갈아 움직인다)")
	# 근접 무기(한 손)로 달리면 빈 왼손이 보인다.
	p.weapons.select_slot(WeaponManager.Slot.MELEE)
	await wait_seconds(0.8)
	assert_true(p.sprinting)
	assert_gt(p.weapons.run_pose, 0.8)
	assert_true(p.weapons._free_hand.visible, "한 손 근접 무기로 달리면 빈 왼손이 앞뒤로 흔들린다")
	Input.action_release(&"sprint")
	Input.action_release(&"move_forward")
	await wait_seconds(0.6)
	assert_lt(p.weapons.run_pose, 0.2, "멈추면 달리기 자세가 풀린다")
	assert_false(p.weapons._free_hand.visible)


func test_planted_foot_does_not_slide() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(5)
	Input.action_press(&"move_forward")
	await wait_seconds(0.8)
	var body := p.fp_body
	var foot := body.skeleton.find_bone("foot_l")
	# 오른발(모델 -X, foot_l)은 위상 0~0.6 동안 디뎌 있다. 디딘 한가운데에서 발이 땅에 붙어 있는지 본다.
	var worst := 0.0
	var samples := 0
	var last := Vector3.INF
	for i in 90:
		await wait_frames(1)
		var ph := body.gait_phase
		var at := body.skeleton.global_transform * body.skeleton.get_bone_global_pose(foot).origin
		if ph > 0.12 and ph < 0.45:
			if last != Vector3.INF:
				worst = maxf(worst, Vector2(at.x - last.x, at.z - last.z).length())
				samples += 1
			last = at
		else:
			last = Vector3.INF
	assert_gt(samples, 5, "디딘 동안을 여러 번 쟀다")
	# 몸은 한 프레임에 약 0.087m(5.2m/s) 나아간다. 디딘 발은 거의 움직이지 않아야 한다.
	assert_lt(worst, 0.03, "디딘 발이 미끄러지지 않는다")


func test_rule_numbers_unchanged() -> void:
	assert_eq(Player.WALK_SPEED, 5.2)
	assert_eq(Player.SPRINT_SPEED, 8.2)
	assert_eq(Player.CROUCH_SPEED, 2.6)
	assert_eq(Player.JUMP_VELOCITY, 6.3)
	assert_eq(Player.STAND_EYE, 1.62)
	assert_eq(Player.CROUCH_EYE, 0.98)
	assert_eq(Player.DODGE_DISTANCE, 5.5)
	# 몸을 켜고 끈 것과 상관없이 같은 속도로 달린다.
	var speeds: Array[float] = []
	for on: bool in [true, false]:
		Settings.set_value(&"fp_body", on, false)
		var p := world.spawn_player(Vector3(0 if on else 20, 0, 0))
		await wait_physics_frames(5)
		Input.action_press(&"move_forward")
		Input.action_press(&"sprint")
		await wait_seconds(0.7)
		speeds.append(Vector2(p.velocity.x, p.velocity.z).length())
		Input.action_release(&"sprint")
		Input.action_release(&"move_forward")
		p.queue_free()
		await wait_frames(2)
	assert_near(speeds[0], speeds[1], 0.01, "몸 보이기는 속도를 바꾸지 않는다")
	assert_near(speeds[0], Player.SPRINT_SPEED * GameState.progress.move_speed_mult(), 0.3)


func test_hidden_during_story_and_death() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_frames(3)
	p.story_lock = true
	await wait_frames(2)
	assert_false(p.fp_body.visible, "이야기 연출(story_lock) 중에는 몸을 그리지 않는다")
	p.story_lock = false
	await wait_frames(2)
	assert_true(p.fp_body.visible)
	p.stats.take_damage(99999.0)
	await wait_frames(2)
	assert_false(p.alive)
	assert_false(p.fp_body.visible, "쓰러지면 몸을 그리지 않는다(시점이 바닥으로 내려간다)")


func test_appearance_rebuilds_body() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_frames(3)
	var before := p.fp_body.body_mesh.mesh
	GameState.appearance["outfit"] = (int(GameState.appearance.get("outfit", 0)) + 3) % HumanoidModel.OUTFIT_COLORS.size()
	GameState.appearance["build"] = 2
	GameState.loadout_changed.emit()
	await wait_frames(2)
	assert_ne(p.fp_body.body_mesh.mesh, before, "캐릭터 겉모습(옷 색·체형)을 바꾸면 몸을 다시 만든다")


func test_low_quality_keeps_body_with_less_detail() -> void:
	var low: RigTemplate = FirstPersonBody.parts_for(GameState.appearance, 0).visible
	var high: RigTemplate = FirstPersonBody.parts_for(GameState.appearance, 2).visible
	assert_gt(low.vertex_count, 1000, "화질 낮음에서도 몸이 있다")
	assert_lt(low.vertex_count, high.vertex_count * 0.7, "화질 낮음은 세부를 줄인다")
