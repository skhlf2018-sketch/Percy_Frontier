class_name PrisonModels
extends RefCounted
## 7지역 감옥의 교도관 모델(RigBuilder로 만든 절차적 모델, SpeciesModels가 찾는다). 모두 오리지널이다(실제 기관의 제복·상징 없음).
## 좌표: 앞 = -Z, 위 = +Y, 원점 = 몸 아래 땅(m).
## 교도관은 짙은 잿빛 제복, 챙 모자(또는 안면 가리개 달린 헬멧), 검은 장갑과 장화. 챙 그늘에 얼굴이 잘 안 보인다(무서움은 어둠과 빛으로).
## 몸은 guard()가 만들고 역할마다 소품을 단다.
## - 순찰 교도관: 왼손 손전등, 오른손 곤봉, 가슴의 무전기(약점)
## - 방패 교도관: 헬멧과 안면 가리개, 왼팔의 커다란 진압 방패(정면을 막는다), 등의 무전기 배낭(약점)
## - 전기봉 교도관: 끝이 푸르게 빛나는 전기봉, 허리의 배터리 통(약점), 어깨 손전등
## - 감시탑 사수: 헬멧, 긴 소총, 어깨 손전등, 목의 쌍안경(약점은 헬멧 밑 얼굴 쪽 쌍안경)
## - 열쇠 든 간수장(정예): 더 크고 긴 외투, 허리의 커다란 열쇠꾸러미(약점), 무거운 쇠몽둥이
## - 교도관 대표(보스): 2.5m의 큰 몸, 긴 검은 외투와 금빛 챙 모자, 오른손에 감긴 쇠사슬과 수갑, 가슴의 호루라기(약점),
##   왼쪽 어깨의 작은 탐조등
## - 감시견: 검은 바탕에 갈색 무늬의 큰 개, 가시 박힌 목줄(목줄 아래 목이 약점)

const K := CreatureMaterials.Kind
const IDS: Array[StringName] = [&"patrol_guard", &"shield_guard", &"shock_guard", &"tower_gunner", &"head_jailer", &"warden_chief",
	&"guard_dog"]

const UNIFORM := Color(0.2, 0.22, 0.25)
const UNIFORM_DARK := Color(0.12, 0.13, 0.15)
const COAT := Color(0.08, 0.08, 0.09)
const GLOVE := Color(0.05, 0.05, 0.06)
const SKIN := Color(0.62, 0.5, 0.42)
const BRASS := Color(0.78, 0.62, 0.3)
const STEEL := Color(0.55, 0.57, 0.6)
const LENS := Color(1.0, 0.95, 0.75)
const SHOCK := Color(0.35, 0.75, 1.0)
const SHIELD := Color(0.16, 0.18, 0.2)

static var _scale_of := {&"head_jailer": 1.15, &"warden_chief": 1.45}


static func has_model(id: StringName) -> bool:
	return IDS.has(id)


## 키 배율(교도관 대표 1.45, 간수장 1.15, 그 밖 1)
static func scale_of(id: StringName) -> float:
	return float(_scale_of.get(id, 1.0))


static func build(id: StringName) -> RigBuilder:
	match id:
		&"patrol_guard":
			var b := guard({})
			_flashlight(b, &"hand_l", 1.0)
			_baton(b, &"hand_r", 1.0, false)
			_radio(b, 1.0)
			return b
		&"shield_guard":
			var b := guard({"helmet": true, "bulk": 1.15})
			_riot_shield(b, 1.0)
			_baton(b, &"hand_r", 1.0, false)
			_backpack(b, 1.0)
			return b
		&"shock_guard":
			var b := guard({"uniform": Color(0.18, 0.2, 0.26)})
			_baton(b, &"hand_r", 1.0, true)
			_battery(b, 1.0)
			_shoulder_lamp(b, 1.0, -1.0)
			return b
		&"tower_gunner":
			var b := guard({"helmet": true})
			_rifle(b, 1.0)
			_shoulder_lamp(b, 1.0, -1.0)
			_binoculars(b, 1.0)
			return b
		&"head_jailer":
			var s := scale_of(id)
			var b := guard({"scale": s, "bulk": 1.25, "coat": true, "belly": 0.04})
			_baton(b, &"hand_r", s * 1.5, false)
			_flashlight(b, &"hand_l", s)
			_key_ring(b, s)
			return b
		&"warden_chief":
			var s := scale_of(id)
			var b := guard({"scale": s, "bulk": 1.3, "coat": true, "gold": true, "belly": 0.05})
			_chain(b, s)
			_whistle(b, s)
			_shoulder_lamp(b, s, -1.0)
			return b
		&"guard_dog":
			return guard_dog()
	return null


# --- 교도관 몸 ---

## 사람 몸(키 1.8m × scale). bulk 몸 폭, helmet 안면 가리개 헬멧, coat 무릎까지 내려오는 외투, gold 금빛 모자 띠(대표)
static func guard(p: Dictionary) -> RigBuilder:
	var s: float = float(p.get("scale", 1.0))
	var bulk: float = float(p.get("bulk", 1.0))
	var belly: float = float(p.get("belly", 0.0))
	var cloth: Color = p.get("uniform", UNIFORM)
	var coat: bool = bool(p.get("coat", false))
	var b := RigBuilder.new()
	b.fur = 0.0
	var P := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) * s
	b.bone(&"root", &"", P.call(0, 1.0, 0))
	b.bone(&"spine", &"root", P.call(0, 1.17, 0.0))
	b.bone(&"chest", &"spine", P.call(0, 1.38, -0.01))
	b.bone(&"neck", &"chest", P.call(0, 1.57, -0.02))
	b.bone(&"head", &"neck", P.call(0, 1.68, -0.03))
	b.bone(&"jaw", &"head", P.call(0, 1.63, -0.08))
	b.bone(&"ear_l", &"head", P.call(-0.095, 1.71, -0.03))
	b.bone(&"ear_r", &"head", P.call(0.095, 1.71, -0.03))
	var sh := 0.21 * bulk
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.bone(StringName("arm_upper_" + sn), &"chest", P.call(side * sh, 1.5, -0.01))
		b.bone(StringName("arm_lower_" + sn), StringName("arm_upper_" + sn), P.call(side * (sh + 0.05), 1.21, 0.02))
		b.bone(StringName("hand_" + sn), StringName("arm_lower_" + sn), P.call(side * (sh + 0.07), 0.95, -0.03))
		b.bone(StringName("leg_upper_" + sn), &"root", P.call(side * 0.1 * bulk, 0.97, 0.0))
		b.bone(StringName("leg_lower_" + sn), StringName("leg_upper_" + sn), P.call(side * 0.11 * bulk, 0.53, -0.02))
		b.bone(StringName("foot_" + sn), StringName("leg_lower_" + sn), P.call(side * 0.11 * bulk, 0.08, 0.0))
	# 제복 무늬: 옷감 결과 단추 줄, 어깨 견장
	var noise := func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var col := c * (0.94 + 0.08 * SpeciesModels.noise3(v * 14.0 / s))
		if absf(v.x / s) < 0.012 and v.y / s > 1.0 and v.y / s < 1.5 and _n.z < -0.5:
			col = col.lerp(BRASS if bool(p.get("gold", false)) else STEEL, 0.7)
		return Color(col, c.a)
	var torso: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 0.9, 0.0), 0.16 * s * bulk, 0.12 * s, &"root"),
		RigBuilder.pt(P.call(0, 1.05, -0.01 - belly * 0.5), (0.155 + belly) * s * bulk, (0.125 + belly) * s, &"root"),
		RigBuilder.pt(P.call(0, 1.19, -0.015 - belly * 0.6), (0.165 + belly * 0.8) * s * bulk, (0.135 + belly) * s, &"spine"),
		RigBuilder.pt(P.call(0, 1.34, -0.01), 0.195 * s * bulk, 0.135 * s, &"chest"),
		RigBuilder.pt(P.call(0, 1.48, -0.01), 0.215 * s * bulk, 0.115 * s, &"chest"),
		RigBuilder.pt(P.call(0, 1.56, -0.02), 0.08 * s, 0.07 * s, &"neck"),
	]
	b.loft(torso, K.CLOTH, cloth, cloth.darkened(0.25), 20, 4, Vector3.FORWARD, true, true, noise)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.ellipsoid(P.call(side * sh, 1.49, -0.01), Vector3(0.08, 0.06, 0.08) * s * bulk, StringName("arm_upper_" + sn), K.CLOTH,
			cloth.darkened(0.1))
		# 견장
		b.ellipsoid(P.call(side * sh, 1.545, -0.01), Vector3(0.07, 0.012, 0.06) * s * bulk, &"chest", K.CLOTH,
			BRASS if bool(p.get("gold", false)) else UNIFORM_DARK)
	# 목과 얼굴(챙 그늘에 가려 어둡다)
	var neck: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 1.54, -0.02), 0.062 * s, 0.06 * s, &"neck"),
		RigBuilder.pt(P.call(0, 1.66, -0.03), 0.057 * s, 0.057 * s, &"head"),
	]
	b.loft(neck, K.SKIN, SKIN.darkened(0.2), SKIN.darkened(0.3), 12, 2, Vector3.FORWARD)
	var hc: Vector3 = P.call(0, 1.73, -0.07)
	b.ellipsoid(hc, Vector3(0.1, 0.12, 0.115) * s, &"head", K.SKIN, SKIN.darkened(0.15), SKIN.darkened(0.35), 18)
	b.ellipsoid(P.call(0, 1.71, -0.18), Vector3(0.024, 0.03, 0.028) * s, &"head", K.SKIN, SKIN.darkened(0.2))
	b.ellipsoid(P.call(0, 1.65, -0.14), Vector3(0.07, 0.04, 0.06) * s, &"jaw", K.SKIN, SKIN.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		# 챙 그늘 속에서 희미하게 비치는 눈
		b.eye(P.call(side * 0.04, 1.745, -0.165), 0.012 * s, &"head", Vector3(side * 0.15, 0.0, -1.0), Color(0.55, 0.6, 0.65),
			Color(0.82, 0.82, 0.8), 0.4, 0.8)
	if bool(p.get("helmet", false)):
		# 둥근 헬멧과 내려 덮은 짙은 안면 가리개
		b.ellipsoid(P.call(0, 1.8, -0.04), Vector3(0.135, 0.12, 0.15) * s, &"head", K.PLASTIC, UNIFORM_DARK, COAT, 18)
		b.ellipsoid(P.call(0, 1.72, -0.155), Vector3(0.115, 0.08, 0.03) * s, &"head", K.PLASTIC, Color(0.05, 0.06, 0.08),
			Color(0.02, 0.02, 0.03), 14)
	else:
		# 챙 모자: 둥근 윗부분, 띠, 앞으로 내민 챙과 배지
		b.ellipsoid(P.call(0, 1.86, -0.05), Vector3(0.135, 0.05, 0.145) * s, &"head", K.CLOTH, UNIFORM_DARK, COAT, 18)
		b.ellipsoid(P.call(0, 1.82, -0.04), Vector3(0.112, 0.03, 0.122) * s, &"head", K.CLOTH,
			BRASS.darkened(0.2) if bool(p.get("gold", false)) else COAT, COAT, 16)
		b.flap(P.call(0, 1.795, -0.17), Vector2(0.1, 0.07) * s, 0.008 * s, &"head", K.LEATHER, Color(0.03, 0.03, 0.035),
			Basis(Vector3.RIGHT, 0.25))
		b.ellipsoid(P.call(0, 1.85, -0.185), Vector3(0.025, 0.025, 0.006) * s, &"head", K.METAL, BRASS)
	# 팔: 소매, 검은 장갑
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		var a0 := b.bone_pos(au)
		var a1 := b.bone_pos(al)
		var a2 := b.bone_pos(hd)
		var arm: Array[RigBuilder.P] = [
			RigBuilder.pt(a0, 0.068 * s * bulk, 0.066 * s * bulk, au),
			RigBuilder.pt(a0.lerp(a1, 0.5), 0.058 * s * bulk, 0.058 * s * bulk, au),
			RigBuilder.pt(a1, 0.052 * s * bulk, 0.052 * s * bulk, al),
			RigBuilder.pt(a1.lerp(a2, 0.6), 0.05 * s * bulk, 0.048 * s * bulk, al),
			RigBuilder.pt(a2 + Vector3(0, 0.03, 0) * s, 0.042 * s * bulk, 0.04 * s * bulk, hd),
		]
		b.loft(arm, K.CLOTH, cloth if not coat else COAT, (cloth if not coat else COAT).darkened(0.25), 12, 3, Vector3.FORWARD)
		b.ellipsoid(a2 + Vector3(0, -0.05, -0.01) * s, Vector3(0.04, 0.058, 0.046) * s * bulk, hd, K.LEATHER, GLOVE)
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		var l0 := b.bone_pos(lu)
		var l1 := b.bone_pos(ll)
		var l2 := b.bone_pos(ft)
		var leg: Array[RigBuilder.P] = [
			RigBuilder.pt(l0 + Vector3(0, 0.02, 0) * s, 0.09 * s * bulk, 0.09 * s * bulk, lu),
			RigBuilder.pt(l0.lerp(l1, 0.5), 0.075 * s * bulk, 0.077 * s * bulk, lu),
			RigBuilder.pt(l1, 0.062 * s * bulk, 0.064 * s * bulk, ll),
			RigBuilder.pt(l1.lerp(l2, 0.5), 0.06 * s * bulk, 0.062 * s * bulk, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.12, 0) * s, 0.055 * s * bulk, 0.058 * s * bulk, ft),
		]
		b.loft(leg, K.CLOTH, UNIFORM_DARK, COAT, 12, 3, Vector3.FORWARD)
		# 목이 긴 장화
		b.ellipsoid(l2 + Vector3(0, 0.12, 0) * s, Vector3(0.062, 0.14, 0.07) * s * bulk, ft, K.LEATHER, GLOVE)
		b.ellipsoid(l2 + Vector3(0, -0.03, -0.06) * s, Vector3(0.06, 0.05, 0.13) * s * bulk, ft, K.LEATHER, GLOVE)
	# 허리띠와 버클
	var belt: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 0.99, -0.01 - belly * 0.5), (0.165 + belly) * s * bulk, (0.13 + belly) * s, &"root"),
		RigBuilder.pt(P.call(0, 1.05, -0.01 - belly * 0.5), (0.168 + belly) * s * bulk, (0.133 + belly) * s, &"root"),
	]
	b.loft(belt, K.LEATHER, GLOVE, GLOVE, 18, 1, Vector3.FORWARD)
	b.ellipsoid(P.call(0, 1.02, -0.145 - belly), Vector3(0.035, 0.028, 0.01) * s, &"root", K.METAL, BRASS if bool(p.get("gold", false)) else STEEL)
	if coat:
		# 무릎까지 내려오는 긴 외투 자락
		var skirt: Array[RigBuilder.P] = [
			RigBuilder.pt(P.call(0, 1.0, -0.01 - belly * 0.5), (0.175 + belly) * s * bulk, (0.14 + belly) * s, &"root"),
			RigBuilder.pt(P.call(0, 0.78, 0.0), 0.2 * s * bulk, 0.16 * s, &"root"),
			RigBuilder.pt(P.call(0, 0.52, 0.01), 0.23 * s * bulk, 0.18 * s, &"root"),
		]
		b.loft(skirt, K.CLOTH, COAT, COAT.darkened(0.3), 18, 3, Vector3.FORWARD, false, false)
		# 깃
		b.ellipsoid(P.call(0, 1.52, -0.02), Vector3(0.13, 0.05, 0.1) * s * bulk, &"chest", K.CLOTH, COAT)
	b.socket(&"hand_r", &"hand_r", Transform3D(Basis(), Vector3(0, -0.07, -0.02) * s))
	b.socket(&"hand_l", &"hand_l", Transform3D(Basis(), Vector3(0, -0.07, -0.02) * s))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.05, -0.04) * s))
	b.socket(&"face", &"head", Transform3D(Basis(), Vector3(0, 0.05, -0.12) * s))
	b.socket(&"chest_front", &"chest", Transform3D(Basis(), Vector3(-0.08 * bulk, 0.06, -0.13) * s))
	b.socket(&"back", &"chest", Transform3D(Basis(), Vector3(0, 0.0, 0.17) * s))
	b.socket(&"hip_r", &"root", Transform3D(Basis(), Vector3(0.17 * bulk, 0.02, -0.03) * s))
	b.socket(&"shoulder_l", &"chest", Transform3D(Basis(), Vector3(-0.17 * bulk, 0.17, -0.06) * s))
	return b


# --- 소품 ---

static func _hand(b: RigBuilder, hand: StringName, s: float) -> Vector3:
	return b.bone_pos(hand) + Vector3(0, -0.07, -0.02) * s


## 손전등: 쥔 손에서 앞으로 내민 검은 원통과 빛나는 렌즈(빛은 PrisonGuard가 단다)
static func _flashlight(b: RigBuilder, hand: StringName, s: float) -> void:
	var h := _hand(b, hand, s)
	var body: Array[RigBuilder.P] = [
		RigBuilder.pt(h + Vector3(0, 0, 0.06) * s, 0.022 * s, 0.022 * s, hand),
		RigBuilder.pt(h + Vector3(0, 0, -0.12) * s, 0.025 * s, 0.025 * s, hand),
		RigBuilder.pt(h + Vector3(0, 0, -0.17) * s, 0.04 * s, 0.04 * s, hand),
	]
	b.loft(body, K.METAL, Color(0.1, 0.1, 0.11), Color(0.06, 0.06, 0.07), 10, 2, Vector3.UP, true, false)
	b.ellipsoid(h + Vector3(0, 0, -0.175) * s, Vector3(0.036, 0.036, 0.008) * s, hand, K.GLOW, LENS)
	b.socket(&"lamp", hand, Transform3D(Basis(), h + Vector3(0, 0, -0.18) * s - b.bone_pos(hand)))


## 어깨에 단 작은 등(두 손이 바쁜 교도관)
static func _shoulder_lamp(b: RigBuilder, s: float, side: float) -> void:
	var at := b.bone_pos(&"chest") + Vector3(side * 0.16, 0.16, -0.1) * s
	b.ellipsoid(at, Vector3(0.035, 0.035, 0.05) * s, &"chest", K.METAL, Color(0.1, 0.1, 0.11))
	b.ellipsoid(at + Vector3(0, 0, -0.05) * s, Vector3(0.03, 0.03, 0.006) * s, &"chest", K.GLOW, LENS)
	b.socket(&"lamp", &"chest", Transform3D(Basis(), at + Vector3(0, 0, -0.06) * s - b.bone_pos(&"chest")))


## 곤봉(전기봉이면 끝이 푸르게 빛난다)
static func _baton(b: RigBuilder, hand: StringName, s: float, shock: bool) -> void:
	var h := _hand(b, hand, minf(s, 1.45))
	var dir := Vector3(0, -0.25, -1.0).normalized()
	var length := 0.55 * s
	var shaft: Array[RigBuilder.P] = [
		RigBuilder.pt(h - dir * 0.08 * s, 0.02 * s, 0.02 * s, hand),
		RigBuilder.pt(h + dir * length * 0.5, 0.022 * s, 0.022 * s, hand),
		RigBuilder.pt(h + dir * length, 0.025 * s, 0.025 * s, hand),
	]
	b.loft(shaft, K.LEATHER if not shock else K.METAL, Color(0.06, 0.06, 0.07), Color(0.04, 0.04, 0.05), 8, 2, Vector3.UP)
	if shock:
		b.ellipsoid(h + dir * (length + 0.03 * s), Vector3(0.03, 0.03, 0.05) * s, hand, K.GLOW, SHOCK)
		for k in 3:
			b.ellipsoid(h + dir * (length - 0.06 * s * float(k + 1)), Vector3(0.028, 0.028, 0.006) * s, hand, K.GLOW, SHOCK)


static func _radio(b: RigBuilder, s: float) -> void:
	var at := b.bone_pos(&"chest") + Vector3(-0.09, 0.06, -0.14) * s
	b.ellipsoid(at, Vector3(0.04, 0.06, 0.025) * s, &"chest", K.PLASTIC, Color(0.08, 0.08, 0.09))
	b.cone(at + Vector3(0.02, 0.05, 0) * s, at + Vector3(0.02, 0.16, 0) * s, 0.006 * s, &"chest", K.PLASTIC, Color(0.05, 0.05, 0.05))
	b.ellipsoid(at + Vector3(0, 0.02, -0.026) * s, Vector3(0.012, 0.008, 0.004) * s, &"chest", K.GLOW, Color(1.0, 0.25, 0.15))
	b.socket(&"radio", &"chest", Transform3D(Basis(), at - b.bone_pos(&"chest")))


static func _backpack(b: RigBuilder, s: float) -> void:
	var at := b.bone_pos(&"chest") + Vector3(0, -0.02, 0.2) * s
	b.ellipsoid(at, Vector3(0.15, 0.2, 0.08) * s, &"chest", K.CLOTH, Color(0.14, 0.15, 0.13))
	b.cone(at + Vector3(0.1, 0.15, 0) * s, at + Vector3(0.12, 0.5, 0.02) * s, 0.008 * s, &"chest", K.PLASTIC, Color(0.05, 0.05, 0.05))
	b.ellipsoid(at + Vector3(0, 0.05, 0.08) * s, Vector3(0.02, 0.012, 0.004) * s, &"chest", K.GLOW, Color(1.0, 0.25, 0.15))
	b.socket(&"pack", &"chest", Transform3D(Basis(), at - b.bone_pos(&"chest")))


## 진압 방패: 왼팔 앞의 커다란 판(키 1.25m, 폭 0.7m), 가운데 위에 내다보는 창
static func _riot_shield(b: RigBuilder, s: float) -> void:
	var al := &"arm_lower_l"
	var at := b.bone_pos(al) + Vector3(0.12, -0.05, -0.2) * s
	b.flap(at, Vector2(0.36, 0.64) * s, 0.025 * s, al, K.PLASTIC, SHIELD, Basis(Vector3.RIGHT, PI * 0.5))
	b.flap(at + Vector3(0, 0.3, -0.03) * s, Vector2(0.2, 0.08) * s, 0.012 * s, al, K.GLOW, Color(0.3, 0.38, 0.45),
		Basis(Vector3.RIGHT, PI * 0.5))
	# 가운데 띠
	b.flap(at + Vector3(0, -0.1, -0.027) * s, Vector2(0.34, 0.035) * s, 0.006 * s, al, K.PLASTIC, Color(0.75, 0.72, 0.2),
		Basis(Vector3.RIGHT, PI * 0.5))
	b.socket(&"shield", al, Transform3D(Basis(), at + Vector3(0, 0, -0.04) * s - b.bone_pos(al)))


static func _battery(b: RigBuilder, s: float) -> void:
	var at := b.bone_pos(&"root") + Vector3(0.19, 0.0, -0.02) * s
	b.ellipsoid(at, Vector3(0.05, 0.08, 0.05) * s, &"root", K.PLASTIC, Color(0.1, 0.12, 0.16))
	b.ellipsoid(at + Vector3(0.03, 0.0, -0.04) * s, Vector3(0.015, 0.05, 0.012) * s, &"root", K.GLOW, SHOCK)
	b.socket(&"battery", &"root", Transform3D(Basis(), at - b.bone_pos(&"root")))


static func _rifle(b: RigBuilder, s: float) -> void:
	var h := _hand(b, &"hand_r", s)
	var dir := Vector3(-0.15, 0.1, -1.0).normalized()
	var gun: Array[RigBuilder.P] = [
		RigBuilder.pt(h - dir * 0.35 * s, 0.035 * s, 0.06 * s, &"hand_r"),
		RigBuilder.pt(h, 0.03 * s, 0.05 * s, &"hand_r"),
		RigBuilder.pt(h + dir * 0.5 * s, 0.02 * s, 0.025 * s, &"hand_r"),
		RigBuilder.pt(h + dir * 0.85 * s, 0.012 * s, 0.012 * s, &"hand_r"),
	]
	b.loft(gun, K.METAL, Color(0.12, 0.12, 0.13), Color(0.07, 0.07, 0.08), 8, 2, Vector3.UP)
	b.socket(&"muzzle", &"hand_r", Transform3D(Basis(), h + dir * 0.86 * s - b.bone_pos(&"hand_r")))


static func _binoculars(b: RigBuilder, s: float) -> void:
	var at := b.bone_pos(&"chest") + Vector3(0, 0.08, -0.15) * s
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(at + Vector3(side * 0.03, 0, 0) * s, Vector3(0.022, 0.022, 0.05) * s, &"chest", K.METAL, Color(0.1, 0.1, 0.1))
	b.socket(&"binoculars", &"chest", Transform3D(Basis(), at - b.bone_pos(&"chest")))


## 간수장의 커다란 열쇠꾸러미(허리 오른쪽, 약점)
static func _key_ring(b: RigBuilder, s: float) -> void:
	var at := b.bone_pos(&"root") + Vector3(0.2, -0.06, -0.04) * s
	var ring: Array[RigBuilder.P] = []
	for i in 9:
		var a := TAU * float(i) / 8.0
		ring.append(RigBuilder.pt(at + Vector3(0, cos(a) * 0.06, sin(a) * 0.06) * s, 0.008 * s, 0.008 * s, &"root"))
	b.loft(ring, K.METAL, BRASS, BRASS.darkened(0.2), 6, 1, Vector3.RIGHT)
	for k in 5:
		var a := lerpf(-0.8, 0.8, float(k) / 4.0)
		var base := at + Vector3(0, -0.05, sin(a) * 0.04) * s
		b.cone(base, base + Vector3(0.0, -0.13, sin(a) * 0.05) * s, 0.012 * s, &"root", K.METAL, BRASS.lerp(STEEL, float(k % 2)))
	b.socket(&"keys", &"root", Transform3D(Basis(), at + Vector3(0, -0.08, 0) * s - b.bone_pos(&"root")))


## 교도관 대표의 쇠사슬과 수갑(오른손에 감아 늘어뜨렸다)
static func _chain(b: RigBuilder, s: float) -> void:
	var h := _hand(b, &"hand_r", s)
	for i in 9:
		var at := h + Vector3(0.02 * sin(float(i)), -0.07 * float(i), -0.02) * s
		var rot := Basis(Vector3.UP, PI * 0.5 * float(i % 2))
		b.ellipsoid(at, Vector3(0.028, 0.04, 0.01) * s, &"hand_r", K.METAL, STEEL, STEEL.darkened(0.3), 8, rot)
	var cuff := h + Vector3(0, -0.68, -0.02) * s
	for side: float in [-1.0, 1.0]:
		var ring: Array[RigBuilder.P] = []
		for i in 9:
			var a := TAU * float(i) / 8.0
			ring.append(RigBuilder.pt(cuff + Vector3(side * 0.05 + cos(a) * 0.045, sin(a) * 0.045, 0) * s, 0.009 * s, 0.009 * s, &"hand_r"))
		b.loft(ring, K.METAL, STEEL.lightened(0.1), STEEL, 6, 1, Vector3.FORWARD)
	b.socket(&"cuffs", &"hand_r", Transform3D(Basis(), cuff - b.bone_pos(&"hand_r")))


## 가슴의 금빛 호루라기(약점)
static func _whistle(b: RigBuilder, s: float) -> void:
	var at := b.bone_pos(&"chest") + Vector3(0.07, 0.02, -0.17) * s
	b.ellipsoid(at, Vector3(0.03, 0.02, 0.045) * s, &"chest", K.METAL, BRASS.lightened(0.15))
	b.cone(b.bone_pos(&"chest") + Vector3(0.0, 0.18, -0.12) * s, at, 0.004 * s, &"chest", K.METAL, BRASS)
	b.socket(&"whistle", &"chest", Transform3D(Basis(), at - b.bone_pos(&"chest")))


# --- 감시견 ---

static func guard_dog() -> RigBuilder:
	var sc := 1.25
	var b := SpeciesModels.wolf({"scale": sc, "top": Color(0.08, 0.07, 0.07), "bottom": Color(0.5, 0.33, 0.18),
		"saddle": Color(0.04, 0.04, 0.04), "legs": Color(0.46, 0.3, 0.16), "mane": 0.35, "ears": 1.05, "eye": Color(0.85, 0.55, 0.12)})
	# 가시 박힌 목줄(목줄 바로 아래 목이 약점)
	var head := b.bone_pos(&"head")
	var neck := b.bone_pos(&"chest").lerp(head, 0.55)
	var ring: Array[RigBuilder.P] = []
	for i in 13:
		var a := TAU * float(i) / 12.0
		ring.append(RigBuilder.pt(neck + Vector3(cos(a) * 0.1, sin(a) * 0.11, 0) * sc, 0.014 * sc, 0.02 * sc, &"chest"))
	b.loft(ring, K.LEATHER, Color(0.35, 0.1, 0.06), Color(0.25, 0.07, 0.04), 6, 1, Vector3.FORWARD)
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.3
		var at := neck + Vector3(cos(a) * 0.115, sin(a) * 0.125, 0) * sc
		b.cone(at, at + Vector3(cos(a), sin(a), 0) * 0.04 * sc, 0.01 * sc, &"chest", K.METAL, STEEL)
	b.socket(&"collar", &"chest", Transform3D(Basis(), neck + Vector3(0, -0.09, -0.02) * sc - b.bone_pos(&"chest")))
	return b
