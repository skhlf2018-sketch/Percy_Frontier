class_name DesertTerrain
extends TerrainGrid
## 세디아 지형. DesertLayout의 높이로 2m 격자를 만들고, 같은 격자로 메시(구역별, 멀수록 성긴 LOD)와 충돌체를 만든다
## (TerrainGrid). 가장자리에는 보이지 않는 벽을 세워 둔덕 너머로 나가지 않게 하고, 푸른 샘에는 물을 채운다.

const SHADER := preload("res://assets/shaders/desert_terrain.gdshader")
const WATER_SHADER := preload("res://assets/shaders/water.gdshader")
const CELL := 2.0
const CELLS := int(DesertLayout.HALF_SIZE * 2.0 / CELL)
const SIDE := CELLS + 1
## 구역 하나 = 64칸(128m). LOD 간격 2·4·8로 나눠진다(사막은 굴곡이 완만해 큰 구역으로 그리기 수를 줄인다).
const CHUNK_CELLS := 64
## 지형 계산에 쓰이는 스크립트(고치면 캐시를 새로 만든다)
const SCRIPTS: Array[String] = ["res://src/world/desert/desert_layout.gd", "res://src/world/desert/desert_terrain.gd",
	"res://src/world/terrain_grid.gd", "res://src/world/polyline_index.gd", "res://src/world/field/field_layout.gd"]

var layout: DesertLayout


func build(desert_layout: DesertLayout) -> void:
	layout = desert_layout
	_setup_grid(DesertLayout.HALF_SIZE, CELL, CHUNK_CELLS)
	compute_grid()
	build_meshes()
	build_collision()
	_build_walls()
	_build_oasis_water()


func _cache_name() -> String:
	return "desert_terrain"


func _cache_key() -> String:
	return WorldCache.make_key(SCRIPTS, [CELLS, DesertLayout.SEED, DesertLayout.SCALE, DesertLayout.MESA_ROCKS,
		DesertLayout.PATH, DesertLayout.SIDE_PATHS, DesertLayout.WADI, DesertLayout.BEACONS])


func _new_sampler() -> RefCounted:
	return DesertLayout.new()


func _sample(sampler: RefCounted, x: float, z: float) -> Array:
	return (sampler as DesertLayout).sample(x, z)


func _map_color(h: float, h_nw: float, col: Color) -> Color:
	if h < DesertLayout.OASIS_WATER - 0.05:
		return Color(0.22, 0.42, 0.52).lerp(Color(0.12, 0.28, 0.38), clampf(DesertLayout.OASIS_WATER - h, 0.0, 1.0))
	return col * clampf(1.0 + (h - h_nw) * 0.2, 0.6, 1.3)


static func make_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"tex_sand", TerrainTextures.get_texture(&"sand"))
	mat.set_shader_parameter(&"tex_dirt", TerrainTextures.get_texture(&"dirt"))
	mat.set_shader_parameter(&"tex_rock", TerrainTextures.get_texture(&"rock"))
	return mat


func _make_material() -> Material:
	return make_material()


## 가장자리의 보이지 않는 벽
func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "EdgeWalls"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	var wall_half := DesertLayout.HALF_SIZE - 10.0
	for i in 4:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var along_x := i < 2
		bs.size = Vector3(wall_half * 2.0 + 4.0, 80.0, 2.0) if along_x else Vector3(2.0, 80.0, wall_half * 2.0 + 4.0)
		cs.shape = bs
		var sgn := -1.0 if i % 2 == 0 else 1.0
		cs.position = Vector3(0, 30.0, sgn * wall_half) if along_x else Vector3(sgn * wall_half, 30.0, 0)
		body.add_child(cs)
	add_child(body)


## 푸른 샘의 물
func _build_oasis_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(DesertLayout.OASIS_RADIUS * 3.2, DesertLayout.OASIS_RADIUS * 3.2)
	plane.subdivide_width = 4
	plane.subdivide_depth = 4
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	# 맑은 샘이라 늪빛(탁한 물)은 쓰지 않는다(탁한 자리를 멀리 둔다).
	mat.set_shader_parameter(&"murk_a", Vector4(1.0e5, 1.0e5, 0.0, 0.0))
	mat.set_shader_parameter(&"murk_b", Vector4(1.0e5, 1.0e5, 0.0, 0.0))
	var water := MeshInstance3D.new()
	water.name = "OasisWater"
	water.mesh = plane
	water.material_override = mat
	water.position = Vector3(DesertLayout.OASIS.x, DesertLayout.OASIS_WATER, DesertLayout.OASIS.y)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
