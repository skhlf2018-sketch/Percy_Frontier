class_name DesertProps
extends RefCounted
## 세디아의 구조물·소품 모양과 재질(기획서 §23.1 사실적 재질). 배치는 DesertDecor가 정하고, 여기서는 모양만 만든다.
## - 사암 재질: 층 결(DesertTextures.sandstone)과 층 색 얼룩, 위를 보는 홈과 아랫단에 쌓인 모래(structure.gdshader의 sand)
## - 무너진 신전: 홈이 파인 기둥(어긋난 돌 북, 부러진 꼭대기 또는 기둥머리), 돌 쌓기 벽(위가 무너진 줄), 금 간 바닥 돌판,
##   쓰러진 거대 석상의 머리(줄무늬 머릿수건, 떨어져 나간 코)
## - 관문 야영지: 줄무늬 천막(처진 천, 기둥, 당김 줄), 테를 두른 나무 상자, 바람에 휜 깃발, 돌로 두른 모닥불 자리
## 좌표: 원점이 밑면 가운데(따로 적은 것 제외), 단위는 m.

const K := CreatureMaterials.Kind
const SAND := Color(0.86, 0.72, 0.52)
const PALE := Color(0.86, 0.77, 0.62)
const CLOTH_A := Color(0.82, 0.74, 0.6)
const CLOTH_B := Color(0.6, 0.3, 0.22)

static var _materials: Dictionary = {}


static func clear_cache() -> void:
	_materials.clear()
	# 대피라미드 안·미믹이 한 번 만들어 나눠 쓰는 재질·메시도 함께 놓는다.
	SphinxArena._sarcophagus = null
	ChestMimic._brass = null


## 사암 재질(StandardMaterial3D, 세계 좌표 삼면 투영): 층 결 법선과 층 색 얼룩을 col에 곱한다.
## 스핑크스의 뜰 오벨리스크처럼 다른 곳에서도 같은 재질을 쓴다(DesertDecor.stone_material).
static func sandstone_material(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = DesertTextures.get_texture(&"sandstone_tone")
	m.roughness = 0.9
	m.normal_enabled = true
	m.normal_texture = DesertTextures.get_texture(&"sandstone")
	m.normal_scale = 1.1
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE / 2.8
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	return m


## 구조물 재질(정점 색 + 결 텍스처 + 모래): carved 다듬은 사암(쪼아 다듬은 면), wood 바람에 바랜 나무
static func material(kind: StringName) -> ShaderMaterial:
	if _materials.has(kind):
		return _materials[kind]
	var m := ShaderMaterial.new()
	m.shader = StructureKit.SHADER
	match kind:
		&"wood":
			m.set_shader_parameter(&"detail", StructureTextures.get_texture(&"wood"))
			m.set_shader_parameter(&"tile_m", 1.4)
			m.set_shader_parameter(&"normal_depth", 0.9)
			m.set_shader_parameter(&"height_shade", 0.38)
			m.set_shader_parameter(&"roughness_base", 0.86)
			m.set_shader_parameter(&"grime", 0.3)
			m.set_shader_parameter(&"grime_color", Color(0.5, 0.4, 0.3))
			m.set_shader_parameter(&"sand", 0.45)
		_:
			# 다듬은 사암: 정으로 쪼아 다듬은 면(회벽 결)에 떨어져 나간 자리와 잔금
			m.set_shader_parameter(&"detail", StructureTextures.get_texture(&"plaster"))
			m.set_shader_parameter(&"tile_m", 1.8)
			m.set_shader_parameter(&"normal_depth", 1.1)
			m.set_shader_parameter(&"height_shade", 0.4)
			m.set_shader_parameter(&"roughness_base", 0.88)
			m.set_shader_parameter(&"grime", 0.4)
			m.set_shader_parameter(&"grime_color", Color(0.5, 0.36, 0.26))
			m.set_shader_parameter(&"sand", 0.8)
	m.set_shader_parameter(&"moss", 0.0)
	m.set_shader_parameter(&"sand_color", SAND)
	_materials[kind] = m
	return m


## 조립기 하나를 메시로 만들어 parent 아래에 둔다(ground_y: 모래가 쌓이는 땅 높이).
static func emit(b: MeshKit.Builder, kind: StringName, parent: Node3D, xf: Transform3D, ground_y: float, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	mi.mesh = b.commit()
	mi.material_override = material(kind)
	mi.transform = xf
	mi.set_instance_shader_parameter(&"ground_y", ground_y)
	parent.add_child(mi)
	return mi


static func _builder() -> MeshKit.Builder:
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	b.default_bevel = 0.04
	return b


static func _tint(col: Color, rng: RandomNumberGenerator, amount: float = 0.06) -> Color:
	var k := 1.0 + rng.randf_range(-amount, amount)
	return Color(col.r * k, col.g * k * (1.0 + rng.randf_range(-0.02, 0.02)), col.b * k)


# --- 무너진 신전 ---

## 신전 기둥(원점 = 밑면 가운데): 두 단 받침돌, 홈이 파인 돌 북을 쌓은 기둥(지진에 조금씩 어긋났다),
## 키가 크면 기둥머리가 남아 있고, 낮으면 꼭대기가 들쭉날쭉 부러져 있다.
static func column(height: float, radius: float, seed_value: int, col: Color = PALE) -> MeshKit.Builder:
	var b := _builder()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var twist := rng.randf_range(-0.06, 0.06)
	b.box(Vector3(0, 0.1, 0), Vector3(radius * 2.7, 0.42, radius * 2.7), _tint(col.darkened(0.06), rng), Basis(Vector3.UP, twist),
		Color(0, 0, 0, 0), 0.06)
	b.box(Vector3(0, 0.38, 0), Vector3(radius * 2.35, 0.16, radius * 2.35), _tint(col, rng), Basis(Vector3.UP, twist), Color(0, 0, 0, 0), 0.04)
	# 둥근 받침(토루스 대신 두 단 원뿔대)
	_ring_band(b, 0.46, 0.1, radius * 1.16, radius * 1.08, 32, _tint(col, rng))
	_ring_band(b, 0.56, 0.06, radius * 1.08, radius * 1.02, 32, _tint(col, rng))
	var intact := height > 4.5
	var shaft_top := height - (0.62 if intact else 0.0)
	var y := 0.62
	while y < shaft_top - 0.08:
		var drum := rng.randf_range(0.8, 1.15)
		var y1 := minf(y + drum, shaft_top)
		if shaft_top - y1 < 0.35:
			y1 = shaft_top
		var last := y1 >= shaft_top - 0.001
		var r0 := radius * lerpf(1.0, 0.86, y / maxf(height, 0.01))
		var r1 := radius * lerpf(1.0, 0.86, y1 / maxf(height, 0.01))
		var off := Vector3(rng.randf_range(-0.035, 0.035), 0.0, rng.randf_range(-0.035, 0.035)) * (y / 3.0)
		_drum(b, off + Vector3(0, y, 0), y1 - y, r0, r1, rng.randf() * TAU, _tint(col, rng, 0.07), last and not intact, rng)
		y = y1
	if intact:
		var rt := radius * 0.86
		_ring_band(b, shaft_top, 0.08, rt * 0.98, rt * 1.08, 32, _tint(col, rng))
		_ring_band(b, shaft_top + 0.08, 0.22, rt * 1.08, rt * 1.42, 32, _tint(col, rng))
		b.box(Vector3(0, shaft_top + 0.44, 0), Vector3(rt * 3.1, 0.34, rt * 3.1), _tint(col.darkened(0.04), rng),
			Basis(Vector3.UP, twist + rng.randf_range(-0.1, 0.1)), Color(0, 0, 0, 0), 0.05)
	return b


## 원뿔대 띠(뚜껑 있음)
static func _ring_band(b: MeshKit.Builder, y: float, h: float, r0: float, r1: float, sides: int, col: Color) -> void:
	b.frustum(Vector3(0, y, 0), Vector3(0, y + h, 0), r0, r1, sides, col, 0.0, 0.0, true)


## 홈 파인 돌 북 하나: 위아래 모서리를 깎고, 겉은 풍화로 조금씩 패였다. broken이면 윗면이 깨져 들쭉날쭉하다.
static func _drum(b: MeshKit.Builder, base: Vector3, h: float, r0: float, r1: float, rot: float, col: Color, broken: bool,
		rng: RandomNumberGenerator) -> void:
	var sides := 48
	var flutes := 16.0
	var rings: Array[Vector2] = [Vector2(0.0, 0.95), Vector2(0.05, 1.0), Vector2(h - 0.05, 1.0), Vector2(h, 0.95)]
	if broken:
		rings = [Vector2(0.0, 0.95), Vector2(0.05, 1.0), Vector2(h * 0.55, 1.0), Vector2(h, 1.0)]
	var top_y: Array[float] = []
	for i in sides + 1:
		var a := TAU * float(i % sides) / sides
		var ragged := 0.0
		if broken:
			ragged = -absf(sin(a * 1.5 + rot * 3.0)) * h * 0.45 - rng.randf_range(0.0, 0.12)
		top_y.append(ragged)
	if broken:
		top_y[sides] = top_y[0]
	var grid: Array = []
	for j in rings.size():
		var ring: Array[Vector3] = []
		var ry: float = rings[j].x
		var t := ry / maxf(h, 0.001)
		var r := lerpf(r0, r1, t) * rings[j].y
		for i in sides + 1:
			var a := TAU * float(i % sides) / sides + rot
			var flute := 1.0 - 0.045 * (0.5 + 0.5 * cos(a * flutes))
			var wear := 1.0 - 0.025 * SpeciesModels.noise3(Vector3(cos(a) * 2.0, (base.y + ry) * 1.6, sin(a) * 2.0) + base)
			var yy := ry
			if broken and j == rings.size() - 1:
				yy = h + top_y[i]
			elif broken and j == rings.size() - 2:
				yy = minf(ry, h + top_y[i] - 0.05)
			ring.append(base + Vector3(cos(a) * r * flute * wear, yy, sin(a) * r * flute * wear))
		grid.append(ring)
	var center := base + Vector3(0, h * 0.5, 0)
	var circ := TAU * r0
	for j in rings.size() - 1:
		var ra: Array[Vector3] = grid[j]
		var rb: Array[Vector3] = grid[j + 1]
		for i in sides:
			var u0 := circ * float(i) / sides
			var u1 := circ * float(i + 1) / sides
			var mid := (ra[i] + ra[i + 1] + rb[i] + rb[i + 1]) * 0.25
			var out := mid - Vector3(center.x, mid.y, center.z)
			b.tri(ra[i], ra[i + 1], rb[i], col, out, Vector2(u0, -ra[i].y), Vector2(u1, -ra[i + 1].y), Vector2(u0, -rb[i].y))
			b.tri(ra[i + 1], rb[i + 1], rb[i], col, out, Vector2(u1, -ra[i + 1].y), Vector2(u1, -rb[i + 1].y), Vector2(u0, -rb[i].y))
	# 윗면: 다듬은 면은 평평하게, 깨진 면은 가운데가 조금 솟은 거친 면(갓 깨진 돌이라 조금 옅다)
	var top_ring: Array[Vector3] = grid[rings.size() - 1]
	var cap_col := col.lightened(0.06) if broken else col
	var apex := base + Vector3(0, h, 0)
	if broken:
		var s := 0.0
		for i in sides:
			s += top_ring[i].y
		apex = Vector3(base.x, s / sides + 0.04, base.z)
	for i in sides:
		b.tri(apex, top_ring[i], top_ring[i + 1], cap_col, Vector3.UP)
	# 밑면(어긋난 돌 북 사이로 보일 수 있다)
	var bot_ring: Array[Vector3] = grid[0]
	for i in sides:
		b.tri(base, bot_ring[i + 1], bot_ring[i], col.darkened(0.2), Vector3.DOWN)


## 돌 쌓기 벽(원점 = 가운데): 높이가 다른 줄, 줄마다 길이가 다른 돌, 깎인 모서리, 조금씩 들어가고 나온 돌.
## 맨 위 줄은 군데군데 무너져 비어 있고 떨어진 돌은 벽 밑에 뒹군다.
static func wall(size: Vector3, seed_value: int, col: Color = PALE) -> MeshKit.Builder:
	var b := _builder()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var h := size * 0.5
	var y := -h.y
	var course := 0
	while y < h.y - 0.05:
		var ch := rng.randf_range(0.5, 0.72)
		if h.y - (y + ch) < 0.3:
			ch = h.y - y
		var top := y + ch >= h.y - 0.001
		var x := -h.x + (rng.randf_range(0.0, 0.5) if course % 2 == 1 else 0.0)
		if x > -h.x:
			# 줄 끝을 채우는 반쪽 돌
			_stone_block(b, Vector3((-h.x + x) * 0.5, y + ch * 0.5, 0), Vector3(x + h.x, ch, size.z), col, rng)
		while x < h.x - 0.05:
			var w := rng.randf_range(0.8, 1.6)
			if h.x - (x + w) < 0.4:
				w = h.x - x
			var missing := top and rng.randf() < 0.4
			if not missing:
				var drop := rng.randf_range(0.0, 0.08) if top else 0.0
				_stone_block(b, Vector3(x + w * 0.5, y + ch * 0.5 - drop, 0), Vector3(w, ch, size.z), col, rng)
			x += w
		y += ch
		course += 1
	# 무너진 돌 두어 개
	for i in 2:
		var w := rng.randf_range(0.7, 1.2)
		var c := Vector3(rng.randf_range(-h.x, h.x) * 0.8, -h.y + 0.25, (h.z + 0.6) * (1.0 if i == 0 else -1.0))
		b.box(c, Vector3(w, 0.5, size.z * 0.8), _tint(col, rng), Basis(Vector3.UP, rng.randf_range(-0.6, 0.6))
			* Basis(Vector3.FORWARD, rng.randf_range(-0.2, 0.2)), Color(0, 0, 0, 0), 0.06)
	return b


static func _stone_block(b: MeshKit.Builder, c: Vector3, s: Vector3, col: Color, rng: RandomNumberGenerator) -> void:
	var inset := rng.randf_range(-0.03, 0.03)
	var gap := 0.025
	b.box(c + Vector3(0, 0, inset), Vector3(maxf(s.x - gap, 0.1), maxf(s.y - gap, 0.1), s.z + rng.randf_range(-0.04, 0.0)),
		_tint(col, rng, 0.08), Basis(Vector3.UP, rng.randf_range(-0.012, 0.012)), Color(0, 0, 0, 0), rng.randf_range(0.04, 0.08))


## 가로 들보(문틀 위 돌): 금이 가 세 토막으로 어긋났다.
static func lintel(size: Vector3, seed_value: int, col: Color = PALE) -> MeshKit.Builder:
	var b := _builder()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var parts := 3
	var x := -size.x * 0.5
	for i in parts:
		var w := size.x / parts
		var sag := 0.06 if i == 1 else 0.0
		b.box(Vector3(x + w * 0.5, -sag, rng.randf_range(-0.03, 0.03)), Vector3(w - 0.03, size.y, size.z), _tint(col, rng),
			Basis(Vector3.FORWARD, rng.randf_range(-0.02, 0.02)), Color(0, 0, 0, 0), 0.07)
		x += w
	# 새긴 띠(앞뒤)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(0, size.y * 0.18, side * (size.z * 0.5 + 0.01)), Vector3(size.x * 0.92, 0.12, 0.04), _tint(col.darkened(0.08), rng),
			Basis.IDENTITY, Color(0, 0, 0, 0), 0.015)
	return b


## 바닥 돌판(원점 = 가운데): 모서리가 깎이고 조금 기울어 내려앉았다.
static func slab(size: Vector3, seed_value: int, col: Color = PALE) -> MeshKit.Builder:
	var b := _builder()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tilt := Basis(Vector3.RIGHT, rng.randf_range(-0.04, 0.04)) * Basis(Vector3.FORWARD, rng.randf_range(-0.04, 0.04))
	if rng.randf() < 0.4:
		# 금 가서 둘로 쪼개진 판
		var cut := rng.randf_range(0.35, 0.65)
		var w0 := size.x * cut
		b.box(Vector3(-size.x * 0.5 + w0 * 0.5, 0, 0), Vector3(w0 - 0.03, size.y, size.z), _tint(col, rng), tilt, Color(0, 0, 0, 0), 0.05)
		b.box(Vector3(size.x * 0.5 - (size.x - w0) * 0.5, -0.03, 0), Vector3(size.x - w0 - 0.03, size.y, size.z), _tint(col, rng),
			tilt * Basis(Vector3.FORWARD, 0.03), Color(0, 0, 0, 0), 0.05)
	else:
		b.box(Vector3.ZERO, size, _tint(col, rng), tilt, Color(0, 0, 0, 0), 0.06)
	return b


## 쓰러진 거대 석상의 머리(원점 = 머리 가운데, 반지름 약 1.6m, 얼굴은 비스듬히 위를 본다): 줄무늬 머릿수건과 늘어진 두 자락,
## 떨어져 나간 코와 턱수염, 반쯤 감은 눈. 신전의 주인(스핑크스)을 넌지시 알린다.
static func statue_head(col: Color = PALE) -> Mesh:
	var b := RigBuilder.new()
	b.bone(&"root", &"", Vector3.ZERO)
	var stone := col
	var worn := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var nz := SpeciesModels.noise3(v * 1.6 + Vector3(7, 3, 1))
		var k := 0.9 + 0.12 * nz
		var cc := Color(c.r * k, c.g * k, c.b * k)
		# 위를 보는 면에는 모래가 앉았다.
		cc = cc.lerp(SAND, smoothstep(0.55, 0.95, n.y) * 0.55)
		# 아래(땅에 닿은 쪽)는 짙다.
		return Color(cc.lerp(cc.darkened(0.3), smoothstep(-0.2, -0.9, n.y) * 0.6), c.a)
	b.pattern = worn
	# 얼굴: 앞뒤로 조금 긴 타원체
	b.ellipsoid(Vector3(0, -0.1, -0.15), Vector3(1.0, 1.25, 1.1), &"root", K.STONE, stone, stone.darkened(0.1), 20)
	# 머릿수건: 정수리를 덮고 뒤로 넘어가는 두건(넓은 이마 띠와 가로 줄무늬 홈)
	var stripes := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var band := smoothstep(0.55, 0.8, absf(sin(v.y * 9.0)))
		var cc: Color = worn.call(v, n, c)
		return Color(cc.lerp(cc.darkened(0.25), band * 0.7), c.a)
	var hood: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.55, -0.75), 1.05, 0.55, &"root"),
		RigBuilder.pt(Vector3(0, 0.75, -0.2), 1.25, 0.72, &"root"),
		RigBuilder.pt(Vector3(0, 0.6, 0.45), 1.28, 0.8, &"root"),
		RigBuilder.pt(Vector3(0, 0.2, 0.95), 1.0, 0.75, &"root"),
		RigBuilder.pt(Vector3(0, -0.2, 1.2), 0.55, 0.5, &"root"),
	]
	b.loft(hood, K.STONE, stone, stone.darkened(0.12), 20, 3, Vector3.UP, true, true, stripes)
	for side: float in [-1.0, 1.0]:
		# 얼굴 옆으로 늘어진 머릿수건 자락(앞으로 넓게 벌어진 판)
		var lap: Array[RigBuilder.P] = [
			RigBuilder.pt(Vector3(side * 1.05, 0.4, -0.2), 0.22, 0.55, &"root"),
			RigBuilder.pt(Vector3(side * 1.18, -0.35, -0.3), 0.2, 0.7, &"root"),
			RigBuilder.pt(Vector3(side * 1.12, -1.05, -0.45), 0.16, 0.85, &"root"),
		]
		b.loft(lap, K.STONE, stone, stone.darkened(0.12), 10, 2, Vector3.FORWARD, true, true, stripes)
		# 눈: 반쯤 감은 아몬드꼴 눈두덩과 어두운 눈매
		var eye := Vector3(side * 0.38, 0.12, -1.12)
		b.ellipsoid(eye + Vector3(0, 0.1, 0.02), Vector3(0.26, 0.08, 0.1), &"root", K.STONE, stone.lightened(0.04))
		b.ellipsoid(eye, Vector3(0.2, 0.07, 0.06), &"root", K.STONE, stone.darkened(0.35))
		# 귀
		b.ellipsoid(Vector3(side * 1.02, -0.05, -0.05), Vector3(0.12, 0.3, 0.2), &"root", K.STONE, stone.darkened(0.05))
	# 떨어져 나간 코(밑동만 남았다)와 입술, 부러진 턱수염
	b.ellipsoid(Vector3(0, -0.15, -1.22), Vector3(0.18, 0.26, 0.14), &"root", K.STONE, stone.lightened(0.08))
	b.ellipsoid(Vector3(0, -0.62, -1.12), Vector3(0.32, 0.08, 0.1), &"root", K.STONE, stone.darkened(0.08))
	b.ellipsoid(Vector3(0, -0.76, -1.08), Vector3(0.28, 0.06, 0.09), &"root", K.STONE, stone)
	var beard: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, -1.15, -0.85), 0.2, 0.16, &"root"),
		RigBuilder.pt(Vector3(0, -1.5, -0.88), 0.17, 0.14, &"root"),
		RigBuilder.pt(Vector3(0, -1.72, -0.9), 0.15, 0.13, &"root"),
	]
	b.loft(beard, K.STONE, stone, stone.darkened(0.1), 10, 2, Vector3.FORWARD, true, true, stripes)
	# 이마의 둥근 장식(보석이 빠진 자리)
	b.ellipsoid(Vector3(0, 0.62, -1.08), Vector3(0.16, 0.16, 0.08), &"root", K.STONE, stone.darkened(0.4))
	# 비스듬히 넘어져 뒤통수가 모래에 묻혔다. DesertDecor가 놓는 기울기(0.3, 0.8, 0.5)와 합쳐지면
	# 얼굴이 남서쪽(신전으로 오는 길) 하늘을 보게 미리 돌려 둔다.
	return _transformed(b.build().mesh, Transform3D(Basis(Vector3.BACK, -0.81) * Basis(Vector3.UP, PI * 0.5), Vector3(0, -0.2, 0)))


## 메시의 정점·법선을 옮긴 새 메시(재질은 그대로)
static func _transformed(mesh: Mesh, xf: Transform3D) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for k in verts.size():
			verts[k] = xf * verts[k]
			normals[k] = (xf.basis * normals[k]).normalized()
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(i, mesh.surface_get_material(i))
	return out


# --- 관문 야영지 ---

## 줄무늬 천막(원점 = 바닥 가운데, 용마루는 Z축): 용마루 기둥과 양 끝 기둥, 가운데가 처진 천, 땅에 닿는 자락,
## 뒤는 막히고 앞자락은 양쪽으로 걷어 묶었다. 네 귀퉁이의 당김 줄과 말뚝.
static func tent(size: Vector3, stripe: Color, base_col: Color, seed_value: int) -> Array[MeshKit.Builder]:
	var cloth := MeshKit.Builder.new()
	cloth.tangents = true
	var wood := _builder()
	wood.grain = true
	wood.default_bevel = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var hw := size.x * 0.5
	var hl := size.z * 0.5
	var ridge := size.y
	var eave := 0.4
	var nu := 8
	var nv := 4
	var pole_col := Color(0.42, 0.31, 0.2)
	for side: float in [-1.0, 1.0]:
		var grid: Array = []
		for j in nv + 1:
			var v := float(j) / nv
			var row: Array[Vector3] = []
			for i in nu + 1:
				var u := float(i) / nu
				var z := lerpf(-hl, hl, u)
				var p := Vector3(side * hw * 0.92 * v, lerpf(ridge, eave, v), z)
				# 처짐: 기둥 사이 가운데가 안으로 처진다.
				var sag := 0.14 * sin(PI * u) * sin(PI * v) + 0.03 * sin(PI * u * 2.0) * v
				var nrm := Vector3(side * (ridge - eave), hw * 0.92, 0).normalized()
				row.append(p - nrm * sag)
			grid.append(row)
		# 자락: 처마에서 땅까지 조금 벌어져 내려온다.
		var skirt: Array[Vector3] = []
		for i in nu + 1:
			var u := float(i) / nu
			skirt.append(Vector3(side * hw, 0.02, lerpf(-hl, hl, u) * 1.02))
		grid.append(skirt)
		for j in grid.size() - 1:
			var ra: Array[Vector3] = grid[j]
			var rb: Array[Vector3] = grid[j + 1]
			for i in nu:
				# 줄무늬: 용마루와 나란한 띠(아래쪽 줄마다 색이 바뀐다)
				var c := stripe if (j % 2 == 1) else base_col
				c = _tint(c, rng, 0.04)
				var out := Vector3(side, 1.0, 0)
				cloth.tri(ra[i], ra[i + 1], rb[i], c, out)
				cloth.tri(ra[i + 1], rb[i + 1], rb[i], c, out)
	# 뒤 막(삼각형)과 앞 자락(걷어 묶은 두 쪽)
	var back_c := base_col.darkened(0.08)
	cloth.tri(Vector3(0, ridge, hl), Vector3(-hw * 0.92, eave, hl), Vector3(hw * 0.92, eave, hl), back_c, Vector3.BACK)
	cloth.quad(Vector3(-hw * 0.92, eave, hl), Vector3(-hw, 0.02, hl * 1.02), Vector3(hw, 0.02, hl * 1.02), Vector3(hw * 0.92, eave, hl),
		back_c, Vector3.BACK)
	for side: float in [-1.0, 1.0]:
		var top := Vector3(0, ridge, -hl)
		var tied := Vector3(side * hw * 0.62, ridge * 0.42, -hl - 0.15)
		var foot := Vector3(side * hw * 0.96, 0.02, -hl - 0.05)
		cloth.tri(top, tied, Vector3(side * hw * 0.3, ridge * 0.55, -hl - 0.25), base_col, Vector3(side, 0.3, -1.0))
		cloth.tri(Vector3(side * hw * 0.3, ridge * 0.55, -hl - 0.25), tied, foot, stripe, Vector3(side, 0.3, -1.0))
	# 안쪽 그늘(어두운 바닥 깔개)
	cloth.quad(Vector3(-hw * 0.85, 0.04, -hl * 0.95), Vector3(hw * 0.85, 0.04, -hl * 0.95), Vector3(hw * 0.85, 0.04, hl * 0.95),
		Vector3(-hw * 0.85, 0.04, hl * 0.95), Color(0.45, 0.2, 0.16), Vector3.UP)
	# 기둥: 양 끝 세운 기둥과 용마루 기둥
	for zs: float in [-1.0, 1.0]:
		wood.frustum(Vector3(0, 0, zs * (hl + 0.05)), Vector3(0, ridge + 0.25, zs * (hl + 0.05)), 0.06, 0.05, 8, pole_col)
	wood.frustum(Vector3(0, ridge + 0.02, -hl - 0.2), Vector3(0, ridge + 0.02, hl + 0.2), 0.05, 0.05, 8, pole_col)
	# 당김 줄과 말뚝
	for zs: float in [-1.0, 1.0]:
		for xs: float in [-1.0, 1.0]:
			var a := Vector3(xs * hw * 0.92, eave, zs * hl)
			var peg := Vector3(xs * (hw + 1.0), 0.0, zs * (hl + 0.7))
			wood.frustum(a, peg + Vector3(0, 0.15, 0), 0.012, 0.012, 4, Color(0.7, 0.62, 0.48), 0.0, 0.0, false)
			wood.frustum(peg - Vector3(0, 0.1, 0), peg + Vector3(0, 0.22, 0), 0.03, 0.02, 5, pole_col)
	return [cloth, wood]


## 나무 상자(원점 = 가운데): 판자 몸통에 굵은 테와 모서리 덧댐
static func crate(b: MeshKit.Builder, c: Vector3, s: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var body := Color(0.55, 0.42, 0.28)
	var frame := Color(0.4, 0.29, 0.19)
	b.box(c, s * 0.96, _tint(body, rng, 0.08), basis, Color(0, 0, 0, 0), 0.015)
	var t := 0.07
	for ax in 3:
		for sa: float in [-1.0, 1.0]:
			for sb: float in [-1.0, 1.0]:
				var p := Vector3.ZERO
				var sz := Vector3(t, t, t)
				var a1 := (ax + 1) % 3
				var a2 := (ax + 2) % 3
				p[a1] = sa * (s[a1] * 0.5 - t * 0.5)
				p[a2] = sb * (s[a2] * 0.5 - t * 0.5)
				sz[ax] = s[ax]
				b.box(c + basis * p, sz, _tint(frame, rng, 0.05), basis, Color(0, 0, 0, 0), 0.012)


## 돌로 두른 모닥불 자리(원점 = 불 가운데 땅)
static func fire_ring(b: MeshKit.Builder, rng: RandomNumberGenerator) -> void:
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf_range(-0.1, 0.1)
		var r := 0.62
		b.box(Vector3(cos(a) * r, 0.08, sin(a) * r), Vector3(0.26, 0.2, 0.2) * rng.randf_range(0.8, 1.2),
			_tint(Color(0.55, 0.45, 0.36), rng, 0.1), Basis(Vector3.UP, -a + rng.randf_range(-0.3, 0.3)), Color(0, 0, 0, 0), 0.05)
	# 그을린 재 자리
	b.disc(Vector3(0, 0.03, 0), 0.5, 12, Color(0.12, 0.1, 0.09), Vector3.UP)


## 깃발(원점 = 깃대에 매단 위쪽 모서리, +X로 펄럭인다): 바람에 물결치고 끝이 조금 처진 천, 끝단은 짙은 띠
static func flag(size: Vector2, col: Color) -> ArrayMesh:
	var b := MeshKit.Builder.new()
	var nu := 10
	var nv := 4
	var grid: Array = []
	for j in nv + 1:
		var v := float(j) / nv
		var row: Array[Vector3] = []
		for i in nu + 1:
			var u := float(i) / nu
			var x := u * size.x
			var wave := sin(u * 7.0 + v * 0.8) * 0.12 * u
			row.append(Vector3(x, -v * size.y - u * u * 0.12, wave))
		grid.append(row)
	for j in nv:
		var ra: Array[Vector3] = grid[j]
		var rb: Array[Vector3] = grid[j + 1]
		for i in nu:
			var c := col if i < nu - 1 else col.darkened(0.35)
			b.tri(ra[i], ra[i + 1], rb[i], c, Vector3.BACK)
			b.tri(ra[i + 1], rb[i + 1], rb[i], c, Vector3.BACK)
	return b.commit()


## 나무 깃대(원점 = 가운데, 높이 height): 정점 색이 있는 나무 기둥과 꼭대기 장식
static func pole(radius: float, height: float) -> ArrayMesh:
	var b := _builder()
	b.grain = true
	var col := Color(0.42, 0.31, 0.2)
	b.frustum(Vector3(0, -height * 0.5, 0), Vector3(0, height * 0.5, 0), radius, radius * 0.8, 8, col)
	b.frustum(Vector3(0, height * 0.5, 0), Vector3(0, height * 0.5 + 0.12, 0), radius * 1.4, 0.0, 8, Color(0.75, 0.6, 0.3))
	return b.commit()
