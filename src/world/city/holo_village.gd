class_name HoloVillage
extends Node3D
## 포르스 시티의 「홀로그램 마을」(사장님 결정: 홀로그램으로 이루어진 마을). 도착 지점이자 이 지역의 마을이다.
## - 집·간판·나무·주민이 모두 홀로그램이다: 쇠 받침 위의 투사기가 빛으로 집 모양을 그린다(반투명하게 빛나고
##   주사선이 흐르며 가끔 지지직 끊긴다, hologram 셰이더). 집에는 충돌이 있다(빛이지만 막혀 있다).
## - 대장간·금전점 노점과 주인은 RegionVillage가 세우고, CityWorld가 홀로그램 재질을 입힌다(make_hologram).
## - 마당 가운데 아래에 거점 「홀로그램 마을」(휴식·부활·저장), 남쪽 끝에 짐승왕의 광장으로 돌아가는 포탈.

const HOUSE_TINTS: Array[Color] = [Color(0.3, 0.9, 1.0), Color(0.45, 0.75, 1.0), Color(0.35, 1.0, 0.85), Color(0.75, 0.55, 1.0)]
## 집 자리(마을 한가운데에서, x, z)와 크기(너비, 깊이, 높이). 북쪽 길과 남쪽 포탈 자리는 비운다.
const HOUSES := [
	[Vector2(-23, -20), Vector3(9, 8, 7)], [Vector2(23, -20), Vector3(9, 8, 7)],
	[Vector2(-26, 3), Vector3(8, 10, 9)], [Vector2(26, 3), Vector3(8, 10, 9)],
	[Vector2(-20, 24), Vector3(10, 7, 6)], [Vector2(20, 24), Vector3(10, 7, 6)],
]
## 홀로그램 주민(마당을 거닌다)
const CITIZENS := 4

var center := Vector3.ZERO
var supply: SupplyPoint
## 홀로그램으로 그린 것(테스트: 모두 홀로그램 재질)
var holograms: Array[GeometryInstance3D] = []
var citizens: Array[Node3D] = []

var _body: StaticBody3D
var _t: float = 0.0
var _walk: Array[Vector2] = []


func build(world: CityWorld) -> void:
	name = "HoloVillage"
	center = world.ground_point(CityLayout.VILLAGE)
	_body = StaticBody3D.new()
	_body.name = "VillageColliders"
	_body.collision_layer = CombatLayers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	var metal := MeshKit.Builder.new()
	metal.tangents = true
	metal.grain = false
	var neon := MeshKit.Builder.new()
	# 마당: 빛나는 테두리 원 둘
	for k in 32:
		var a := TAU * float(k) / 32.0
		neon.box(center + Vector3(cos(a) * 14.0, 0.04, sin(a) * 14.0), Vector3(2.2, 0.03, 0.18), Color(0.3, 0.9, 1.0), Basis(Vector3.UP, -a))
	for i in HOUSES.size():
		var spec: Array = HOUSES[i]
		var at: Vector2 = spec[0]
		var size: Vector3 = spec[1]
		_house(metal, neon, center + Vector3(at.x, 0, at.y), size, HOUSE_TINTS[i % HOUSE_TINTS.size()], i)
	# 마을 이름 간판(공중에 뜬 홀로그램 글자)
	var title := _label("홀로그램 마을", 120, 0.03, Color(0.55, 0.95, 1.0))
	title.position = center + Vector3(0, 9.5, -14.0)
	title.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(title)
	var welcome := _label("어서 오세요! · 대장간 · 금전점 · 쉼터", 64, 0.012, Color(0.7, 1.0, 0.9))
	welcome.position = center + Vector3(0, 7.6, -14.0)
	welcome.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(welcome)
	# 거점(휴식·부활·저장): 마당 가운데 아래, 포탈(남쪽)을 등지고 북쪽 길을 본다.
	supply = SupplyPoint.new()
	supply.name = "Supply_holo_village"
	supply.label_text = "홀로그램 마을"
	supply.position = center + Vector3(-4.0, 0, 9.0)
	supply.rotation.y = 0.0
	add_child(supply)
	# 홀로그램 나무 넷(마당 네 귀퉁이)
	var trunk_at: Array[Vector2] = [Vector2(-12, -12), Vector2(12, -12), Vector2(-14, 14), Vector2(14, 14)]
	for p in trunk_at:
		var g := center + Vector3(p.x, 0, p.y)
		metal.frustum(g, g + Vector3.UP * 4.0, 0.22, 0.12, 8, Color(0.28, 0.3, 0.33))
		_holo_mesh(_sphere(1.8, 1.5), g + Vector3.UP * 5.0, Color(0.4, 1.0, 0.7), 1.0)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.3
		cyl.height = 4.0
		cs.shape = cyl
		cs.position = g + Vector3.UP * 2.0
		_body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.name = "Projectors"
	mi.mesh = metal.commit()
	mi.material_override = CityKit.metal_material()
	add_child(mi)
	var ni := MeshInstance3D.new()
	ni.name = "VillageNeon"
	ni.mesh = neon.commit()
	ni.material_override = CityKit.neon_material()
	ni.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ni)
	_citizens()
	var light := OmniLight3D.new()
	light.light_color = Color(0.4, 0.9, 1.0)
	light.light_energy = 2.2
	light.omni_range = 30.0
	light.position = center + Vector3.UP * 8.0
	add_child(light)


## 홀로그램 집: 쇠 받침(투사기 네 귀퉁이와 바닥 판) 위에 빛으로 그린 몸채와 세모 지붕, 문과 창의 밝은 틀, 지붕 위 간판.
func _house(metal: MeshKit.Builder, neon: MeshKit.Builder, at: Vector3, size: Vector3, tint: Color, i: int) -> void:
	var w := size.x
	var d := size.y
	var h := size.z
	metal.box(at + Vector3.UP * 0.15, Vector3(w + 0.8, 0.3, d + 0.8), Color(0.25, 0.27, 0.3))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var post := at + Vector3(sx * (w * 0.5 + 0.25), 0, sz * (d * 0.5 + 0.25))
			metal.box(post + Vector3.UP * 0.6, Vector3(0.3, 1.2, 0.3), Color(0.3, 0.32, 0.35))
			neon.box(post + Vector3.UP * 1.25, Vector3(0.2, 0.1, 0.2), tint)
	# 몸채와 지붕(빛)
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, d)
	_holo_mesh(bm, at + Vector3.UP * (0.3 + h * 0.5), tint, 1.0)
	var roof := PrismMesh.new()
	roof.size = Vector3(w + 0.6, h * 0.45, d + 0.6)
	_holo_mesh(roof, at + Vector3.UP * (0.3 + h + h * 0.225), tint.lightened(0.15), 1.15)
	# 문과 창의 밝은 틀(마당 쪽 면)
	var to_center := (center - at)
	var face := Vector3(signf(to_center.x), 0, 0) if absf(to_center.x) > absf(to_center.z) else Vector3(0, 0, signf(to_center.z))
	var along := Vector3(absf(face.z), 0, absf(face.x))
	var fc := at + face * ((w if absf(face.x) > 0.5 else d) * 0.5 + 0.05) + Vector3.UP * 0.3
	neon.box(fc + Vector3.UP * 1.2, along * 1.6 + face.abs() * 0.05 + Vector3.UP * 0.08, tint.lightened(0.3))
	neon.box(fc + Vector3.UP * 2.4, along * 1.6 + face.abs() * 0.05 + Vector3.UP * 0.08, tint.lightened(0.3))
	for s: float in [-1.0, 1.0]:
		neon.box(fc + along * s * 0.8 + Vector3.UP * 1.2, face.abs() * 0.05 + Vector3(0, 2.4, 0) + along * 0.08, tint.lightened(0.3))
		neon.box(fc + along * s * 2.6 + Vector3.UP * (h * 0.6), along * 1.2 + face.abs() * 0.05 + Vector3.UP * 1.0, tint)
	# 충돌(빛이지만 집은 막혀 있다)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h + 0.3, d)
	cs.shape = bs
	cs.position = at + Vector3.UP * ((h + 0.3) * 0.5)
	_body.add_child(cs)
	var words: Array[String] = ["집", "빵집", "꽃가게", "옷가게", "쉼터", "도서관"]
	var sign := _label(words[i % words.size()], 72, 0.014, tint.lightened(0.4))
	sign.position = at + Vector3.UP * (h * 1.55 + 1.2)
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(sign)


func _sphere(r: float, h: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = h * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	return sm


func _holo_mesh(mesh: Mesh, at: Vector3, tint: Color, strength: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = CityKit.hologram_material(tint, strength)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	add_child(mi)
	holograms.append(mi)
	return mi


func _label(text: String, size: int, pixel: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = pixel
	l.outline_size = maxi(size / 6, 8)
	l.modulate = col
	l.outline_modulate = Color(col.r * 0.2, col.g * 0.3, col.b * 0.45)
	return l


## 홀로그램 주민: 사람 모양(HumanoidModel)에 홀로그램 재질을 입혀 마당을 천천히 거닌다.
func _citizens() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = CityLayout.SEED + 31
	for k in CITIZENS:
		var model := HumanoidModel.new(HumanoidModel.random_appearance(rng))
		model.name = "HoloCitizen%d" % k
		add_child(model)
		var a := TAU * float(k) / float(CITIZENS) + 0.4
		model.position = center + Vector3(cos(a) * 6.0, 0, sin(a) * 6.0)
		citizens.append(model)
		_walk.append(Vector2(a, rng.randf_range(0.08, 0.16) * (1.0 if k % 2 == 0 else -1.0)))
		make_hologram(model, HOUSE_TINTS[k % HOUSE_TINTS.size()], 1.3)


## node 아래의 모든 그림(글자 빼고)에 홀로그램 재질을 입힌다. 입힌 수를 돌려준다.
func make_hologram(node: Node, tint: Color, strength: float = 1.2) -> int:
	var n := 0
	var mat := CityKit.hologram_material(tint, strength, 0.16)
	for g in node.find_children("*", "GeometryInstance3D", true, false):
		if g is Label3D or g is CPUParticles3D or g is GPUParticles3D:
			continue
		var gi := g as GeometryInstance3D
		gi.material_override = mat
		gi.material_overlay = null
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not holograms.has(gi):
			holograms.append(gi)
		n += 1
	return n


func _process(delta: float) -> void:
	_t += delta
	for k in citizens.size():
		var c := citizens[k]
		if not is_instance_valid(c):
			continue
		var w := _walk[k]
		var a := w.x + _t * w.y
		var r := 6.0 + sin(_t * 0.3 + float(k)) * 1.5
		var p := center + Vector3(cos(a) * r, 0, sin(a) * r)
		var dir := p - c.position
		c.position = p
		if dir.length_squared() > 0.000001:
			c.rotation.y = atan2(-dir.x, -dir.z)
