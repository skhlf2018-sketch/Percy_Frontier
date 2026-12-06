class_name PyramidExterior
extends Node3D
## 세디아 북쪽 끝 「스핑크스의 뜰」에 선 대피라미드(바깥). 스핑크스는 이 안 미로 끝 방에 있다(PyramidWorld).
## - 기자의 대피라미드처럼 모래색 석회암 블록을 계단식으로 쌓은 사각뿔(옆면 기울기 약 52도). 꼭대기에 금빛 갓돌.
##   돌은 바람에 깎여 층 결이 드러나고(사암 결 + 모래 앉은 계단 윗면), 네 모서리는 위로 갈수록 많이 무너졌다
##   (깎여 작아지고 기울어진 돌, 밑에 굴러떨어진 돌 더미). 밑단은 바람에 날려 온 모래 둔덕에 묻혀 있다.
##   크기는 뜰 바닥 반경(DesertLayout.SPHINX_RADIUS)에 맞춘다(지역을 넓혀도 함께 커진다).
## - 남쪽 면 가운데에 돌 문루(입구). 입구의 문(RegionDoor)으로 들어가면 실내 구역 「대피라미드」로 옮긴다.
## - 입구 양옆에 오벨리스크와 화로, 남쪽 길 끝에 거점 「대피라미드 앞」(휴식·부활·저장).

## 옆면 기울기(기자의 대피라미드 약 51.8도)
const SLOPE_DEG := 51.8
## 층 높이(작은 피라미드)와 가장 큰 층 높이. 지역을 넓혀 피라미드가 커지면 층과 블록도 커져 블록 수가 비슷하게 유지된다.
const STEP_MIN := 1.2
const STEP_MAX := 3.2
## 블록 길이(층 높이에 대한 비)
const BLOCK_RATIO := 1.65
## 입구(문루) 크기
const OPENING := Vector2(3.4, 4.4)
const PORCH_DEPTH := 4.5
const PYLON_W := 2.4
const LIMESTONE := Color(0.87, 0.75, 0.55)
const SAND_STAIN := Color(0.78, 0.6, 0.4)

var desert: DesertWorld
var center := Vector3.ZERO
## 밑면 반쪽 너비, 높이, 층 수
var half_base: float = 22.0
var height: float = 28.0
var layers: int = 0
## 층 높이(m)
var step_height: float = STEP_MIN
var door: RegionDoor
var supply: SupplyPoint
## 입구 앞(밖으로 나온 사람이 서는 곳)
var porch_front := Vector3.ZERO

var _mat: ShaderMaterial
var _tunnel := AABB()


func setup(d: DesertWorld) -> void:
	desert = d
	name = "Pyramid"
	center = d.terrain.point_at(DesertLayout.SPHINX_CENTER)
	half_base = clampf(DesertLayout.SPHINX_RADIUS * 0.95, 16.0, 70.0)
	step_height = clampf(half_base / 19.0, STEP_MIN, STEP_MAX)
	var inset := step_height / tan(deg_to_rad(SLOPE_DEG))
	layers = int(floor(half_base / inset))
	height = layers * step_height


func _ready() -> void:
	if desert == null:
		return
	_mat = limestone_material()
	var face_z := center.z + half_base
	_tunnel = AABB(Vector3(center.x - OPENING.x * 0.5 - 0.3, center.y - 1.0, face_z - 2.4),
		Vector3(OPENING.x + 0.6, OPENING.y + 1.6, 2.6))
	_build_steps()
	_build_porch()
	_build_obelisks()
	_place_supply()


## 플레이어가 피라미드 밖(사막)에서 피라미드 쪽 방향을 찾을 때 쓰는 자리(x, z)
func marker_point() -> Vector2:
	return Vector2(center.x, center.z)


## 안에서 나오면 입구 앞에 선다(지형 높이에 맞춘다).
func arrival_transform() -> Transform3D:
	var p := porch_front + Vector3(0, 0, 3.0)
	var g := desert.terrain.point_at(Vector2(p.x, p.z))
	return Transform3D(Basis(), Vector3(p.x, maxf(g.y, center.y) + 0.15, p.z))


# --- 계단식 몸체 ---

func _build_steps() -> void:
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	b.default_bevel = 0.07
	var body := StaticBody3D.new()
	body.name = "PyramidColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5113
	var inset := half_base / float(layers)
	var depth := inset + 0.6
	# 밑동은 모래에 조금 묻힌다(지형이 고르지 않아도 틈이 보이지 않게 한 층 더 내린다).
	var base_y := center.y - step_height * 0.6
	for i in layers:
		var w := half_base - inset * i
		var y0 := base_y + step_height * i
		var cy := y0 + step_height * 0.5
		var weather := 1.0 - 0.18 * (1.0 - float(i) / float(layers))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(w * 2.0, step_height, w * 2.0)
		cs.shape = bs
		cs.position = Vector3(center.x, cy, center.z)
		body.add_child(cs)
		if w < 2.6:
			b.box(Vector3(center.x, cy, center.z), Vector3(w * 2.0, step_height, w * 2.0), _stone(rng, weather))
			continue
		var hl := float(i) / float(layers)
		# 네 면의 블록 띠: 남북 면은 모서리까지, 동서 면은 그 사이
		for side in 4:
			var along_len := w * 2.0 if side < 2 else (w - depth) * 2.0
			var n := maxi(1, int(round(along_len / (step_height * BLOCK_RATIO))))
			var bl := along_len / float(n)
			# 블록 경계: 홀수 층은 반 블록 어긋나게 쌓는다(줄눈이 위아래로 이어지지 않게).
			var cuts: Array[float] = [-along_len * 0.5]
			var first := bl * (0.5 if i % 2 == 1 and n > 1 else 1.0)
			var x := -along_len * 0.5 + first
			while x < along_len * 0.5 - 0.3:
				cuts.append(x)
				x += bl * rng.randf_range(0.85, 1.15)
			cuts.append(along_len * 0.5)
			for k in cuts.size() - 1:
				var t := (cuts[k] + cuts[k + 1]) * 0.5
				var blen := cuts[k + 1] - cuts[k]
				var jitter := rng.randf_range(-0.025, 0.04)
				var bh := step_height - rng.randf_range(0.0, 0.05)
				var pos := Vector3.ZERO
				var size := Vector3.ZERO
				match side:
					0:
						pos = Vector3(center.x + t, cy, center.z + w - depth * 0.5 + jitter)
						size = Vector3(blen - 0.03, bh, depth)
					1:
						pos = Vector3(center.x + t, cy, center.z - w + depth * 0.5 - jitter)
						size = Vector3(blen - 0.03, bh, depth)
					2:
						pos = Vector3(center.x + w - depth * 0.5 + jitter, cy, center.z + t)
						size = Vector3(depth, bh, blen - 0.03)
					_:
						pos = Vector3(center.x - w + depth * 0.5 - jitter, cy, center.z + t)
						size = Vector3(depth, bh, blen - 0.03)
				if _tunnel.intersects(AABB(pos - size * 0.5, size)):
					continue
				# 모서리 가까운 돌은 위로 갈수록 많이 깎이고 기울었다(바깥쪽이 떨어져 나간 돌).
				var corner_d := along_len * 0.5 - absf(t)
				var wear := smoothstep(step_height * 2.2, 0.0, corner_d) * (0.25 + 0.75 * hl)
				var basis := Basis.IDENTITY
				if wear > 0.05 and rng.randf() < 0.75:
					var out := _side_normal(side)
					var shrink := wear * rng.randf_range(0.25, 0.6)
					var sx := Vector3(absf(out.x), 0, absf(out.z))
					size = size - sx * size * shrink * 0.55 - Vector3(0, size.y * shrink * 0.3, 0)
					pos = pos - out * (depth * shrink * 0.27) - Vector3(0, step_height * shrink * 0.15, 0)
					basis = Basis(Vector3.UP, rng.randf_range(-0.12, 0.12) * wear) * Basis(out.cross(Vector3.UP), rng.randf_range(-0.1, 0.1) * wear)
				b.box(pos, size, _stone(rng, weather), basis, Color(0, 0, 0, 0), 0.07 + wear * 0.25)
	var mi := MeshInstance3D.new()
	mi.name = "PyramidBody"
	mi.mesh = b.commit()
	mi.material_override = _mat
	mi.set_instance_shader_parameter(&"ground_y", center.y + step_height * 0.4)
	add_child(mi)
	_build_rubble(rng, base_y)
	_build_sand_drifts(rng)
	# 금빛 갓돌
	var cap := MeshInstance3D.new()
	cap.name = "Capstone"
	var cm := CylinderMesh.new()
	cm.radial_segments = 4
	cm.rings = 1
	cm.top_radius = 0.0
	cm.bottom_radius = 2.4
	cm.height = 2.6
	cap.mesh = cm
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.74, 0.34)
	gold.metallic = 0.85
	gold.roughness = 0.3
	cap.material_override = gold
	cap.rotation.y = PI * 0.25
	cap.position = Vector3(center.x, base_y + height + 1.3, center.z)
	add_child(cap)


## 풍화된 석회암(구조물 재질): 사암 층 결과 색 얼룩, 위를 보는 계단 윗면과 밑단에 모래가 앉는다.
static func limestone_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = StructureKit.SHADER
	# 사암 층 결을 크게(돌 하나에 층이 두세 줄) 얕게 써서 나뭇결처럼 보이지 않게 한다. 색 얼룩은 돌마다의 정점 색이 맡는다.
	m.set_shader_parameter(&"detail", DesertTextures.get_texture(&"sandstone"))
	m.set_shader_parameter(&"tile_m", 6.5)
	m.set_shader_parameter(&"normal_depth", 0.75)
	m.set_shader_parameter(&"height_shade", 0.26)
	m.set_shader_parameter(&"roughness_base", 0.9)
	m.set_shader_parameter(&"grime", 0.35)
	m.set_shader_parameter(&"moss", 0.0)
	m.set_shader_parameter(&"grime_color", Color(0.55, 0.4, 0.28))
	m.set_shader_parameter(&"sand", 0.95)
	m.set_shader_parameter(&"sand_color", DesertProps.SAND)
	return m


## 면 번호(0 남, 1 북, 2 동, 3 서)의 바깥 방향
static func _side_normal(side: int) -> Vector3:
	match side:
		0:
			return Vector3.BACK
		1:
			return Vector3.FORWARD
		2:
			return Vector3.RIGHT
	return Vector3.LEFT


## 모서리에서 떨어져 밑에 굴러 있는 돌 더미(충돌 없음, 작은 돌만): 무너진 모서리 아래 모래에 반쯤 묻혔다.
func _build_rubble(rng: RandomNumberGenerator, base_y: float) -> void:
	var b := DesertProps._builder()
	b.default_bevel = 0.08
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var corner := Vector3(center.x + sx * half_base, base_y, center.z + sz * half_base)
			for k in 9:
				var a := rng.randf_range(-0.6, 0.6) + atan2(sx, sz)
				var d := rng.randf_range(0.8, 4.5)
				var p := corner + Vector3(sin(a), 0, cos(a)) * d
				var g := desert.terrain.point_at(Vector2(p.x, p.z)).y
				var sz3 := Vector3(rng.randf_range(0.4, 0.95), rng.randf_range(0.3, 0.6), rng.randf_range(0.4, 0.8))
				var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4)) \
					* Basis(Vector3.BACK, rng.randf_range(-0.4, 0.4))
				b.box(Vector3(p.x, g + sz3.y * 0.2, p.z), sz3, _stone(rng, 0.92), basis, Color(0, 0, 0, 0), 0.1)
	var mi := MeshInstance3D.new()
	mi.name = "CornerRubble"
	mi.mesh = b.commit()
	mi.material_override = _mat
	mi.set_instance_shader_parameter(&"ground_y", center.y + 0.3)
	add_child(mi)


## 밑단의 모래 둔덕: 네 면을 따라 바람에 날려 온 모래가 벽에 기대 쌓였다(면에서 멀어질수록 낮아지는 비탈, 물결치는 높이).
## 지형을 따라가고 면 앞에서 높이 0.3~1.1m(사람 눈높이보다 낮게). 입구 앞은 비워 둔다. 충돌 없음(장식).
func _build_sand_drifts(rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sand := Color(0.88, 0.71, 0.5)
	var n_along := 64
	var n_out := 7
	var reach := step_height * 2.6
	for side in 4:
		var out := _side_normal(side)
		var along := Vector3(-out.z, 0, out.x)
		var phase := rng.randf() * 10.0
		var grid: Array = []
		for j in n_out + 1:
			var row: Array[Vector3] = []
			var u := float(j) / n_out
			for i in n_along + 1:
				var f := float(i) / n_along
				var t := (f * 2.0 - 1.0) * (half_base + reach * 0.5)
				var p := center + out * (half_base - step_height * 0.35 + u * reach) + along * t
				var wave := 0.5 + 0.5 * sin(f * 9.0 + phase) * sin(f * 3.3 + phase * 0.7)
				var vis := 0.3 + 0.8 * wave
				if side == 0:
					vis *= smoothstep(OPENING.x * 0.5 + PYLON_W + 1.0, OPENING.x * 0.5 + PYLON_W + 5.0, absf(t))
				vis *= smoothstep(half_base + reach * 0.5, half_base - reach * 0.3, absf(t))
				var g := desert.terrain.point_at(Vector2(p.x, p.z)).y
				row.append(Vector3(p.x, g - 0.06 + (vis + 0.06) * pow(1.0 - u, 1.7), p.z))
			grid.append(row)
		for j in n_out:
			var ra: Array[Vector3] = grid[j]
			var rb: Array[Vector3] = grid[j + 1]
			for i in n_along:
				for tri: Array in [[ra[i], rb[i], ra[i + 1]], [ra[i + 1], rb[i], rb[i + 1]]]:
					var v0: Vector3 = tri[0]
					var v1: Vector3 = tri[1]
					var v2: Vector3 = tri[2]
					# 앞면이 위를 보게 순서를 맞춘다(MeshKit.Builder.tri와 같은 규칙).
					if (v2 - v0).cross(v1 - v0).y < 0.0:
						var tmp := v1
						v1 = v2
						v2 = tmp
					for v: Vector3 in [v0, v1, v2]:
						st.set_color(sand)
						st.set_uv(Vector2(v.x, v.z) / 4.2)
						st.add_vertex(v)
	st.index()
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = "SandDrifts"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	m.normal_enabled = true
	m.normal_texture = DesertTextures.get_texture(&"ripples")
	m.normal_scale = 0.8
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 4.2
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mi.material_override = m
	add_child(mi)


static func _stone(rng: RandomNumberGenerator, weather: float) -> Color:
	var c := LIMESTONE.lerp(SAND_STAIN, rng.randf() * 0.35) * rng.randf_range(0.86, 1.06) * weather
	return Color(c.r, c.g, c.b, 1.0)


# --- 입구(문루) ---

func _build_porch() -> void:
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	b.default_bevel = 0.06
	var body := StaticBody3D.new()
	body.name = "PorchColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var face_z := center.z + half_base
	var front_z := face_z + PORCH_DEPTH
	var floor_y := desert.terrain.point_at(Vector2(center.x, front_z)).y
	floor_y = minf(floor_y, center.y + 0.6)
	var mid_z := face_z + PORCH_DEPTH * 0.5 - 1.0
	var depth := PORCH_DEPTH + 2.0
	var tall := OPENING.y + 2.6
	var col := LIMESTONE * 0.95
	var rng := RandomNumberGenerator.new()
	rng.seed = 5119
	for s: float in [-1.0, 1.0]:
		var px := center.x + s * (OPENING.x * 0.5 + PYLON_W * 0.5)
		var pos := Vector3(px, floor_y - 0.6 + tall * 0.5, mid_z)
		var size := Vector3(PYLON_W, tall + 1.2, depth)
		_pylon(b, pos, size, s, col, rng)
		PyramidWorld._add_box_shape(body, pos, size)
	# 상인방(날개 펼친 해를 새겼다)과 위의 처마
	var lintel_pos := Vector3(center.x, floor_y + OPENING.y + 0.9, mid_z)
	var lintel := Vector3(OPENING.x + 0.1, 1.8, depth)
	b.box(lintel_pos, lintel, Color(col * 0.97, 1.0))
	PyramidWorld._add_box_shape(body, lintel_pos, lintel)
	_winged_sun(b, Vector3(center.x, lintel_pos.y + 0.05, mid_z + depth * 0.5), 0.55)
	# 오목한 처마(아래 둥근 띠 → 앞으로 휘어 나온 세 단 → 평평한 머리)
	var top_y := floor_y + tall
	var cw := OPENING.x + PYLON_W * 2.0
	b.frustum(Vector3(center.x - cw * 0.5, top_y + 0.1, mid_z + depth * 0.5 + 0.05),
		Vector3(center.x + cw * 0.5, top_y + 0.1, mid_z + depth * 0.5 + 0.05), 0.14, 0.14, 10, Color(col * 1.03, 1.0))
	for k in 3:
		var grow := 0.12 + k * 0.16
		b.box(Vector3(center.x, top_y + 0.25 + k * 0.17, mid_z + grow * 0.5), Vector3(cw + grow * 1.2, 0.18, depth + grow),
			Color(col * (1.0 - 0.03 * k), 1.0))
	b.box(Vector3(center.x, top_y + 0.84, mid_z + 0.32), Vector3(cw + 0.8, 0.16, depth + 0.6), Color(col * 1.03, 1.0))
	# 문틀 안쪽의 한 단 들어간 문설주(칠한 띠)
	for s: float in [-1.0, 1.0]:
		var jx := center.x + s * (OPENING.x * 0.5 - 0.08)
		b.box(Vector3(jx, floor_y + OPENING.y * 0.5, mid_z + depth * 0.5 - 0.15), Vector3(0.18, OPENING.y, 0.3), Color(col * 0.92, 1.0))
		b.box(Vector3(jx - s * 0.02, floor_y + OPENING.y * 0.5, mid_z + depth * 0.5 + 0.005), Vector3(0.06, OPENING.y * 0.85, 0.02),
			Color(0.3, 0.38, 0.5) if s < 0.0 else Color(0.6, 0.32, 0.2))
	# 통로 바닥과 안쪽 어둠
	b.box(Vector3(center.x, floor_y - 0.25, mid_z), Vector3(OPENING.x + 0.2, 0.5, depth), Color(0.7, 0.6, 0.45, 1.0))
	var mi := MeshInstance3D.new()
	mi.name = "Porch"
	mi.mesh = b.commit()
	mi.material_override = _mat
	mi.set_instance_shader_parameter(&"ground_y", floor_y)
	add_child(mi)
	var dark := MeshInstance3D.new()
	dark.name = "DoorDark"
	var qm := QuadMesh.new()
	qm.size = OPENING
	dark.mesh = qm
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.015, 0.01, 0.008)
	dark.material_override = dm
	dark.position = Vector3(center.x, floor_y + OPENING.y * 0.5, face_z - 1.2)
	add_child(dark)
	# 통로 안쪽 끝의 약한 횃불 빛
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.6, 0.3)
	glow.light_energy = 0.8
	glow.omni_range = 4.0
	glow.position = Vector3(center.x, floor_y + 2.4, face_z - 0.6)
	add_child(glow)
	porch_front = Vector3(center.x, floor_y, front_z)
	door = RegionDoor.new()
	door.name = "PyramidDoor"
	door.destination = RegionDB.PYRAMID
	door.door_prompt = "대피라미드 안으로 들어간다"
	door.door_label = "대피라미드"
	door.opening = Vector3(OPENING.x, OPENING.y, 2.4)
	door.position = Vector3(center.x, floor_y, face_z + 1.4)
	add_child(door)
	# 입구 양옆 화로(밤에 길잡이)
	for s: float in [-1.0, 1.0]:
		var at := Vector3(center.x + s * (OPENING.x * 0.5 + PYLON_W + 1.6), 0.0, front_z + 1.2)
		at.y = desert.terrain.point_at(Vector2(at.x, at.z)).y
		_brazier(at)


## 문루의 탑(경사진 벽): 바깥쪽과 앞뒤로 조금씩 좁아지며 올라가는 돌 줄(안쪽 문설주는 곧다),
## 앞면에 새긴 글자 기둥 둘. 충돌 상자(pos, size) 안에 들어간다.
static func _pylon(b: MeshKit.Builder, pos: Vector3, size: Vector3, side: float, col: Color, rng: RandomNumberGenerator) -> void:
	var courses := 8
	var bottom := pos.y - size.y * 0.5
	var ch := size.y / courses
	for k in courses:
		var t := (float(k) + 0.5) / courses
		var w := size.x * lerpf(1.0, 0.84, t)
		var d := size.z * lerpf(1.0, 0.93, t)
		# 안쪽(문 쪽) 면은 곧게 두고 바깥쪽만 들인다.
		var cx := pos.x - side * (size.x - w) * 0.5
		b.box(Vector3(cx, bottom + ch * (k + 0.5), pos.z), Vector3(w, ch - 0.025, d), Color(col * rng.randf_range(0.94, 1.04), 1.0),
			Basis.IDENTITY, Color(0, 0, 0, 0), 0.05)
	# 앞면의 새긴 글자 기둥: 작은 홈 무늬가 세로로 늘어선다(얕게 파인 짙은 돌)
	for c in 2:
		var gx := pos.x - side * (0.15 + c * 0.55) + side * 0.1
		var y := bottom + size.y * 0.3
		while y < bottom + size.y * 0.88:
			var gh := rng.randf_range(0.14, 0.3)
			var gw := rng.randf_range(0.14, 0.34)
			var front := pos.z + size.z * 0.5 * lerpf(1.0, 0.93, (y + gh * 0.5 - bottom) / size.y)
			b.box(Vector3(gx, y + gh * 0.5, front + 0.004), Vector3(gw, gh, 0.03), Color(col * 0.72, 1.0), Basis.IDENTITY,
				Color(0, 0, 0, 0), 0.01)
			y += gh + rng.randf_range(0.08, 0.16)


## 날개 펼친 해(상인방의 돋을새김): 둥근 해와 양옆의 깃 세 겹(옅게 남은 금·청금석 칠)
static func _winged_sun(b: MeshKit.Builder, at: Vector3, k: float) -> void:
	var gold := Color(0.95, 0.76, 0.42)
	var blue := Color(0.42, 0.55, 0.68)
	b.frustum(at, at + Vector3(0, 0, 0.08), 0.42 * k, 0.4 * k, 16, gold)
	for side: float in [-1.0, 1.0]:
		for row in 3:
			var n := 6 - row
			for i in n:
				var f := float(i) / maxf(n - 1, 1)
				var x := at.x + side * (0.5 + f * (2.3 - row * 0.4)) * k
				var fl := (0.32 + row * 0.12) * k * lerpf(1.0, 0.7, f)
				b.box(Vector3(x, at.y + (0.22 - row * 0.2 - f * 0.12) * k - fl * 0.5, at.z + 0.03), Vector3(0.36 * k, fl, 0.05),
					gold if row == 0 else (blue if row == 1 else gold.darkened(0.15)), Basis(Vector3.BACK, side * (0.06 + f * 0.2)))


func _brazier(at: Vector3) -> void:
	var b := MeshKit.Builder.new()
	b.frustum(at, at + Vector3.UP * 1.1, 0.28, 0.2, 10, Color(0.55, 0.45, 0.33))
	b.frustum(at + Vector3.UP * 1.1, at + Vector3.UP * 1.45, 0.3, 0.55, 12, Color(0.3, 0.22, 0.16))
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	mi.material_override = MeshKit.solid_material()
	add_child(mi)
	var fire := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.6
	fire.mesh = sm
	fire.material_override = CombatFx.glow_material(Color(1.0, 0.55, 0.2), 3.0)
	fire.position = at + Vector3.UP * 1.6
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fire)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.3)
	l.light_energy = 2.2
	l.omni_range = 10.0
	l.position = at + Vector3.UP * 1.9
	add_child(l)


## 입구 양옆 오벨리스크
func _build_obelisks() -> void:
	var stone := DesertDecor.stone_material(Color(0.8, 0.68, 0.5))
	var body := StaticBody3D.new()
	body.name = "ObeliskColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	for s: float in [-1.0, 1.0]:
		var p2 := Vector2(center.x + s * (OPENING.x * 0.5 + PYLON_W + 5.0), center.z + half_base + PORCH_DEPTH + 4.0)
		var base := desert.terrain.point_at(p2)
		var h := 9.0
		var shaft := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.radial_segments = 4
		cm.rings = 1
		cm.top_radius = 0.6
		cm.bottom_radius = 1.0
		cm.height = h
		shaft.mesh = cm
		shaft.material_override = stone
		shaft.position = base + Vector3.UP * (h * 0.5 - 0.3)
		shaft.rotation.y = PI * 0.25
		add_child(shaft)
		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.radial_segments = 4
		tm.rings = 1
		tm.top_radius = 0.0
		tm.bottom_radius = 0.6
		tm.height = 1.0
		tip.mesh = tm
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(0.95, 0.75, 0.35)
		gold.metallic = 0.8
		gold.roughness = 0.35
		tip.material_override = gold
		tip.position = base + Vector3.UP * (h - 0.3 + 0.5)
		tip.rotation.y = PI * 0.25
		add_child(tip)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.6, h, 1.6)
		cs.shape = bs
		cs.position = shaft.position
		cs.rotation.y = PI * 0.25
		body.add_child(cs)


func _place_supply() -> void:
	supply = SupplyPoint.new()
	supply.name = "Supply_sphinx"
	supply.label_text = "대피라미드 앞"
	var at := DesertLayout.SPHINX_REST
	var to_center := DesertLayout.SPHINX_CENTER - at
	supply.rotation.y = atan2(to_center.x, to_center.y)
	supply.position = desert.terrain.point_at(at + Vector2(3.0, 0))
	add_child(supply)
