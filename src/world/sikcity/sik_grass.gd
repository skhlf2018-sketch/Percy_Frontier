class_name SikGrass
extends Node3D
## 식시티의 마른 풀숲(퍼시 외곽권의 GrassField와 같은 방식): 플레이어 주변 구역에만 풀 묶음을 깔고, 멀어진 구역은 치운다.
## 구역마다 시드가 고정이라 다시 돌아와도 같은 풀이 난다. 한 프레임에 한 구역씩 만들어 끊김을 막는다.
## 볕에 마른 누런 풀이 많고(초원), 숲 바닥·벼랑은 듬성듬성, 흙길·마을·야영지·제단 터·사당 마당에는 나지 않는다.

const CHUNK := 16.0
const RADIUS := 60.0
const MAX_DENSITY := 2.0
const NEAR_DISTANCE := 26.0

var terrain: TerrainGrid
var layout: SikLayout
var focus: Node3D

var _meshes: Array[Mesh] = []
var _near_meshes: Array[Mesh] = []
var _chunks: Dictionary = {}   # Vector2i -> MultiMeshInstance3D
var _variant: Dictionary = {}
var _near: Dictionary = {}


func setup(t: TerrainGrid, l: SikLayout) -> void:
	terrain = t
	layout = l
	for i in 3:
		_meshes.append(MeshKit.grass_tuft(701 + i, 8 + i * 2))
		_near_meshes.append(MeshKit.grass_tuft(801 + i, 20 + i * 3, true))


## 한 자리의 풀 밀도(0..1)
func density(p: Vector2) -> float:
	if SikLayout.in_village(p, 4.0) or SikLayout.in_arena_site(p, 2.0) or SikLayout.in_camp(p, 2.0) or SikLayout.in_shrine(p):
		return 0.0
	if layout.path_distance(p) < SikLayout.PATH_HALF + 0.8:
		return 0.0
	if layout.blocked(p, 0.3):
		return 0.0
	var d := 0.75
	if SikLayout.FOREST.has_point(p):
		d = 0.3
	elif SikLayout.CLIFFS.has_point(p):
		d = 0.25
	elif SikLayout.STEPPE.has_point(p):
		d = 0.95
	return d


func _process(_delta: float) -> void:
	if focus == null or not is_instance_valid(focus) or terrain == null:
		return
	var p := focus.global_position
	var half := SikLayout.HALF_SIZE
	var center := Vector2i(int(floor((p.x + half) / CHUNK)), int(floor((p.z + half) / CHUNK)))
	var reach := int(ceil(RADIUS / CHUNK))
	for key: Vector2i in _chunks.keys():
		if absi(key.x - center.x) > reach + 1 or absi(key.y - center.y) > reach + 1:
			(_chunks[key] as Node).queue_free()
			_chunks.erase(key)
			_variant.erase(key)
			_near.erase(key)
		else:
			_update_lod(key, p)
	var best := Vector2i(-1, -1)
	var best_d := INF
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var key := center + Vector2i(dx, dz)
			if _chunks.has(key) or key.x < 0 or key.y < 0 or key.x * CHUNK >= half * 2.0 or key.y * CHUNK >= half * 2.0:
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


func _update_lod(key: Vector2i, p: Vector3) -> void:
	var half := SikLayout.HALF_SIZE
	var c := Vector2(-half + (key.x + 0.5) * CHUNK, -half + (key.y + 0.5) * CHUNK)
	var near := c.distance_to(Vector2(p.x, p.z)) < NEAR_DISTANCE
	if _near.get(key, null) == near:
		return
	_near[key] = near
	var v: int = _variant.get(key, 0)
	var mmi: MultiMeshInstance3D = _chunks[key]
	mmi.multimesh.mesh = _near_meshes[v] if near else _meshes[v]


## 시작할 때·순간이동한 뒤 주변 풀을 한꺼번에 만든다.
func fill_now() -> void:
	for i in 80:
		_process(0.0)


func chunk_count() -> int:
	return _chunks.size()


func _build_chunk(key: Vector2i) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) ^ SikLayout.SEED
	var half := SikLayout.HALF_SIZE
	var x0 := -half + key.x * CHUNK
	var z0 := -half + key.y * CHUNK
	var candidates := int(CHUNK * CHUNK * MAX_DENSITY)
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in candidates:
		var x := x0 + rng.randf() * CHUNK
		var z := z0 + rng.randf() * CHUNK
		var p := Vector2(x, z)
		if rng.randf() > density(p):
			continue
		var h := terrain.height_at(x, z)
		var s := rng.randf_range(0.8, 1.3)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s))
		xforms.append(Transform3D(basis, Vector3(x, h - 0.03, z)))
		var ground := layout._color(p)
		colors.append(ground.lightened(0.1).lerp(Color(0.72, 0.62, 0.34), 0.25 + 0.2 * rng.randf()))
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
	return mmi
