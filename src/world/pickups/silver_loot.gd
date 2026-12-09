class_name SilverLoot
extends RefCounted
## 몬스터가 떨어뜨린 은화의 모양(사장님 결정: 전리품을 실제처럼, 양에 따라 다른 모양으로 떨어진다).
##   1 → 은화 한 닢 · 2~10 → 쌓아 놓은 은화(그 개수만큼 쌓고 옆에 한두 닢을 둔다. 많을수록 더미가 높다)
##   · 11~20 → 은화 주머니(가죽, 겉에 은화 그림) · 21~100 → 은화 보물상자(나무·쇠)
##   · 101~1000 → 회색 지폐(아무것도 그려져 있지 않다) · 1001~ → 무지개 동전
## 모양은 보이는 것만 바꾼다. 주우면 그 양이 모두 은화로 지갑에 들어온다(Pickup._give → GameState.add_silver).
## shape_for·stack_counts는 화면 없이 테스트하는 순수 함수다(tests/unit/test_silver_loot.gd).
## 모델은 코드로 만든 오리지널이다(동전은 옆면 톱니에 민무늬 면, 주머니는 가죽, 상자는 나무 판자와 쇠 띠, 지폐는 종이).
## 색은 sRGB로 적고, 정점 색을 쓰는 재질은 vertex_color_is_srgb를 켠다. 메시·재질은 한 번 만들어 나눠 쓴다.

enum Shape { COIN, STACK, POUCH, CHEST, NOTE, RAINBOW }

const SHAPE_NAMES: Array[String] = ["은화 한 닢", "쌓아 놓은 은화", "은화 주머니", "은화 보물상자", "회색 지폐", "무지개 동전"]
## 모양마다 가장 큰 양(무지개 동전은 끝이 없다)
const STACK_MAX := 10
const POUCH_MAX := 20
const CHEST_MAX := 100
const NOTE_MAX := 1000

## 동전 크기(m): 바닥에서 잘 보이게 실제 동전의 4배쯤으로 키웠고, 두께는 실제 비율(지름의 1/12쯤)이다.
const COIN_R := 0.055
const COIN_T := 0.0095
const COIN_REEDS := 48
const RAINBOW_R := 0.085
const RAINBOW_T := 0.014
## 보물상자 크기(너비 x, 깊이 z, 몸통 높이)와 뚜껑이 열린 각도
const CHEST_W := 0.46
const CHEST_D := 0.3
const CHEST_H := 0.22
const LID_OPEN_DEG := 32.0
## 지폐 크기(가로, 세로)
const NOTE_SIZE := Vector2(0.3, 0.14)

## 색(sRGB)
const SILVER := Color(0.82, 0.83, 0.85)
const LEATHER := Color(0.45, 0.28, 0.15)
const CORD := Color(0.66, 0.52, 0.33)
const WOOD := Color(0.5, 0.32, 0.17)
const IRON := Color(0.27, 0.27, 0.29)
const PAPER := Color(0.5, 0.51, 0.53)
## 빛기둥 색과 모양별 [높이, 아래 반지름, 투명도]. 무기 빛기둥(일반 1.1m)보다 낮고 옅다.
const BEAM_SILVER := Color(0.8, 0.88, 1.0)
const BEAM_GREY := Color(0.8, 0.82, 0.86)
const BEAM: Array[Vector3] = [Vector3(0.5, 0.05, 0.11), Vector3(0.65, 0.06, 0.12), Vector3(0.8, 0.07, 0.13),
	Vector3(0.95, 0.09, 0.14), Vector3(0.9, 0.08, 0.13), Vector3(1.5, 0.11, 0.24)]
## 이름표(양)가 보이는 거리
const LABEL_RANGE := 8.0

static var _meshes: Dictionary = {}
static var _coin_mat: StandardMaterial3D
static var _paper_mat: StandardMaterial3D
static var _rainbow_mat: ShaderMaterial


## 캐시를 비운다(종료할 때 렌더링 서버가 내려가기 전에 자원을 놓는다).
static func clear_cache() -> void:
	_meshes.clear()
	_coin_mat = null
	_paper_mat = null
	_rainbow_mat = null


# --- 모양 고르기(순수 함수) ---

## 은화 양 → 모양
static func shape_for(amount: int) -> int:
	if amount <= 1:
		return Shape.COIN
	if amount <= STACK_MAX:
		return Shape.STACK
	if amount <= POUCH_MAX:
		return Shape.POUCH
	if amount <= CHEST_MAX:
		return Shape.CHEST
	if amount <= NOTE_MAX:
		return Shape.NOTE
	return Shape.RAINBOW


static func shape_name(shape: int) -> String:
	return SHAPE_NAMES[clampi(shape, 0, SHAPE_NAMES.size() - 1)]


## 쌓아 놓은 은화(2~10닢): (쌓은 닢 수, 옆에 놓인 닢 수). 둘을 더하면 양과 같다(정말 그 개수만큼 보인다).
## 4닢까지는 옆에 한 닢, 그보다 많으면 두 닢(한 닢은 눕고 한 닢은 더미에 기댄다).
static func stack_counts(amount: int) -> Vector2i:
	var n := clampi(amount, 2, STACK_MAX)
	var loose := 1 if n <= 4 else 2
	return Vector2i(n - loose, loose)


## 이름표 글: "은화 1,500"(모두 은화로 들어온다)
static func amount_text(amount: int) -> String:
	return "은화 %s" % Money.grouped(amount)


# --- 땅에 놓인 모양 ---

## 땅에 놓인 은화(원점 = 바닥 가운데): 모양 + 옅은 빛기둥 + 양 이름표.
static func build(amount: int) -> View:
	var v := View.new()
	v.setup(amount)
	return v


## 모양만(원점 = 바닥 가운데, 앞 = -Z). 메시는 나눠 쓴다.
static func build_model(amount: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	match shape_for(amount):
		Shape.COIN:
			_add(root, "Coin", mesh_of(&"coin"), coin_material())
		Shape.STACK:
			var c := stack_counts(amount)
			_add(root, "Stack", mesh_of(StringName("stack_%d" % c.x), c), coin_material())
		Shape.POUCH:
			_add(root, "Pouch", mesh_of(&"pouch"), CreatureMaterials.get_material(CreatureMaterials.Kind.LEATHER))
			_add(root, "Emblem", mesh_of(&"pouch_emblem"), coin_material())
		Shape.CHEST:
			_add(root, "ChestWood", mesh_of(&"chest_wood"), CreatureMaterials.get_material(CreatureMaterials.Kind.WOOD))
			_add(root, "ChestIron", mesh_of(&"chest_iron"), CreatureMaterials.get_material(CreatureMaterials.Kind.METAL))
			_add(root, "ChestCoins", mesh_of(&"chest_coins"), coin_material())
		Shape.NOTE:
			_add(root, "Note", mesh_of(&"note"), paper_material())
		Shape.RAINBOW:
			_add(root, "RainbowCoin", mesh_of(&"rainbow"), rainbow_material())
	return root


static func _add(root: Node3D, node_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	root.add_child(mi)
	return mi


## 이름으로 메시를 한 번 만들어 나눠 쓴다(쌓은 은화는 쌓은·옆 닢 수 c마다 하나).
static func mesh_of(key: StringName, c := Vector2i.ZERO) -> ArrayMesh:
	if _meshes.has(key):
		return _meshes[key]
	var m: ArrayMesh = null
	match key:
		&"coin":
			m = _single_coin_mesh()
		&"pouch":
			m = _pouch_mesh()
		&"pouch_emblem":
			m = _pouch_emblem_mesh()
		&"chest_wood":
			m = _chest_wood_mesh()
		&"chest_iron":
			m = _chest_iron_mesh()
		&"chest_coins":
			m = _chest_coins_mesh()
		&"note":
			m = _note_mesh()
		&"rainbow":
			m = _rainbow_coin_mesh()
		_:
			m = _stack_mesh(c)
	_meshes[key] = m
	return m


# --- 재질 ---

## 은화: 정점 색(sRGB)을 바탕색으로 쓰는 반들한 은. 닳은 동전처럼 반사가 조금 퍼진다.
static func coin_material() -> StandardMaterial3D:
	if _coin_mat == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.metallic = 1.0
		m.roughness = 0.34
		m.metallic_specular = 0.6
		m.rim_enabled = true
		m.rim = 0.12
		m.rim_tint = 0.9
		_coin_mat = m
	return _coin_mat


## 종이: 반사가 거의 없는 회색 종이. 아주 옅은 섬유 결.
static func paper_material() -> StandardMaterial3D:
	if _paper_mat == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.9
		m.metallic_specular = 0.25
		m.normal_enabled = true
		m.normal_texture = CreatureMaterials.normal_texture(&"cloth")
		m.normal_scale = 0.12
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(30.0, 30.0, 30.0)
		m.backlight_enabled = true
		m.backlight = Color(0.25, 0.25, 0.26)
		_paper_mat = m
	return _paper_mat


## 무지개 동전: 둘레를 따라 무지개 빛이 돌고, 비스듬히 보면 빛깔이 바뀐다(셰이더 안의 색은 sRGB로 셈해 선형으로 바꾼다).
static func rainbow_material() -> ShaderMaterial:
	if _rainbow_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode cull_back;
uniform float speed = 0.18;
varying vec3 local_pos;
void vertex() {
	local_pos = VERTEX;
}
vec3 hue_rgb(float h) {
	vec3 k = abs(fract(vec3(h) + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return clamp(k - 1.0, 0.0, 1.0);
}
void fragment() {
	float ang = atan(local_pos.z, local_pos.x) / 6.2831853;
	float rad = length(local_pos.xz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float h = ang + rad * 5.0 + (1.0 - facing) * 0.35 + TIME * speed;
	vec3 srgb = mix(vec3(0.92), hue_rgb(fract(h)), 0.72);
	vec3 lin = pow(srgb, vec3(2.2));
	ALBEDO = lin;
	METALLIC = 0.85;
	ROUGHNESS = 0.2;
	EMISSION = lin * 0.35;
}
"""
		_rainbow_mat = ShaderMaterial.new()
		_rainbow_mat.shader = sh
	return _rainbow_mat


# --- 기본 도형 ---

## 삼각형 하나. 꼭짓점 법선 쪽에서 보이도록 차례를 맞춘다(MeshKit.Builder.tri와 같은 규칙).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color) -> void:
	if (c - a).cross(b - a).dot(na + nb + nc) < 0.0:
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	st.set_color(col)
	st.set_normal(na)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(nb)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(nc)
	st.add_vertex(c)


static func _quad(st: SurfaceTool, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, col: Color) -> void:
	var bn := xf.basis.orthonormalized()
	var pa := xf * a
	var pb := xf * b
	var pc := xf * c
	var pd := xf * d
	var qa := (bn * na).normalized()
	var qb := (bn * nb).normalized()
	var qc := (bn * nc).normalized()
	var qd := (bn * nd).normalized()
	_tri(st, pa, pb, pc, qa, qb, qc, col)
	_tri(st, pa, pc, pd, qa, qc, qd, col)


## 동전 한 닢(원점 = 가운데, 두 면이 ±Y)을 xf로 옮겨 st에 더한다.
## 두 면은 민무늬 바탕을 둥근 테두리가 조금 높게 두르고, 옆면에는 reeds개의 세로 홈(톱니)이 있다. reeds가 0이면 매끈한 옆면(작은 동전용).
static func emit_coin(st: SurfaceTool, xf: Transform3D, r: float, t: float, col: Color, reeds: int = COIN_REEDS,
		plain_segs: int = 24) -> void:
	var n := reeds * 2 if reeds > 0 else plain_segs
	var h := t * 0.5
	var lip := t * 0.14
	var bevel := t * 0.2
	var r_field := r * 0.83
	var r_rim0 := r * 0.88
	var r_rim1 := r * 0.955
	var groove := r * 0.02 if reeds > 0 else 0.0
	var dirs: Array[Vector3] = []
	var side_r: Array[float] = []
	for i in n + 1:
		var a := TAU * float(i % n) / float(n)
		dirs.append(Vector3(cos(a), 0.0, sin(a)))
		side_r.append(r - (groove if i % 2 == 1 else 0.0))
	var top := xf * Vector3.ZERO
	for s: float in [1.0, -1.0]:
		var up := Vector3(0.0, s, 0.0)
		var yf := s * (h - lip)
		var yt := s * h
		var yb := s * (h - bevel)
		var c0 := Vector3(0.0, yf, 0.0)
		var bn := xf.basis.orthonormalized()
		var up_w := (bn * up).normalized()
		top = xf * c0
		for i in n:
			var d0 := dirs[i]
			var d1 := dirs[i + 1]
			# 민무늬 바탕
			_tri(st, top, xf * (d0 * r_field + Vector3(0, yf, 0)), xf * (d1 * r_field + Vector3(0, yf, 0)), up_w, up_w, up_w, col)
			# 바탕에서 테두리로 오르는 비탈
			_quad(st, xf, d0 * r_field + Vector3(0, yf, 0), d1 * r_field + Vector3(0, yf, 0), d1 * r_rim0 + Vector3(0, yt, 0),
				d0 * r_rim0 + Vector3(0, yt, 0), up - d0 * 0.5, up - d1 * 0.5, up - d1 * 0.5, up - d0 * 0.5, col)
			# 테두리 윗면
			_quad(st, xf, d0 * r_rim0 + Vector3(0, yt, 0), d1 * r_rim0 + Vector3(0, yt, 0), d1 * r_rim1 + Vector3(0, yt, 0),
				d0 * r_rim1 + Vector3(0, yt, 0), up, up, up, up, col)
			# 모서리 깎임
			_quad(st, xf, d0 * r_rim1 + Vector3(0, yt, 0), d1 * r_rim1 + Vector3(0, yt, 0), d1 * side_r[i + 1] + Vector3(0, yb, 0),
				d0 * side_r[i] + Vector3(0, yb, 0), up + d0, up + d1, up + d1, up + d0, col * 0.96)
	# 옆면: 톱니(홈과 마루가 번갈아 빛을 받는다)
	var ht := h - bevel
	for i in n:
		var p0 := dirs[i] * side_r[i]
		var p1 := dirs[i + 1] * side_r[i + 1]
		var e := p1 - p0
		var out := Vector3(e.z, 0.0, -e.x).normalized()
		if out.dot(dirs[i] + dirs[i + 1]) < 0.0:
			out = -out
		_quad(st, xf, p0 + Vector3(0, ht, 0), p1 + Vector3(0, ht, 0), p1 + Vector3(0, -ht, 0), p0 + Vector3(0, -ht, 0),
			out, out, out, out, col * 0.93)


## 굵은 줄(끈): points를 따라 원을 쓸어 만든 관. closed면 고리. 법선은 둘레 방향 그대로(매끈하게).
static func _tube(st: SurfaceTool, points: Array[Vector3], radius: float, col: Color, sides: int = 8, closed: bool = false) -> void:
	var count := points.size()
	if count < 2:
		return
	var rings: Array = []
	var normals: Array = []
	for k in count:
		var prev := points[(k - 1 + count) % count] if closed or k > 0 else points[k]
		var next := points[(k + 1) % count] if closed or k < count - 1 else points[k]
		var axis := (next - prev).normalized()
		var side := axis.cross(Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
		var fwd := axis.cross(side).normalized()
		var ring: Array[Vector3] = []
		var nr: Array[Vector3] = []
		for i in sides:
			var a := TAU * float(i) / float(sides)
			var d := side * cos(a) + fwd * sin(a)
			ring.append(points[k] + d * radius)
			nr.append(d)
		rings.append(ring)
		normals.append(nr)
	var last := count if closed else count - 1
	for k in last:
		var k1 := (k + 1) % count
		var ra: Array[Vector3] = rings[k]
		var rb: Array[Vector3] = rings[k1]
		var na: Array[Vector3] = normals[k]
		var nb: Array[Vector3] = normals[k1]
		for i in sides:
			var i1 := (i + 1) % sides
			_tri(st, ra[i], ra[i1], rb[i], na[i], na[i1], nb[i], col)
			_tri(st, ra[i1], rb[i1], rb[i], na[i1], nb[i1], nb[i], col)


## 작은 공(매듭): 위도·경도 칸
static func _ball(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, rings: int = 5, segs: int = 8) -> void:
	for j in rings:
		var a0 := PI * float(j) / float(rings) - PI * 0.5
		var a1 := PI * float(j + 1) / float(rings) - PI * 0.5
		for i in segs:
			var b0 := TAU * float(i) / float(segs)
			var b1 := TAU * float(i + 1) / float(segs)
			var n00 := Vector3(cos(a0) * cos(b0), sin(a0), cos(a0) * sin(b0))
			var n01 := Vector3(cos(a0) * cos(b1), sin(a0), cos(a0) * sin(b1))
			var n10 := Vector3(cos(a1) * cos(b0), sin(a1), cos(a1) * sin(b0))
			var n11 := Vector3(cos(a1) * cos(b1), sin(a1), cos(a1) * sin(b1))
			_tri(st, c + n00 * r, c + n01 * r, c + n11 * r, n00, n01, n11, col)
			_tri(st, c + n00 * r, c + n11 * r, c + n10 * r, n00, n11, n10, col)


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


# --- 은화 한 닢 · 쌓아 놓은 은화 ---

## 은화 한 닢: 땅에 누워 있다(울퉁불퉁한 땅에 놓인 듯 조금 기울었다).
static func _single_coin_mesh() -> ArrayMesh:
	var st := _begin()
	var xf := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(4.0)), Vector3(0.0, COIN_T * 0.5 + 0.002, 0.0))
	emit_coin(st, xf, COIN_R, COIN_T, SILVER)
	return st.commit()


## 쌓아 놓은 은화: 손으로 쌓은 듯 조금씩 어긋난 더미(c.x닢)와 옆의 c.y닢(한 닢은 눕고, 한 닢은 더미에 기댄다).
static func _stack_mesh(c: Vector2i) -> ArrayMesh:
	var st := _begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4400 + c.x * 7 + c.y
	var stack_at := Vector3(0.012, 0.0, 0.0)
	for i in c.x:
		var tilt := Basis(Vector3.RIGHT, rng.randf_range(-0.02, 0.02)) * Basis(Vector3.BACK, rng.randf_range(-0.02, 0.02))
		var off := Vector3(rng.randf_range(-0.003, 0.003), COIN_T * (float(i) + 0.5) + 0.001, rng.randf_range(-0.003, 0.003))
		emit_coin(st, Transform3D(tilt, stack_at + off), COIN_R, COIN_T, _coin_tint(rng))
	# 옆에 누운 한 닢
	var flat_at := stack_at + Vector3(-COIN_R * 2.05, COIN_T * 0.5 + 0.001, COIN_R * 0.55)
	emit_coin(st, Transform3D(Basis(Vector3.BACK, 0.03), flat_at), COIN_R, COIN_T, _coin_tint(rng))
	if c.y >= 2:
		# 더미에 기댄 한 닢: 아래 가장자리는 땅에, 위 가장자리는 더미 윗모서리(더미 반지름, 더미 높이)에 얹힌다.
		var stack_h := COIN_T * float(c.x)
		var lean := asin(clampf(stack_h / (COIN_R * 2.0), 0.2, 0.93))
		var dir := Vector3(0.45, 0.0, -0.89).normalized()
		var low := stack_at + dir * (COIN_R * 1.02 + COIN_R * 2.0 * cos(lean))
		var center := low - dir * (COIN_R * cos(lean)) + Vector3.UP * (COIN_R * sin(lean) + COIN_T * 0.5 * cos(lean))
		# 동전 면(Y)이 기울어 더미 쪽 위를 보게 한다.
		var axis := dir.cross(Vector3.UP).normalized()
		emit_coin(st, Transform3D(Basis(axis, -lean), center), COIN_R, COIN_T, _coin_tint(rng))
	return st.commit()


## 동전마다 조금씩 다른 빛(오래된 동전은 조금 어둡고 누렇다)
static func _coin_tint(rng: RandomNumberGenerator) -> Color:
	var k := rng.randf_range(0.9, 1.03)
	var warm := rng.randf_range(0.0, 0.04)
	return Color(SILVER.r * k + warm, SILVER.g * k + warm * 0.6, SILVER.b * k)


# --- 은화 주머니 ---

## 주머니 옆모습 [반지름, 높이]: 둥근 바닥, 은화로 불룩한 배, 끈으로 묶은 목, 주름진 입
const POUCH_PROFILE: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.05, 0.003), Vector2(0.088, 0.016), Vector2(0.108, 0.042),
	Vector2(0.115, 0.075), Vector2(0.108, 0.108), Vector2(0.085, 0.138), Vector2(0.052, 0.163), Vector2(0.034, 0.181),
	Vector2(0.036, 0.192), Vector2(0.055, 0.207), Vector2(0.068, 0.221), Vector2(0.062, 0.232), Vector2(0.035, 0.238),
	Vector2(0.0, 0.236)]
const POUCH_NECK_Y := 0.184
const POUCH_DEPTH := 0.86
const POUCH_EMBLEM_Y := 0.082


## 가죽 주머니(끈 포함): 은화가 든 울퉁불퉁한 배, 끈으로 묶은 목, 주름진 입
static func _pouch_mesh() -> ArrayMesh:
	var st := _begin()
	var segs := 66
	var rng := RandomNumberGenerator.new()
	rng.seed = 5113
	var ph: Array[float] = []
	for i in 6:
		ph.append(rng.randf() * TAU)
	var prof := POUCH_PROFILE
	var grid: Array = []
	var cols: Array = []
	for j in prof.size():
		var row: Array[Vector3] = []
		var crow: Array[Color] = []
		var y := prof[j].y
		for i in segs:
			var a := TAU * float(i) / float(segs)
			var r := prof[j].x
			# 끈 위(오므린 입)는 깊게, 끈 아래 모인 곳은 얕게 주름진다.
			var pleat_w := smoothstep(POUCH_NECK_Y - 0.05, POUCH_NECK_Y, y) * 0.5 + smoothstep(POUCH_NECK_Y, POUCH_NECK_Y + 0.025, y) * 0.5
			var pleat := 0.1 * pleat_w * sin(a * 14.0 + ph[0])
			# 안에 든 은화가 가죽을 울퉁불퉁하게 민다(배에서 가장 크다).
			var belly := smoothstep(0.0, 0.05, y) * (1.0 - smoothstep(0.12, 0.165, y))
			# 앞면 가운데(은화를 단 자리)는 판판하다.
			var patch := smoothstep(0.8, 0.97, -sin(a)) * (1.0 - smoothstep(0.03, 0.055, absf(y - POUCH_EMBLEM_Y)))
			var lump := 0.05 * belly * (1.0 - patch) * (sin(a * 3.0 + ph[1]) * sin(y * 47.0 + ph[2])
				+ 0.6 * sin(a * 5.0 + ph[3]) * cos(y * 31.0 + ph[4]))
			r *= 1.0 + pleat + lump
			row.append(Vector3(cos(a) * r, y + 0.004 * sin(a * 2.0 + ph[5]) * belly, sin(a) * r * POUCH_DEPTH))
			# 가죽 색: 바닥과 주름 골은 어둡고, 불룩한 곳은 닳아 밝다.
			var shade := lerpf(0.72, 1.0, smoothstep(0.0, 0.06, y)) * (1.0 - 0.28 * maxf(-sin(a * 14.0 + ph[0]), 0.0) * pleat_w)
			shade *= 1.0 + lump * 2.2
			crow.append(Color(LEATHER.r * shade, LEATHER.g * shade, LEATHER.b * shade))
		grid.append(row)
		cols.append(crow)
	var normals := _grid_normals(grid, segs)
	for j in prof.size() - 1:
		var r0: Array[Vector3] = grid[j]
		var r1: Array[Vector3] = grid[j + 1]
		var n0: Array[Vector3] = normals[j]
		var n1: Array[Vector3] = normals[j + 1]
		var c0: Array[Color] = cols[j]
		for i in segs:
			var i1 := (i + 1) % segs
			_tri(st, r0[i], r0[i1], r1[i], n0[i], n0[i1], n1[i], c0[i])
			_tri(st, r0[i1], r1[i1], r1[i], n0[i1], n1[i1], n1[i], c0[i])
	# 목을 감은 끈 두 바퀴와 앞으로 늘어진 끈 두 가닥(끝에 매듭)
	for k in 2:
		var loop: Array[Vector3] = []
		var y := POUCH_NECK_Y - 0.004 + 0.008 * k
		for i in 20:
			var a := TAU * float(i) / 20.0
			loop.append(Vector3(cos(a) * 0.041, y + 0.002 * sin(a * 3.0 + k), sin(a) * 0.041 * POUCH_DEPTH))
		_tube(st, loop, 0.0052, CORD * (1.0 - 0.08 * k), 7, true)
	for side: float in [-1.0, 1.0]:
		var tail: Array[Vector3] = []
		for q in 7:
			var f := float(q) / 6.0
			tail.append(Vector3(side * (0.012 + 0.03 * f), POUCH_NECK_Y - 0.004 - 0.085 * f + 0.02 * f * f,
				-0.036 * POUCH_DEPTH - 0.012 - 0.05 * sin(f * 1.4)))
		_tube(st, tail, 0.0045, CORD * 0.95, 6)
		_ball(st, tail[tail.size() - 1], Vector3(0.009, 0.011, 0.009), CORD * 0.85)
	_ball(st, Vector3(0.0, POUCH_NECK_Y, -0.04 * POUCH_DEPTH - 0.004), Vector3(0.012, 0.01, 0.01), CORD * 0.9)
	return st.commit()


## 격자(행마다 segs개, 둘레가 이어진다)의 꼭짓점 법선: 이웃한 면의 법선을 더한다(매끈하게).
static func _grid_normals(grid: Array, segs: int) -> Array:
	var rows := grid.size()
	var out: Array = []
	for j in rows:
		var nr: Array[Vector3] = []
		var row: Array[Vector3] = grid[j]
		for i in segs:
			var up: Array[Vector3] = grid[mini(j + 1, rows - 1)]
			var dn: Array[Vector3] = grid[maxi(j - 1, 0)]
			var along := row[(i + 1) % segs] - row[(i - 1 + segs) % segs]
			var vert := up[i] - dn[i]
			var n := vert.cross(along)
			var center := Vector3(0.0, row[i].y, 0.0)
			if n.length_squared() < 1e-12:
				n = Vector3.DOWN if j == 0 else Vector3.UP
			elif n.dot(row[i] - center) < 0.0 and j > 0 and j < rows - 1:
				n = -n
			nr.append(n.normalized())
		out.append(nr)
	return out


## 주머니 겉에 단 은화(가슴 높이의 앞면, 가죽에 꿰매 붙였다)
static func _pouch_emblem_mesh() -> ArrayMesh:
	var st := _begin()
	var y := POUCH_EMBLEM_Y
	var z := -0.1148 * POUCH_DEPTH - 0.0035
	# 동전의 Y(면)가 앞(-Z)을 보게 세우고, 배가 둥글게 기운 만큼 조금 위를 보게 한다.
	var basis := Basis(Vector3.RIGHT, -PI * 0.5 + 0.12)
	emit_coin(st, Transform3D(basis, Vector3(0.0, y, z)), 0.04, 0.005, SILVER, 36)
	return st.commit()


# --- 은화 보물상자 ---

static func _wood_col(rng: RandomNumberGenerator) -> Color:
	var k := rng.randf_range(0.82, 1.08)
	return Color(WOOD.r * k, WOOD.g * k * rng.randf_range(0.95, 1.03), WOOD.b * k)


## 뚜껑이 뒤쪽 경첩(몸통 윗면 뒤 모서리)을 축으로 열린 변환
static func _lid_xf() -> Transform3D:
	var hinge := Vector3(0.0, CHEST_H, CHEST_D * 0.5)
	return Transform3D(Basis.IDENTITY, hinge) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(LID_OPEN_DEG)), Vector3.ZERO) \
		* Transform3D(Basis.IDENTITY, -hinge)


## 나무: 판자 세 장씩 댄 몸통, 반원통 널빤지 뚜껑(뒤로 조금 열렸다), 바닥 받침
static func _chest_wood_mesh() -> ArrayMesh:
	var b := MeshKit.Builder.new()
	b.default_bevel = 0.004
	var rng := RandomNumberGenerator.new()
	rng.seed = 7719
	var hw := CHEST_W * 0.5
	var hd := CHEST_D * 0.5
	var plank := 0.022
	# 속(판자 틈으로 보이는 어두운 안쪽)과 바닥 받침
	b.box(Vector3(0.0, CHEST_H * 0.5 - 0.015, 0.0), Vector3(CHEST_W - 0.03, CHEST_H - 0.03, CHEST_D - 0.03), WOOD.darkened(0.6))
	b.box(Vector3(0.0, 0.012, 0.0), Vector3(CHEST_W + 0.012, 0.024, CHEST_D + 0.012), WOOD.darkened(0.25))
	var rows := 3
	var ph := (CHEST_H - 0.024) / float(rows)
	for k in rows:
		var y := 0.024 + ph * (float(k) + 0.5)
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(0.0, y, s * (hd - plank * 0.5)), Vector3(CHEST_W, ph - 0.005, plank), _wood_col(rng))
			b.box(Vector3(s * (hw - plank * 0.5), y, 0.0), Vector3(plank, ph - 0.005, CHEST_D - plank * 2.0), _wood_col(rng))
	# 뚜껑: 반원통을 이루는 널빤지 일곱 장과 양 끝 반원판
	var lid := _lid_xf()
	var staves := 7
	var chord := 2.0 * hd * sin(PI / float(staves) * 0.5) + 0.002
	for k in staves:
		var a := PI * (float(k) + 0.5) / float(staves)
		var radial := Vector3(0.0, sin(a), -cos(a))
		var center := Vector3(0.0, CHEST_H, 0.0) + radial * (hd - plank * 0.5)
		b.box(lid * center, Vector3(CHEST_W - 0.004, plank, chord), _wood_col(rng), lid.basis * Basis(Vector3.RIGHT, a - PI * 0.5))
	for s: float in [-1.0, 1.0]:
		var x := s * (hw - 0.012)
		var c := lid * Vector3(x, CHEST_H, 0.0)
		var out := lid.basis * Vector3(s, 0.0, 0.0)
		var col := _wood_col(rng).darkened(0.08)
		var n := 10
		for i in n:
			var a0 := PI * float(i) / float(n)
			var a1 := PI * float(i + 1) / float(n)
			var p0 := lid * Vector3(x, CHEST_H + sin(a0) * (hd - 0.004), -cos(a0) * (hd - 0.004))
			var p1 := lid * Vector3(x, CHEST_H + sin(a1) * (hd - 0.004), -cos(a1) * (hd - 0.004))
			b.tri(c, p0, p1, col, out)
			b.tri(c, p1, p0, col, -out)
	return b.commit()


## 쇠: 몸통과 뚜껑을 감은 띠 둘, 모서리 덧쇠, 앞의 자물쇠 판과 걸쇠, 옆 손잡이, 띠의 징
static func _chest_iron_mesh() -> ArrayMesh:
	var b := MeshKit.Builder.new()
	b.default_bevel = 0.0015
	var hw := CHEST_W * 0.5
	var hd := CHEST_D * 0.5
	var lid := _lid_xf()
	var band_w := 0.034
	var t := 0.005
	for bx: float in [-0.14, 0.14]:
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(bx, CHEST_H * 0.5 + 0.006, s * (hd + t * 0.5)), Vector3(band_w, CHEST_H - 0.012, t), IRON)
			for k in 4:
				b.box(Vector3(bx, 0.035 + k * 0.05, s * (hd + t + 0.002)), Vector3(0.009, 0.009, 0.006), IRON.lightened(0.1))
		# 뚜껑을 감은 띠(반원을 따라 짧은 쇳조각 아홉)
		var n := 9
		for k in n:
			var a := PI * (float(k) + 0.5) / float(n)
			var radial := Vector3(0.0, sin(a), -cos(a))
			var center := Vector3(bx, CHEST_H, 0.0) + radial * (hd + t * 0.5)
			var seg := 2.0 * (hd + t) * sin(PI / float(n) * 0.5) + 0.003
			b.box(lid * center, Vector3(band_w, t, seg), IRON, lid.basis * Basis(Vector3.RIGHT, a - PI * 0.5))
	# 모서리 덧쇠(ㄱ자 두 판)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box(Vector3(sx * (hw - 0.02), CHEST_H * 0.5 + 0.006, sz * (hd + t * 0.5)), Vector3(0.04, CHEST_H - 0.01, t), IRON.darkened(0.1))
			b.box(Vector3(sx * (hw + t * 0.5), CHEST_H * 0.5 + 0.006, sz * (hd - 0.02)), Vector3(t, CHEST_H - 0.01, 0.04), IRON.darkened(0.1))
	# 자물쇠 판(열쇠 구멍)과 뚜껑의 걸쇠
	b.box(Vector3(0.0, CHEST_H - 0.05, -hd - t * 0.5 - 0.001), Vector3(0.07, 0.075, t), IRON.lightened(0.15))
	b.box(Vector3(0.0, CHEST_H - 0.055, -hd - t - 0.002), Vector3(0.01, 0.022, 0.003), Color(0.03, 0.03, 0.03))
	b.box(lid * Vector3(0.0, CHEST_H - 0.012, -hd - t - 0.002), Vector3(0.026, 0.05, t), IRON.lightened(0.1), lid.basis)
	# 옆 손잡이(ㄷ자 고리)
	for sx: float in [-1.0, 1.0]:
		var x := sx * (hw + 0.012)
		b.box(Vector3(x, CHEST_H * 0.62, 0.0), Vector3(0.008, 0.008, 0.09), IRON)
		for sz: float in [-1.0, 1.0]:
			b.box(Vector3(sx * (hw + 0.006), CHEST_H * 0.62, sz * 0.045), Vector3(0.014, 0.008, 0.008), IRON)
			b.box(Vector3(sx * (hw + 0.002), CHEST_H * 0.62 + 0.012, sz * 0.045), Vector3(t, 0.03, 0.02), IRON.darkened(0.1))
	return b.commit()


## 상자 안에 수북한 은화: 은빛 더미 위에 작은 동전이 비스듬히 얹혀 있다(열린 뚜껑 틈으로 보인다).
static func _chest_coins_mesh() -> ArrayMesh:
	var st := _begin()
	var hw := CHEST_W * 0.5 - 0.024
	var hd := CHEST_D * 0.5 - 0.024
	var base := CHEST_H - 0.03
	var peak := 0.05
	var heap := func(x: float, z: float) -> float:
		var u := clampf(x / hw, -1.0, 1.0)
		var v := clampf(z / hd, -1.0, 1.0)
		return base + peak * (1.0 - u * u) * (1.0 - v * v)
	var nx := 12
	var nz := 8
	var pts: Array = []
	for j in nz + 1:
		var row: Array[Vector3] = []
		for i in nx + 1:
			var x := lerpf(-hw, hw, float(i) / float(nx))
			var z := lerpf(-hd, hd, float(j) / float(nz))
			row.append(Vector3(x, float(heap.call(x, z)), z))
		pts.append(row)
	var dark := SILVER * 0.62
	for j in nz:
		var r0: Array[Vector3] = pts[j]
		var r1: Array[Vector3] = pts[j + 1]
		for i in nx:
			var a := r0[i]
			var b := r0[i + 1]
			var c := r1[i + 1]
			var d := r1[i]
			var n := (c - a).cross(b - d).normalized()
			if n.y < 0.0:
				n = -n
			_tri(st, a, b, c, n, n, n, dark)
			_tri(st, a, c, d, n, n, n, dark)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9031
	for k in 34:
		var x := rng.randf_range(-hw * 0.92, hw * 0.92)
		var z := rng.randf_range(-hd * 0.9, hd * 0.9)
		var y := float(heap.call(x, z)) + 0.004
		var ax := rng.randf() * TAU
		var tilt := Basis(Vector3(cos(ax), 0.0, sin(ax)), rng.randf_range(0.0, 0.6))
		emit_coin(st, Transform3D(tilt, Vector3(x, y, z)), 0.03, 0.005, _coin_tint(rng), 0, 18)
	return st.commit()


# --- 회색 지폐 ---

## 지폐(아무것도 그려져 있지 않은 회색 종이): 반으로 접혔다 펼쳐져 가운데 접힌 자리가 땅에 닿고, 한 귀퉁이가 말려 올라갔다.
## 앞뒤 두 장으로 만든다(어느 쪽에서 봐도 빛이 맞다).
static func _note_mesh() -> ArrayMesh:
	var st := _begin()
	var nu := 16
	var nv := 7
	var lift := func(u: float, v: float) -> float:
		var fold := absf(u - 0.5) * 2.0 * 0.018
		var curl := 0.03 * pow(smoothstep(0.72, 1.0, u) * smoothstep(0.45, 1.0, v), 1.6)
		var wave := 0.0018 * sin(u * 19.0) * sin(v * 7.0 + 1.3)
		return 0.0015 + fold + curl + wave
	var pts: Array = []
	for j in nv + 1:
		var row: Array[Vector3] = []
		for i in nu + 1:
			var u := float(i) / float(nu)
			var v := float(j) / float(nv)
			row.append(Vector3((u - 0.5) * NOTE_SIZE.x, float(lift.call(u, v)), (v - 0.5) * NOTE_SIZE.y))
		pts.append(row)
	var thick := 0.0006
	for j in nv:
		var r0: Array[Vector3] = pts[j]
		var r1: Array[Vector3] = pts[j + 1]
		for i in nu:
			var a := r0[i]
			var b := r0[i + 1]
			var c := r1[i + 1]
			var d := r1[i]
			var n := (c - a).cross(b - d).normalized()
			if n.y < 0.0:
				n = -n
			# 가운데 접힌 자리는 조금 어둡고, 종이 결이 조금씩 얼룩진다.
			var u := (float(i) + 0.5) / float(nu)
			var shade := (1.0 - 0.1 * (1.0 - smoothstep(0.0, 0.07, absf(u - 0.5)))) * (0.97 + 0.04 * sin(float(i * 7 + j * 13)))
			var col := Color(PAPER.r * shade, PAPER.g * shade, PAPER.b * shade)
			var up := n * thick
			_tri(st, a + up, b + up, c + up, n, n, n, col)
			_tri(st, a + up, c + up, d + up, n, n, n, col)
			_tri(st, a - up, b - up, c - up, -n, -n, -n, col * 0.96)
			_tri(st, a - up, c - up, d - up, -n, -n, -n, col * 0.96)
	return st.commit()


# --- 무지개 동전 ---

static func _rainbow_coin_mesh() -> ArrayMesh:
	var st := _begin()
	var xf := Transform3D(Basis(Vector3.BACK, deg_to_rad(3.0)), Vector3(0.0, RAINBOW_T * 0.5 + 0.002, 0.0))
	emit_coin(st, xf, RAINBOW_R, RAINBOW_T, Color.WHITE, 64)
	return st.commit()


## 땅에 놓인 은화 한 무더기의 보이는 모습: 모양(땅의 기울기에 맞춰 눕는다), 옅은 빛기둥(멀리서도 찾게),
## 가까이 가면 보이는 양 이름표. 무지개 동전은 빛기둥과 빛이 무지개로 돈다.
class View extends Node3D:
	var amount: int = 0
	var shape: int = 0
	var model: Node3D
	var beam: MeshInstance3D
	var label: Label3D
	var light: OmniLight3D
	var _beam_mat: StandardMaterial3D
	var _alpha: float = 0.2
	var _t: float = 0.0

	func setup(n: int) -> void:
		amount = n
		shape = SilverLoot.shape_for(n)
		name = "SilverLoot"
		model = SilverLoot.build_model(n)
		model.rotation.y = randf() * TAU
		add_child(LootMesh.scaled_holder(model))
		var spec: Vector3 = SilverLoot.BEAM[shape]
		var col := SilverLoot.BEAM_GREY if shape == SilverLoot.Shape.NOTE else SilverLoot.BEAM_SILVER
		_alpha = spec.z
		beam = MeshInstance3D.new()
		beam.name = "Beam"
		var cm := CylinderMesh.new()
		cm.top_radius = 0.012
		cm.bottom_radius = spec.y
		cm.height = spec.x
		cm.radial_segments = 10
		cm.rings = 1
		beam.mesh = cm
		_beam_mat = StandardMaterial3D.new()
		_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_beam_mat.albedo_color = Color(col, _alpha)
		beam.material_override = _beam_mat
		beam.position = Vector3(0.0, spec.x * 0.5, 0.0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
		label = Label3D.new()
		label.name = "Amount"
		label.text = SilverLoot.amount_text(n)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 30
		label.pixel_size = 0.004
		label.outline_size = 8
		label.modulate = col.lightened(0.15)
		label.position = Vector3(0.0, 0.62 if shape == SilverLoot.Shape.CHEST else 0.34, 0.0)
		label.visible = false
		add_child(label)
		if shape == SilverLoot.Shape.RAINBOW:
			light = OmniLight3D.new()
			light.name = "Glow"
			light.light_energy = 0.8
			light.omni_range = 2.2
			light.shadow_enabled = false
			light.position = Vector3(0.0, 0.25, 0.0)
			add_child(light)

	## 땅의 기울기(법선)에 맞춰 모양을 눕힌다. 빛기둥·이름표는 곧게 둔다.
	func rest_on(normal: Vector3) -> void:
		if model == null or normal.length_squared() < 0.0001:
			return
		var n := normal.normalized()
		if n.y < 0.5:
			n = Vector3.UP
		var yaw := model.rotation.y
		var tilt := Quaternion(Vector3.UP, n)
		model.basis = Basis(tilt) * Basis(Vector3.UP, yaw)

	func _process(delta: float) -> void:
		_t += delta
		if _beam_mat:
			var a := _alpha * (0.75 + 0.25 * sin(_t * 2.2 + float(amount % 7)))
			if shape == SilverLoot.Shape.RAINBOW:
				var c := Color.from_hsv(fmod(_t * 0.18, 1.0), 0.65, 1.0)
				_beam_mat.albedo_color = Color(c, a)
				label.modulate = c.lightened(0.2)
				if light:
					light.light_color = c
			else:
				_beam_mat.albedo_color.a = a
		if label and is_inside_tree():
			var cam: Camera3D = get_viewport().get_camera_3d()
			label.visible = cam != null and cam.global_position.distance_to(global_position) < SilverLoot.LABEL_RANGE
