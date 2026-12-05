@tool
class_name RegionPortal
extends Interactable
## 지역을 잇는 보스 포탈. 앞 지역의 보스를 쓰러뜨리면 보스 전장에 생긴다(늪턱 구렁 → 세디아).
## 보이는지와 탈 수 있는지는 늘 같고, 한 함수(is_open_for)로만 묻는다:
##  - 그 보스를 쓰러뜨린 캐릭터에게만 보이고 그 캐릭터만 탈 수 있다(예전에 쓰러뜨린 저장 포함).
##  - 쓰러뜨린 적이 없는 캐릭터에게는 모양·빛·소리·이름표·상호작용 판정이 하나도 없다(무슨 행동을 해도 보이지도 타지지도 않는다).
## 지금은 싱글플레이라 화면의 플레이어(이 캐릭터의 저장 기록)를 기준으로 보인다. 멀티플레이가 되면 보는 사람마다
## is_open_for(그 플레이어)로 보일지 정하고, 탈 때도 같은 함수로 확인하면 된다.

signal used(player: Player, portal: RegionPortal)

## 열쇠가 되는 보스(이 보스를 쓰러뜨린 기록이 있어야 한다)
@export var required_boss: StringName = &""
## 이 포탈이 데려가는 지역(RegionDB)
@export var destination: StringName = &""

var _visual: Node3D
var _shape: CollisionShape3D
var _ring_mat: StandardMaterial3D
var _veil_mat: StandardMaterial3D
var _light: OmniLight3D
var _spin: Node3D
var _t: float = 0.0
## 마지막으로 보이게 한 상대(화면의 플레이어)
var _shown_for: Node = null
var _open := false


## 이 플레이어가 이 포탈을 볼 수 있고 탈 수 있는지(보이는 것과 타는 것을 한 함수로 묻는다).
func is_open_for(viewer: Node) -> bool:
	return can_pass(viewer, required_boss)


## 포탈 규칙: 플레이어이고, 열쇠 보스를 쓰러뜨린 기록이 있어야 한다(열쇠가 없는 포탈은 누구나).
static func can_pass(viewer: Node, boss_id: StringName) -> bool:
	if viewer == null or not is_instance_valid(viewer) or not (viewer is Player):
		return false
	if boss_id == &"":
		return true
	return (viewer as Player).has_defeated_boss(boss_id)


func _build() -> void:
	var dest_name := RegionDB.region_name(destination)
	prompt = "포탈을 탄다 · %s%s 간다" % [dest_name, ro_particle(dest_name)]
	label_text = "%s 포탈" % dest_name
	_visual = Node3D.new()
	_visual.name = "PortalVisual"
	_add_internal(_visual)
	var col := portal_color(destination)
	# 돌 문틀: 땅에 박힌 두 기둥과 위를 잇는 둥근 고리
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.46, 0.4)
	stone.roughness = 0.9
	for side: float in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		post.mesh = box(Vector3(0.45, 2.4, 0.5))
		post.material_override = stone
		post.position = Vector3(side * 1.55, 1.2, 0)
		_visual.add_child(post)
	_spin = Node3D.new()
	_spin.position = Vector3(0, 2.15, 0)
	_visual.add_child(_spin)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.45
	tm.outer_radius = 1.72
	tm.rings = 48
	tm.ring_segments = 10
	ring.mesh = tm
	ring.rotation = Vector3(PI * 0.5, 0, 0)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = col.darkened(0.2)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = col
	_ring_mat.emission_energy_multiplier = 2.2
	_ring_mat.roughness = 0.4
	ring.material_override = _ring_mat
	_spin.add_child(ring)
	# 소용돌이 막: 반투명하게 빛나는 원판(천천히 돈다)
	var veil := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.45
	cm.bottom_radius = 1.45
	cm.height = 0.04
	cm.radial_segments = 40
	veil.mesh = cm
	veil.rotation = Vector3(PI * 0.5, 0, 0)
	_veil_mat = StandardMaterial3D.new()
	_veil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_veil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_veil_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_veil_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_veil_mat.albedo_color = Color(col, 0.45)
	veil.material_override = _veil_mat
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spin.add_child(veil)
	# 빛 알갱이
	var ps := CPUParticles3D.new()
	ps.amount = 40
	ps.lifetime = 1.6
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	ps.emission_ring_radius = 1.5
	ps.emission_ring_inner_radius = 0.2
	ps.emission_ring_height = 0.1
	ps.emission_ring_axis = Vector3(0, 0, 1)
	ps.direction = Vector3(0, 0, 1)
	ps.spread = 30.0
	ps.gravity = Vector3(0, 0.3, 0)
	ps.initial_velocity_min = 0.2
	ps.initial_velocity_max = 0.6
	ps.scale_amount_min = 0.5
	ps.scale_amount_max = 1.2
	var sm := SphereMesh.new()
	sm.radius = 0.03
	sm.height = 0.06
	sm.radial_segments = 6
	sm.rings = 3
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = col.lightened(0.4)
	sm.material = pm
	ps.mesh = sm
	_spin.add_child(ps)
	_light = OmniLight3D.new()
	_light.light_color = col
	_light.light_energy = 2.0
	_light.omni_range = 9.0
	_light.position = Vector3(0, 2.1, 0.6)
	_visual.add_child(_light)
	var l := Label3D.new()
	l.text = label_text
	l.position = Vector3(0, 4.3, 0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 52
	l.pixel_size = 0.005
	l.outline_size = 12
	l.modulate = col.lightened(0.5)
	_visual.add_child(l)
	# 상호작용 판정: 문 안쪽(가까이 가서 E)
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.2, 3.6, 2.4)
	_shape.shape = bs
	_shape.position = Vector3(0, 1.8, 0)
	_add_internal(_shape)
	_apply_open(false)


## 이름 뒤에 붙는 조사 "로/으로"(받침이 있으면 "으로", ㄹ 받침과 받침 없음은 "로")
static func ro_particle(word: String) -> String:
	if word.is_empty():
		return "로"
	var code := word.unicode_at(word.length() - 1)
	if code < 0xAC00 or code > 0xD7A3:
		return "로"
	var jong := (code - 0xAC00) % 28
	return "로" if jong == 0 or jong == 8 else "으로"


## 목적지별 빛깔: 세디아는 모래빛 금색, 퍼시 외곽권은 숲빛 청록
static func portal_color(dest: StringName) -> Color:
	return Color(1.0, 0.72, 0.3) if dest == RegionDB.SEDIA else Color(0.35, 0.95, 0.75)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	refresh_for(_local_viewer())
	if not _open:
		return
	_t += delta
	if _spin:
		_spin.rotation.z = _t * 0.6
	if _veil_mat:
		_veil_mat.albedo_color.a = 0.38 + 0.1 * sin(_t * 2.3)


## 화면을 보는 플레이어(싱글플레이에서는 하나)
func _local_viewer() -> Node:
	if not is_inside_tree():
		return null
	var players := get_tree().get_nodes_in_group(&"player")
	return players[0] if not players.is_empty() else null


## 보는 사람에 맞춰 보이기·판정을 켜고 끈다.
func refresh_for(viewer: Node) -> void:
	_shown_for = viewer
	var open := is_open_for(viewer)
	if open != _open:
		_apply_open(open)


func _apply_open(open: bool) -> void:
	_open = open
	if _visual:
		_visual.visible = open
	# 닫혀 있으면 상호작용 광선에도 걸리지 않는다(안내 문구도 뜨지 않는다).
	collision_layer = CombatLayers.INTERACTABLE if open else 0
	monitorable = open
	if _shape:
		_shape.disabled = not open


## 지금 보이는지(화면의 플레이어 기준)
func is_shown() -> bool:
	return _open


func get_prompt(_player: Node) -> String:
	return prompt


## 열쇠가 없는 플레이어에게는 아무 일도 일어나지 않는다(알림도 없다). 탈 수 있으면 used 신호.
func interact(player: Node) -> void:
	if not is_open_for(player):
		return
	used.emit(player, self)
	interacted.emit(player)


## 포탈 앞(도착한 사람이 서는 곳): 포탈을 등지고 앞을 본다.
func exit_transform() -> Transform3D:
	var fwd := global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.BACK
	var pos := global_position + fwd * 3.2 + Vector3.UP * 0.1
	return Transform3D(Basis(Vector3.UP, atan2(-fwd.x, -fwd.z)), pos)
