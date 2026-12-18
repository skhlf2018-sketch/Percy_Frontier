class_name BugTerrain
extends TerrainGrid
## 8지역 「에#$이21^티*&!야」의 땅. BugLayout의 높이(네모 판마다 어긋난 턱)로 2m 격자를 만들고, 같은 격자로 메시(구역별 LOD)와 충돌체를
## 만든다(TerrainGrid, 결과는 WorldCache에 남는다). 판의 밝기·틈·텅 빈 판의 격자선은 땅 셰이더(bug_ground)가 자리로 그린다.
## 가장자리에는 보이지 않는 벽을 세운다(회색 언덕 뒤).

const SHADER := preload("res://assets/shaders/bug_ground.gdshader")
const CELL := 2.0
const CELLS := int(BugLayout.HALF_SIZE * 2.0 / CELL)
const CHUNK_CELLS := 64
## 땅 계산에 쓰이는 스크립트(고치면 캐시를 새로 만든다)
const SCRIPTS: Array[String] = ["res://src/world/bug/bug_layout.gd", "res://src/world/bug/bug_terrain.gd",
	"res://src/world/terrain_grid.gd"]

var layout: BugLayout


func build(bug_layout: BugLayout) -> void:
	layout = bug_layout
	_setup_grid(BugLayout.HALF_SIZE, CELL, CHUNK_CELLS)
	compute_grid()
	build_meshes()
	build_collision()
	_build_walls()


func _cache_name() -> String:
	return "bug_terrain"


func _cache_key() -> String:
	return WorldCache.make_key(SCRIPTS, [CELLS, BugLayout.SEED, BugLayout.TILE, BugLayout.VILLAGE, BugLayout.PLAINS,
		BugLayout.ARENA, BugLayout.CLIP_MAZE, BugLayout.HOP_FIELD])


func _new_sampler() -> RefCounted:
	return BugLayout.new(false)


func _sample(sampler: RefCounted, x: float, z: float) -> Array:
	return (sampler as BugLayout).sample(x, z)


func _map_color(h: float, h_nw: float, col: Color) -> Color:
	return col * clampf(1.0 + (h - h_nw) * 0.6, 0.7, 1.3)


func _make_material() -> Material:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"tile", BugLayout.TILE)
	return mat


## 가장자리의 보이지 않는 벽
func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "EdgeWalls"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	var wall_half := BugLayout.RIM + 2.0
	for i in 4:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var along_x := i < 2
		bs.size = Vector3(wall_half * 2.0 + 4.0, 120.0, 2.0) if along_x else Vector3(2.0, 120.0, wall_half * 2.0 + 4.0)
		cs.shape = bs
		var sgn := -1.0 if i % 2 == 0 else 1.0
		cs.position = Vector3(0, 50.0, sgn * wall_half) if along_x else Vector3(sgn * wall_half, 50.0, 0)
		body.add_child(cs)
	add_child(body)
