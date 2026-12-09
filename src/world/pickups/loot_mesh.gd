class_name LootMesh
extends RefCounted
## 바닥 전리품(재료·탄약·회복품)의 모양을 만드는 공용 도구(사장님 결정: 전리품을 실제 물건처럼).
## 은화(SilverLoot)와 같은 방식이다: 코드로 만든 오리지널 메시, 땅의 기울기에 맞춰 놓이고(떠서 돌지 않는다),
## 낮고 옅은 빛기둥과 가까이서만 보이는 이름표를 단다. 모양은 MaterialLoot(재료 형태군)·SupplyLoot(탄약·회복품)가 정한다.
##
## 메시는 재질 칸(Mat)마다 면(surface)을 나눠 담는다. "물들이는 칸"은 회색 음영만 정점 색으로 칠해 두고,
## 그 위에 재료 고유 색을 재질 색(albedo_color)으로 곱한다. 그래서 같은 형태군의 재료들은 메시 하나를 나눠 쓰고
## 재질만 색마다 하나씩 만든다. 색은 모두 sRGB로 적는다(정점 색 재질은 vertex_color_is_srgb, albedo_color는 엔진이 바꾼다).

## 재질 칸. 생물 재질(CreatureMaterials)을 쓰는 것과 여기서 만드는 것(맑은 쇠·칠한 쇠·판지·유리·액체·결정·핵)이 있다.
enum Mat { FUR, HIDE, LEATHER, SCALE, CHITIN, HORN, TEETH, WET, THIN, LEAF, SKIN, STONE, CLOTH, RUST, WOOD, PLASTIC,
	METAL, PAINT, PAPER, GLASS, LIQUID, CRYSTAL, CORE }

## 이름표가 보이는 거리(m)
const LABEL_RANGE := 8.0
## 바닥 전리품 모양의 크기 배율(사장님 결정: 모든 전리품을 더 크게). 은화·재료·탄약·회복약·무기에 같이 쓴다.
const LOOT_SCALE := 1.6


## 모양을 크기 배율만큼 키우는 틀에 담는다(모양의 원점이 바닥이라 커져도 땅에 닿아 있다).
static func scaled_holder(model_node: Node3D) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Scale"
	holder.scale = Vector3.ONE * LOOT_SCALE
	holder.add_child(model_node)
	return holder

static var _shapes: Dictionary = {}
static var _mats: Dictionary = {}


## 캐시를 비운다(종료할 때 렌더링 서버가 내려가기 전에 자원을 놓는다).
static func clear_cache() -> void:
	_shapes.clear()
	_mats.clear()


# --- 모양(메시 + 면마다 재질 칸) ---

## 다 만든 모양: 메시와 면마다의 재질 칸, 그 칸을 재료 색으로 물들이는지
class Shape:
	var mesh: ArrayMesh
	var mats: Array[int] = []
	var tinted: Array[bool] = []

	## 삼각형 수(가볍게 유지하는지 시험에서 본다)
	func triangle_count() -> int:
		var n := 0
		for i in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(i)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			n += idx.size() / 3 if idx.size() > 0 else verts.size() / 3
		return n


## 재질 칸마다 SurfaceTool을 하나씩 두고 모양을 쌓는다.
class Parts:
	var _tools: Dictionary = {}
	var _order: Array[int] = []

	## 이 재질 칸에 그릴 SurfaceTool(tinted면 재료 색으로 물들이는 칸)
	func st(mat: int, tinted: bool = false) -> SurfaceTool:
		var key := mat * 2 + (1 if tinted else 0)
		if not _tools.has(key):
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			_tools[key] = s
			_order.append(key)
		return _tools[key]

	## 평면 도구(상자·각기둥·원뿔)를 이 칸에 그리는 MeshKit.Builder
	func kit(mat: int, tinted: bool = false) -> MeshKit.Builder:
		var b := MeshKit.Builder.new()
		b.st = st(mat, tinted)
		return b

	func commit() -> Shape:
		var sh := Shape.new()
		var mesh := ArrayMesh.new()
		for key in _order:
			var s: SurfaceTool = _tools[key]
			s.index()
			s.commit(mesh)
			sh.mats.append(key / 2)
			sh.tinted.append(key % 2 == 1)
		sh.mesh = mesh
		return sh


## 이름으로 모양을 한 번 만들어 나눠 쓴다(maker는 Parts를 받아 그린다).
static func shape_of(key: StringName, maker: Callable) -> Shape:
	if _shapes.has(key):
		return _shapes[key]
	var parts := Parts.new()
	maker.call(parts)
	var sh := parts.commit()
	_shapes[key] = sh
	return sh


## 모양 하나를 그리는 노드. tint는 물들이는 칸의 색(sRGB).
static func instance(sh: Shape, tint: Color = Color.WHITE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = sh.mesh
	for i in sh.mats.size():
		mi.set_surface_override_material(i, material(sh.mats[i], tint if sh.tinted[i] else Color.WHITE, sh.tinted[i]))
	return mi


# --- 재질 ---

## 재질 칸의 재질. tinted면 그 색을 곱한 재질(색마다 하나 만들어 나눠 쓴다).
static func material(mat: int, tint: Color = Color.WHITE, tinted: bool = false) -> Material:
	var key := "%d_%s" % [mat, tint.to_html(false) if tinted else "-"]
	if _mats.has(key):
		return _mats[key]
	var base := _base_material(mat)
	var m: Material = base
	if tinted:
		var d := base.duplicate() as StandardMaterial3D
		d.albedo_color = Color(tint, d.albedo_color.a)
		if mat == Mat.CORE:
			d.emission = tint
		elif mat == Mat.CRYSTAL:
			d.emission = tint.darkened(0.55)
		m = d
	_mats[key] = m
	return m


static func _cm(kind: int) -> StandardMaterial3D:
	return CreatureMaterials.get_material(kind) as StandardMaterial3D


static func _base_material(mat: int) -> StandardMaterial3D:
	match mat:
		Mat.FUR:
			return _cm(CreatureMaterials.Kind.FUR)
		Mat.HIDE:
			return _cm(CreatureMaterials.Kind.HIDE)
		Mat.LEATHER:
			return _cm(CreatureMaterials.Kind.LEATHER)
		Mat.SCALE:
			return _cm(CreatureMaterials.Kind.SCALE)
		Mat.CHITIN:
			return _cm(CreatureMaterials.Kind.CHITIN)
		Mat.HORN:
			return _cm(CreatureMaterials.Kind.HORN)
		Mat.TEETH:
			return _cm(CreatureMaterials.Kind.TEETH)
		Mat.WET:
			return _cm(CreatureMaterials.Kind.WET_SKIN)
		Mat.THIN:
			return _cm(CreatureMaterials.Kind.FUR_THIN)
		Mat.LEAF:
			return _cm(CreatureMaterials.Kind.SKIN_THIN)
		Mat.SKIN:
			return _cm(CreatureMaterials.Kind.SKIN)
		Mat.STONE:
			return _cm(CreatureMaterials.Kind.STONE)
		Mat.CLOTH:
			return _cm(CreatureMaterials.Kind.CLOTH)
		Mat.RUST:
			return _cm(CreatureMaterials.Kind.METAL)
		Mat.WOOD:
			return _cm(CreatureMaterials.Kind.WOOD)
		Mat.PLASTIC:
			return _cm(CreatureMaterials.Kind.PLASTIC)
	var key := "base_%d" % mat
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	match mat:
		Mat.METAL:
			# 맑은 쇠·놋쇠·구리(정점 색이 쇠의 빛깔)
			m.metallic = 0.9
			m.roughness = 0.38
			m.metallic_specular = 0.6
			m.rim_enabled = true
			m.rim = 0.08
			m.rim_tint = 0.9
		Mat.PAINT:
			# 칠한 쇠(탄창·탄약통): 반쯤 무광, 옅은 긁힘 결
			m.metallic = 0.3
			m.roughness = 0.58
			m.normal_enabled = true
			m.normal_texture = CreatureMaterials.normal_texture(&"rust")
			m.normal_scale = 0.25
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(6.0, 6.0, 6.0)
		Mat.PAPER:
			# 판지(탄약 종이 상자)
			m.roughness = 0.88
			m.metallic_specular = 0.3
			m.normal_enabled = true
			m.normal_texture = CreatureMaterials.normal_texture(&"cloth")
			m.normal_scale = 0.1
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(24.0, 24.0, 24.0)
		Mat.GLASS:
			# 앰플 유리: 맑고 매끈하다(안의 약이 비친다)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(1.0, 1.0, 1.0, 0.28)
			m.roughness = 0.04
			m.metallic_specular = 1.0
			m.rim_enabled = true
			m.rim = 0.4
			m.rim_tint = 0.2
		Mat.LIQUID:
			m.roughness = 0.08
			m.metallic_specular = 0.8
			m.backlight_enabled = true
			m.backlight = Color(0.4, 0.4, 0.4)
		Mat.CRYSTAL:
			# 결정: 반들한 면에 빛이 또렷하게 맺히고 속에서 조금 빛난다
			m.roughness = 0.12
			m.metallic_specular = 0.9
			m.clearcoat_enabled = true
			m.clearcoat = 0.8
			m.clearcoat_roughness = 0.05
			m.rim_enabled = true
			m.rim = 0.3
			m.rim_tint = 0.6
			m.emission_enabled = true
			m.emission = Color(0.2, 0.2, 0.2)
			m.emission_energy_multiplier = 0.6
		Mat.CORE:
			# 보스 핵: 속에서 빛나는 젖은 덩어리
			m.roughness = 0.22
			m.metallic_specular = 0.7
			m.clearcoat_enabled = true
			m.clearcoat = 0.7
			m.clearcoat_roughness = 0.1
			m.subsurf_scatter_enabled = true
			m.subsurf_scatter_strength = 0.4
			m.emission_enabled = true
			m.emission = Color(1.0, 0.4, 0.3)
			m.emission_energy_multiplier = 0.75
	_mats[key] = m
	return m


# --- 기본 도형(매끈한 면) ---

## 삼각형 하나. 꼭짓점 법선 쪽에서 보이도록 차례를 맞춘다(SilverLoot._tri와 같은 규칙). 꼭짓점마다 색이 다를 수 있다.
static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		ca: Color, cb: Color, cc: Color) -> void:
	if (c - a).cross(b - a).dot(na + nb + nc) < 0.0:
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
		var tc := cb
		cb = cc
		cc = tc
	# UV는 쓰지 않지만(결은 삼면 투영) MeshKit.Builder와 한 면에 섞어 그리므로 늘 적는다.
	st.set_color(ca)
	st.set_normal(na)
	st.set_uv(Vector2(a.x + a.y, a.z))
	st.add_vertex(a)
	st.set_color(cb)
	st.set_normal(nb)
	st.set_uv(Vector2(b.x + b.y, b.z))
	st.add_vertex(b)
	st.set_color(cc)
	st.set_normal(nc)
	st.set_uv(Vector2(c.x + c.y, c.z))
	st.add_vertex(c)


## 매개 곡면: f(u, v) → 점(u·v는 0~1). nu×nv 칸으로 나누고 법선은 미분으로 구한다(매끈하다).
## col_fn(u, v) → 색을 주면 꼭짓점마다 칠하고, 없으면 col 한 색. flip이면 법선을 뒤집는다(안쪽 면).
static func surf(st: SurfaceTool, xf: Transform3D, f: Callable, nu: int, nv: int, col: Color,
		col_fn: Callable = Callable(), flip: bool = false) -> void:
	var nb := xf.basis.inverse().transposed()
	var pts: Array = []
	var nrm: Array = []
	var cols: Array = []
	var e := 0.0008
	for j in nv + 1:
		var prow: Array[Vector3] = []
		var nrow: Array[Vector3] = []
		var crow: Array[Color] = []
		var v := float(j) / float(nv)
		for i in nu + 1:
			var u := float(i) / float(nu)
			var p: Vector3 = f.call(u, v)
			var n := _surf_normal(f, u, v, e)
			if not n.is_finite() or n.length_squared() < 1e-8:
				# 꼭짓점(극·뾰족한 끝)에서는 조금 안쪽의 법선을 쓴다.
				var vn := v + (0.02 if v < 0.5 else -0.02)
				var un := u + (0.02 if u < 0.5 else -0.02)
				n = _surf_normal(f, u, vn, e)
				if not n.is_finite() or n.length_squared() < 1e-8:
					n = _surf_normal(f, un, v, e)
				if not n.is_finite() or n.length_squared() < 1e-8:
					n = _surf_normal(f, un, vn, e)
				if not n.is_finite() or n.length_squared() < 1e-8:
					n = Vector3.UP
			if flip:
				n = -n
			prow.append(xf * p)
			nrow.append((nb * n).normalized())
			crow.append(col_fn.call(u, v) as Color if col_fn.is_valid() else col)
		pts.append(prow)
		nrm.append(nrow)
		cols.append(crow)
	for j in nv:
		var p0: Array[Vector3] = pts[j]
		var p1: Array[Vector3] = pts[j + 1]
		var n0: Array[Vector3] = nrm[j]
		var n1: Array[Vector3] = nrm[j + 1]
		var c0: Array[Color] = cols[j]
		var c1: Array[Color] = cols[j + 1]
		for i in nu:
			# 넓이가 없는 삼각형(극에 모인 칸)은 건너뛴다.
			if (p0[i + 1] - p0[i]).cross(p1[i + 1] - p0[i]).length_squared() > 1e-16:
				tri(st, p0[i], p0[i + 1], p1[i + 1], n0[i], n0[i + 1], n1[i + 1], c0[i], c0[i + 1], c1[i + 1])
			if (p1[i + 1] - p0[i]).cross(p1[i] - p0[i]).length_squared() > 1e-16:
				tri(st, p0[i], p1[i + 1], p1[i], n0[i], n1[i + 1], n1[i], c0[i], c1[i + 1], c1[i])


static func _surf_normal(f: Callable, u: float, v: float, e: float) -> Vector3:
	var pu0: Vector3 = f.call(u - e, v)
	var pu1: Vector3 = f.call(u + e, v)
	var pv0: Vector3 = f.call(u, v - e)
	var pv1: Vector3 = f.call(u, v + e)
	# 작은 물건(몇 cm)에서도 퇴화로 잘못 보지 않게 두 미분을 먼저 단위 길이로 맞춘다.
	var du := pu1 - pu0
	var dv := pv1 - pv0
	if du.length_squared() < 1e-24 or dv.length_squared() < 1e-24:
		return Vector3.ZERO
	return du.normalized().cross(dv.normalized())


## 회전체(축 = 지역 Y). prof는 [반지름, 높이] 점들. 매끈하게 잇는다(점마다 한 줄).
## 법선은 바깥(반지름이 커지는 쪽)을 보도록 둔다. 축 위의 점(반지름 0)으로 끝을 닫을 수 있다.
static func lathe(st: SurfaceTool, xf: Transform3D, prof: Array[Vector2], segs: int, col: Color,
		col_fn: Callable = Callable()) -> void:
	var count := prof.size()
	var at := func(v: float) -> Vector2:
		var x := clampf(v, 0.0, 1.0) * float(count - 1)
		var k := mini(int(x), count - 2)
		return prof[k].lerp(prof[k + 1], x - float(k))
	var f := func(u: float, v: float) -> Vector3:
		var q: Vector2 = at.call(v)
		var a := TAU * u
		return Vector3(cos(a) * q.x, q.y, sin(a) * q.x)
	# 법선이 바깥을 보게: 높이가 올라가는 쪽으로 그린 면은 미분 외적이 안쪽을 본다.
	var rising := prof[count - 1].y >= prof[0].y
	surf(st, xf, f, segs, count - 1, col, col_fn, rising)


## 모서리가 또렷한 회전체(쇠붙이): 마디마다 따로 그려 법선이 꺾인다. 법선은 걷는 방향의 왼쪽(-dy, dr).
## 축을 따라 올라가며 바깥 둘레를 그릴 때는 sign = -1(오른쪽), 구멍 벽처럼 안쪽을 볼 때는 sign = 1.
static func lathe_hard(st: SurfaceTool, xf: Transform3D, prof: Array[Vector2], segs: int, col: Color, sign: float = -1.0,
		col_fn: Callable = Callable()) -> void:
	var nb := xf.basis.inverse().transposed()
	for k in prof.size() - 1:
		var p0 := prof[k]
		var p1 := prof[k + 1]
		var d := p1 - p0
		if d.length_squared() < 1e-12:
			continue
		var n2 := Vector2(-d.y, d.x).normalized() * sign
		for i in segs:
			var a0 := TAU * float(i) / float(segs)
			var a1 := TAU * float(i + 1) / float(segs)
			var r0 := Vector3(cos(a0), 0.0, sin(a0))
			var r1 := Vector3(cos(a1), 0.0, sin(a1))
			var q00 := xf * (r0 * p0.x + Vector3.UP * p0.y)
			var q01 := xf * (r1 * p0.x + Vector3.UP * p0.y)
			var q10 := xf * (r0 * p1.x + Vector3.UP * p1.y)
			var q11 := xf * (r1 * p1.x + Vector3.UP * p1.y)
			var na := (nb * (r0 * n2.x + Vector3.UP * n2.y)).normalized()
			var nn := (nb * (r1 * n2.x + Vector3.UP * n2.y)).normalized()
			var c0 := col_fn.call(float(i) / float(segs), float(k) / float(prof.size() - 1)) as Color if col_fn.is_valid() else col
			if p0.x > 1e-6:
				tri(st, q00, q01, q11, na, nn, nn, c0, c0, c0)
			if p1.x > 1e-6:
				tri(st, q00, q11, q10, na, nn, na, c0, c0, c0)


## 굵기가 바뀌는 관(뿔·핏줄·끈): points를 따라 원을 쓸어 만든다. closed면 고리. 끝은 반지름 0이면 뾰족하게 닫히고,
## caps면 끝을 원판으로 막는다(cap_col: 자른 면의 색).
static func tube(st: SurfaceTool, xf: Transform3D, points: Array[Vector3], radii: Array[float], sides: int, col: Color,
		closed: bool = false, caps: bool = false, cap_col: Color = Color(0, 0, 0, 0), col_fn: Callable = Callable()) -> void:
	var count := points.size()
	if count < 2:
		return
	var nb := xf.basis.inverse().transposed()
	# 비틀림이 적은 틀(앞 고리의 옆 방향을 이어 받는다)
	var rings: Array = []
	var normals: Array = []
	var side := Vector3.ZERO
	for k in count:
		var prev := points[(k - 1 + count) % count] if closed or k > 0 else points[k]
		var next := points[(k + 1) % count] if closed or k < count - 1 else points[k]
		var axis := (next - prev).normalized()
		if side == Vector3.ZERO:
			side = axis.cross(Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
		else:
			side = (side - axis * side.dot(axis)).normalized()
		var fwd := axis.cross(side).normalized()
		var ring: Array[Vector3] = []
		var nr: Array[Vector3] = []
		var cr: Array[Color] = []
		for i in sides:
			var a := TAU * float(i) / float(sides)
			var d := side * cos(a) + fwd * sin(a)
			ring.append(xf * (points[k] + d * radii[k]))
			nr.append((nb * d).normalized())
		rings.append(ring)
		normals.append(nr)
	var colors: Array[Color] = []
	for k in count:
		colors.append(col_fn.call(float(k) / float(count - 1)) as Color if col_fn.is_valid() else col)
	var last := count if closed else count - 1
	for k in last:
		var k1 := (k + 1) % count
		var ra: Array[Vector3] = rings[k]
		var rb: Array[Vector3] = rings[k1]
		var na: Array[Vector3] = normals[k]
		var nb2: Array[Vector3] = normals[k1]
		for i in sides:
			var i1 := (i + 1) % sides
			if radii[k] > 1e-6:
				tri(st, ra[i], ra[i1], rb[i], na[i], na[i1], nb2[i], colors[k], colors[k], colors[k1])
			if radii[k1] > 1e-6:
				tri(st, ra[i1], rb[i1], rb[i], na[i1], nb2[i1], nb2[i], colors[k], colors[k1], colors[k1])
	if caps and not closed:
		var cc := cap_col if cap_col.a > 0.0 else col
		for end in [0, count - 1]:
			var e: int = end
			if radii[e] <= 1e-6:
				continue
			var dir := (points[e] - points[1 if e == 0 else count - 2]).normalized()
			var n := (nb * dir).normalized()
			var c := xf * points[e]
			var ring: Array[Vector3] = rings[e]
			for i in sides:
				tri(st, c, ring[i], ring[(i + 1) % sides], n, n, n, cc, cc, cc)


## 울퉁불퉁한 덩어리(살·열매·핵): 반지름 r(축마다), 잡음 크기 rough, seed로 모양이 정해진다.
## 바닥 아래(flat_bottom × r.y보다 아래)는 평평하게 눌린다. shape_fn(방향) → 반지름 배율을 더 줄 수 있다.
static func blob(st: SurfaceTool, xf: Transform3D, r: Vector3, rough: float, seed: float, col: Color,
		col_fn: Callable = Callable(), flat_bottom: float = -2.0, nu: int = 16, nv: int = 10,
		shape_fn: Callable = Callable()) -> void:
	var f := func(u: float, v: float) -> Vector3:
		return blob_point(u, v, r, rough, seed, flat_bottom, shape_fn)
	surf(st, xf, f, nu, nv, col, col_fn, true)


## 덩어리 겉의 한 점(u: 경도 0~1, v: 위도 0 아래 ~ 1 위). 핏줄처럼 겉에 붙는 것을 놓을 때도 쓴다.
static func blob_point(u: float, v: float, r: Vector3, rough: float, seed: float, flat_bottom: float = -2.0,
		shape_fn: Callable = Callable()) -> Vector3:
	var lon := TAU * u
	var lat := PI * (clampf(v, 0.0, 1.0) - 0.5)
	var d := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
	var k := 1.0 + rough * noise3(d * 1.7, seed)
	if shape_fn.is_valid():
		k *= float(shape_fn.call(d))
	var p := d * r * k
	if p.y < flat_bottom * r.y:
		p.y = flat_bottom * r.y + (p.y - flat_bottom * r.y) * 0.05
	return p


## 부드러운 잡음(-1~1쯤). 같은 seed면 같은 모양.
static func noise3(p: Vector3, seed: float) -> float:
	return 0.55 * sin(p.x * 3.1 + seed) * sin(p.y * 2.7 + seed * 1.7) * sin(p.z * 3.3 + seed * 0.6) \
		+ 0.3 * sin(p.x * 6.3 - p.z * 5.1 + seed * 2.3) * cos(p.y * 5.7 + seed * 0.4) \
		+ 0.15 * sin(p.x * 11.0 + p.y * 9.0 + p.z * 13.0 + seed * 3.1)


## 다각형(XZ 평면)을 y0~y1로 세운 판(톱니바퀴·회로판·탄창). 윗면·옆면을 그리고 bottom이면 밑면도 그린다.
## 각진 모서리(면마다 법선). top_col_fn(점) → 윗면 색을 줄 수 있다.
static func extrude(st: SurfaceTool, xf: Transform3D, outline: PackedVector2Array, y0: float, y1: float, col: Color,
		side_col: Color, bottom: bool = false, top_col_fn: Callable = Callable()) -> void:
	var nb := xf.basis.inverse().transposed()
	var idx := Geometry2D.triangulate_polygon(outline)
	var up := (nb * Vector3.UP).normalized()
	for t in idx.size() / 3:
		var a := outline[idx[t * 3]]
		var b := outline[idx[t * 3 + 1]]
		var c := outline[idx[t * 3 + 2]]
		var pa := Vector3(a.x, y1, a.y)
		var pb := Vector3(b.x, y1, b.y)
		var pc := Vector3(c.x, y1, c.y)
		var ca := top_col_fn.call(pa) as Color if top_col_fn.is_valid() else col
		var cb := top_col_fn.call(pb) as Color if top_col_fn.is_valid() else col
		var cc := top_col_fn.call(pc) as Color if top_col_fn.is_valid() else col
		tri(st, xf * pa, xf * pb, xf * pc, up, up, up, ca, cb, cc)
		if bottom:
			var dn := -up
			tri(st, xf * Vector3(a.x, y0, a.y), xf * Vector3(b.x, y0, b.y), xf * Vector3(c.x, y0, c.y), dn, dn, dn,
				side_col, side_col, side_col)
	# 옆면: 다각형이 시계 방향이든 반대든 바깥을 보게 한다.
	var area := 0.0
	var n := outline.size()
	for i in n:
		var p := outline[i]
		var q := outline[(i + 1) % n]
		area += p.x * q.y - q.x * p.y
	var s := 1.0 if area > 0.0 else -1.0
	for i in n:
		var p := outline[i]
		var q := outline[(i + 1) % n]
		var e := q - p
		if e.length_squared() < 1e-12:
			continue
		var out2 := Vector2(e.y, -e.x).normalized() * s
		var out := (nb * Vector3(out2.x, 0.0, out2.y)).normalized()
		var a0 := xf * Vector3(p.x, y0, p.y)
		var a1 := xf * Vector3(q.x, y0, q.y)
		var b0 := xf * Vector3(p.x, y1, p.y)
		var b1 := xf * Vector3(q.x, y1, q.y)
		tri(st, a0, a1, b1, out, out, out, side_col, side_col, side_col)
		tri(st, a0, b1, b0, out, out, out, side_col, side_col, side_col)


## 이음매 없는 0~1 무늬(띠·결)
static func band(x: float, lo: float, hi: float, soft: float = 0.01) -> float:
	return smoothstep(lo - soft, lo + soft, x) * (1.0 - smoothstep(hi - soft, hi + soft, x))


## 음영 색(회색): 물들이는 칸의 정점 색
static func grey(k: float) -> Color:
	return Color(k, k, k)


# --- 땅에 놓인 모습 ---

## 땅에 놓인 전리품의 보이는 모습: 모양(땅의 기울기에 맞춰 눕는다) + 낮고 옅은 빛기둥 + 가까이서 보이는 이름표.
## tier가 0 이상이면 등급 색으로 빛기둥·이름표가 움직인다(전설부터 숨 쉬듯). pulse면 모양이 심장처럼 뛰고 빛이 함께 뛴다.
class View extends Node3D:
	var model: Node3D
	var beam: MeshInstance3D
	var label: Label3D
	var light: OmniLight3D
	## 형태(MaterialLoot.Form 또는 SupplyLoot의 모양 번호들)
	var form: int = -1
	var shapes: Array[int] = []
	var tier: int = -1
	var pulse: bool = false
	var _beam_mat: StandardMaterial3D
	var _alpha: float = 0.15
	var _color: Color = Color.WHITE
	var _t: float = 0.0
	var _light_energy: float = 0.0

	## model: 모양(원점 = 바닥 가운데). text: 이름표. color: 빛기둥·이름표 색. beam: [높이, 아래 반지름, 투명도].
	func setup(model_node: Node3D, text: String, color: Color, beam_spec: Vector3, label_y: float, item_tier: int = -1) -> void:
		name = "LootView"
		model = model_node
		model.name = "Model"
		model.rotation.y = randf() * TAU
		add_child(LootMesh.scaled_holder(model))
		tier = item_tier
		_color = color
		_alpha = beam_spec.z
		_t = randf() * 10.0
		beam = MeshInstance3D.new()
		beam.name = "Beam"
		var cm := CylinderMesh.new()
		cm.top_radius = 0.012
		cm.bottom_radius = beam_spec.y
		cm.height = beam_spec.x
		cm.radial_segments = 10
		cm.rings = 1
		beam.mesh = cm
		_beam_mat = StandardMaterial3D.new()
		_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_beam_mat.albedo_color = Color(color, _alpha)
		beam.material_override = _beam_mat
		beam.position = Vector3(0.0, beam_spec.x * 0.5, 0.0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
		label = Label3D.new()
		label.name = "Label"
		label.text = text
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 30
		label.pixel_size = 0.004
		label.outline_size = 8
		label.modulate = color.lightened(0.15)
		label.position = Vector3(0.0, label_y, 0.0)
		label.visible = false
		add_child(label)

	## 속에서 빛나는 것(핵): 그 색의 작은 빛을 단다.
	func add_glow(color: Color, energy: float, range_m: float, height: float) -> void:
		light = OmniLight3D.new()
		light.name = "Glow"
		light.light_color = color
		light.light_energy = energy
		light.omni_range = range_m
		light.shadow_enabled = false
		light.position = Vector3(0.0, height, 0.0)
		_light_energy = energy
		add_child(light)

	## 땅의 기울기(법선)에 맞춰 모양을 눕힌다. 빛기둥·이름표는 곧게 둔다.
	func rest_on(normal: Vector3) -> void:
		if model == null or normal.length_squared() < 0.0001:
			return
		var n := normal.normalized()
		if n.y < 0.5:
			n = Vector3.UP
		var yaw := model.rotation.y
		var s := model.scale
		model.basis = Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, yaw)
		model.scale = s

	## 심장 박동(두 번 뛰고 쉰다): 0~1
	static func heartbeat(t: float) -> float:
		var ph := fposmod(t, 1.4)
		return exp(-pow((ph - 0.1) / 0.06, 2.0)) + 0.6 * exp(-pow((ph - 0.36) / 0.07, 2.0))

	func _process(delta: float) -> void:
		_t += delta
		var col := _color
		if tier >= 0 and ItemRarity.fx_of(tier) != ItemRarity.Fx.NONE:
			col = ItemRarity.animated_color(tier, _t)
			label.modulate = col.lightened(0.15)
		if _beam_mat:
			var a := _alpha * (0.75 + 0.25 * sin(_t * 2.2))
			_beam_mat.albedo_color = Color(col, a)
		if pulse and model:
			var beat := heartbeat(_t)
			var k := 1.0 + 0.035 * beat
			var yaw_basis := model.basis.orthonormalized()
			model.basis = yaw_basis.scaled(Vector3(k, k, k))
			if light:
				light.light_energy = _light_energy * (0.55 + 0.6 * beat)
		if label and is_inside_tree():
			var cam: Camera3D = get_viewport().get_camera_3d()
			label.visible = cam != null and cam.global_position.distance_to(global_position) < LootMesh.LABEL_RANGE
