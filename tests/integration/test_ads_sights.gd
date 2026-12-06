extends TestCase
## 정조준(우클릭): 총마다 조준선(가늠자 가운데 → 가늠쇠 끝)이 카메라 정면 축과 겹쳐, 가늠쇠 끝이 화면 정중앙
## (탄이 나가는 점)에 찍히는지 본다. 화면 비율·시야각, 마우스 흔들림, 반동 중에도 벗어나지 않아야 한다.
## 정조준하면 HUD 조준선은 흐려져 사라진다(지향 사격 때는 그대로).

const GAME := preload("res://src/main/game.tscn")
## 각도 차 한계(도)와 화면 정중앙에서 떨어져도 되는 거리(픽셀)
const MAX_ANGLE_DEG := 0.1
const MAX_PX := 1.5
## 16:9, 16:10, 21:9
const SCREENS: Array[Vector2] = [Vector2(1920, 1080), Vector2(1600, 900), Vector2(1440, 900), Vector2(2560, 1080)]

var world: TestWorld
var game: Game


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_ads_sights.cfg")
	Settings.set_value(&"camera_shake", 0.0, false)
	Settings.set_value(&"head_bob", false, false)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	world = null
	if is_instance_valid(game):
		game.queue_free()
	game = null
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_ads_sights.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


## 1인칭 모델 셰이더의 고정 세로 시야각(도). 헤드리스에서는 셰이더를 컴파일하지 않으므로 코드에서 읽는다.
static func _vm_fov() -> float:
	var re := RegEx.create_from_string("uniform float viewmodel_fov\\s*=\\s*([0-9.]+)")
	var m := re.search(ViewmodelFactory.SHADER.code)
	return float(m.get_string(1)) if m else 55.0


## 1인칭 모델 셰이더와 같은 투영으로 카메라 공간의 점을 화면 정중앙 기준 픽셀로 바꾼다.
static func _project(p_cam: Vector3, screen: Vector2, fov_deg: float) -> Vector2:
	var f := 1.0 / tan(deg_to_rad(fov_deg) * 0.5)
	var aspect := screen.x / screen.y
	return Vector2((f / aspect) * p_cam.x / -p_cam.z * 0.5 * screen.x, -f * p_cam.y / -p_cam.z * 0.5 * screen.y)


static func _all_guns() -> Array[WeaponData]:
	var out: Array[WeaponData] = []
	out.append_array(GameDB.weapons_for_slot(WeaponData.Slot.PRIMARY))
	out.append_array(GameDB.weapons_for_slot(WeaponData.Slot.SECONDARY))
	return out


## 조준선(카메라 공간의 가늠자·가늠쇠)을 검사한다.
func _check_line(rear: Vector3, front: Vector3, label: String) -> void:
	var line := (front - rear).normalized()
	var angle := rad_to_deg(line.angle_to(Vector3.FORWARD))
	assert_lt(angle, MAX_ANGLE_DEG, "%s: 조준선과 카메라 정면의 각도 차 %.4f도" % [label, angle])
	assert_lt(front.z, rear.z, "%s: 가늠쇠가 가늠자보다 앞" % label)
	assert_lt(rear.z, -0.05, "%s: 가늠자가 눈앞에 있다" % label)
	var fov := _vm_fov()
	for screen in SCREENS:
		for p: Vector3 in [front, rear]:
			var px := _project(p, screen, fov)
			assert_lt(px.length(), MAX_PX, "%s: %dx%d 화면에서 조준기가 정중앙에서 %.2f픽셀" % [label, int(screen.x), int(screen.y), px.length()])


func test_every_gun_has_sight_sockets_and_aligned_ads_pose() -> void:
	for data in _all_guns():
		var view := ViewmodelFactory.build_gun(data, 0)
		assert_true(view.has("sight_rear") and view.has("sight_front") and view.has("ads_pose"), "%s: 조준기 소켓" % data.id)
		var root: Node3D = view.root
		var rear_mk := root.get_node_or_null("SightRear") as Marker3D
		var front_mk := root.get_node_or_null("SightFront") as Marker3D
		assert_not_null(rear_mk, "%s: 가늠자 소켓 노드" % data.id)
		assert_not_null(front_mk, "%s: 가늠쇠 소켓 노드" % data.id)
		if rear_mk and front_mk:
			var pose: Transform3D = view.ads_pose
			_check_line(pose * rear_mk.position, pose * front_mk.position, String(data.id))
			# 총이 옆으로 기울지 않는다(위쪽이 위를 본다).
			assert_gt((pose.basis * Vector3.UP).y, 0.999, "%s: 정조준 자세가 기울지 않는다" % data.id)
		root.free()


func test_ads_pose_follows_any_sight_line() -> void:
	# 조준선이 기울어 있거나 옆으로 비켜 있어도 축 위로 맞춘다.
	var rear := Vector3(0.01, 0.08, 0.1)
	var front := Vector3(-0.004, 0.095, -0.4)
	var pose := ViewmodelFactory.ads_pose_for(rear, front, 0.3)
	_check_line(pose * rear, pose * front, "기운 조준선")
	assert_near((pose * rear).z, -0.3, 0.0001, "눈에서 가늠자까지 거리")


func _gun_slot(data: WeaponData) -> int:
	return WeaponManager.Slot.PRIMARY if data.slot == WeaponData.Slot.PRIMARY else WeaponManager.Slot.SECONDARY


## 플레이어가 그 총을 들고 정조준을 끝낼 때까지 기다린다.
func _aim_with(p: Player, data: WeaponData) -> void:
	p.weapons.simulate_aim(false)
	GameState.equip_item(WeaponItem.create(data.id))
	await wait_physics_frames(2)
	var slot := _gun_slot(data)
	if p.weapons.current_slot != slot:
		p.weapons.select_slot(slot)
	p.weapons.simulate_aim(true)
	for i in 180:
		if p.weapons.ads_blend >= 1.0:
			break
		await wait_physics_frames(1)
	# 모델은 프레임마다 목표 자세로 부드럽게 다가가므로 조금 더 기다린다.
	await wait_seconds(0.7)


## 플레이어 화면에서 그 총의 조준기 소켓(카메라 공간)
func _sockets_in_camera(p: Player, data: WeaponData) -> Array[Vector3]:
	var view: Dictionary = p.weapons._views.get(data.id, {})
	var root: Node3D = view.root
	var to_cam := p.camera.global_transform.affine_inverse() * root.global_transform
	return [to_cam * (view.sight_rear as Vector3), to_cam * (view.sight_front as Vector3)]


func test_sights_sit_on_screen_center_while_aiming_every_gun() -> void:
	world = TestWorld.create(runner)
	var p := world.spawn_player(Vector3.ZERO)
	await wait_physics_frames(3)
	for data in _all_guns():
		await _aim_with(p, data)
		var label := String(data.id)
		assert_eq(p.weapons.ads_blend, 1.0, "%s: 정조준 완료" % label)
		# 탄은 화면 정중앙으로 나간다(반동·흔들림 0일 때): 카메라 정면과 조준 방향이 같다.
		var aim_fwd := -p.get_aim_transform().basis.z
		var cam_fwd := -p.camera.global_transform.basis.z
		assert_lt(rad_to_deg(aim_fwd.angle_to(cam_fwd)), 0.01, "%s: 탄이 나가는 방향 = 화면 정중앙" % label)
		if p.weapons.is_scoped():
			# 조준경 총은 정조준하면 조준경 화면으로 바뀐다(모델은 내려간다).
			continue
		var s := _sockets_in_camera(p, data)
		_check_line(s[0], s[1], label)
		# 마우스를 휘둘러도 정조준 중에는 조준 축을 중심으로만 기운다.
		p.weapons.add_sway(Vector2(80, -50))
		await wait_frames(3)
		s = _sockets_in_camera(p, data)
		_check_line(s[0], s[1], label + " 흔들림")
		await wait_seconds(0.4)
		# 반동: 쏜 직후와 되돌아오는 동안에도 조준선이 정중앙에 남는다.
		p.weapons.press_trigger()
		await wait_physics_frames(1)
		p.weapons.release_trigger()
		for i in 3:
			await wait_frames(2)
			s = _sockets_in_camera(p, data)
			_check_line(s[0], s[1], "%s 반동 %d" % [label, i])
		await wait_seconds(0.5)


func test_sniper_scope_axis_is_also_centered_before_scope_view() -> void:
	var data := GameDB.weapon(&"sniper_l14")
	assert_true(data.scope)
	var view := ViewmodelFactory.build_gun(data, 0)
	var pose: Transform3D = view.ads_pose
	_check_line(pose * (view.sight_rear as Vector3), pose * (view.sight_front as Vector3), "조준경 축")
	(view.root as Node).free()


func test_hud_crosshair_fades_while_aiming() -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.TRAINING
	runner.add_child(game)
	await wait_physics_frames(4)
	var p := game.player
	p.weapons.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_seconds(0.8)
	await wait_frames(2)
	var ch: Crosshair = game.hud._crosshair
	assert_eq(ch.mode, Crosshair.Mode.GUN)
	assert_near(ch.aim_fade, 0.0, 0.001, "지향 사격: 조준선 그대로")
	p.weapons.simulate_aim(true)
	await wait_seconds(0.6)
	await wait_frames(2)
	assert_near(ch.aim_fade, 1.0, 0.001, "정조준: 조준선은 사라지고 총의 조준기로 겨눈다")
	assert_eq(ch.drawn_alpha(), 0.0, "정조준: 흰 조준선이 화면에 하나도 그려지지 않는다")
	# 맞힘 표시는 조준선과 따로 그리므로 정조준 중에도 보인다.
	var hm: HitMarkers = game.hud._hit_markers
	hm.add(HitMarkers.Type.NORMAL)
	await wait_frames(2)
	assert_true(hm.is_visible_in_tree() and not hm._markers.is_empty(), "정조준 중에도 맞힘 표시는 남는다")
	p.weapons.simulate_aim(false)
	await wait_seconds(0.6)
	await wait_frames(2)
	assert_near(ch.aim_fade, 0.0, 0.001, "정조준을 풀면 조준선이 돌아온다")
	assert_gt(ch.drawn_alpha(), 0.95, "정조준을 풀면 조준선이 다시 그려진다")


## 정조준 도중에 무기를 바꾸거나 재장전·근접 공격을 해도 조준선·총 자세가 꼬이지 않는다.
func test_ads_state_survives_swap_reload_and_quick_melee() -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.TRAINING
	runner.add_child(game)
	await wait_physics_frames(4)
	var p := game.player
	var w := p.weapons
	var ch: Crosshair = game.hud._crosshair
	w.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_seconds(0.8)
	# 1) 올리는 도중에 보조 무기로 바꾼다: 정조준이 풀리고, 꺼내는 동안은 다시 올라가지 않는다.
	w.simulate_aim(true)
	await wait_physics_frames(5)
	assert_gt(w.ads_blend, 0.0, "총을 올리는 중")
	assert_lt(w.ads_blend, 1.0, "아직 다 올리지 않았다")
	w.select_slot(WeaponManager.Slot.SECONDARY)
	await wait_physics_frames(1)
	assert_eq(w.ads_blend, 0.0, "무기를 바꾸면 정조준이 풀린다")
	await wait_seconds(0.2)
	assert_gt(ch.drawn_alpha(), 0.3, "무기를 꺼내는 동안은 조준선이 돌아온다")
	# 버튼을 계속 누르고 있으면 꺼낸 뒤 새 무기로 다시 정조준한다.
	await wait_seconds(1.0)
	assert_eq(w.ads_blend, 1.0, "새 무기로 다시 정조준")
	await wait_frames(2)
	assert_eq(ch.drawn_alpha(), 0.0, "새 무기 정조준: 조준선 없음")
	# 2) 정조준 중 재장전: 조준선은 계속 숨고, 끝난 뒤 놓으면 지향 자세와 조준선이 돌아온다.
	var gun := w.current_gun()
	gun.mag = 1
	assert_true(w.try_reload(), "재장전 시작")
	await wait_physics_frames(3)
	assert_true(gun.reloading)
	await wait_frames(2)
	assert_eq(ch.drawn_alpha(), 0.0, "정조준 중 재장전: 조준선 없음")
	for i in 300:
		if not gun.reloading:
			break
		await wait_physics_frames(1)
	assert_false(gun.reloading, "재장전 끝")
	w.simulate_aim(false)
	await wait_seconds(0.8)
	await wait_frames(2)
	assert_eq(w.ads_blend, 0.0)
	assert_gt(ch.drawn_alpha(), 0.95, "놓으면 조준선이 돌아온다")
	var hip := w._vm_root.transform
	assert_lt(hip.origin.distance_to(WeaponManager.HIP_POSITION), 0.02, "총이 지향 자세로 내려온다")
	# 3) 정조준 중 빠른 근접 공격: 총을 내렸다가 끝나면 다시 정조준한다.
	w.simulate_aim(true)
	await wait_seconds(0.5)
	assert_eq(w.ads_blend, 1.0)
	w.try_quick_melee()
	await wait_physics_frames(1)
	assert_eq(w.ads_blend, 0.0, "근접 공격 중에는 정조준이 풀린다")
	await wait_frames(2)
	assert_eq(ch.mode, Crosshair.Mode.MELEE, "근접 공격 중에는 근접 조준선")
	await wait_seconds(1.0)
	assert_eq(w.ads_blend, 1.0, "근접 공격 뒤 다시 정조준")
	await wait_frames(2)
	assert_eq(ch.mode, Crosshair.Mode.GUN)
	assert_eq(ch.drawn_alpha(), 0.0, "다시 정조준: 조준선 없음")
	w.simulate_aim(false)
	await wait_seconds(0.6)
	# 4) 근접 무기: 우클릭은 방어이고 조준선 규칙(원형)은 그대로다.
	w.select_slot(WeaponManager.Slot.MELEE)
	await wait_seconds(0.6)
	w.simulate_aim(true)
	await wait_seconds(0.3)
	await wait_frames(2)
	assert_eq(w.ads_blend, 0.0, "근접 무기에는 정조준이 없다")
	assert_eq(ch.mode, Crosshair.Mode.MELEE)
	assert_eq(ch.drawn_alpha(), 1.0, "근접 무기 방어 중에도 원형 조준선은 보인다")
	w.simulate_aim(false)


## 조준경이 있는 총: 다 올리면 조준경 화면이 덮이고(조준선 없음), 놓으면 걷힌다. 도중에는 부드럽게 넘어간다.
func test_scope_overlay_fades_in_and_out() -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.TRAINING
	runner.add_child(game)
	await wait_physics_frames(4)
	var p := game.player
	var w := p.weapons
	GameState.equip_item(WeaponItem.create(&"sniper_l14"))
	await wait_physics_frames(2)
	w.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_seconds(1.2)
	var scope: ScopeOverlay = game.hud._scope
	var ch: Crosshair = game.hud._crosshair
	await wait_frames(2)
	assert_false(scope.visible, "지향 사격: 조준경 화면 없음")
	w.simulate_aim(true)
	var seen_partial := false
	for i in 60:
		await wait_physics_frames(1)
		var a := w.scope_amount()
		if a > 0.05 and a < 0.95:
			seen_partial = true
		if w.ads_blend >= 1.0:
			break
	await wait_frames(2)
	assert_true(seen_partial, "조준경 화면은 한 번에 튀지 않고 넘어간다")
	assert_near(w.scope_amount(), 1.0, 0.001)
	assert_true(scope.visible, "조준경 화면")
	assert_near(scope.amount, 1.0, 0.001)
	assert_eq(ch.drawn_alpha(), 0.0, "조준경 화면에서는 흰 조준선이 없다")
	w.simulate_aim(false)
	await wait_seconds(0.6)
	await wait_frames(2)
	assert_false(scope.visible, "놓으면 조준경 화면이 걷힌다")
	assert_gt(ch.drawn_alpha(), 0.95, "조준선이 돌아온다")


## 정조준 중 예광선은 조준기 앞(눈앞 몇 m)을 지나지 않는다(흰 선이 화면 가운데를 세로로 긋지 않게).
func test_ads_tracer_starts_beyond_the_sights() -> void:
	world = TestWorld.create(runner)
	var p := world.spawn_player(Vector3.ZERO)
	await wait_physics_frames(3)
	var w := p.weapons
	w.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_seconds(0.8)
	w.simulate_aim(true)
	await wait_seconds(0.5)
	assert_eq(w.ads_blend, 1.0)
	var tree := runner.get_tree()
	var root: Node = tree.current_scene if tree.current_scene else tree.root
	var before := {}
	for n in root.get_children():
		before[n] = true
	w.press_trigger()
	await wait_physics_frames(1)
	w.release_trigger()
	var eye := p.get_aim_transform().origin
	var tracers := 0
	for n in root.get_children():
		var mi := n as MeshInstance3D
		if mi == null or before.has(n) or not (mi.mesh is BoxMesh):
			continue
		var box := mi.mesh as BoxMesh
		if box.size.z < 1.0:
			continue
		tracers += 1
		# 예광선 상자의 가까운 끝(가운데에서 뒤쪽으로 길이의 절반)
		var near_end := mi.global_position + mi.global_basis.z.normalized() * box.size.z * 0.5
		assert_gt(near_end.distance_to(eye), WeaponManager.ADS_TRACER_SKIP - 0.2, "정조준 예광선은 조준기 너머에서 시작한다")
	assert_gt(float(tracers), 0.0, "예광선이 나간다")
	w.simulate_aim(false)
