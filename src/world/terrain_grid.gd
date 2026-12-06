class_name TerrainGrid
extends Node3D
## 지역 지형의 공통 부분(퍼시 외곽권 FieldTerrain, 세디아 DesertTerrain이 이어받는다).
## - 높이 격자(cell 간격)를 여러 스레드로 나눠 계산한다. 결과는 WorldCache에 남겨 두고 다음부터(지역 이동·
##   새 게임·다음 실행) 그대로 읽는다.
## - 메시는 구역(chunk_cells 칸)마다 하나씩 만들고, 멀수록 성긴 삼각형을 쓰는 LOD(2·4·8칸 간격)를 넣는다.
##   LOD가 다른 구역끼리 생기는 틈은 가장자리에서 아래로 내린 치마가 가린다.
## - 충돌체는 같은 격자의 높이 지도 하나(HeightMapShape3D)라 메시와 충돌이 어긋나지 않는다.
## - 내비게이션은 필요한 칸만 지형 면을 넘겨 굽는다(add_nav_faces).

const TERRAIN_LOD_STEPS: Array[int] = [2, 4, 8]
## LOD를 바꾸는 기준(모서리 길이, m). 화면 폭 1600px에서 대략 125m·280m·500m부터 성긴 메시로 바뀐다.
const TERRAIN_LOD_EDGES: Array[float] = [0.2, 0.45, 0.8]
const SKIRT_DEPTH := 6.0

var cell: float = 2.0
var cells: int = 0
var side: int = 0
var half: float = 0.0
var chunk_cells: int = 32

var heights := PackedFloat32Array()
var colors := PackedColorArray()
## 지표 종류 비율(RGBA8, 점마다 4바이트). 지형 셰이더가 결을 섞는 데 쓴다.
var weights := PackedByteArray()
var normals := PackedVector3Array()
var positions := PackedVector3Array()
## 지도 그림(RGB8, cells × cells)
var map_rgb := PackedByteArray()

var _collision_heights := PackedFloat32Array()
var _parts: Array = []
var _mutex := Mutex.new()


## 하위 클래스가 정한다: 격자 크기와 한 점의 [높이, 색, 지표 비율]
func _setup_grid(grid_half: float, grid_cell: float, grid_chunk: int) -> void:
	half = grid_half
	cell = grid_cell
	cells = int(round(grid_half * 2.0 / grid_cell))
	side = cells + 1
	chunk_cells = grid_chunk


## 스레드(행 묶음)마다 따로 쓰는 계산기. 여러 스레드가 같은 객체를 읽으면 참조 수 갱신이 서로 부딪혀 느려지므로
## 묶음마다 새로 만든다(하위 클래스: 레이아웃 인스턴스).
func _new_sampler() -> RefCounted:
	return null


## 한 점의 [높이, 색, 지표 비율]
func _sample(_sampler: RefCounted, _x: float, _z: float) -> Array:
	return [0.0, Color.WHITE, Color.BLACK]


## 지도 그림의 한 점(하위 클래스가 물 등을 칠한다). h_nw: 북서쪽 이웃 높이
func _map_color(h: float, h_nw: float, col: Color) -> Color:
	return col * clampf(1.0 + (h - h_nw) * 0.22, 0.62, 1.3)


## 캐시 이름(비우면 캐시를 쓰지 않는다)과 키(WorldCache.make_key)
func _cache_name() -> String:
	return ""


func _cache_key() -> String:
	return ""


## 높이 격자를 채운다(남겨 둔 것이 있으면 그것을 쓴다).
func compute_grid() -> void:
	var cache_name := _cache_name()
	var key := _cache_key() if cache_name != "" else ""
	if cache_name != "":
		var c := WorldCache.load_data(cache_name, key)
		var hv: Variant = c.get("heights")
		if hv is PackedFloat32Array and (hv as PackedFloat32Array).size() == side * side:
			heights = c.heights
			colors = c.colors
			weights = c.weights
			normals = c.normals
			positions = c.positions
			_collision_heights = c.collision
			map_rgb = c.map
			return
	_run_rows(_sample_rows)
	heights = PackedFloat32Array()
	colors = PackedColorArray()
	weights = PackedByteArray()
	for part: Array in _parts:
		heights.append_array(part[0])
		colors.append_array(part[1])
		weights.append_array(part[2])
	_run_rows(_derive_rows)
	normals = PackedVector3Array()
	positions = PackedVector3Array()
	_collision_heights = PackedFloat32Array()
	map_rgb = PackedByteArray()
	for part: Array in _parts:
		normals.append_array(part[0])
		positions.append_array(part[1])
		_collision_heights.append_array(part[2])
		map_rgb.append_array(part[3])
	_parts.clear()
	if cache_name != "":
		WorldCache.save_data(cache_name, key, {"heights": heights, "colors": colors, "weights": weights,
			"normals": normals, "positions": positions, "collision": _collision_heights, "map": map_rgb})


## 행 묶음을 여러 스레드에 나눠 돌린다. 결과는 _parts[묶음 번호]에 모인다.
func _run_rows(fn: Callable) -> void:
	var blocks := mini(side, maxi(OS.get_processor_count(), 1) * 6)
	_parts.clear()
	_parts.resize(blocks)
	var gid := WorkerThreadPool.add_group_task(fn.bind(blocks), blocks, -1, true, "지형 격자")
	WorkerThreadPool.wait_for_group_task_completion(gid)


func _rows_of(index: int, blocks: int) -> Vector2i:
	return Vector2i(side * index / blocks, side * (index + 1) / blocks)


func _sample_rows(index: int, blocks: int) -> void:
	var rows := _rows_of(index, blocks)
	var n := (rows.y - rows.x) * side
	var h := PackedFloat32Array()
	h.resize(n)
	var c := PackedColorArray()
	c.resize(n)
	var w := PackedByteArray()
	w.resize(n * 4)
	var k := 0
	var sampler := _new_sampler()
	for zi in range(rows.x, rows.y):
		var z := -half + zi * cell
		for xi in side:
			var s := _sample(sampler, -half + xi * cell, z)
			h[k] = float(s[0])
			c[k] = s[1]
			var wc: Color = s[2]
			w[k * 4] = int(clampf(wc.r, 0.0, 1.0) * 255.0)
			w[k * 4 + 1] = int(clampf(wc.g, 0.0, 1.0) * 255.0)
			w[k * 4 + 2] = int(clampf(wc.b, 0.0, 1.0) * 255.0)
			w[k * 4 + 3] = int(clampf(wc.a, 0.0, 1.0) * 255.0)
			k += 1
	_mutex.lock()
	_parts[index] = [h, c, w]
	_mutex.unlock()


## 법선·위치·충돌 높이·지도 그림(이웃 높이가 필요해 높이를 다 구한 뒤에 계산한다)
func _derive_rows(index: int, blocks: int) -> void:
	var rows := _rows_of(index, blocks)
	var n := (rows.y - rows.x) * side
	var nr := PackedVector3Array()
	nr.resize(n)
	var pos := PackedVector3Array()
	pos.resize(n)
	var coll := PackedFloat32Array()
	coll.resize(n)
	var map := PackedByteArray()
	var k := 0
	for zi in range(rows.x, rows.y):
		for xi in side:
			var i := zi * side + xi
			var h := heights[i]
			var l := heights[zi * side + maxi(xi - 1, 0)]
			var r := heights[zi * side + mini(xi + 1, side - 1)]
			var d := heights[maxi(zi - 1, 0) * side + xi]
			var u := heights[mini(zi + 1, side - 1) * side + xi]
			nr[k] = Vector3(l - r, 2.0 * cell, d - u).normalized()
			pos[k] = Vector3(-half + xi * cell, h, -half + zi * cell)
			coll[k] = h / cell
			k += 1
			if zi < cells and xi < cells:
				var h_nw := heights[maxi(zi - 1, 0) * side + maxi(xi - 1, 0)]
				var mc := _map_color(h, h_nw, colors[i])
				map.append(int(clampf(mc.r, 0.0, 1.0) * 255.0))
				map.append(int(clampf(mc.g, 0.0, 1.0) * 255.0))
				map.append(int(clampf(mc.b, 0.0, 1.0) * 255.0))
	_mutex.lock()
	_parts[index] = [nr, pos, coll, map]
	_mutex.unlock()


# --- 조회 ---

## 격자를 보간한 지면 높이(충돌체와 같다)
func height_at(x: float, z: float) -> float:
	var fx := clampf((x + half) / cell, 0.0, cells - 0.001)
	var fz := clampf((z + half) / cell, 0.0, cells - 0.001)
	var xi := int(fx)
	var zi := int(fz)
	var tx := fx - xi
	var tz := fz - zi
	var h00 := heights[zi * side + xi]
	var h10 := heights[zi * side + xi + 1]
	var h01 := heights[(zi + 1) * side + xi]
	var h11 := heights[(zi + 1) * side + xi + 1]
	# 충돌체 삼각형 분할과 같은 방식(대각선 기준)으로 보간한다.
	if tx + tz <= 1.0:
		return h00 + (h10 - h00) * tx + (h01 - h00) * tz
	return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)


func normal_at(x: float, z: float) -> Vector3:
	var e := cell
	var dx := height_at(x + e, z) - height_at(x - e, z)
	var dz := height_at(x, z + e) - height_at(x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()


func point_at(p: Vector2) -> Vector3:
	return Vector3(p.x, height_at(p.x, p.y), p.y)


# --- 메시 ---

func _make_material() -> Material:
	return null


## 구역 메시를 만든다. 정점은 구역 격자 + 네 변의 치마, 삼각형은 촘촘한 것과 LOD(성긴 것)들.
func build_meshes() -> void:
	var mat := _make_material()
	var chunks := int(ceil(float(cells) / float(chunk_cells)))
	var n := chunk_cells + 1
	var lod_sets := {}
	for cz in chunks:
		for cx in chunks:
			var x0 := cx * chunk_cells
			var z0 := cz * chunk_cells
			var w := mini(chunk_cells, cells - x0)
			var d := mini(chunk_cells, cells - z0)
			var key := Vector2i(w, d)
			if not lod_sets.has(key):
				lod_sets[key] = _chunk_indices(w, d)
			var idx: Array = lod_sets[key]
			var verts := PackedVector3Array()
			var nrm := PackedVector3Array()
			var cols := PackedColorArray()
			var custom := PackedByteArray()
			for j in d + 1:
				var row := (z0 + j) * side + x0
				verts.append_array(positions.slice(row, row + w + 1))
				nrm.append_array(normals.slice(row, row + w + 1))
				cols.append_array(colors.slice(row, row + w + 1))
				custom.append_array(weights.slice(row * 4, (row + w + 1) * 4))
			# 치마: 네 변의 정점을 아래로 내린 복사본(북 → 남 → 서 → 동 순서)
			var rows_n := w + 1
			for edge in 4:
				var count := (w + 1) if edge < 2 else (d + 1)
				for k in count:
					var li := 0
					match edge:
						0: li = k
						1: li = d * rows_n + k
						2: li = k * rows_n
						_: li = k * rows_n + w
					verts.append(verts[li] - Vector3(0, SKIRT_DEPTH, 0))
					nrm.append(nrm[li])
					cols.append(cols[li])
					custom.append_array(custom.slice(li * 4, li * 4 + 4))
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = nrm
			arrays[Mesh.ARRAY_COLOR] = cols
			arrays[Mesh.ARRAY_CUSTOM0] = custom
			arrays[Mesh.ARRAY_INDEX] = idx[0]
			var lods := {}
			for li in range(1, idx.size()):
				lods[TERRAIN_LOD_EDGES[li - 1]] = idx[li]
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods,
				Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			var mi := MeshInstance3D.new()
			mi.name = "Chunk_%d_%d" % [cx, cz]
			mi.mesh = mesh
			mi.material_override = mat
			add_child(mi)


## 구역 하나의 삼각형 목록들: [촘촘한 것, LOD 2칸, 4칸, 8칸]. 칸 수가 간격으로 나눠지지 않는 LOD는 뺀다.
func _chunk_indices(w: int, d: int) -> Array:
	var out: Array = []
	var rows_n := w + 1
	var grid := rows_n * (d + 1)
	# 치마 정점의 시작 번호(북, 남, 서, 동)
	var skirt_start: Array[int] = [grid, grid + rows_n, grid + rows_n * 2, grid + rows_n * 2 + d + 1]
	for s: int in [1] + TERRAIN_LOD_STEPS:
		if w % s != 0 or d % s != 0:
			break
		var ind := PackedInt32Array()
		for j in range(0, d, s):
			for i in range(0, w, s):
				var a := j * rows_n + i
				var b := a + s
				var c := a + s * rows_n
				var e := c + s
				# 충돌체(HeightMapShape3D)와 같은 대각선으로 나눈다.
				ind.append_array([a, b, c, b, e, c])
		# 치마(양면): 변의 이웃한 두 정점과 그 아래 복사본
		for edge in 4:
			var count := w if edge < 2 else d
			for k in range(0, count, s):
				var p0 := 0
				var p1 := 0
				match edge:
					0:
						p0 = k
						p1 = k + s
					1:
						p0 = d * rows_n + k
						p1 = p0 + s
					2:
						p0 = k * rows_n
						p1 = (k + s) * rows_n
					_:
						p0 = k * rows_n + w
						p1 = (k + s) * rows_n + w
				var q0 := skirt_start[edge] + k
				var q1 := skirt_start[edge] + k + s
				ind.append_array([p0, p1, q0, p1, q1, q0, p0, q0, p1, p1, q0, q1])
		out.append(ind)
	return out


# --- 충돌 ---

func build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	var shape := HeightMapShape3D.new()
	shape.map_width = side
	shape.map_depth = side
	# 충돌체는 균일 배율(cell배)로 키우므로 높이는 cell로 나눠 넣는다.
	shape.map_data = _collision_heights
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.scale = Vector3.ONE * cell
	body.add_child(cs)
	add_child(body)


# --- 내비게이션 ---

## rect(x, z 범위)를 덮는 지형 삼각형을 내비게이션 원본에 넣는다(여러 스레드에서 불러도 된다: 읽기만 한다).
func add_nav_faces(source: NavigationMeshSourceGeometryData3D, rect: Rect2) -> void:
	var x0 := clampi(int(floor((rect.position.x + half) / cell)), 0, cells - 1)
	var z0 := clampi(int(floor((rect.position.y + half) / cell)), 0, cells - 1)
	var x1 := clampi(int(ceil((rect.end.x + half) / cell)), x0 + 1, cells)
	var z1 := clampi(int(ceil((rect.end.y + half) / cell)), z0 + 1, cells)
	var faces := PackedVector3Array()
	faces.resize((x1 - x0) * (z1 - z0) * 6)
	var k := 0
	for zi in range(z0, z1):
		for xi in range(x0, x1):
			var a := positions[zi * side + xi]
			var b := positions[zi * side + xi + 1]
			var c := positions[(zi + 1) * side + xi]
			var d := positions[(zi + 1) * side + xi + 1]
			# 위를 향하는 면(시계 방향)
			faces[k] = a
			faces[k + 1] = b
			faces[k + 2] = c
			faces[k + 3] = b
			faces[k + 4] = d
			faces[k + 5] = c
			k += 6
	source.add_faces(faces, Transform3D.IDENTITY)


## 지도 바탕 그림(cells × cells, 1픽셀 = cell m)
func map_image() -> Image:
	return Image.create_from_data(cells, cells, false, Image.FORMAT_RGB8, map_rgb)
