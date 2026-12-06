class_name VillageStall
extends Node3D
## 마을 시설의 노점(대장간·금전점): 천막 지붕과 간판, 시설을 알아보게 하는 물건(대장간: 모루·화덕·무기 걸이,
## 금전점: 계산대·동전 더미·저울·돈 궤짝). 주민은 노점 앞(+Z 쪽)에 서고, 손님은 +Z 쪽에서 다가온다.
## 퍼시 금전점(PercyTown)과 다른 지역 마을(RegionVillage)이 함께 쓴다. 모양은 최소한이다(다듬기는 화면 담당 몫).

enum Kind { FORGE, CHANGER }

const WOOD := Color(0.42, 0.3, 0.19)
const DARK_WOOD := Color(0.24, 0.17, 0.11)
const STONE := Color(0.5, 0.48, 0.45)
const IRON := Color(0.25, 0.26, 0.28)
const GOLD := Color(1.0, 0.78, 0.3)
const SILVER := Color(0.82, 0.84, 0.88)
## 천막 색: 대장간은 그을린 붉은색, 금전점은 짙은 청록에 금빛 띠
const CLOTH := {Kind.FORGE: Color(0.55, 0.22, 0.16), Kind.CHANGER: Color(0.16, 0.36, 0.44)}

var kind: int = Kind.FORGE
var sign_text: String = ""
## 대장간 화덕의 불빛(일렁인다)
var fire_light: OmniLight3D

var _set := StructureKit.Set.new()
var _shine := MeshKit.Builder.new()
var _glow := MeshKit.Builder.new()
var _body: StaticBody3D
var _time: float = 0.0


func setup(stall_kind: int, text: String) -> VillageStall:
	kind = stall_kind
	sign_text = text
	name = "Stall_%s" % ("forge" if kind == Kind.FORGE else "changer")
	return self


func _ready() -> void:
	_body = StaticBody3D.new()
	_body.name = "StallColliders"
	_body.collision_layer = CombatLayers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	_canopy()
	if kind == Kind.FORGE:
		_forge_props()
	else:
		_changer_props()
	_set.emit(self, "Stall", global_position.y if is_inside_tree() else 0.0)
	var shine_mat := StandardMaterial3D.new()
	shine_mat.vertex_color_use_as_albedo = true
	shine_mat.vertex_color_is_srgb = true
	shine_mat.metallic = 0.85
	shine_mat.roughness = 0.32
	_emit(_shine, shine_mat, "StallShine")
	if kind == Kind.FORGE:
		# 화덕의 불(빛나는 숯)
		var glow_mat := StandardMaterial3D.new()
		glow_mat.vertex_color_use_as_albedo = true
		glow_mat.vertex_color_is_srgb = true
		glow_mat.emission_enabled = true
		glow_mat.emission = Color(1.0, 0.45, 0.12)
		glow_mat.emission_energy_multiplier = 2.4
		_emit(_glow, glow_mat, "StallGlow")
	_sign()


func _process(delta: float) -> void:
	if fire_light == null:
		return
	_time += delta
	fire_light.light_energy = 1.4 + sin(_time * 9.0) * 0.25 + sin(_time * 23.0) * 0.15


func _emit(b: MeshKit.Builder, mat: Material, node_name: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = b.commit()
	mi.material_override = mat
	add_child(mi)


func _collider(size: Vector3, center: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	_body.add_child(cs)


## 기둥 넷과 비스듬한 천 지붕(앞이 높다), 앞 처마의 띠
func _canopy() -> void:
	var cloth: Color = CLOTH[kind]
	var wood := _set.of(&"wood")
	for x: float in [-1.9, 1.9]:
		for z: float in [-0.7, -3.1]:
			var h := 2.7 if z > -1.0 else 2.4
			wood.box(Vector3(x, h * 0.5, z), Vector3(0.14, h, 0.14), DARK_WOOD)
			_collider(Vector3(0.16, h, 0.16), Vector3(x, h * 0.5, z))
	var slope := Basis(Vector3.RIGHT, -0.13)
	_set.of(&"plaster").box(Vector3(0, 2.62, -1.9), Vector3(4.3, 0.06, 2.8), cloth, slope)
	_set.of(&"plaster").box(Vector3(0, 2.5, -0.5), Vector3(4.3, 0.28, 0.04), cloth.lightened(0.25) if kind == Kind.FORGE else GOLD)


## 간판: 앞 처마 위의 나무판과 글자
func _sign() -> void:
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.9, 0.62, 0.08)
	board.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.25, 0.15) if kind == Kind.FORGE else Color(0.12, 0.22, 0.3)
	m.roughness = 0.8
	board.material_override = m
	board.position = Vector3(0, 3.12, -0.55)
	add_child(board)
	var l := Label3D.new()
	l.text = sign_text
	l.font_size = 72
	l.pixel_size = 0.006
	l.outline_size = 12
	l.modulate = Color(1.0, 0.86, 0.45) if kind == Kind.CHANGER else Color(0.98, 0.9, 0.78)
	l.outline_modulate = Color(0.1, 0.06, 0.04, 0.95)
	l.double_sided = false
	l.position = Vector3(0, 3.12, -0.5)
	add_child(l)


## 대장간: 모루, 불 붙은 화덕과 굴뚝, 무기 걸이, 물통
func _forge_props() -> void:
	var wood := _set.of(&"wood")
	var stone := _set.of(&"stone")
	var iron := _set.of(&"iron")
	# 모루(나무 받침 위의 쇠뭉치와 뿔)
	var anvil := Vector3(-0.9, 0.0, -1.5)
	wood.frustum(anvil, anvil + Vector3.UP * 0.55, 0.3, 0.27, 8, Color(DARK_WOOD, 0.0))
	iron.box(anvil + Vector3(0, 0.68, 0), Vector3(0.75, 0.24, 0.36), IRON)
	iron.box(anvil + Vector3(0.48, 0.72, 0), Vector3(0.28, 0.14, 0.2), IRON)
	iron.box(anvil + Vector3(0.05, 0.86, 0.05), Vector3(0.36, 0.05, 0.06), Color(0.55, 0.56, 0.6), Basis(Vector3.UP, 0.5))
	_collider(Vector3(0.8, 0.85, 0.5), anvil + Vector3.UP * 0.42)
	# 화덕(돌)과 불, 굴뚝
	var hearth := Vector3(1.0, 0.0, -2.3)
	stone.box(hearth + Vector3(0, 0.55, 0), Vector3(1.4, 1.1, 1.1), STONE)
	stone.box(hearth + Vector3(0, 1.1, 0), Vector3(1.55, 0.12, 1.25), STONE * 0.85)
	stone.frustum(hearth + Vector3(0.2, 1.15, -0.25), hearth + Vector3(0.2, 3.6, -0.25), 0.34, 0.26, 8, Color(STONE * 0.8, 0.0))
	_glow.box(hearth + Vector3(0, 1.2, 0.05), Vector3(0.9, 0.12, 0.7), Color(1.0, 0.5, 0.15))
	_glow.box(hearth + Vector3(0, 0.55, 0.56), Vector3(0.6, 0.4, 0.02), Color(1.0, 0.42, 0.1))
	_collider(Vector3(1.5, 1.2, 1.2), hearth + Vector3.UP * 0.6)
	fire_light = OmniLight3D.new()
	fire_light.name = "ForgeFire"
	fire_light.light_color = Color(1.0, 0.55, 0.25)
	fire_light.light_energy = 1.4
	fire_light.omni_range = 6.0
	fire_light.position = hearth + Vector3(0, 1.6, 0.6)
	add_child(fire_light)
	# 무기 걸이: 칼 셋과 도끼 하나
	var rack := Vector3(-1.2, 0.0, -2.9)
	wood.box(rack + Vector3(0, 1.4, 0), Vector3(1.6, 0.1, 0.1), DARK_WOOD)
	for i in 3:
		var x := -0.55 + i * 0.45
		iron.box(rack + Vector3(x, 0.85, 0.07), Vector3(0.07, 1.1, 0.03), Color(0.72, 0.74, 0.78))
		wood.box(rack + Vector3(x, 1.5, 0.07), Vector3(0.06, 0.22, 0.05), DARK_WOOD)
	iron.box(rack + Vector3(0.6, 1.0, 0.08), Vector3(0.3, 0.22, 0.04), Color(0.6, 0.62, 0.66))
	# 물통(담금질)
	var tub := Vector3(-1.5, 0.0, -0.9)
	wood.frustum(tub, tub + Vector3.UP * 0.5, 0.34, 0.38, 10, Color(WOOD, 0.0), 0.0, 0.0, false)
	_shine.disc(tub + Vector3.UP * 0.42, 0.33, 10, Color(0.2, 0.3, 0.34), Vector3.UP)
	_collider(Vector3(0.7, 0.5, 0.7), tub + Vector3.UP * 0.25)


## 금전점: 계산대 위 금화·은화 더미와 저울, 뒤쪽의 돈 궤짝
func _changer_props() -> void:
	var wood := _set.of(&"wood")
	var iron := _set.of(&"iron")
	var counter := Vector3(0.0, 0.0, -1.6)
	wood.box(counter + Vector3(0, 0.47, 0), Vector3(2.6, 0.94, 0.8), WOOD)
	wood.box(counter + Vector3(0, 0.97, 0), Vector3(2.8, 0.06, 0.95), DARK_WOOD)
	_collider(Vector3(2.8, 1.0, 0.95), counter + Vector3.UP * 0.5)
	# 동전 더미: 금화 셋, 은화 둘
	var stacks: Array[Array] = [[-1.0, 0.1, 7, GOLD], [-0.72, -0.15, 5, GOLD], [-0.45, 0.12, 9, GOLD],
		[0.75, 0.05, 6, SILVER], [1.02, -0.18, 4, SILVER]]
	for s: Array in stacks:
		var base := counter + Vector3(float(s[0]), 1.0, float(s[1]))
		for k in int(s[2]):
			var y := base + Vector3(0.004 * (k % 2), 0.022 * k, 0)
			_shine.frustum(y, y + Vector3.UP * 0.02, 0.085, 0.085, 12, Color(s[3] as Color, 0.0))
	# 저울: 기둥, 가로대, 접시 둘
	var scale_at := counter + Vector3(0.2, 1.0, -0.05)
	iron.box(scale_at + Vector3(0, 0.03, 0), Vector3(0.3, 0.06, 0.2), IRON)
	iron.box(scale_at + Vector3(0, 0.3, 0), Vector3(0.04, 0.55, 0.04), Color(0.55, 0.45, 0.25))
	iron.box(scale_at + Vector3(0, 0.56, 0), Vector3(0.7, 0.03, 0.03), Color(0.55, 0.45, 0.25))
	for side: float in [-1.0, 1.0]:
		var pan := scale_at + Vector3(side * 0.33, 0.36, 0)
		_shine.disc(pan, 0.12, 12, GOLD.darkened(0.2), Vector3.UP)
		_shine.disc(pan, 0.12, 12, GOLD.darkened(0.4), Vector3.DOWN)
	# 돈 궤짝(쇠 띠)
	var chest := Vector3(1.2, 0.0, -2.7)
	wood.box(chest + Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.6), DARK_WOOD)
	for x: float in [-0.3, 0.3]:
		iron.box(chest + Vector3(x, 0.31, 0), Vector3(0.06, 0.62, 0.62), IRON)
	_shine.box(chest + Vector3(0, 0.62, 0), Vector3(0.7, 0.03, 0.45), GOLD)
	_collider(Vector3(0.9, 0.65, 0.6), chest + Vector3.UP * 0.32)
	# 뒤쪽 나무 궤짝 하나 더(빈 상자)
	var crate := Vector3(-1.3, 0.0, -2.75)
	wood.box(crate + Vector3(0, 0.35, 0), Vector3(0.7, 0.7, 0.7), WOOD.darkened(0.1), Basis(Vector3.UP, 0.25))
	_collider(Vector3(0.8, 0.7, 0.8), crate + Vector3.UP * 0.35)
