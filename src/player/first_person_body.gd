class_name FirstPersonBody
extends Node3D
## 1인칭 몸(사장님: "언리얼 엔진처럼 카메라를 밑으로 내리면 내 몸이 보이고, 달릴 때 손이 보이게, 실제처럼").
## 아래를 보면 가슴·배·허리·다리·발이 보이고, 걷기·달리기·옆걸음·뒷걸음·웅크리기·미끄러지기·점프·착지에 맞춰 움직인다.
##
## 그리는 것
##  - 보이는 몸(Body): 외투 몸통(앞섶·단추·주머니·공명 장치·가방끈), 허리띠와 버클, 갈라진 외투 자락, 바지(무릎 구김·
##    솔기·허벅지 주머니), 장화(끈·끈 구멍·혀·앞코·굽·밑창). 머리·목·팔은 그리지 않는다: 카메라가 머리 속에 있고,
##    팔은 1인칭 무기 손(ViewmodelFactory)이 맡는다(팔이 네 개로 보이지 않게 한 벌로 정리).
##  - 그림자만 드리우는 머리·팔(Shadow): 캐릭터 모델(HumanoidModel)에서 머리·목·팔만 떼어 그림자로만 쓴다.
##    보이는 몸은 스스로 그림자를 드리우므로 땅에는 온몸의 그림자가 진다.
##  둘 다 한 뼈대(Skeleton3D)에 입힌다. 뼈대의 쉬는 자세는 캐릭터 모델과 같다(외형의 체형을 따른다).
##
## 움직임(절차적, 보이는 것만 — 이동·판정 숫자는 건드리지 않는다)
##  - 목 밑동을 카메라 바로 아래·조금 뒤에 매달고(아래를 볼수록 더 뒤로: 가슴이 시야를 가리지 않게) 골반 자리를 거꾸로 구한다.
##  - 발은 두 뼈 IK로 디딘다. 걸음의 위상은 실제로 움직인 거리로 나아가고, 디딘 발은 몸이 나아간 만큼 정확히 뒤로 가므로
##    미끄러져 보이지 않는다. 발밑 높이는 광선으로 찾는다(비탈·계단).
##  - 공중에서는 무릎을 당기고, 떨어질 때는 다리를 뻗어 땅을 찾는다. 착지하면 무릎이 굽는다(카메라 착지 흔들림과 같이).
## 좌표: 모델의 앞 = +Z, 위 = +Y, 원점 = 발밑. 모델 -X 쪽이 플레이어의 오른쪽이다(캐릭터 모델의 "_l" 뼈가 오른쪽).

const K := CreatureMaterials.Kind

## 목 밑동(neck 뼈)이 눈보다 이만큼 아래에 온다(m).
const NECK_BELOW_EYE := 0.14
## 목 밑동이 눈보다 이만큼 뒤에 온다: [정면을 볼 때, 끝까지 아래를 볼 때](m)
## 아래를 볼수록 몸을 뒤로 물려 카메라가 가슴 앞에 오게 한다(언리얼 1인칭 틀처럼: 가슴 조금 + 허리띠 + 두 다리 + 두 발).
const NECK_BEHIND := Vector2(0.07, 0.25)
## 카메라에 아주 가까운 몸(가슴 윗부분, 웅크릴 때 올라오는 무릎)은 점무늬로 스르르 지운다: [보이기 시작, 다 보임](m).
## 카메라가 머리 속에 있어 가슴이 화면 아래를 덮던 것을 막는다(그림자는 그대로 진다).
const NEAR_FADE := Vector2(0.3, 0.44)
## 발목이 발바닥보다 이만큼 높다(m)
const ANKLE_HEIGHT := 0.095
## 걸음 한 주기(두 걸음)의 길이: 속도(m/s)에 따라 STRIDE_BASE + 속도 × STRIDE_PER_SPEED, 이 범위 안
const STRIDE_BASE := 0.95
const STRIDE_PER_SPEED := 0.29
const STRIDE_RANGE := Vector2(1.1, 3.4)
## 걸음 위상에 넣는 속도의 상한(회피처럼 아주 빠른 이동에 다리가 헛돌지 않게)
const GAIT_SPEED_CAP := 9.5
## 몸이 그려지는 렌더 층(1인칭 카메라만 이 층을 본다. 다른 카메라는 cull_mask에서 빼면 몸이 안 보인다)
const RENDER_LAYER := 1 << 19

## 외형+세부 단계 → {"visible": RigTemplate, "shadow": ArrayMesh, "skin": Skin}
static var _cache: Dictionary = {}
## 원래 재질 → 가까운 곳을 지우는 재질
static var _near_materials: Dictionary = {}

var player: Player
var skeleton: Skeleton3D
var body_mesh: MeshInstance3D
var shadow_mesh: MeshInstance3D

## 걸음 위상(0~1, 한 주기 = 두 걸음). 오른발이 0에서 디딘다. 1인칭 무기 손의 달리기 흔들림도 이것을 따른다.
var gait_phase: float = 0.0
## 움직이는 정도(0 서 있음 ~ 1 움직임), 달리는 정도(0 ~ 1)
var move_blend: float = 0.0
var run_blend: float = 0.0
## 공중에 있는 정도(0 ~ 1), 웅크린 정도(0 ~ 1)
var air_blend: float = 0.0
var crouch_blend: float = 0.0

var _look_key: String = ""
var _bones: Dictionary = {}
## 뼈 이름 → 모델 공간의 쉬는 자세 위치
var _rest: Dictionary = {}
var _width: float = 1.0
var _time: float = 0.0
var _slide_blend: float = 0.0
var _land_dip: float = 0.0
var _was_air: bool = false
var _last_pos := Vector3.INF
var _dir := Vector2(0.0, 1.0)
var _pelvis_yaw: float = 0.0
var _speed: float = 0.0
var _ground := {&"l": 0.0, &"r": 0.0}
var _wall_limit: float = 9.0
var _ray_tick: int = 0
## 하체가 바라보는 방향(라디안). 서서 고개만 돌리면 하체는 늦게 따라오고(최대 TWIST_MAX) 상체가 비틀어 시선을 따른다.
var body_yaw: float = 0.0
## 서 있을 때 상체가 하체보다 더 돌 수 있는 각(이보다 더 돌리면 발이 따라 돈다)
const TWIST_MAX := deg_to_rad(40.0)


func setup(p: Player) -> void:
	player = p
	name = "FirstPersonBody"
	top_level = true
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton"
	add_child(skeleton)
	body_mesh = MeshInstance3D.new()
	body_mesh.name = "Body"
	body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body_mesh.layers = RENDER_LAYER
	skeleton.add_child(body_mesh)
	shadow_mesh = MeshInstance3D.new()
	shadow_mesh.name = "ShadowParts"
	shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow_mesh.layers = RENDER_LAYER
	skeleton.add_child(shadow_mesh)
	rebuild()
	GameState.loadout_changed.connect(_check_look)
	Settings.changed.connect(func(key: StringName) -> void:
		if key == &"graphics_quality":
			rebuild())


## 설정 「1인칭 몸 보이기」
static func enabled_in_settings() -> bool:
	return bool(Settings.get_value(&"fp_body"))


## 그래픽 품질에 따른 세부 단계(0 낮음 ~ 2 높음 이상)
static func detail_level() -> int:
	return clampi(Settings.graphics_quality(), 0, 2)


func _check_look() -> void:
	if _key_for(GameState.appearance) != _look_key:
		rebuild()


func _key_for(look: Dictionary) -> String:
	var parts: Array[String] = []
	for opt: Array in HumanoidModel.OPTIONS:
		parts.append(str(int(look.get(opt[0], 0))))
	return "_".join(parts) + "_q%d" % detail_level()


## 외형(GameState.appearance)과 그래픽 품질에 맞춰 몸을 다시 만든다.
func rebuild() -> void:
	var look: Dictionary = HumanoidModel.default_appearance()
	look.merge(GameState.appearance, true)
	_look_key = _key_for(look)
	var parts := parts_for(look, detail_level())
	var vis: RigTemplate = parts.visible
	_width = HumanoidModel.build_width(int(look.get("build", 0)))
	skeleton.clear_bones()
	_bones.clear()
	_rest.clear()
	for i in vis.names.size():
		skeleton.add_bone(String(vis.names[i]))
		_bones[vis.names[i]] = i
		_rest[vis.names[i]] = vis.positions[i]
	for i in vis.names.size():
		var parent := vis.parents[i]
		skeleton.set_bone_parent(i, parent)
		var local := vis.positions[i] - (vis.positions[parent] if parent >= 0 else Vector3.ZERO)
		skeleton.set_bone_rest(i, Transform3D(Basis(), local))
	skeleton.reset_bone_poses()
	body_mesh.mesh = vis.mesh
	for i in vis.mesh.get_surface_count():
		body_mesh.set_surface_override_material(i, near_fade_material(vis.mesh.surface_get_material(i)))
	body_mesh.skin = vis.skin
	body_mesh.skeleton = NodePath("..")
	body_mesh.custom_aabb = vis.custom_aabb
	shadow_mesh.mesh = parts.shadow
	shadow_mesh.skin = parts.shadow_skin
	shadow_mesh.skeleton = NodePath("..")
	shadow_mesh.custom_aabb = vis.custom_aabb
	_last_pos = Vector3.INF


## 외형의 보이는 몸(RigTemplate)과 그림자용 머리·팔 메시. 같은 외형·세부 단계는 한 번만 만든다.
static func parts_for(look: Dictionary, lod: int) -> Dictionary:
	var parts: Array[String] = []
	for opt: Array in HumanoidModel.OPTIONS:
		parts.append(str(int(look.get(opt[0], 0))))
	var key := "_".join(parts) + "_q%d" % lod
	if _cache.has(key):
		return _cache[key]
	var full := HumanoidModel.template_for(look)
	var vis := FirstPersonBodyMesh.build(full, look, lod)
	var out := {"visible": vis, "shadow": _shadow_parts(full), "shadow_skin": full.skin}
	_cache[key] = out
	return out


static func clear_cache() -> void:
	_cache.clear()
	_near_materials.clear()


## 카메라 가까이(NEAR_FADE)에서 점무늬로 지워지는 재질(같은 재질은 한 번만 만든다)
static func near_fade_material(m: Material) -> Material:
	if m == null or not (m is BaseMaterial3D):
		return m
	if _near_materials.has(m):
		return _near_materials[m]
	var d := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
	d.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	d.distance_fade_min_distance = NEAR_FADE.x
	d.distance_fade_max_distance = NEAR_FADE.y
	_near_materials[m] = d
	return d


## 캐릭터 모델에서 머리·목·팔·손에 붙은 면만 떼어 낸다(그림자로만 쓴다).
static func _shadow_parts(full: RigTemplate) -> ArrayMesh:
	var keep := {}
	for i in full.names.size():
		var n := String(full.names[i])
		if n == "neck" or n == "head" or n.begins_with("arm_") or n.begins_with("hand_"):
			keep[i] = true
	var out := ArrayMesh.new()
	for s in full.mesh.get_surface_count():
		var arrays := full.mesh.surface_get_arrays(s)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var ok := true
			for k in 3:
				var v := idx[t + k]
				var main := bones[v * 4] if weights[v * 4] >= weights[v * 4 + 1] else bones[v * 4 + 1]
				if not keep.has(main):
					ok = false
					break
			if ok:
				kept.append_array([idx[t], idx[t + 1], idx[t + 2]])
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


# --- 매 프레임 ---

## 몸을 그려야 하는지(설정, 살아 있음, 이야기 연출 중이 아님, 1인칭 카메라가 켜져 있음)
func should_show() -> bool:
	if player == null or not enabled_in_settings():
		return false
	if not player.alive or player.story_lock:
		return false
	return player.camera != null and player.camera.current


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_time += delta
	var show := should_show()
	visible = show
	_update_state(delta)
	if show:
		_pose(delta)


## 움직임 상태(걸음 위상, 섞임 정도)를 갱신한다. 몸이 꺼져 있어도 위상은 흐른다(무기 손의 달리기 흔들림이 쓴다).
func _update_state(delta: float) -> void:
	var pos := player.get_global_transform_interpolated().origin
	var teleported := _last_pos == Vector3.INF or pos.distance_to(_last_pos) > 3.0
	var on_floor := player.is_on_floor()
	var v := player.velocity
	var hv := Vector2(v.x, v.z)
	var speed := hv.length()
	# 하체 방향: 움직이면 금방 시선을 따르고, 서 있으면 늦게(그리고 너무 비틀리면 끌려) 따라온다.
	var twist := wrapf(player.yaw - body_yaw, -PI, PI)
	if teleported:
		body_yaw = player.yaw
	else:
		var rate := 10.0 if speed > 0.45 else 1.6
		body_yaw = wrapf(body_yaw + twist * (1.0 - exp(-rate * delta)), -PI, PI)
		twist = wrapf(player.yaw - body_yaw, -PI, PI)
		if absf(twist) > TWIST_MAX:
			body_yaw = wrapf(player.yaw - signf(twist) * TWIST_MAX, -PI, PI)
	if teleported:
		_last_pos = pos
		_land_dip = 0.0
		move_blend = 0.0
		air_blend = 0.0
		speed = 0.0
	# 모델 공간(앞 +Z)의 움직임 방향: 몸을 yaw+PI만큼 돌려 두므로 거꾸로 돌려 읽는다.
	var local := Basis(Vector3.UP, body_yaw + PI).inverse() * Vector3(v.x, 0.0, v.z)
	if speed > 0.3:
		var d := Vector2(local.x, local.z).normalized()
		_dir = _dir.slerp(d, 1.0 - exp(-12.0 * delta)) if _dir.dot(d) > -0.5 else d
	var gait_speed := minf(speed, GAIT_SPEED_CAP)
	_speed = lerpf(_speed, gait_speed if on_floor else _speed, 1.0 - exp(-10.0 * delta))
	var cycle := clampf(STRIDE_BASE + _speed * STRIDE_PER_SPEED, STRIDE_RANGE.x, STRIDE_RANGE.y)
	if on_floor and not teleported:
		var moved := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length()
		gait_phase = fposmod(gait_phase + minf(moved, GAIT_SPEED_CAP * delta) / cycle, 1.0)
	elif not on_floor:
		# 공중에서는 다리를 천천히 이어 돌린다(착지할 때 끊기지 않게).
		gait_phase = fposmod(gait_phase + delta * 0.6, 1.0)
	_last_pos = pos
	var moving := on_floor and speed > 0.45
	move_blend = move_toward(move_blend, 1.0 if moving else 0.0, delta * (5.0 if moving else 3.5))
	run_blend = move_toward(run_blend, 1.0 if (player.sprinting and moving) else 0.0, delta * 4.0)
	var in_air := not on_floor and not player.is_mantling()
	air_blend = move_toward(air_blend, 1.0 if in_air else 0.0, delta * (6.0 if in_air else 12.0))
	if _was_air and on_floor and not teleported:
		_land_dip = clampf(_land_dip + 0.06, 0.0, 0.12)
	_was_air = in_air
	_land_dip = lerpf(_land_dip, 0.0, 1.0 - exp(-7.0 * delta))
	var eye := player.eye_height()
	crouch_blend = clampf((Player.STAND_EYE - eye) / (Player.STAND_EYE - Player.CROUCH_EYE), 0.0, 1.2)
	_slide_blend = move_toward(_slide_blend, 1.0 if player.is_sliding() else 0.0, delta * 8.0)
	# 카메라의 걷기 흔들림을 발 디딤에 맞춘다(몸이 꺼져 있으면 예전대로).
	if player.camera_rig:
		player.camera_rig.gait_phase = gait_phase if (enabled_in_settings() and move_blend > 0.05) else -1.0


## 걸음 한 주기(m): 속도에 따른 두 걸음 길이
func stride_cycle() -> float:
	return clampf(STRIDE_BASE + _speed * STRIDE_PER_SPEED, STRIDE_RANGE.x, STRIDE_RANGE.y)


func _pose(delta: float) -> void:
	var w := _width
	var eye_pos := player.head.global_position + Vector3.UP * player.camera_rig.position.y
	var feet := player.get_global_transform_interpolated().origin
	var body_basis := Basis(Vector3.UP, body_yaw + PI)
	var twist := wrapf(player.yaw - body_yaw, -PI, PI)
	global_transform = Transform3D(body_basis, feet)
	var down := clampf(-player.pitch / deg_to_rad(80.0), 0.0, 1.0)
	var run := run_blend * move_blend
	var crouch := clampf(crouch_blend, 0.0, 1.0)
	# 1) 몸통 자세: 골반 비틀기(옆걸음), 앞으로 숙임(달리기·웅크림), 숨쉬기
	var dir3 := Vector3(_dir.x, 0.0, _dir.y)
	var ang := atan2(_dir.x, _dir.y)
	var folded := ang
	if absf(folded) > PI * 0.5:
		folded = folded - signf(folded) * PI
	_pelvis_yaw = lerpf(_pelvis_yaw, clampf(folded * 0.55, -0.75, 0.75) * move_blend, 1.0 - exp(-8.0 * delta))
	var backward := clampf(-_dir.y, 0.0, 1.0) * move_blend
	var lean := deg_to_rad(4.0 * move_blend + 9.0 * run - 4.0 * backward + 24.0 * crouch - 14.0 * _slide_blend)
	# 아래를 볼 때는 덜 숙인다(숙일수록 골반이 뒤로 빠져 다리가 화면 밖으로 밀린다).
	lean *= 1.0 - 0.45 * down
	var breath := sin(_time * 1.7) * (1.0 - move_blend * 0.6)
	var step := sin(gait_phase * TAU)
	var g_root := Basis(Vector3.UP, _pelvis_yaw) * Basis(Vector3.RIGHT, lean * 0.6) \
		* Basis(Vector3.FORWARD, step * 0.05 * move_blend)
	var l_spine := Basis(Vector3.RIGHT, lean * 0.25 + breath * 0.01) * Basis(Vector3.UP, twist * 0.4 - _pelvis_yaw * 0.45 - step * 0.06 * move_blend)
	var l_chest := Basis(Vector3.RIGHT, lean * 0.15) * Basis(Vector3.UP, twist * 0.6 - _pelvis_yaw * 0.55 - step * 0.05 * move_blend)
	var g_spine := g_root * l_spine
	var g_chest := g_spine * l_chest
	# 2) 목 밑동을 카메라 아래에 두고 골반 자리를 거꾸로 구한다.
	var eye_local := global_transform.affine_inverse() * eye_pos
	var behind := lerpf(NECK_BEHIND.x, NECK_BEHIND.y, down) - 0.05 * crouch
	var neck_target := eye_local + Basis(Vector3.UP, twist) * Vector3(0.0, -NECK_BELOW_EYE - _land_dip * 0.5, -behind)
	var r_root: Vector3 = _rest[&"root"]
	var r_spine: Vector3 = _rest[&"spine"]
	var r_chest: Vector3 = _rest[&"chest"]
	var r_neck: Vector3 = _rest[&"neck"]
	var neck_off := g_root * (r_spine - r_root) + g_spine * (r_chest - r_spine) + g_chest * (r_neck - r_chest)
	var root_pos := neck_target - neck_off
	# 걷는 동안 골반이 좌우로 조금 흔들린다.
	root_pos += Basis(Vector3.UP, _pelvis_yaw) * Vector3(step * 0.018 * move_blend * (1.0 - run * 0.5), 0.0, 0.0)
	_set_pose(&"root", g_root, root_pos)
	_set_rot(&"spine", l_spine)
	_set_rot(&"chest", l_chest)
	skeleton.set_bone_pose_scale(_bones[&"chest"], Vector3(1.0 + breath * 0.008, 1.0, 1.0 + breath * 0.014))
	# 3) 다리
	_ray_tick += 1
	if _ray_tick % 3 == 0:
		_update_wall_limit(dir3)
	for side: StringName in [&"l", &"r"]:
		_leg(side, g_root, root_pos, dir3, down, delta)
	# 4) 그림자용 팔·머리
	_pose_shadow_arms(g_chest)
	_set_rot(&"neck", Basis(Vector3.RIGHT, -player.pitch * 0.35))
	_set_rot(&"head", Basis(Vector3.RIGHT, -player.pitch * 0.45))
	# 외투 자락이 허벅지를 반쯤 따라간다(다리가 천을 뚫지 않게).
	for side: StringName in [&"l", &"r"]:
		var thigh_q := skeleton.get_bone_pose_rotation(_bones[StringName("leg_upper_" + String(side))])
		var follow := Quaternion.IDENTITY.slerp(thigh_q, 0.5)
		# 너무 들리면(깊이 웅크림·무릎 올리기) 천이 판자처럼 솟지 않게 각을 줄인다.
		var lift_ang := follow.get_angle()
		if lift_ang > 0.5:
			follow = Quaternion.IDENTITY.slerp(follow, 0.5 / lift_ang)
		skeleton.set_bone_pose_rotation(_bones[StringName("skirt_" + String(side))], follow)


## 한 다리: 발 목표를 정하고 두 뼈 IK로 허벅지·정강이·발·발가락을 돌린다.
func _leg(side: StringName, g_root: Basis, root_pos: Vector3, dir3: Vector3, look_down: float, _delta: float) -> void:
	var down := clampf(look_down, 0.0, 1.0)
	var s := String(side)
	var upper := StringName("leg_upper_" + s)
	var lower := StringName("leg_lower_" + s)
	var foot := StringName("foot_" + s)
	var toe := StringName("toe_" + s)
	var r_root: Vector3 = _rest[&"root"]
	var r_up: Vector3 = _rest[upper]
	var r_lo: Vector3 = _rest[lower]
	var r_ft: Vector3 = _rest[foot]
	var hip := root_pos + g_root * (r_up - r_root)
	# 모델 -X(_l)가 오른발이다. 오른발은 위상 0에서, 왼발은 0.5에서 디딘다.
	var ph := fposmod(gait_phase + (0.0 if side == &"l" else 0.5), 1.0)
	var lateral := 1.0 if r_up.x > 0.0 else -1.0
	var crouch := clampf(crouch_blend, 0.0, 1.0)
	var run := run_blend * move_blend
	var pelvis := Basis(Vector3.UP, _pelvis_yaw)
	# 두 발 사이를 조금 벌리고(내려다볼 때 다리 사이 틈이 보이게) 발을 골반보다 조금 앞에 둔다.
	var spread := 0.118 * _width + 0.1 * crouch
	# 아래를 볼수록 발을 조금 더 앞에 둔다(실제로 발을 내려다볼 때 고개와 함께 몸이 앞으로 기우는 만큼).
	var base := Vector3(root_pos.x, 0.0, root_pos.z) + pelvis * Vector3(lateral * spread, 0.0, 0.08 + 0.1 * down - 0.07 * crouch)
	var foot_yaw := _pelvis_yaw * 0.8 + lateral * deg_to_rad(7.0 + 16.0 * crouch)
	# 서 있기: 발을 어깨너비로 디디고 몸무게를 조금씩 옮긴다.
	var idle := base + Vector3(0.0, ANKLE_HEIGHT, 0.0)
	# 걷기·달리기
	var cycle := stride_cycle()
	var duty := lerpf(0.6, 0.36, run)
	var travel := cycle * duty
	var along := 0.0
	var lift := 0.0
	var pitch := 0.0
	if ph < duty:
		var t := ph / duty
		along = lerpf(travel * 0.5, -travel * 0.5, t)
		# 디딤 끝에서 뒤꿈치를 들고 발끝으로 민다.
		pitch = smoothstep(0.65, 1.0, t) * deg_to_rad(lerpf(28.0, 42.0, run))
		# 뒤꿈치부터 닿는다.
		pitch -= (1.0 - smoothstep(0.0, 0.18, t)) * deg_to_rad(lerpf(14.0, 6.0, run))
	else:
		var t := (ph - duty) / (1.0 - duty)
		var e := smoothstep(0.0, 1.0, t)
		along = lerpf(-travel * 0.5, travel * 0.5, e)
		# 달리기는 뒤꿈치를 엉덩이 쪽으로 차올린다(처음에 높게).
		var h := lerpf(0.11, 0.34, run) * (1.0 - crouch * 0.5)
		lift = sin(pow(t, lerpf(1.0, 0.65, run)) * PI) * h
		# 달리기: 발이 앞으로 나올 때 무릎을 높이 끌어올린다.
		lift += run * 0.07 * sin(clampf((t - 0.3) / 0.7, 0.0, 1.0) * PI)
		pitch = lerpf(deg_to_rad(lerpf(30.0, 50.0, run)), deg_to_rad(-12.0), smoothstep(0.0, 0.9, t))
	# 달릴 때는 걸음 전체를 앞으로 당겨 발이 몸 앞으로 쭉 뻗어 나오게 한다(내려다보면 번갈아 앞으로 나오는 다리).
	along += travel * 0.16 * run
	along = minf(along, _wall_limit)
	var gait := base + dir3 * along + Vector3(0.0, ANKLE_HEIGHT + lift, 0.0)
	# 발끝으로 서면 발목이 올라간다.
	if pitch > 0.0:
		gait.y += sin(pitch) * 0.11
	var target := idle.lerp(gait, move_blend)
	var foot_pitch := pitch * move_blend
	# 발밑 높이(비탈·계단)
	target.y += float(_ground[side]) * (1.0 - air_blend)
	# 미끄러지기: 오른발을 앞으로 뻗고 왼발은 접어 끈다.
	if _slide_blend > 0.0:
		var slide_target := base + Vector3(0.0, ANKLE_HEIGHT, 0.0)
		if side == &"l":
			slide_target += Vector3(0.0, 0.02, 0.62)
		else:
			slide_target += Vector3(lateral * 0.06, 0.0, -0.2)
		target = target.lerp(slide_target, _slide_blend)
		foot_pitch = lerpf(foot_pitch, deg_to_rad(-30.0) if side == &"l" else deg_to_rad(55.0), _slide_blend)
	# 공중: 올라갈 때는 무릎을 당기고, 내려갈 때는 다리를 뻗어 땅을 찾는다(한쪽 다리가 조금 앞).
	if air_blend > 0.0:
		var vy := player.velocity.y
		var rising := clampf(vy / 6.0, 0.0, 1.0)
		var lead := 1.0 if side == &"l" else -1.0
		var tuck := hip + Vector3(0.0, -0.58, 0.16 * lead)
		var reach := hip + Vector3(0.0, -0.8, 0.1 * lead)
		var air_target := reach.lerp(tuck, rising)
		target = target.lerp(air_target, air_blend)
		foot_pitch = lerpf(foot_pitch, deg_to_rad(18.0 + 10.0 * lead), air_blend)
	# 난간 넘기: 무릎을 크게 당긴다.
	if player.is_mantling():
		target = hip + Vector3(0.0, -0.5, 0.25 if side == &"l" else 0.05)
	# 두 뼈 IK
	var l1 := r_up.distance_to(r_lo)
	var l2 := r_lo.distance_to(r_ft)
	var d := target - hip
	var dist := clampf(d.length(), 0.08, (l1 + l2) * 0.998)
	var dn := d.normalized() if d.length_squared() > 1e-6 else Vector3.DOWN
	var foot_pos := hip + dn * dist
	# 웅크리면 무릎을 바깥으로 벌린다(두 무릎 사이로 발과 땅이 보이게, 원통 두 개가 나란히 솟아 보이지 않게).
	var pole := pelvis * Vector3(lateral * (0.12 + 0.75 * crouch), 0.0, 1.0)
	pole = (pole - dn * pole.dot(dn)).normalized()
	var a := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var h2 := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var knee := hip + dn * a + pole * h2
	var g_thigh := _aim((r_lo - r_up).normalized(), knee - hip, pole)
	var g_shin := _aim((r_ft - r_lo).normalized(), foot_pos - knee, pole)
	var g_foot := Basis(Vector3.UP, foot_yaw) * Basis(Vector3.RIGHT, foot_pitch)
	_set_rot(upper, g_root.inverse() * g_thigh)
	_set_rot(lower, g_thigh.inverse() * g_shin)
	_set_rot(foot, g_shin.inverse() * g_foot)
	# 발끝으로 설 때 발가락은 땅에 붙은 채 꺾인다.
	_set_rot(toe, Basis(Vector3.RIGHT, -clampf(foot_pitch, 0.0, 0.8) * 0.9))
	# 발밑 광선: 지금 발 자리의 땅 높이(몸 원점 기준)
	if _ray_tick % 2 == (0 if side == &"l" else 1):
		_ground[side] = _probe_ground(Vector3(foot_pos.x, 0.0, foot_pos.z))


## rest_dir(쉬는 자세의 뼈 방향)을 new_dir로, 앞(+Z)을 pole 쪽으로 맞추는 회전(모델 공간)
static func _aim(rest_dir: Vector3, new_dir: Vector3, pole: Vector3) -> Basis:
	var y0 := rest_dir.normalized()
	var z0 := (Vector3.BACK - y0 * Vector3.BACK.dot(y0)).normalized()
	var b0 := Basis(y0.cross(z0), y0, z0)
	var y1 := new_dir.normalized()
	var z1 := pole - y1 * pole.dot(y1)
	if z1.length_squared() < 1e-6:
		z1 = Vector3.BACK - y1 * Vector3.BACK.dot(y1)
	z1 = z1.normalized()
	var b1 := Basis(y1.cross(z1), y1, z1)
	return b1 * b0.transposed()


## 그림자에 비치는 팔: 무기를 든 자세(총은 두 손을 앞으로, 근접 무기는 오른손만), 달릴 때는 흔든다.
func _pose_shadow_arms(_g_chest: Basis) -> void:
	var swing := sin(gait_phase * TAU) * move_blend
	var gun := player.weapons != null and player.weapons.current_gun() != null
	# 모델 -X(_l)가 오른팔
	var right := Basis(Vector3.RIGHT, deg_to_rad(-55.0)) * Basis(Vector3.FORWARD, deg_to_rad(-12.0))
	var left := Basis(Vector3.RIGHT, deg_to_rad(-50.0 if gun else 25.0 * swing * (0.5 + run_blend))) \
		* Basis(Vector3.FORWARD, deg_to_rad(10.0))
	if not gun:
		right = Basis(Vector3.RIGHT, deg_to_rad(-30.0 - 25.0 * swing * (0.5 + run_blend)))
	_set_rot(&"arm_upper_l", right)
	_set_rot(&"arm_lower_l", Basis(Vector3.RIGHT, deg_to_rad(-55.0)))
	_set_rot(&"arm_upper_r", left)
	_set_rot(&"arm_lower_r", Basis(Vector3.RIGHT, deg_to_rad(-60.0 if gun else -35.0)))


## 진행 방향으로 벽이 가까우면 발을 그만큼만 내딛는다(벽을 뚫고 보이지 않게).
func _update_wall_limit(dir3: Vector3) -> void:
	_wall_limit = 9.0
	if move_blend <= 0.01 or not is_inside_tree():
		return
	var from := global_transform * Vector3(0.0, 0.3, 0.0)
	var to := global_transform * (Vector3(0.0, 0.3, 0.0) + dir3 * 0.9)
	var q := PhysicsRayQueryParameters3D.create(from, to, CombatLayers.WORLD, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var p: Vector3 = hit.position
		_wall_limit = maxf(from.distance_to(p) - 0.14, 0.0)


## 몸 원점 기준 그 자리의 땅 높이(못 찾으면 0). 너무 높거나 낮은 것은 무시한다.
func _probe_ground(local_xz: Vector3) -> float:
	if not is_inside_tree() or not player.is_on_floor():
		return 0.0
	var world := global_transform * (local_xz + Vector3.UP * 0.5)
	var q := PhysicsRayQueryParameters3D.create(world, world + Vector3.DOWN * 1.0, CombatLayers.WORLD, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	var p: Vector3 = hit.position
	return clampf(p.y - global_position.y, -0.35, 0.35)


func _set_rot(bone: StringName, b: Basis) -> void:
	var i: int = _bones.get(bone, -1)
	if i >= 0:
		skeleton.set_bone_pose_rotation(i, b.orthonormalized().get_rotation_quaternion())


func _set_pose(bone: StringName, b: Basis, model_pos: Vector3) -> void:
	var i: int = _bones.get(bone, -1)
	if i >= 0:
		skeleton.set_bone_pose_rotation(i, b.orthonormalized().get_rotation_quaternion())
		skeleton.set_bone_pose_position(i, model_pos)
