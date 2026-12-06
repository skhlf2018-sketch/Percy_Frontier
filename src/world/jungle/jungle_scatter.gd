class_name JungleScatter
extends Node3D
## 베르데온 밀림의 나무·야자·고사리·덤불·바위 배치(같은 시드로 항상 같은 밀림이 만들어진다). 1지역 숲(FieldScatter)과 같은 방식:
## - 자리는 64m 구역마다 따로 정한다(구역마다 고정 시드, 여러 스레드). 결과는 WorldCache에 남겨 다음부터 읽는다.
## - 나무 밑동과 큰 바위의 충돌체는 노드 없이 물리 서버에 직접 넣는다(192m 큰 구역마다 정적 몸체 하나).
## - 그리기는 거리별 3단계(MultiMesh): 가까운 모델(64m 구역, 플레이어 둘레에만) → 먼 모델(둘레 420m 안)
##   → 아주 먼 모델(192m 큰 구역 하나로 묶은 것, 늘 있다). 아주 먼 모델이 가까워지면 숨고 먼 모델이 보인다(visibility_parent).
## - 고사리·덤불은 가까운·먼 모델만 있고 짧은 거리에서 사라진다(바닥을 덮는 풀은 멀리서 지형 색이 대신한다).

const CHUNK := 64.0
const SUPER := 3
const NEAR_END := 80.0
const FAR_BEGIN := 66.0
const SUPER_BEGIN := 220.0
const FERN_END := 75.0
const BUSH_FAR_END := 150.0
const ROCK_END := 280.0
const NEAR_STREAM := 150.0
const FAR_STREAM := 420.0
const BUILDS_PER_FRAME := 3
const TRUNK_HEIGHT := 6.0
const SCRIPTS: Array[String] = ["res://src/world/jungle/jungle_scatter.gd", "res://src/world/jungle/jungle_layout.gd",
	"res://src/world/terrain_grid.gd", "res://src/world/polyline_index.gd"]

enum Kind { EMERGENT, CANOPY, PALM, FERN, BUSH, ROCK }
const VARIANTS := {Kind.EMERGENT: 3, Kind.CANOPY: 4, Kind.PALM: 3, Kind.FERN: 3, Kind.BUSH: 3, Kind.ROCK: 4}
## 나무(아주 먼 모델이 있는 것)
const TREE_KINDS: Array[int] = [Kind.EMERGENT, Kind.CANOPY, Kind.PALM]

static var _mesh_cache: Dictionary = {}

var terrain: JungleTerrain
var layout: JungleLayout
var focus: Node3D
var tree_positions: Array[Vector3] = []

var _n: int = 0
var _super_n: int = 0
var _chunks: Array = []
var _near_nodes: Dictionary = {}
var _far_nodes: Dictionary = {}
var _super_nodes: Dictionary = {}
var _bodies: Array[RID] = []
var _shapes: Dictionary = {}
var _last_focus := Vector2.INF
var _filled := false
var _parts: Array = []
var _mutex := Mutex.new()


func build(t: JungleTerrain, l: JungleLayout) -> void:
	terrain = t
	layout = l
	_n = int(ceil(JungleLayout.HALF_SIZE * 2.0 / CHUNK))
	_super_n = int(ceil(float(_n) / SUPER))
	_compute_chunks()
	for c: Dictionary in _chunks:
		for tr in (c.trees as PackedVector4Array):
			tree_positions.append(Vector3(tr.x, tr.y, tr.z))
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
	var detail := 0 if far else 1
	for i in int(VARIANTS[kind]):
		match kind:
			Kind.EMERGENT:
				list.append(JungleTreeKit.emergent(211 + i, detail))
			Kind.CANOPY:
				list.append(JungleTreeKit.canopy(231 + i, detail))
			Kind.PALM:
				list.append(JungleTreeKit.palm(251 + i, detail))
			Kind.FERN:
				list.append(JungleTreeKit.fern(271 + i, detail))
			Kind.BUSH:
				list.append(JungleTreeKit.bush(291 + i, detail))
			Kind.ROCK:
				list.append(RockKit.boulder(311 + i, 0.5 + 0.15 * float(i)))
	_mesh_cache[key] = list
	return list


static func _distant_mesh(kind: int) -> Mesh:
	var key := "%d:distant" % kind
	if not _mesh_cache.has(key):
		var k := 1
		match kind:
			Kind.EMERGENT:
				k = 0
			Kind.PALM:
				k = 2
		_mesh_cache[key] = JungleTreeKit.distant(k, 960 + kind)
	return _mesh_cache[key]


# --- 자리 계산 ---

func _cache_key() -> String:
	var scripts: Array[String] = []
	scripts.append_array(SCRIPTS)
	scripts.append_array(JungleTerrain.SCRIPTS)
	return WorldCache.make_key(scripts, [JungleLayout.SEED, CHUNK, terrain.heights.size(), terrain.height_at(0.0, 0.0),
		terrain.height_at(-200.0, 150.0)])


func _compute_chunks() -> void:
	var key := _cache_key()
	var cached := WorldCache.load_data("jungle_scatter", key)
	var list: Variant = cached.get("chunks")
	if list is Array and (list as Array).size() == _n * _n:
		_chunks = list
		return
	var blocks := mini(_n * _n, maxi(OS.get_processor_count(), 1) * 2)
	_parts.clear()
	_parts.resize(blocks)
	var gid := WorkerThreadPool.add_group_task(_place_block.bind(blocks), blocks, -1, true, "밀림 배치")
	WorkerThreadPool.wait_for_group_task_completion(gid)
	_chunks = []
	_chunks.resize(_n * _n)
	for part: Array in _parts:
		for pair: Array in part:
			_chunks[int(pair[0])] = pair[1]
	_parts.clear()
	WorldCache.save_data("jungle_scatter", key, {"chunks": _chunks})


func _place_block(index: int, blocks: int) -> void:
	var local := JungleLayout.new()
	var out: Array = []
	var total := _n * _n
	for ci in range(total * index / blocks, total * (index + 1) / blocks):
		out.append([ci, _place_chunk(ci, local)])
	_mutex.lock()
	_parts[index] = out
	_mutex.unlock()


func _chunk_origin(ci: int) -> Vector2:
	return Vector2(-JungleLayout.HALF_SIZE + (ci % _n) * CHUNK, -JungleLayout.HALF_SIZE + (ci / _n) * CHUNK)


func _chunk_center(ci: int) -> Vector2:
	return _chunk_origin(ci) + Vector2(CHUNK, CHUNK) * 0.5


func _place_chunk(ci: int, lay: JungleLayout) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(ci % _n, ci / _n, JungleLayout.SEED + 100))
	var o := _chunk_origin(ci)
	var xf := {}
	var trees := PackedVector4Array()
	var rocks := PackedVector4Array()
	# 나무: 거목은 드물게, 물가·늪은 야자가 많다.
	for p in _lattice(o, 6.2, 2.6, rng):
		var density := lay.tree_density(p)
		var roll := rng.randf()
		var pick := rng.randf()
		var sc := rng.randf()
		var yaw := rng.randf() * TAU
		var variant_roll := rng.randi()
		if density <= 0.0 or roll >= density or not _ground_ok(p.x, p.y, 0.74):
			continue
		var wet := lay.distance_to_river(p) < 26.0 or p.distance_to(JungleLayout.SWAMP) < JungleLayout.SWAMP_RADIUS * 1.1
		var kind := Kind.CANOPY
		if wet:
			kind = Kind.PALM if pick < 0.55 else Kind.CANOPY
		elif pick < 0.11:
			kind = Kind.EMERGENT
		elif pick < 0.32:
			kind = Kind.PALM
		var variant := variant_roll % int(VARIANTS[kind])
		var scale := lerpf(0.82, 1.18, sc)
		var origin := Vector3(p.x, terrain.height_at(p.x, p.y) - 0.15, p.y)
		_add(xf, kind, variant, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), origin))
		var r := 0.34
		match kind:
			Kind.EMERGENT:
				r = 0.75
			Kind.PALM:
				r = 0.2
		trees.append(Vector4(origin.x, origin.y, origin.z, r * scale))
	# 고사리: 밀림 바닥을 덮는다(길·물·빈터 빼고).
	for p in _lattice(o, 3.4, 1.4, rng):
		var roll := rng.randf()
		var sc := rng.randf()
		var yaw := rng.randf() * TAU
		var variant := rng.randi() % int(VARIANTS[Kind.FERN])
		if lay.distance_to_path(p) < JungleLayout.PATH_HALF_WIDTH + 0.6 or lay.is_clear_area(p, -4.0):
			continue
		var chance := 0.12 + lay.tree_density(p) * 0.32
		if roll >= chance or not _ground_ok(p.x, p.y, 0.8):
			continue
		var origin := Vector3(p.x, terrain.height_at(p.x, p.y) - 0.05, p.y)
		_add(xf, Kind.FERN, variant, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * lerpf(0.7, 1.3, sc)), origin))
	# 덤불
	for p in _lattice(o, 6.0, 2.6, rng):
		var roll := rng.randf()
		var sc := rng.randf()
		var yaw := rng.randf() * TAU
		var variant := rng.randi() % int(VARIANTS[Kind.BUSH])
		if lay.is_clear_area(p, 0.0) or lay.distance_to_path(p) < JungleLayout.PATH_HALF_WIDTH + 1.5:
			continue
		var chance := 0.08 + lay.tree_density(p) * 0.22
		if roll >= chance or not _ground_ok(p.x, p.y, 0.8):
			continue
		var origin := Vector3(p.x, terrain.height_at(p.x, p.y) - 0.1, p.y)
		_add(xf, Kind.BUSH, variant, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * lerpf(0.8, 1.35, sc)), origin))
	# 바위: 경사·투숭이 바위·대지 절벽 밑·물가에 많다.
	for p in _lattice(o, 11.0, 4.5, rng):
		var roll := rng.randf()
		var big := rng.randf()
		var s_small := rng.randf_range(0.35, 1.0)
		var s_big := rng.randf_range(1.2, 2.8)
		var slope := 1.0 - terrain.normal_at(p.x, p.y).y
		var rocky := smoothstep(JungleLayout.MONKEY_RADIUS * 1.2, JungleLayout.MONKEY_RADIUS * 0.3, p.distance_to(JungleLayout.MONKEY_ROCKS))
		var cliff := JungleLayout.plateau_mask(p)
		var chance := 0.05 + slope * 0.5 + rocky * 0.55 + (0.2 if cliff > 0.05 and cliff < 0.95 else 0.0) \
			+ (0.12 if lay.distance_to_river(p) < 14.0 else 0.0)
		if lay.distance_to_path(p) < JungleLayout.PATH_HALF_WIDTH + 1.0 or lay.is_clear_area(p, -2.0):
			chance = 0.0
		if roll < chance and terrain.height_at(p.x, p.y) > JungleLayout.WATER_LEVEL - 0.6:
			var rr := _place_rock(xf, rng, p, s_small if big < 0.7 - rocky * 0.35 else s_big)
			if rr.w > 0.0:
				rocks.append(rr)
	var c := {"trees": trees, "rocks": rocks}
	for key: String in xf:
		c[key] = FieldScatter._pack(xf[key])
	return c


func _lattice(origin: Vector2, step: float, jitter: float, rng: RandomNumberGenerator) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var half := JungleLayout.HALF_SIZE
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


func _place_rock(xf: Dictionary, rng: RandomNumberGenerator, p: Vector2, scale: float) -> Vector4:
	var n := terrain.normal_at(p.x, p.y)
	var y := terrain.height_at(p.x, p.y) - 0.15 * scale
	var basis := Basis(Vector3.UP, rng.randf() * TAU)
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


func _ground_ok(x: float, z: float, max_slope_y: float = 0.78) -> bool:
	if terrain.height_at(x, z) < JungleLayout.WATER_LEVEL + 0.3:
		return false
	return terrain.normal_at(x, z).y >= max_slope_y


static func _add(xf: Dictionary, kind: int, variant: int, t: Transform3D) -> void:
	var key := "%d:%d" % [kind, variant]
	if not xf.has(key):
		xf[key] = []
	(xf[key] as Array).append(t)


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
	if _chunks.is_empty():
		return out
	var h := JungleLayout.HALF_SIZE
	var c0 := Vector2i(clampi(int(floor((rect.position.x + h) / CHUNK)), 0, _n - 1), clampi(int(floor((rect.position.y + h) / CHUNK)), 0, _n - 1))
	var c1 := Vector2i(clampi(int(floor((rect.end.x + h) / CHUNK)), 0, _n - 1), clampi(int(floor((rect.end.y + h) / CHUNK)), 0, _n - 1))
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var c: Dictionary = _chunks[cz * _n + cx]
			for list: PackedVector4Array in [c.trees, c.rocks]:
				for t in list:
					if rect.has_point(Vector2(t.x, t.z)):
						out.append(t)
	return out


# --- 그리기 ---

func _make_mm(mesh: Mesh, data: PackedFloat32Array, node_name: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var count := data.size() / 12
	mm.instance_count = count
	mm.buffer = data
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
					if kind not in TREE_KINDS:
						continue
					var arr: PackedFloat32Array = per_kind.get(kind, PackedFloat32Array())
					arr.append_array(c[key])
					per_kind[kind] = arr
			for kind: int in per_kind:
				var mmi := _make_mm(_distant_mesh(kind), FieldScatter._thin(per_kind[kind]), "Super_%d_%d_%d" % [sx, sz, kind])
				mmi.material_override = TreeKit.material()
				mmi.visibility_range_begin = SUPER_BEGIN
				mmi.visibility_range_begin_margin = 20.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DEPENDENCIES
				add_child(mmi)
				_super_nodes["%d:%d" % [sz * _super_n + sx, kind]] = mmi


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
				var mmi := _make_mm(_meshes(Kind.ROCK, false)[v], per_variant[v], "Rocks_%d_%d_%d" % [sx, sz, v])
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
		var mmi := _make_mm(_meshes(kind, false)[variant], c[key], "Near_%d_%s" % [ci, key.replace(":", "_")])
		mmi.material_override = TreeKit.material()
		mmi.visibility_range_end = FERN_END if kind == Kind.FERN else NEAR_END
		mmi.visibility_range_end_margin = 10.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if kind == Kind.FERN:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
		if kind == Kind.ROCK or kind == Kind.FERN:
			continue
		var variant := int(key.get_slice(":", 1))
		var mmi := _make_mm(_meshes(kind, true)[variant], c[key], "Far_%d_%s" % [ci, key.replace(":", "_")])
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


func _focus_node() -> Node3D:
	if focus and is_instance_valid(focus):
		return focus
	return get_viewport().get_camera_3d() if is_inside_tree() else null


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
	for pair: Array in [[_near_nodes, NEAR_STREAM], [_far_nodes, FAR_STREAM]]:
		var dict: Dictionary = pair[0]
		var limit := float(pair[1]) + 40.0
		for ci: int in dict.keys():
			if _chunk_center(ci).distance_to(p) > limit:
				for node: Node in dict[ci]:
					node.queue_free()
				dict.erase(ci)
	var wanted: Array = []
	var reach := int(ceil(FAR_STREAM / CHUNK)) + 1
	var h := JungleLayout.HALF_SIZE
	var center := Vector2i(int(floor((p.x + h) / CHUNK)), int(floor((p.y + h) / CHUNK)))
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
	wanted.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for w: Array in wanted:
		if left <= 0:
			break
		if int(w[1]) == 0:
			_build_near(int(w[2]))
		else:
			_build_far(int(w[2]))
		left -= 1
	if left > 0:
		_last_focus = p


## 지금 만들어 둔 구역 수(가까운 모델, 먼 모델)
func streamed_counts() -> Vector2i:
	return Vector2i(_near_nodes.size(), _far_nodes.size())
