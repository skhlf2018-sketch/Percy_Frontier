class_name DesertDecor
extends Node3D
## 세디아의 풍경: 사암 바위, 무너진 신전의 기둥과 벽, 관문의 천막 야영지, 흩어진 뼈, 마른 덤불,
## 푸른 샘의 야자, 거인의 뼈 골짜기의 커다란 갈비뼈.
## 선인장은 하나도 두지 않는다(사막의 선인장은 모두 몬스터다: DesertLayout.ENCOUNTERS).
## 구조물·소품의 모양과 재질은 DesertProps가 만든다(여기서는 배치만 정한다).
## 넓은 지도(896m)라 바위·뼈·덤불은 구역별 MultiMesh로 묶고 거리(visibility range)에 따라 그리지 않는다.

## 흩어진 것들의 수(지역 넓이에 맞춰 0.5의 8배)
const ROCK_COUNT := 560
const BONE_COUNT := 96
const SHRUB_COUNT := 320
## 구역 크기와 보이는 거리
const DECOR_CHUNK := 128.0
const ROCK_END := 280.0
const BONE_END := 220.0
const SHRUB_END := 140.0

const SANDSTONE := Color(0.72, 0.52, 0.36)
const PALE_STONE := Color(0.84, 0.74, 0.58)

var terrain: DesertTerrain
var layout: DesertLayout
## 무너진 신전 기둥 자리(충돌체가 있다)
var ruin_columns: Array[Vector3] = []

var _bone_mesh: Mesh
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
	_build_palms(rng)
	_build_giant_bones()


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
	if p.distance_to(DesertLayout.OASIS) < DesertLayout.OASIS_RADIUS + 4.0:
		return true
	if p.distance_to(DesertLayout.OASIS_VILLAGE) < DesertLayout.VILLAGE_RADIUS + 3.0:
		return true
	for id: StringName in DesertLayout.BEACONS:
		if p.distance_to(DesertLayout.BEACONS[id]) < 8.0:
			return true
	return absf(p.x) > DesertLayout.HALF_SIZE - 20.0 or absf(p.y) > DesertLayout.HALF_SIZE - 20.0


## 흩어진 것의 자리(지도 가장자리 20m 안쪽)
static func _random_spot(rng: RandomNumberGenerator) -> Vector2:
	var r := DesertLayout.HALF_SIZE - 20.0
	return Vector2(rng.randf_range(-r, r), rng.randf_range(-r, r))


## 변환 목록을 구역(DECOR_CHUNK)별 MultiMesh로 나눠 붙인다(멀면 그리지 않는다).
func _emit_chunked(mesh: Mesh, xforms: Array, node_name: String, vis_end: float, mat: Material = null,
		shadow: bool = true) -> void:
	var buckets := {}
	for t: Transform3D in xforms:
		var key := Vector2i(int(floor((t.origin.x + DesertLayout.HALF_SIZE) / DECOR_CHUNK)),
			int(floor((t.origin.z + DesertLayout.HALF_SIZE) / DECOR_CHUNK)))
		if not buckets.has(key):
			buckets[key] = []
		(buckets[key] as Array).append(t)
	for key: Vector2i in buckets:
		var list: Array = buckets[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [node_name, key.x, key.y]
		mmi.multimesh = mm
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_end_margin = 20.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if mat:
			mmi.material_override = mat
		if not shadow:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _scatter_rocks(rng: RandomNumberGenerator) -> void:
	var meshes: Array[Mesh] = []
	for i in 5:
		meshes.append(sand_rock(9100 + i * 7, rng.randf_range(0.45, 0.85)))
	var per_mesh: Array = []
	for i in meshes.size():
		per_mesh.append([])
	var placed := 0
	var tries := 0
	while placed < ROCK_COUNT and tries < ROCK_COUNT * 9:
		tries += 1
		var p := _random_spot(rng)
		if _blocked(p, 3.0):
			continue
		# 바위 탁자 둘레와 골짜기, 마른 물길, 뼈 골짜기에 더 많이
		var near_mesa := p.distance_to(DesertLayout.MESAS) < 170.0 or p.distance_to(DesertLayout.CACTUS_VALLEY) < 120.0 \
			or layout.distance_to_wadi(p) < 20.0 or p.distance_to(DesertLayout.BONE_VALLEY) < DesertLayout.BONE_RADIUS + 30.0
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
		if not list.is_empty():
			_emit_chunked(meshes[k], list, "Rocks_%d" % k, ROCK_END)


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


## 짐승 뼈: 모래에 반쯤 묻힌 등뼈(마디마다 위로 솟은 가시)와 활처럼 휜 갈비뼈, 뿔 달린 긴 두개골.
## 같은 메시를 작게(흩어진 뼈)도, 크게(거인의 뼈 골짜기)도 쓴다. 땅에 묻힌 아래쪽은 모래빛으로 바랬다.
## 흩어진 뼈는 수십 개를 그리므로 거칠게(fine = false), 거인의 뼈는 하나라 곱게 만든다.
func _scatter_bones(rng: RandomNumberGenerator) -> void:
	_bone_mesh = _make_bone_mesh(true)
	var mesh := _make_bone_mesh(false)
	var xfs: Array = []
	var tries := 0
	while xfs.size() < BONE_COUNT and tries < BONE_COUNT * 16:
		tries += 1
		var p := _random_spot(rng)
		if _blocked(p, 2.0):
			continue
		xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.4)),
			_ground(p) - Vector3.UP * 0.12))
	_emit_chunked(mesh, xfs, "Bones", BONE_END)


static func _make_bone_mesh(fine: bool) -> Mesh:
	var b := RigBuilder.new()
	b.bone(&"root", &"", Vector3.ZERO)
	var bone_col := Color(0.9, 0.86, 0.76)
	var HK := CreatureMaterials.Kind.HORN
	b.pattern = func(v: Vector3, n: Vector3, c: Color) -> Color:
		var crack := smoothstep(0.04, 0.0, absf(SpeciesModels.noise3(v * Vector3(4.0, 9.0, 4.0))))
		var col := c.lerp(c.darkened(0.4), crack * 0.5)
		col = col.lerp(Color(0.72, 0.6, 0.44), smoothstep(0.12, -0.05, v.y) * 0.6)
		return Color(col.lerp(Color(0.62, 0.55, 0.45), smoothstep(-0.2, -0.8, n.y) * 0.4), c.a)
	# 등뼈: 마디 열넷(가운데가 부푼 마디, 위로 솟은 가시돌기, 양옆 가로돌기)
	var vn := 14 if fine else 7
	for k in vn:
		var t := float(k) / float(vn - 1)
		var x := lerpf(-1.25, 1.3, t)
		var y := 0.02 + 0.12 * sin(t * PI) - 0.06 * t
		var r := lerpf(0.1, 0.06, t)
		b.ellipsoid(Vector3(x, y, 0), Vector3(0.075, r, r * 1.05), &"root", HK, bone_col, bone_col.darkened(0.15), 10 if fine else 6)
		b.cone(Vector3(x, y + r * 0.6, 0), Vector3(x + 0.04, y + r + lerpf(0.22, 0.08, t), 0), 0.03, &"root", HK, bone_col, Vector3.ZERO, 6 if fine else 4)
		for side: float in [-1.0, 1.0]:
			b.cone(Vector3(x, y, side * r * 0.7), Vector3(x + 0.02, y + 0.02, side * (r + 0.08)), 0.022, &"root", HK, bone_col, Vector3.ZERO, 5 if fine else 3)
	# 갈비뼈 여섯 쌍: 등뼈에서 나와 위로 크게 휘었다가 끝이 안쪽으로 오므라든다(가운데가 가장 길다).
	for i in 6:
		var x := -1.0 + i * 0.42
		var k := 1.0 - absf(float(i) - 2.5) / 3.5 * 0.35
		for side: float in [-1.0, 1.0]:
			var rib: Array[RigBuilder.P] = [
				RigBuilder.pt(Vector3(x, 0.1, side * 0.06), 0.03, 0.04, &"root"),
				RigBuilder.pt(Vector3(x + 0.02, 0.2 * k, side * 0.36 * k), 0.022, 0.042, &"root"),
				RigBuilder.pt(Vector3(x + 0.05, 0.42 * k, side * 0.6 * k), 0.02, 0.038, &"root"),
				RigBuilder.pt(Vector3(x + 0.08, 0.6 * k, side * 0.56 * k), 0.018, 0.03, &"root"),
				RigBuilder.pt(Vector3(x + 0.1, 0.66 * k, side * 0.4 * k), 0.014, 0.018, &"root"),
			]
			b.loft(rib, HK, bone_col, bone_col.darkened(0.12), 8 if fine else 5, 3 if fine else 2, Vector3(1, 0, 0))
	# 두개골: 둥근 머리뼈와 길게 뻗은 주둥이, 텅 빈 눈구멍, 뒤로 휜 뿔 둘, 벌어진 아래턱과 이빨
	b.ellipsoid(Vector3(-1.55, 0.14, 0), Vector3(0.26, 0.2, 0.22), &"root", HK, bone_col, bone_col.darkened(0.2), 14)
	var snout: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(-1.7, 0.12, 0), 0.17, 0.13, &"root"),
		RigBuilder.pt(Vector3(-1.95, 0.08, 0), 0.12, 0.09, &"root"),
		RigBuilder.pt(Vector3(-2.18, 0.03, 0), 0.08, 0.06, &"root"),
	]
	b.loft(snout, HK, bone_col, bone_col.darkened(0.2), 12, 3, Vector3.UP, false, true)
	var jaw: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(-1.5, -0.02, 0), 0.15, 0.04, &"root"),
		RigBuilder.pt(Vector3(-1.85, -0.07, 0), 0.1, 0.035, &"root"),
		RigBuilder.pt(Vector3(-2.1, -0.1, 0), 0.06, 0.03, &"root"),
	]
	b.loft(jaw, HK, bone_col.darkened(0.05), bone_col.darkened(0.25), 10, 3, Vector3.UP)
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(-1.66, 0.19, side * 0.15), Vector3(0.07, 0.06, 0.05), &"root", HK, Color(0.16, 0.12, 0.09))
		b.ellipsoid(Vector3(-2.18, 0.06, side * 0.04), Vector3(0.03, 0.02, 0.02), &"root", HK, Color(0.18, 0.14, 0.1))
		b.cone(Vector3(-1.45, 0.26, side * 0.13), Vector3(-1.0, 0.5, side * 0.42), 0.075, &"root", HK, bone_col.darkened(0.08),
			Vector3(0.05, 0.12, side * 0.04), 8, Color(0.5, 0.42, 0.32))
		for t in 4:
			var tx := -1.8 - t * 0.09
			b.cone(Vector3(tx, 0.0, side * 0.06), Vector3(tx, -0.06, side * 0.065), 0.014, &"root", HK, Color(0.92, 0.88, 0.76), Vector3.ZERO, 5)
	b.pattern = Callable()
	return b.build().mesh


## 마른 덤불(선인장이 아닌, 잎 없는 가지 뭉치)
func _scatter_shrubs(rng: RandomNumberGenerator) -> void:
	var xfs: Array = []
	var tries := 0
	while xfs.size() < SHRUB_COUNT and tries < SHRUB_COUNT * 10:
		tries += 1
		var p := _random_spot(rng)
		if _blocked(p, 1.5):
			continue
		var s := rng.randf_range(0.16, 0.3)
		xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.7, s)), _ground(p) - Vector3.UP * 0.1))
	_emit_chunked(TreeKit.dead(7333), xfs, "DryShrubs", SHRUB_END, TreeKit.material(), false)


## 푸른 샘의 야자: 잎자루가 떨어져 나간 고리 자국이 층층이 난 휜 줄기(위로 갈수록 가늘다),
## 꼭대기에서 사방으로 휘어 늘어진 깃꼴 잎(가운데 잎줄기를 따라 잔잎이 아래로 처진다), 잎 밑의 열매 송이.
func _build_palms(rng: RandomNumberGenerator) -> void:
	var kit := MeshKit.Builder.new()
	var trunk := Color(0.5, 0.4, 0.29)
	var scar := Color(0.36, 0.28, 0.2)
	var leaf := Color(0.3, 0.46, 0.2)
	for i in 9:
		var a := TAU * float(i) / 9.0 + rng.randf_range(-0.2, 0.2)
		var p := DesertLayout.OASIS + Vector2(cos(a), sin(a)) * (DesertLayout.OASIS_RADIUS + rng.randf_range(3.0, 9.0))
		var base := _ground(p)
		var h := rng.randf_range(6.0, 9.0)
		var lean := Vector3(cos(a + 0.4), 0.0, sin(a + 0.4)) * rng.randf_range(0.8, 1.8)
		# 줄기: 짧은 마디(고리 자국)를 쌓는다. 밑동은 조금 굵게 부풀었다.
		var segs := int(h / 0.32)
		var prev := base - Vector3.UP * 0.3
		for k in segs:
			var t := float(k + 1) / segs
			var q := base + Vector3.UP * h * t + lean * t * t
			var r0 := lerpf(0.3, 0.17, sqrt(float(k) / segs)) + (0.08 if k < 2 else 0.0)
			var r1 := lerpf(0.3, 0.17, sqrt(t))
			kit.frustum(prev, q.lerp(prev, 0.25), r0 * 0.94, r1 * 1.02, 8, Color(scar, 0.0))
			kit.frustum(q.lerp(prev, 0.25), q, r1 * 1.02, r1 * 0.94, 8, Color(trunk * rng.randf_range(0.92, 1.05), 0.0))
			prev = q
		var top := prev
		kit.blob(top, 0.32, Color(trunk.darkened(0.2), 0.0), 0.0, rng, 0.2, Vector3(1.0, 0.8, 1.0))
		# 열매 송이
		for c in 7:
			var ca := rng.randf() * TAU
			kit.blob(top + Vector3(cos(ca) * 0.3, -0.35 - rng.randf() * 0.2, sin(ca) * 0.3), 0.11, Color(0.45, 0.32, 0.12, 0.0), 0.0, rng,
				0.1)
		# 깃꼴 잎 열둘: 잎줄기는 위로 솟았다가 바깥으로 휘어 처지고, 마디마다 양옆으로 잔잎이 늘어진다.
		for f in 12:
			var fa := TAU * float(f) / 12.0 + rng.randf_range(-0.15, 0.15)
			var dir := Vector3(cos(fa), 0.0, sin(fa))
			var side := dir.cross(Vector3.UP).normalized()
			var length := rng.randf_range(2.8, 3.6)
			var rise := rng.randf_range(0.2, 0.9) if f % 2 == 0 else rng.randf_range(-0.2, 0.4)
			var col := leaf * rng.randf_range(0.82, 1.1)
			var steps := 14
			var pts: Array[Vector3] = []
			for k in steps + 1:
				var t := float(k) / steps
				pts.append(top + dir * length * t + Vector3.UP * (rise * sin(t * PI * 0.9) * 1.6 - t * t * 1.4))
			for k in steps:
				var a0 := pts[k]
				var a1 := pts[k + 1]
				kit.frustum(a0, a1, 0.035 * (1.0 - float(k) / steps) + 0.008, 0.035 * (1.0 - float(k + 1) / steps) + 0.008, 4,
					Color(0.42, 0.42, 0.22, 0.0), 0.0, 0.0, false)
				if k == 0:
					continue
				var t := float(k) / steps
				var ll := 0.85 * sin(t * PI * 0.95) + 0.15
				for sg: float in [-1.0, 1.0]:
					var root := a0.lerp(a1, 0.5)
					var tip := root + side * sg * ll * 0.75 + dir * ll * 0.3 - Vector3.UP * ll * 0.65
					var w := (a1 - a0) * 0.22
					var c := Color(col * (0.9 + 0.12 * float(k % 2)), 0.0)
					kit.tri(root - w, root + w, tip, c, Vector3.UP)
					kit.tri(root - w, root + w, tip, c.darkened(0.15), -Vector3.UP)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.3
		cyl.height = h
		cs.shape = cyl
		cs.position = base + Vector3.UP * h * 0.5 + lean * 0.3
		_solid.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.name = "OasisPalms"
	mi.mesh = kit.commit()
	mi.material_override = MeshKit.solid_material()
	mi.visibility_range_end = 420.0
	add_child(mi)


## 거인의 뼈 골짜기: 모래에 반쯤 묻힌 커다란 짐승의 갈비뼈와 두개골(멀리서도 보이는 표지)
func _build_giant_bones() -> void:
	if _bone_mesh == null:
		return
	var at := DesertLayout.BONE_VALLEY
	var scale := 7.5
	var yaw := 0.6
	var mi := MeshInstance3D.new()
	mi.name = "GiantBones"
	mi.mesh = _bone_mesh
	mi.position = _ground(at) - Vector3.UP * 0.8
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * scale
	add_child(mi)
	var basis := Basis(Vector3.UP, yaw)
	# 등뼈와 두개골, 갈비뼈 끝(걸어서 사이로 지나갈 수 있다)
	_add_box(mi.position + basis * Vector3(0.05, 0.15, 0.1) * scale, Vector3(2.6 * scale, 0.7, 0.9), basis)
	var skull := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.32 * scale
	skull.shape = sph
	skull.position = mi.position + basis * Vector3(-1.6, 0.1, 0.0) * scale
	_solid.add_child(skull)
	for i in 6:
		for side: float in [-1.0, 1.0]:
			var rib := mi.position + basis * Vector3(-1.0 + i * 0.42 + 0.05, 0.3, side * 0.55) * scale
			_add_box(rib, Vector3(0.5, 0.55 * scale, 0.5), basis)


func _add_box(center: Vector3, size: Vector3, basis: Basis) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(basis, center)
	_solid.add_child(cs)
