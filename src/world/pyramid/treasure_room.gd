class_name TreasureRoom
extends Node3D
## 보물상자 방(대피라미드 미로 중간, 문 하나). 방 안쪽 구석의 보물상자는 미믹(ChestMimic)이다.
## - 플레이어가 방에 들어와 미믹이 깨어나는 순간(조우) 들어온 문이 철창으로 잠긴다. 미믹을 쓰러뜨려야 열린다.
## - 밖에서 쏘아 깨우면(플레이어가 방 밖에 있으면) 잠그지 않는다. 미믹이 문 밖으로 쫓아 나온다.
## - 쓰러지거나 쉬면 미믹이 다시 상자인 척하고(야외 무리와 같은 규칙) 철창은 열린다.

signal locked
signal unlocked

const GATE_TIME := 0.35
const BAR_GAP := 0.26
const IRON := Color(0.34, 0.28, 0.24)

var index: int = 0
## 방 안(x, z)
var rect := Rect2()
## 문 가운데(벽 두께의 가운데, 바닥 높이)와 방 안에서 바깥을 보는 방향
var door_center := Vector3.ZERO
var door_normal := Vector3.BACK
var chest_point := Vector3.ZERO
var group: EncounterGroup
var mimic: Enemy = null
var is_locked: bool = false

var _gate_body: StaticBody3D
var _bars: Node3D
var _gate_t: float = 0.0


func setup(i: int, room_rect: Rect2, door_at: Vector3, out_dir: Vector3, chest_at: Vector3) -> void:
	index = i
	name = "TreasureRoom%d" % i
	rect = room_rect
	door_center = door_at
	door_normal = out_dir.normalized()
	chest_point = chest_at


func _ready() -> void:
	_build_gate()
	group = EncounterGroup.new()
	group.name = "Mimic%d" % index
	group.mix = [[&"chest_mimic", 1]]
	group.spread = 0.0
	group.drop_height = 1.5
	group.position = chest_point
	add_child(group)
	_apply_gate(0.0)


## 플레이어가 방 안에 있는지(문턱은 안에 들지 않는다)
func player_inside(p: Node3D) -> bool:
	return p != null and rect.grow(-0.4).has_point(Vector2(p.global_position.x, p.global_position.z))


func lock() -> void:
	if is_locked:
		return
	is_locked = true
	_gate_body.collision_layer = CombatLayers.WORLD
	Sfx.play_at(&"anvil_strike", door_center + Vector3.UP * 2.0, 4.0, 0.6)
	Sfx.play_at(&"wall_crash", door_center + Vector3.UP * 1.0, 0.0, 1.3)
	GameEvents.notify("철창이 내려왔다! 미믹을 쓰러뜨려야 방을 나갈 수 있다", GameEvents.NoticeKind.WARNING)
	locked.emit()


func unlock() -> void:
	if not is_locked:
		return
	is_locked = false
	_gate_body.collision_layer = 0
	Sfx.play_at(&"anvil_strike", door_center + Vector3.UP * 2.0, 0.0, 0.9)
	unlocked.emit()


func _process(delta: float) -> void:
	_watch()
	if is_locked and (mimic == null or not is_instance_valid(mimic) or not mimic.is_alive() \
			or (mimic is ChestMimic and (mimic as ChestMimic).disguised)):
		var killed := mimic != null and is_instance_valid(mimic) and not mimic.is_alive()
		unlock()
		if killed:
			GameEvents.notify("미믹을 쓰러뜨렸다 — 철창이 올라간다", GameEvents.NoticeKind.INFO)
	var want := 1.0 if is_locked else 0.0
	if not is_equal_approx(_gate_t, want):
		_apply_gate(move_toward(_gate_t, want, delta / GATE_TIME))


## 무리가 새로 만든 미믹을 찾아 신호를 잇고 문 쪽을 보게 한다.
func _watch() -> void:
	if group == null or group.members.is_empty():
		return
	var m: Enemy = group.members[0]
	if m == mimic or not is_instance_valid(m):
		return
	mimic = m
	var to_door := door_center - m.global_position
	m.rotation.y = atan2(-to_door.x, -to_door.z)
	m.home_yaw = m.rotation.y
	if m.has_signal(&"revealed"):
		m.connect(&"revealed", _on_revealed)


func _on_revealed(p: Player) -> void:
	if player_inside(p):
		lock()


# --- 철창 ---

func _build_gate() -> void:
	var along := Vector3(-door_normal.z, 0.0, door_normal.x)
	var basis := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	_gate_body = StaticBody3D.new()
	_gate_body.name = "Gate"
	_gate_body.collision_layer = 0
	_gate_body.collision_mask = 0
	_gate_body.transform = Transform3D(basis, door_center)
	add_child(_gate_body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(PyramidLayout.DOOR_W, PyramidLayout.DOOR_H, 0.35)
	cs.shape = bs
	cs.position = Vector3(0, PyramidLayout.DOOR_H * 0.5, 0)
	_gate_body.add_child(cs)
	_bars = Node3D.new()
	_bars.name = "Bars"
	_gate_body.add_child(_bars)
	# 녹슨 쇠: 붉은 녹 얼룩이 앉은 거친 쇠(횃불빛에 창살 하나하나가 드러나게 너무 검지 않게)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = IRON
	mat.metallic = 0.6
	mat.roughness = 0.55
	mat.normal_enabled = true
	mat.normal_texture = CreatureMaterials.normal_texture(&"rust")
	mat.normal_scale = 0.9
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(3, 3, 3)
	mat.detail_enabled = true
	mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
	mat.detail_albedo = MeshKit._grime_texture()
	var n := int(PyramidLayout.DOOR_W / BAR_GAP)
	var w := float(n - 1) * BAR_GAP
	for i in n:
		var bar := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.042
		cm.bottom_radius = 0.042
		cm.height = PyramidLayout.DOOR_H + 0.4
		cm.radial_segments = 10
		bar.mesh = cm
		bar.material_override = mat
		bar.position = Vector3(-w * 0.5 + i * BAR_GAP, (PyramidLayout.DOOR_H + 0.4) * 0.5, 0)
		_bars.add_child(bar)
		# 끝이 뾰족한 창살
		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.0
		tm.bottom_radius = 0.06
		tm.height = 0.22
		tm.radial_segments = 6
		tip.mesh = tm
		tip.material_override = mat
		tip.rotation.x = PI
		tip.position = Vector3(bar.position.x, -0.08, 0)
		_bars.add_child(tip)
	for y: float in [0.7, 1.9, 3.1, PyramidLayout.DOOR_H + 0.3]:
		var top := y > 3.5
		var rail := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w + 0.16, 0.16 if top else 0.08, 0.14 if top else 0.1)
		rail.mesh = bm
		rail.material_override = mat
		rail.position = Vector3(0, y, 0)
		_bars.add_child(rail)
		# 가로대의 징(창살과 만나는 자리마다)
		for i in range(0, n, 2):
			var rv := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.03
			sm.height = 0.04
			sm.radial_segments = 8
			sm.rings = 4
			rv.mesh = sm
			rv.material_override = mat
			rv.position = Vector3(-w * 0.5 + i * BAR_GAP, y, 0.055 if not top else 0.075)
			_bars.add_child(rv)


## 0이면 열림(상인방 위로 올라가 숨는다), 1이면 닫힘
func _apply_gate(t: float) -> void:
	_gate_t = t
	if _bars:
		_bars.position.y = (1.0 - ease(t, 0.4)) * (PyramidLayout.DOOR_H + 0.6)
		_bars.visible = t > 0.001
