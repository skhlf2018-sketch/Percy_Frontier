class_name BugModels
extends RefCounted
## 8지역 「에#$이21^티*&!」의 몬스터 모델(SpeciesModels가 찾는다). 사장님 결정: "그림이 안 입혀진 회색 몬스터".
## 앞 지역의 모델 틀(뼈대·몸 메시·부착점)을 그대로 만든 뒤 그림(정점 색·털)을 벗기고 재질만 바꾼다 — 그래서 실루엣은
## 낯익지만 이 세상만의 모습이 된다. 종마다 고장이 다르다(보이는 것만, 행동은 BugMonster·ErrorBoss가 맡는다):
##  - 회색 늑#대: 늑대 틀(조금 크게), 회색 맨 재질
##  - T자 사람_기본자세: 사람 틀, 회색 맨 재질(T자 자세는 BugMonster가 늘 잡는다)
##  - 텍스처 없음: 떠 있는 정육면체 하나, 분홍·검정 체크무늬(그림이 없을 때 대신 칠하는 무늬), 가운데 빛나는 점
##  - 복제된 고블린 (2): 고블린 틀, 회색 맨 재질
##  - 렉 걸린 거ㅁ1: 로봇 거미 틀, 짙은 회색 쇠 재질
##  - 매머드_저화질: 매머드 틀, 면마다 평평하게 칠한(저화질) 회색
##  - 와이어프레임: 사람 틀, 거의 투명한 몸에 초록으로 빛나는 모서리 선만
##  - 오류(보스): 큰 사람 틀(1.7배)에 여러 몬스터 조각이 어긋나게 붙은 "고장 난 게임의 오류 그 자체"(_build_error_boss)
## 앞 지역과 실루엣이 닮은 종에는 "고장" 표시를 붙여 한눈에 다르게 한다(선임):
##  - 회색 늑#대: 뒤로 끌리는 반투명 잔상 두 겹(프레임이 밀린 모습)
##  - T자 사람: 발밑의 빨강·초록·파랑 축 표시와 몸을 두른 노란 점검 상자 선(만들다 만 기본 인형)
##  - 텍스처 없음: 상자 모서리의 짙은 틀
##  - 복제된 고블린 (2): 머리가 하나 더 어긋나 붙었다(복제가 덜 끝난 모습)
##  - 렉 걸린 거ㅁ1: 등에 멈춘 화면 조각(알록달록한 줄무늬 판 — 약점 자리)
##  - 매머드_저화질: 꼭짓점을 큰 칸에 맞춰 뭉갠 각진 몸 + 커다란 화소 무늬
## 판정 크기·충돌·뼈대는 그대로다(BugSpecies.PLANS). 보이는 것만 바꾼다. 빛나는 것은 깜빡이지 않는다.

const IDS: Array[StringName] = [&"grey_wolf", &"tpose_dummy", &"missing_cube", &"clone_goblin", &"lag_spider", &"lod_mammoth",
	&"wire_ghost", &"glitch_error"]

enum Look { GREY, DARK, CHECKER, FLAT, WIRE, PATCHY, NULL_BODY, GLITCH_GHOST, LOWRES, FROZEN }

## 회색 맨 재질(sRGB)
const GREY := Color(0.58, 0.58, 0.6)
const DARK := Color(0.3, 0.31, 0.33)
const MAGENTA := Color(0.95, 0.1, 0.9)
const CHECK_DARK := Color(0.05, 0.04, 0.06)
const WIRE := Color(0.35, 1.0, 0.55)
## 텍스처 없음 상자의 한 변(m)과 가운데 높이
const CUBE_SIZE := 1.4
const CUBE_Y := 1.6
## 저화질 매머드의 꼭짓점을 맞추는 칸(m)
const LOWRES_SNAP := 0.3
## 보스 몸의 짙은 바탕(그림이 안 불러와진 빈 몸)
const NULL_COL := Color(0.13, 0.13, 0.15)
## 보스의 깨진 글자 띠에 쓰는 글(일부러 깨진 글자)
const GLYPHS: Array[String] = ["오#류", "%$@!", "NULL?", "에#$이21", "로딩#실패", "?!&*", "그림_없음", "#$%^"]

static var _mats: Dictionary = {}
static var _checker: ImageTexture


static func has_model(id: StringName) -> bool:
	return IDS.has(id)


static func template(id: StringName) -> RigTemplate:
	var b: RigBuilder = null
	var look := Look.GREY
	match id:
		&"grey_wolf":
			b = SpeciesModels.wolf({"scale": 1.08})
		&"tpose_dummy":
			b = PrisonModels.guard({})
		&"missing_cube":
			b = _cube_core()
			look = Look.CHECKER
		&"clone_goblin":
			b = SpeciesModels.goblin(&"goblin_scout")
		&"lag_spider":
			b = CityModels.build(&"robot_spider")
			look = Look.DARK
		&"lod_mammoth":
			b = SikModels.build(&"woolly_mammoth")
			look = Look.FLAT
		&"wire_ghost":
			b = PrisonModels.guard({"scale": 1.08})
			look = Look.WIRE
		&"glitch_error":
			b = PrisonModels.guard({"scale": 1.7, "bulk": 1.35, "coat": true})
			look = Look.PATCHY
	if b == null:
		return null
	var t := b.build()
	# 그림을 벗긴다: 털 껍질은 없애고 몸 메시의 재질을 바꾼다.
	t.fur_mesh = null
	var src := t.mesh
	if id == &"glitch_error":
		look = Look.NULL_BODY
	elif id == &"lod_mammoth":
		src = snapped_mesh(src, LOWRES_SNAP)
		look = Look.LOWRES
	t.mesh = repaint(src, look)
	match id:
		&"missing_cube":
			_add_cube(t.mesh)
			add_lines(t.mesh, box_edges(Vector3(0, CUBE_Y, 0), Vector3.ONE * (CUBE_SIZE + 0.04)), 0, flat_color(Color(0.04, 0.03, 0.05)))
			t.custom_aabb = t.custom_aabb.merge(AABB(Vector3(-CUBE_SIZE, CUBE_Y - CUBE_SIZE, -CUBE_SIZE), Vector3.ONE * CUBE_SIZE * 2.0))
		&"grey_wolf":
			# 뒤로 끌리는 잔상 두 겹(뼈를 따라 함께 움직인다)
			ghost_copy(t.mesh, src, Transform3D(Basis(), Vector3(0, 0, 0.42)), ghost_material(0.34))
			ghost_copy(t.mesh, src, Transform3D(Basis(), Vector3(0, 0, 0.84)), ghost_material(0.16))
			t.custom_aabb = t.custom_aabb.grow(0.9)
		&"tpose_dummy":
			_add_debug_marks(t)
		&"clone_goblin":
			# 머리가 하나 더: 옆 위로 어긋나 기울어진 복제 머리(머리 뼈를 따라 움직인다)
			var heads: Array[StringName] = [&"head", &"jaw", &"ear_l", &"ear_r"]
			var hp := t.positions[t.bone_index(&"head")]
			var xf := Transform3D(Basis(), hp + Vector3(0.22, 0.2, 0.04)) * Transform3D(Basis(Vector3.BACK, -0.5), Vector3.ZERO) \
				* Transform3D(Basis(), -hp)
			graft(t.mesh, t, heads, xf, t.bone_index(&"head"), material(Look.GREY))
			t.custom_aabb = t.custom_aabb.grow(0.4)
		&"lag_spider":
			_add_frozen_frame(t)
		&"glitch_error":
			_build_error_boss(t)
	return t


## 몸 메시의 표면을 같은 모양으로 다시 만들고 재질을 바꾼다. 저화질은 면마다 평평한 법선, 와이어프레임은 모서리 선을 더한다.
static func repaint(src: ArrayMesh, look: int) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in src.get_surface_count():
		var arrays := src.surface_get_arrays(i)
		if look == Look.FLAT or look == Look.LOWRES:
			arrays = flat_shaded(arrays)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var m := look
		if look == Look.PATCHY:
			m = Look.CHECKER if i % 2 == 1 else Look.DARK
		out.surface_set_material(out.get_surface_count() - 1, material(m))
		if look == Look.WIRE:
			var lines := edge_lines(arrays)
			if not lines.is_empty():
				out.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, lines)
				out.surface_set_material(out.get_surface_count() - 1, wire_line_material())
	return out


## 재질(종류마다 하나씩 나눠 쓴다)
static func material(look: int) -> Material:
	if _mats.has(look):
		return _mats[look]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = false
	m.roughness = 0.85
	match look:
		Look.GREY:
			m.albedo_color = GREY
		Look.DARK:
			m.albedo_color = DARK
			m.roughness = 0.55
			m.metallic = 0.35
		Look.FLAT:
			m.albedo_color = GREY.darkened(0.08)
		Look.CHECKER:
			m.albedo_texture = checker_texture()
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(1.6, 1.6, 1.6)
			m.roughness = 0.6
		Look.WIRE:
			m.albedo_color = Color(WIRE.r, WIRE.g, WIRE.b, 0.12)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		Look.NULL_BODY:
			m.albedo_color = NULL_COL
			m.roughness = 0.35
			m.metallic = 0.5
			m.rim_enabled = true
			m.rim = 0.6
			m.rim_tint = 0.2
		Look.GLITCH_GHOST:
			m.albedo_color = Color(0.95, 0.2, 0.85, 0.42)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		Look.LOWRES:
			m.albedo_texture = lowres_texture()
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.55, 0.55, 0.55)
			m.roughness = 0.95
		Look.FROZEN:
			m.albedo_texture = frozen_texture()
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			m.emission_enabled = true
			m.emission_texture = frozen_texture()
			m.emission_energy_multiplier = 0.8
			m.roughness = 0.3
	_mats[look] = m
	return m


static func wire_line_material() -> Material:
	if _mats.has(&"wire_line"):
		return _mats[&"wire_line"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = WIRE
	m.emission_enabled = true
	m.emission = WIRE
	m.emission_energy_multiplier = 1.5
	_mats[&"wire_line"] = m
	return m


## 분홍·검정 체크무늬(그림이 없을 때 대신 칠하는 무늬). 빛나거나 깜빡이지 않는다.
static func checker_texture() -> ImageTexture:
	if _checker:
		return _checker
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	for y in 8:
		for x in 8:
			img.set_pixel(x, y, MAGENTA if (int(x >= 4) + int(y >= 4)) % 2 == 0 else CHECK_DARK)
	_checker = ImageTexture.create_from_image(img)
	return _checker


## 삼각형마다 꼭짓점을 따로 두고 면의 법선을 쓴다(각진 저화질 모양). 뼈·무게도 함께 펼친다.
static func flat_shaded(arrays: Array) -> Array:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if idx.is_empty():
		return arrays
	var bones_v: Variant = arrays[Mesh.ARRAY_BONES]
	var weights_v: Variant = arrays[Mesh.ARRAY_WEIGHTS]
	var colors_v: Variant = arrays[Mesh.ARRAY_COLOR]
	var stride := 0
	if bones_v != null and verts.size() > 0:
		stride = (bones_v as PackedInt32Array).size() / verts.size() if bones_v is PackedInt32Array \
			else (bones_v as PackedFloat32Array).size() / verts.size()
	var nv := PackedVector3Array()
	var nn := PackedVector3Array()
	var nc := PackedColorArray()
	var nb := PackedInt32Array()
	var nw := PackedFloat32Array()
	for t in range(0, idx.size() - 2, 3):
		var a := verts[idx[t]]
		var b := verts[idx[t + 1]]
		var c := verts[idx[t + 2]]
		var n := (b - a).cross(c - a)
		n = n.normalized() if n.length_squared() > 1e-12 else Vector3.UP
		# 정점 차례(감기 방향)는 원래 삼각형을 따른다. 법선은 원래 법선과 같은 쪽을 보게 한다.
		var orig: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if orig.size() == verts.size() and n.dot(orig[idx[t]] + orig[idx[t + 1]] + orig[idx[t + 2]]) < 0.0:
			n = -n
		for k in 3:
			var vi := idx[t + k]
			nv.append(verts[vi])
			nn.append(n)
			if colors_v is PackedColorArray:
				nc.append((colors_v as PackedColorArray)[vi])
			if stride > 0:
				for s in stride:
					if bones_v is PackedInt32Array:
						nb.append((bones_v as PackedInt32Array)[vi * stride + s])
					else:
						nb.append(int((bones_v as PackedFloat32Array)[vi * stride + s]))
					nw.append((weights_v as PackedFloat32Array)[vi * stride + s])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = nv
	out[Mesh.ARRAY_NORMAL] = nn
	if colors_v is PackedColorArray:
		out[Mesh.ARRAY_COLOR] = nc
	if stride > 0:
		out[Mesh.ARRAY_BONES] = nb
		out[Mesh.ARRAY_WEIGHTS] = nw
	return out


## 삼각형의 모서리 선(같은 모서리는 한 번만). 뼈·무게는 꼭짓점 것을 그대로 쓴다(선도 몸을 따라 움직인다).
static func edge_lines(arrays: Array) -> Array:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if arrays[Mesh.ARRAY_INDEX] == null:
		return []
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if idx.is_empty() or verts.is_empty():
		return []
	var seen := {}
	var li := PackedInt32Array()
	# 촘촘한 모서리를 다 그리면 하얗게 뭉개지므로 삼각형 셋에 하나꼴로 고른다.
	for t in range(0, idx.size() - 2, 9):
		for k in 3:
			var a := idx[t + k]
			var b := idx[t + (k + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if seen.has(key):
				continue
			seen[key] = true
			li.append(a)
			li.append(b)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
	out[Mesh.ARRAY_BONES] = arrays[Mesh.ARRAY_BONES]
	out[Mesh.ARRAY_WEIGHTS] = arrays[Mesh.ARRAY_WEIGHTS]
	out[Mesh.ARRAY_INDEX] = li
	return out


## 텍스처 없음: 뼈 하나와 가운데 빛나는 점(작은 공). 상자는 _add_cube가 붙인다.
static func _cube_core() -> RigBuilder:
	var b := RigBuilder.new()
	b.fur = 0.0
	b.bone(&"root", &"", Vector3(0, CUBE_Y, 0))
	b.ellipsoid(Vector3(0, CUBE_Y, -CUBE_SIZE * 0.5 - 0.04), Vector3(0.16, 0.16, 0.08), &"root", CreatureMaterials.Kind.SKIN,
		Color(1.0, 0.95, 1.0))
	# 부착점은 뼈에 대한 자리다(뼈 root가 상자 가운데에 있다).
	b.socket(&"head", &"root", Transform3D.IDENTITY)
	b.socket(&"core", &"root", Transform3D(Basis(), Vector3(0, 0, -CUBE_SIZE * 0.5)))
	return b


## 체크무늬 상자 표면(뼈 0번에 붙인다)
static func _add_cube(mesh: ArrayMesh) -> void:
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * CUBE_SIZE
	var arr := bm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in verts.size():
		verts[i] += Vector3(0, CUBE_Y, 0)
		bones.append_array([0, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material(Look.CHECKER))


# --- 고장 표시에 쓰는 재질·무늬(선임) ---

## 잔상·복제 겹(반투명 회색). 세기(알파)마다 하나씩 나눠 쓴다.
static func ghost_material(alpha: float) -> Material:
	var key := "ghost_%.2f" % alpha
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.74, 0.78, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m


## 단색 선·면(점검 상자 선, 축 표시). 빛을 받지 않아 어디서나 같은 색으로 또렷하다.
static func flat_color(col: Color) -> Material:
	var key := "flat_" + col.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	_mats[key] = m
	return m


## 보스 몸 둘레의 깨진 조각(진짜 체력): 체크무늬에 은은한 분홍 빛(깜빡이지 않는다)
static func shard_material() -> Material:
	if _mats.has(&"shard"):
		return _mats[&"shard"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = checker_texture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.emission_enabled = true
	m.emission = MAGENTA
	m.emission_energy_multiplier = 0.7
	m.roughness = 0.4
	_mats[&"shard"] = m
	return m


## 잃은 조각 자리: 희미한 회색 반투명 틀
static func slot_material() -> Material:
	if _mats.has(&"slot"):
		return _mats[&"slot"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.78, 0.78, 0.84, 0.25)
	_mats[&"slot"] = m
	return m


static var _warp_tex: ImageTexture
static var _lowres: ImageTexture
static var _frozen: ImageTexture


## 좌표 오류 자리 표시(회색 네모): 가장자리는 짙은 테, 안쪽은 1m 격자
static func warp_mark_texture() -> ImageTexture:
	if _warp_tex:
		return _warp_tex
	var n := 70
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var edge := mini(mini(x, n - 1 - x), mini(y, n - 1 - y))
			var a := 0.35
			if edge < 3:
				a = 1.0
			elif x % 10 == 0 or y % 10 == 0:
				a = 0.6
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	_warp_tex = ImageTexture.create_from_image(img)
	return _warp_tex


## 저화질 무늬: 커다란 화소 몇 개(회색 몇 단계)
static func lowres_texture() -> ImageTexture:
	if _lowres:
		return _lowres
	var img := Image.create(6, 6, false, Image.FORMAT_RGB8)
	var shades: Array[float] = [0.36, 0.44, 0.31, 0.5, 0.4, 0.27]
	for y in 6:
		for x in 6:
			var v := shades[(x * 7 + y * 3 + x * y) % shades.size()]
			img.set_pixel(x, y, Color(v, v, v * 1.04))
	_lowres = ImageTexture.create_from_image(img)
	return _lowres


## 멈춘 화면 조각: 알록달록한 줄무늬와 어긋난 칸(정지 화면, 움직이지 않는다)
static func frozen_texture() -> ImageTexture:
	if _frozen:
		return _frozen
	var cols: Array[Color] = [Color(0.95, 0.95, 0.95), Color(0.95, 0.9, 0.1), Color(0.1, 0.9, 0.95), Color(0.15, 0.9, 0.2),
		Color(0.95, 0.15, 0.9), Color(0.95, 0.15, 0.15), Color(0.15, 0.2, 0.95)]
	var img := Image.create(14, 8, false, Image.FORMAT_RGB8)
	for y in 8:
		for x in 14:
			var band := int(x / 2.0)
			if y >= 5:
				band = band * 3 + 2
			elif y == 4 and x > 6:
				band += 4
			img.set_pixel(x, y, cols[band % cols.size()])
	_frozen = ImageTexture.create_from_image(img)
	return _frozen


## 몸 둘레를 도는 깨진 글자 띠(보스): 글자판 여러 장을 둥글게 세워 둔다. 돌리는 것은 ErrorBoss가 한다.
static func glyph_band(radius: float, height: float) -> Node3D:
	var root := Node3D.new()
	root.name = "GlyphBand"
	var n := GLYPHS.size()
	for i in n:
		var l := Label3D.new()
		l.text = GLYPHS[i]
		l.font_size = 56
		l.pixel_size = 0.0075
		l.outline_size = 10
		l.outline_modulate = Color(0.02, 0.0, 0.03, 0.9)
		l.modulate = MAGENTA.lerp(Color(0.85, 0.85, 0.9), 0.4 if i % 2 == 0 else 0.0)
		l.double_sided = true
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * float(i) / float(n)
		var lift: Array[float] = [0.0, 0.2, -0.14]
		var y := height + lift[i % 3]
		l.position = Vector3(sin(a) * radius, y, cos(a) * radius)
		l.rotation = Vector3(0, a, 0.08 * float(i % 3 - 1))
		root.add_child(l)
	return root


# --- 고장 표시를 붙이는 도구(선임) ---

## 꼭짓점을 grid 칸에 맞춰 뭉갠다(저화질): 같은 모양을 큰 칸으로 다시 찍은 것처럼 각지게 된다. 뼈·무게는 그대로.
static func snapped_mesh(src: ArrayMesh, grid: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in src.get_surface_count():
		var arrays := src.surface_get_arrays(i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for k in verts.size():
			verts[k] = verts[k].snapped(Vector3.ONE * grid)
		arrays[Mesh.ARRAY_VERTEX] = verts
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(i, src.surface_get_material(i))
	return out


## 꼭짓점의 가장 무거운 뼈
static func _dominant(bones: PackedInt32Array, weights: PackedFloat32Array, v: int, stride: int) -> int:
	var best := -1
	var bw := -1.0
	for s in stride:
		var w := weights[v * stride + s]
		if w > bw:
			bw = w
			best = bones[v * stride + s]
	return best


## src 틀의 몸에서 bone_names 뼈에 주로 붙은 삼각형만 떼어 xf(틀 공간)로 옮겨 mesh에 붙인다.
## push만큼 법선 쪽으로 부풀린다(같은 자리에 겹칠 때 면이 서로 다투지 않게). keep_skin이면 뼈·무게를 그대로 쓰고, 아니면 모두 target 뼈 하나에 붙인다(그 뼈를 따라 움직인다). 붙인 삼각형 수를 돌려준다.
static func graft(mesh: ArrayMesh, src: RigTemplate, bone_names: Array[StringName], xf: Transform3D, target: int, mat: Material,
		keep_skin: bool = false, push: float = 0.0) -> int:
	var wanted := {}
	for n in bone_names:
		var bi := src.bone_index(n)
		if bi >= 0:
			wanted[bi] = true
	var nv := PackedVector3Array()
	var nn := PackedVector3Array()
	var nb := PackedInt32Array()
	var nw := PackedFloat32Array()
	var ni := PackedInt32Array()
	var tris := 0
	for si in src.mesh.get_surface_count():
		var arrays := src.mesh.surface_get_arrays(si)
		if arrays[Mesh.ARRAY_INDEX] == null or arrays[Mesh.ARRAY_BONES] == null:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if verts.is_empty():
			continue
		var stride := bones.size() / verts.size()
		var remap := {}
		for t in range(0, idx.size() - 2, 3):
			var ok := true
			for k in 3:
				if not wanted.has(_dominant(bones, weights, idx[t + k], stride)):
					ok = false
					break
			if not ok:
				continue
			tris += 1
			for k in 3:
				var vi := idx[t + k]
				if not remap.has(vi):
					remap[vi] = nv.size()
					nv.append(xf * (verts[vi] + norms[vi] * push))
					nn.append((xf.basis * norms[vi]).normalized())
					for s in 4:
						if keep_skin:
							nb.append(bones[vi * stride + s] if s < stride else 0)
							nw.append(weights[vi * stride + s] if s < stride else 0.0)
						else:
							nb.append(target if s == 0 else 0)
							nw.append(1.0 if s == 0 else 0.0)
				ni.append(int(remap[vi]))
	if tris == 0:
		return 0
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = nv
	out[Mesh.ARRAY_NORMAL] = nn
	out[Mesh.ARRAY_BONES] = nb
	out[Mesh.ARRAY_WEIGHTS] = nw
	out[Mesh.ARRAY_INDEX] = ni
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return tris


## 몸을 한 겹 더(잔상·복제·찢어진 띠): src의 삼각형을 xf로 옮기고 뼈·무게는 그대로(몸을 따라 함께 움직인다).
## band(높이 y 범위)를 주면 그 안의 삼각형만 쓴다.
static func ghost_copy(mesh: ArrayMesh, src: ArrayMesh, xf: Transform3D, mat: Material, band := Vector2(-INF, INF)) -> void:
	for si in src.get_surface_count():
		var arrays := src.surface_get_arrays(si)
		if arrays[Mesh.ARRAY_INDEX] == null:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for t in range(0, idx.size() - 2, 3):
			var y := (verts[idx[t]].y + verts[idx[t + 1]].y + verts[idx[t + 2]].y) / 3.0
			if y >= band.x and y <= band.y:
				keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
		if keep.is_empty():
			continue
		var nv := PackedVector3Array()
		nv.resize(verts.size())
		var nn := PackedVector3Array()
		nn.resize(verts.size())
		for k in verts.size():
			nv[k] = xf * verts[k]
			nn[k] = (xf.basis * norms[k]).normalized() if k < norms.size() else Vector3.UP
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = nv
		out[Mesh.ARRAY_NORMAL] = nn
		out[Mesh.ARRAY_BONES] = arrays[Mesh.ARRAY_BONES]
		out[Mesh.ARRAY_WEIGHTS] = arrays[Mesh.ARRAY_WEIGHTS]
		out[Mesh.ARRAY_INDEX] = keep
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


## 뼈 하나에 붙는 상자(면) 하나
static func add_box(mesh: ArrayMesh, size: Vector3, xf: Transform3D, bone: int, mat: Material) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	var arr := bm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in verts.size():
		verts[i] = xf * verts[i]
		norms[i] = (xf.basis * norms[i]).normalized()
		bones.append_array([bone, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TANGENT] = null
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


## 뼈 하나에 붙는 선 묶음(점 두 개가 선 하나)
static func add_lines(mesh: ArrayMesh, points: PackedVector3Array, bone: int, mat: Material) -> void:
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var norms := PackedVector3Array()
	for i in points.size():
		bones.append_array([bone, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])
		norms.append(Vector3.UP)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_BONES] = bones
	out[Mesh.ARRAY_WEIGHTS] = weights
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, out)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


## 상자의 열두 모서리(선)
static func box_edges(center: Vector3, size: Vector3) -> PackedVector3Array:
	var h := size * 0.5
	var c: Array[Vector3] = []
	for i in 8:
		c.append(center + Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	var out := PackedVector3Array()
	var pairs: Array[Vector2i] = [Vector2i(0, 1), Vector2i(2, 3), Vector2i(4, 5), Vector2i(6, 7), Vector2i(0, 2), Vector2i(1, 3),
		Vector2i(4, 6), Vector2i(5, 7), Vector2i(0, 4), Vector2i(1, 5), Vector2i(2, 6), Vector2i(3, 7)]
	for pr in pairs:
		out.append(c[pr.x])
		out.append(c[pr.y])
	return out


## T자 사람: 발밑의 축 표시(빨강 옆·초록 위·파랑 앞뒤)와 몸을 두른 노란 점검 상자 선
static func _add_debug_marks(t: RigTemplate) -> void:
	var root := t.bone_index(&"root")
	var o := Vector3(0, 0.03, 0)
	add_box(t.mesh, Vector3(0.75, 0.06, 0.06), Transform3D(Basis(), o + Vector3(0.375, 0, 0)), root, flat_color(Color(0.95, 0.2, 0.2)))
	add_box(t.mesh, Vector3(0.06, 0.75, 0.06), Transform3D(Basis(), o + Vector3(0, 0.375, 0)), root, flat_color(Color(0.25, 0.9, 0.3)))
	add_box(t.mesh, Vector3(0.06, 0.06, 0.75), Transform3D(Basis(), o + Vector3(0, 0, 0.375)), root, flat_color(Color(0.25, 0.45, 1.0)))
	add_box(t.mesh, Vector3(0.13, 0.13, 0.13), Transform3D(Basis(), o), root, flat_color(Color(0.95, 0.95, 0.95)))
	add_lines(t.mesh, box_edges(Vector3(0, 0.95, 0), Vector3(1.95, 1.95, 0.55)), root, flat_color(Color(1.0, 0.85, 0.2)))


## 렉 걸린 거미: 등(약점 자리)에 멈춘 화면 조각
static func _add_frozen_frame(t: RigTemplate) -> void:
	var sock: Array = t.sockets.get(&"battery", [])
	if sock.is_empty():
		return
	var bone := t.bone_index(sock[0])
	var xf: Transform3D = sock[1]
	var at := t.positions[bone] + xf.origin + Vector3(0, 0.1, 0)
	add_box(t.mesh, Vector3(0.62, 0.03, 0.42), Transform3D(Basis(Vector3.RIGHT, -0.35), at + Vector3(0, 0.04, 0)), bone, material(Look.FROZEN))
	add_lines(t.mesh, box_edges(at + Vector3(0, 0.04, 0), Vector3(0.66, 0.08, 0.46)), bone, flat_color(Color(0.05, 0.05, 0.06)))


## 보스 「오류」: 짙은 빈 몸에 여러 몬스터 조각이 어긋나게 붙고(늑대 머리·거미 다리), 머리는 비뚤어진 체크무늬 상자,
## 가슴 한 띠와 다리 한 띠가 옆으로 밀려 한 겹 더 그려진다(화면이 찢어진 듯). 판정·충돌은 BugSpecies.PLANS 그대로.
static func _build_error_boss(t: RigTemplate) -> void:
	var src := t.mesh.duplicate() as ArrayMesh
	var chest := t.bone_index(&"chest")
	var head := t.bone_index(&"head")
	var arm_r := t.bone_index(&"arm_upper_r")
	var hp := t.positions[head]
	# 머리: 비뚤어진 체크무늬 상자(원래 얼굴을 덮는다)와 어긋난 분홍 모서리 선
	add_box(t.mesh, Vector3(0.8, 0.76, 0.8), Transform3D(Basis.from_euler(Vector3(0.18, 0.35, 0.12)), hp + Vector3(0.1, 0.08, 0.02)),
		head, material(Look.CHECKER))
	add_lines(t.mesh, box_edges(hp + Vector3(-0.14, 0.14, 0.0), Vector3(0.92, 0.88, 0.92)), head, flat_color(MAGENTA))
	# 왼쪽 어깨: 회색 늑대 머리(크게, 바깥쪽을 본다)
	var wolf := SpeciesModels.wolf({"scale": 1.0}).build()
	var wh := wolf.positions[wolf.bone_index(&"head")]
	var at_l := t.positions[t.bone_index(&"arm_upper_l")] + Vector3(-0.1, 0.45, 0.05)
	var wxf := Transform3D(Basis.from_euler(Vector3(-0.15, 0.95, 0.2)).scaled(Vector3.ONE * 1.9), at_l) * Transform3D(Basis(), -wh)
	var wolf_bones: Array[StringName] = [&"head", &"jaw", &"ear_l", &"ear_r"]
	graft(t.mesh, wolf, wolf_bones, wxf, chest, material(Look.GREY))
	# 등: 거꾸로 솟은 쇠 거미 다리(낫처럼 위로 굽는다)
	var spider := CityModels.build(&"robot_spider").build()
	var sc := spider.positions[spider.bone_index(&"chest")]
	var back := t.positions[chest] + Vector3(0, 0.3, 0.42)
	var sxf := Transform3D(Basis.from_euler(Vector3(-0.5, 0.0, PI)).scaled(Vector3.ONE * 3.2), back) * Transform3D(Basis(), -sc)
	var legs: Array[StringName] = []
	for i in 8:
		legs.append(StringName("leg%d_upper" % i))
		legs.append(StringName("leg%d_lower" % i))
	graft(t.mesh, spider, legs, sxf, chest, material(Look.DARK))
	# 오른팔: 빠진 그림(체크무늬)으로 덮인 팔(살짝 부풀려 겹친다)
	var arm_bones: Array[StringName] = [&"arm_upper_r", &"arm_lower_r", &"hand_r"]
	graft(t.mesh, t, arm_bones, Transform3D.IDENTITY, arm_r, material(Look.CHECKER), true, 0.03)
	# 찢어진 띠: 가슴 한 띠는 오른쪽으로, 다리 한 띠는 왼쪽으로 밀려 한 겹 더 그려진다
	var s := t.positions[chest].y / 1.38
	ghost_copy(t.mesh, src, Transform3D(Basis(), Vector3(0.34, 0.0, 0.05)), material(Look.GLITCH_GHOST), Vector2(1.18 * s, 1.42 * s))
	ghost_copy(t.mesh, src, Transform3D(Basis(), Vector3(-0.26, 0.0, 0.0)), ghost_material(0.5), Vector2(0.35 * s, 0.55 * s))
	t.custom_aabb = t.custom_aabb.grow(1.6)
