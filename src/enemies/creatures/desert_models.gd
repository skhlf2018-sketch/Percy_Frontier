class_name DesertModels
extends RefCounted
## 2지역 세디아의 생물 모델(SpeciesModels가 모델 id로 부른다). 좌표: 앞 = -Z, 위 = +Y, 원점 = 몸 아래 땅.
## - 선인장 괴물 셋: 가만히 있으면 여느 선인장과 같은 실루엣(눈·입은 깨어날 때만 보이는 따로 붙인 부품이다)
##   가시 선인장(팔 든 기둥) · 통선인장(둥근 통) · 선인장 거인(두 다리로 걷는 기둥)
## - 독전갈(집게·등 위로 치켜든 꼬리) · 모래굴 벌레(둥근 입의 세운 몸) · 모래 독수리(넓은 날개)
## - 붕대 미라(붕대를 감은 마른 사람) · 습힝킁승과 스핑크스(사자 몸, 줄무늬 머릿수건, 금빛 날개)
## 모양은 알아볼 수 있는 정도로 만든다(그래픽 담당이 다듬는다).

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
	b.pattern = _cactus_paint(12.0)
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"body", &"root", Vector3(0, 0.5, 0))
	b.bone(&"trunk", &"body", Vector3(0, 1.4, 0))
	b.bone(&"head", &"trunk", Vector3(0, 2.2, 0))
	b.bone(&"arm_upper_l", &"body", Vector3(-0.3, 1.0, 0))
	b.bone(&"arm_lower_l", &"arm_upper_l", Vector3(-0.72, 1.1, 0))
	b.bone(&"arm_upper_r", &"trunk", Vector3(0.3, 1.55, 0))
	b.bone(&"arm_lower_r", &"arm_upper_r", Vector3(0.66, 1.62, 0))
	b.section = _ribbed(0.09, 12.0)
	var trunk: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, -0.25, 0), 0.36, 0.36, &"root"),
		RigBuilder.pt(Vector3(0, 0.4, 0), 0.38, 0.38, &"body"),
		RigBuilder.pt(Vector3(0, 1.2, 0), 0.36, 0.36, &"body"),
		RigBuilder.pt(Vector3(0, 1.8, 0), 0.34, 0.34, &"trunk"),
		RigBuilder.pt(Vector3(0, 2.3, 0), 0.3, 0.3, &"head"),
		RigBuilder.pt(Vector3(0, 2.58, 0), 0.2, 0.2, &"head"),
		RigBuilder.pt(Vector3(0, 2.7, 0), 0.05, 0.05, &"head"),
	]
	b.loft(trunk, K.SPORE, CACTUS, CACTUS_DARK, 24, 4, Vector3.FORWARD, true, true)
	b.section = _ribbed(0.1, 8.0)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var up := StringName("arm_upper_" + sn)
		var lo := StringName("arm_lower_" + sn)
		var y0 := 1.0 if side < 0.0 else 1.55
		var top := 2.05 if side < 0.0 else 2.3
		var arm: Array[RigBuilder.P] = [
			RigBuilder.pt(Vector3(side * 0.18, y0, 0), 0.17, 0.17, &"body" if side < 0.0 else &"trunk"),
			RigBuilder.pt(Vector3(side * 0.5, y0 + 0.02, 0), 0.16, 0.16, up),
			RigBuilder.pt(Vector3(side * 0.74, y0 + 0.14, 0), 0.16, 0.16, lo),
			RigBuilder.pt(Vector3(side * 0.78, y0 + 0.5, 0), 0.15, 0.15, lo),
			RigBuilder.pt(Vector3(side * 0.78, top - 0.12, 0), 0.13, 0.13, lo),
			RigBuilder.pt(Vector3(side * 0.78, top, 0), 0.05, 0.05, lo),
		]
		b.loft(arm, K.SPORE, CACTUS, CACTUS_DARK, 16, 3, Vector3.FORWARD, true, true)
		_spines(b, rng, lo, Vector3(side * 0.78, 0, 0), y0 + 0.2, top - 0.1, 0.15, 6, 0.09)
	b.section = Callable()
	_spines(b, rng, &"body", Vector3.ZERO, 0.3, 1.3, 0.37, 12, 0.1)
	_spines(b, rng, &"trunk", Vector3.ZERO, 1.4, 2.4, 0.33, 10, 0.1)
	# 꼭대기 꽃봉오리(약점): 분홍 꽃잎과 노란 수술
	for i in 5:
		var a := TAU * i / 5.0
		b.ellipsoid(Vector3(sin(a) * 0.09, 2.72, cos(a) * 0.09), Vector3(0.07, 0.04, 0.11), &"head", K.SPORE,
			Color(0.95, 0.4, 0.55), Color(0.8, 0.25, 0.4), 8, Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.5))
	b.ellipsoid(Vector3(0, 2.74, 0), Vector3(0.05, 0.04, 0.05), &"head", K.SPORE, Color(1.0, 0.85, 0.3))
	b.socket(&"flower", &"head", Transform3D(Basis(), Vector3(0, 0.5, 0)))
	b.socket(&"eye_l", &"trunk", Transform3D(Basis(), Vector3(-0.13, 0.55, -0.31)))
	b.socket(&"eye_r", &"trunk", Transform3D(Basis(), Vector3(0.13, 0.55, -0.31)))
	b.socket(&"mouth", &"trunk", Transform3D(Basis(), Vector3(0, 0.25, -0.34)))
	return b


# --- 통선인장: 둥근 통(1.15m), 굵은 골과 갈고리 가시, 꼭대기 꽃 ---

static func barrel_cactus() -> RigBuilder:
	var b := RigBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 733
	var green := Color(0.34, 0.5, 0.28)
	b.pattern = _cactus_paint(16.0)
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"body", &"root", Vector3(0, 0.55, 0))
	b.bone(&"head", &"body", Vector3(0, 1.0, 0))
	b.section = _ribbed(0.12, 16.0)
	var barrel: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.0, 0), 0.32, 0.32, &"body"),
		RigBuilder.pt(Vector3(0, 0.18, 0), 0.52, 0.52, &"body"),
		RigBuilder.pt(Vector3(0, 0.52, 0), 0.62, 0.62, &"body"),
		RigBuilder.pt(Vector3(0, 0.85, 0), 0.55, 0.55, &"body"),
		RigBuilder.pt(Vector3(0, 1.04, 0), 0.35, 0.35, &"head"),
		RigBuilder.pt(Vector3(0, 1.12, 0), 0.08, 0.08, &"head"),
	]
	b.loft(barrel, K.SPORE, green, green.darkened(0.3), 32, 4, Vector3.FORWARD, true, true)
	b.section = Callable()
	# 갈고리 가시: 붉은빛이 도는 굵은 가시
	for i in 36:
		var a := TAU * float(i % 16) / 16.0 + rng.randf_range(-0.05, 0.05)
		var y := rng.randf_range(0.15, 0.98)
		var r := 0.62 * sin(clampf(y / 1.1, 0.05, 0.95) * PI) + 0.04
		var base := Vector3(sin(a) * r, y, cos(a) * r)
		var out := Vector3(sin(a), 0.15, cos(a)).normalized()
		b.cone(base, base + out * 0.14, 0.012, &"body", K.HORN, Color(0.85, 0.55, 0.35), Vector3(0, -0.03, 0), 4,
			Color(0.95, 0.85, 0.6))
	for i in 3:
		var a := TAU * i / 3.0
		var c := Vector3(sin(a) * 0.14, 1.12, cos(a) * 0.14)
		b.ellipsoid(c, Vector3(0.08, 0.05, 0.08), &"head", K.SPORE, Color(1.0, 0.75, 0.2), Color(0.9, 0.45, 0.15), 8)
	b.socket(&"flower", &"head", Transform3D(Basis(), Vector3(0, 0.12, 0)))
	b.socket(&"eye_l", &"body", Transform3D(Basis(), Vector3(-0.2, 0.2, -0.55)))
	b.socket(&"eye_r", &"body", Transform3D(Basis(), Vector3(0.2, 0.2, -0.55)))
	b.socket(&"mouth", &"body", Transform3D(Basis(), Vector3(0, -0.05, -0.6)))
	return b


# --- 선인장 거인: 두 다리로 걷는 기둥 선인장(3.9m), 가슴의 붉은 심장꽃 ---

static func cactus_giant() -> RigBuilder:
	var b := RigBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 907
	var green := Color(0.28, 0.46, 0.24)
	b.pattern = _cactus_paint(14.0)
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
	b.section = _ribbed(0.08, 14.0)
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
	b.loft(body, K.SPORE, green, green.darkened(0.3), 28, 4, Vector3.FORWARD, true, true)
	b.section = _ribbed(0.1, 8.0)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		var a0 := b.bone_pos(au)
		var a1 := b.bone_pos(al)
		var a2 := b.bone_pos(hd)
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
		b.loft(arm, K.SPORE, green, green.darkened(0.3), 16, 3, Vector3.FORWARD, true, true)
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		var l0 := b.bone_pos(lu)
		var l1 := b.bone_pos(ll)
		var l2 := b.bone_pos(ft)
		var leg: Array[RigBuilder.P] = [
			RigBuilder.pt(l0 + Vector3(0, 0.1, 0), 0.3, 0.3, &"root"),
			RigBuilder.pt(l0.lerp(l1, 0.5), 0.27, 0.27, lu),
			RigBuilder.pt(l1, 0.25, 0.25, ll),
			RigBuilder.pt(l1.lerp(l2, 0.6), 0.27, 0.27, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.05, 0), 0.34, 0.34, ft),
			RigBuilder.pt(l2 + Vector3(0, -0.12, 0), 0.38, 0.38, ft),
		]
		b.loft(leg, K.SPORE, green, green.darkened(0.3), 16, 3, Vector3.FORWARD, true, true)
		# 발: 땅을 움켜쥔 뿌리 갈래
		for k in 4:
			var a := TAU * k / 4.0 + 0.4
			var base := l2 + Vector3(sin(a) * 0.25, -0.1, cos(a) * 0.25)
			b.cone(base, base + Vector3(sin(a) * 0.35, -0.08, cos(a) * 0.35), 0.06, ft, K.WOOD, Color(0.45, 0.36, 0.24),
				Vector3(0, 0.04, 0), 6)
		_spines(b, rng, al, Vector3(a1.x, 0, a1.z), 1.6, 2.1, 0.22, 6, 0.12)
	b.section = Callable()
	_spines(b, rng, &"spine", Vector3.ZERO, 1.4, 2.3, 0.6, 14, 0.14)
	_spines(b, rng, &"chest", Vector3.ZERO, 2.3, 3.0, 0.58, 10, 0.14)
	_spines(b, rng, &"head", Vector3.ZERO, 3.1, 3.7, 0.42, 10, 0.12)
	# 가슴의 심장꽃(약점): 붉은 꽃잎
	var heart := Vector3(0, 2.5, -0.56)
	for i in 6:
		var a := TAU * i / 6.0
		b.ellipsoid(heart + Vector3(cos(a) * 0.1, sin(a) * 0.1, 0.0), Vector3(0.1, 0.1, 0.04), &"chest", K.SPORE,
			Color(0.9, 0.18, 0.25), Color(0.7, 0.1, 0.18), 8, Basis(Vector3.FORWARD, a))
	b.ellipsoid(heart + Vector3(0, 0, -0.03), Vector3(0.06, 0.06, 0.04), &"chest", K.SPORE, Color(1.0, 0.85, 0.3))
	# 머리 꽃관
	for i in 4:
		var a := TAU * i / 4.0
		b.ellipsoid(Vector3(sin(a) * 0.12, 3.9, cos(a) * 0.12), Vector3(0.08, 0.05, 0.12), &"head", K.SPORE,
			Color(1.0, 0.55, 0.65), Color(0.85, 0.35, 0.5), 8, Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.5))
	b.socket(&"heart", &"chest", Transform3D(Basis(), heart - b.bone_pos(&"chest")))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.3, 0)))
	b.socket(&"eye_l", &"head", Transform3D(Basis(), Vector3(-0.16, 0.25, -0.36)))
	b.socket(&"eye_r", &"head", Transform3D(Basis(), Vector3(0.16, 0.25, -0.36)))
	b.socket(&"mouth", &"head", Transform3D(Basis(), Vector3(0, -0.02, -0.44)))
	return b


# --- 독전갈: 납작한 몸, 큰 집게 둘, 다리 여덟, 등 위로 말아 올린 꼬리와 독주머니 ---

static func venom_scorpion() -> RigBuilder:
	var b := RigBuilder.new()
	var top := Color(0.2, 0.13, 0.08)
	var bottom := Color(0.38, 0.28, 0.17)
	var venom := Color(0.45, 0.85, 0.2)
	b.pattern = SpeciesModels.mottle(0.12, 6.0)
	b.bone(&"root", &"", Vector3(0, 0.42, 0))
	b.bone(&"head", &"root", Vector3(0, 0.46, -0.5))
	b.bone(&"jaw", &"head", Vector3(0, 0.4, -0.72))
	b.bone(&"abdomen", &"root", Vector3(0, 0.42, 0.3))
	b.bone(&"tail1", &"abdomen", Vector3(0, 0.5, 0.82))
	b.bone(&"tail2", &"tail1", Vector3(0, 0.92, 1.02))
	b.bone(&"tail3", &"tail2", Vector3(0, 1.36, 0.92))
	b.bone(&"tail4", &"tail3", Vector3(0, 1.62, 0.58))
	b.bone(&"tail5", &"tail4", Vector3(0, 1.64, 0.22))
	# 몸: 머리가슴 + 마디진 배
	b.ellipsoid(Vector3(0, 0.46, -0.42), Vector3(0.36, 0.16, 0.34), &"head", K.CHITIN, top, bottom, 16)
	for i in 5:
		var z := -0.08 + i * 0.2
		var w := 0.38 - absf(i - 1.5) * 0.04
		b.ellipsoid(Vector3(0, 0.44, z), Vector3(w, 0.15, 0.13), &"abdomen" if i > 1 else &"root", K.CHITIN, top, bottom, 14)
	# 꼬리 마디
	var tp: Array[Vector3] = [b.bone_pos(&"tail1"), b.bone_pos(&"tail2"), b.bone_pos(&"tail3"), b.bone_pos(&"tail4"),
		b.bone_pos(&"tail5")]
	var tb: Array[StringName] = [&"tail1", &"tail2", &"tail3", &"tail4", &"tail5"]
	b.ellipsoid(Vector3(0, 0.46, 0.66), Vector3(0.12, 0.1, 0.14), &"abdomen", K.CHITIN, top, bottom, 10)
	for i in 4:
		var mid := tp[i].lerp(tp[i + 1], 0.5)
		var dir := (tp[i + 1] - tp[i]).normalized()
		var r := 0.12 - i * 0.012
		b.ellipsoid(mid, Vector3(r, r, tp[i].distance_to(tp[i + 1]) * 0.58), tb[i], K.CHITIN, top, bottom, 10,
			Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.BACK) * Basis(Vector3.UP, PI))
	# 독주머니(약점)와 독침
	var bulb := tp[4] + Vector3(0, -0.04, -0.1)
	b.ellipsoid(bulb, Vector3(0.13, 0.11, 0.16), &"tail5", K.WET_SKIN, venom, venom.darkened(0.3), 12)
	b.cone(bulb + Vector3(0, -0.04, -0.12), bulb + Vector3(0, -0.32, -0.3), 0.04, &"tail5", K.HORN, Color(0.15, 0.12, 0.1),
		Vector3(0, 0.05, -0.05), 6, Color(0.6, 1.0, 0.3))
	# 집게: 위팔 + 아래팔 + 집게 손
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var up := StringName("arm_upper_" + sn)
		var lo := StringName("arm_lower_" + sn)
		b.bone(up, &"head", Vector3(side * 0.28, 0.46, -0.62))
		b.bone(lo, up, Vector3(side * 0.52, 0.48, -0.95))
		var a0 := b.bone_pos(up)
		var a1 := b.bone_pos(lo)
		var arm: Array[RigBuilder.P] = [
			RigBuilder.pt(a0, 0.07, 0.06, up),
			RigBuilder.pt(a0.lerp(a1, 0.5), 0.065, 0.055, up),
			RigBuilder.pt(a1, 0.07, 0.06, lo),
		]
		b.loft(arm, K.CHITIN, top, bottom, 10, 3)
		var claw := a1 + Vector3(side * 0.06, 0.0, -0.22)
		b.ellipsoid(claw, Vector3(0.13, 0.09, 0.2), lo, K.CHITIN, top.lightened(0.05), bottom, 12)
		b.cone(claw + Vector3(-side * 0.03, 0.02, -0.15), claw + Vector3(-side * 0.08, 0.02, -0.42), 0.05, lo, K.CHITIN, top,
			Vector3(-side * 0.03, 0, 0), 6, Color(0.1, 0.07, 0.05))
		b.cone(claw + Vector3(side * 0.05, -0.02, -0.15), claw + Vector3(side * 0.01, -0.02, -0.38), 0.04, lo, K.CHITIN, top,
			Vector3(side * 0.03, 0, 0), 6, Color(0.1, 0.07, 0.05))
	# 다리 여덟(왼0 오0 왼1 오1 …)
	for k in 4:
		for side: float in [-1.0, 1.0]:
			var i := k * 2 + (0 if side < 0.0 else 1)
			var z := -0.42 + k * 0.2
			var hip := Vector3(side * 0.3, 0.42, z)
			var knee := Vector3(side * 0.62, 0.62, z + (k - 1.5) * 0.08)
			var foot := Vector3(side * 0.86, 0.02, z + (k - 1.5) * 0.18)
			CrawlerModels._leg(b, i, hip, knee, foot, 0.05, 0.035, K.CHITIN, top, bottom, &"root")
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(side * 0.07, 0.6, -0.66), Vector3(0.025, 0.025, 0.025), &"head", K.EYE, Color(0.05, 0.03, 0.02))
	b.socket(&"stinger", &"tail5", Transform3D(Basis(), bulb - tp[4]))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.02, 0.05)))
	b.socket(&"back", &"root", Transform3D(Basis(), Vector3(0, 0.12, 0.05)))
	return b


# --- 모래굴 벌레: 모래에서 솟은 마디진 몸(3m), 위를 향한 둥근 입과 이빨 고리 ---

static func sand_worm() -> RigBuilder:
	var b := RigBuilder.new()
	var top := Color(0.82, 0.7, 0.52)
	var bottom := Color(0.66, 0.53, 0.38)
	b.pattern = func(v: Vector3, _n: Vector3, c: Color) -> Color:
		# 마디 사이 짙은 띠
		var band := smoothstep(0.75, 1.0, absf(sin(v.y * 7.5)))
		return Color(c.lerp(c.darkened(0.35), band * 0.6), c.a)
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"body", &"root", Vector3(0, 0.6, 0))
	b.bone(&"seg1", &"body", Vector3(0, 1.25, 0))
	b.bone(&"seg2", &"seg1", Vector3(0, 1.9, -0.05))
	b.bone(&"head", &"seg2", Vector3(0, 2.45, -0.18))
	b.section = func(th: float, c: Vector3) -> float:
		return 1.0 + 0.06 * cos(c.y * 15.0) + 0.02 * cos(th * 6.0)
	var body: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, -0.6, 0), 0.5, 0.5, &"root"),
		RigBuilder.pt(Vector3(0, 0.2, 0), 0.5, 0.5, &"body"),
		RigBuilder.pt(Vector3(0, 0.9, 0), 0.46, 0.46, &"body"),
		RigBuilder.pt(Vector3(0, 1.5, -0.02), 0.44, 0.44, &"seg1"),
		RigBuilder.pt(Vector3(0, 2.1, -0.1), 0.42, 0.42, &"seg2"),
		RigBuilder.pt(Vector3(0, 2.55, -0.25), 0.44, 0.44, &"head"),
		RigBuilder.pt(Vector3(0, 2.72, -0.33), 0.4, 0.4, &"head"),
	]
	b.loft(body, K.HIDE, top, bottom, 20, 4, Vector3.FORWARD, true, false)
	b.section = Callable()
	# 입: 붉은 목구멍(약점)과 안쪽을 향한 이빨 고리 둘
	var mouth := Vector3(0, 2.72, -0.33)
	b.ellipsoid(mouth + Vector3(0, -0.05, 0.02), Vector3(0.36, 0.08, 0.36), &"head", K.WET_SKIN, Color(0.5, 0.08, 0.1),
		Color(0.3, 0.04, 0.05), 16, Basis(Vector3.RIGHT, -0.3))
	for ring in 2:
		var rr := 0.36 - ring * 0.12
		for i in 12:
			var a := TAU * i / 12.0 + ring * 0.25
			var base := mouth + Vector3(cos(a) * rr, 0.02 - ring * 0.04, sin(a) * rr * 0.95)
			var inward := (mouth - base).normalized() + Vector3(0, 0.6, 0)
			b.cone(base, base + inward.normalized() * 0.14, 0.025, &"head", K.TEETH, Color(0.95, 0.92, 0.82), Vector3.ZERO, 5)
	b.socket(&"mouth", &"head", Transform3D(Basis(), mouth - b.bone_pos(&"head")))
	b.socket(&"body", &"seg1", Transform3D.IDENTITY)
	return b


# --- 모래 독수리: 넓은 날개(2.6m), 흰 목도리 깃, 털 없는 분홍 머리, 갈고리 부리 ---

static func dune_vulture() -> RigBuilder:
	var b := RigBuilder.new()
	var brown := Color(0.3, 0.22, 0.16)
	var light := Color(0.5, 0.4, 0.3)
	b.pattern = SpeciesModels.mottle(0.1, 9.0)
	b.fur_length = 0.02
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"neck", &"root", Vector3(0, 0.1, -0.32))
	b.bone(&"head", &"neck", Vector3(0, 0.2, -0.48))
	b.bone(&"jaw", &"head", Vector3(0, 0.18, -0.62))
	b.ellipsoid(Vector3(0, 0, 0.0), Vector3(0.2, 0.17, 0.42), &"root", K.FUR, brown, light, 16)
	b.ellipsoid(Vector3(0, 0.08, -0.3), Vector3(0.14, 0.12, 0.1), &"neck", K.FUR, Color(0.92, 0.9, 0.86), Color(0.8, 0.78, 0.72), 12)
	b.fur = 0.0
	b.ellipsoid(Vector3(0, 0.2, -0.5), Vector3(0.07, 0.07, 0.09), &"head", K.SKIN, Color(0.85, 0.55, 0.5), Color(0.7, 0.4, 0.38), 12)
	b.cone(Vector3(0, 0.21, -0.57), Vector3(0, 0.15, -0.72), 0.035, &"head", K.HORN, Color(0.86, 0.8, 0.6),
		Vector3(0, -0.03, 0), 6, Color(0.3, 0.25, 0.2))
	for side: float in [-1.0, 1.0]:
		b.eye(Vector3(side * 0.05, 0.23, -0.55), 0.014, &"head", Vector3(side * 0.6, 0.1, -1.0), Color(0.9, 0.6, 0.15))
	# 날개: 위·아래 마디의 넓은 깃 판, 끝에 손가락 같은 첫째 깃
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var up := StringName("wing_upper_" + sn)
		var lo := StringName("wing_lower_" + sn)
		b.bone(up, &"root", Vector3(side * 0.16, 0.07, -0.08))
		b.bone(lo, up, Vector3(side * 0.7, 0.09, -0.05))
		b.flap(Vector3(side * 0.43, 0.07, 0.02), Vector2(0.3, 0.3), 0.03, up, K.FUR_THIN, brown, Basis.IDENTITY)
		b.flap(Vector3(side * 0.95, 0.08, 0.06), Vector2(0.28, 0.27), 0.025, lo, K.FUR_THIN, brown.darkened(0.15), Basis.IDENTITY)
		for f in 5:
			var fz := -0.12 + f * 0.07
			b.flap(Vector3(side * 1.28, 0.08, fz + 0.1), Vector2(0.14, 0.035), 0.012, lo, K.FUR_THIN, Color(0.15, 0.12, 0.1),
				Basis(Vector3.UP, side * (0.25 - f * 0.12)))
	# 꼬리깃과 발톱
	b.flap(Vector3(0, 0.0, 0.5), Vector2(0.16, 0.18), 0.02, &"root", K.FUR_THIN, brown.darkened(0.1), Basis.IDENTITY)
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * 0.08, -0.17, 0.08)
		for c: float in [-1.0, 0.0, 1.0]:
			b.cone(foot, foot + Vector3(c * 0.04, -0.05, -0.06), 0.012, &"root", K.HORN, Color(0.12, 0.1, 0.08), Vector3.ZERO, 4)
	b.socket(&"head", &"head", Transform3D.IDENTITY)
	return b


# --- 붕대 미라: 붕대를 감은 마른 사람(1.85m), 파랗게 빛나는 눈, 늘어진 붕대 자락 ---

## p: priest(미라 사제: 줄무늬 금빛 머리쓰개, 금 가면, 붉은 어깨걸이, 지팡이 자리)
static func bandage_mummy(p: Dictionary = {}) -> RigBuilder:
	var b := RigBuilder.new()
	var priest: bool = p.get("priest", false)
	var cloth := Color(0.8, 0.74, 0.6) if not priest else Color(0.62, 0.55, 0.44)
	var shadow := Color(0.55, 0.48, 0.36) if not priest else Color(0.4, 0.34, 0.26)
	b.pattern = func(v: Vector3, _n: Vector3, c: Color) -> Color:
		# 비스듬히 감긴 붕대 띠와 그 사이 틈, 얼룩
		var wrap := sin((v.y * 22.0 + atan2(v.x, v.z) * 2.0))
		var gap := smoothstep(0.85, 1.0, wrap)
		var stain := smoothstep(0.2, 0.6, SpeciesModels.noise3(v * 3.0 + Vector3(4, 2, 9)))
		var col := c.lerp(Color(0.25, 0.2, 0.14), gap * 0.6)
		col = col.lerp(col * Color(0.85, 0.75, 0.55), stain * 0.5)
		return Color(col, c.a)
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
	var torso: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.88, 0), 0.15, 0.11, &"root"),
		RigBuilder.pt(Vector3(0, 1.05, -0.01), 0.14, 0.1, &"root"),
		RigBuilder.pt(Vector3(0, 1.22, -0.02), 0.15, 0.1, &"spine"),
		RigBuilder.pt(Vector3(0, 1.42, -0.03), 0.18, 0.11, &"chest"),
		RigBuilder.pt(Vector3(0, 1.54, -0.04), 0.14, 0.09, &"chest"),
	]
	b.loft(torso, K.CLOTH, cloth, shadow, 16, 4, Vector3.FORWARD)
	var neck: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.53, -0.04), 0.06, 0.06, &"chest"),
		RigBuilder.pt(Vector3(0, 1.63, -0.06), 0.05, 0.05, &"neck"),
	]
	b.loft(neck, K.CLOTH, cloth, shadow, 10, 2, Vector3.FORWARD)
	b.ellipsoid(Vector3(0, 1.74, -0.07), Vector3(0.1, 0.12, 0.11), &"head", K.CLOTH, cloth, shadow, 14)
	b.ellipsoid(Vector3(0, 1.64, -0.12), Vector3(0.075, 0.05, 0.07), &"jaw", K.CLOTH, cloth.darkened(0.1), shadow, 10)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.ellipsoid(Vector3(side * 0.04, 1.75, -0.165), Vector3(0.022, 0.014, 0.012), &"head", K.GLOW, Color(0.45, 0.85, 1.0))
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		var a0 := b.bone_pos(au)
		var a1 := b.bone_pos(al)
		var a2 := b.bone_pos(hd)
		var arm: Array[RigBuilder.P] = [
			RigBuilder.pt(a0 + Vector3(-side * 0.03, 0.02, 0), 0.06, 0.06, &"chest"),
			RigBuilder.pt(a0.lerp(a1, 0.5), 0.045, 0.045, au),
			RigBuilder.pt(a1, 0.04, 0.04, al),
			RigBuilder.pt(a1.lerp(a2, 0.6), 0.035, 0.035, al),
			RigBuilder.pt(a2, 0.04, 0.03, hd),
			RigBuilder.pt(a2 + Vector3(0, -0.1, -0.02), 0.03, 0.015, hd),
		]
		b.loft(arm, K.CLOTH, cloth, shadow, 10, 3, Vector3.FORWARD)
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		var l0 := b.bone_pos(lu)
		var l1 := b.bone_pos(ll)
		var l2 := b.bone_pos(ft)
		var leg: Array[RigBuilder.P] = [
			RigBuilder.pt(l0 + Vector3(0, 0.05, 0), 0.07, 0.07, &"root"),
			RigBuilder.pt(l0.lerp(l1, 0.5), 0.055, 0.055, lu),
			RigBuilder.pt(l1, 0.045, 0.045, ll),
			RigBuilder.pt(l1.lerp(l2, 0.6), 0.04, 0.04, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.02, 0), 0.04, 0.04, ft),
			RigBuilder.pt(l2 + Vector3(0, -0.04, -0.1), 0.045, 0.03, ft),
		]
		b.loft(leg, K.CLOTH, cloth, shadow, 10, 3, Vector3.FORWARD)
		# 팔에서 늘어진 붕대 자락
		b.flap(a1.lerp(a2, 0.3) + Vector3(side * 0.04, -0.12, 0.03), Vector2(0.025, 0.16), 0.006, al, K.CLOTH, cloth.darkened(0.1),
			Basis(Vector3.RIGHT, PI * 0.5))
	# 허리에서 늘어진 자락
	for i in 3:
		b.flap(Vector3(-0.08 + i * 0.08, 0.72, 0.1), Vector2(0.03, 0.18), 0.006, &"root", K.CLOTH, cloth.darkened(0.15),
			Basis(Vector3.RIGHT, PI * 0.5 - 0.1))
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
	var stripes := func(v: Vector3, _n: Vector3, c: Color) -> Color:
		return Color(gold if sin(v.y * 90.0) > 0.0 else lapis, c.a)
	var cap: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.86, -0.06), 0.06, 0.06, &"head"),
		RigBuilder.pt(Vector3(0, 1.8, -0.06), 0.13, 0.13, &"head"),
		RigBuilder.pt(Vector3(0, 1.7, -0.04), 0.15, 0.14, &"head"),
	]
	b.loft(cap, K.METAL, gold, gold.darkened(0.2), 18, 3, Vector3.FORWARD, true, false, stripes)
	for side: float in [-1.0, 1.0]:
		var lap: Array[RigBuilder.P] = [
			RigBuilder.pt(Vector3(side * 0.14, 1.7, -0.06), 0.05, 0.02, &"head"),
			RigBuilder.pt(Vector3(side * 0.17, 1.55, -0.07), 0.07, 0.02, &"neck"),
			RigBuilder.pt(Vector3(side * 0.18, 1.42, -0.08), 0.075, 0.018, &"chest"),
		]
		b.loft(lap, K.METAL, gold, gold.darkened(0.2), 10, 3, Vector3.FORWARD, true, true, stripes)
	# 금 가면과 푸른 눈
	b.ellipsoid(Vector3(0, 1.74, -0.15), Vector3(0.09, 0.11, 0.04), &"head", K.METAL, gold, gold.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(side * 0.035, 1.77, -0.185), Vector3(0.022, 0.01, 0.008), &"head", K.GLOW, Color(0.3, 0.9, 1.0))
	b.cone(Vector3(0, 1.66, -0.18), Vector3(0, 1.58, -0.17), 0.018, &"head", K.METAL, gold.darkened(0.2))
	# 넓은 목장식과 붉은 어깨걸이
	var collar: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.53, -0.04), 0.2, 0.13, &"chest"),
		RigBuilder.pt(Vector3(0, 1.47, -0.04), 0.21, 0.14, &"chest"),
	]
	b.loft(collar, K.METAL, gold, gold.darkened(0.2), 18, 2, Vector3.FORWARD, false, false, stripes)
	var sash: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(-0.16, 1.5, -0.03), 0.03, 0.01, &"chest"),
		RigBuilder.pt(Vector3(0.0, 1.2, -0.13), 0.05, 0.01, &"spine"),
		RigBuilder.pt(Vector3(0.14, 0.92, -0.08), 0.05, 0.01, &"root"),
	]
	b.loft(sash, K.CLOTH, red, red.darkened(0.3), 8, 3, Vector3.FORWARD)


# --- 스핑크스(사자 몸): 습힝킁승과 보스가 함께 쓴다 ---

## 사자 몸에 줄무늬 머릿수건, 금빛 날개, 이마의 보석. p: scale, wings(날개 크기), gem
static func sphinx(p: Dictionary) -> RigBuilder:
	var s: float = p.get("scale", 1.0)
	var tawny := Color(0.72, 0.55, 0.32)
	var cream := Color(0.88, 0.76, 0.54)
	var b := SpeciesModels.wolf({"scale": s, "top": tawny, "bottom": cream, "saddle": tawny.darkened(0.1),
		"legs": tawny.lerp(cream, 0.3), "mane": float(p.get("mane", 1.6)), "eye": p.get("eye", Color(0.35, 0.7, 1.0))})
	var head := b.bone_pos(&"head")
	var chest := b.bone_pos(&"chest")
	var blue := Color(0.12, 0.22, 0.6)
	var gold := Color(0.95, 0.76, 0.32)
	var stripes := func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var band := 1.0 if sin((v.y - head.y) / s * 95.0) >= 0.0 else 0.0
		return Color(blue.lerp(gold, band), c.a)
	b.fur = 0.0
	# 머릿수건: 정수리를 덮고 뒤통수로 넘어가는 두건과 얼굴 옆으로 늘어진 두 자락
	var hood: Array[RigBuilder.P] = [
		RigBuilder.pt(head + Vector3(0, 0.07, -0.1) * s, 0.09 * s, 0.05 * s, &"head"),
		RigBuilder.pt(head + Vector3(0, 0.08, 0.0) * s, 0.11 * s, 0.07 * s, &"head"),
		RigBuilder.pt(head + Vector3(0, 0.05, 0.09) * s, 0.12 * s, 0.08 * s, &"head"),
		RigBuilder.pt(head + Vector3(0, -0.02, 0.16) * s, 0.11 * s, 0.06 * s, &"head"),
	]
	b.loft(hood, K.CLOTH, blue, blue, 16, 3, Vector3.UP, true, true, stripes)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var ear := StringName("ear_" + sn)
		var flap_c := head + Vector3(side * 0.1, -0.07, 0.0) * s
		b.ellipsoid(flap_c, Vector3(0.025, 0.1, 0.06) * s, ear, K.CLOTH, blue, blue, 10, Basis.IDENTITY, stripes)
	# 이마 보석(늘 보이는 작은 보석, 드러나면 따로 붙인 빛이 켜진다)
	var gem := head + Vector3(0, 0.07, -0.12) * s
	b.ellipsoid(gem, Vector3(0.022, 0.022, 0.012) * s, &"head", K.GLOW, Color(0.3, 0.75, 1.0))
	b.ellipsoid(gem + Vector3(0, 0, 0.004) * s, Vector3(0.032, 0.03, 0.01) * s, &"head", K.METAL, gold)
	# 금빛 날개: 어깨 위에서 등을 따라 뒤로 접혀 있다.
	var wing_size: float = p.get("wings", 1.0)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var wb := StringName("wing_" + sn)
		var root := chest + Vector3(side * 0.08, 0.13, 0.02) * s
		b.bone(wb, &"chest", root)
		for f in 4:
			var t := float(f) / 3.0
			var c := root + Vector3(side * (0.06 + 0.02 * t), 0.05 + 0.06 * t, 0.12 + 0.12 * t) * s * wing_size
			b.flap(c, Vector2(0.06, 0.2 - 0.03 * t) * s * wing_size, 0.012 * s, wb, K.FUR_THIN,
				gold.lerp(Color(0.85, 0.55, 0.2), t * 0.6), Basis(Vector3.FORWARD, side * (0.5 + 0.25 * t)) * Basis(Vector3.RIGHT, -0.35))
	# 목걸이(가슴의 금빛 띠)
	b.ellipsoid(chest + Vector3(0, 0.02, -0.12) * s, Vector3(0.13, 0.06, 0.04) * s, &"chest", K.METAL, gold, gold.darkened(0.3), 12)
	b.socket(&"gem", &"head", Transform3D(Basis(), gem - head))
	b.socket(&"wing_l", &"wing_l", Transform3D(Basis(), Vector3(-0.08, 0.1, 0.2) * s * wing_size))
	b.socket(&"wing_r", &"wing_r", Transform3D(Basis(), Vector3(0.08, 0.1, 0.2) * s * wing_size))
	b.socket(&"body", &"chest", Transform3D(Basis(), Vector3(0, -0.05, 0.25) * s))
	return b
