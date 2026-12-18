class_name BugTerrain
extends TerrainGrid
## 8지역 「에#$이21^티*&!」의 땅. BugLayout의 높이(네모 판마다 어긋난 턱)로 2m 격자를 만들고, 같은 격자로 메시(구역별 LOD)와 충돌체를
## 만든다(TerrainGrid, 결과는 WorldCache에 남는다). 판의 밝기·틈·텅 빈 판의 격자선은 땅 셰이더(bug_ground)가 자리로 그린다.
## 판 종류(텅 빈 판·회색 판·그 밖)는 판마다 한 칸인 작은 그림(tile_map)으로 셰이더에 넘긴다 — 정점 색은 2m 격자라 판 경계가
## 번지지만, 이 그림으로 판 가장자리에 딱 맞춘다(선임).
## 가장자리에는 보이지 않는 벽을 세운다(회색 언덕 뒤).

const SHADER := preload("res://assets/shaders/bug_ground.gdshader")
const CELL := 2.0
const CELLS := int(BugLayout.HALF_SIZE * 2.0 / CELL)
const CHUNK_CELLS := 64
## 땅 계산에 쓰이는 스크립트(고치면 캐시를 새로 만든다)
const SCRIPTS: Array[String] = ["res://src/world/bug/bug_layout.gd", "res://src/world/bug/bug_terrain.gd",
	"res://src/world/terrain_grid.gd"]

var layout: BugLayout
var material: ShaderMaterial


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
	var n := tile_count()
	mat.set_shader_parameter(&"map_tiles", float(n))
	mat.set_shader_parameter(&"tile_map", ImageTexture.create_from_image(tile_map_image()))
	material = mat
	return mat


## 한 변의 판 수
static func tile_count() -> int:
	return int(BugLayout.HALF_SIZE * 2.0 / BugLayout.TILE)


## 판 종류 그림(판 하나 = 한 칸, R: 1 텅 빈 판 · 0.5 회색 판 · 0 그 밖(마을·오류의 방 — 정점 색을 쓴다)).
## 판 가운데와 네 귀퉁이 안쪽이 모두 회색 또는 텅 빈 색이어야 회색·텅 빈 판으로 친다(마을·방 경계는 정점 색 그대로).
static func tile_map_image() -> Image:
	var n := tile_count()
	var img := Image.create(n, n, false, Image.FORMAT_R8)
	var t := BugLayout.TILE
	for j in n:
		for i in n:
			var o := Vector2(-BugLayout.HALF_SIZE + float(i) * t, -BugLayout.HALF_SIZE + float(j) * t)
			var c := o + Vector2(t, t) * 0.5
			var plain := true
			for q: Vector2 in [c, o + Vector2(0.3, 0.3), o + Vector2(t - 0.3, 0.3), o + Vector2(0.3, t - 0.3), o + Vector2(t - 0.3, t - 0.3)]:
				var col := BugLayout.color_at(q)
				if col != BugLayout.COL_GREY and col != BugLayout.COL_VOID:
					plain = false
					break
			var v := 0.0
			if plain:
				v = 1.0 if BugLayout.is_void_tile(c) else 0.5
			img.set_pixel(i, j, Color(v, v, v))
	return img


## 밤의 정도(0 낮 .. 1 밤): 텅 빈 판의 격자선이 은은하게 빛난다.
func set_night(amount: float) -> void:
	if material:
		material.set_shader_parameter(&"night", clampf(amount, 0.0, 1.0))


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
