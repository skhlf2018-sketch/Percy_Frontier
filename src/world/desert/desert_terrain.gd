class_name DesertTerrain
extends Node3D
## 세디아 지형. DesertLayout의 높이로 2m 격자를 만들고, 같은 격자로 메시(구역별)와 충돌체를 만든다.
## 가장자리에는 보이지 않는 벽을 세워 둔덕 너머로 나가지 않게 한다.

const SHADER := preload("res://assets/shaders/desert_terrain.gdshader")
const CELL := 2.0
const CELLS := 160
const SIDE := CELLS + 1
const CHUNK_CELLS := 32

var layout: DesertLayout
var heights := PackedFloat32Array()
var colors := PackedColorArray()
var weights := PackedColorArray()


func build(desert_layout: DesertLayout) -> void:
	layout = desert_layout
	_compute()
	_build_meshes()
	_build_collision()
	_build_walls()


func _compute() -> void:
	heights.resize(SIDE * SIDE)
	colors.resize(SIDE * SIDE)
	weights.resize(SIDE * SIDE)
	var half := DesertLayout.HALF_SIZE
	for zi in SIDE:
		var z := -half + zi * CELL
		for xi in SIDE:
			var x := -half + xi * CELL
			var h := layout.height(x, z)
			heights[zi * SIDE + xi] = h
			colors[zi * SIDE + xi] = layout.ground_color(Vector2(x, z), h)
			weights[zi * SIDE + xi] = layout.ground_weights(Vector2(x, z), h)


## 격자를 보간한 지면 높이(충돌체와 같다)
func height_at(x: float, z: float) -> float:
	var fx := clampf((x + DesertLayout.HALF_SIZE) / CELL, 0.0, CELLS - 0.001)
	var fz := clampf((z + DesertLayout.HALF_SIZE) / CELL, 0.0, CELLS - 0.001)
	var xi := int(fx)
	var zi := int(fz)
	var tx := fx - xi
	var tz := fz - zi
	var h00 := heights[zi * SIDE + xi]
	var h10 := heights[zi * SIDE + xi + 1]
	var h01 := heights[(zi + 1) * SIDE + xi]
	var h11 := heights[(zi + 1) * SIDE + xi + 1]
	if tx + tz <= 1.0:
		return h00 + (h10 - h00) * tx + (h01 - h00) * tz
	return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)


func normal_at(x: float, z: float) -> Vector3:
	var dx := height_at(x + CELL, z) - height_at(x - CELL, z)
	var dz := height_at(x, z + CELL) - height_at(x, z - CELL)
	return Vector3(-dx, 2.0 * CELL, -dz).normalized()


func point_at(p: Vector2) -> Vector3:
	return Vector3(p.x, height_at(p.x, p.y), p.y)


static func make_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"tex_sand", TerrainTextures.get_texture(&"sand"))
	mat.set_shader_parameter(&"tex_dirt", TerrainTextures.get_texture(&"dirt"))
	mat.set_shader_parameter(&"tex_rock", TerrainTextures.get_texture(&"rock"))
	return mat


func _vertex_normal(xi: int, zi: int) -> Vector3:
	var l := heights[zi * SIDE + maxi(xi - 1, 0)]
	var r := heights[zi * SIDE + mini(xi + 1, SIDE - 1)]
	var d := heights[maxi(zi - 1, 0) * SIDE + xi]
	var u := heights[mini(zi + 1, SIDE - 1) * SIDE + xi]
	return Vector3(l - r, 2.0 * CELL, d - u).normalized()


func _build_meshes() -> void:
	var mat := make_material()
	var chunks := CELLS / CHUNK_CELLS
	var half := DesertLayout.HALF_SIZE
	for cz in chunks:
		for cx in chunks:
			var verts := PackedVector3Array()
			var normals := PackedVector3Array()
			var cols := PackedColorArray()
			var custom := PackedByteArray()
			var indices := PackedInt32Array()
			var n := CHUNK_CELLS + 1
			for j in n:
				var zi := cz * CHUNK_CELLS + j
				for i in n:
					var xi := cx * CHUNK_CELLS + i
					verts.append(Vector3(-half + xi * CELL, heights[zi * SIDE + xi], -half + zi * CELL))
					normals.append(_vertex_normal(xi, zi))
					cols.append(colors[zi * SIDE + xi])
					var wgt := weights[zi * SIDE + xi]
					custom.append_array([int(wgt.r * 255.0), int(wgt.g * 255.0), int(wgt.b * 255.0), int(wgt.a * 255.0)])
			for j in CHUNK_CELLS:
				for i in CHUNK_CELLS:
					var a := j * n + i
					var b := a + 1
					var c := a + n
					var d := c + 1
					indices.append_array([a, b, c, b, d, c])
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_COLOR] = cols
			arrays[Mesh.ARRAY_CUSTOM0] = custom
			arrays[Mesh.ARRAY_INDEX] = indices
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
				Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			var mi := MeshInstance3D.new()
			mi.name = "Chunk_%d_%d" % [cx, cz]
			mi.mesh = mesh
			mi.material_override = mat
			add_child(mi)


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	var shape := HeightMapShape3D.new()
	shape.map_width = SIDE
	shape.map_depth = SIDE
	var data := PackedFloat32Array()
	data.resize(SIDE * SIDE)
	for i in SIDE * SIDE:
		data[i] = heights[i] / CELL
	shape.map_data = data
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.scale = Vector3.ONE * CELL
	body.add_child(cs)
	add_child(body)


## 가장자리의 보이지 않는 벽
func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "EdgeWalls"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	var half := DesertLayout.HALF_SIZE - 10.0
	for i in 4:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var along_x := i < 2
		bs.size = Vector3(half * 2.0 + 4.0, 80.0, 2.0) if along_x else Vector3(2.0, 80.0, half * 2.0 + 4.0)
		cs.shape = bs
		var sgn := -1.0 if i % 2 == 0 else 1.0
		cs.position = Vector3(0, 30.0, sgn * half) if along_x else Vector3(sgn * half, 30.0, 0)
		body.add_child(cs)
	add_child(body)
