class_name FieldTerrain
extends TerrainGrid
## 퍼시 외곽권 지형. FieldLayout의 높이로 격자(2m 간격)를 만들고,
## 같은 격자로 메시(구역별로 나누고 멀수록 성긴 LOD를 쓴다)와 충돌체를 만든다(TerrainGrid).

const TERRAIN_SHADER := preload("res://assets/shaders/terrain.gdshader")
const WATER_SHADER := preload("res://assets/shaders/water.gdshader")

const CELL := 2.0
const CELLS := int(FieldLayout.HALF_SIZE * 2.0 / CELL)
const SIDE := CELLS + 1
## 구역 하나 = 48칸(96m). LOD 간격 2·4·8로 나눠진다.
const CHUNK_CELLS := 48

## 지형 계산에 쓰이는 스크립트(고치면 캐시를 새로 만든다)
const SCRIPTS: Array[String] = ["res://src/world/field/field_layout.gd", "res://src/world/field/field_terrain.gd",
	"res://src/world/terrain_grid.gd", "res://src/world/polyline_index.gd"]

var layout: FieldLayout


func build(field_layout: FieldLayout) -> void:
	layout = field_layout
	_setup_grid(FieldLayout.HALF_SIZE, CELL, CHUNK_CELLS)
	compute_grid()
	build_meshes()
	build_collision()
	_build_water()


func _cache_name() -> String:
	return "field_terrain"


func _cache_key() -> String:
	return WorldCache.make_key(SCRIPTS, [CELLS, FieldLayout.SEED, FieldLayout.SCALE, FieldLayout.HILLS, FieldLayout.PONDS,
		FieldLayout.PATHS, FieldLayout.RIVER, FieldLayout.BEACONS])


func _new_sampler() -> RefCounted:
	return FieldLayout.new()


func _sample(sampler: RefCounted, x: float, z: float) -> Array:
	return (sampler as FieldLayout).sample(x, z)


func _map_color(h: float, h_nw: float, col: Color) -> Color:
	if h < FieldLayout.WATER_LEVEL - 0.05:
		return Color(0.22, 0.42, 0.52).lerp(Color(0.12, 0.28, 0.38), clampf(-h, 0.0, 1.0))
	# 북서쪽에서 빛이 드는 음영
	return col * clampf(1.0 + (h - h_nw) * 0.22, 0.62, 1.3)


func is_underwater(x: float, z: float) -> bool:
	return height_at(x, z) < FieldLayout.WATER_LEVEL - 0.05


## 지형 재질: 지표 결 텍스처를 넣는다.
static func make_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	for kind in TerrainTextures.KINDS:
		mat.set_shader_parameter(StringName("tex_%s" % kind), TerrainTextures.get_texture(kind))
	return mat


func _make_material() -> Material:
	return make_material()


func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(FieldLayout.HALF_SIZE * 2.0, FieldLayout.HALF_SIZE * 2.0)
	plane.subdivide_width = 16
	plane.subdivide_depth = 16
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	mat.set_shader_parameter(&"murk_a", Vector4(FieldLayout.POND_CENTER.x, FieldLayout.POND_CENTER.y, FieldLayout.POND_RADIUS + 15.0, 0.0))
	mat.set_shader_parameter(&"murk_b", Vector4(FieldLayout.MAW_CENTER.x, FieldLayout.MAW_CENTER.y,
		FieldLayout.MAW_RADIUS + FieldLayout.MAW_BLEND + 3.0, 0.0))
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = plane
	water.material_override = mat
	water.position.y = FieldLayout.WATER_LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
