class_name GrassField
extends Node3D
## 플레이어 주변에만 풀밭을 깔고, 멀어진 구역은 치운다(전체 지도에 풀을 미리 깔면 메모리를 많이 쓴다).
## 구역마다 시드가 고정이라 다시 돌아와도 같은 풀이 난다. 한 프레임에 한 구역씩 만들어 끊김을 막는다.
## 2판: 풀잎 묶음은 거리에 따라 세 단계(가까이 네 마디로 휜 잎 → 두 마디 → 삼각형 잎)로 바꿔 그리고,
## 끝자리에서는 셰이더가 묶음을 스르르 줄여 땅 속으로 감춘다. 가까운 곳에는 고사리·넓은 잎 풀·들꽃이 섞이고,
## 플레이어가 지나가면 둘레 풀이 눕는다.

const CHUNK := 16.0
const RADIUS := 60.0
## 1제곱미터당 최대 풀 묶음 수
const MAX_DENSITY := 2.9
## 이 거리(구역 중심까지) 안의 구역은 네 마디로 휜 잎이 많은 묶음, 그다음 거리까지는 두 마디 묶음으로 그린다.
const NEAR_DISTANCE := 20.0
const MID_DISTANCE := 34.0
## 땅을 덮는 키 작은 식물이 보이는 거리
const COVER_END := 30.0

var terrain: FieldTerrain
var layout: FieldLayout
var focus: Node3D

var _meshes: Array[Mesh] = []
var _mid_meshes: Array[Mesh] = []
var _near_meshes: Array[Mesh] = []
## 고사리, 넓은 잎 풀, 들꽃(종류마다 두 가지 모양)
var _cover_meshes: Array = []
var _chunks: Dictionary = {}   # Vector2i -> MultiMeshInstance3D
var _variant: Dictionary = {}  # Vector2i -> 묶음 모양 번호
var _lod: Dictionary = {}      # Vector2i -> 지금 쓰는 단계(0 먼 곳, 1 중간, 2 가까이)


func setup(field_terrain: FieldTerrain, field_layout: FieldLayout) -> void:
	terrain = field_terrain
	layout = field_layout
	for i in 3:
		_meshes.append(MeshKit.grass_tuft(501 + i, 9 + i * 2, 0))
		_mid_meshes.append(MeshKit.grass_tuft(551 + i, 16 + i * 2, 1))
		_near_meshes.append(MeshKit.grass_tuft(601 + i, 26 + i * 3, 2))
	for kind in 3:
		_cover_meshes.append([MeshKit.ground_cover(kind, 700 + kind * 10), MeshKit.ground_cover(kind, 701 + kind * 10)])
	_apply_fade()


## 화질에 따라 풀이 사라지는 거리(낮음은 가깝게)
func _apply_fade() -> void:
	var q := clampi(RenderQuality.level(), 0, 3)
	var begin: Array[float] = [28.0, 40.0, 44.0, 46.0]
	var mat := MeshKit.grass_material()
	mat.set_shader_parameter(&"fade_begin", begin[q])
	mat.set_shader_parameter(&"fade_end", minf(begin[q] + 15.0, RADIUS - 2.0))
	var cover := MeshKit.cover_material()
	cover.set_shader_parameter(&"fade_begin", COVER_END - 10.0)
	cover.set_shader_parameter(&"fade_end", COVER_END)


func _process(_delta: float) -> void:
	if focus == null or not is_instance_valid(focus) or terrain == null:
		return
	var p := focus.global_position
	# 밟힌 풀: 셰이더에 플레이어 발 자리를 알린다.
	MeshKit.grass_material().set_shader_parameter(&"trample_pos", p)
	MeshKit.cover_material().set_shader_parameter(&"trample_pos", p)
	var center := Vector2i(int(floor((p.x + FieldLayout.HALF_SIZE) / CHUNK)), int(floor((p.z + FieldLayout.HALF_SIZE) / CHUNK)))
	var reach := int(ceil(RADIUS / CHUNK))
	# 멀어진 구역 치우기
	for key: Vector2i in _chunks.keys():
		if absi(key.x - center.x) > reach + 1 or absi(key.y - center.y) > reach + 1:
			_chunks[key].queue_free()
			_chunks.erase(key)
			_variant.erase(key)
			_lod.erase(key)
		else:
			_update_lod(key, p)
	# 가장 가까운 빈 구역 하나 만들기
	var best := Vector2i(-1, -1)
	var best_d := INF
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var key := center + Vector2i(dx, dz)
			if _chunks.has(key) or key.x < 0 or key.y < 0 or key.x * CHUNK >= FieldLayout.HALF_SIZE * 2.0 or key.y * CHUNK >= FieldLayout.HALF_SIZE * 2.0:
				continue
			var d := Vector2(dx, dz).length()
			if d * CHUNK > RADIUS + CHUNK:
				continue
			if d < best_d:
				best_d = d
				best = key
	if best_d < INF:
		_chunks[best] = _build_chunk(best)
		_update_lod(best, p)


## 가까운 구역은 촘촘한 묶음으로, 먼 구역은 단순한 묶음으로 바꾼다(놓인 자리와 색은 그대로).
func _update_lod(key: Vector2i, p: Vector3) -> void:
	var c := Vector2(-FieldLayout.HALF_SIZE + (key.x + 0.5) * CHUNK, -FieldLayout.HALF_SIZE + (key.y + 0.5) * CHUNK)
	var d := c.distance_to(Vector2(p.x, p.z))
	var lod := 2 if d < NEAR_DISTANCE else (1 if d < MID_DISTANCE else 0)
	# 낮은 화질: 가까운 곳도 두 마디 묶음으로(가볍게)
	if lod == 2 and RenderQuality.level() <= 0:
		lod = 1
	if _lod.get(key, -1) == lod:
		return
	_lod[key] = lod
	var v: int = _variant.get(key, 0)
	var mmi: MultiMeshInstance3D = _chunks[key]
	var list: Array[Mesh] = _near_meshes if lod == 2 else (_mid_meshes if lod == 1 else _meshes)
	mmi.multimesh.mesh = list[v]


## 시작할 때 주변 풀을 한꺼번에 만든다(첫 화면에 풀이 비어 보이지 않게).
func fill_now() -> void:
	for i in 80:
		_process(0.0)


func _build_chunk(key: Vector2i) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) ^ FieldLayout.SEED
	var x0 := -FieldLayout.HALF_SIZE + key.x * CHUNK
	var z0 := -FieldLayout.HALF_SIZE + key.y * CHUNK
	var candidates := int(CHUNK * CHUNK * MAX_DENSITY * density_scale())
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in candidates:
		var x := x0 + rng.randf() * CHUNK
		var z := z0 + rng.randf() * CHUNK
		var h := terrain.height_at(x, z)
		var p := Vector2(x, z)
		var dens := layout.grass_density(p, h)
		if rng.randf() > dens:
			continue
		var meadow := layout.meadow_factor(p)
		var s := rng.randf_range(0.8, 1.25) * (1.0 + meadow * 0.2)
		# 키: 넓은 들판일수록 크고, 군데군데 웃자란 덩이가 있다.
		var sy := s * rng.randf_range(0.75, 1.2) * lerpf(1.0, 1.3, meadow) * (1.2 if rng.randf() < 0.08 else 1.0)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, sy, s))
		xforms.append(Transform3D(basis, Vector3(x, h - 0.03, z)))
		var ground := layout.ground_color(p, h)
		# 묶음마다 밝기·누른 정도가 조금씩 다르다(한 가지 초록으로 깔리지 않게).
		var c := ground.lightened(0.08).lerp(Color(0.5, 0.6, 0.28), 0.2)
		c = c.lerp(Color(0.62, 0.6, 0.3), rng.randf() * 0.22) * rng.randf_range(0.88, 1.08)
		colors.append(c)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var variant := rng.randi() % _meshes.size()
	_variant[key] = variant
	mm.mesh = _meshes[variant]
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, Color(colors[i], 1.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = MeshKit.grass_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	# 낮은 화질에서는 키 작은 지피 식물을 깔지 않는다.
	if RenderQuality.level() > 0:
		_build_cover(mmi, rng, x0, z0)
	return mmi


## 땅을 덮는 키 작은 식물: 숲 그늘엔 고사리, 풀밭엔 넓은 잎 풀, 들판엔 들꽃. 구역 풀 노드의 자식으로 둔다(함께 치워진다).
func _build_cover(parent: Node3D, rng: RandomNumberGenerator, x0: float, z0: float) -> void:
	var per: Array = [[], [], []]
	var cols: Array = [[], [], []]
	var count := int(CHUNK * CHUNK * 0.3 * density_scale())
	for i in count:
		var x := x0 + rng.randf() * CHUNK
		var z := z0 + rng.randf() * CHUNK
		var p := Vector2(x, z)
		var roll := rng.randf()
		var pick := rng.randf()
		var h := terrain.height_at(x, z)
		var dens := layout.grass_density(p, h)
		if dens <= 0.05 or layout.road_factor(p) > 0.05 or layout.in_town(p, 2.0):
			continue
		var shade := layout.shade_factor(p)
		var meadow := layout.meadow_factor(p)
		var fern_w := shade * 0.75 + layout.tree_density(p) * 0.35
		var leaf_w := 0.22 * dens
		var flower_w := meadow * 0.3 + 0.03
		var total := fern_w + leaf_w + flower_w
		if roll > minf(total, 0.6):
			continue
		var kind := 0
		var r := pick * total
		if r < fern_w:
			kind = 0
		elif r < fern_w + leaf_w:
			kind = 1
		else:
			kind = 2
		if terrain.normal_at(x, z).y < 0.8:
			continue
		var s := rng.randf_range(0.75, 1.3) * (lerpf(0.9, 1.5, shade) if kind == 0 else 1.0)
		(per[kind] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s),
			Vector3(x, h - 0.02, z)))
		var ground := layout.ground_color(p, h)
		var c := Color(1, 1, 1)
		if kind == 0:
			c = ground.lerp(Color(0.3, 0.46, 0.2), 0.55) * rng.randf_range(0.9, 1.15)
		elif kind == 1:
			c = ground.lerp(Color(0.32, 0.48, 0.2), 0.4) * rng.randf_range(0.85, 1.1)
		else:
			c = Color(1, 1, 1) * rng.randf_range(0.9, 1.05)
		(cols[kind] as Array).append(c)
	for kind in 3:
		var list: Array = per[kind]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = (_cover_meshes[kind] as Array)[rng.randi() % 2]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
			mm.set_instance_color(i, Color(cols[kind][i] as Color, 1.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = MeshKit.cover_material()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = COVER_END + 6.0
		parent.add_child(mmi)


## 화질에 따른 풀 밀도 배율(낮음 0.6 · 보통 1 · 높음 1.25 · 최고 1.45). 새로 까는 구역부터 적용된다.
static func density_scale() -> float:
	var table: Array[float] = [0.6, 1.0, 1.25, 1.45]
	return table[clampi(RenderQuality.level(), 0, 3)]


func chunk_count() -> int:
	return _chunks.size()
