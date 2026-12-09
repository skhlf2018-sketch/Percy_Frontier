class_name SikDecor
extends Node3D
## 식시티의 풍경(기획서 §23.1 사실적 재질과 조명의 스타일화된 리얼리즘): 한눈에 "옛날 세상"으로 읽히게.
## - 고인돌: 작은 것부터 큰 것까지(SikLayout.DOLMENS와 들판에 흩어진 것), 선돌(멘히르)
## - 바늘잎 나무 숲, 마른 나무, 덤불, 바위(퍼시 외곽권과 같은 사실적 나무·바위 모델)
## - 부족 야영지: 통나무 울타리, 움집, 망루, 토템 기둥, 모닥불 / 옛 사당: 선돌을 둥글게 세운 제사터, 가운데 고인돌, 토템, 상아 아치
## - 동굴 벼랑의 동굴 입구(깜깜한 바위 굴)
## 같은 메시는 MultiMesh 하나로 그리고, 충돌체는 고인돌·선돌·나무 밑동·바위·움집·울타리마다 하나(내비게이션 원본: nav_source 그룹).

const CHUNK := 128.0
const TREE_END := 520.0
const ROCK_END := 420.0

var layout: SikLayout
var terrain: SikTerrain
var body: StaticBody3D
## 움집·울타리·돌담·싸움터 울·고인돌의 상자 충돌체(내비게이션 원본: nav_source 그룹). 나무·바위는 body에 따로 있다.
var structures: StaticBody3D
## 세운 장식 수(테스트용): 종류(SikLayout.Deco) → 수
var counts: Dictionary = {}
var dolmen_count: int = 0
var hut_count: int = 0
var menhir_count: int = 0

## 메시 키 → [메시, 변환 목록, 재질(null이면 메시 재질), 보이는 거리]
var _batches: Dictionary = {}


func build(t: SikTerrain, l: SikLayout) -> void:
	terrain = t
	layout = l
	body = StaticBody3D.new()
	body.name = "SikColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	structures = StaticBody3D.new()
	structures.name = "SikStructures"
	structures.collision_layer = CombatLayers.WORLD
	structures.collision_mask = 0
	add_child(structures)
	for item: Array in layout.decor():
		var kind: int = item[0]
		var p: Vector2 = item[1]
		var s: float = item[2]
		var seed_v: int = item[3]
		var ang: float = item[4]
		var y := terrain.height_at(p.x, p.y)
		var xf := Transform3D(Basis(Vector3.UP, ang), Vector3(p.x, y, p.y))
		match kind:
			SikLayout.Deco.PINE:
				_add("pine:%d" % (seed_v % 3), _m("pine:%d" % (seed_v % 3), func() -> Mesh: return TreeKit.pine(31 + seed_v % 3)), xf.scaled_local(Vector3.ONE * s * 1.15), TreeKit.material(),
					TREE_END)
				_cyl(Vector3(p.x, y + 2.0, p.y), 0.35 * s, 4.0)
			SikLayout.Deco.BROADLEAF:
				_add("broad:%d" % (seed_v % 3), _m("broad:%d" % (seed_v % 3), func() -> Mesh: return TreeKit.broadleaf(11 + seed_v % 3)), xf.scaled_local(Vector3.ONE * s), TreeKit.material(),
					TREE_END)
				_cyl(Vector3(p.x, y + 2.0, p.y), 0.35 * s, 4.0)
			SikLayout.Deco.DEAD_TREE:
				_add("dead:%d" % (seed_v % 2), _m("dead:%d" % (seed_v % 2), func() -> Mesh: return TreeKit.dead(51 + seed_v % 2)), xf.scaled_local(Vector3.ONE * s), TreeKit.material(),
					TREE_END)
				_cyl(Vector3(p.x, y + 2.0, p.y), 0.3 * s, 4.0)
			SikLayout.Deco.BUSH:
				_add("bush:%d" % (seed_v % 3), _m("bush:%d" % (seed_v % 3), func() -> Mesh: return TreeKit.bush(71 + seed_v % 3)), xf.scaled_local(Vector3.ONE * s), TreeKit.material(),
					ROCK_END)
			SikLayout.Deco.ROCK:
				var rs := s * 1.6
				_add("rock:%d" % (seed_v % 4), _rock(seed_v % 4),
					xf.scaled_local(Vector3.ONE * rs), null, ROCK_END)
				_cyl(Vector3(p.x, y + 0.6 * rs, p.y), 0.85 * rs, 1.6 * rs)
			SikLayout.Deco.MENHIR:
				_menhir(Vector2(p.x, p.y), seed_v % 6, ang, s)
			SikLayout.Deco.DOLMEN:
				_dolmen(p, int(s), seed_v % 3, ang)
		counts[kind] = int(counts.get(kind, 0)) + 1
	_camp()
	_shrine()
	_caves()


## 모은 장식을 MultiMesh로 그린다(마을·싸움터가 장식을 다 더한 뒤 SikWorld가 한 번 부른다).
func finish() -> void:
	for key: String in _batches:
		var bt: Array = _batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bt[0]
		var list: Array = bt[1]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Decor_%s" % key.replace(":", "_").replace("@", "_").replace(",", "_")
		mmi.multimesh = mm
		if bt[2] != null:
			mmi.material_override = bt[2]
		mmi.visibility_range_end = float(bt[3])
		mmi.visibility_range_end_margin = 20.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)


## 메시를 한 번만 만든다(같은 키는 나눠 쓴다).
static var _meshes: Dictionary = {}


static func _m(key: String, maker: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = maker.call()
	return _meshes[key]


static func _rock(v: int) -> Mesh:
	return _m("rock:%d" % v, func() -> Mesh: return RockKit.boulder(91 + v, 0.5 + 0.15 * float(v)))


## 같은 메시를 CHUNK(m) 구역마다 MultiMesh 하나로 모은다(구역마다 따로 그려야 보이는 거리·가려짐이 제대로 든다).
func _add(key: String, mesh: Mesh, xf: Transform3D, mat: Material, end: float) -> void:
	var ck := "%s@%d,%d" % [key, floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK)]
	if not _batches.has(ck):
		_batches[ck] = [mesh, [], mat, end]
	((_batches[ck] as Array)[1] as Array).append(xf)


func _cyl(center: Vector3, radius: float, height: float) -> void:
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position = center
	body.add_child(cs)


func _box(center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	structures.add_child(cs)


## 고인돌 하나(크기 0~2): 덮개돌과 받침돌 자리에 충돌체
func _dolmen(p: Vector2, size: int, variant: int, yaw: float) -> void:
	var y := minf(terrain.height_at(p.x, p.y), terrain.height_at(p.x + 1.5, p.y + 1.5))
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y, p.y))
	_add("dolmen:%d:%d" % [size, variant], SikKit.dolmen(size, variant), xf, null, ROCK_END + 120.0)
	var half := SikKit.dolmen_half(size)
	var top := SikKit.dolmen_top(size)
	var th := float((SikKit.DOLMEN_SIZES[size] as Array)[3])
	_box(Vector3(p.x, y + top - th * 0.5, p.y), Vector3(half.x * 2.0, th, half.y * 2.0), yaw)
	for sx: float in [-1.0, 1.0]:
		var leg := Basis(Vector3.UP, yaw) * Vector3(sx * half.x * 0.62, 0, 0)
		_box(Vector3(p.x + leg.x, y + (top - th) * 0.5, p.y + leg.z), Vector3(0.5 + 0.2 * size, top - th, half.y * 1.2), yaw)
	dolmen_count += 1


func _menhir(p: Vector2, variant: int, yaw: float, s: float = 1.0) -> void:
	var y := terrain.height_at(p.x, p.y)
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y, p.y)).scaled_local(Vector3.ONE * clampf(s, 0.8, 1.3))
	_add("menhir:%d" % variant, SikKit.menhir(variant), xf, null, ROCK_END + 80.0)
	_cyl(Vector3(p.x, y + 1.6, p.y), 0.6 * s, 3.2)
	menhir_count += 1


## 움집 하나(앞이 at → look 쪽)
func hut(p: Vector2, look: Vector2, variant: int) -> void:
	var d := look - p
	var yaw := atan2(-d.x, -d.y)
	var y := terrain.height_at(p.x, p.y)
	_add("hut:%d" % variant, SikKit.hut(variant), Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y, p.y)), MeshKit.solid_material(),
		TREE_END)
	_cyl(Vector3(p.x, y + 1.6, p.y), 2.7, 3.2)
	hut_count += 1


func _solid(key: String, mesh: Mesh, p: Vector2, yaw: float) -> void:
	var y := terrain.height_at(p.x, p.y)
	_add(key, mesh, Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y, p.y)), MeshKit.solid_material(), TREE_END)


## 부족 야영지: 둥근 통나무 울타리(남쪽 입구), 움집 다섯, 망루 둘, 토템 기둥, 가운데 모닥불 자리
func _camp() -> void:
	var c := SikLayout.CAMP
	var r := SikLayout.CAMP_RADIUS - 4.0
	var n := int(TAU * r / 0.42)
	for i in n:
		var a := TAU * float(i) / float(n)
		var dir := Vector2(sin(a), -cos(a))
		# 남쪽(+Z) 입구와 길 쪽은 비운다
		if dir.y > 0.93:
			continue
		var at := c + dir * r
		_solid("stake:%d" % (i % 3), SikKit.stake(i % 3), at, float(i) * 0.7)
	for i in 24:
		var a0 := TAU * float(i) / 24.0
		var dir0 := Vector2(sin(a0), -cos(a0))
		if dir0.y > 0.9:
			continue
		var a1 := TAU * float(i + 1) / 24.0
		var mid := (dir0 + Vector2(sin(a1), -cos(a1))) * 0.5 * r
		var y := terrain.height_at(c.x + mid.x, c.y + mid.y)
		_box(Vector3(c.x + mid.x, y + 1.6, c.y + mid.y), Vector3(r * TAU / 24.0 + 0.4, 3.6, 0.5), atan2(-mid.x, -mid.y))
	var huts := [Vector2(-22, -14), Vector2(-8, -26), Vector2(12, -24), Vector2(24, -8), Vector2(-26, 8)]
	for i in huts.size():
		hut(c + (huts[i] as Vector2), c, i % 3)
	for at: Vector2 in [Vector2(-30, 24), Vector2(30, 24)]:
		_solid("watchtower", SikKit.watchtower(), c + at, atan2(at.x, at.y))
		_box(Vector3(c.x + at.x, terrain.height_at(c.x + at.x, c.y + at.y) + 3.0, c.y + at.y), Vector3(2.8, 6.0, 2.8))
	_solid("totem", SikKit.totem(), c + Vector2(0, -6), 0.0)
	_cyl(Vector3(c.x, terrain.height_at(c.x, c.y - 6.0) + 2.4, c.y - 6.0), 0.45, 4.8)
	_solid("fire_pit", SikKit.fire_pit(), c + Vector2(0, 6), 0.0)


## 옛 사당: 선돌 열넷을 둥글게 세우고 가운데에 큰 고인돌, 토템 둘, 남쪽에 매머드 상아 아치
func _shrine() -> void:
	var c := SikLayout.SHRINE
	for i in 14:
		var a := TAU * float(i) / 14.0
		if absf(wrapf(a - PI, -PI, PI)) < 0.2:
			continue
		_menhir(c + Vector2(sin(a), -cos(a)) * 20.0, i % 6, a, 1.15)
	_dolmen(c, 2, 1, 0.3)
	for sx: float in [-1.0, 1.0]:
		var at := c + Vector2(sx * 8.0, 9.0)
		_solid("totem", SikKit.totem(), at, 0.0)
		_cyl(Vector3(at.x, terrain.height_at(at.x, at.y) + 2.4, at.y), 0.45, 4.8)
	var arch := c + Vector2(0, 24.0)
	var y := terrain.height_at(arch.x, arch.y)
	_add("tusk_arch", SikKit.tusk_arch(), Transform3D(Basis(), Vector3(arch.x, y, arch.y)), null, TREE_END)


## 동굴 벼랑의 동굴 입구 셋: 커다란 바위 둘 사이의 깜깜한 굴
func _caves() -> void:
	var spots := [Vector2(-330, -380), Vector2(-250, -392), Vector2(-180, -375)]
	for i in spots.size():
		var p: Vector2 = spots[i]
		var y := terrain.height_at(p.x, p.y)
		for sx: float in [-1.0, 1.0]:
			var at := Vector3(p.x + sx * 3.4, y - 0.5, p.y)
			_add("rock:%d" % ((i + 1) % 4), _rock((i + 1) % 4),
				Transform3D(Basis(Vector3.UP, sx), at).scaled_local(Vector3(3.2, 4.2, 3.0)), null, ROCK_END)
			_cyl(at + Vector3.UP * 2.5, 2.6, 5.0)
		var mouth := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 2.2
		sm.height = 3.6
		mouth.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.02, 0.018, 0.015)
		m.roughness = 1.0
		mouth.material_override = m
		mouth.position = Vector3(p.x, y + 0.8, p.y + 0.6)
		mouth.scale = Vector3(1.0, 1.0, 0.5)
		add_child(mouth)
		_add("rock:0", _rock(0), Transform3D(Basis(), Vector3(p.x, y + 2.6, p.y + 1.0)).scaled_local(Vector3(4.5, 2.0, 3.5)),
			null, ROCK_END)
