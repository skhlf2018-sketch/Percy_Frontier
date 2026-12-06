class_name DesertDecor
extends Node3D
## 세디아의 풍경: 사암 바위, 무너진 신전의 기둥과 벽, 관문의 천막 야영지, 흩어진 뼈, 마른 덤불.
## 선인장은 하나도 두지 않는다(사막의 선인장은 모두 몬스터다: DesertLayout.ENCOUNTERS).
## 구조물·소품의 모양과 재질은 DesertProps가 만든다(여기서는 배치만 정한다).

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


## 사암 재질(세계 좌표 삼면 투영의 층 결과 층 색 얼룩, DesertProps)
static func stone_material(col: Color) -> StandardMaterial3D:
	return DesertProps.sandstone_material(col)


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
	var paint := func(v: Vector3, n: Vector3, col: Color) -> Color:
		# 층마다 다른 빛(크림·주황), 위에서 흘러내린 검붉은 때, 위를 보는 면의 모래, 모래에 묻힌 밑동
		var layer := sin(v.y * 11.0 + SpeciesModels.noise3(v * 2.0 + off) * 2.5)
		var c := col * (0.88 + 0.12 * layer)
		c = c.lerp(Color(0.84, 0.62, 0.42), smoothstep(0.3, 0.9, sin(v.y * 4.3 + off.x)) * 0.3)
		var streak := SpeciesModels.noise3(Vector3(v.x * 3.0, v.y * 0.6, v.z * 3.0) + off)
		c = c.lerp(Color(0.36, 0.24, 0.18), smoothstep(0.25, 0.6, streak) * smoothstep(-0.2, 0.4, v.y) * 0.45)
		c = c.lerp(DesertProps.SAND, smoothstep(0.6, 0.95, n.y) * 0.6)
		return Color(c.lerp(DesertProps.SAND.darkened(0.08), smoothstep(0.08, -0.25, v.y) * 0.85), col.a)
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
	head.mesh = DesertProps.statue_head()
	head.position = _ground(c + Vector2(8, 6)) + Vector3(0, 0.9, 0)
	head.rotation = Vector3(0.3, 0.8, 0.5)
	root.add_child(head)
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.6
	cs.shape = sph
	cs.position = head.position
	_solid.add_child(cs)


func _column(parent: Node3D, base: Vector3, height: float, radius: float) -> void:
	ruin_columns.append(base)
	# 받침돌과 홈 파인 돌 북 기둥(DesertProps.column)
	var seed_value := int(base.x * 13.0 + base.z * 7.0)
	DesertProps.emit(DesertProps.column(height, radius, seed_value), &"carved", parent,
		Transform3D(Basis(), base + Vector3(0, -0.2, 0)), base.y, "Column")
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	cs.shape = cyl
	cs.position = base + Vector3(0, height * 0.5 - 0.2, 0)
	_solid.add_child(cs)


## 벽(돌 쌓기)·들보·바닥 돌판: 크기로 모양을 고른다(DesertProps). 재질은 다듬은 사암.
func _block(parent: Node3D, center: Vector3, size: Vector3, _mat: Material, yaw: float, solid: bool = true) -> void:
	var seed_value := int(center.x * 17.0 + center.z * 5.0 + size.x * 3.0)
	var b: MeshKit.Builder
	if size.y >= 2.0:
		b = DesertProps.wall(size, seed_value)
	elif size.y >= 0.6:
		b = DesertProps.lintel(size, seed_value)
	else:
		b = DesertProps.slab(size, seed_value)
	DesertProps.emit(b, &"carved", parent, Transform3D(Basis(Vector3.UP, yaw), center), terrain.height_at(center.x, center.z), "Stone")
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
	var wood := DesertProps.material(&"wood")
	var cloth := CreatureMaterials.get_material(CreatureMaterials.Kind.CLOTH)
	var tents := [[Vector2(-9, -6), [DesertProps.CLOTH_B, DesertProps.CLOTH_A], 0.4], [Vector2(8, -8), [DesertProps.CLOTH_A, DesertProps.CLOTH_B], -0.3]]
	for t: Array in tents:
		var p := c + (t[0] as Vector2)
		var tent := Node3D.new()
		tent.name = "Tent"
		tent.position = _ground(p) + Vector3(0, 1.3, 0)
		tent.rotation.y = float(t[2])
		root.add_child(tent)
		var cols: Array = t[1]
		var parts := DesertProps.tent(Vector3(4.2, 2.6, 5.0), cols[0], cols[1], int(p.x * 3.0 + p.y))
		var cloth_mi := MeshInstance3D.new()
		cloth_mi.mesh = parts[0].commit()
		cloth_mi.material_override = cloth
		cloth_mi.position = Vector3(0, -1.3, 0)
		tent.add_child(cloth_mi)
		DesertProps.emit(parts[1], &"wood", tent, Transform3D(Basis(), Vector3(0, -1.3, 0)), tent.position.y - 1.3)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(3.4, 2.4, 4.8)
		cs.shape = bs
		cs.position = tent.position
		cs.rotation.y = tent.rotation.y
		_solid.add_child(cs)
	var props_rng := RandomNumberGenerator.new()
	props_rng.seed = DesertLayout.SEED + 211
	var crates := MeshKit.Builder.new()
	crates.tangents = true
	for i in 5:
		var p := c + Vector2(-4.0 + i * 1.1, 6.5 + (i % 2) * 0.9)
		var at := _ground(p) + Vector3(0, 0.4 + (0.8 if i == 2 else 0.0), 0)
		DesertProps.crate(crates, at, Vector3(0.9, 0.8, 0.9), i * 0.4, props_rng)
	var pole := MeshInstance3D.new()
	pole.mesh = DesertProps.pole(0.07, 6.0)
	pole.material_override = wood
	pole.position = _ground(c + Vector2(2, -12)) + Vector3(0, 3.0, 0)
	root.add_child(pole)
	# 깃발: 바람에 물결치며 휜 천
	var flag := MeshInstance3D.new()
	flag.mesh = DesertProps.flag(Vector2(1.6, 1.0), Color(0.3, 0.72, 0.82))
	flag.material_override = cloth
	flag.position = pole.position + Vector3(0.02, 2.8, 0)
	root.add_child(flag)
	# 모닥불: 돌로 두른 자리와 엇갈려 쌓은 장작
	var fire_at := _ground(c + Vector2(-1, 2))
	var ring := MeshKit.Builder.new()
	ring.tangents = true
	DesertProps.fire_ring(ring, props_rng)
	DesertProps.emit(ring, &"carved", root, Transform3D(Basis(), fire_at), fire_at.y, "FireRing")
	for i in 6:
		var a := TAU * i / 6.0
		var dir := Vector3(cos(a), 0, sin(a))
		crates.frustum(fire_at + dir * 0.42 + Vector3(0, 0.05, 0), fire_at + dir * 0.05 + Vector3(0, 0.38, 0), 0.07, 0.05, 6,
			Color(0.2, 0.15, 0.11) if i % 2 == 0 else Color(0.35, 0.26, 0.18))
	DesertProps.emit(crates, &"wood", root, Transform3D.IDENTITY, fire_at.y, "Crates")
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
