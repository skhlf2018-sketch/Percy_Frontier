class_name CityKit
extends RefCounted
## 포르스 시티(4지역)의 공용 재질과 조립 도구: 고층 건물 벽(창이 나는 셰이더), 네온(정점 색이 그대로 빛난다),
## 홀로그램, 짙은 강철 판. 재질은 한 번 만들어 모두 나눠 쓴다(밤의 정도는 set_night 한 곳에서 넣는다).

const BUILDING_SHADER := preload("res://assets/shaders/city_building.gdshader")
const HOLOGRAM_SHADER := preload("res://assets/shaders/hologram.gdshader")
## 네온: 정점 색(sRGB)을 선형으로 바꿔 energy배로 빛낸다(1보다 밝아 번짐 효과가 생긴다). 낮에는 조금 어둡다.
const NEON_CODE := """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float energy = 2.5;
uniform float flicker = 0.0;
vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float f = 1.0 - flicker * step(0.97, fract(sin(floor(TIME * 8.0) + floor(wp.x * 0.1) * 13.0) * 4375.5));
	ALBEDO = srgb_to_linear(COLOR.rgb) * energy * f;
}
"""

## 네온 간판 빛깔(분홍·청록·노랑·보라·주황·초록)
const NEON_COLORS: Array[Color] = [Color(1.0, 0.25, 0.7), Color(0.2, 0.95, 1.0), Color(1.0, 0.85, 0.2), Color(0.65, 0.35, 1.0),
	Color(1.0, 0.5, 0.15), Color(0.35, 1.0, 0.5)]
## 간판 글자(쉬운 말)
const SIGN_WORDS: Array[String] = ["로봇 수리", "충전소", "24시 편의점", "라멘", "게임 센터", "부품 가게", "네온 카페", "홀로 극장",
	"배달 센터", "고철 삽니다", "포르스 은행", "전기 목욕탕", "드론 학원", "우주 떡볶이", "기계 병원", "빛나는 신발"]

static var _building: ShaderMaterial
static var _neon: ShaderMaterial
static var _metal: StandardMaterial3D
static var _holo: Dictionary = {}


static func clear_cache() -> void:
	_building = null
	_neon = null
	_metal = null
	_holo.clear()


static func building_material() -> ShaderMaterial:
	if _building == null:
		_building = ShaderMaterial.new()
		_building.shader = BUILDING_SHADER
		_building.set_shader_parameter(&"tex_detail", TerrainTextures.get_texture(&"rock"))
	return _building


static func neon_material() -> ShaderMaterial:
	if _neon == null:
		var sh := Shader.new()
		sh.code = NEON_CODE
		_neon = ShaderMaterial.new()
		_neon.shader = sh
	return _neon


## 홀로그램 재질(빛깔·세기마다 하나)
static func hologram_material(tint: Color, strength: float = 1.0, fill: float = 0.12) -> ShaderMaterial:
	var key := "%s_%.2f_%.2f" % [tint.to_html(false), strength, fill]
	if _holo.has(key):
		return _holo[key]
	var m := ShaderMaterial.new()
	m.shader = HOLOGRAM_SHADER
	m.set_shader_parameter(&"tint", tint)
	m.set_shader_parameter(&"strength", strength)
	m.set_shader_parameter(&"fill", fill)
	_holo[key] = m
	return m


## 짙은 강철 판(정점 색, 판 이음 홈 법선, 반들한 칠)
static func metal_material() -> StandardMaterial3D:
	if _metal == null:
		_metal = StandardMaterial3D.new()
		_metal.vertex_color_use_as_albedo = true
		_metal.vertex_color_is_srgb = true
		_metal.metallic = 0.65
		_metal.roughness = 0.42
		_metal.normal_enabled = true
		_metal.normal_texture = CreatureMaterials.normal_texture(&"panel")
		_metal.normal_scale = 0.8
		_metal.uv1_triplanar = true
		_metal.uv1_world_triplanar = true
		_metal.uv1_scale = Vector3(0.35, 0.35, 0.35)
		_metal.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _metal


## 밤의 정도(0..1): 건물 창불과 네온 밝기
static func set_night(amount: float) -> void:
	if _building:
		_building.set_shader_parameter(&"night", amount)
	if _neon:
		_neon.set_shader_parameter(&"energy", lerpf(1.3, 3.2, amount))


## 건물 벽 조립기: 면마다 UV(벽을 따라 m, 높이 m)와 UV2(건물 씨앗, 모양)를 적는다(city_building 셰이더가 창을 그린다).
class Facade:
	var st := SurfaceTool.new()
	var _empty := true

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	## 땅에 선 상자 하나(바닥 사각형 r, 높이 y0..y1, 바닥면 없음)
	func block(r: Rect2, y0: float, y1: float, col: Color, seed_v: float, style: int) -> void:
		_empty = false
		var x0 := r.position.x
		var x1 := r.end.x
		var z0 := r.position.y
		var z1 := r.end.y
		var uv2 := Vector2(seed_v, float(style))
		# 네 벽(바깥을 본다)
		_quad([Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1)], Vector3.BACK, x0, y0, col, uv2)
		_quad([Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0)], Vector3.FORWARD, -x1, y0, col, uv2)
		_quad([Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1)], Vector3.RIGHT, -z1, y0, col, uv2)
		_quad([Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0)], Vector3.LEFT, z0, y0, col, uv2)
		# 지붕
		_quad([Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0)], Vector3.UP, x0, z0, col, uv2, true)

	## 네 점(아래 왼쪽 → 아래 오른쪽 → 위 오른쪽 → 위 왼쪽, 바깥에서 볼 때)
	func _quad(p: Array, n: Vector3, u0: float, v0: float, col: Color, uv2: Vector2, roof: bool = false) -> void:
		var a: Vector3 = p[0]
		var b: Vector3 = p[1]
		var c: Vector3 = p[2]
		var d: Vector3 = p[3]
		var w := a.distance_to(b)
		var uvs: Array[Vector2]
		if roof:
			uvs = [Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z), Vector2(d.x, d.z)]
		else:
			var ua := absf(u0)
			uvs = [Vector2(ua, a.y), Vector2(ua + w, b.y), Vector2(ua + w, c.y), Vector2(ua, d.y)]
		var pts: Array[Vector3] = [a, b, c, a, c, d]
		var ids: Array[int] = [0, 1, 2, 0, 2, 3]
		# 바깥(n 쪽)에서 볼 때 앞면이 되도록 감는 방향을 맞춘다.
		var face := (b - a).cross(c - a)
		if face.dot(n) > 0.0:
			pts = [a, c, b, a, d, c]
			ids = [0, 2, 1, 0, 3, 2]
		for i in 6:
			st.set_normal(n)
			st.set_color(col)
			st.set_uv(uvs[ids[i]])
			st.set_uv2(uv2)
			st.add_vertex(pts[i])

	func is_empty() -> bool:
		return _empty

	func commit() -> ArrayMesh:
		return st.commit()
