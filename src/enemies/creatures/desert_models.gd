class_name DesertModels
extends RefCounted
## 2지역 세디아의 생물 모델(SpeciesModels가 모델 id로 부른다). 좌표: 앞 = -Z, 위 = +Y, 원점 = 몸 아래 땅.
## - 선인장 괴물 셋: 가만히 있으면 여느 선인장과 같은 실루엣(눈·입은 깨어날 때만 보이는 따로 붙인 부품이다)
##   가시 선인장(팔 든 기둥) · 통선인장(둥근 통) · 선인장 거인(두 다리로 걷는 기둥)
## - 독전갈(집게·등 위로 치켜든 꼬리) · 모래굴 벌레(둥근 입의 세운 몸) · 모래 독수리(넓은 날개)
## - 붕대 미라(붕대를 감은 마른 사람) · 습힝킁승과 스핑크스(사자 몸, 줄무늬 머릿수건, 금빛 날개)
## 재질과 무늬·부품 도우미는 DesertModelKit(골 명암·가시 묶음·붕대 띠·껍질 마디·깃 겹)에 있다.

const K := CreatureMaterials.Kind
const CACTUS := Color(0.3, 0.5, 0.26)
const CACTUS_DARK := Color(0.2, 0.34, 0.17)
const SPINE := Color(0.92, 0.86, 0.64)


## 선인장 결: 세로 골(리브)의 어두운 홈과 가시 자리(밝은 점), 큰 얼룩. axis_center: 줄기 가운데(x, z)
static func _cactus_paint(ribs: float, axis_center := Vector2.ZERO) -> Callable:
	var mot := SpeciesModels.mottle(0.1, 3.0, Vector3(3, 9, 1))
	return func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col: Color = mot.call(v, n, c)
		var ang := atan2(v.x - axis_center.x, v.z - axis_center.y)
		var rib := cos(ang * ribs)
		col = col.lerp(col.darkened(0.35), smoothstep(-0.2, -0.9, rib) * 0.7)
		var areole := smoothstep(0.82, 0.98, rib) * smoothstep(0.55, 0.95, sin(v.y * 34.0))
		col = col.lerp(SPINE, areole * 0.55)
		# 밑동은 말라 누렇다
		col = col.lerp(Color(0.5, 0.44, 0.3), smoothstep(0.35, 0.0, v.y) * 0.6)
		return Color(col, c.a)


static func _ribbed(depth: float, ribs: float) -> Callable:
	return func(th: float, _c: Vector3) -> float:
		return 1.0 + depth * cos(th * ribs)


## 줄기 바깥으로 가시를 몇 개 꽂는다(밑동 center, 높이 범위, 반지름)
static func _spines(b: RigBuilder, rng: RandomNumberGenerator, bone_name: StringName, center: Vector3, y0: float, y1: float,
		radius: float, count: int, length: float) -> void:
	for i in count:
		var a := rng.randf() * TAU
		var y := rng.randf_range(y0, y1)
		var out := Vector3(sin(a), rng.randf_range(-0.2, 0.35), cos(a)).normalized()
		var base := center + Vector3(sin(a) * radius, y, cos(a) * radius)
		b.cone(base, base + out * length, 0.008, bone_name, K.HORN, SPINE, Vector3.ZERO, 4)


# --- 가시 선인장: 팔을 든 키 큰 기둥(2.7m) ---

static func needle_cactus() -> RigBuilder:
	var b := RigBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 501
	var green := Color(0.25, 0.44, 0.23)
	var dark := Color(0.17, 0.3, 0.15)
	b.pattern = DesertModelKit.cactus_paint(12.0, Vector2.ZERO, 0.32, 2.4, Vector3(1, 2, 3))
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"body", &"root", Vector3(0, 0.5, 0))
	b.bone(&"trunk", &"body", Vector3(0, 1.4, 0))
	b.bone(&"head", &"trunk", Vector3(0, 2.2, 0))
	b.bone(&"arm_upper_l", &"body", Vector3(-0.3, 1.0, 0))
	b.bone(&"arm_lower_l", &"arm_upper_l", Vector3(-0.72, 1.1, 0))
	b.bone(&"arm_upper_r", &"trunk", Vector3(0.3, 1.55, 0))
	b.bone(&"arm_lower_r", &"arm_upper_r", Vector3(0.66, 1.62, 0))
	# 줄기: 열두 골이 깊게 파인 기둥, 밑동은 조금 굵고 꼭대기는 둥글다.
	b.section = DesertModelKit.rib_section(0.085, 12.0)
	var trunk: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, -0.25, 0), 0.37, 0.37, &"root"),
		RigBuilder.pt(Vector3(0, 0.3, 0), 0.39, 0.39, &"body"),
		RigBuilder.pt(Vector3(0, 1.2, 0), 0.36, 0.36, &"body"),
		RigBuilder.pt(Vector3(0, 1.8, 0), 0.34, 0.34, &"trunk"),
		RigBuilder.pt(Vector3(0, 2.3, 0), 0.31, 0.31, &"head"),
		RigBuilder.pt(Vector3(0, 2.56, 0), 0.23, 0.23, &"head"),
		RigBuilder.pt(Vector3(0, 2.7, 0), 0.06, 0.06, &"head"),
	]
	b.loft(trunk, K.SKIN, green, dark, 48, 4, Vector3.FORWARD, true, true)
	var trunk_r := func(y: float) -> float:
		if y < 1.2:
			return lerpf(0.39, 0.36, clampf((y - 0.3) / 0.9, 0.0, 1.0))
		if y < 2.3:
			return lerpf(0.36, 0.31, (y - 1.2) / 1.1)
		return lerpf(0.31, 0.2, clampf((y - 2.3) / 0.28, 0.0, 1.0))
	# 팔: 옆으로 나와 위로 꺾여 선 여덟 골 가지
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var up := StringName("arm_upper_" + sn)
		var lo := StringName("arm_lower_" + sn)
		var y0 := 1.0 if side < 0.0 else 1.55
		var top := 2.05 if side < 0.0 else 2.3
		var ax := side * 0.78
		b.pattern = DesertModelKit.cactus_paint(8.0, Vector2(ax, 0), y0 - 0.2, top - 0.15, Vector3(side * 4, 1, 2))
		b.section = DesertModelKit.rib_section(0.1, 8.0)
		var arm: Array[RigBuilder.P] = [
			RigBuilder.pt(Vector3(side * 0.16, y0 - 0.02, 0), 0.18, 0.18, &"body" if side < 0.0 else &"trunk"),
			RigBuilder.pt(Vector3(side * 0.5, y0, 0), 0.165, 0.165, up),
			RigBuilder.pt(Vector3(side * 0.74, y0 + 0.13, 0), 0.16, 0.16, lo),
			RigBuilder.pt(Vector3(ax, y0 + 0.5, 0), 0.155, 0.155, lo),
			RigBuilder.pt(Vector3(ax, top - 0.14, 0), 0.14, 0.14, lo),
			RigBuilder.pt(Vector3(ax, top, 0), 0.05, 0.05, lo),
		]
		b.loft(arm, K.SKIN, green, dark, 24, 3, Vector3.FORWARD, true, true)
		var arm_r := func(_y: float) -> float:
			return 0.15
		DesertModelKit.areoles(b, rng, lo, Vector2(ax, 0), y0 + 0.3, top - 0.12, arm_r, 8, 0.1, 0.11, 0.07, 0.8, 3)
		# 팔 끝의 짧은 가시 다발
		for i in 5:
			var a := TAU * i / 5.0 + rng.randf()
			var base := Vector3(ax + cos(a) * 0.05, top - 0.03, sin(a) * 0.05)
			DesertModelKit.spine(b, base, base + Vector3(cos(a) * 0.05, 0.08, sin(a) * 0.05), 0.006, lo, DesertModelKit.SPINE, DesertModelKit.SPINE_TIP)
	b.section = Callable()
	b.pattern = Callable()
	# 마루마다 늘어선 가시 묶음(아래는 성기고 위는 촘촘하다)
	DesertModelKit.areoles(b, rng, &"body", Vector2.ZERO, 0.4, 1.35, trunk_r, 12, 0.085, 0.13, 0.08, 0.75, 4)
	DesertModelKit.areoles(b, rng, &"trunk", Vector2.ZERO, 1.42, 2.2, trunk_r, 12, 0.085, 0.12, 0.08, 0.8, 4)
	DesertModelKit.areoles(b, rng, &"head", Vector2.ZERO, 2.25, 2.55, trunk_r, 12, 0.085, 0.09, 0.07, 0.9, 4)
	# 꼭대기 솜털 관과 짧은 가시
	b.ellipsoid(Vector3(0, 2.66, 0), Vector3(0.11, 0.04, 0.11), &"head", K.FUR_THIN, Color(0.86, 0.82, 0.7), Color(0.7, 0.66, 0.55), 10)
	# 꼭대기 꽃(약점): 크고 흰 바탕에 분홍빛이 도는 꽃잎 두 겹과 노란 수술, 옆의 봉오리 둘
	for ring in 2:
		var n := 6 if ring == 0 else 5
		for i in n:
			var a := TAU * i / n + ring * 0.5
			var r := 0.1 if ring == 0 else 0.06
			var petal := Color(0.98, 0.55, 0.66) if ring == 0 else Color(1.0, 0.78, 0.82)
			b.ellipsoid(Vector3(sin(a) * r, 2.74 + ring * 0.02, cos(a) * r), Vector3(0.06, 0.018, 0.1 - ring * 0.025), &"head", K.SKIN_THIN,
				petal, petal.darkened(0.25), 8, Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.45 - ring * 0.35))
	b.ellipsoid(Vector3(0, 2.76, 0), Vector3(0.04, 0.035, 0.04), &"head", K.SPORE, Color(1.0, 0.86, 0.25))
	for i in 2:
		var a := 2.2 + i * 2.4
		b.ellipsoid(Vector3(sin(a) * 0.17, 2.66, cos(a) * 0.17), Vector3(0.035, 0.05, 0.035), &"head", K.SKIN, Color(0.55, 0.62, 0.3),
			Color(0.8, 0.45, 0.5), 8, Basis(Vector3.FORWARD, sin(a) * 0.4))
	b.socket(&"flower", &"head", Transform3D(Basis(), Vector3(0, 0.5, 0)))
	b.socket(&"eye_l", &"trunk", Transform3D(Basis(), Vector3(-0.13, 0.55, -0.37)))
	b.socket(&"eye_r", &"trunk", Transform3D(Basis(), Vector3(0.13, 0.55, -0.37)))
	b.socket(&"mouth", &"trunk", Transform3D(Basis(), Vector3(0, 0.25, -0.39)))
	return b


# --- 통선인장: 둥근 통(1.15m), 굵은 골과 갈고리 가시, 꼭대기 꽃 ---

static func barrel_cactus() -> RigBuilder:
	var b := RigBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 733
	var green := Color(0.3, 0.46, 0.27)
	b.pattern = DesertModelKit.cactus_paint(16.0, Vector2.ZERO, 0.14, 0.95, Vector3(3, 7, 1))
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"body", &"root", Vector3(0, 0.55, 0))
	b.bone(&"head", &"body", Vector3(0, 1.0, 0))
	# 몸통: 열여섯 골이 깊게 파인 둥근 통, 꼭대기는 오목하게 들어가 솜털에 싸였다.
	b.section = DesertModelKit.rib_section(0.13, 16.0)
	var barrel: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.0, 0), 0.34, 0.34, &"body"),
		RigBuilder.pt(Vector3(0, 0.18, 0), 0.53, 0.53, &"body"),
		RigBuilder.pt(Vector3(0, 0.52, 0), 0.63, 0.63, &"body"),
		RigBuilder.pt(Vector3(0, 0.85, 0), 0.56, 0.56, &"body"),
		RigBuilder.pt(Vector3(0, 1.04, 0), 0.36, 0.36, &"head"),
		RigBuilder.pt(Vector3(0, 1.1, 0), 0.12, 0.12, &"head"),
	]
	b.loft(barrel, K.SKIN, green, green.darkened(0.3), 64, 4, Vector3.FORWARD, true, true)
	b.section = Callable()
	b.pattern = Callable()
	var barrel_r := func(y: float) -> float:
		if y < 0.18:
			return lerpf(0.34, 0.53, y / 0.18)
		if y < 0.52:
			return lerpf(0.53, 0.63, (y - 0.18) / 0.34)
		if y < 0.85:
			return lerpf(0.63, 0.56, (y - 0.52) / 0.33)
		return lerpf(0.56, 0.36, clampf((y - 0.85) / 0.19, 0.0, 1.0))
	# 가시 묶음: 마루마다 붉은 갈고리 가시 하나(굵고 아래로 휜다)와 옅은 곁가시 둘
	var y := 0.16
	while y < 0.98:
		for i in 16:
			if rng.randf() > 0.85:
				continue
			var yy := y + (0.06 if i % 2 == 1 else 0.0)
			var th := TAU * float(i) / 16.0
			var dir := Vector3(-cos(th), 0.0, -sin(th))
			var r := float(barrel_r.call(yy)) * 1.13
			var base := Vector3(0, yy, 0) + dir * (r - 0.01)
			var side := Vector3(-dir.z, 0.0, dir.x)
			# 가운데 굵은 가시는 붉고 끝이 살짝 아래로 굽었다(두 토막), 곁가시는 옅고 가늘다.
			var out := (dir + Vector3(0, 0.12, 0)).normalized()
			var mid := base + out * 0.09
			DesertModelKit.spine(b, base, mid, 0.012, &"body", Color(0.62, 0.26, 0.18), Color(0.7, 0.32, 0.22))
			DesertModelKit.spine(b, mid - out * 0.005, mid + (out + Vector3(0, -0.6, 0)).normalized() * 0.05, 0.008, &"body",
				Color(0.7, 0.32, 0.22), Color(0.95, 0.85, 0.65))
			for k in 4:
				var sa := (float(k) - 1.5) * 0.55
				var o2 := (dir + side * sa + Vector3(0, rng.randf_range(-0.35, 0.35), 0)).normalized()
				DesertModelKit.spine(b, base, base + o2 * rng.randf_range(0.06, 0.09), 0.005, &"body", DesertModelKit.SPINE, DesertModelKit.SPINE_TIP)
		y += 0.12
	# 꼭대기 솜털 관과 노란 꽃 세 송이(약점), 열매 하나
	b.ellipsoid(Vector3(0, 1.06, 0), Vector3(0.2, 0.05, 0.2), &"head", K.FUR_THIN, Color(0.88, 0.82, 0.66), Color(0.7, 0.64, 0.5), 12)
	for i in 3:
		var a := TAU * i / 3.0
		var c := Vector3(sin(a) * 0.13, 1.11, cos(a) * 0.13)
		for k in 5:
			var pa := TAU * k / 5.0
			b.ellipsoid(c + Vector3(sin(pa) * 0.04, 0.01, cos(pa) * 0.04), Vector3(0.028, 0.012, 0.05), &"head", K.SKIN_THIN,
				Color(1.0, 0.78, 0.2), Color(0.95, 0.5, 0.12), 6, Basis(Vector3.UP, pa) * Basis(Vector3.RIGHT, -0.5))
		b.ellipsoid(c + Vector3(0, 0.02, 0), Vector3(0.022, 0.02, 0.022), &"head", K.SPORE, Color(0.95, 0.45, 0.15))
	b.ellipsoid(Vector3(0.05, 1.1, -0.06), Vector3(0.035, 0.05, 0.035), &"head", K.SKIN, Color(0.85, 0.75, 0.25), Color(0.6, 0.5, 0.15), 8)
	b.socket(&"flower", &"head", Transform3D(Basis(), Vector3(0, 0.12, 0)))
	b.socket(&"eye_l", &"body", Transform3D(Basis(), Vector3(-0.2, 0.2, -0.66)))
	b.socket(&"eye_r", &"body", Transform3D(Basis(), Vector3(0.2, 0.2, -0.66)))
	b.socket(&"mouth", &"body", Transform3D(Basis(), Vector3(0, -0.05, -0.72)))
	return b


# --- 선인장 거인: 두 다리로 걷는 기둥 선인장(3.9m), 가슴의 붉은 심장꽃 ---

static func cactus_giant() -> RigBuilder:
	var b := RigBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 907
	var green := Color(0.24, 0.42, 0.22)
	b.pattern = DesertModelKit.cactus_paint(14.0, Vector2.ZERO, 1.25, 3.55, Vector3(5, 1, 7))
	b.bone(&"root", &"", Vector3(0, 1.4, 0))
	b.bone(&"spine", &"root", Vector3(0, 1.85, 0))
	b.bone(&"chest", &"spine", Vector3(0, 2.45, 0))
	b.bone(&"neck", &"chest", Vector3(0, 3.0, 0))
	b.bone(&"head", &"neck", Vector3(0, 3.2, 0))
	b.bone(&"jaw", &"head", Vector3(0, 3.1, -0.3))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.bone(StringName("arm_upper_" + sn), &"chest", Vector3(side * 0.55, 2.75, 0))
		b.bone(StringName("arm_lower_" + sn), StringName("arm_upper_" + sn), Vector3(side * 0.9, 2.15, -0.05))
		b.bone(StringName("hand_" + sn), StringName("arm_lower_" + sn), Vector3(side * 1.0, 1.55, -0.1))
		b.bone(StringName("leg_upper_" + sn), &"root", Vector3(side * 0.32, 1.35, 0))
		b.bone(StringName("leg_lower_" + sn), StringName("leg_upper_" + sn), Vector3(side * 0.36, 0.78, -0.05))
		b.bone(StringName("foot_" + sn), StringName("leg_lower_" + sn), Vector3(side * 0.36, 0.14, 0.02))
	b.section = DesertModelKit.rib_section(0.075, 14.0)
	var body: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.05, 0), 0.48, 0.44, &"root"),
		RigBuilder.pt(Vector3(0, 1.5, 0), 0.58, 0.52, &"root"),
		RigBuilder.pt(Vector3(0, 2.0, 0), 0.6, 0.54, &"spine"),
		RigBuilder.pt(Vector3(0, 2.6, 0), 0.6, 0.54, &"chest"),
		RigBuilder.pt(Vector3(0, 3.1, 0), 0.5, 0.46, &"neck"),
		RigBuilder.pt(Vector3(0, 3.5, 0), 0.4, 0.38, &"head"),
		RigBuilder.pt(Vector3(0, 3.78, 0), 0.22, 0.22, &"head"),
		RigBuilder.pt(Vector3(0, 3.9, 0), 0.05, 0.05, &"head"),
	]
	b.loft(body, K.SKIN, green, green.darkened(0.3), 56, 4, Vector3.FORWARD, true, true)
	b.section = DesertModelKit.rib_section(0.1, 8.0)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		var a0 := b.bone_pos(au)
		var a1 := b.bone_pos(al)
		var a2 := b.bone_pos(hd)
		b.pattern = DesertModelKit.cactus_paint(8.0, Vector2(a1.x, a1.z), 1.2, 9.0, Vector3(side * 3, 5, 1))
		var arm: Array[RigBuilder.P] = [
			RigBuilder.pt(a0 + Vector3(-side * 0.15, 0.05, 0), 0.24, 0.24, &"chest"),
			RigBuilder.pt(a0, 0.25, 0.25, au),
			RigBuilder.pt(a0.lerp(a1, 0.6), 0.23, 0.23, au),
			RigBuilder.pt(a1, 0.22, 0.22, al),
			RigBuilder.pt(a1.lerp(a2, 0.6), 0.21, 0.21, al),
			RigBuilder.pt(a2, 0.26, 0.26, hd),
			RigBuilder.pt(a2 + Vector3(0, -0.3, -0.04), 0.22, 0.22, hd),
			RigBuilder.pt(a2 + Vector3(0, -0.45, -0.05), 0.06, 0.06, hd),
		]
		b.loft(arm, K.SKIN, green, green.darkened(0.3), 24, 3, Vector3.FORWARD, true, true)
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		var l0 := b.bone_pos(lu)
		var l1 := b.bone_pos(ll)
		var l2 := b.bone_pos(ft)
		b.pattern = DesertModelKit.cactus_paint(8.0, Vector2(l1.x, l1.z), 0.75, 9.0, Vector3(side * 2, 9, 4))
		var leg: Array[RigBuilder.P] = [
			RigBuilder.pt(l0 + Vector3(0, 0.1, 0), 0.3, 0.3, &"root"),
			RigBuilder.pt(l0.lerp(l1, 0.5), 0.27, 0.27, lu),
			RigBuilder.pt(l1, 0.25, 0.25, ll),
			RigBuilder.pt(l1.lerp(l2, 0.6), 0.27, 0.27, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.05, 0), 0.34, 0.34, ft),
			RigBuilder.pt(l2 + Vector3(0, -0.12, 0), 0.38, 0.38, ft),
		]
		b.loft(leg, K.SKIN, green, green.darkened(0.3), 24, 3, Vector3.FORWARD, true, true)
		# 발: 땅을 움켜쥔 뿌리 갈래
		for k in 4:
			var a := TAU * k / 4.0 + 0.4
			var base := l2 + Vector3(sin(a) * 0.25, -0.1, cos(a) * 0.25)
			b.cone(base, base + Vector3(sin(a) * 0.35, -0.08, cos(a) * 0.35), 0.06, ft, K.WOOD, Color(0.45, 0.36, 0.24),
				Vector3(0, 0.04, 0), 6)
		var arm_r := func(_y: float) -> float:
			return 0.22
		DesertModelKit.areoles(b, rng, al, Vector2(a1.x, a1.z), 1.55, 2.15, arm_r, 8, 0.1, 0.14, 0.11, 0.8, 3)
	b.section = Callable()
	b.pattern = Callable()
	var body_r := func(y: float) -> float:
		if y < 2.6:
			return lerpf(0.55, 0.6, clampf((y - 1.5) / 0.5, 0.0, 1.0))
		return lerpf(0.6, 0.38, clampf((y - 2.6) / 0.9, 0.0, 1.0))
	DesertModelKit.areoles(b, rng, &"spine", Vector2.ZERO, 1.3, 2.3, body_r, 14, 0.075, 0.16, 0.14, 0.75, 4)
	DesertModelKit.areoles(b, rng, &"chest", Vector2.ZERO, 2.4, 3.0, body_r, 14, 0.075, 0.15, 0.14, 0.75, 4)
	DesertModelKit.areoles(b, rng, &"head", Vector2.ZERO, 3.1, 3.7, body_r, 14, 0.075, 0.13, 0.12, 0.8, 4)
	# 가슴의 심장꽃(약점): 붉은 꽃잎 두 겹이 벌어지고 가운데 노란 수술이 빛난다.
	var heart := Vector3(0, 2.5, -0.58)
	for ring in 2:
		for i in 7:
			var a := TAU * i / 7.0 + ring * 0.45
			var rr := 0.13 - ring * 0.05
			var pc := Color(0.92, 0.16, 0.24) if ring == 0 else Color(1.0, 0.38, 0.4)
			b.ellipsoid(heart + Vector3(cos(a) * rr, sin(a) * rr, -0.02 * ring), Vector3(0.075 - ring * 0.02, 0.12 - ring * 0.04, 0.025),
				&"chest", K.SKIN_THIN, pc, pc.darkened(0.3), 8, Basis(Vector3.FORWARD, a - PI * 0.5) * Basis(Vector3.RIGHT, 0.35 + ring * 0.3))
	b.ellipsoid(heart + Vector3(0, 0, -0.05), Vector3(0.055, 0.055, 0.04), &"chest", K.GLOW, Color(1.0, 0.82, 0.3))
	# 머리 꽃관: 분홍 꽃 셋과 솜털 관
	b.ellipsoid(Vector3(0, 3.86, 0), Vector3(0.16, 0.05, 0.16), &"head", K.FUR_THIN, Color(0.86, 0.82, 0.7), Color(0.7, 0.66, 0.55), 10)
	for f in 3:
		var fa := TAU * f / 3.0 + 0.4
		var fc := Vector3(sin(fa) * 0.12, 3.9, cos(fa) * 0.12)
		for i in 5:
			var a := TAU * i / 5.0
			b.ellipsoid(fc + Vector3(sin(a) * 0.05, 0.0, cos(a) * 0.05), Vector3(0.035, 0.012, 0.06), &"head", K.SKIN_THIN,
				Color(1.0, 0.55, 0.65), Color(0.85, 0.35, 0.5), 6, Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.5))
		b.ellipsoid(fc + Vector3(0, 0.02, 0), Vector3(0.025, 0.02, 0.025), &"head", K.SPORE, Color(1.0, 0.85, 0.3))
	b.socket(&"heart", &"chest", Transform3D(Basis(), heart - b.bone_pos(&"chest")))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.3, 0)))
	b.socket(&"eye_l", &"head", Transform3D(Basis(), Vector3(-0.16, 0.25, -0.44)))
	b.socket(&"eye_r", &"head", Transform3D(Basis(), Vector3(0.16, 0.25, -0.44)))
	b.socket(&"mouth", &"head", Transform3D(Basis(), Vector3(0, -0.02, -0.53)))
	return b


# --- 독전갈: 납작한 몸, 큰 집게 둘, 다리 여덟, 등 위로 말아 올린 꼬리와 독주머니 ---

static func venom_scorpion() -> RigBuilder:
	var b := RigBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6611
	var top := Color(0.3, 0.16, 0.09)
	var bottom := Color(0.5, 0.34, 0.18)
	var amber := Color(0.66, 0.44, 0.2)
	var amber_dark := Color(0.42, 0.26, 0.12)
	var tip := Color(0.08, 0.05, 0.04)
	var venom := Color(0.5, 0.92, 0.22)
	# 껍질 무늬: 마디 가장자리는 짙고, 등 가운데 줄과 옆 가장자리는 호박빛
	b.pattern = func(v: Vector3, n: Vector3, c: Color) -> Color:
		var k := 1.0 + SpeciesModels.noise3(v * 6.0) * 0.1
		var col := Color(c.r * k, c.g * k, c.b * k)
		col = col.lerp(amber, smoothstep(0.35, 0.0, absf(n.x)) * smoothstep(0.6, 0.95, n.y) * 0.25)
		return Color(col, c.a)
	b.bone(&"root", &"", Vector3(0, 0.42, 0))
	b.bone(&"head", &"root", Vector3(0, 0.46, -0.5))
	b.bone(&"jaw", &"head", Vector3(0, 0.4, -0.72))
	b.bone(&"abdomen", &"root", Vector3(0, 0.42, 0.3))
	b.bone(&"tail1", &"abdomen", Vector3(0, 0.5, 0.82))
	b.bone(&"tail2", &"tail1", Vector3(0, 0.92, 1.02))
	b.bone(&"tail3", &"tail2", Vector3(0, 1.36, 0.92))
	b.bone(&"tail4", &"tail3", Vector3(0, 1.62, 0.58))
	b.bone(&"tail5", &"tail4", Vector3(0, 1.64, 0.22))
	# 머리가슴: 앞이 좁고 납작한 방패, 가운데 솟은 등줄과 눈 둔덕
	var shield: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.45, -0.7), 0.16, 0.07, &"head"),
		RigBuilder.pt(Vector3(0, 0.47, -0.58), 0.3, 0.12, &"head"),
		RigBuilder.pt(Vector3(0, 0.48, -0.4), 0.36, 0.15, &"head"),
		RigBuilder.pt(Vector3(0, 0.46, -0.22), 0.37, 0.14, &"root"),
	]
	b.loft(shield, K.CHITIN, top, bottom, 20, 3, Vector3.UP, true, true)
	b.ellipsoid(Vector3(0, 0.6, -0.5), Vector3(0.07, 0.04, 0.09), &"head", K.CHITIN, top.darkened(0.2), top, 10)
	# 배: 겹쳐 덮인 등판 일곱 장(뒤로 갈수록 넓다가 좁아진다)
	for i in 7:
		var z := -0.18 + i * 0.13
		var w := 0.34 + 0.06 * sin(float(i) / 6.0 * PI) - (0.08 if i == 6 else 0.0)
		var bone_name := &"abdomen" if i > 2 else &"root"
		b.ellipsoid(Vector3(0, 0.45 + 0.01 * sin(float(i)), z), Vector3(w, 0.13, 0.1), bone_name, K.CHITIN, top, bottom, 16,
			Basis(Vector3.RIGHT, -0.12))
		# 등판 가운데의 낮은 용골 둘
		for s: float in [-1.0, 1.0]:
			b.ellipsoid(Vector3(s * 0.09, 0.565, z + 0.01), Vector3(0.025, 0.018, 0.07), bone_name, K.CHITIN, amber_dark, top, 6)
	# 꼬리: 다섯 마디(마디마다 가운데가 부풀고 이음매는 잘록하다), 등에 톱니 용골
	var tp: Array[Vector3] = [b.bone_pos(&"tail1"), b.bone_pos(&"tail2"), b.bone_pos(&"tail3"), b.bone_pos(&"tail4"),
		b.bone_pos(&"tail5")]
	var tb: Array[StringName] = [&"tail1", &"tail2", &"tail3", &"tail4", &"tail5"]
	DesertModelKit.segment(b, Vector3(0, 0.46, 0.66), tp[0], 0.12, 0.11, &"abdomen", K.CHITIN, top, bottom, 12)
	for i in 4:
		var a := tp[i]
		var c := tp[i + 1]
		var r := 0.12 - i * 0.012
		DesertModelKit.segment(b, a, c, r, r * 0.95, tb[i], K.CHITIN, top, amber_dark, 12)
		var dir := (c - a).normalized()
		var upv := dir.cross(Vector3.RIGHT).normalized()
		if upv.dot(Vector3(0, 1, 1)) < 0.0:
			upv = -upv
		for k in 2:
			var p := a.lerp(c, 0.35 + 0.3 * k) + upv * r * 0.95
			b.cone(p, p + upv * 0.05 - dir * 0.02, 0.02, tb[i], K.CHITIN, amber_dark, Vector3.ZERO, 4, tip)
	# 독주머니(약점, 독이 비쳐 빛난다)와 휜 독침
	var bulb := tp[4] + Vector3(0, -0.04, -0.1)
	b.ellipsoid(bulb, Vector3(0.14, 0.12, 0.18), &"tail5", K.WET_SKIN, venom, venom.darkened(0.4), 14)
	b.ellipsoid(bulb + Vector3(0, 0.05, 0.03), Vector3(0.1, 0.06, 0.12), &"tail5", K.GLOW, venom.lightened(0.25))
	b.cone(bulb + Vector3(0, -0.06, -0.12), bulb + Vector3(0, -0.36, -0.28), 0.045, &"tail5", K.HORN, Color(0.2, 0.12, 0.08),
		Vector3(0, 0.07, -0.07), 6, Color(0.7, 1.0, 0.35))
	# 집게: 위팔 + 아래팔 + 크게 부푼 손바닥과 톱니 달린 두 손가락
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var up := StringName("arm_upper_" + sn)
		var lo := StringName("arm_lower_" + sn)
		b.bone(up, &"head", Vector3(side * 0.28, 0.46, -0.62))
		b.bone(lo, up, Vector3(side * 0.52, 0.48, -0.95))
		var a0 := b.bone_pos(up)
		var a1 := b.bone_pos(lo)
		DesertModelKit.segment(b, Vector3(side * 0.16, 0.46, -0.64), a0, 0.06, 0.06, up, K.CHITIN, amber_dark, amber_dark, 10)
		DesertModelKit.segment(b, a0, a1, 0.075, 0.07, up, K.CHITIN, top, amber_dark, 10)
		var palm := a1 + Vector3(side * 0.07, 0.01, -0.2)
		var hand: Array[RigBuilder.P] = [
			RigBuilder.pt(a1 + Vector3(0, 0, -0.03), 0.08, 0.07, lo),
			RigBuilder.pt(palm + Vector3(0, 0, 0.1), 0.16, 0.12, lo),
			RigBuilder.pt(palm, 0.17, 0.12, lo),
			RigBuilder.pt(palm + Vector3(0, 0, -0.12), 0.12, 0.09, lo),
		]
		b.loft(hand, K.CHITIN, top, amber, 16, 3, Vector3.UP, true, true)
		var f0 := palm + Vector3(-side * 0.05, 0.02, -0.15)
		var f1 := palm + Vector3(side * 0.05, -0.02, -0.15)
		b.cone(f0, f0 + Vector3(-side * 0.08, 0.0, -0.34), 0.06, lo, K.CHITIN, top, Vector3(-side * 0.04, 0, 0), 8, tip)
		b.cone(f1, f1 + Vector3(side * 0.0, -0.01, -0.3), 0.05, lo, K.CHITIN, top, Vector3(side * 0.04, 0, 0), 8, tip)
		# 손가락 안쪽 톱니
		for k in 3:
			var tz := -0.06 - k * 0.07
			var tb2 := f0 + Vector3(-side * 0.08 * (-tz / 0.34) + side * 0.03, -0.01, tz)
			b.cone(tb2, tb2 + Vector3(side * 0.035, -0.01, 0), 0.012, lo, K.HORN, amber_dark, Vector3.ZERO, 3, tip)
	# 다리 여덟(왼0 오0 왼1 오1 …): 호박빛, 끝마디는 짙다
	for k in 4:
		for side: float in [-1.0, 1.0]:
			var i := k * 2 + (0 if side < 0.0 else 1)
			var z := -0.42 + k * 0.2
			var hip := Vector3(side * 0.3, 0.42, z)
			var knee := Vector3(side * 0.64, 0.64, z + (k - 1.5) * 0.08)
			var foot := Vector3(side * 0.88, 0.02, z + (k - 1.5) * 0.18)
			CrawlerModels._leg(b, i, hip, knee, foot, 0.05, 0.035, K.CHITIN, amber, amber_dark, &"root")
	# 눈: 머리 둔덕 위의 큰 눈 둘과 앞 가장자리의 작은 눈들
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(side * 0.035, 0.635, -0.52), Vector3(0.022, 0.022, 0.022), &"head", K.EYE, Color(0.04, 0.03, 0.02))
		for e in 3:
			b.ellipsoid(Vector3(side * (0.13 + e * 0.025), 0.53, -0.69 + e * 0.02), Vector3(0.01, 0.01, 0.01), &"head", K.EYE,
				Color(0.05, 0.03, 0.02))
	# 입 집게(작은 협각)
	for side: float in [-1.0, 1.0]:
		b.cone(Vector3(side * 0.05, 0.44, -0.7), Vector3(side * 0.04, 0.42, -0.8), 0.03, &"jaw", K.CHITIN, amber_dark, Vector3.ZERO, 6, tip)
	b.socket(&"stinger", &"tail5", Transform3D(Basis(), bulb - tp[4]))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.02, 0.05)))
	b.socket(&"back", &"root", Transform3D(Basis(), Vector3(0, 0.12, 0.05)))
	return b


# --- 모래굴 벌레: 모래에서 솟은 마디진 몸(3m), 위를 향한 둥근 입과 이빨 고리 ---

static func sand_worm() -> RigBuilder:
	var b := RigBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4421
	var top := Color(0.74, 0.6, 0.42)
	var bottom := Color(0.86, 0.74, 0.56)
	var plate := Color(0.52, 0.4, 0.28)
	var flesh := Color(0.72, 0.32, 0.3)
	# 마디 무늬: 이음매는 짙은 띠, 등(뒤, +Z)은 짙은 갑각빛, 배(앞)는 옅고 주름졌다. 모래가 묻어 아래로 갈수록 모래빛.
	b.pattern = func(v: Vector3, n: Vector3, c: Color) -> Color:
		var seam := smoothstep(0.78, 1.0, absf(sin(v.y * 7.5)))
		var col := c.lerp(plate, smoothstep(0.0, 0.7, n.z) * 0.6)
		col = col.lerp(col.darkened(0.45), seam * 0.7)
		col = col.lerp(Color(0.86, 0.72, 0.52), smoothstep(0.5, -0.4, v.y) * 0.7)
		var k := 1.0 + SpeciesModels.noise3(v * 4.0 + Vector3(3, 0, 1)) * 0.08
		return Color(col.r * k, col.g * k, col.b * k, c.a)
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"body", &"root", Vector3(0, 0.6, 0))
	b.bone(&"seg1", &"body", Vector3(0, 1.25, 0))
	b.bone(&"seg2", &"seg1", Vector3(0, 1.9, -0.05))
	b.bone(&"head", &"seg2", Vector3(0, 2.45, -0.18))
	# 몸: 마디마다 둥글게 부푼 고리(이음매는 잘록하다)
	b.section = func(th: float, c: Vector3) -> float:
		var ring := 1.0 - 0.09 * smoothstep(0.7, 1.0, absf(sin(c.y * 7.5)))
		return ring + 0.015 * cos(th * 9.0)
	var body: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, -0.6, 0), 0.52, 0.52, &"root"),
		RigBuilder.pt(Vector3(0, 0.2, 0), 0.52, 0.52, &"body"),
		RigBuilder.pt(Vector3(0, 0.9, 0), 0.48, 0.48, &"body"),
		RigBuilder.pt(Vector3(0, 1.5, -0.02), 0.46, 0.46, &"seg1"),
		RigBuilder.pt(Vector3(0, 2.1, -0.1), 0.44, 0.44, &"seg2"),
		RigBuilder.pt(Vector3(0, 2.52, -0.24), 0.47, 0.47, &"head"),
		RigBuilder.pt(Vector3(0, 2.7, -0.33), 0.44, 0.44, &"head"),
	]
	b.loft(body, K.HIDE, top, bottom, 28, 8, Vector3.FORWARD, true, false)
	b.section = Callable()
	b.pattern = Callable()
	# 등 갑각: 뒤쪽에 겹쳐 덮인 굵은 비늘판(마디마다 하나), 가장자리는 짙다
	var bones: Array[StringName] = [&"body", &"body", &"seg1", &"seg1", &"seg2", &"seg2", &"head"]
	for i in 7:
		var y := 0.15 + i * 0.37
		var z := 0.36 - (0.0 if y < 1.4 else (y - 1.4) * 0.14)
		var w := 0.36 - i * 0.012
		b.ellipsoid(Vector3(0, y, z + 0.1), Vector3(w, 0.2, 0.12), bones[i], K.PLATED, plate, plate.darkened(0.3), 14,
			Basis(Vector3.RIGHT, -0.35))
		# 판 위의 짧은 가시 둘
		for s: float in [-1.0, 1.0]:
			var p := Vector3(s * w * 0.45, y + 0.05, z + 0.2)
			b.cone(p, p + Vector3(s * 0.04, 0.08, 0.1), 0.025, bones[i], K.HORN, plate.darkened(0.2), Vector3.ZERO, 4, Color(0.2, 0.15, 0.1))
	# 머리 둘레의 감각 털(짧은 가시)
	for i in 14:
		var a := TAU * i / 14.0
		var p := Vector3(cos(a) * 0.45, 2.48 + sin(a * 3.0) * 0.02, -0.24 + sin(a) * 0.45)
		b.cone(p, p + Vector3(cos(a) * 0.12, 0.05, sin(a) * 0.12), 0.012, &"head", K.HORN, Color(0.45, 0.35, 0.24), Vector3.ZERO, 3)
	# 입: 다섯 갈래로 벌어진 입술(바깥은 모래빛 가죽, 안은 붉은 살), 붉은 목구멍(약점), 안쪽을 향한 이빨 고리 셋
	var mouth := Vector3(0, 2.72, -0.33)
	var tilt := Basis(Vector3.RIGHT, -0.3)
	var upv := tilt * Vector3.UP
	for i in 5:
		var a := TAU * i / 5.0
		var out := tilt * Vector3(cos(a), 0.0, sin(a))
		var dir := (out * 0.55 + upv).normalized()
		var c := mouth + out * 0.36 + dir * 0.12
		var lb := Basis.looking_at(-dir, out)
		b.ellipsoid(c, Vector3(0.17, 0.045, 0.15), &"head", K.HIDE, flesh, top, 10, lb)
	b.ellipsoid(mouth + Vector3(0, -0.05, 0.02), Vector3(0.38, 0.1, 0.38), &"head", K.WET_SKIN, Color(0.62, 0.12, 0.12),
		Color(0.35, 0.05, 0.06), 18, tilt)
	b.ellipsoid(mouth + tilt * Vector3(0, -0.08, 0), Vector3(0.16, 0.05, 0.16), &"head", K.GLOW, Color(0.75, 0.16, 0.12), Color(0, 0, 0, 0), 12, tilt)
	for ring in 3:
		var rr := 0.38 - ring * 0.1
		var n := 14 - ring * 3
		for i in n:
			var a := TAU * i / n + ring * 0.25
			var base := mouth + tilt * Vector3(cos(a) * rr, 0.03 - ring * 0.05, sin(a) * rr)
			var inward := (mouth - base).normalized() + tilt * Vector3(0, 0.7 - ring * 0.2, 0)
			b.cone(base, base + inward.normalized() * (0.16 - ring * 0.03), 0.028 - ring * 0.005, &"head", K.TEETH,
				Color(0.95, 0.9, 0.78), Vector3.ZERO, 5, Color(0.7, 0.62, 0.5))
	# 밑동의 모래 둔덕(모래를 밀어 올리며 솟았다)
	var mound := func(v: Vector3, _n: Vector3, c: Color) -> Color:
		return Color(c.lerp(c.darkened(0.15), smoothstep(0.1, 0.0, v.y)), c.a)
	b.ellipsoid(Vector3(0, -0.02, 0), Vector3(0.95, 0.16, 0.95), &"root", K.HIDE, Color(0.86, 0.72, 0.52), Color(0.8, 0.66, 0.48), 20,
		Basis.IDENTITY, mound)
	b.socket(&"mouth", &"head", Transform3D(Basis(), mouth - b.bone_pos(&"head")))
	b.socket(&"body", &"seg1", Transform3D.IDENTITY)
	return b


# --- 모래 독수리: 넓은 날개(2.6m), 흰 목도리 깃, 털 없는 분홍 머리, 갈고리 부리 ---

static func dune_vulture() -> RigBuilder:
	var b := RigBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3307
	var brown := Color(0.3, 0.22, 0.16)
	var light := Color(0.5, 0.4, 0.3)
	var covert := Color(0.46, 0.36, 0.26)
	var flight := Color(0.16, 0.12, 0.1)
	var pale_tip := Color(0.62, 0.55, 0.46)
	b.pattern = SpeciesModels.mottle(0.1, 9.0)
	b.fur_length = 0.022
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"neck", &"root", Vector3(0, 0.1, -0.32))
	b.bone(&"head", &"neck", Vector3(0, 0.2, -0.48))
	b.bone(&"jaw", &"head", Vector3(0, 0.18, -0.62))
	# 몸: 둥근 가슴과 좁아지는 허리, 등은 짙고 배는 옅은 깃
	var body: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.03, -0.3), 0.15, 0.13, &"root"),
		RigBuilder.pt(Vector3(0, 0.0, -0.12), 0.21, 0.18, &"root"),
		RigBuilder.pt(Vector3(0, 0.0, 0.12), 0.19, 0.16, &"root"),
		RigBuilder.pt(Vector3(0, 0.02, 0.36), 0.11, 0.08, &"root"),
	]
	b.loft(body, K.FUR, brown, light, 18, 3, Vector3.UP, true, true)
	# 흰 목도리 깃(부풀어 오른 고리)
	b.fur_length = 0.04
	b.ellipsoid(Vector3(0, 0.07, -0.3), Vector3(0.14, 0.11, 0.09), &"neck", K.FUR, Color(0.88, 0.85, 0.78), Color(0.72, 0.68, 0.6), 14)
	b.fur = 0.0
	b.fur_length = 0.022
	# 털 없는 머리와 목: 주름진 분홍 살갗, 이마는 붉다.
	var neck: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.12, -0.36), 0.045, 0.045, &"neck"),
		RigBuilder.pt(Vector3(0, 0.18, -0.44), 0.04, 0.04, &"head"),
	]
	b.loft(neck, K.SKIN, Color(0.8, 0.5, 0.45), Color(0.72, 0.45, 0.4), 10, 2, Vector3.UP, true, true)
	b.ellipsoid(Vector3(0, 0.205, -0.5), Vector3(0.065, 0.06, 0.085), &"head", K.SKIN, Color(0.88, 0.5, 0.44), Color(0.75, 0.42, 0.38), 12,
		Basis.IDENTITY, func(v: Vector3, _n: Vector3, c: Color) -> Color:
			var wr := 0.9 + 0.1 * sin(v.z * 160.0)
			return Color(c.lerp(Color(0.85, 0.25, 0.22), smoothstep(0.22, 0.26, v.y) * 0.6) * wr, c.a))
	# 갈고리 부리: 상아빛 밑동, 검은 끝이 아래로 휜다.
	b.cone(Vector3(0, 0.215, -0.56), Vector3(0, 0.16, -0.69), 0.026, &"head", K.HORN, Color(0.82, 0.76, 0.6),
		Vector3(0, 0.035, -0.01), 8, Color(0.15, 0.12, 0.1))
	b.cone(Vector3(0, 0.188, -0.56), Vector3(0, 0.18, -0.63), 0.014, &"jaw", K.HORN, Color(0.72, 0.66, 0.52), Vector3.ZERO, 6)
	for side: float in [-1.0, 1.0]:
		b.eye(Vector3(side * 0.048, 0.228, -0.545), 0.014, &"head", Vector3(side * 0.6, 0.1, -1.0), Color(0.92, 0.6, 0.15))
		# 눈 위의 짙은 눈썹 살
		b.ellipsoid(Vector3(side * 0.045, 0.245, -0.54), Vector3(0.02, 0.008, 0.022), &"head", K.SKIN, Color(0.55, 0.3, 0.28))
	# 날개: 깃 겹(덮깃 → 둘째날개깃) 위아래 두 마디, 끝은 손가락처럼 벌어진 첫째날개깃 다섯
	b.fur = 1.0
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var up := StringName("wing_upper_" + sn)
		var lo := StringName("wing_lower_" + sn)
		b.bone(up, &"root", Vector3(side * 0.16, 0.07, -0.08))
		b.bone(lo, up, Vector3(side * 0.7, 0.09, -0.05))
		# 날개 살(앞 가장자리의 두툼한 관)
		var arm: Array[RigBuilder.P] = [
			RigBuilder.pt(Vector3(side * 0.12, 0.07, -0.09), 0.045, 0.026, up),
			RigBuilder.pt(Vector3(side * 0.45, 0.08, -0.08), 0.032, 0.018, up),
			RigBuilder.pt(Vector3(side * 0.72, 0.085, -0.07), 0.026, 0.016, lo),
			RigBuilder.pt(Vector3(side * 1.18, 0.085, -0.075), 0.018, 0.012, lo),
		]
		b.loft(arm, K.FUR, brown, brown, 10, 2, Vector3.UP, true, true)
		var back := Vector3(0, -0.01, 1.0)
		DesertModelKit.feather_row(b, Vector3(side * 0.2, 0.06, -0.02), Vector3(side * 0.7, 0.07, -0.02), 8, back, 0.36, 0.07, up,
			flight, pale_tip.darkened(0.3), rng)
		DesertModelKit.feather_row(b, Vector3(side * 0.16, 0.092, -0.1), Vector3(side * 0.7, 0.1, -0.09), 10, back, 0.21, 0.06, up,
			covert, covert.lightened(0.1), rng, side * 0.1)
		DesertModelKit.feather_row(b, Vector3(side * 0.74, 0.07, -0.02), Vector3(side * 1.12, 0.07, -0.04), 6, back + Vector3(side * 0.2, 0, 0),
			0.34, 0.07, lo, flight, pale_tip.darkened(0.3), rng)
		DesertModelKit.feather_row(b, Vector3(side * 0.72, 0.098, -0.09), Vector3(side * 1.16, 0.098, -0.095), 8, back, 0.17, 0.055, lo,
			covert.darkened(0.1), covert, rng, side * 0.1)
		for f in 5:
			var t := float(f) / 4.0
			var root := Vector3(side * 1.17, 0.08, -0.07 + t * 0.12)
			var dir := Vector3(side * (1.0 - t * 0.5), 0.0, -0.25 + t * 0.9)
			DesertModelKit.feather_row(b, root, root, 1, dir, 0.42 - t * 0.06, 0.05, lo, Color(0.1, 0.08, 0.07), Color(0.2, 0.17, 0.14), rng)
	# 꼬리깃: 부채꼴 여섯 장
	for f in 6:
		var t := float(f) / 5.0 - 0.5
		DesertModelKit.feather_row(b, Vector3(t * 0.08, 0.02, 0.3), Vector3(t * 0.08, 0.02, 0.3), 1, Vector3(t * 0.6, -0.05, 1.0), 0.26, 0.05,
			&"root", flight, brown, rng)
	# 다리와 발톱(회색 비늘 다리, 검은 갈고리 발톱)
	b.fur = 0.0
	for side: float in [-1.0, 1.0]:
		var hip := Vector3(side * 0.08, -0.08, 0.06)
		var foot := Vector3(side * 0.08, -0.2, 0.1)
		b.cone(hip, foot, 0.025, &"root", K.SKIN, Color(0.55, 0.52, 0.5), Vector3.ZERO, 6)
		for c: float in [-1.0, 0.0, 1.0]:
			b.cone(foot, foot + Vector3(c * 0.045, -0.03, -0.07), 0.012, &"root", K.HORN, Color(0.12, 0.1, 0.08), Vector3(0, -0.015, 0), 4)
	b.socket(&"head", &"head", Transform3D.IDENTITY)
	return b


# --- 붕대 미라: 붕대를 감은 마른 사람(1.85m), 파랗게 빛나는 눈, 늘어진 붕대 자락 ---

## p: priest(미라 사제: 줄무늬 금빛 머리쓰개, 금 가면, 붉은 어깨걸이, 지팡이 자리)
static func bandage_mummy(p: Dictionary = {}) -> RigBuilder:
	var b := RigBuilder.new()
	var priest: bool = p.get("priest", false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	var cloth := Color(0.74, 0.66, 0.52) if not priest else Color(0.62, 0.55, 0.44)
	var shadow := Color(0.5, 0.43, 0.32) if not priest else Color(0.4, 0.34, 0.26)
	var flesh := Color(0.32, 0.22, 0.15)
	var wrap: Callable = DesertModelKit.bandage_paint(0.085, 0.035, Vector3(2, 5, 1))
	# 붕대 무늬 + 해져서 말라붙은 살갗이 드러난 자리
	b.pattern = func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col: Color = wrap.call(v, n, c)
		var torn := smoothstep(0.42, 0.5, SpeciesModels.noise3(v * 5.0 + Vector3(9, 1, 4)))
		return Color(col.lerp(flesh * (0.8 + 0.4 * absf(n.y)), torn * 0.85), c.a)
	b.bone(&"root", &"", Vector3(0, 0.95, 0))
	b.bone(&"spine", &"root", Vector3(0, 1.15, 0))
	b.bone(&"chest", &"spine", Vector3(0, 1.4, -0.02))
	b.bone(&"neck", &"chest", Vector3(0, 1.58, -0.05))
	b.bone(&"head", &"neck", Vector3(0, 1.7, -0.06))
	b.bone(&"jaw", &"head", Vector3(0, 1.63, -0.13))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.bone(StringName("arm_upper_" + sn), &"chest", Vector3(side * 0.2, 1.5, -0.02))
		b.bone(StringName("arm_lower_" + sn), StringName("arm_upper_" + sn), Vector3(side * 0.26, 1.2, 0.0))
		b.bone(StringName("hand_" + sn), StringName("arm_lower_" + sn), Vector3(side * 0.28, 0.95, -0.05))
		b.bone(StringName("leg_upper_" + sn), &"root", Vector3(side * 0.1, 0.93, 0))
		b.bone(StringName("leg_lower_" + sn), StringName("leg_upper_" + sn), Vector3(side * 0.12, 0.5, -0.02))
		b.bone(StringName("foot_" + sn), StringName("leg_lower_" + sn), Vector3(side * 0.12, 0.08, 0.02))
	# 몸통: 앙상한 허리, 갈비가 비치는 가슴(띠가 겹친 턱이 도드라진다)
	b.section = DesertModelKit.bandage_section(0.085, 0.035)
	var torso: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.86, 0), 0.15, 0.11, &"root"),
		RigBuilder.pt(Vector3(0, 1.02, -0.005), 0.13, 0.095, &"root"),
		RigBuilder.pt(Vector3(0, 1.2, -0.02), 0.14, 0.1, &"spine"),
		RigBuilder.pt(Vector3(0, 1.38, -0.03), 0.18, 0.115, &"chest"),
		RigBuilder.pt(Vector3(0, 1.5, -0.04), 0.17, 0.1, &"chest"),
		RigBuilder.pt(Vector3(0, 1.56, -0.045), 0.1, 0.07, &"chest"),
	]
	b.loft(torso, K.CLOTH, cloth, shadow, 24, 9, Vector3.FORWARD)
	var neck: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.53, -0.04), 0.06, 0.06, &"chest"),
		RigBuilder.pt(Vector3(0, 1.64, -0.06), 0.05, 0.05, &"neck"),
	]
	b.loft(neck, K.CLOTH, cloth, shadow, 10, 3, Vector3.FORWARD)
	# 머리: 붕대로 싸맨 둥근 머리, 눈가에는 가로로 벌어진 어두운 틈(그 안에 파란 눈빛)
	var head: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.64, -0.06), 0.08, 0.08, &"head"),
		RigBuilder.pt(Vector3(0, 1.7, -0.07), 0.1, 0.105, &"head"),
		RigBuilder.pt(Vector3(0, 1.78, -0.07), 0.1, 0.1, &"head"),
		RigBuilder.pt(Vector3(0, 1.85, -0.06), 0.07, 0.07, &"head"),
	]
	b.loft(head, K.CLOTH, cloth, shadow, 18, 6, Vector3.FORWARD)
	b.section = Callable()
	b.ellipsoid(Vector3(0, 1.75, -0.155), Vector3(0.075, 0.022, 0.03), &"head", K.SKIN, Color(0.08, 0.06, 0.05))
	b.ellipsoid(Vector3(0, 1.64, -0.12), Vector3(0.07, 0.05, 0.07), &"jaw", K.CLOTH, cloth.darkened(0.1), shadow, 10)
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(side * 0.035, 1.752, -0.172), Vector3(0.016, 0.011, 0.008), &"head", K.GLOW, Color(0.45, 0.85, 1.0))
	# 가슴의 금빛 쇠똥구리 부적(파란 돌)
	b.ellipsoid(Vector3(0, 1.4, -0.15), Vector3(0.045, 0.055, 0.02), &"chest", K.METAL, Color(0.9, 0.7, 0.28), Color(0.6, 0.42, 0.15), 10)
	b.ellipsoid(Vector3(0, 1.405, -0.168), Vector3(0.022, 0.028, 0.01), &"chest", K.GLOW, Color(0.25, 0.6, 1.0))
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(side * 0.055, 1.41, -0.148), Vector3(0.035, 0.02, 0.008), &"chest", K.METAL, Color(0.85, 0.65, 0.25), Color(0, 0, 0, 0), 8,
			Basis(Vector3.FORWARD, side * 0.4))
	# 비스듬히 감아 지른 굵은 띠 둘(어깨에서 허리로)
	for side: float in [-1.0, 1.0]:
		var sash: Array[RigBuilder.P] = []
		for k in 6:
			var t := float(k) / 5.0
			var a := lerpf(side * 0.4, side * 2.6, t)
			var y := lerpf(1.52, 1.0, t)
			var r := lerpf(0.17, 0.15, t) + 0.012
			sash.append(RigBuilder.pt(Vector3(sin(a) * r, y, -cos(a) * r * 0.68 - 0.02), 0.022, 0.008, &"spine" if t > 0.5 else &"chest"))
		b.loft(sash, K.CLOTH, cloth.lightened(0.05), shadow, 6, 2, Vector3.UP)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		var a0 := b.bone_pos(au)
		var a1 := b.bone_pos(al)
		var a2 := b.bone_pos(hd)
		b.section = DesertModelKit.bandage_section(0.07, 0.025)
		var arm: Array[RigBuilder.P] = [
			RigBuilder.pt(a0 + Vector3(-side * 0.03, 0.02, 0), 0.062, 0.06, &"chest"),
			RigBuilder.pt(a0.lerp(a1, 0.5), 0.045, 0.045, au),
			RigBuilder.pt(a1, 0.04, 0.04, al),
			RigBuilder.pt(a1.lerp(a2, 0.6), 0.034, 0.034, al),
			RigBuilder.pt(a2 + Vector3(0, 0.02, 0), 0.032, 0.028, hd),
		]
		b.loft(arm, K.CLOTH, cloth, shadow, 10, 6, Vector3.FORWARD)
		b.section = Callable()
		# 붕대가 풀린 손: 말라붙은 손바닥과 가늘고 긴 손가락
		b.ellipsoid(a2 + Vector3(0, -0.03, -0.01), Vector3(0.03, 0.045, 0.018), hd, K.SKIN, flesh, flesh.darkened(0.2), 8)
		for f in 4:
			var fx := (float(f) - 1.5) * 0.013
			var base := a2 + Vector3(fx * side + side * 0.0, -0.07, -0.015)
			b.cone(base, base + Vector3(fx * 0.4, -0.08, -0.02), 0.007, hd, K.SKIN, flesh, Vector3(0, 0, -0.012), 4, Color(0.18, 0.12, 0.08))
		b.cone(a2 + Vector3(-side * 0.025, -0.04, -0.02), a2 + Vector3(-side * 0.05, -0.09, -0.04), 0.008, hd, K.SKIN, flesh, Vector3.ZERO, 4)
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		var l0 := b.bone_pos(lu)
		var l1 := b.bone_pos(ll)
		var l2 := b.bone_pos(ft)
		b.section = DesertModelKit.bandage_section(0.075, 0.025)
		var leg: Array[RigBuilder.P] = [
			RigBuilder.pt(l0 + Vector3(0, 0.05, 0), 0.075, 0.072, &"root"),
			RigBuilder.pt(l0.lerp(l1, 0.5), 0.055, 0.055, lu),
			RigBuilder.pt(l1, 0.045, 0.045, ll),
			RigBuilder.pt(l1.lerp(l2, 0.6), 0.04, 0.04, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.02, 0), 0.04, 0.04, ft),
			RigBuilder.pt(l2 + Vector3(0, -0.04, -0.1), 0.045, 0.03, ft),
		]
		b.loft(leg, K.CLOTH, cloth, shadow, 10, 7, Vector3.FORWARD)
		b.section = Callable()
		# 팔과 다리에서 늘어진 붕대 자락(끝이 해졌다)
		for k in 2:
			var at := a1.lerp(a2, 0.25 + k * 0.35) + Vector3(side * 0.035, -0.1, 0.02 + k * 0.01)
			b.flap(at, Vector2(0.022, 0.13 + k * 0.05), 0.005, al, K.CLOTH, cloth.darkened(0.12 + k * 0.05),
				Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, side * (0.2 + k * 0.3)))
		b.flap(l1 + Vector3(side * 0.04, -0.12, 0.03), Vector2(0.025, 0.16), 0.005, ll, K.CLOTH, cloth.darkened(0.15),
			Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, side * 0.15))
	# 허리와 등에서 늘어진 자락
	for i in 4:
		var x := -0.1 + i * 0.065
		b.flap(Vector3(x, 0.7 - (i % 2) * 0.05, 0.1), Vector2(0.026, 0.2 + (i % 2) * 0.06), 0.005, &"root", K.CLOTH,
			cloth.darkened(0.1 + (i % 3) * 0.05), Basis(Vector3.RIGHT, PI * 0.5 - 0.12) * Basis(Vector3.BACK, (i - 1.5) * 0.12))
	b.flap(Vector3(0.05, 1.68, 0.08), Vector2(0.03, 0.2), 0.005, &"head", K.CLOTH, cloth.darkened(0.12), Basis(Vector3.RIGHT, PI * 0.5 - 0.3))
	if priest:
		_priest_gear(b)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.04, -0.06)))
	b.socket(&"hand_r", &"hand_r", Transform3D.IDENTITY)
	return b


## 미라 사제: 금·청금석 줄무늬 머리쓰개(어깨까지 늘어진 자락), 얼굴을 덮은 금 가면, 붉은 어깨걸이와 가슴 장식
static func _priest_gear(b: RigBuilder) -> void:
	var gold := Color(0.92, 0.72, 0.3)
	var lapis := Color(0.12, 0.2, 0.5)
	var red := Color(0.55, 0.12, 0.1)
	var turq := Color(0.2, 0.55, 0.52)
	var stripes := func(v: Vector3, _n: Vector3, c: Color) -> Color:
		return Color(gold if sin(v.y * 90.0) > 0.0 else lapis, c.a)
	# 머리쓰개: 정수리를 덮고 뒤로 묶어 내린 줄무늬 천, 이마에 금 띠
	var cap: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.87, -0.05), 0.06, 0.06, &"head"),
		RigBuilder.pt(Vector3(0, 1.82, -0.06), 0.125, 0.125, &"head"),
		RigBuilder.pt(Vector3(0, 1.72, -0.04), 0.145, 0.135, &"head"),
		RigBuilder.pt(Vector3(0, 1.62, 0.02), 0.11, 0.09, &"neck"),
	]
	b.loft(cap, K.METAL, gold, gold.darkened(0.2), 18, 3, Vector3.FORWARD, true, false, stripes)
	var band: Array[RigBuilder.P] = []
	for i in 7:
		var a := lerpf(-1.1, 1.1, float(i) / 6.0)
		band.append(RigBuilder.pt(Vector3(sin(a) * 0.13, 1.81, -0.06 - cos(a) * 0.122), 0.006, 0.013, &"head"))
	b.loft(band, K.METAL, gold, gold.darkened(0.2), 8, 2, Vector3.UP)
	# 얼굴 양옆으로 내려와 가슴에 닿는 넓은 자락(위가 좁고 아래가 넓다)
	for side: float in [-1.0, 1.0]:
		var lap: Array[RigBuilder.P] = [
			RigBuilder.pt(Vector3(side * 0.13, 1.76, -0.08), 0.014, 0.04, &"head"),
			RigBuilder.pt(Vector3(side * 0.155, 1.62, -0.08), 0.016, 0.06, &"neck"),
			RigBuilder.pt(Vector3(side * 0.16, 1.5, -0.085), 0.016, 0.07, &"chest"),
			RigBuilder.pt(Vector3(side * 0.155, 1.42, -0.09), 0.014, 0.068, &"chest"),
		]
		b.loft(lap, K.METAL, gold, gold.darkened(0.2), 10, 3, Vector3.FORWARD, true, true, stripes)
	# 금 가면: 갸름한 얼굴, 눈두덩·콧날·입술이 도드라지고 눈은 검게 테를 둘렀다(그 안에 푸른 눈빛)
	b.ellipsoid(Vector3(0, 1.735, -0.15), Vector3(0.088, 0.11, 0.04), &"head", K.METAL, gold, gold.darkened(0.25))
	var nose: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.77, -0.19), 0.008, 0.006, &"head"),
		RigBuilder.pt(Vector3(0, 1.73, -0.198), 0.012, 0.01, &"head"),
		RigBuilder.pt(Vector3(0, 1.715, -0.19), 0.016, 0.008, &"head"),
	]
	b.loft(nose, K.METAL, gold.lightened(0.05), gold.darkened(0.2), 10, 3, Vector3.FORWARD)
	b.ellipsoid(Vector3(0, 1.692, -0.186), Vector3(0.026, 0.007, 0.01), &"head", K.METAL, gold.darkened(0.1))
	b.ellipsoid(Vector3(0, 1.68, -0.184), Vector3(0.022, 0.006, 0.01), &"head", K.METAL, gold.darkened(0.05))
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(side * 0.036, 1.786, -0.182), Vector3(0.03, 0.006, 0.01), &"head", K.METAL, gold.darkened(0.15), gold, 8,
			Basis(Vector3.BACK, side * -0.12))
		b.ellipsoid(Vector3(side * 0.036, 1.766, -0.184), Vector3(0.028, 0.012, 0.008), &"head", K.SKIN, Color(0.04, 0.03, 0.04))
		b.ellipsoid(Vector3(side * 0.06, 1.762, -0.18), Vector3(0.018, 0.0035, 0.006), &"head", K.SKIN, Color(0.04, 0.03, 0.04), Color(0, 0, 0, 0),
			8, Basis(Vector3.BACK, side * 0.15))
		b.ellipsoid(Vector3(side * 0.035, 1.766, -0.19), Vector3(0.012, 0.008, 0.006), &"head", K.GLOW, Color(0.3, 0.9, 1.0))
	# 턱 아래의 땋은 수염(금·청금석 마디)
	for k in 3:
		b.ellipsoid(Vector3(0, 1.64 - k * 0.025, -0.165 + k * 0.004), Vector3(0.016, 0.014, 0.014) * (1.0 - k * 0.1), &"jaw", K.METAL,
			gold if k % 2 == 0 else lapis, gold.darkened(0.2), 8)
	# 넓은 목장식: 어깨를 덮는 반달꼴 띠 여러 줄(금·청록·청금석·홍옥수)과 아래 끝의 물방울 구슬
	var rings := func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var r := Vector2(v.x, (v.z + 0.04) * 1.5).length()
		var k := int(floor(r * 40.0))
		return Color([gold, turq, gold, lapis, gold, red][k % 6], c.a)
	var collar: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.56, -0.045), 0.11, 0.085, &"chest"),
		RigBuilder.pt(Vector3(0, 1.52, -0.045), 0.18, 0.112, &"chest"),
		RigBuilder.pt(Vector3(0, 1.45, -0.045), 0.188, 0.12, &"chest"),
	]
	b.loft(collar, K.METAL, gold, gold.darkened(0.2), 22, 3, Vector3.FORWARD, false, false, rings)
	for k in 13:
		var a := lerpf(-1.3, 1.3, float(k) / 12.0)
		b.ellipsoid(Vector3(sin(a) * 0.188, 1.435, -0.045 - cos(a) * 0.12), Vector3(0.011, 0.018, 0.009), &"chest", K.METAL,
			turq if k % 2 == 0 else red, gold, 6)
	# 붉은 어깨걸이와 금 허리띠, 앞으로 늘어진 줄무늬 앞치마
	var sash: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(-0.16, 1.5, -0.03), 0.03, 0.01, &"chest"),
		RigBuilder.pt(Vector3(0.0, 1.2, -0.13), 0.05, 0.01, &"spine"),
		RigBuilder.pt(Vector3(0.14, 0.92, -0.08), 0.05, 0.01, &"root"),
	]
	b.loft(sash, K.CLOTH, red, red.darkened(0.3), 8, 3, Vector3.FORWARD)
	var belt: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.95, -0.005), 0.158, 0.118, &"root"),
		RigBuilder.pt(Vector3(0, 0.91, -0.005), 0.16, 0.12, &"root"),
	]
	b.loft(belt, K.METAL, gold, gold.darkened(0.25), 18, 2, Vector3.FORWARD, false, false)
	var apron := func(v: Vector3, _n: Vector3, c: Color) -> Color:
		return Color(red if fposmod(v.y * 22.0, 1.0) < 0.3 else (gold if fposmod(v.y * 22.0, 1.0) < 0.5 else lapis), c.a)
	var flap: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.9, -0.12), 0.035, 0.006, &"root"),
		RigBuilder.pt(Vector3(0, 0.78, -0.13), 0.045, 0.006, &"root"),
		RigBuilder.pt(Vector3(0, 0.66, -0.125), 0.05, 0.006, &"root"),
	]
	b.loft(flap, K.CLOTH, gold, gold, 8, 3, Vector3.FORWARD, true, true, apron)


# --- 스핑크스(사자 몸): 습힝킁승과 보스가 함께 쓴다 ---

## 사자 몸에 줄무늬 머릿수건, 금빛 날개, 이마의 보석. p: scale, wings(날개 크기), gem
static func sphinx(p: Dictionary) -> RigBuilder:
	var s: float = p.get("scale", 1.0)
	# 작은 몸(습힝킁승)은 귀엽게: 큰 눈과 통통한 뺨, 작은 두건과 짧은 날개. 큰 몸(스핑크스)은 위엄 있게:
	# 넓은 줄무늬 머릿수건과 가슴까지 늘어진 자락, 땋은 금빛 턱수염, 금 빛살 받침의 큰 이마 보석, 등을 덮는 큰 금빛 날개.
	var baby := s < 1.5
	var eye_col: Color = p.get("eye", Color(0.35, 0.7, 1.0))
	var tawny := Color(0.74, 0.56, 0.32)
	var cream := Color(0.9, 0.78, 0.56)
	# 큰 몸은 늑대형 머리 대신 사람 얼굴(_sphinx_face)을 붙인다. 뼈대(head, jaw, ear_l/r)는 같다.
	var b := SpeciesModels.wolf({"scale": s, "top": tawny, "bottom": cream, "saddle": tawny.darkened(0.12),
		"legs": tawny.lerp(cream, 0.3), "mane": float(p.get("mane", 1.6)), "eye": p.get("eye", Color(0.35, 0.7, 1.0)),
		"no_head": not baby})
	var rng := RandomNumberGenerator.new()
	rng.seed = 8800 + int(s * 10.0)
	var head := b.bone_pos(&"head")
	var chest := b.bone_pos(&"chest")
	var blue := Color(0.1, 0.2, 0.62)
	var gold := Color(0.96, 0.76, 0.3)
	var stripes := func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var band := 1.0 if sin((v.y - head.y) / s * 95.0) >= 0.0 else 0.0
		return Color(blue.lerp(gold, band), c.a)
	b.fur = 0.0
	# 갈기: 머릿수건 아래로 목을 두른 짙은 금갈색 털(큰 몸만 풍성하다)
	if not baby:
		b.fur = 1.0
		b.fur_length = 0.05 * s
		var mane_col := Color(0.56, 0.36, 0.16)
		for k in 3:
			var c := head.lerp(chest, 0.2 + k * 0.22) + Vector3(0, 0.01 - 0.02 * k, 0.03) * s
			b.ellipsoid(c, Vector3(0.15 + k * 0.012, 0.15 + k * 0.01, 0.1) * s, &"neck" if k < 2 else &"chest", K.FUR, mane_col,
				mane_col.darkened(0.3), 16)
		b.fur = 0.0
	# 머릿수건: 정수리를 덮고 뒤로 넘어가는 두건(큰 몸은 넓게 부푼다)과 얼굴 옆으로 늘어진 두 자락
	var hw := 0.85 if baby else 1.25
	var hood: Array[RigBuilder.P] = [
		RigBuilder.pt(head + Vector3(0, 0.08, -0.07) * s, 0.09 * s * hw, 0.045 * s, &"head"),
		RigBuilder.pt(head + Vector3(0, 0.085, 0.0) * s, 0.11 * s * hw, 0.07 * s, &"head"),
		RigBuilder.pt(head + Vector3(0, 0.055, 0.09) * s, 0.125 * s * hw, 0.08 * s, &"head"),
		RigBuilder.pt(head + Vector3(0, -0.02, 0.16) * s, 0.11 * s * hw, 0.065 * s, &"head"),
	]
	if not baby:
		# 큰 몸: 이마를 덮고 정수리에서 둥글게 부푼 두건(얼굴 위를 감싼다) → 뒤통수 → 등으로 땋아 내린 꼬리
		hood = [
			RigBuilder.pt(head + Vector3(0, 0.082, -0.094) * s, 0.082 * s, 0.03 * s, &"head"),
			RigBuilder.pt(head + Vector3(0, 0.104, -0.05) * s, 0.098 * s, 0.062 * s, &"head"),
			RigBuilder.pt(head + Vector3(0, 0.098, 0.03) * s, 0.112 * s, 0.08 * s, &"head"),
			RigBuilder.pt(head + Vector3(0, 0.04, 0.11) * s, 0.112 * s, 0.075 * s, &"head"),
			RigBuilder.pt(head + Vector3(0, -0.04, 0.17) * s, 0.075 * s, 0.05 * s, &"neck"),
			RigBuilder.pt(head + Vector3(0, -0.1, 0.22) * s, 0.04 * s, 0.03 * s, &"neck"),
		]
		_sphinx_face(b, head, s, eye_col, gold, blue, stripes)
	b.loft(hood, K.CLOTH, blue, blue, 18, 3, Vector3.UP, true, true, stripes)
	# 이마 띠(금)
	var band: Array[RigBuilder.P] = [
		RigBuilder.pt(head + Vector3(0, 0.06, -0.1) * s, 0.085 * s, 0.016 * s, &"head"),
		RigBuilder.pt(head + Vector3(0, 0.064, -0.08) * s, 0.09 * s, 0.018 * s, &"head"),
	]
	if not baby:
		# 큰 몸: 두건 앞자락을 따라 이마를 둥글게 두른 금 띠(보석이 그 가운데에 박힌다)
		band = []
		for i in 9:
			var a := lerpf(-1.25, 1.25, float(i) / 8.0)
			band.append(RigBuilder.pt(head + Vector3(0.09 * sin(a), 0.071, -0.048 - 0.074 * cos(a)) * s, 0.006 * s, 0.013 * s, &"head"))
	b.loft(band, K.METAL, gold, gold.darkened(0.25), 16 if baby else 8, 2, Vector3.UP, true, true)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var ear := StringName("ear_" + sn)
		if baby:
			var flap_c := head + Vector3(side * 0.09, -0.06, 0.0) * s
			b.ellipsoid(flap_c, Vector3(0.022, 0.08, 0.05) * s, ear, K.CLOTH, blue, blue, 10, Basis.IDENTITY, stripes)
	# 이마 보석(약점): 금 받침에 박힌 큰 푸른 보석과 둘레의 금 빛살. 드러나면 따로 붙인 빛이 켜진다.
	var gem := head + Vector3(0, 0.072, -0.128) * s
	var gr := 0.024 if baby else 0.03
	b.bald(gem, (gr + 0.03) * s)
	b.ellipsoid(gem + Vector3(0, 0, 0.006) * s, Vector3(gr + 0.016, gr + 0.014, 0.012) * s, &"head", K.METAL, gold, gold.darkened(0.3), 14)
	b.ellipsoid(gem, Vector3(gr, gr, gr * 0.6) * s, &"head", K.GLOW, Color(0.3, 0.78, 1.0))
	b.ellipsoid(gem + Vector3(-0.007, 0.008, -0.01) * s, Vector3(0.006, 0.006, 0.004) * s, &"head", K.GLOW, Color(0.85, 0.97, 1.0))
	if not baby:
		for i in 7:
			var a := PI * (float(i) / 6.0)
			var d := Vector3(cos(a), sin(a) * 0.9, 0.0)
			b.cone(gem + d * (gr + 0.012) * s + Vector3(0, 0, 0.004) * s, gem + d * (gr + 0.04) * s + Vector3(0, 0, 0.012) * s,
				0.006 * s, &"head", K.METAL, gold, Vector3.ZERO, 4)
		# 땋은 금빛 턱수염(마디마다 파란 띠)
		var chin := head + Vector3(0, -0.132, -0.088) * s
		for k in 5:
			var c := chin + Vector3(0, -0.024 * k, 0.004 * k) * s
			b.ellipsoid(c, Vector3(0.017, 0.015, 0.016) * s * (1.0 - k * 0.07), &"jaw", K.METAL, gold if k % 2 == 0 else blue, gold.darkened(0.2), 10)
		b.ellipsoid(chin + Vector3(0, -0.122, 0.022) * s, Vector3(0.019, 0.008, 0.017) * s, &"jaw", K.METAL, gold, gold.darkened(0.25), 10)
	else:
		# 큰 눈(반짝이는 점)과 통통한 뺨, 분홍 코끝
		for side: float in [-1.0, 1.0]:
			var eye := head + Vector3(side * 0.0468, 0.018, -0.13) * s
			b.eye(eye, 0.024 * s, &"head", Vector3(side * 0.45, 0.05, -1.0), eye_col, Color(0.1, 0.07, 0.05), 0.55, 1.0)
			b.ellipsoid(eye + Vector3(-side * 0.006, 0.01, -0.02) * s, Vector3(0.006, 0.006, 0.004) * s, &"head", K.GLOW, Color(1, 1, 1))
			b.fur = 0.6
			b.ellipsoid(head + Vector3(side * 0.06, -0.035, -0.12) * s, Vector3(0.035, 0.03, 0.035) * s, &"head", K.FUR, cream, cream)
			b.fur = 0.0
		b.ellipsoid(head + Vector3(0, -0.012, -0.29) * s, Vector3(0.016, 0.012, 0.012) * s, &"head", K.SKIN, Color(0.9, 0.5, 0.5))
	# 금빛 날개: 어깨 위에서 등을 따라 뒤로 접혀 있다(덮깃 → 긴 깃 세 겹, 깃 끝은 파랗다).
	var wing_size: float = p.get("wings", 1.0)
	var ws := s * wing_size * (0.7 if baby else 1.25)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var wb := StringName("wing_" + sn)
		var root := chest + Vector3(side * 0.08, 0.13, 0.02) * s
		b.bone(wb, &"chest", root)
		var lift := Vector3(side * 0.35, 0.55, 1.0)
		var rows := 2 if baby else 3
		for r in rows:
			var a := root + Vector3(side * 0.01, 0.01 + r * 0.035, -0.02 + r * 0.01) * ws
			var c := root + Vector3(side * (0.05 + r * 0.03), 0.12 + r * 0.05, 0.06 + r * 0.03) * ws
			var flen := (0.13 + r * 0.1) * ws
			var col := gold.lerp(Color(0.92, 0.6, 0.2), r * 0.3)
			var tipc := blue.lightened(0.15) if r == rows - 1 else gold.lightened(0.2)
			DesertModelKit.feather_row(b, a, c, 5 + r, lift + Vector3(0, -0.15 * r, 0), flen, 0.058 * ws, wb, col, tipc, rng, side * 0.3)
	b.socket(&"gem", &"head", Transform3D(Basis(), gem - head))
	b.socket(&"wing_l", &"wing_l", Transform3D(Basis(), Vector3(-0.08, 0.1, 0.2) * s * wing_size))
	b.socket(&"wing_r", &"wing_r", Transform3D(Basis(), Vector3(0.08, 0.1, 0.2) * s * wing_size))
	b.socket(&"body", &"chest", Transform3D(Basis(), Vector3(0, -0.05, 0.25) * s))
	return b


## 큰 스핑크스의 사람 얼굴(머리 뼈 head·jaw에 붙는다): 짧고 납작한 얼굴, 도톰한 입술과 곧은 코, 검은 눈화장의 아몬드 눈,
## 그리고 얼굴 양옆을 감싸 어깨 앞까지 내려오는 줄무늬 머릿수건 자락(관자놀이에서 넓게 벌어진다).
## 머리 위·뒤의 두건과 이마 띠·보석·턱수염은 sphinx()가 만든다. 좌표는 머리 뼈 기준(× s).
static func _sphinx_face(b: RigBuilder, head: Vector3, s: float, eye_col: Color, gold: Color, blue: Color, stripes: Callable) -> void:
	var F := func(x: float, y: float, z: float) -> Vector3: return head + Vector3(x, y, z) * s
	var skin := Color(0.82, 0.63, 0.42)
	var shade := Color(0.6, 0.43, 0.28)
	var lip := Color(0.66, 0.38, 0.3)
	var kohl := Color(0.06, 0.05, 0.06)
	# 피부: 볼과 콧날은 밝고, 눈두덩·입가는 조금 짙다(햇빛에 그은 금빛 살결).
	var skin_paint := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var local := (v - head) / s
		var socket := smoothstep(0.03, 0.0, Vector2(absf(local.x) - 0.032, (local.y - 0.018) * 1.4).length())
		var col := c.lerp(c.darkened(0.18), socket * 0.6)
		col = col.lerp(col.lightened(0.08), smoothstep(0.3, 0.9, -n.z) * 0.5)
		return Color(col, c.a)
	b.fur = 0.0
	# 머리뼈(두건 속)와 목 앞
	b.ellipsoid(F.call(0, 0.03, -0.005), Vector3(0.082, 0.088, 0.098) * s, &"head", K.SKIN, skin, shade, 14)
	# 얼굴: 턱끝에서 이마까지 세로로 이은 납작한 달걀꼴(앞뒤가 얕다)
	var face: Array[RigBuilder.P] = [
		RigBuilder.pt(F.call(0, -0.122, -0.074), 0.022 * s, 0.02 * s, &"jaw"),
		RigBuilder.pt(F.call(0, -0.108, -0.078), 0.04 * s, 0.034 * s, &"jaw"),
		RigBuilder.pt(F.call(0, -0.078, -0.072), 0.057 * s, 0.05 * s, &"jaw"),
		RigBuilder.pt(F.call(0, -0.055, -0.068), 0.066 * s, 0.056 * s, &"head"),
		RigBuilder.pt(F.call(0, -0.022, -0.062), 0.079 * s, 0.062 * s, &"head"),
		RigBuilder.pt(F.call(0, 0.018, -0.058), 0.084 * s, 0.065 * s, &"head"),
		RigBuilder.pt(F.call(0, 0.055, -0.055), 0.082 * s, 0.062 * s, &"head"),
		RigBuilder.pt(F.call(0, 0.088, -0.048), 0.068 * s, 0.05 * s, &"head"),
	]
	b.loft(face, K.SKIN, skin, shade, 22, 4, Vector3.FORWARD, true, true, skin_paint)
	# 광대와 턱선
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(F.call(side * 0.04, -0.01, -0.106), Vector3(0.022, 0.015, 0.016) * s, &"head", K.SKIN, skin.lightened(0.04), shade)
	# 코: 곧은 콧대, 둥근 코끝과 콧방울
	var nose: Array[RigBuilder.P] = [
		RigBuilder.pt(F.call(0, 0.036, -0.118), 0.011 * s, 0.007 * s, &"head"),
		RigBuilder.pt(F.call(0, 0.004, -0.129), 0.013 * s, 0.011 * s, &"head"),
		RigBuilder.pt(F.call(0, -0.02, -0.139), 0.017 * s, 0.014 * s, &"head"),
		RigBuilder.pt(F.call(0, -0.031, -0.13), 0.018 * s, 0.009 * s, &"head"),
	]
	b.loft(nose, K.SKIN, skin.lightened(0.05), shade, 12, 3, Vector3.FORWARD, true, true)
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(F.call(side * 0.015, -0.027, -0.127), Vector3(0.009, 0.007, 0.009) * s, &"head", K.SKIN, skin, shade)
		b.ellipsoid(F.call(side * 0.008, -0.033, -0.132), Vector3(0.004, 0.0025, 0.003) * s, &"head", K.SKIN, Color(0.2, 0.12, 0.08))
	# 입술: 도톰한 윗입술·아랫입술과 그 사이 어두운 선, 입꼬리
	b.ellipsoid(F.call(0, -0.051, -0.126), Vector3(0.027, 0.008, 0.011) * s, &"head", K.SKIN, lip, lip.darkened(0.2))
	b.ellipsoid(F.call(0, -0.067, -0.122), Vector3(0.023, 0.009, 0.012) * s, &"jaw", K.SKIN, lip.lightened(0.05), lip.darkened(0.15))
	b.ellipsoid(F.call(0, -0.0585, -0.126), Vector3(0.026, 0.0022, 0.008) * s, &"head", K.SKIN, Color(0.18, 0.08, 0.06))
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(F.call(side * 0.027, -0.059, -0.118), Vector3(0.004, 0.004, 0.004) * s, &"head", K.SKIN, shade.darkened(0.2))
	# 눈: 아몬드꼴 눈(금빛 홍채), 두툼한 윗눈꺼풀, 눈꼬리로 길게 뺀 검은 눈화장과 가는 눈썹
	for side: float in [-1.0, 1.0]:
		var ec := F.call(side * 0.034, 0.017, -0.111) as Vector3
		b.eye(ec, 0.0118 * s, &"head", Vector3(side * 0.12, -0.05, -1.0), eye_col, Color(0.93, 0.89, 0.8), 0.32, 0.72)
		b.ellipsoid(ec + Vector3(0, 0.0085, -0.002) * s, Vector3(0.017, 0.0065, 0.012) * s, &"head", K.SKIN, skin, shade, 12,
			Basis(Vector3.BACK, side * -0.12))
		b.ellipsoid(ec + Vector3(side * 0.004, 0.004, -0.009) * s, Vector3(0.019, 0.0024, 0.004) * s, &"head", K.SKIN, kohl, kohl, 10,
			Basis(Vector3.BACK, side * -0.1))
		b.ellipsoid(ec + Vector3(side * 0.02, 0.0, -0.006) * s, Vector3(0.012, 0.0022, 0.004) * s, &"head", K.SKIN, kohl, kohl, 8,
			Basis(Vector3.BACK, side * 0.12))
		b.ellipsoid(ec + Vector3(side * 0.002, -0.0065, -0.007) * s, Vector3(0.015, 0.0018, 0.004) * s, &"head", K.SKIN, kohl, kohl, 8)
		b.ellipsoid(F.call(side * 0.036, 0.039, -0.113), Vector3(0.021, 0.0035, 0.006) * s, &"head", K.SKIN, Color(0.16, 0.1, 0.07),
			Color(0.16, 0.1, 0.07), 8, Basis(Vector3.BACK, side * -0.14))
	# 머릿수건 자락: 관자놀이에서 얼굴 양옆을 감싸고(넓은 날개) 어깨 앞으로 내려오는 줄무늬 판
	for side: float in [-1.0, 1.0]:
		var lap: Array[RigBuilder.P] = [
			RigBuilder.pt(F.call(side * 0.086, 0.085, -0.072), 0.012 * s, 0.03 * s, &"head"),
			RigBuilder.pt(F.call(side * 0.096, 0.04, -0.06), 0.014 * s, 0.055 * s, &"head"),
			RigBuilder.pt(F.call(side * 0.103, -0.03, -0.05), 0.015 * s, 0.07 * s, &"head"),
			RigBuilder.pt(F.call(side * 0.112, -0.11, -0.052), 0.015 * s, 0.075 * s, &"neck"),
			RigBuilder.pt(F.call(side * 0.12, -0.2, -0.06), 0.013 * s, 0.062 * s, &"neck"),
			RigBuilder.pt(F.call(side * 0.12, -0.24, -0.062), 0.012 * s, 0.05 * s, &"neck"),
		]
		b.loft(lap, K.CLOTH, blue, blue, 12, 3, Vector3.FORWARD, true, true, stripes)
		# 자락 가장자리의 금 테
		var edge: Array[RigBuilder.P] = [
			RigBuilder.pt(F.call(side * 0.088, 0.085, -0.1), 0.006 * s, 0.006 * s, &"head"),
			RigBuilder.pt(F.call(side * 0.096, 0.04, -0.114), 0.006 * s, 0.006 * s, &"head"),
			RigBuilder.pt(F.call(side * 0.103, -0.03, -0.12), 0.006 * s, 0.006 * s, &"head"),
			RigBuilder.pt(F.call(side * 0.112, -0.11, -0.126), 0.006 * s, 0.006 * s, &"neck"),
			RigBuilder.pt(F.call(side * 0.12, -0.24, -0.11), 0.006 * s, 0.006 * s, &"neck"),
		]
		b.loft(edge, K.METAL, gold, gold.darkened(0.2), 8, 3, Vector3.FORWARD, true, true)
