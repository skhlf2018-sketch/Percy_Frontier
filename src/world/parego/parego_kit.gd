class_name ParegoKit
extends RefCounted
## 5지역 「파레고」의 블록 공용 도구(기획서 §23.1 사실적 재질과 조명): 반들한 플라스틱 재질과 블록(돌기 달린 상자) 조립기.
## - 블록 크기: 돌기 간격 U(0.8m), 블록 높이 BRICK_H(0.96m = 판 세 장), 판 높이 PLATE_H(0.32m). 모든 블록은 돌기 격자에 맞춰 놓는다.
## - 블록 모서리는 조금 깎여(BEVEL) 빛을 받고, 돌기는 둥근 원기둥이다(윗면 가장자리의 법선을 기울여 둥근 모서리처럼 빛난다).
##   돌기에는 아무 글자·무늬도 새기지 않는다(오리지널 블록).
## - 큰 덩어리(가장자리 산 등)는 상자에 셰이더로 쌓은 줄과 돌기를 그린다(parego_studded).
## 색은 sRGB로 적고 재질은 vertex_color_is_srgb를 켠다(CLAUDE.md). 재질은 한 번 만들어 모두 나눠 쓴다.

const U := 0.8
const BRICK_H := 0.96
const PLATE_H := 0.32
const STUD_R := 0.24
const STUD_H := 0.17
const BEVEL := 0.03
## 돌기를 빼는 LOD 기준(모서리 길이, m): 멀리서 돌기가 이보다 작게 보이면 돌기 없는 삼각형 목록을 쓴다.
const STUD_LOD_EDGE := 0.15
const STUDDED_SHADER := preload("res://assets/shaders/parego_studded.gdshader")

## 장난감 블록 색(sRGB)
const RED := Color(0.8, 0.09, 0.07)
const YELLOW := Color(0.98, 0.77, 0.05)
const BLUE := Color(0.06, 0.33, 0.74)
const GREEN := Color(0.12, 0.52, 0.2)
const LIME := Color(0.6, 0.78, 0.13)
const DARK_GREEN := Color(0.07, 0.32, 0.14)
const ORANGE := Color(0.96, 0.46, 0.06)
const WHITE := Color(0.93, 0.93, 0.9)
const BLACK := Color(0.07, 0.07, 0.08)
const BROWN := Color(0.42, 0.24, 0.11)
const DARK_BROWN := Color(0.26, 0.15, 0.08)
const TAN := Color(0.86, 0.75, 0.53)
const GREY := Color(0.6, 0.62, 0.64)
const DARK_GREY := Color(0.32, 0.34, 0.37)
const PINK := Color(0.96, 0.52, 0.72)
const PURPLE := Color(0.46, 0.24, 0.64)
const AZURE := Color(0.32, 0.7, 0.93)
const PALETTE: Array[Color] = [RED, YELLOW, BLUE, GREEN, ORANGE, WHITE, LIME, AZURE, PINK, PURPLE]
const RAINBOW: Array[Color] = [RED, ORANGE, YELLOW, LIME, GREEN, AZURE, BLUE, PURPLE]
## 빛나는 블록(정점 색을 그대로 빛낸다)
const GLOW_CODE := """shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float energy = 2.2;
vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
void fragment() {
	ALBEDO = srgb_to_linear(COLOR.rgb) * energy;
}
"""

static var _plastic: StandardMaterial3D
static var _clear: Dictionary = {}
static var _studded: ShaderMaterial
static var _glow: ShaderMaterial


static func clear_cache() -> void:
	_plastic = null
	_clear.clear()
	_studded = null
	_glow = null


## 반들한 플라스틱(정점 색). 맨들한 겉칠(클리어코트)에 빛이 또렷하게 맺히고, 아주 옅은 결이 반사를 조금 흐트러뜨린다.
static func plastic_material() -> StandardMaterial3D:
	if _plastic == null:
		_plastic = make_plastic(0.3)
	return _plastic


static func make_plastic(roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = Color.WHITE
	m.roughness = roughness
	m.metallic_specular = 0.45
	m.clearcoat_enabled = true
	m.clearcoat = 0.22
	m.clearcoat_roughness = 0.18
	m.normal_enabled = true
	m.normal_texture = CreatureMaterials.normal_texture(&"skin")
	m.normal_scale = 0.06
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.7, 0.7, 0.7)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## 투명 플라스틱(창, 물 블록): 빛깔마다 하나
static func clear_material(tint: Color, alpha: float = 0.45) -> StandardMaterial3D:
	var key := "%s_%.2f" % [tint.to_html(false), alpha]
	if _clear.has(key):
		return _clear[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tint, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic_specular = 0.8
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.05
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_clear[key] = m
	return m


## 큰 블록 덩어리(쌓은 줄과 윗면 돌기를 셰이더로 그린다)
static func studded_material() -> ShaderMaterial:
	if _studded == null:
		_studded = ShaderMaterial.new()
		_studded.shader = STUDDED_SHADER
		_studded.set_shader_parameter(&"stud_pitch", U)
		_studded.set_shader_parameter(&"brick_height", BRICK_H)
	return _studded


## 빛나는 블록(등불·눈): 정점 색이 그대로 빛난다
static func glow_material() -> ShaderMaterial:
	if _glow == null:
		var sh := Shader.new()
		sh.code = GLOW_CODE
		_glow = ShaderMaterial.new()
		_glow.shader = sh
	return _glow


## node 아래의 모든 메시(글자·빛 알갱이 빼고)를 반들한 플라스틱으로 바꾼다(장난감처럼 보이게). 바꾼 수를 돌려준다.
static func make_plastic_toy(node: Node) -> int:
	var n := 0
	for g in node.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		if mi.material_override is ShaderMaterial:
			continue
		var cur := mi.material_override as StandardMaterial3D
		if cur and (cur.emission_enabled or cur.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED):
			continue
		mi.material_override = plastic_material()
		n += 1
	return n


## 블록 조립기: 블록(상자 + 윗면 돌기)을 모아 메시 하나로 만든다. 돌기는 따로 모아 멀리서는 빼는 LOD를 단다.
class Bricks:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var body_idx := PackedInt32Array()
	var stud_idx := PackedInt32Array()
	var stud_sides: int = 10
	## 놓은 블록 수·돌기 수
	var bricks: int = 0
	var studs: int = 0

	## 블록 하나: 바닥 귀퉁이(최소 x, 바닥 y, 최소 z)에서 nx × nz 칸, 높이 h.
	## studs가 참이면 윗면에 돌기(hide 사각형 안의 돌기는 위의 블록에 가려 빼고 만든다).
	func brick(corner: Vector3, nx: int, nz: int, h: float, col: Color, with_studs: bool = true, hide := Rect2()) -> void:
		var size := Vector3(nx * ParegoKit.U, h, nz * ParegoKit.U)
		var center := corner + size * 0.5
		box(center, size - Vector3(0.012, 0.0, 0.012), col)
		bricks += 1
		if not with_studs:
			return
		for iz in nz:
			for ix in nx:
				var sp := Vector3(corner.x + (ix + 0.5) * ParegoKit.U, corner.y + h, corner.z + (iz + 0.5) * ParegoKit.U)
				if hide.size != Vector2.ZERO and hide.has_point(Vector2(sp.x, sp.z)):
					continue
				stud(sp, col)

	## 가운데 c(바닥 가운데가 아니라 상자 가운데), 칸 수로 블록 하나(돌기 포함)
	func brick_at(c: Vector2, y: float, nx: int, nz: int, h: float, col: Color, with_studs: bool = true, hide := Rect2()) -> void:
		brick(Vector3(c.x - nx * ParegoKit.U * 0.5, y, c.y - nz * ParegoKit.U * 0.5), nx, nz, h, col, with_studs, hide)

	## 모서리를 깎은 상자(돌기 없음). basis로 돌릴 수 있다.
	func box(center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
		var h := size * 0.5
		var r := minf(ParegoKit.BEVEL, minf(h.x, minf(h.y, h.z)) * 0.5)
		var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
		for a in 3:
			var b := (a + 1) % 3
			var c := (a + 2) % 3
			for sgn: float in [-1.0, 1.0]:
				var n := axes[a] * sgn
				var pts: Array[Vector3] = []
				for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					pts.append(center + basis * (n * h[a] + axes[b] * q.x * (h[b] - r) + axes[c] * q.y * (h[c] - r)))
				var shade := 0.8 if (a == 1 and sgn < 0.0) else 1.0
				_quad(pts, basis * n, Color(col.r * shade, col.g * shade, col.b * shade), body_idx)
		if r <= 0.0:
			return
		# 모서리 띠(12개)와 꼭짓점 삼각형(8개)
		for a in 3:
			var b := (a + 1) % 3
			var c := (a + 2) % 3
			for sa: float in [-1.0, 1.0]:
				for sb: float in [-1.0, 1.0]:
					var p0 := axes[a] * sa * h[a] + axes[b] * sb * (h[b] - r) + axes[c] * -(h[c] - r)
					var p1 := axes[a] * sa * h[a] + axes[b] * sb * (h[b] - r) + axes[c] * (h[c] - r)
					var p2 := axes[a] * sa * (h[a] - r) + axes[b] * sb * h[b] + axes[c] * (h[c] - r)
					var p3 := axes[a] * sa * (h[a] - r) + axes[b] * sb * h[b] + axes[c] * -(h[c] - r)
					var nl := (axes[a] * sa + axes[b] * sb).normalized()
					var bottom := (a == 1 and sa < 0.0) or (b == 1 and sb < 0.0)
					var shade := 0.88 if bottom else 1.02
					_quad([center + basis * p0, center + basis * p1, center + basis * p2, center + basis * p3], basis * nl,
						Color(col.r * shade, col.g * shade, col.b * shade), body_idx)
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var q0 := center + basis * Vector3(sx * h.x, sy * (h.y - r), sz * (h.z - r))
					var q1 := center + basis * Vector3(sx * (h.x - r), sy * h.y, sz * (h.z - r))
					var q2 := center + basis * Vector3(sx * (h.x - r), sy * (h.y - r), sz * h.z)
					var nl := (basis * Vector3(sx, sy, sz)).normalized()
					var base := verts.size()
					for p: Vector3 in [q0, q1, q2]:
						verts.append(p)
						normals.append(nl)
						colors.append(col)
					_tri(base, base + 1, base + 2, nl, body_idx)

	## 돌기 하나: 바닥 가운데 bottom에서 위로 선 둥근 원기둥(윗면 가장자리 법선을 기울여 둥근 모서리처럼 빛난다)
	func stud(bottom: Vector3, col: Color, basis := Basis.IDENTITY, radius: float = ParegoKit.STUD_R, height: float = ParegoKit.STUD_H) -> void:
		studs += 1
		var up := (basis * Vector3.UP).normalized()
		var sx := (basis * Vector3.RIGHT).normalized()
		var sz := (basis * Vector3.BACK).normalized()
		var top := bottom + up * height
		var n := stud_sides
		var base := verts.size()
		# 옆면: 아래 고리(바깥 법선)와 위 고리(조금 위로 기운 법선)
		for i in n:
			var ang := TAU * float(i) / float(n)
			var radial := sx * cos(ang) + sz * sin(ang)
			verts.append(bottom + radial * radius)
			normals.append(radial)
			colors.append(Color(col.r * 0.92, col.g * 0.92, col.b * 0.92))
			verts.append(top + radial * radius)
			normals.append((radial + up * 0.35).normalized())
			colors.append(col)
		for i in n:
			var k := (i + 1) % n
			var a := base + i * 2
			var b := base + k * 2
			var outward := (verts[a] + verts[b]) * 0.5 - bottom
			_tri(a, b, a + 1, outward, stud_idx)
			_tri(b, b + 1, a + 1, outward, stud_idx)
		# 윗면: 가운데는 곧게 위, 가장자리는 바깥으로 기울어 둥근 모서리처럼 빛난다.
		var cap := verts.size()
		verts.append(top)
		normals.append(up)
		colors.append(col)
		for i in n:
			var ang := TAU * float(i) / float(n)
			var radial := sx * cos(ang) + sz * sin(ang)
			verts.append(top + radial * radius)
			normals.append((up + radial * 0.45).normalized())
			colors.append(col)
		for i in n:
			_tri(cap, cap + 1 + i, cap + 1 + (i + 1) % n, up, stud_idx)

	## 네 점(같은 법선)을 사각형 둘로
	func _quad(pts: Array, n: Vector3, col: Color, list: PackedInt32Array) -> void:
		var base := verts.size()
		for p: Vector3 in pts:
			verts.append(p)
			normals.append(n)
			colors.append(col)
		_tri(base, base + 1, base + 2, n, list)
		_tri(base, base + 2, base + 3, n, list)

	## 앞면이 outward 쪽을 보도록 감는 방향을 맞춘다(고도: (c-a)×(b-a)가 바깥).
	func _tri(a: int, b: int, c: int, outward: Vector3, list: PackedInt32Array) -> void:
		var n := (verts[c] - verts[a]).cross(verts[b] - verts[a])
		if n.dot(outward) < 0.0:
			list.append_array([a, c, b])
		else:
			list.append_array([a, b, c])

	func is_empty() -> bool:
		return body_idx.is_empty() and stud_idx.is_empty()

	func triangle_count() -> int:
		return (body_idx.size() + stud_idx.size()) / 3

	## 메시로 만든다. 돌기가 있으면 돌기를 뺀 LOD를 단다(멀리서는 블록 몸만 그린다).
	func commit() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		var all := body_idx.duplicate()
		all.append_array(stud_idx)
		arrays[Mesh.ARRAY_INDEX] = all
		var lods := {}
		if not stud_idx.is_empty() and not body_idx.is_empty():
			lods[ParegoKit.STUD_LOD_EDGE] = body_idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		return mesh
