class_name MeshKit
extends RefCounted
## 절차적 모델 도구: 풀, 들꽃, 건물·랜드마크 부품(면마다 법선을 따로 둔 각진 면).
## 나무·덤불은 TreeKit, 바위는 RockKit이 만든다.
## 정점 색의 알파는 바람에 흔들리는 정도(0 = 고정, 1 = 잎 끝)다.

const FOLIAGE_SHADER := preload("res://assets/shaders/foliage.gdshader")
const GRASS_SHADER := preload("res://assets/shaders/grass.gdshader")
const COVER_SHADER := preload("res://assets/shaders/ground_cover.gdshader")

static var _foliage_material: ShaderMaterial
static var _grass_material: ShaderMaterial
static var _cover_material: ShaderMaterial
static var _solid_material: StandardMaterial3D


## 정적 캐시를 비운다(종료할 때 렌더링 서버가 내려가기 전에 자원을 놓는다).
static func clear_cache() -> void:
	StructureKit.clear_cache()
	RockKit.clear_cache()
	HumanoidModel.clear_cache()
	# 세디아(사막)의 결 텍스처·구조물 재질·선인장 얼굴 재질
	DesertTextures.clear_cache()
	DesertProps.clear_cache()
	CactusFace.clear_cache()
	# 식시티(6지역)의 구조물·풍경 메시
	SikKit.clear_cache()
	SikDecor.clear_cache()
	_foliage_material = null
	_grass_material = null
	_cover_material = null
	_solid_material = null
	_grime = null


static func foliage_material() -> ShaderMaterial:
	if _foliage_material == null:
		_foliage_material = ShaderMaterial.new()
		_foliage_material.shader = FOLIAGE_SHADER
	return _foliage_material


static func grass_material() -> ShaderMaterial:
	if _grass_material == null:
		_grass_material = ShaderMaterial.new()
		_grass_material.shader = GRASS_SHADER
	return _grass_material


## 땅을 덮는 키 작은 식물(고사리·넓은 잎 풀·들꽃)
static func cover_material() -> ShaderMaterial:
	if _cover_material == null:
		_cover_material = ShaderMaterial.new()
		_cover_material.shader = COVER_SHADER
	return _cover_material


## 흔들리지 않는 물체(건물, 다리, 잔해)용 정점 색 재질. 세계 좌표 삼면 투영으로 풍화된 결(법선)과
## 얼룩(곱하는 세부 색)을 입혀 평평한 면도 낡고 거친 표면으로 보이게 한다.
static func solid_material() -> StandardMaterial3D:
	if _solid_material == null:
		_solid_material = StandardMaterial3D.new()
		_solid_material.vertex_color_use_as_albedo = true
		_solid_material.vertex_color_is_srgb = true
		_solid_material.roughness = 0.86
		_solid_material.normal_enabled = true
		_solid_material.normal_texture = CreatureMaterials.normal_texture(&"rust")
		_solid_material.normal_scale = 0.7
		_solid_material.uv1_triplanar = true
		_solid_material.uv1_world_triplanar = true
		_solid_material.uv1_scale = Vector3(0.7, 0.7, 0.7)
		_solid_material.detail_enabled = true
		_solid_material.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		_solid_material.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
		_solid_material.detail_albedo = _grime_texture()
		_solid_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _solid_material


static var _grime: ImageTexture


## 얼룩: 0.7~1.0 사이의 옅은 명암 잡음(곱해서 때와 물때를 낸다)
static func _grime_texture() -> ImageTexture:
	if _grime:
		return _grime
	var n := FastNoiseLite.new()
	n.seed = 881
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = 0.02
	n.fractal_octaves = 5
	var img := n.get_seamless_image(256, 256, false, false, 0.1, true)
	img.convert(Image.FORMAT_RGB8)
	var data := img.get_data()
	for i in data.size():
		data[i] = int(lerpf(0.68, 1.0, float(data[i]) / 255.0) * 255.0)
	img = Image.create_from_data(256, 256, false, Image.FORMAT_RGB8, data)
	img.generate_mipmaps()
	_grime = ImageTexture.create_from_image(img)
	return _grime


# --- 기본 도형 조립 ---

class Builder:
	var st := SurfaceTool.new()
	## 결 텍스처를 입힐 구조물 메시: 접선을 만든다(법선 지도용).
	var tangents: bool = false
	## 상자 UV의 V를 가장 긴 축(나뭇결)으로 둘지, 세로 축(돌·회벽·지붕)으로 둘지
	var grain: bool = true
	## box()에 bevel을 주지 않았을 때 깎을 모서리 폭(미터)
	var default_bevel: float = 0.0

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	## 삼각형 하나. outward 쪽에서 보이도록 방향을 자동으로 맞춘다.
	## UV(미터 단위)를 주지 않으면 면 방향에 맞춘 상자 투영으로 정한다(벽은 가로 U, 세로 V).
	func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, outward: Vector3,
			ua := Vector2.INF, ub := Vector2.INF, uc := Vector2.INF) -> void:
		var n := (c - a).cross(b - a)
		if n.dot(outward) < 0.0:
			var t := b
			b = c
			c = t
			var tu := ub
			ub = uc
			uc = tu
			n = -n
		n = n.normalized()
		if ua.x == INF:
			ua = box_uv(a, n)
			ub = box_uv(b, n)
			uc = box_uv(c, n)
		for v: Array in [[a, ua], [b, ub], [c, uc]]:
			st.set_normal(n)
			st.set_color(col)
			st.set_uv(v[1])
			st.add_vertex(v[0])

	## 상자 투영 UV: 가장 가까운 축 평면에 비춘다. V는 아래로 늘어난다(텍스처 위쪽이 위).
	static func box_uv(p: Vector3, n: Vector3) -> Vector2:
		var an := n.abs()
		if an.y >= an.x and an.y >= an.z:
			return Vector2(p.x, p.z)
		if an.x >= an.z:
			return Vector2(p.z, -p.y)
		return Vector2(p.x, -p.y)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, outward: Vector3) -> void:
		tri(a, b, c, col, outward)
		tri(a, c, d, col, outward)

	## UV를 정해 준 사각형(지붕 너와 줄처럼 방향이 중요한 면)
	func quad_uv(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2,
			col: Color, outward: Vector3) -> void:
		tri(a, b, c, col, outward, ua, ub, uc)
		tri(a, c, d, col, outward, ua, uc, ud)

	## 축이 세로인 각기둥(원뿔대). 아래 반지름 r0, 위 반지름 r1.
	## UV: U는 둘레(미터), V는 축을 따라(나뭇결이 기둥을 따라 흐른다).
	func frustum(base: Vector3, top: Vector3, r0: float, r1: float, sides: int, col: Color,
			sway0: float = 0.0, sway1: float = 0.0, cap_top: bool = true, jitter: float = 0.0,
			rng: RandomNumberGenerator = null) -> void:
		var axis := (top - base).normalized()
		var side := axis.cross(Vector3.FORWARD if absf(axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		var fwd := axis.cross(side).normalized()
		var ring0: Array[Vector3] = []
		var ring1: Array[Vector3] = []
		for i in sides:
			var a := TAU * float(i) / float(sides)
			var dir := side * cos(a) + fwd * sin(a)
			var j0 := 1.0 + (rng.randf_range(-jitter, jitter) if rng else 0.0)
			var j1 := 1.0 + (rng.randf_range(-jitter, jitter) if rng else 0.0)
			ring0.append(base + dir * r0 * j0)
			ring1.append(top + dir * r1 * j1)
		var c0 := Color(col, sway0)
		var c1 := Color(col, sway1)
		var circ := TAU * (r0 + r1) * 0.5
		var length := base.distance_to(top)
		var u0 := fmod(base.x * 0.731 + base.z * 0.519, 3.0)
		var v0 := fmod(base.y * 0.37 + base.x * 0.21, 5.0)
		for i in sides:
			var k := (i + 1) % sides
			var mid := (base + top) * 0.5
			var face_center := (ring0[i] + ring0[k] + ring1[i] + ring1[k]) * 0.25
			var shade := 0.9 + 0.2 * float(i % 2)
			var ua := u0 + circ * float(i) / float(sides)
			var ub := u0 + circ * float(i + 1) / float(sides)
			tri(ring0[i], ring0[k], ring1[i], Color(c0.r * shade, c0.g * shade, c0.b * shade, sway0), face_center - mid,
				Vector2(ua, v0), Vector2(ub, v0), Vector2(ua, v0 - length))
			if r1 > 0.001:
				tri(ring0[k], ring1[k], ring1[i], Color(c1.r * shade, c1.g * shade, c1.b * shade, sway1), face_center - mid,
					Vector2(ub, v0), Vector2(ub, v0 - length), Vector2(ua, v0 - length))
		if cap_top and r1 > 0.001:
			for i in sides:
				tri(top, ring1[i], ring1[(i + 1) % sides], c1, axis)

	## 원판(normal 쪽에서 보인다)
	func disc(center: Vector3, radius: float, sides: int, col: Color, normal: Vector3) -> void:
		var side := normal.cross(Vector3.FORWARD if absf(normal.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		var fwd := normal.cross(side).normalized()
		for i in sides:
			var a0 := TAU * float(i) / float(sides)
			var a1 := TAU * float(i + 1) / float(sides)
			tri(center, center + (side * cos(a0) + fwd * sin(a0)) * radius,
				center + (side * cos(a1) + fwd * sin(a1)) * radius, col, normal)

	## 울퉁불퉁한 공(잎 뭉치, 바위, 덤불). squash는 축별 배율.
	func blob(center: Vector3, radius: float, col: Color, sway: float, rng: RandomNumberGenerator,
			roughness: float = 0.22, squash := Vector3.ONE, flat_bottom: float = -2.0,
			col_variation: float = 0.08, bottom_dark: float = 0.25) -> void:
		var ico := MeshKit.icosphere()
		var verts: Array[Vector3] = []
		for v: Vector3 in ico.verts:
			var r := radius * (1.0 + rng.randf_range(-roughness, roughness))
			var p := v * r * squash
			if p.y < flat_bottom * radius:
				p.y = flat_bottom * radius
			verts.append(center + p)
		for f: Vector3i in ico.faces:
			var a := verts[f.x]
			var b := verts[f.y]
			var c := verts[f.z]
			var centroid := (a + b + c) / 3.0
			var height_t := clampf((centroid.y - center.y) / (radius * squash.y) * 0.5 + 0.5, 0.0, 1.0)
			var v := 1.0 + rng.randf_range(-col_variation, col_variation)
			var dark := lerpf(1.0 - bottom_dark, 1.0, height_t) * v
			tri(a, b, c, Color(col.r * dark, col.g * dark, col.b * dark, sway), centroid - center)

	## 상자(건물 벽, 판자). 면마다 색을 조금씩 달리한다.
	## bevel > 0이면 모서리를 비스듬히 깎는다(모서리가 빛을 받아 각진 상자처럼 보이지 않는다).
	## UV는 상자의 가장 긴 축을 V(나뭇결 방향)로 둔다.
	func box(center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY, top_col := Color(0, 0, 0, 0),
			bevel: float = -1.0) -> void:
		if bevel < 0.0:
			bevel = default_bevel
		var h := size * 0.5
		var r := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.6)
		var long_axis := 0
		if size.y >= size.x and size.y >= size.z:
			long_axis = 1
		elif size.z >= size.x and size.z >= size.y:
			long_axis = 2
		var off := Vector2(fmod(absf(center.x * 1.37 + center.z * 0.71), 7.0), fmod(absf(center.y * 1.13 + center.x * 0.37), 5.0))
		var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
		var uv_of := func(p: Vector3, a: int) -> Vector2:
			# 면의 축 a를 뺀 두 축 중 하나를 V로: 나뭇결이면 긴 축, 아니면 세로 축(돌 줄눈·너와 줄이 눕는다)
			var b := (a + 1) % 3
			var c := (a + 2) % 3
			var vax := c
			if grain:
				if b == long_axis or (c != long_axis and h[b] > h[c]):
					vax = b
			elif b == 1:
				vax = b
			var uax := b if vax == c else c
			return Vector2(p[uax], -p[vax]) + off
		for a in 3:
			for sgn: float in [-1.0, 1.0]:
				var b := (a + 1) % 3
				var c := (a + 2) % 3
				var pts: Array[Vector3] = []
				for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var p := axes[a] * sgn * h[a] + axes[b] * q.x * (h[b] - r) + axes[c] * q.y * (h[c] - r)
					pts.append(p)
				var n_local := axes[a] * sgn
				var cc := col
				if a == 1 and sgn > 0.0 and top_col.a > 0.0:
					cc = top_col
				var shade := 1.0 - 0.06 * absf(n_local.x) - 0.12 * maxf(-n_local.y, 0.0)
				var fc := Color(cc.r * shade, cc.g * shade, cc.b * shade, 0.0)
				var u: Array[Vector2] = []
				for p in pts:
					u.append(uv_of.call(p, a))
				var n := basis * n_local
				var wp: Array[Vector3] = []
				for p in pts:
					wp.append(center + basis * p)
				quad_uv(wp[0], wp[1], wp[2], wp[3], u[0], u[1], u[2], u[3], fc, n)
		if r <= 0.0:
			return
		# 모서리 띠(12개)와 꼭짓점 삼각형(8개)
		var ec := Color(col.r * 0.97, col.g * 0.97, col.b * 0.97, 0.0)
		for a in 3:
			var b := (a + 1) % 3
			var c := (a + 2) % 3
			for sa: float in [-1.0, 1.0]:
				for sb: float in [-1.0, 1.0]:
					var e0 := -(h[c] - r)
					var e1 := h[c] - r
					var p0 := axes[a] * sa * h[a] + axes[b] * sb * (h[b] - r) + axes[c] * e0
					var p1 := axes[a] * sa * h[a] + axes[b] * sb * (h[b] - r) + axes[c] * e1
					var p2 := axes[a] * sa * (h[a] - r) + axes[b] * sb * h[b] + axes[c] * e1
					var p3 := axes[a] * sa * (h[a] - r) + axes[b] * sb * h[b] + axes[c] * e0
					var nl := (axes[a] * sa + axes[b] * sb).normalized()
					var fa := a if absf(h[a]) <= absf(h[b]) else b
					quad_uv(center + basis * p0, center + basis * p1, center + basis * p2, center + basis * p3,
						uv_of.call(p0, fa), uv_of.call(p1, fa), uv_of.call(p2, fa), uv_of.call(p3, fa), ec, basis * nl)
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var q0 := Vector3(sx * h.x, sy * (h.y - r), sz * (h.z - r))
					var q1 := Vector3(sx * (h.x - r), sy * h.y, sz * (h.z - r))
					var q2 := Vector3(sx * (h.x - r), sy * (h.y - r), sz * h.z)
					tri(center + basis * q0, center + basis * q1, center + basis * q2, ec, basis * Vector3(sx, sy, sz),
						uv_of.call(q0, 0), uv_of.call(q1, 0), uv_of.call(q2, 0))

	func commit() -> ArrayMesh:
		if tangents:
			st.generate_tangents()
		st.index()
		return st.commit()


class Icosphere:
	var verts: Array[Vector3] = []
	var faces: Array[Vector3i] = []


static var _ico: Icosphere


## 한 번 나눈 정이십면체(정점 42개, 면 80개)
static func icosphere() -> Icosphere:
	if _ico:
		return _ico
	var t := (1.0 + sqrt(5.0)) / 2.0
	var base_verts: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	var base_faces: Array[Vector3i] = [
		Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
		Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
		Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
		Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1),
	]
	var ico := Icosphere.new()
	for v in base_verts:
		ico.verts.append(v.normalized())
	var cache := {}
	var mid := func(a: int, b: int) -> int:
		var key := Vector2i(mini(a, b), maxi(a, b))
		if cache.has(key):
			return cache[key]
		ico.verts.append(((ico.verts[a] + ico.verts[b]) * 0.5).normalized())
		cache[key] = ico.verts.size() - 1
		return ico.verts.size() - 1
	for f in base_faces:
		var ab: int = mid.call(f.x, f.y)
		var bc: int = mid.call(f.y, f.z)
		var ca: int = mid.call(f.z, f.x)
		ico.faces.append_array([Vector3i(f.x, ab, ca), Vector3i(f.y, bc, ab), Vector3i(f.z, ca, bc), Vector3i(ab, bc, ca)])
	_ico = ico
	return ico


# --- 식생(풀·들꽃). 나무·덤불은 TreeKit, 바위는 RockKit이 만든다. ---


## 풀잎 묶음(2판). 알파 = 흔들림(밑동 0, 끝 1). 법선은 잎이 휜 방향을 따라 마디마다 다르다(셰이더가 위쪽 법선과 섞는다).
## detail 2: 가까이서 쓰는 모델(가늘고 휜 잎, 네 마디), 1: 중간(두 마디), 0: 먼 곳(잎 하나가 삼각형 하나).
## 키는 고르지 않다: 대부분은 낮고 군데군데 높이 솟은 가는 줄기가 섞인다.
## 예전처럼 bool을 넘기면 true = 2, false = 0으로 친다.
static func grass_tuft(seed_value: int, blades: int = 7, detailed: Variant = false) -> ArrayMesh:
	var detail := 0
	if detailed is bool:
		detail = 2 if detailed else 0
	elif detailed is int:
		detail = int(detailed)
	var segs: int = [1, 2, 4][clampi(detail, 0, 2)]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.32
		var base := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var facing := rng.randf() * TAU
		var side_dir := Vector3(cos(facing), 0.0, sin(facing))
		var half := rng.randf_range(0.006, 0.012) if detail == 2 else (rng.randf_range(0.009, 0.016) if detail == 1 \
			else rng.randf_range(0.013, 0.022))
		# 키: 낮은 잎이 많고, 드물게 높이 솟은 줄기
		var tall := rng.randf() < 0.12
		var h := rng.randf_range(0.38, 0.58) if tall else lerpf(0.12, 0.4, pow(rng.randf(), 1.3))
		if tall:
			half *= 0.7
		# 휘는 방향: 묶음 바깥쪽 + 아무 쪽, 휘는 정도는 키가 클수록 크다.
		var bend_dir := (Vector3(cos(a), 0.0, sin(a)) * 0.6 + Vector3(cos(facing + 1.57), 0.0, sin(facing + 1.57)) * 0.4).normalized()
		var bend := rng.randf_range(0.12, 0.55) * (1.2 if tall else 1.0)
		# 색은 풀밭 배치에서 구역 색으로 곱해지므로 여기서는 밝기와 마른 정도만 준다.
		var tint := rng.randf_range(0.8, 1.14)
		var roll := rng.randf()
		var col := Color(0.95 * tint, tint, 0.9 * tint)
		if roll < 0.12 or tall and roll < 0.4:
			col = Color(1.15 * tint, 1.02 * tint, 0.62 * tint)   # 마른 잎
		elif roll > 0.9:
			col = Color(0.78 * tint, 0.92 * tint, 0.8 * tint)    # 짙고 푸른 잎
		# 마디 점(밑동 → 끝): 휨은 높이의 제곱으로 는다.
		var pts: Array[Vector3] = []
		for k in segs + 1:
			var t := float(k) / float(segs)
			pts.append(base + Vector3(0, h * t * (1.0 - bend * 0.35 * t * t), 0) + bend_dir * h * bend * t * t)
		for k in segs:
			var t0 := float(k) / float(segs)
			var t1 := float(k + 1) / float(segs)
			var w0 := half * (1.0 - t0 * 0.85)
			var w1 := half * (1.0 - t1 * 0.85)
			var along0 := (pts[k + 1] - pts[k]).normalized()
			var n0 := side_dir.cross(along0).normalized()
			var p0a := pts[k] - side_dir * w0
			var p0b := pts[k] + side_dir * w0
			var tip := k == segs - 1
			var p1a := pts[k + 1] - side_dir * w1
			var p1b := pts[k + 1] + side_dir * w1
			var s0 := t0 * t0 * 0.6 + t0 * 0.4
			var s1 := t1 * t1 * 0.6 + t1 * 0.4
			var verts: Array = [[p0a, s0], [p0b, s0], [pts[k + 1] if tip else p1b, s1]]
			if not tip:
				verts.append_array([[p0a, s0], [p1b, s1], [p1a, s1]])
			for v: Array in verts:
				st.set_color(Color(col, v[1]))
				st.set_normal(n0)
				st.add_vertex(v[0])
	return st.commit()


## 땅을 덮는 키 작은 식물(2판): kind 0 = 고사리(깃꼴 잎이 둥글게 휘어 펼쳐진다), 1 = 넓은 잎 풀(질경이·토끼풀처럼 땅에 붙은 잎),
## 2 = 들꽃(가는 줄기 끝에 위를 보는 꽃잎). 잎 모양은 셰이더(ground_cover)가 UV로 오려 낸다(UV2.x = 모양 0 깃꼴 잎, 1 넓은 잎, 2 꽃,
## 3 오리지 않는 줄기).
## 정점 색: RGB = 밝기·바탕(구역 색이 곱해진다), A = 흔들림.
static func ground_cover(kind: int, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		0:
			var fronds := rng.randi_range(5, 7)
			for i in fronds:
				var a := TAU * float(i) / float(fronds) + rng.randf_range(-0.3, 0.3)
				var out := Vector3(cos(a), 0.0, sin(a))
				var length := rng.randf_range(0.55, 0.95)
				var rise := rng.randf_range(0.5, 0.9)
				_frond(st, Vector3.ZERO, out, length, rise, length * 0.32, 0.0, 4, Color(1.0, 1.0, 1.0) * rng.randf_range(0.85, 1.1))
		1:
			var leaves := rng.randi_range(6, 9)
			for i in leaves:
				var a := TAU * float(i) / float(leaves) + rng.randf_range(-0.3, 0.3)
				var out := Vector3(cos(a), 0.0, sin(a))
				var length := rng.randf_range(0.14, 0.26)
				_frond(st, Vector3(0, 0.01, 0), out, length, rng.randf_range(0.15, 0.5), length * 0.55, 1.0, 2,
					Color(1.0, 1.0, 1.0) * rng.randf_range(0.85, 1.12))
		_:
			var stems := rng.randi_range(4, 7)
			var petal := [Color(0.98, 0.96, 0.9), Color(1.0, 0.84, 0.3), Color(0.74, 0.58, 0.95), Color(0.98, 0.6, 0.72)][seed_value % 4] as Color
			for i in stems:
				var a := rng.randf() * TAU
				var base := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.0, 0.22)
				var h := rng.randf_range(0.2, 0.42)
				var lean := Vector3(rng.randf_range(-0.05, 0.05), 0.0, rng.randf_range(-0.05, 0.05))
				var top := base + Vector3(0, h, 0) + lean
				var side := Vector3(cos(a + 1.57), 0.0, sin(a + 1.57)) * 0.006
				var stem_c := Color(0.42, 0.62, 0.32, 0.0)
				for v: Array in [[base - side, 0.0], [base + side, 0.0], [top, 0.9]]:
					st.set_color(Color(stem_c, v[1]))
					st.set_uv(Vector2(0.5, 0.5))
					st.set_uv2(Vector2(3.0, 0.0))
					st.set_normal(side.normalized().cross(Vector3.UP))
					st.add_vertex(v[0])
				# 꽃: 위를 보는 작은 판(꽃잎 모양은 셰이더가 오린다)
				var s := rng.randf_range(0.035, 0.06)
				var tilt := Basis(Vector3(cos(a), 0, sin(a)), rng.randf_range(-0.4, 0.4))
				var ex := tilt * Vector3(s, 0, 0)
				var ez := tilt * Vector3(0, 0, s)
				var nn := tilt * Vector3.UP
				var pc := petal * rng.randf_range(0.9, 1.08)
				var quad: Array = [[top - ex - ez, Vector2(0, 0)], [top + ex - ez, Vector2(1, 0)], [top + ex + ez, Vector2(1, 1)],
					[top - ex - ez, Vector2(0, 0)], [top + ex + ez, Vector2(1, 1)], [top - ex + ez, Vector2(0, 1)]]
				for v: Array in quad:
					st.set_color(Color(pc, 1.0))
					st.set_uv(v[1])
					st.set_uv2(Vector2(2.0, fposmod(float(i) * 0.37, 1.0)))
					st.set_normal(nn)
					st.add_vertex(v[0])
	return st.commit()


## 휘어 펼쳐진 잎 띠 하나(고사리 잎, 넓은 잎): base에서 out 쪽으로 length만큼, 처음엔 rise만큼 오르다 끝이 처진다.
static func _frond(st: SurfaceTool, base: Vector3, out: Vector3, length: float, rise: float, width: float, shape: float,
		segs: int, col: Color) -> void:
	var side := out.cross(Vector3.UP).normalized()
	var pts: Array[Vector3] = []
	for k in segs + 1:
		var t := float(k) / float(segs)
		# 오르다가 처지는 활 모양
		var y := length * (rise * t - (rise + 0.25) * t * t * 0.9)
		pts.append(base + out * length * t + Vector3(0, maxf(y, -0.02) + 0.02 * t, 0))
	for k in segs:
		var t0 := float(k) / float(segs)
		var t1 := float(k + 1) / float(segs)
		var along := (pts[k + 1] - pts[k]).normalized()
		var nrm := along.cross(side).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		var corners: Array = [
			[pts[k] - side * width * 0.5, Vector2(0, t0)], [pts[k] + side * width * 0.5, Vector2(1, t0)],
			[pts[k + 1] + side * width * 0.5, Vector2(1, t1)], [pts[k + 1] - side * width * 0.5, Vector2(0, t1)],
		]
		var idx: Array[int] = [0, 1, 2, 0, 2, 3]
		for j in idx:
			var c: Array = corners[j]
			var t: float = (c[1] as Vector2).y
			st.set_color(Color(col, t * t * 0.8 + 0.1))
			st.set_uv(c[1])
			st.set_uv2(Vector2(shape, 0.0))
			st.set_normal((nrm + Vector3.UP * 0.4).normalized())
			st.add_vertex(c[0])


## 들꽃 묶음
static func flower_tuft(seed_value: int, petal: Color) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var b := Builder.new()
	for i in 5:
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.0, 0.25)
		var h := rng.randf_range(0.25, 0.45)
		b.frustum(base, base + Vector3(0, h, 0), 0.012, 0.01, 3, Color(0.3, 0.5, 0.22), 0.0, 0.8, false)
		b.blob(base + Vector3(0, h, 0), 0.05, Color(petal * rng.randf_range(0.9, 1.1), 1.0), 1.0, rng, 0.1,
			Vector3(1.0, 0.5, 1.0), -2.0, 0.05, 0.1)
	return b.commit()
