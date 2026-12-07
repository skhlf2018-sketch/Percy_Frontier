class_name CityTerrain
extends TerrainGrid
## 포르스 시티의 땅. CityLayout의 높이(거의 평평)로 2m 격자를 만들고, 같은 격자로 메시(구역별 LOD)와 충돌체를 만든다
## (TerrainGrid, 결과는 WorldCache에 남는다). 찻길·차선·보도·광장·공원·야적장은 땅 셰이더(city_ground)가 그린다.
## 가장자리에는 보이지 않는 벽을 세운다(빌딩 벽 뒤).

const SHADER := preload("res://assets/shaders/city_ground.gdshader")
const CELL := 2.0
const CELLS := int(CityLayout.HALF_SIZE * 2.0 / CELL)
const CHUNK_CELLS := 64
## 땅 계산에 쓰이는 스크립트(고치면 캐시를 새로 만든다)
const SCRIPTS: Array[String] = ["res://src/world/city/city_layout.gd", "res://src/world/city/city_terrain.gd",
	"res://src/world/terrain_grid.gd"]

var layout: CityLayout
var material: ShaderMaterial


func build(city_layout: CityLayout) -> void:
	layout = city_layout
	_setup_grid(CityLayout.HALF_SIZE, CELL, CHUNK_CELLS)
	compute_grid()
	build_meshes()
	build_collision()
	_build_walls()


func _cache_name() -> String:
	return "city_terrain"


func _cache_key() -> String:
	return WorldCache.make_key(SCRIPTS, [CELLS, CityLayout.SEED, CityLayout.PITCH, CityLayout.VILLAGE, CityLayout.PARK,
		CityLayout.SCRAPYARD, CityLayout.POWER_PLANT, CityLayout.CASTLE_ZONE])


func _new_sampler() -> RefCounted:
	return CityLayout.new()


func _sample(sampler: RefCounted, x: float, z: float) -> Array:
	return (sampler as CityLayout).sample(x, z)


## 지도 그림: 찻길은 짙게, 공원은 풀빛, 나머지는 밝은 회색
func _map_color(h: float, h_nw: float, col: Color) -> Color:
	return col * clampf(1.0 + (h - h_nw) * 0.2, 0.7, 1.3)


static func make_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	for kind: StringName in [&"grass", &"dirt", &"rock", &"sand"]:
		mat.set_shader_parameter(StringName("tex_%s" % kind), TerrainTextures.get_texture(kind))
	mat.set_shader_parameter(&"pitch", CityLayout.PITCH)
	mat.set_shader_parameter(&"lines", float(CityLayout.LINES))
	mat.set_shader_parameter(&"road_half", CityLayout.ROAD_HALF)
	mat.set_shader_parameter(&"avenue_half", CityLayout.AVENUE_HALF)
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
	var wall_half := CityLayout.HALF_SIZE - 10.0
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
