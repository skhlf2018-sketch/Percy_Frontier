class_name HopPad
extends StaticBody3D
## 8지역 「좌표가 튀는 발판」의 발판 하나: 두 자리(A·B) 사이를 BugLayout.HOP_PERIOD초마다 한 번에 튄다(미끄러지지 않고 좌표가 바뀐다).
## 공정하게: 튀기 BugLayout.HOP_PREVIEW초 전부터 다음 자리에 희미한 윤곽이 보이고(깜빡이지 않는다), 모든 발판이 같은 박자다.
## 서 있는 발판은 한 박자 더 남는다(수석: 완벽한 입력이 아니면 꼭대기에 못 오르던 것을 고침): 박자가 바뀔 때 사람이 위에 있으면
## 그 발판만 이번 한 번은 튀지 않고 기다린다(그때는 윤곽도 안 보인다 — 윤곽은 진짜로 튈 때만 보인다). 다음 박자에 다른 발판이
## 돌아오면 다시 같은 박자가 되고, 그 사람이 계속 서 있으면 그다음 박자에는 튄다(내려섰다 다시 올라서면 다시 한 박자를 기다려 준다).
## 기다려 주는 동안에는 발판 윗면 둘레에 초록 틀과 「한 박자 기다림」 글씨가 보인다(선임 — 깜빡이지 않고 켜졌다 꺼질 뿐).
## 사람이 내려서면 기다리던 발판은 곧바로 같은 박자 자리로 돌아간다. 발판이 튀어 떠나면 위에 선 사람은 떨어진다(바닥이라 다치지 않는다).

## 위에 선 사람으로 치는 높이(발판 윗면 위로 이만큼까지 — 제자리에서 뛰어도 서 있는 것으로 본다)와 가장자리 여유(몸 반지름)
const RIDE_HEIGHT := 2.6
const RIDE_MARGIN := 0.35

var spot_a := Vector3.ZERO
var spot_b := Vector3.ZERO
## 지금 B 자리에 있는지
var at_b: bool = false
## 박자 시계(지역이 넘겨준다 — 모든 발판이 같은 시계를 쓴다)
var clock: float = 0.0
## 사람이 위에 있어 박자를 한 번 건너뛰고 기다리는 중인지
var held: bool = false

var _mesh: MeshInstance3D
var _ghost: MeshInstance3D
## 기다려 주는 중 표시(윗면 둘레 초록 틀 + 글씨)
var _wait_mark: Node3D
## 박자가 말하는 자리(지난번에 본 것)
var _beat_b: bool = false
## 이번에 올라선 사람에게 한 박자를 더 기다려 줄 수 있는지(기다려 주면 쓰고, 내려서면 다시 생긴다)
var _grace: bool = true


func setup(a: Vector3, b: Vector3) -> HopPad:
	spot_a = a
	spot_b = b
	collision_layer = CombatLayers.WORLD
	collision_mask = 0
	var size := Vector3(BugLayout.HOP_PAD_SIZE, 0.4, BugLayout.HOP_PAD_SIZE)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = Vector3(0, -0.2, 0)
	add_child(cs)
	_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	_mesh.mesh = bm
	_mesh.position = Vector3(0, -0.2, 0)
	_mesh.material_override = BugModels.material(BugModels.Look.CHECKER)
	add_child(_mesh)
	_ghost = MeshInstance3D.new()
	_ghost.mesh = bm
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.85, 0.85, 0.9, 0.22)
	_ghost.material_override = gm
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.top_level = true
	_ghost.visible = false
	add_child(_ghost)
	_build_wait_mark()
	position = a
	return self


## 기다려 주는 중 표시: 발판 윗면 둘레의 초록 틀(살짝 떠 있다)과 그 위의 짧은 글씨
func _build_wait_mark() -> void:
	_wait_mark = Node3D.new()
	_wait_mark.name = "WaitMark"
	_wait_mark.visible = false
	add_child(_wait_mark)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.45, 1.0, 0.55)
	var s := BugLayout.HOP_PAD_SIZE
	var t := 0.1
	for i in 4:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(s, 0.05, t) if i < 2 else Vector3(t, 0.05, s)
		m.mesh = bm
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sgn := -1.0 if i % 2 == 0 else 1.0
		m.position = Vector3(0, 0.03, sgn * (s - t) * 0.5) if i < 2 else Vector3(sgn * (s - t) * 0.5, 0.03, 0)
		_wait_mark.add_child(m)
	var l := Label3D.new()
	l.text = "한 박자 기다림"
	l.font_size = 40
	l.pixel_size = 0.0028
	l.outline_size = 8
	l.modulate = Color(0.55, 1.0, 0.62)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	# 발밑 앞쪽 가장자리 위에 작게(위에 선 사람의 시야를 가리지 않게)
	l.position = Vector3(0, 0.3, -s * 0.5 + 0.2)
	_wait_mark.add_child(l)


## 기다려 주는 중 표시가 보이는지(시험용)
func wait_mark_shown() -> bool:
	return _wait_mark != null and _wait_mark.visible


## 박자 시계가 말하는 자리(B면 true)
static func beat_says_b(t: float) -> bool:
	return int(floor(t / BugLayout.HOP_PERIOD)) % 2 == 1


## 지금 자리(지역 좌표 — 발판을 담은 노드는 원점에 있다)
func spot() -> Vector3:
	return spot_b if at_b else spot_a


## rider(발 위치)가 이 발판 위에 서 있는지(제자리에서 뛰는 중도 포함)
func carries(rider: Node3D) -> bool:
	if rider == null or not is_instance_valid(rider) or not rider.is_inside_tree():
		return false
	if rider is Player and not (rider as Player).alive:
		return false
	var here := spot()
	var feet := rider.global_position
	var half := BugLayout.HOP_PAD_SIZE * 0.5 + RIDE_MARGIN
	if absf(feet.x - here.x) > half or absf(feet.z - here.z) > half:
		return false
	return feet.y >= here.y - 0.25 and feet.y <= here.y + RIDE_HEIGHT


## 박자 시계로 자리를 정한다. rider가 위에 서 있으면 한 박자 더 기다려 준다. 자리가 바뀌었으면 true.
func update_clock(t: float, rider: Node3D = null) -> bool:
	clock = t
	var beat_b := beat_says_b(t)
	var flipped := beat_b != _beat_b
	_beat_b = beat_b
	var riding := carries(rider)
	var changed := false
	if at_b == beat_b:
		held = false
	elif flipped and riding and _grace and not held:
		# 박자가 바뀌는 순간 사람이 위에 있다: 이번 한 번은 튀지 않고 기다린다.
		_grace = false
		held = true
	elif not held or not riding:
		at_b = beat_b
		held = false
		position = spot()
		changed = true
	if not riding:
		_grace = true
	if _wait_mark:
		_wait_mark.visible = held
	if _ghost and is_inside_tree():
		var left := BugLayout.HOP_PERIOD - fmod(t, BugLayout.HOP_PERIOD)
		_ghost.visible = left <= BugLayout.HOP_PREVIEW and will_hop_next(riding)
		# 자리(spot)는 지역 좌표다(발판을 담은 노드는 원점에 있다).
		_ghost.global_position = (spot_a if at_b else spot_b) + Vector3(0, -0.2, 0)
	return changed


## 다음 박자에 진짜로 튀는지: 같은 박자에 있고, 위에 선 사람을 기다려 주지 않을 때(기다려 줄 때는 윤곽을 보이지 않는다).
func will_hop_next(riding: bool) -> bool:
	if at_b != _beat_b:
		return false
	return not (riding and _grace)


## 다음 자리 윤곽이 보이는지(시험용)
func preview_shown() -> bool:
	return _ghost != null and _ghost.visible
