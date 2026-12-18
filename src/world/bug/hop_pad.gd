class_name HopPad
extends StaticBody3D
## 8지역 「좌표가 튀는 발판」의 발판 하나: 두 자리(A·B) 사이를 BugLayout.HOP_PERIOD초마다 한 번에 튄다(미끄러지지 않고 좌표가 바뀐다).
## 공정하게: 튀기 BugLayout.HOP_PREVIEW초 전부터 다음 자리에 희미한 윤곽이 보이고(깜빡이지 않는다), 모든 발판이 같은 박자다.
## 발판이 튀어 떠나면 위에 선 사람은 떨어진다(바닥이라 다치지 않는다).

var spot_a := Vector3.ZERO
var spot_b := Vector3.ZERO
## 지금 B 자리에 있는지
var at_b: bool = false
## 박자 시계(지역이 넘겨준다 — 모든 발판이 같은 시계를 쓴다)
var clock: float = 0.0

var _mesh: MeshInstance3D
var _ghost: MeshInstance3D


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
	position = a
	return self


## 박자 시계로 자리를 정한다. 자리가 바뀌었으면 true.
func update_clock(t: float) -> bool:
	clock = t
	var want_b := int(floor(t / BugLayout.HOP_PERIOD)) % 2 == 1
	var changed := want_b != at_b
	if changed:
		at_b = want_b
		position = spot_b if at_b else spot_a
	if _ghost and is_inside_tree():
		var left := BugLayout.HOP_PERIOD - fmod(t, BugLayout.HOP_PERIOD)
		_ghost.visible = left <= BugLayout.HOP_PREVIEW
		# 자리(spot)는 지역 좌표다(발판을 담은 노드는 원점에 있다).
		_ghost.global_position = (spot_a if at_b else spot_b) + Vector3(0, -0.2, 0)
	return changed


## 다음 자리 윤곽이 보이는지(시험용)
func preview_shown() -> bool:
	return _ghost != null and _ghost.visible
