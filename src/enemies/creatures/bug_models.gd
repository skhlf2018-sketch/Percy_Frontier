class_name BugModels
extends RefCounted
## 8지역 「버그 세상」(이름은 임시)의 몬스터 모델(SpeciesModels가 찾는다). 사장님 결정: "그림이 안 입혀진 회색 몬스터".
## 앞 지역의 모델 틀(뼈대·몸 메시·부착점)을 그대로 만든 뒤 그림(정점 색·털)을 벗기고 재질만 바꾼다 — 그래서 실루엣은
## 낯익지만 이 세상만의 모습이 된다. 종마다 고장이 다르다(보이는 것만, 행동은 BugMonster·ErrorBoss가 맡는다):
##  - 회색 늑#대: 늑대 틀(조금 크게), 회색 맨 재질
##  - T자 사람_기본자세: 사람 틀, 회색 맨 재질(T자 자세는 BugMonster가 늘 잡는다)
##  - 텍스처 없음: 떠 있는 정육면체 하나, 분홍·검정 체크무늬(그림이 없을 때 대신 칠하는 무늬), 가운데 빛나는 점
##  - 복제된 고블린 (2): 고블린 틀, 회색 맨 재질
##  - 렉 걸린 거ㅁ1: 로봇 거미 틀, 짙은 회색 쇠 재질
##  - 매머드_저화질: 매머드 틀, 면마다 평평하게 칠한(저화질) 회색
##  - 와이어프레임: 사람 틀, 거의 투명한 몸에 초록으로 빛나는 모서리 선만
##  - 오류(보스): 큰 사람 틀(1.7배), 짙은 회색과 체크무늬가 조각조각 섞인 몸(몸 둘레의 깨진 조각은 ErrorBoss가 단다)
## 보기 좋게 다듬는 일(얼굴·결·잔상 효과)은 선임이 한다. 여기는 단순하지만 서로 구분되는 모양까지다.

const IDS: Array[StringName] = [&"grey_wolf", &"tpose_dummy", &"missing_cube", &"clone_goblin", &"lag_spider", &"lod_mammoth",
	&"wire_ghost", &"glitch_error"]

enum Look { GREY, DARK, CHECKER, FLAT, WIRE, PATCHY }

## 회색 맨 재질(sRGB)
const GREY := Color(0.58, 0.58, 0.6)
const DARK := Color(0.3, 0.31, 0.33)
const MAGENTA := Color(0.95, 0.1, 0.9)
const CHECK_DARK := Color(0.05, 0.04, 0.06)
const WIRE := Color(0.35, 1.0, 0.55)
## 텍스처 없음 상자의 한 변(m)과 가운데 높이
const CUBE_SIZE := 1.4
const CUBE_Y := 1.6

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
	t.mesh = repaint(t.mesh, look)
	if id == &"missing_cube":
		_add_cube(t.mesh)
		t.custom_aabb = t.custom_aabb.merge(AABB(Vector3(-CUBE_SIZE, CUBE_Y - CUBE_SIZE, -CUBE_SIZE), Vector3.ONE * CUBE_SIZE * 2.0))
	return t


## 몸 메시의 표면을 같은 모양으로 다시 만들고 재질을 바꾼다. 저화질은 면마다 평평한 법선, 와이어프레임은 모서리 선을 더한다.
static func repaint(src: ArrayMesh, look: int) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in src.get_surface_count():
		var arrays := src.surface_get_arrays(i)
		if look == Look.FLAT:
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
