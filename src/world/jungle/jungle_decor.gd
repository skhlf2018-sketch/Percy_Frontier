class_name JungleDecor
extends Node3D
## 베르데온 밀림의 랜드마크와 풍경(배치만 여기서 정하고, 모양은 JungleTreeKit·RockKit·StructureKit이 만든다).
## - 관문 야영지(천막·상자·깃발·모닥불), 강 여울의 디딤돌
## - 「덩굴 신전」: 이끼 낀 돌로 쌓은 4단 계단식 신전(남쪽 계단으로 오른다), 꼭대기 사당, 무너진 기둥, 늘어진 덩굴
## - 「거목의 뿌리」: 하늘을 덮는 거목과 그 밑을 지나는 아치 뿌리(뿌리에 충돌체가 있다)
## - 「투숭이 바위」의 큰 바위들, 폭포 웅덩이 둘레 바위, 「안개 늪」의 마른 나무·쓰러진 통나무·수련 잎
## 넓은 지도라 늪·여울의 작은 것들은 MultiMesh로 묶고 거리(visibility range)에 따라 그리지 않는다.

const STONE := Color(0.56, 0.54, 0.47)
const DARK_STONE := Color(0.42, 0.41, 0.36)
## 신전 단 높이와 단 수
const TIER_HEIGHT := 2.6
const TIERS := 4

var terrain: JungleTerrain
var layout: JungleLayout
## 거목(랜드마크) 메시
var great_tree: MeshInstance3D
## 신전 꼭대기(사당 앞) 자리
var temple_top := Vector3.ZERO

var _solid: StaticBody3D


func build(t: JungleTerrain, l: JungleLayout) -> void:
	terrain = t
	layout = l
	_solid = StaticBody3D.new()
	_solid.name = "DecorColliders"
	_solid.collision_layer = CombatLayers.WORLD
	_solid.collision_mask = 0
	add_child(_solid)
	var rng := RandomNumberGenerator.new()
	rng.seed = JungleLayout.SEED + 101
	_build_camp()
	_build_temple(rng)
	_build_great_tree()
	_build_monkey_rocks(rng)
	_build_falls_rocks(rng)
	_build_ford_stones(rng)
	_build_swamp(rng)


func _ground(p: Vector2) -> Vector3:
	return terrain.point_at(p)


func _add_box(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(basis, center)
	_solid.add_child(cs)


func _add_sphere(center: Vector3, radius: float) -> void:
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius
	cs.shape = sh
	cs.position = center
	_solid.add_child(cs)


func _add_capsule(a: Vector3, b: Vector3, radius: float) -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = a.distance_to(b) + radius * 2.0
	cs.shape = cap
	var dir := (b - a).normalized()
	var basis := Basis.IDENTITY
	if absf(dir.dot(Vector3.UP)) < 0.999:
		var axis := Vector3.UP.cross(dir).normalized()
		basis = Basis(axis, Vector3.UP.angle_to(dir))
	cs.transform = Transform3D(basis, (a + b) * 0.5)
	_solid.add_child(cs)


# --- 관문 야영지 ---

## 탐사대 야영지: 천막 둘, 상자 더미, 깃발, 모닥불(불빛), 말뚝 울타리
func _build_camp() -> void:
	var set := StructureKit.Set.new()
	var c := JungleLayout.GATE
	var base := _ground(c)
	var canvas := Color(0.62, 0.56, 0.42)
	var wood := Color(0.45, 0.32, 0.2)
	# 돌아가는 포탈(관문 + (-9, 7))과 거점·모닥불을 비켜 선다.
	var tent_spots: Array[Vector2] = [c + Vector2(-12, -6), c + Vector2(-16, 4)]
	for k in tent_spots.size():
		var tp := tent_spots[k]
		var g := _ground(tp)
		var yaw := 0.4 + k * 1.1
		var basis := Basis(Vector3.UP, yaw)
		# A자 천막: 비스듬한 두 판과 앞뒤 기둥
		for s: float in [-1.0, 1.0]:
			var slope := basis * Basis(Vector3.FORWARD, s * 0.62)
			set.of(&"plaster").box(g + basis * Vector3(s * 0.85, 1.05, 0), Vector3(0.06, 2.4, 3.6), canvas, slope)
		for f: float in [-1.0, 1.0]:
			set.of(&"wood").box(g + basis * Vector3(0, 1.0, f * 1.8), Vector3(0.12, 2.0, 0.12), wood, basis)
		_add_box(g + basis * Vector3(0, 0.9, 0), Vector3(2.2, 1.8, 3.6), basis)
	# 상자 더미
	for i in 5:
		var p := c + Vector2(6 + (i % 3) * 1.1, -10 + (i / 3) * 1.2)
		var g := _ground(p)
		var sz := Vector3(1.0, 0.8, 1.0)
		set.of(&"wood").box(g + Vector3(0, 0.4 + (0.8 if i == 4 else 0.0), 0), sz, wood.lightened(0.1), Basis(Vector3.UP, i * 0.3))
		_add_box(g + Vector3(0, 0.4, 0), sz)
	# 깃대와 깃발
	var pole := _ground(c + Vector2(4, 6))
	set.of(&"wood").frustum(pole, pole + Vector3.UP * 6.0, 0.08, 0.06, 8, wood)
	set.of(&"plaster").box(pole + Vector3(0.75, 5.3, 0), Vector3(1.4, 0.9, 0.04), Color(0.24, 0.5, 0.42))
	# 말뚝 울타리(반원)
	for i in 14:
		var a := lerpf(-0.4, PI + 0.4, float(i) / 13.0)
		var p := c + Vector2(cos(a), sin(a)) * 21.0
		var g := _ground(p)
		set.of(&"wood").frustum(g - Vector3.UP * 0.3, g + Vector3.UP * 1.4, 0.1, 0.08, 6, wood.darkened(0.1))
	set.emit(self, "Camp", base.y)
	# 모닥불
	var fire_at := _ground(c + Vector2(-2, 2))
	var b := MeshKit.Builder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5151
	for i in 8:
		var a := TAU * float(i) / 8.0
		b.blob(fire_at + Vector3(cos(a), 0.1, sin(a)) * 0.7, 0.22, Color(0.4, 0.4, 0.38), 0.0, rng, 0.2, Vector3(1, 0.7, 1))
	for i in 3:
		var a := TAU * float(i) / 3.0
		b.frustum(fire_at + Vector3(cos(a), 0.05, sin(a)) * 0.45, fire_at + Vector3(0, 0.5, 0), 0.07, 0.05, 6, wood.darkened(0.3))
	var mi := MeshInstance3D.new()
	mi.name = "Campfire"
	mi.mesh = b.commit()
	mi.material_override = MeshKit.solid_material()
	add_child(mi)
	var flame := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.8
	flame.mesh = sm
	flame.material_override = CombatFx.glow_material(Color(1.0, 0.55, 0.2), 3.0)
	flame.position = fire_at + Vector3.UP * 0.55
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.light_energy = 2.2
	light.omni_range = 12.0
	light.position = fire_at + Vector3.UP * 1.2
	add_child(light)


# --- 덩굴 신전 ---

## 4단 계단식 신전(가운데 RUINS): 단마다 이끼 낀 돌 띠, 남쪽 계단, 꼭대기 사당(검은 문), 무너진 기둥과 떨어진 돌, 늘어진 덩굴.
func _build_temple(rng: RandomNumberGenerator) -> void:
	var set := StructureKit.Set.new()
	var c := JungleLayout.RUINS
	var base_y := JungleLayout.RUINS_HEIGHT - 0.2
	var center := Vector3(c.x, base_y, c.y)
	var vines := TreeKit.new()
	for i in TIERS:
		var half := 13.0 - 3.0 * i
		var y0 := base_y + TIER_HEIGHT * i
		var size := Vector3(half * 2.0, TIER_HEIGHT, half * 2.0)
		var mid := Vector3(c.x, y0 + TIER_HEIGHT * 0.5, c.y)
		set.of(&"stone").box(mid, size, STONE * rng.randf_range(0.92, 1.05))
		# 단 가장자리의 튀어나온 돌 띠(그늘이 져 단이 또렷하다)
		set.of(&"stone").box(mid + Vector3(0, TIER_HEIGHT * 0.5 - 0.15, 0), Vector3(size.x + 0.5, 0.3, size.z + 0.5), DARK_STONE)
		_add_box(mid, size)
		# 덩굴: 단 가장자리에서 늘어진다.
		for k in 6:
			var side := rng.randi() % 4
			var along := rng.randf_range(-half * 0.8, half * 0.8)
			var edge := Vector3(along, 0, half + 0.2) if side == 0 else (Vector3(along, 0, -half - 0.2) if side == 1 \
				else (Vector3(half + 0.2, 0, along) if side == 2 else Vector3(-half - 0.2, 0, along)))
			JungleTreeKit._liana(vines, rng, Vector3(c.x, y0 + TIER_HEIGHT, c.y) + edge, rng.randf_range(1.6, TIER_HEIGHT * (i + 1) * 0.8))
	# 꼭대기 사당
	var top_y := base_y + TIER_HEIGHT * TIERS
	temple_top = Vector3(c.x, top_y, c.y + 2.5)
	set.of(&"stone").box(Vector3(c.x, top_y + 2.0, c.y - 1.0), Vector3(6.0, 4.0, 5.0), STONE)
	set.of(&"stone").box(Vector3(c.x, top_y + 4.3, c.y - 1.0), Vector3(7.0, 0.6, 6.0), DARK_STONE)
	set.of(&"stone").box(Vector3(c.x, top_y + 1.4, c.y + 1.52), Vector3(1.8, 2.8, 0.1), Color(0.06, 0.06, 0.05))
	_add_box(Vector3(c.x, top_y + 2.0, c.y - 1.0), Vector3(6.0, 4.0, 5.0))
	# 남쪽 계단(경사면 충돌체 + 계단 돌)
	var stair_top := Vector3(c.x, top_y, c.y + 4.2)
	var stair_bottom := Vector3(c.x, base_y, c.y + 13.0 + 8.0)
	var dir := stair_top - stair_bottom
	var length := dir.length()
	var pitch := atan2(dir.y, -dir.z)
	var basis := Basis(Vector3.RIGHT, pitch)
	_add_box((stair_top + stair_bottom) * 0.5 - basis * Vector3(0, 0.3, 0), Vector3(5.0, 0.6, length), basis)
	var steps := int(length / 0.55)
	for s in steps:
		var t := (float(s) + 0.5) / float(steps)
		var p := stair_bottom.lerp(stair_top, t)
		set.of(&"stone").box(p + Vector3(0, -0.15, 0), Vector3(5.0, 0.42, 0.62), STONE.lightened(0.05) * rng.randf_range(0.9, 1.05))
	for s: float in [-1.0, 1.0]:
		set.of(&"stone").box((stair_top + stair_bottom) * 0.5 + Vector3(s * 2.8, 0.2, 0), Vector3(0.6, 1.0, length), DARK_STONE, basis)
	# 무너진 기둥과 떨어진 돌
	for i in 8:
		var a := TAU * float(i) / 8.0 + 0.3
		var p := c + Vector2(cos(a), sin(a)) * rng.randf_range(20.0, 28.0)
		if absf(p.x - c.x) < 4.0 and p.y > c.y:
			continue
		var g := _ground(p)
		var h := rng.randf_range(1.5, 5.0)
		set.of(&"stone").frustum(g - Vector3.UP * 0.3, g + Vector3.UP * h, 0.7, 0.62, 10, STONE * rng.randf_range(0.85, 1.0))
		_add_box(g + Vector3.UP * h * 0.5, Vector3(1.3, h, 1.3))
		if rng.randf() < 0.6:
			var drum := g + Vector3(rng.randf_range(-3, 3), 0.35, rng.randf_range(-3, 3))
			set.of(&"stone").box(drum, Vector3(1.2, 0.7, 1.2), STONE * 0.9, Basis(Vector3.UP, rng.randf() * TAU))
	set.emit(self, "Temple", base_y)
	var vm := MeshInstance3D.new()
	vm.name = "TempleVines"
	vm.mesh = vines.commit()
	vm.material_override = TreeKit.material()
	add_child(vm)


# --- 거목의 뿌리 ---

func _build_great_tree() -> void:
	var roots: Array = []
	var mesh := JungleTreeKit.great_tree(7007, roots)
	var at := _ground(JungleLayout.GREAT_TREE) - Vector3.UP * 0.4
	great_tree = MeshInstance3D.new()
	great_tree.name = "GreatTree"
	great_tree.mesh = mesh
	great_tree.material_override = TreeKit.material()
	great_tree.position = at
	add_child(great_tree)
	# 줄기 다발(원기둥)과 아치 뿌리(마디마다 캡슐)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 5.0
	cyl.height = 26.0
	cs.shape = cyl
	cs.position = at + Vector3.UP * 13.0
	_solid.add_child(cs)
	for r: Array in roots:
		var pts: Array = r[0]
		var rr: Array = r[1]
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			_add_capsule(at + a, at + b, maxf(float(rr[i]) * 0.85, 0.3))


# --- 바위 ---

func _boulder(set_parent: Node3D, mesh: Mesh, at: Vector3, scale: float, yaw: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), at)
	mi.visibility_range_end = 360.0
	set_parent.add_child(mi)
	_add_sphere(at + Vector3.UP * scale * 0.3, scale * 0.85)


## 투숭이 바위: 이끼 낀 큰 바위들(정글투숭이가 올라앉는 자리)
func _build_monkey_rocks(rng: RandomNumberGenerator) -> void:
	var holder := Node3D.new()
	holder.name = "MonkeyRocks"
	add_child(holder)
	var meshes: Array[Mesh] = []
	for i in 3:
		meshes.append(RockKit.boulder(1301 + i, 0.75 + 0.1 * i))
	for i in 16:
		var a := rng.randf() * TAU
		var d := rng.randf_range(6.0, JungleLayout.MONKEY_RADIUS * 0.85)
		var p := JungleLayout.MONKEY_ROCKS + Vector2(cos(a), sin(a)) * d
		if layout.distance_to_path(p) < JungleLayout.PATH_HALF_WIDTH + 6.0:
			continue
		_boulder(holder, meshes[i % meshes.size()], _ground(p) - Vector3.UP * 0.6, rng.randf_range(2.6, 5.5), rng.randf() * TAU)


## 폭포 웅덩이 둘레와 절벽 밑의 바위
func _build_falls_rocks(rng: RandomNumberGenerator) -> void:
	var holder := Node3D.new()
	holder.name = "FallsRocks"
	add_child(holder)
	var mesh := RockKit.boulder(1401, 0.7)
	var pool := JungleLayout.falls_pool()
	for i in 12:
		var a := rng.randf() * TAU
		var p := pool + Vector2(cos(a), sin(a)) * (JungleLayout.POOL_RADIUS + rng.randf_range(1.0, 6.0))
		if JungleLayout.plateau_mask(p) > 0.3 or layout.distance_to_river(p) < JungleLayout.RIVER_HALF_WIDTH + 1.0:
			continue
		_boulder(holder, mesh, _ground(p) - Vector3.UP * 0.5, rng.randf_range(1.4, 3.0), rng.randf() * TAU)


## 강 여울의 디딤돌(장식, 충돌 없음: 여울은 걸어서 건넌다)
func _build_ford_stones(rng: RandomNumberGenerator) -> void:
	var b := MeshKit.Builder.new()
	var line := layout.river_line()
	var at := JungleLayout.FORD
	var tangent := Vector2(1, 1).normalized()
	for i in line.size() - 1:
		if line[i].distance_to(at) < 12.0:
			tangent = (line[i + 1] - line[i]).normalized()
			break
	var across := Vector2(-tangent.y, tangent.x)
	for k in 9:
		var p := at + across * (-JungleLayout.RIVER_HALF_WIDTH - 1.0 + k * 2.2) + tangent * rng.randf_range(-0.6, 0.6)
		var g := Vector3(p.x, maxf(terrain.height_at(p.x, p.y), JungleLayout.WATER_LEVEL - 0.5), p.y)
		b.blob(g + Vector3.UP * 0.1, rng.randf_range(0.55, 0.8), Color(0.42, 0.42, 0.38), 0.0, rng, 0.18, Vector3(1.2, 0.5, 1.0), -0.2)
	var mi := MeshInstance3D.new()
	mi.name = "FordStones"
	mi.mesh = b.commit()
	mi.material_override = MeshKit.solid_material()
	add_child(mi)


# --- 안개 늪 ---

## 마른 나무, 쓰러진 통나무, 물 위의 수련 잎
func _build_swamp(rng: RandomNumberGenerator) -> void:
	var dead: Array = [TreeKit.dead(5501), TreeKit.dead(5502)]
	var per: Array = [[], []]
	var logs := TreeKit.new()
	var pads := MeshKit.Builder.new()
	for i in 70:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * JungleLayout.SWAMP_RADIUS
		var p := JungleLayout.SWAMP + Vector2(cos(a), sin(a)) * d
		var h := terrain.height_at(p.x, p.y)
		var kind := rng.randf()
		if layout.distance_to_path(p) < JungleLayout.PATH_HALF_WIDTH + 3.0 or layout.is_clear_area(p, 0.0):
			continue
		if h < JungleLayout.WATER_LEVEL - 0.1:
			# 물 위: 수련 잎(둥근 잎 판 서너 장)
			for k in rng.randi_range(2, 4):
				var q := Vector3(p.x + rng.randf_range(-1.5, 1.5), JungleLayout.WATER_LEVEL + 0.02, p.y + rng.randf_range(-1.5, 1.5))
				pads.disc(q, rng.randf_range(0.35, 0.6), 10, Color(0.24, 0.4, 0.14) * rng.randf_range(0.85, 1.1), Vector3.UP)
			continue
		if kind < 0.55:
			var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.4)),
				Vector3(p.x, h - 0.2, p.y))
			(per[rng.randi() % 2] as Array).append(t)
		else:
			# 쓰러진 통나무
			var yaw := rng.randf() * TAU
			var dir := Vector3(cos(yaw), 0.0, sin(yaw))
			var length := rng.randf_range(4.0, 8.0)
			var a0 := Vector3(p.x, h + 0.15, p.y) - dir * length * 0.5
			var a1 := a0 + dir * length
			a1.y = terrain.height_at(a1.x, a1.z) + 0.2
			logs.tube([a0, a0.lerp(a1, 0.5) + Vector3.UP * 0.1, a1] as Array[Vector3], [0.42, 0.38, 0.32] as Array[float], 8,
				Color(0.3, 0.26, 0.2), [0.0, 0.0, 0.0] as Array[float])
			_add_capsule(a0, a1, 0.38)
	for v in 2:
		var list: Array = per[v]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = dead[v]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "SwampDeadTrees%d" % v
		mmi.multimesh = mm
		mmi.material_override = TreeKit.material()
		mmi.visibility_range_end = 320.0
		add_child(mmi)
	var lm := MeshInstance3D.new()
	lm.name = "SwampLogs"
	lm.mesh = logs.commit()
	lm.material_override = TreeKit.material()
	lm.visibility_range_end = 260.0
	add_child(lm)
	var pm := MeshInstance3D.new()
	pm.name = "LilyPads"
	pm.mesh = pads.commit()
	pm.material_override = MeshKit.solid_material()
	pm.visibility_range_end = 160.0
	pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pm)
