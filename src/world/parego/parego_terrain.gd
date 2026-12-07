class_name ParegoTerrain
extends TerrainGrid
## 파레고의 땅. ParegoLayout의 높이(판 두 장 단위의 계단)로 2m 격자를 만들고, 같은 격자로 메시(구역별 LOD)와 충돌체를 만든다
## (TerrainGrid, 결과는 WorldCache에 남는다). 바닥 판의 돌기·타일 길·파란 판 호수·계단 옆면은 땅 셰이더(parego_ground)가 그린다.
## 가장자리에는 보이지 않는 벽을 세운다(블록 산 뒤).

const SHADER := preload("res://assets/shaders/parego_ground.gdshader")
const CELL := 2.0
const CELLS := int(ParegoLayout.HALF_SIZE * 2.0 / CELL)
const CHUNK_CELLS := 64
## 땅 계산에 쓰이는 스크립트(고치면 캐시를 새로 만든다)
const SCRIPTS: Array[String] = ["res://src/world/parego/parego_layout.gd", "res://src/world/parego/parego_terrain.gd",
	"res://src/world/terrain_grid.gd", "res://src/world/polyline_index.gd"]

var layout: ParegoLayout
var material: ShaderMaterial


func build(parego_layout: ParegoLayout) -> void:
	layout = parego_layout
	_setup_grid(ParegoLayout.HALF_SIZE, CELL, CHUNK_CELLS)
	compute_grid()
	build_meshes()
	build_collision()
	_build_walls()


func _cache_name() -> String:
	return "parego_terrain"


func _cache_key() -> String:
	return WorldCache.make_key(SCRIPTS, [CELLS, ParegoLayout.SEED, ParegoLayout.STEP, ParegoLayout.VILLAGE, ParegoLayout.HILLS,
		ParegoLayout.LAKE, ParegoLayout.YARD, ParegoLayout.CASTLE_SITE, ParegoLayout.TOWERS, ParegoLayout.FOREST])


func _new_sampler() -> RefCounted:
	return ParegoLayout.new(false)


func _sample(sampler: RefCounted, x: float, z: float) -> Array:
	return (sampler as ParegoLayout).sample(x, z)


## 지도 그림: 판 색 그대로, 계단 언덕은 조금 밝고 어둡게
func _map_color(h: float, h_nw: float, col: Color) -> Color:
	return col * clampf(1.0 + (h - h_nw) * 0.35, 0.7, 1.3)


static func make_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"stud_pitch", ParegoLayout.U)
	mat.set_shader_parameter(&"step_height", ParegoLayout.STEP)
	return mat


func _make_material() -> Material:
	material = make_material()
	return material


## 가장자리의 보이지 않는 벽
func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "EdgeWalls"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	var wall_half := ParegoLayout.RIM + 2.0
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
