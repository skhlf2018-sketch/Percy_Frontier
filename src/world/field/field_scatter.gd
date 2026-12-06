class_name FieldScatter
extends Node3D
## 나무·바위·덤불·들꽃 배치(같은 시드로 항상 같은 숲이 만들어진다).
## 넓은 지도(1,440m)에서도 불러오는 시간과 그리기 비용이 크게 늘지 않게:
## - 자리는 64m 구역마다 따로 정한다(구역마다 고정 시드, 여러 스레드). 결과는 WorldCache에 남겨 다음부터 읽는다.
## - 나무 밑동과 큰 바위의 충돌체는 노드 없이 물리 서버에 직접 넣는다(192m 큰 구역마다 정적 몸체 하나).
## - 그리기는 거리별 3단계: 가까운 모델(64m 구역, 플레이어 둘레에만 만든다) → 먼 모델(64m 구역, 둘레 420m 안에만 만든다)
##   → 아주 먼 모델(192m 큰 구역 하나로 묶은 것, 늘 있다). 아주 먼 모델이 가까워지면 숨고 그 구역의 먼 모델이
##   대신 보인다(visibility_parent, 계층 LOD).
## - 들꽃은 플레이어 둘레 80m 안의 32m 구역에만 그때그때 만든다.

const CHUNK := 64.0
## 큰 구역 = 3×3 구역(192m)
const SUPER := 3
const NEAR_END := 84.0
const FAR_BEGIN := 70.0
const SUPER_BEGIN := 230.0
const BUSH_FAR_END := 190.0
const ROCK_END := 300.0
## 가까운 모델·먼 모델 구역을 만들어 두는 거리(구역 가운데까지)
const NEAR_STREAM := 150.0
const FAR_STREAM := 420.0
const FLOWER_CHUNK := 32.0
const FLOWER_STREAM := 80.0
const FLOWER_END := 70.0
## 한 프레임에 새로 만드는 구역 수(걸을 때 끊기지 않게)
const BUILDS_PER_FRAME := 3
## 나무 밑동 충돌체 높이
const TRUNK_HEIGHT := 5.0

## 자리 계산에 쓰이는 스크립트(고치면 캐시를 새로 만든다)
const SCRIPTS: Array[String] = ["res://src/world/field/field_scatter.gd", "res://src/world/field/field_layout.gd",
	"res://src/world/terrain_grid.gd", "res://src/world/polyline_index.gd"]

enum Kind { BROADLEAF, PINE, DEAD, BUSH, ROCK, FLOWER }
const VARIANTS := {Kind.BROADLEAF: 4, Kind.PINE: 3, Kind.DEAD: 2, Kind.BUSH: 3, Kind.ROCK: 4, Kind.FLOWER: 3}

## 모델은 한 번 만들어 둔다(지역을 다시 만들 때도 같다).
static var _mesh_cache: Dictionary = {}

var terrain: FieldTerrain
var layout: FieldLayout
## 가까운 모델·들꽃을 둘레에 만들 대상(플레이어)
var focus: Node3D
## 배치된 나무 위치(지도 그림 등 다른 시스템이 쓴다)
var tree_positions: Array[Vector3] = []
## 덤불 위치(살인토끼 매복 후보)
var bush_positions: Array[Vector3] = []

var _n: int = 0
var _super_n: int = 0
## 구역 번호 → {"k:v": PackedFloat32Array(변환 12개씩), "trees": PackedVector4Array(x,y,z,r), "rocks": ..., "bushes": ...}
var _chunks: Array = []
var _near_nodes: Dictionary = {}     # 구역 번호 → Array[Node]
var _far_nodes: Dictionary = {}
var _flower_nodes: Dictionary = {}   # Vector2i → Array[Node]
var _super_nodes: Dictionary = {}    # "큰 구역:종류" → MultiMeshInstance3D
var _bodies: Array[RID] = []
var _shapes: Dictionary = {}         # "c반지름" / "s반지름" → RID
var _last_focus := Vector2.INF
var _filled := false
var _parts: Array = []
var _mutex := Mutex.new()


func build(field_terrain: FieldTerrain, field_layout: FieldLayout) -> void:
	terrain = field_terrain
	layout = field_layout
	_n = int(ceil(FieldLayout.HALF_SIZE * 2.0 / CHUNK))
	_super_n = int(ceil(float(_n) / SUPER))
	_compute_chunks()
	for ci in _chunks.size():
		var c: Dictionary = _chunks[ci]
		var trees: PackedVector4Array = c.trees
		for t in trees:
			tree_positions.append(Vector3(t.x, t.y, t.z))
		var bushes: PackedVector3Array = c.bushes
		for b in bushes:
			bush_positions.append(b)
	_build_colliders()
	_build_super_models()
	_build_rocks()


static func clear_cache() -> void:
	_mesh_cache.clear()


func _exit_tree() -> void:
	for b in _bodies:
		PhysicsServer3D.free_rid(b)
	_bodies.clear()
	for k: String in _shapes:
		PhysicsServer3D.free_rid(_shapes[k])
	_shapes.clear()


# --- 모델 ---

static func _meshes(kind: int, far: bool) -> Array:
	var key := "%d:%s" % [kind, "far" if far else "near"]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var list: Array = []
	match kind:
		Kind.BROADLEAF:
			for i in 4:
				list.append(TreeKit.broadleaf(11 + i, 0) if far else TreeKit.broadleaf(11 + i))
		Kind.PINE:
			for i in 3:
				list.append(TreeKit.pine(31 + i, 0) if far else TreeKit.pine(31 + i))
		Kind.DEAD:
			# 마른 나무는 먼 모델이 따로 없다(가지뿐이라 가볍다).
			if far:
				list = _meshes(Kind.DEAD, false)
			else:
				for i in 2:
					list.append(TreeKit.dead(51 + i))
		Kind.BUSH:
			for i in 3:
				list.append(TreeKit.bush(71 + i, 0) if far else TreeKit.bush(71 + i))
		Kind.ROCK:
			for i in 4:
				list.append(RockKit.boulder(91 + i, 0.5 + 0.15 * float(i)))
		Kind.FLOWER:
			list = [
				MeshKit.flower_tuft(111, Color(0.95, 0.93, 0.85)),
				MeshKit.flower_tuft(112, Color(0.98, 0.82, 0.25)),
				MeshKit.flower_tuft(113, Color(0.66, 0.5, 0.92)),
			]
	_mesh_cache[key] = list
	return list


## 아주 먼 모델(삼각형 40개 안팎, TreeKit.distant)
static func _distant_mesh(kind: int) -> Mesh:
	var key := "%d:distant" % kind
	if not _mesh_cache.has(key):
		var k := 0
		match kind:
			Kind.PINE:
				k = 1
			Kind.DEAD:
				k = 2
		_mesh_cache[key] = TreeKit.distant(k, 900 + kind)
	return _mesh_cache[key]


## 아주 먼 나무는 세 그루 가운데 두 그루만 조금 크게 그린다(숲의 덩어리는 같고 그리는 양은 줄어든다).
static func _thin(data: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var count := data.size() / 12
	out.resize((count - count / 3) * 12)
	var j := 0
	for i in count:
		if i % 3 == 2:
			continue
		var k := i * 12
		for c in 12:
			# 기저(회전·배율) 성분만 키운다(3·7·11번은 자리).
			out[j + c] = data[k + c] * (1.0 if c == 3 or c == 7 or c == 11 else 1.15)
		j += 12
	out.resize(j)
	return out


# --- 자리 계산 ---

func _cache_key() -> String:
	return WorldCache.make_key(SCRIPTS + FieldTerrain.SCRIPTS, [FieldLayout.SEED, CHUNK, terrain.heights.size(),
		terrain.height_at(0.0, 0.0), terrain.height_at(300.0, -200.0)])


func _compute_chunks() -> void:
	var key := _cache_key()
	var cached := WorldCache.load_data("field_scatter", key)
	var list: Variant = cached.get("chunks")
	if list is Array and (list as Array).size() == _n * _n:
		_chunks = list
		return
	var blocks := mini(_n * _n, maxi(OS.get_processor_count(), 1) * 2)
	_parts.clear()
	_parts.resize(blocks)
	var gid := WorkerThreadPool.add_group_task(_place_block.bind(blocks), blocks, -1, true, "나무 배치")
	WorkerThreadPool.wait_for_group_task_completion(gid)
	_chunks = []
	_chunks.resize(_n * _n)
	for part: Array in _parts:
		for pair: Array in part:
			_chunks[int(pair[0])] = pair[1]
	_parts.clear()
	WorldCache.save_data("field_scatter", key, {"chunks": _chunks})


func _place_block(index: int, blocks: int) -> void:
	var local := FieldLayout.new()
	var out: Array = []
	var total := _n * _n
	for ci in range(total * index / blocks, total * (index + 1) / blocks):
		out.append([ci, _place_chunk(ci, local)])
	_mutex.lock()
	_parts[index] = out
	_mutex.unlock()


func _chunk_origin(ci: int) -> Vector2:
	return Vector2(-FieldLayout.HALF_SIZE + (ci % _n) * CHUNK, -FieldLayout.HALF_SIZE + (ci / _n) * CHUNK)


func _chunk_center(ci: int) -> Vector2:
	return _chunk_origin(ci) + Vector2(CHUNK, CHUNK) * 0.5


## 구역 하나의 나무·바위·덤불 자리(구역마다 고정 시드)
func _place_chunk(ci: int, lay: FieldLayout) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(ci % _n, ci / _n, FieldLayout.SEED + 100))
	var o := _chunk_origin(ci)
	# 모양별 변환은 배열에 모았다가 마지막에 float 배열로 묶는다(묶음 배열은 사전 안에서 바로 늘릴 수 없다).
	var xf := {}
	var trees := PackedVector4Array()
	var rocks := PackedVector4Array()
	var bushes := PackedVector3Array()
	# 나무
	for p in _lattice(o, 5.2, 2.2, rng):
		var density := lay.tree_density(p)
		if density <= 0.0 or rng.randf() >= density or not _ground_ok(p.x, p.y, 0.72):
			continue
		var shade := lay.shade_factor(p)
		var edge := FieldLayout.HALF_SIZE - maxf(absf(p.x), absf(p.y))
		var kind := Kind.BROADLEAF
		var roll := rng.randf()
		var gh := terrain.height_at(p.x, p.y)
		if shade > 0.5:
			kind = Kind.PINE if roll < 0.62 else (Kind.DEAD if roll < 0.8 else Kind.BROADLEAF)
		elif edge < FieldLayout.EDGE_BAND + 10.0 or gh > 22.0:
			kind = Kind.PINE if roll < 0.8 else Kind.BROADLEAF
		elif roll < 0.3:
			kind = Kind.PINE
		var variant := rng.randi() % int(VARIANTS[kind])
		var scale := rng.randf_range(0.85, 1.2) * lerpf(1.0, 1.35, shade)
		var origin := Vector3(p.x, gh - 0.12, p.y)
		_add(xf, kind, variant, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale), origin))
		trees.append(Vector4(origin.x, origin.y, origin.z, 0.32 * scale))
	# 바위: 경사·물가·바위 지대에 많고, 바위 지대의 것은 크다.
	for p in _lattice(o, 11.0, 4.5, rng):
		var rock := lay.rockiness(p)
		var slope := 1.0 - terrain.normal_at(p.x, p.y).y
		var chance := 0.08 + slope * 0.45 + (0.18 if lay.distance_to_river(p) < 16.0 else 0.0) + rock * 0.55
		if lay.road_factor(p) > 0.05 or lay.in_town(p, 6.0):
			chance = 0.0
		var roll := rng.randf()
		var big := rng.randf()
		var s_small := rng.randf_range(0.35, 1.0)
		var s_big := rng.randf_range(1.2, 2.6) * (1.0 + rock * 0.5)
		if roll < chance and terrain.height_at(p.x, p.y) > FieldLayout.WATER_LEVEL - 0.6:
			var r := _place_rock(xf, rng, p, s_small if big < 0.7 - rock * 0.35 else s_big)
			if r.w > 0.0:
				rocks.append(r)
	# 덤불
	for p in _lattice(o, 6.5, 2.8, rng):
		var roll := rng.randf()
		if lay.is_clear_area(p):
			continue
		var chance := 0.07 + lay.meadow_factor(p) * 0.12 + lay.tree_density(p) * 0.18
		if roll < chance and _ground_ok(p.x, p.y, 0.8):
			var scale := rng.randf_range(0.8, 1.35)
			var origin := Vector3(p.x, terrain.height_at(p.x, p.y) - 0.1, p.y)
			var variant := rng.randi() % int(VARIANTS[Kind.BUSH])
			_add(xf, Kind.BUSH, variant, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale), origin))
			bushes.append(origin)
	var c := {"trees": trees, "rocks": rocks, "bushes": bushes}
	for key: String in xf:
		c[key] = _pack(xf[key])
	return c


## 구역 안 격자점(전체 지도에 고정된 간격 step의 격자)에 jitter만큼 흔든 후보 자리
func _lattice(origin: Vector2, step: float, jitter: float, rng: RandomNumberGenerator) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var half := FieldLayout.HALF_SIZE
	var i0 := int(ceil((origin.x + half) / step - 0.5))
	var i1 := int(ceil((origin.x + CHUNK + half) / step - 0.5))
	var j0 := int(ceil((origin.y + half) / step - 0.5))
	var j1 := int(ceil((origin.y + CHUNK + half) / step - 0.5))
	for j in range(j0, j1):
		var z := -half + (j + 0.5) * step
		if z >= half:
			break
		for i in range(i0, i1):
			var x := -half + (i + 0.5) * step
			if x >= half:
				break
			out.append(Vector2(x + rng.randf_range(-jitter, jitter), z + rng.randf_range(-jitter, jitter)))
	return out


## 바위 하나. 충돌체가 필요한 큰 바위면 (x, y, z, 반지름), 아니면 반지름 0
func _place_rock(xf: Dictionary, rng: RandomNumberGenerator, p: Vector2, scale: float) -> Vector4:
	var n := terrain.normal_at(p.x, p.y)
	var y := terrain.height_at(p.x, p.y) - 0.15 * scale
	var basis := Basis(Vector3.UP, rng.randf() * TAU)
	# 경사면에서는 지면을 따라 기울인다.
	var tilt_axis := Vector3.UP.cross(n)
	if tilt_axis.length() > 0.01:
		basis = Basis(tilt_axis.normalized(), Vector3.UP.angle_to(n) * 0.7) * basis
	basis = basis.scaled(Vector3.ONE * scale)
	var variant := rng.randi() % int(VARIANTS[Kind.ROCK])
	var origin := Vector3(p.x, y, p.y)
	_add(xf, Kind.ROCK, variant, Transform3D(basis, origin))
	if scale >= 0.8:
		return Vector4(origin.x, origin.y + 0.25 * scale, origin.z, 0.8 * scale)
	return Vector4.ZERO


## 경사가 완만하고 물 밖인 곳
func _ground_ok(x: float, z: float, max_slope_y: float = 0.78) -> bool:
	if terrain.height_at(x, z) < FieldLayout.WATER_LEVEL + 0.3:
		return false
	return terrain.normal_at(x, z).y >= max_slope_y


static func _add(xf: Dictionary, kind: int, variant: int, t: Transform3D) -> void:
	var key := "%d:%d" % [kind, variant]
	if not xf.has(key):
		xf[key] = []
	(xf[key] as Array).append(t)


## 변환 목록 → MultiMesh 버퍼 순서(행 우선 3×4)의 float 배열
static func _pack(list: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(list.size() * 12)
	var i := 0
	for t: Transform3D in list:
		var b := t.basis
		out[i] = b.x.x
		out[i + 1] = b.y.x
		out[i + 2] = b.z.x
		out[i + 3] = t.origin.x
		out[i + 4] = b.x.y
		out[i + 5] = b.y.y
		out[i + 6] = b.z.y
		out[i + 7] = t.origin.y
		out[i + 8] = b.x.z
		out[i + 9] = b.y.z
		out[i + 10] = b.z.z
		out[i + 11] = t.origin.z
		i += 12
	return out


# --- 충돌체(물리 서버에 직접) ---

func _shape(kind: String, radius: float) -> RID:
	var r := snappedf(radius, 0.04)
	var key := "%s%.2f" % [kind, r]
	if _shapes.has(key):
		return _shapes[key]
	var rid: RID
	if kind == "c":
		rid = PhysicsServer3D.cylinder_shape_create()
		PhysicsServer3D.shape_set_data(rid, {"radius": r, "height": TRUNK_HEIGHT})
	else:
		rid = PhysicsServer3D.sphere_shape_create()
		PhysicsServer3D.shape_set_data(rid, r)
	_shapes[key] = rid
	return rid


func _build_colliders() -> void:
	if not is_inside_tree():
		return
	var space := get_world_3d().space
	for sz in _super_n:
		for sx in _super_n:
			var body := PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_set_collision_layer(body, CombatLayers.WORLD)
			PhysicsServer3D.body_set_collision_mask(body, 0)
			PhysicsServer3D.body_attach_object_instance_id(body, get_instance_id())
			var count := 0
			for ci in _chunks_of_super(sx, sz):
				var c: Dictionary = _chunks[ci]
				for t: Vector4 in (c.trees as PackedVector4Array):
					PhysicsServer3D.body_add_shape(body, _shape("c", t.w), Transform3D(Basis.IDENTITY,
						Vector3(t.x, t.y + TRUNK_HEIGHT * 0.5 - 0.2, t.z)))
					count += 1
				for r: Vector4 in (c.rocks as PackedVector4Array):
					PhysicsServer3D.body_add_shape(body, _shape("s", r.w), Transform3D(Basis.IDENTITY, Vector3(r.x, r.y, r.z)))
					count += 1
			if count == 0:
				PhysicsServer3D.free_rid(body)
				continue
			# 모양을 다 넣은 뒤 공간에 넣어야 물리 등록이 한 번에 끝난다.
			PhysicsServer3D.body_set_space(body, space)
			_bodies.append(body)


func _chunks_of_super(sx: int, sz: int) -> Array[int]:
	var out: Array[int] = []
	for dz in SUPER:
		for dx in SUPER:
			var cx := sx * SUPER + dx
			var cz := sz * SUPER + dz
			if cx < _n and cz < _n:
				out.append(cz * _n + cx)
	return out


## rect 안의 나무 밑동과 큰 바위(내비게이션 장애물): (x, y, z, 반지름)
func obstacles_in(rect: Rect2) -> PackedVector4Array:
	var out := PackedVector4Array()
	var c0 := Vector2i(clampi(int(floor((rect.position.x + FieldLayout.HALF_SIZE) / CHUNK)), 0, _n - 1),
		clampi(int(floor((rect.position.y + FieldLayout.HALF_SIZE) / CHUNK)), 0, _n - 1))
	var c1 := Vector2i(clampi(int(floor((rect.end.x + FieldLayout.HALF_SIZE) / CHUNK)), 0, _n - 1),
		clampi(int(floor((rect.end.y + FieldLayout.HALF_SIZE) / CHUNK)), 0, _n - 1))
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var c: Dictionary = _chunks[cz * _n + cx]
			for list: PackedVector4Array in [c.trees, c.rocks]:
				for t in list:
					if rect.has_point(Vector2(t.x, t.z)):
						out.append(t)
	return out


# --- 그리기 ---

func _multimesh(mesh: Mesh, data: PackedFloat32Array, node_name: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var count := data.size() / 12
	mm.instance_count = count
	mm.buffer = data
	# 경계 상자는 직접 정한다(자리 + 가장 큰 배율의 모델 크기).
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var max_s := 1.0
	for i in count:
		var k := i * 12
		var p := Vector3(data[k + 3], data[k + 7], data[k + 11])
		lo = lo.min(p)
		hi = hi.max(p)
		max_s = maxf(max_s, Vector3(data[k], data[k + 4], data[k + 8]).length())
	var m := mesh.get_aabb()
	var r := maxf(maxf(absf(m.position.x), absf(m.end.x)), maxf(absf(m.position.z), absf(m.end.z))) * max_s + 0.5
	var y0 := minf(m.position.y, -0.5) * max_s - 0.5
	var y1 := maxf(m.end.y, 0.5) * max_s + 0.5
	mm.custom_aabb = AABB(Vector3(lo.x - r, lo.y + y0, lo.z - r), Vector3(hi.x - lo.x + r * 2.0, hi.y - lo.y + y1 - y0, hi.z - lo.z + r * 2.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	return mmi


static func _kind_of(key: String) -> int:
	return int(key.get_slice(":", 0))


## 아주 먼 모델: 큰 구역마다 종류별로 하나(나무 셋). 가까워지면 숨고 구역별 먼 모델이 대신 보인다.
func _build_super_models() -> void:
	for sz in _super_n:
		for sx in _super_n:
			var per_kind := {}
			for ci in _chunks_of_super(sx, sz):
				var c: Dictionary = _chunks[ci]
				for key: String in c:
					if not key.contains(":"):
						continue
					var kind := _kind_of(key)
					if kind not in [Kind.BROADLEAF, Kind.PINE, Kind.DEAD]:
						continue
					var arr: PackedFloat32Array = per_kind.get(kind, PackedFloat32Array())
					arr.append_array(c[key])
					per_kind[kind] = arr
			for kind: int in per_kind:
				var mmi := _multimesh(_distant_mesh(kind), _thin(per_kind[kind]), "Super_%d_%d_%d" % [sx, sz, kind])
				mmi.material_override = TreeKit.material()
				mmi.visibility_range_begin = SUPER_BEGIN
				mmi.visibility_range_begin_margin = 20.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DEPENDENCIES
				add_child(mmi)
				_super_nodes["%d:%d" % [sz * _super_n + sx, kind]] = mmi


## 바위: 큰 구역마다 모양별로 하나(300m까지 보인다)
func _build_rocks() -> void:
	for sz in _super_n:
		for sx in _super_n:
			var per_variant := {}
			for ci in _chunks_of_super(sx, sz):
				var c: Dictionary = _chunks[ci]
				for v in int(VARIANTS[Kind.ROCK]):
					var key := "%d:%d" % [Kind.ROCK, v]
					if c.has(key):
						var arr: PackedFloat32Array = per_variant.get(v, PackedFloat32Array())
						arr.append_array(c[key])
						per_variant[v] = arr
			for v: int in per_variant:
				var mmi := _multimesh(_meshes(Kind.ROCK, false)[v], per_variant[v], "Rocks_%d_%d_%d" % [sx, sz, v])
				mmi.visibility_range_end = ROCK_END
				mmi.visibility_range_end_margin = 20.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				add_child(mmi)


func _build_near(ci: int) -> void:
	var nodes: Array = []
	var c: Dictionary = _chunks[ci]
	for key: String in c:
		if not key.contains(":"):
			continue
		var kind := _kind_of(key)
		if kind == Kind.ROCK:
			continue
		var variant := int(key.get_slice(":", 1))
		var mmi := _multimesh(_meshes(kind, false)[variant], c[key], "Near_%d_%s" % [ci, key.replace(":", "_")])
		mmi.material_override = TreeKit.material()
		mmi.visibility_range_end = NEAR_END
		mmi.visibility_range_end_margin = 10.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)
		nodes.append(mmi)
	_near_nodes[ci] = nodes


func _build_far(ci: int) -> void:
	var nodes: Array = []
	var c: Dictionary = _chunks[ci]
	var super_i := (ci / _n / SUPER) * _super_n + (ci % _n) / SUPER
	for key: String in c:
		if not key.contains(":"):
			continue
		var kind := _kind_of(key)
		if kind == Kind.ROCK:
			continue
		var variant := int(key.get_slice(":", 1))
		var mmi := _multimesh(_meshes(kind, true)[variant], c[key], "Far_%d_%s" % [ci, key.replace(":", "_")])
		mmi.material_override = TreeKit.material()
		mmi.visibility_range_begin = FAR_BEGIN
		mmi.visibility_range_begin_margin = 10.0
		mmi.visibility_range_end = BUSH_FAR_END if kind == Kind.BUSH else 0.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if kind == Kind.BUSH:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		var parent: MultiMeshInstance3D = _super_nodes.get("%d:%d" % [super_i, kind])
		if parent:
			mmi.visibility_parent = mmi.get_path_to(parent)
		nodes.append(mmi)
	_far_nodes[ci] = nodes


func _build_flowers(key: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, FieldLayout.SEED + 111))
	var o := Vector2(-FieldLayout.HALF_SIZE + key.x * FLOWER_CHUNK, -FieldLayout.HALF_SIZE + key.y * FLOWER_CHUNK)
	var per: Array = [[], [], []]
	var step := 3.2
	var n := int(FLOWER_CHUNK / step)
	for j in n:
		for i in n:
			var p := o + Vector2((i + 0.5) * step + rng.randf_range(-1.5, 1.5), (j + 0.5) * step + rng.randf_range(-1.5, 1.5))
			var roll := rng.randf()
			var meadow := layout.meadow_factor(p)
			var chance := meadow * 0.3 + 0.025
			if roll >= chance:
				continue
			if layout.road_factor(p) > 0.1 or layout.in_town(p, 2.0) or layout.shade_factor(p) > 0.4 or not _ground_ok(p.x, p.y, 0.85):
				continue
			var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, terrain.height_at(p.x, p.y) - 0.02, p.y))
			(per[rng.randi() % 3] as Array).append(t)
	var nodes: Array = []
	var meshes := _meshes(Kind.FLOWER, false)
	for v in 3:
		if (per[v] as Array).is_empty():
			continue
		var mmi := _multimesh(meshes[v], _pack(per[v]), "Flowers_%d_%d_%d" % [key.x, key.y, v])
		mmi.material_override = MeshKit.foliage_material()
		mmi.visibility_range_end = FLOWER_END
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		nodes.append(mmi)
	_flower_nodes[key] = nodes


# --- 플레이어 둘레 구역 갱신 ---

func _process(_delta: float) -> void:
	var f := _focus_node()
	if f == null or _chunks.is_empty():
		return
	var p := Vector2(f.global_position.x, f.global_position.z)
	if not _filled:
		fill_now()
		return
	_update(p, BUILDS_PER_FRAME)


## 둘레를 채울 기준: 플레이어, 없으면(타이틀 화면의 배경처럼) 지금 카메라
func _focus_node() -> Node3D:
	if focus and is_instance_valid(focus):
		return focus
	return get_viewport().get_camera_3d() if is_inside_tree() else null


## 플레이어 둘레의 구역을 한꺼번에 만든다(시작할 때, 순간이동한 뒤).
func fill_now() -> void:
	var f := _focus_node()
	if f == null or _chunks.is_empty():
		return
	_filled = true
	_update(Vector2(f.global_position.x, f.global_position.z), 100000)


func _update(p: Vector2, budget: int) -> void:
	var moved := _last_focus == Vector2.INF or p.distance_to(_last_focus) > 6.0
	if not moved and budget < 100000:
		return
	var left := budget
	# 멀어진 구역 치우기(되돌아올 때 바로 다시 만들지 않게 여유를 둔다)
	for pair: Array in [[_near_nodes, NEAR_STREAM], [_far_nodes, FAR_STREAM]]:
		var dict: Dictionary = pair[0]
		var limit := float(pair[1]) + 40.0
		for ci: int in dict.keys():
			if _chunk_center(ci).distance_to(p) > limit:
				for node: Node in dict[ci]:
					node.queue_free()
				dict.erase(ci)
	for key: Vector2i in _flower_nodes.keys():
		var c := Vector2(-FieldLayout.HALF_SIZE + (key.x + 0.5) * FLOWER_CHUNK, -FieldLayout.HALF_SIZE + (key.y + 0.5) * FLOWER_CHUNK)
		if c.distance_to(p) > FLOWER_STREAM + 32.0:
			for node: Node in _flower_nodes[key]:
				node.queue_free()
			_flower_nodes.erase(key)
	# 가까운 구역부터 만들기
	var wanted: Array = []
	var reach := int(ceil(FAR_STREAM / CHUNK)) + 1
	var center := Vector2i(int(floor((p.x + FieldLayout.HALF_SIZE) / CHUNK)), int(floor((p.y + FieldLayout.HALF_SIZE) / CHUNK)))
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var cx := center.x + dx
			var cz := center.y + dz
			if cx < 0 or cz < 0 or cx >= _n or cz >= _n:
				continue
			var ci := cz * _n + cx
			var d := _chunk_center(ci).distance_to(p)
			if d <= NEAR_STREAM and not _near_nodes.has(ci):
				wanted.append([d, 0, ci])
			if d <= FAR_STREAM and not _far_nodes.has(ci):
				wanted.append([d, 1, ci])
	var fr := int(ceil(FLOWER_STREAM / FLOWER_CHUNK)) + 1
	var fc := Vector2i(int(floor((p.x + FieldLayout.HALF_SIZE) / FLOWER_CHUNK)), int(floor((p.y + FieldLayout.HALF_SIZE) / FLOWER_CHUNK)))
	var fn := int(ceil(FieldLayout.HALF_SIZE * 2.0 / FLOWER_CHUNK))
	for dz in range(-fr, fr + 1):
		for dx in range(-fr, fr + 1):
			var key := fc + Vector2i(dx, dz)
			if key.x < 0 or key.y < 0 or key.x >= fn or key.y >= fn or _flower_nodes.has(key):
				continue
			var c := Vector2(-FieldLayout.HALF_SIZE + (key.x + 0.5) * FLOWER_CHUNK, -FieldLayout.HALF_SIZE + (key.y + 0.5) * FLOWER_CHUNK)
			var d := c.distance_to(p)
			if d <= FLOWER_STREAM:
				wanted.append([d, 2, key])
	wanted.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for w: Array in wanted:
		if left <= 0:
			break
		match int(w[1]):
			0: _build_near(int(w[2]))
			1: _build_far(int(w[2]))
			2: _build_flowers(w[2])
		left -= 1
	if left > 0:
		_last_focus = p


## 지금 만들어 둔 구역 수(가까운 모델, 먼 모델, 들꽃)
func streamed_counts() -> Vector3i:
	return Vector3i(_near_nodes.size(), _far_nodes.size(), _flower_nodes.size())
