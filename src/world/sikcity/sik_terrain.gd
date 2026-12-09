class_name SikTerrain
extends TerrainGrid
## 식시티의 땅. SikLayout의 높이로 2m 격자를 만들고, 같은 격자로 메시(구역별 LOD)와 충돌체를 만든다
## (TerrainGrid, 결과는 WorldCache에 남는다). 지표는 퍼시 외곽권과 같은 사실적 땅 셰이더(terrain.gdshader: 풀·흙·솔잎·모래 결,
## 비탈의 바위)를 쓰고, 바탕 풀빛을 볕에 마른 누런 빙하기 초원으로 칠한다. 가장자리에는 보이지 않는 벽을 세운다(바위산 뒤).

const CELL := 2.0
const CELLS := int(SikLayout.HALF_SIZE * 2.0 / CELL)
const CHUNK_CELLS := 64
## 땅 계산에 쓰이는 스크립트(고치면 캐시를 새로 만든다)
const SCRIPTS: Array[String] = ["res://src/world/sikcity/sik_layout.gd", "res://src/world/sikcity/sik_terrain.gd",
	"res://src/world/terrain_grid.gd", "res://src/world/polyline_index.gd"]

var layout: SikLayout


func build(sik_layout: SikLayout) -> void:
	layout = sik_layout
	_setup_grid(SikLayout.HALF_SIZE, CELL, CHUNK_CELLS)
	compute_grid()
	build_meshes()
	build_collision()
	_build_walls()


func _cache_name() -> String:
	return "sik_terrain"


func _cache_key() -> String:
	return WorldCache.make_key(SCRIPTS, [CELLS, SikLayout.SEED, SikLayout.VILLAGE, SikLayout.CLIFFS, SikLayout.STEPPE,
		SikLayout.ARENA_SITE, SikLayout.CAMP, SikLayout.SHRINE, SikLayout.PATHS])


func _new_sampler() -> RefCounted:
	return SikLayout.new(false)


func _sample(sampler: RefCounted, x: float, z: float) -> Array:
	return (sampler as SikLayout).sample(x, z)


func _make_material() -> Material:
	var mat := FieldTerrain.make_material()
	# 마른 풀 초원: 풀결을 조금 덜 짙게, 흙은 붉은 갈색, 모래는 밝은 회백색(제단 바닥·사당)
	mat.set_shader_parameter(&"grass_gain", 1.15)
	mat.set_shader_parameter(&"dirt_color", Color(0.46, 0.34, 0.22))
	mat.set_shader_parameter(&"sand_color", Color(0.62, 0.58, 0.5))
	mat.set_shader_parameter(&"rock_color", Color(0.46, 0.44, 0.4))
	return mat


## 가장자리의 보이지 않는 벽
func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "EdgeWalls"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	var wall_half := SikLayout.RIM + 2.0
	for i in 4:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var along_x := i < 2
		bs.size = Vector3(wall_half * 2.0 + 4.0, 160.0, 2.0) if along_x else Vector3(2.0, 160.0, wall_half * 2.0 + 4.0)
		cs.shape = bs
		var sgn := -1.0 if i % 2 == 0 else 1.0
		cs.position = Vector3(0, 60.0, sgn * wall_half) if along_x else Vector3(sgn * wall_half, 60.0, 0)
		body.add_child(cs)
	add_child(body)
