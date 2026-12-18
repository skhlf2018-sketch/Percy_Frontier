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

const VEIL_SHADER := preload("res://assets/shaders/portal_veil.gdshader")

## 열쇠가 되는 보스(이 보스를 쓰러뜨린 기록이 있어야 한다)
@export var required_boss: StringName = &""
## 이 포탈이 데려가는 지역(RegionDB)
@export var destination: StringName = &""
## 문틀 모양: &"" 돌 문틀(사막·숲), &"tech" 강철과 네온 문틀(4지역 포르스 시티·기계성 안의 포탈),
## &"brick" 알록달록한 블록 문틀(5지역 파레고 안의 포탈)
@export var frame_style: StringName = &""

var _visual: Node3D
var _shape: CollisionShape3D
var _ring_mat: StandardMaterial3D
var _veil_mat: ShaderMaterial
var _pool_mat: ShaderMaterial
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
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = col.darkened(0.2)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = col
	_ring_mat.emission_energy_multiplier = 2.2
	_ring_mat.roughness = 0.4
	_build_frame(col)
	_spin = Node3D.new()
	_spin.position = Vector3(0, 2.15, 0)
	_visual.add_child(_spin)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.48
	tm.outer_radius = 1.64
	tm.rings = 48
	tm.ring_segments = 10
	ring.mesh = tm
	ring.rotation = Vector3(PI * 0.5, 0, 0)
	ring.material_override = _ring_mat
	_spin.add_child(ring)
	# 소용돌이 막: 가운데로 감겨 드는 빛의 소용돌이(portal_veil.gdshader). 돌지 않는 자리에 두고 무늬가 스스로 돈다.
	var veil := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(3.0, 3.0)
	veil.mesh = qm
	veil.position = Vector3(0, 2.15, 0)
	_veil_mat = ShaderMaterial.new()
	_veil_mat.shader = VEIL_SHADER
	_veil_mat.set_shader_parameter(&"color", col)
	veil.material_override = _veil_mat
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(veil)
	# 발밑의 빛 웅덩이
	var pool := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(5.0, 5.0)
	pool.mesh = pq
	pool.rotation = Vector3(-PI * 0.5, 0, 0)
	pool.position = Vector3(0, 0.33, 0)
	_pool_mat = ShaderMaterial.new()
	_pool_mat.shader = VEIL_SHADER
	_pool_mat.set_shader_parameter(&"color", col)
	_pool_mat.set_shader_parameter(&"ground", 1.0)
	pool.material_override = _pool_mat
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(pool)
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
	l.position = Vector3(0, 6.0 if frame_style == &"brick" else 5.1, 0)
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


## 돌 문틀: 두 단의 둥근 받침, 돌을 쌓은 두 기둥, 고리를 감싸는 아치 돌(가운데 쐐기돌), 기둥 앞면에 빛나는 새김 글자.
## 사막(세디아) 쪽 포탈은 모래 빛 사암에 모래가 쌓였고, 퍼시 외곽권 쪽은 이끼 낀 회색 돌이다.
func _build_frame(col: Color) -> void:
	if frame_style == &"tech":
		_build_tech_frame(col)
		return
	if frame_style == &"brick":
		_build_brick_frame(col)
		return
	var in_desert := destination != RegionDB.SEDIA and destination != RegionDB.PYRAMID
	var stone_col := Color(0.84, 0.74, 0.6) if in_desert else Color(0.56, 0.53, 0.48)
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	b.default_bevel = 0.05
	var rng := RandomNumberGenerator.new()
	rng.seed = 7719
	var tint := func(c: Color) -> Color:
		var k := 1.0 + rng.randf_range(-0.07, 0.07)
		return Color(c.r * k, c.g * k, c.b * k)
	# 받침: 두 단의 둥근 돌 단
	b.frustum(Vector3(0, -0.2, 0), Vector3(0, 0.14, 0), 2.6, 2.5, 20, stone_col.darkened(0.08))
	b.frustum(Vector3(0, 0.14, 0), Vector3(0, 0.3, 0), 2.15, 2.08, 20, stone_col)
	# 기둥: 돌 네 개를 쌓고 머리돌을 얹었다(조금씩 어긋나 있다).
	var runes := MeshKit.Builder.new()
	for side: float in [-1.0, 1.0]:
		var y := 0.3
		for k in 4:
			var h := 0.52 + rng.randf_range(-0.05, 0.05)
			b.box(Vector3(side * 2.02 + rng.randf_range(-0.02, 0.02), y + h * 0.5, 0), Vector3(0.62 - k * 0.03, h - 0.02, 0.66),
				tint.call(stone_col), Basis(Vector3.UP, rng.randf_range(-0.04, 0.04)))
			# 앞뒤 면에 새긴 빛 글자
			for face: float in [-1.0, 1.0]:
				runes.box(Vector3(side * 2.02, y + h * 0.5, face * 0.335), Vector3(0.16, 0.24, 0.02), col, Basis.IDENTITY)
			y += h
		b.box(Vector3(side * 2.02, y + 0.14, 0), Vector3(0.8, 0.28, 0.8), tint.call(stone_col.darkened(0.04)), Basis.IDENTITY)
	# 아치 돌: 고리 바깥을 반원으로 감싼다.
	var c := Vector3(0, 2.15, 0)
	var n := 9
	for i in n:
		var a := PI * (float(i) + 0.5) / n
		var dir := Vector3(cos(a), sin(a), 0)
		var keystone := i == n / 2
		var size := Vector3(0.5 if not keystone else 0.62, 0.62 if not keystone else 0.78, 0.6 if not keystone else 0.72)
		b.box(c + dir * (1.98 + (0.06 if keystone else 0.0)), size, tint.call(stone_col), Basis(Vector3.BACK, a - PI * 0.5))
	var frame := MeshInstance3D.new()
	frame.name = "Frame"
	frame.mesh = b.commit()
	frame.material_override = DesertProps.material(&"carved") if in_desert else StructureKit.material(&"stone")
	if is_inside_tree():
		frame.set_instance_shader_parameter(&"ground_y", global_position.y)
	_visual.add_child(frame)
	var rune_mi := MeshInstance3D.new()
	rune_mi.mesh = runes.commit()
	rune_mi.material_override = _ring_mat
	rune_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(rune_mi)


## 강철 문틀(포르스 시티): 둥근 강철 받침, 각진 두 기둥과 고리를 감싸는 팔각 테, 기둥 앞면의 빛나는 띠.
func _build_tech_frame(col: Color) -> void:
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	b.default_bevel = 0.04
	var steel := Color(0.22, 0.23, 0.26)
	b.frustum(Vector3(0, -0.2, 0), Vector3(0, 0.18, 0), 2.6, 2.5, 8, steel)
	b.frustum(Vector3(0, 0.18, 0), Vector3(0, 0.3, 0), 2.1, 2.1, 8, steel.lightened(0.08))
	var strips := MeshKit.Builder.new()
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(side * 2.02, 2.2, 0), Vector3(0.5, 4.0, 0.62), steel)
		b.box(Vector3(side * 2.02, 4.35, 0), Vector3(0.7, 0.3, 0.75), steel.lightened(0.05))
		for face: float in [-1.0, 1.0]:
			strips.box(Vector3(side * 2.02, 2.2, face * 0.32), Vector3(0.1, 3.4, 0.02), col)
	var c := Vector3(0, 2.15, 0)
	for i in 8:
		var a := TAU * (float(i) + 0.5) / 8.0
		var dir := Vector3(cos(a), sin(a), 0)
		b.box(c + dir * 1.9, Vector3(1.5, 0.3, 0.5), steel.lightened(0.04), Basis(Vector3.BACK, a + PI * 0.5))
	var frame := MeshInstance3D.new()
	frame.name = "Frame"
	frame.mesh = b.commit()
	frame.material_override = CityKit.metal_material()
	_visual.add_child(frame)
	var rune_mi := MeshInstance3D.new()
	rune_mi.mesh = strips.commit()
	rune_mi.material_override = _ring_mat
	rune_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(rune_mi)


## 블록 문틀(파레고): 하얀 받침판, 무지개 차례로 쌓은 2×2 블록 기둥 둘, 두 기둥 위에 걸친 빨강·노랑 블록 들보,
## 기둥 앞면의 빛나는 블록. 모두 돌기 달린 플라스틱 블록이다(고리는 기둥 사이에 뜬다).
func _build_brick_frame(col: Color) -> void:
	var b := ParegoKit.Bricks.new()
	var glow := ParegoKit.Bricks.new()
	var u := ParegoKit.U
	var bh := ParegoKit.BRICK_H
	var ph := ParegoKit.PLATE_H
	b.brick(Vector3(-4.5 * u, -0.1, -1.5 * u), 9, 3, ph, ParegoKit.WHITE, true, Rect2(-4.5 * u, -1.0 * u, 9.0 * u, 2.0 * u))
	var top := ph - 0.1 + 4.0 * bh
	for side: float in [-1.0, 1.0]:
		var x := side * 3.25 * u
		for k in 4:
			var c := ParegoKit.RAINBOW[(k + (0 if side < 0.0 else 3)) % ParegoKit.RAINBOW.size()]
			b.brick(Vector3(x - u, ph - 0.1 + k * bh, -u), 2, 2, bh, c, false)
		for face: float in [-1.0, 1.0]:
			glow.box(Vector3(x, 2.2, face * (u + 0.02)), Vector3(0.36, 0.36, 0.05), col)
	b.brick(Vector3(-4.5 * u, top, -u), 9, 2, bh, ParegoKit.RED, true, Rect2(-2.5 * u, -u, 5.0 * u, 2.0 * u))
	b.brick(Vector3(-2.5 * u, top + bh, -u), 5, 2, ph, ParegoKit.YELLOW, true)
	var frame := MeshInstance3D.new()
	frame.name = "Frame"
	frame.mesh = b.commit()
	frame.material_override = ParegoKit.plastic_material()
	_visual.add_child(frame)
	var gm := MeshInstance3D.new()
	gm.mesh = glow.commit()
	gm.material_override = _ring_mat
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(gm)


## 이름 뒤에 붙는 조사 "로/으로"(받침이 있으면 "으로", ㄹ 받침과 받침 없음은 "로")
static func ro_particle(word: String) -> String:
	if word.is_empty():
		return "로"
	var code := word.unicode_at(word.length() - 1)
	if code < 0xAC00 or code > 0xD7A3:
		return "로"
	var jong := (code - 0xAC00) % 28
	return "로" if jong == 0 or jong == 8 else "으로"


## 목적지별 빛깔: 세비(감옥)은 차가운 손전등 빛, 세디아(대피라미드)는 모래빛 금색, 써디 정글은 짙은 풀빛, 포르스 시티는 네온 분홍, 파레고는 장난감 파랑, 식시티는 모닥불 주황,
## 퍼시 외곽권은 숲빛 청록
static func portal_color(dest: StringName) -> Color:
	# 8지역 「에#$이21^티*&!야」: 그림이 없을 때 칠하는 분홍 보라(텍스처 없음 무늬의 색)
	if dest == RegionDB.BUG:
		return Color(0.9, 0.35, 0.9)
	if dest == RegionDB.PRISON:
		return Color(0.62, 0.72, 0.95)
	if dest == RegionDB.SIKCITY:
		return Color(1.0, 0.55, 0.22)
	if dest == RegionDB.PAREGO:
		return Color(0.3, 0.6, 1.0)
	if dest == RegionDB.JUNGLE:
		return Color(0.42, 1.0, 0.36)
	if dest == RegionDB.CITY or dest == RegionDB.CITADEL:
		return Color(1.0, 0.35, 0.85)
	return Color(1.0, 0.72, 0.3) if dest == RegionDB.SEDIA or dest == RegionDB.PYRAMID else Color(0.35, 0.95, 0.75)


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
		_veil_mat.set_shader_parameter(&"intensity", 0.85 + 0.15 * sin(_t * 2.3))
	if _light:
		_light.light_energy = 2.0 + 0.35 * sin(_t * 2.3)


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
