class_name DesertDecor
extends Node3D
## 세디아의 풍경: 사암 바위, 무너진 신전의 기둥과 벽, 관문의 천막 야영지, 흩어진 뼈, 마른 덤불.
## 선인장은 하나도 두지 않는다(사막의 선인장은 모두 몬스터다: DesertLayout.ENCOUNTERS).
## 모양은 알아볼 수 있는 정도로 단순하게 만든다(그래픽 담당이 다듬는다).

const SANDSTONE := Color(0.72, 0.52, 0.36)
const PALE_STONE := Color(0.84, 0.74, 0.58)

var terrain: DesertTerrain
var layout: DesertLayout
## 무너진 신전 기둥 자리(충돌체가 있다)
var ruin_columns: Array[Vector3] = []

var _stone_mat: StandardMaterial3D
var _pale_mat: StandardMaterial3D
var _solid: StaticBody3D


func build(t: DesertTerrain, l: DesertLayout) -> void:
	terrain = t
	layout = l
	_stone_mat = stone_material(SANDSTONE)
	_pale_mat = stone_material(PALE_STONE)
	_solid = StaticBody3D.new()
	_solid.name = "DecorColliders"
	_solid.collision_layer = CombatLayers.WORLD
	_solid.collision_mask = 0
	add_child(_solid)
	var rng := RandomNumberGenerator.new()
	rng.seed = DesertLayout.SEED + 101
	_scatter_rocks(rng)
	_build_ruins(rng)
	_build_outpost()
	_scatter_bones(rng)
	_scatter_shrubs(rng)


## 사암 재질(물체 공간 삼면 투영의 돌 결)
static func stone_material(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.92
	m.normal_enabled = true
	m.normal_texture = TerrainTextures.get_texture(&"rock")
	m.normal_scale = 0.9
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.35, 0.35, 0.35)
	return m


## 사암 바위 덩이(원점이 밑면 가운데, 반지름 약 1m). 이끼 없이 바람에 깎인 결.
static func sand_rock(seed_value: int, flat: float = 0.6) -> Mesh:
	var b := RigBuilder.new()
	b.bone(&"root", &"", Vector3.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var off := Vector3(seed_value * 0.71, seed_value * 0.13, seed_value * 0.37)
	var height := flat * rng.randf_range(0.85, 1.2)
	var pts: Array[RigBuilder.P] = []
	for i in 6:
		var t := float(i) / 5.0
		var r := sqrt(maxf(1.0 - pow(t, 2.4), 0.02)) * rng.randf_range(0.9, 1.1)
		pts.append(RigBuilder.pt(Vector3(rng.randf_range(-0.08, 0.08), lerpf(-0.35, height, t), rng.randf_range(-0.08, 0.08)),
			r, r * rng.randf_range(0.7, 1.0), &"root"))
	b.section = func(th: float, c: Vector3) -> float:
		var q := Vector3(cos(th) * 1.2, c.y * 2.6, sin(th) * 1.2) + off
		# 바람에 깎인 가로 결(층)
		return 1.0 + 0.2 * SpeciesModels.noise3(q) + 0.06 * sin(c.y * 14.0 + SpeciesModels.noise3(q * 2.0) * 3.0)
	var paint := func(v: Vector3, _n: Vector3, col: Color) -> Color:
		var band := 0.9 + 0.1 * sin(v.y * 11.0 + SpeciesModels.noise3(v * 2.0 + off) * 2.5)
		var c := col * band
		return Color(c.lerp(Color(0.5, 0.34, 0.24), smoothstep(0.05, -0.3, v.y) * 0.6), col.a)
	b.loft(pts, CreatureMaterials.Kind.STONE, SANDSTONE, SANDSTONE.darkened(0.2), 16, 3, Vector3.BACK, false, true, paint)
	return b.build().mesh


func _ground(p: Vector2) -> Vector3:
	return terrain.point_at(p)


## 사람이 다니는 자리(길, 관문, 뜰, 신전 가운데)를 피한다.
func _blocked(p: Vector2, margin: float) -> bool:
	if layout.distance_to_path(p) < DesertLayout.PATH_HALF_WIDTH + margin:
		return true
	if p.distance_to(DesertLayout.GATE) < 20.0 or p.distance_to(DesertLayout.SPHINX_CENTER) < DesertLayout.SPHINX_RADIUS + 12.0:
		return true
	if p.distance_to(DesertLayout.SPHINX_REST) < 10.0 or p.distance_to(DesertLayout.RUINS) < 14.0:
		return true
	return absf(p.x) > DesertLayout.HALF_SIZE - 20.0 or absf(p.y) > DesertLayout.HALF_SIZE - 20.0


func _scatter_rocks(rng: RandomNumberGenerator) -> void:
	var meshes: Array[Mesh] = []
	for i in 5:
		meshes.append(sand_rock(9100 + i * 7, rng.randf_range(0.45, 0.85)))
	var per_mesh: Array = []
	for i in meshes.size():
		per_mesh.append([])
	var placed := 0
	var tries := 0
	while placed < 70 and tries < 600:
		tries += 1
		var p := Vector2(rng.randf_range(-140, 140), rng.randf_range(-140, 140))
		if _blocked(p, 3.0):
			continue
		# 바위 탁자 둘레와 골짜기에 더 많이
		var near_mesa := p.distance_to(DesertLayout.MESAS) < 60.0 or p.distance_to(DesertLayout.CACTUS_VALLEY) < 45.0
		if not near_mesa and rng.randf() < 0.55:
			continue
		var s := rng.randf_range(0.5, 2.4) if near_mesa else rng.randf_range(0.4, 1.4)
		var g := _ground(p)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.1), s * rng.randf_range(0.8, 1.2)))
		var k := rng.randi() % meshes.size()
		(per_mesh[k] as Array).append(Transform3D(basis, g - Vector3.UP * 0.15 * s))
		if s > 1.1:
			var cs := CollisionShape3D.new()
			var sph := SphereShape3D.new()
			sph.radius = s * 0.85
			cs.shape = sph
			cs.position = g + Vector3.UP * s * 0.15
			_solid.add_child(cs)
		placed += 1
	for k in meshes.size():
		var list: Array = per_mesh[k]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[k]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Rocks_%d" % k
		mmi.multimesh = mm
		add_child(mmi)


## 무너진 신전: 둥글게 늘어선 부러진 기둥, 문틀이 남은 벽, 쓰러진 석상의 머리, 바닥 돌판
func _build_ruins(rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "SunkenTemple"
	add_child(root)
	var c := DesertLayout.RUINS
	for i in 10:
		var a := TAU * float(i) / 10.0 + 0.2
		var p := c + Vector2(cos(a), sin(a)) * 15.0
		var h := rng.randf_range(2.0, 6.5) if i % 3 != 0 else rng.randf_range(0.8, 1.6)
		_column(root, _ground(p), h, 0.65)
	# 벽과 문틀
	for side: float in [-1.0, 1.0]:
		var wp := c + Vector2(side * 6.0, -18.0)
		_block(root, _ground(wp) + Vector3(0, 2.0, 0), Vector3(7.0, 4.0, 1.2), _pale_mat, rng.randf_range(-0.05, 0.05))
	_block(root, _ground(c + Vector2(0, -18.0)) + Vector3(0, 4.6, 0), Vector3(6.0, 1.2, 1.4), _pale_mat, 0.0)
	# 바닥 돌판
	for i in 14:
		var p := c + Vector2(rng.randf_range(-10, 10), rng.randf_range(-10, 10))
		_block(root, _ground(p) + Vector3(0, 0.05, 0), Vector3(rng.randf_range(1.5, 3.0), 0.25, rng.randf_range(1.5, 3.0)), _pale_mat,
			rng.randf() * TAU, false)
	# 쓰러진 석상의 머리(머릿수건을 쓴 얼굴): 신전의 주인이 누구인지 넌지시 알린다.
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.6
	sm.height = 3.0
	head.mesh = sm
	head.material_override = _stone_mat
	head.position = _ground(c + Vector2(8, 6)) + Vector3(0, 0.9, 0)
	head.rotation = Vector3(0.3, 0.8, 0.5)
	root.add_child(head)
	for side: float in [-1.0, 1.0]:
		var flap := MeshInstance3D.new()
		flap.mesh = Interactable.box(Vector3(0.7, 2.6, 1.6))
		flap.material_override = _pale_mat
		flap.position = head.position + Vector3(side * 1.4, -0.4, 0.4)
		flap.rotation = Vector3(0.2, 0.8, side * 0.2)
		root.add_child(flap)
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.6
	cs.shape = sph
	cs.position = head.position
	_solid.add_child(cs)


func _column(parent: Node3D, base: Vector3, height: float, radius: float) -> void:
	ruin_columns.append(base)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.88
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 14
	cm.rings = 2
	mi.mesh = cm
	mi.material_override = _pale_mat
	mi.position = base + Vector3(0, height * 0.5 - 0.2, 0)
	parent.add_child(mi)
	# 받침돌
	var cap := MeshInstance3D.new()
	cap.mesh = Interactable.box(Vector3(radius * 2.6, 0.4, radius * 2.6))
	cap.material_override = _stone_mat
	cap.position = base + Vector3(0, 0.1, 0)
	parent.add_child(cap)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	cs.shape = cyl
	cs.position = mi.position
	_solid.add_child(cs)


func _block(parent: Node3D, center: Vector3, size: Vector3, mat: Material, yaw: float, solid: bool = true) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Interactable.box(size)
	mi.material_override = mat
	mi.position = center
	mi.rotation.y = yaw
	parent.add_child(mi)
	if solid:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = center
		cs.rotation.y = yaw
		_solid.add_child(cs)


## 관문 야영지: 천막 둘, 짐 상자, 깃대, 모닥불
func _build_outpost() -> void:
	var root := Node3D.new()
	root.name = "GateCamp"
	add_child(root)
	var c := DesertLayout.GATE
	var cloth_a := StandardMaterial3D.new()
	cloth_a.albedo_color = Color(0.78, 0.7, 0.56)
	cloth_a.roughness = 0.95
	var cloth_b := StandardMaterial3D.new()
	cloth_b.albedo_color = Color(0.55, 0.3, 0.22)
	cloth_b.roughness = 0.95
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.4, 0.29, 0.18)
	wood.roughness = 0.9
	var tents := [[Vector2(-9, -6), cloth_a, 0.4], [Vector2(8, -8), cloth_b, -0.3]]
	for t: Array in tents:
		var p := c + (t[0] as Vector2)
		var tent := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(4.2, 2.6, 5.0)
		tent.mesh = pm
		tent.material_override = t[1]
		tent.position = _ground(p) + Vector3(0, 1.3, 0)
		tent.rotation.y = float(t[2])
		root.add_child(tent)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(3.4, 2.4, 4.8)
		cs.shape = bs
		cs.position = tent.position
		cs.rotation.y = tent.rotation.y
		_solid.add_child(cs)
	for i in 5:
		var p := c + Vector2(-4.0 + i * 1.1, 6.5 + (i % 2) * 0.9)
		var crate := MeshInstance3D.new()
		crate.mesh = Interactable.box(Vector3(0.9, 0.8, 0.9))
		crate.material_override = wood
		crate.position = _ground(p) + Vector3(0, 0.4 + (0.8 if i == 2 else 0.0), 0)
		crate.rotation.y = i * 0.4
		root.add_child(crate)
	var pole := MeshInstance3D.new()
	pole.mesh = Interactable.cylinder(0.07, 6.0)
	pole.material_override = wood
	pole.position = _ground(c + Vector2(2, -12)) + Vector3(0, 3.0, 0)
	root.add_child(pole)
	var flag := MeshInstance3D.new()
	flag.mesh = Interactable.box(Vector3(1.6, 1.0, 0.04))
	var flag_mat := StandardMaterial3D.new()
	flag_mat.albedo_color = Color(0.3, 0.75, 0.85)
	flag.material_override = flag_mat
	flag.position = pole.position + Vector3(0.82, 2.3, 0)
	root.add_child(flag)
	# 모닥불
	var fire_at := _ground(c + Vector2(-1, 2))
	for i in 6:
		var stick := MeshInstance3D.new()
		stick.mesh = Interactable.cylinder(0.08, 0.9)
		stick.material_override = wood
		stick.position = fire_at + Vector3(0, 0.15, 0)
		stick.rotation = Vector3(1.2, TAU * i / 6.0, 0)
		root.add_child(stick)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.6, 0.3)
	glow.light_energy = 1.6
	glow.omni_range = 9.0
	glow.position = fire_at + Vector3(0, 0.8, 0)
	root.add_child(glow)
	var ps := CPUParticles3D.new()
	ps.amount = 24
	ps.lifetime = 0.8
	ps.direction = Vector3.UP
	ps.spread = 15.0
	ps.gravity = Vector3(0, 1.5, 0)
	ps.initial_velocity_min = 0.4
	ps.initial_velocity_max = 1.0
	ps.scale_amount_min = 0.5
	ps.scale_amount_max = 1.2
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.6, 0.2)
	sm.material = fm
	ps.mesh = sm
	ps.position = fire_at + Vector3(0, 0.3, 0)
	root.add_child(ps)


## 짐승 뼈: 모래에 반쯤 묻힌 갈비뼈와 두개골
func _scatter_bones(rng: RandomNumberGenerator) -> void:
	var b := RigBuilder.new()
	b.bone(&"root", &"", Vector3.ZERO)
	var bone_col := Color(0.88, 0.84, 0.74)
	b.cone(Vector3(-1.2, 0.0, 0), Vector3(1.3, 0.1, 0.2), 0.09, &"root", CreatureMaterials.Kind.HORN, bone_col, Vector3(0, 0.1, 0), 8)
	for i in 6:
		var at := Vector3(-1.0 + i * 0.42, 0.0, 0.0)
		for side: float in [-1.0, 1.0]:
			b.cone(at, at + Vector3(0.1, 0.55, side * 0.6), 0.04, &"root", CreatureMaterials.Kind.HORN, bone_col, Vector3(0, 0.1, side * 0.15), 6)
	b.ellipsoid(Vector3(-1.6, 0.05, 0), Vector3(0.28, 0.22, 0.4), &"root", CreatureMaterials.Kind.HORN, bone_col, bone_col.darkened(0.2))
	var mesh := b.build().mesh
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var xfs: Array[Transform3D] = []
	var tries := 0
	while xfs.size() < 12 and tries < 200:
		tries += 1
		var p := Vector2(rng.randf_range(-135, 135), rng.randf_range(-135, 135))
		if _blocked(p, 2.0):
			continue
		xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.4)),
			_ground(p) - Vector3.UP * 0.12))
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Bones"
	mmi.multimesh = mm
	add_child(mmi)


## 마른 덤불(선인장이 아닌, 잎 없는 가지 뭉치)
func _scatter_shrubs(rng: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = TreeKit.dead(7333)
	var xfs: Array[Transform3D] = []
	var tries := 0
	while xfs.size() < 40 and tries < 400:
		tries += 1
		var p := Vector2(rng.randf_range(-140, 140), rng.randf_range(-140, 140))
		if _blocked(p, 1.5):
			continue
		var s := rng.randf_range(0.16, 0.3)
		xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.7, s)), _ground(p) - Vector3.UP * 0.1))
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "DryShrubs"
	mmi.multimesh = mm
	mmi.material_override = TreeKit.material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
