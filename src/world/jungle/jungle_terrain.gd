class_name JungleTerrain
extends TerrainGrid
## 베르데온 밀림 지형. JungleLayout의 높이로 2m 격자를 만들고, 같은 격자로 메시(구역별, 멀수록 성긴 LOD)와 충돌체를 만든다
## (TerrainGrid, 결과는 WorldCache에 남는다). 가장자리에는 보이지 않는 벽을 세운다.
## 물: 높이 0m의 수면 한 장(강·폭포 웅덩이·늪, 늪은 흐린 녹갈색), 대지 위 샘과 물길의 수면, 대지 끝에서 웅덩이로
## 쏟아지는 폭포 물줄기와 물보라.

const SHADER := preload("res://assets/shaders/jungle_terrain.gdshader")
const WATER_SHADER := preload("res://assets/shaders/water.gdshader")
const FALL_SHADER := preload("res://assets/shaders/waterfall.gdshader")
const CELL := 2.0
const CELLS := int(JungleLayout.HALF_SIZE * 2.0 / CELL)
const SIDE := CELLS + 1
const CHUNK_CELLS := 64
## 지형 계산에 쓰이는 스크립트(고치면 캐시를 새로 만든다)
const SCRIPTS: Array[String] = ["res://src/world/jungle/jungle_layout.gd", "res://src/world/jungle/jungle_terrain.gd",
	"res://src/world/terrain_grid.gd", "res://src/world/polyline_index.gd", "res://src/world/field/field_layout.gd"]
## 샘과 물길의 수면 높이
const SPRING_WATER := JungleLayout.PLATEAU_HEIGHT - 0.55

var layout: JungleLayout
## 폭포 물줄기(물보라 포함)
var waterfall: Node3D


func build(jungle_layout: JungleLayout) -> void:
	layout = jungle_layout
	_setup_grid(JungleLayout.HALF_SIZE, CELL, CHUNK_CELLS)
	compute_grid()
	build_meshes()
	build_collision()
	_build_walls()
	_build_water()
	_build_waterfall()


func _cache_name() -> String:
	return "jungle_terrain"


func _cache_key() -> String:
	return WorldCache.make_key(SCRIPTS, [CELLS, JungleLayout.SEED, JungleLayout.PATH, JungleLayout.SIDE_PATHS,
		JungleLayout.RIVER, JungleLayout.BEACONS, JungleLayout.PLATEAU, JungleLayout.SWAMP])


func _new_sampler() -> RefCounted:
	return JungleLayout.new()


func _sample(sampler: RefCounted, x: float, z: float) -> Array:
	return (sampler as JungleLayout).sample(x, z)


func _map_color(h: float, h_nw: float, col: Color) -> Color:
	if h < JungleLayout.WATER_LEVEL - 0.05:
		return Color(0.16, 0.36, 0.34).lerp(Color(0.08, 0.22, 0.24), clampf(-h, 0.0, 1.0))
	return col * clampf(1.0 + (h - h_nw) * 0.2, 0.6, 1.35)


func is_underwater(x: float, z: float) -> bool:
	return height_at(x, z) < JungleLayout.WATER_LEVEL - 0.05


static func make_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	for kind in TerrainTextures.KINDS:
		mat.set_shader_parameter(StringName("tex_%s" % kind), TerrainTextures.get_texture(kind))
	return mat


func _make_material() -> Material:
	return make_material()


## 가장자리의 보이지 않는 벽
func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "EdgeWalls"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	var wall_half := JungleLayout.HALF_SIZE - 10.0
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


static func _water_material(murky: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	# 강·웅덩이는 맑은 초록빛, 늪은 흐린 녹갈색(늪 자리를 murk_a로 준다)
	mat.set_shader_parameter(&"shallow_color", Color(0.24, 0.46, 0.38))
	mat.set_shader_parameter(&"deep_color", Color(0.05, 0.18, 0.16))
	# 늪물은 얕아서 거품 띠가 넓게 번지면 허옇게 보인다: 띠를 줄이고 빛깔을 어둡게 둔다.
	mat.set_shader_parameter(&"foam_range", 0.1)
	mat.set_shader_parameter(&"murk_shallow", Color(0.17, 0.21, 0.11))
	mat.set_shader_parameter(&"murk_deep", Color(0.05, 0.08, 0.04))
	if murky:
		mat.set_shader_parameter(&"murk_a", Vector4(JungleLayout.SWAMP.x, JungleLayout.SWAMP.y, JungleLayout.SWAMP_RADIUS * 1.3, 0.0))
	else:
		mat.set_shader_parameter(&"murk_a", Vector4(1.0e5, 1.0e5, 0.0, 0.0))
	mat.set_shader_parameter(&"murk_b", Vector4(1.0e5, 1.0e5, 0.0, 0.0))
	return mat


## 수면: 낮은 땅 전체의 물 한 장과 대지 위 샘·물길
func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(JungleLayout.HALF_SIZE * 2.0, JungleLayout.HALF_SIZE * 2.0)
	plane.subdivide_width = 16
	plane.subdivide_depth = 16
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = plane
	water.material_override = _water_material(true)
	water.position.y = JungleLayout.WATER_LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	# 대지 위의 샘(둥근 못)
	var spring := JungleLayout.spring()
	var pond := MeshInstance3D.new()
	pond.name = "SpringWater"
	var disc := CylinderMesh.new()
	disc.top_radius = JungleLayout.SPRING_RADIUS * 1.5
	disc.bottom_radius = JungleLayout.SPRING_RADIUS * 1.5
	disc.height = 0.02
	disc.radial_segments = 32
	disc.rings = 1
	pond.mesh = disc
	pond.material_override = _water_material(false)
	pond.position = Vector3(spring.x, SPRING_WATER, spring.y)
	pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pond)
	# 샘에서 대지 끝까지의 물길
	var lip := JungleLayout.falls_lip()
	var dir := (lip - spring)
	var length := dir.length()
	var stream := MeshInstance3D.new()
	stream.name = "SpringStream"
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.0, length + 1.0)
	stream.mesh = pm
	stream.material_override = pond.material_override
	var mid := spring.lerp(lip, 0.5)
	stream.position = Vector3(mid.x, SPRING_WATER, mid.y)
	stream.rotation.y = atan2(dir.x, dir.y)
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stream)


## 폭포: 대지 끝에서 웅덩이로 떨어지는 물줄기(바깥으로 살짝 휘는 띠 두 겹), 웅덩이의 물보라와 흰 거품
func _build_waterfall() -> void:
	waterfall = Node3D.new()
	waterfall.name = "Waterfall"
	add_child(waterfall)
	var lip := JungleLayout.falls_lip()
	var out := JungleLayout.FALLS_DIR.normalized()
	var side := Vector2(-out.y, out.x)
	var top_y := SPRING_WATER
	var bottom_y := JungleLayout.WATER_LEVEL - 0.2
	var length := top_y - bottom_y
	for layer in 2:
		var width := 9.0 - layer * 1.8
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := 14
		for r in rows + 1:
			var t := float(r) / rows
			# 떨어지며 바깥으로 휘어 나간다(포물선).
			var fwd := 0.4 + layer * 0.4 + t * t * 3.0
			var y := lerpf(top_y, bottom_y, t)
			var spread := width * (1.0 + t * 0.35)
			for c in 2:
				var s := -0.5 + float(c)
				var p := lip + out * fwd + side * s * spread
				st.set_uv(Vector2(float(c), t))
				st.set_normal(Vector3(out.x, 0.25, out.y).normalized())
				st.add_vertex(Vector3(p.x, y, p.y))
		for r in rows:
			var a := r * 2
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(a + 2)
			st.add_index(a + 1)
			st.add_index(a + 3)
			st.add_index(a + 2)
		var mi := MeshInstance3D.new()
		mi.name = "Fall%d" % layer
		mi.mesh = st.commit()
		var mat := ShaderMaterial.new()
		mat.shader = FALL_SHADER
		mat.set_shader_parameter(&"length_m", length)
		mat.set_shader_parameter(&"speed", 1.4 + layer * 0.3)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		waterfall.add_child(mi)
	# 물보라: 웅덩이에 닿는 자리에서 피어오르는 흰 안개 알갱이
	var hit := lip + out * 4.0
	var mist := CPUParticles3D.new()
	mist.name = "Spray"
	mist.amount = 70
	mist.lifetime = 2.6
	mist.position = Vector3(hit.x, JungleLayout.WATER_LEVEL + 0.4, hit.y)
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(4.0, 0.3, 2.0)
	mist.direction = Vector3(out.x, 1.0, out.y)
	mist.spread = 40.0
	mist.gravity = Vector3(0, -0.6, 0)
	mist.initial_velocity_min = 1.2
	mist.initial_velocity_max = 3.4
	mist.scale_amount_min = 1.6
	mist.scale_amount_max = 3.4
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.albedo_color = Color(0.92, 0.96, 0.96, 0.16)
	pmat.albedo_texture = _soft_dot()
	qm.material = pmat
	mist.mesh = qm
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.add_point(0.2, Color(1, 1, 1, 1.0))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0.0))
	mist.color_ramp = ramp
	waterfall.add_child(mist)
	# 웅덩이에 이는 흰 거품
	var foam := MeshInstance3D.new()
	foam.name = "Foam"
	var fd := CylinderMesh.new()
	fd.top_radius = 6.0
	fd.bottom_radius = 6.0
	fd.height = 0.02
	fd.radial_segments = 24
	foam.mesh = fd
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.albedo_color = Color(0.95, 0.98, 0.97, 0.5)
	fmat.albedo_texture = _soft_dot()
	foam.material_override = fmat
	foam.position = Vector3(hit.x, JungleLayout.WATER_LEVEL + 0.03, hit.y)
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	waterfall.add_child(foam)


static var _dot: Texture2D


## 가장자리가 부드럽게 사라지는 둥근 점(물보라·거품)
static func _soft_dot() -> Texture2D:
	if _dot:
		return _dot
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 1.6))
	_dot = ImageTexture.create_from_image(img)
	return _dot
