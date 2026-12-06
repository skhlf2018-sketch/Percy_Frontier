class_name CactusFace
extends RefCounted
## 깨어난 선인장 괴물의 얼굴 부품(CactusMimic이 눈·입 자리에 붙이고, 선인장인 척할 때는 숨긴다).
## - 눈: 줄기에 파인 어두운 눈구멍 안에서 호박빛으로 빛나는 눈, 세로로 갈라진 검은 동공, 안쪽으로 기운 성난 눈두덩
## - 입: 줄기를 가로로 찢은 듯한 어두운 입, 위아래로 엇갈린 가시 이빨
## 원점은 부품 자리(소켓), 앞은 -Z. scale은 모델 크기에 맞춘 배율.

static var _mats: Dictionary = {}


static func clear_cache() -> void:
	_mats.clear()


static func _vertex_mat(unshaded: bool) -> StandardMaterial3D:
	var key := "u" if unshaded else "s"
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.6
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m


## 눈 하나. side: -1 왼쪽, 1 오른쪽(눈두덩이 안쪽 아래로 기운다)
static func eye(color: Color, scale: float, side: float) -> Node3D:
	var root := Node3D.new()
	root.name = "CactusEye"
	# 눈구멍: 어두운 납작한 둥근 판
	var sock := MeshKit.Builder.new()
	scale *= 0.75
	_ellipse(sock, Vector3(0, 0, 0.012), Vector2(0.085, 0.06) * scale, Color(0.06, 0.09, 0.05), 14)
	# 성난 눈두덩: 안쪽이 낮게 기운 짙은 띠
	var brow := Basis(Vector3.BACK, side * 0.45)
	sock.box(Vector3(0, 0.06, -0.01) * scale, Vector3(0.15, 0.03, 0.04) * scale, Color(0.12, 0.2, 0.1), brow)
	var sm := MeshInstance3D.new()
	sm.mesh = sock.commit()
	sm.material_override = _vertex_mat(false)
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sm)
	# 빛나는 눈알과 세로 동공
	var glow := MeshKit.Builder.new()
	_ellipse(glow, Vector3(0, -0.004, -0.004), Vector2(0.055, 0.04) * scale, color, 14)
	_ellipse(glow, Vector3(0, -0.004, -0.008), Vector2(0.012, 0.034) * scale, Color(0.05, 0.02, 0.0), 8)
	_ellipse(glow, Vector3(-0.02 * scale, 0.012 * scale, -0.009), Vector2(0.008, 0.008) * scale, Color(1.0, 0.98, 0.85), 6)
	var gm := MeshInstance3D.new()
	gm.mesh = glow.commit()
	gm.material_override = _vertex_mat(true)
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(gm)
	return root


## 입: 가로로 긴 어두운 구멍과 위아래 가시 이빨
static func mouth(scale: float) -> Node3D:
	var b := MeshKit.Builder.new()
	_ellipse(b, Vector3(0, 0, 0.005), Vector2(0.13, 0.045) * scale, Color(0.08, 0.03, 0.02), 16)
	_ellipse(b, Vector3(0, -0.008, 0.0), Vector2(0.1, 0.022) * scale, Color(0.35, 0.06, 0.05), 12)
	for i in 5:
		var x := (float(i) - 2.0) * 0.045 * scale
		var up := 0.04 * scale
		b.tri(Vector3(x - 0.012 * scale, up, -0.004), Vector3(x + 0.012 * scale, up, -0.004), Vector3(x, up - 0.035 * scale, -0.006),
			Color(0.95, 0.9, 0.72), Vector3.FORWARD)
		if i < 4:
			var xb := x + 0.022 * scale
			b.tri(Vector3(xb - 0.011 * scale, -up, -0.004), Vector3(xb + 0.011 * scale, -up, -0.004), Vector3(xb, -up + 0.03 * scale, -0.006),
				Color(0.92, 0.86, 0.68), Vector3.FORWARD)
	var mi := MeshInstance3D.new()
	mi.name = "CactusMouth"
	mi.mesh = b.commit()
	mi.material_override = _vertex_mat(false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 앞(-Z)을 보는 납작한 타원(부채꼴 삼각형)
static func _ellipse(b: MeshKit.Builder, c: Vector3, r: Vector2, col: Color, sides: int) -> void:
	for i in sides:
		var a0 := TAU * float(i) / sides
		var a1 := TAU * float(i + 1) / sides
		b.tri(c, c + Vector3(cos(a0) * r.x, sin(a0) * r.y, 0), c + Vector3(cos(a1) * r.x, sin(a1) * r.y, 0), col, Vector3.FORWARD)
