class_name SikModels
extends RefCounted
## 6지역 식시티(옛날 세상)의 몬스터 모델(RigBuilder로 만든 절차적 모델, SpeciesModels가 찾는다). 모두 오리지널이다.
## 좌표: 앞 = -Z, 위 = +Y, 원점 = 몸 아래 땅(m).
## 부족 사람들은 특정 실제 민족을 흉내 내지 않는 가상의 선사 부족이다: 짐승 가죽 허리옷과 어깨 가죽, 짐승 이빨 목걸이,
## 얼굴과 팔에 흰 흙 줄과 붉은 흙 칠, 뼈·돌·나무로 만든 무기. 몸은 tribesman()이 만들고 역할마다 차림을 입힌다.
## - 돌창 전사: 이마를 붉게 칠한(약점) 다부진 전사, 작은 짐승 두개골 머리띠, 돌촉 긴 창
## - 돌팔매꾼: 마른 사냥꾼, 가죽 팔매 끈, 허리의 불룩한 돌주머니(약점), 등에 맨 몽둥이
## - 북 치는 주술사: 짐승 뼈 가면, 가슴의 큰 가죽 북(약점), 해골을 얹은 뼈 지팡이
## - 검치호랑이: 늑대형 몸을 크게(황갈색, 희미한 줄무늬) 하고 윗입술 밖으로 길게 내려온 두 송곳니(약점)
## - 동굴곰: 무거운 네발 골격, 짙은 갈색 털, 어깨의 큰 혹(약점), 굵은 발톱
## - 털코뿔소: 땅딸막한 네발 골격, 긴 적갈색 털, 콧등의 긴 뿔과 짧은 뿔, 어깨 혹, 목덜미 갈기(약점)
## - 털북숭이 매머드: 키 3.4m 네발 골격, 긴 적갈색 털, 둥근 머리 혹, 긴 코, 둥글게 휜 두 상아, 짧은 꼬리(약점)
## - 큰뿔사슴: 긴 다리와 목, 양쪽으로 3m 넘게 펼친 손바닥 모양 뿔, 뿔 사이의 하얀 이마(약점)
## - 부하 보스 「추장추장 고~추장」: 배가 나온 큰 추장(2.6m), 붉은 고추 왕관(약점), 가슴에 안은 붉은 고추장 항아리
## - 보스 「고추장고추장 초~고추장」: 더 큰 추장(3m), 고추 왕관에 상투, 오른손의 주홍빛 초고추장 병, 짐승 가죽 망토
## 두 추장은 머리(얼굴) 둘레 크기를 FACE_RADII로 알려 준다: 필살기 뒤 빨개지는 얼굴 덮개(GochujangBoss)가 같은 자리를 덮는다.

const K := CreatureMaterials.Kind
const IDS: Array[StringName] = [&"spear_warrior", &"sling_hunter", &"drum_shaman", &"sabertooth", &"cave_bear",
	&"woolly_rhino", &"woolly_mammoth", &"giant_elk", &"gochu_chief", &"cho_gochujang", &"tri_horn", &"club_tail", &"long_neck",
	&"sports_car"]
## 두 추장의 키 배율
const CHIEF_SCALE := 1.5
const CHO_SCALE := 1.75
## 사람 머리(얼굴) 가운데와 반지름(키 배율 1 기준, head 뼈에서의 상대 위치). 빨개지는 얼굴 덮개가 쓴다.
const FACE_CENTER := Vector3(0, 0.05, -0.04)
const FACE_RADII := Vector3(0.1, 0.12, 0.115)

const PELT := Color(0.52, 0.38, 0.22)
const PELT_DARK := Color(0.3, 0.2, 0.12)
const BONE := Color(0.88, 0.84, 0.72)
const WOOD := Color(0.42, 0.29, 0.17)
const FLINT := Color(0.36, 0.36, 0.38)
const CHALK := Color(0.93, 0.91, 0.85)
const OCHRE := Color(0.7, 0.22, 0.1)
const GOCHUJANG := Color(0.62, 0.05, 0.03)
const CHO_RED := Color(0.95, 0.3, 0.12)
const CLAY := Color(0.55, 0.28, 0.16)


static func has_model(id: StringName) -> bool:
	return IDS.has(id)


static func build(id: StringName) -> RigBuilder:
	match id:
		&"spear_warrior":
			return spear_warrior()
		&"sling_hunter":
			return sling_hunter()
		&"drum_shaman":
			return drum_shaman()
		&"sabertooth":
			return sabertooth()
		&"cave_bear":
			return cave_bear()
		&"woolly_rhino":
			return woolly_rhino()
		&"woolly_mammoth":
			return woolly_mammoth()
		&"giant_elk":
			return giant_elk()
		&"gochu_chief":
			return gochu_chief()
		&"cho_gochujang":
			return cho_gochujang()
		&"tri_horn":
			return tri_horn()
		&"club_tail":
			return club_tail()
		&"long_neck":
			return long_neck()
		&"sports_car":
			return sports_car()
	return null


# --- 사람 몸(부족) ---

## 사람 몸: 키 1.75m(s=1). bulk는 몸 폭, belly는 배가 나온 정도(m). 얼굴·가슴·팔에 흰 흙 줄과 붉은 흙 칠.
## 뼈 이름은 고블린과 같다(BIPED 동작기가 그대로 쓴다). 손·머리·등 부착점을 단다.
static func tribesman(p: Dictionary) -> RigBuilder:
	var s: float = float(p.get("scale", 1.0))
	var bulk: float = float(p.get("bulk", 1.0))
	var belly: float = float(p.get("belly", 0.0))
	var skin: Color = p.get("skin", Color(0.6, 0.43, 0.31))
	var skin_lo: Color = skin.lightened(0.1)
	var hair: Color = p.get("hair", Color(0.11, 0.08, 0.06))
	var paint_face: bool = bool(p.get("paint", true))
	var forehead: bool = bool(p.get("forehead", false))
	var b := RigBuilder.new()
	b.fur = 0.0
	var P := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) * s
	b.bone(&"root", &"", P.call(0, 0.98, 0))
	b.bone(&"spine", &"root", P.call(0, 1.14, 0.0))
	b.bone(&"chest", &"spine", P.call(0, 1.34, -0.01))
	b.bone(&"neck", &"chest", P.call(0, 1.53, -0.02))
	b.bone(&"head", &"neck", P.call(0, 1.64, -0.03))
	b.bone(&"jaw", &"head", P.call(0, 1.6, -0.08))
	b.bone(&"ear_l", &"head", P.call(-0.095, 1.67, -0.03))
	b.bone(&"ear_r", &"head", P.call(0.095, 1.67, -0.03))
	var sh := 0.2 * bulk
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.bone(StringName("arm_upper_" + sn), &"chest", P.call(side * sh, 1.46, -0.01))
		b.bone(StringName("arm_lower_" + sn), StringName("arm_upper_" + sn), P.call(side * (sh + 0.06), 1.18, 0.02))
		b.bone(StringName("hand_" + sn), StringName("arm_lower_" + sn), P.call(side * (sh + 0.08), 0.93, -0.03))
		b.bone(StringName("leg_upper_" + sn), &"root", P.call(side * 0.1 * bulk, 0.95, 0.0))
		b.bone(StringName("leg_lower_" + sn), StringName("leg_upper_" + sn), P.call(side * 0.11 * bulk, 0.52, -0.02))
		b.bone(StringName("foot_" + sn), StringName("leg_lower_" + sn), P.call(side * 0.11 * bulk, 0.08, 0.0))
	# 칠: 눈가를 가로지르는 흰 흙 줄, 가슴의 붉은 흙 세로줄 둘, 팔뚝의 흰 고리. 이마를 붉게 칠한 전사도 있다.
	b.pattern = func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col := c * (0.92 + 0.12 * SpeciesModels.noise3(v * 9.0 / s))
		var y := v.y / s
		if paint_face and y > 1.66 and y < 1.71 and n.z < -0.2:
			col = col.lerp(CHALK, 0.85)
		if forehead and y > 1.73 and n.z < -0.1:
			col = col.lerp(OCHRE, 0.9)
		if y > 1.2 and y < 1.42 and n.z < -0.3:
			var stripe := smoothstep(0.03, 0.018, absf(absf(v.x / s) - 0.07))
			col = col.lerp(OCHRE, stripe * 0.85)
		if absf(v.x / s) > sh + 0.02 and y > 1.0 and y < 1.12:
			col = col.lerp(CHALK, smoothstep(0.6, 0.9, sin(y * 160.0)) * 0.8)
		return Color(col, c.a)
	# 몸통: 골반 → 배 → 가슴 → 어깨(세로 관, ry는 앞뒤 두께)
	var torso: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 0.88, 0.0), 0.15 * s * bulk, 0.11 * s, &"root"),
		RigBuilder.pt(P.call(0, 1.02, -0.01 - belly * 0.5), (0.145 + belly) * s * bulk, (0.12 + belly) * s, &"root"),
		RigBuilder.pt(P.call(0, 1.15, -0.015 - belly * 0.6), (0.155 + belly * 0.8) * s * bulk, (0.13 + belly) * s, &"spine"),
		RigBuilder.pt(P.call(0, 1.3, -0.01), 0.185 * s * bulk, 0.13 * s, &"chest"),
		RigBuilder.pt(P.call(0, 1.44, -0.01), 0.205 * s * bulk, 0.11 * s, &"chest"),
		RigBuilder.pt(P.call(0, 1.52, -0.02), 0.09 * s, 0.07 * s, &"neck"),
	]
	b.loft(torso, K.SKIN, skin, skin_lo, 20, 4, Vector3.FORWARD)
	for side: float in [-1.0, 1.0]:
		# 가슴근육과 어깨
		b.ellipsoid(P.call(side * 0.075 * bulk, 1.34, -0.1), Vector3(0.075 * bulk, 0.06, 0.04) * s, &"chest", K.SKIN, skin, skin_lo)
		b.ellipsoid(P.call(side * sh, 1.45, -0.01), Vector3(0.07, 0.065, 0.07) * s * bulk,
			StringName("arm_upper_" + ("l" if side < 0.0 else "r")), K.SKIN, skin)
	# 목과 머리
	var neck: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 1.5, -0.02), 0.06 * s, 0.058 * s, &"neck"),
		RigBuilder.pt(P.call(0, 1.62, -0.03), 0.055 * s, 0.055 * s, &"head"),
	]
	b.loft(neck, K.SKIN, skin, skin_lo, 12, 2, Vector3.FORWARD)
	var hc: Vector3 = P.call(0, 1.64, -0.03) + FACE_CENTER * s
	b.ellipsoid(hc, FACE_RADII * s, &"head", K.SKIN, skin, skin_lo, 18)
	# 툭 튀어나온 눈두덩·넓은 코·네모난 턱
	b.ellipsoid(P.call(0, 1.728, -0.135), Vector3(0.085, 0.022, 0.03) * s, &"head", K.SKIN, skin.darkened(0.06))
	b.ellipsoid(P.call(0, 1.675, -0.155), Vector3(0.026, 0.032, 0.03) * s, &"head", K.SKIN, skin.darkened(0.04))
	b.ellipsoid(P.call(0, 1.6, -0.1), Vector3(0.072, 0.042, 0.07) * s, &"jaw", K.SKIN, skin, skin_lo)
	b.ellipsoid(P.call(0, 1.628, -0.152), Vector3(0.04, 0.006, 0.012) * s, &"head", K.SKIN, Color(0.2, 0.08, 0.06))
	for side: float in [-1.0, 1.0]:
		b.eye(P.call(side * 0.04, 1.705, -0.132), 0.014 * s, &"head", Vector3(side * 0.2, 0.0, -1.0), Color(0.3, 0.18, 0.08),
			Color(0.9, 0.88, 0.82), 0.35, 0.8)
		b.ellipsoid(P.call(side * 0.1, 1.69, -0.03), Vector3(0.018, 0.03, 0.02) * s, StringName("ear_" + ("l" if side < 0.0 else "r")),
			K.SKIN, skin.darkened(0.05))
	b.pattern = Callable()
	# 머리털: 덥수룩한 정수리와 어깨까지 내려온 뒷머리, 수염
	b.fur = 1.0
	b.fur_length = 0.02 * s
	b.ellipsoid(P.call(0, 1.76, -0.02), Vector3(0.108, 0.07, 0.122) * s, &"head", K.FUR, hair, hair.darkened(0.2), 16)
	b.ellipsoid(P.call(0, 1.62, 0.06), Vector3(0.105, 0.13, 0.06) * s, &"head", K.FUR, hair, hair.darkened(0.2), 14)
	if bool(p.get("beard", true)):
		b.ellipsoid(P.call(0, 1.575, -0.125), Vector3(0.07, 0.06, 0.035) * s, &"jaw", K.FUR, hair, hair.darkened(0.2), 12)
	b.fur = 0.0
	# 팔·다리
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		var a0 := b.bone_pos(au)
		var a1 := b.bone_pos(al)
		var a2 := b.bone_pos(hd)
		b.pattern = func(v: Vector3, _n: Vector3, c: Color) -> Color:
			var y := v.y / s
			var col := c * (0.92 + 0.12 * SpeciesModels.noise3(v * 9.0 / s))
			col = col.lerp(CHALK, smoothstep(0.55, 0.9, sin(y * 150.0)) * smoothstep(1.02, 1.06, y) * smoothstep(1.14, 1.1, y) * 0.8)
			return Color(col, c.a)
		var arm: Array[RigBuilder.P] = [
			RigBuilder.pt(a0, 0.062 * s * bulk, 0.06 * s * bulk, au),
			RigBuilder.pt(a0.lerp(a1, 0.5), 0.052 * s * bulk, 0.052 * s * bulk, au),
			RigBuilder.pt(a1, 0.045 * s * bulk, 0.045 * s * bulk, al),
			RigBuilder.pt(a1.lerp(a2, 0.5), 0.045 * s * bulk, 0.04 * s * bulk, al),
			RigBuilder.pt(a2 + Vector3(0, 0.02, 0) * s, 0.034 * s * bulk, 0.03 * s * bulk, hd),
		]
		b.loft(arm, K.SKIN, skin, skin_lo, 12, 3, Vector3.FORWARD)
		b.pattern = Callable()
		b.ellipsoid(a2 + Vector3(0, -0.05, -0.01) * s, Vector3(0.036, 0.055, 0.042) * s * bulk, hd, K.SKIN, skin.darkened(0.05))
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		var l0 := b.bone_pos(lu)
		var l1 := b.bone_pos(ll)
		var l2 := b.bone_pos(ft)
		var leg: Array[RigBuilder.P] = [
			RigBuilder.pt(l0 + Vector3(0, 0.02, 0) * s, 0.085 * s * bulk, 0.085 * s * bulk, lu),
			RigBuilder.pt(l0.lerp(l1, 0.5), 0.07 * s * bulk, 0.072 * s * bulk, lu),
			RigBuilder.pt(l1, 0.055 * s * bulk, 0.058 * s * bulk, ll),
			RigBuilder.pt(l1.lerp(l2, 0.45), 0.055 * s * bulk, 0.06 * s * bulk, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.05, 0) * s, 0.04 * s * bulk, 0.04 * s * bulk, ft),
		]
		b.loft(leg, K.SKIN, skin, skin_lo, 12, 3, Vector3.FORWARD)
		# 가죽으로 감싼 발
		b.ellipsoid(l2 + Vector3(0, -0.03, -0.05) * s, Vector3(0.055, 0.045, 0.12) * s * bulk, ft, K.LEATHER, PELT_DARK)
	# 허리옷: 허리에 두른 짐승 가죽(털), 끝단이 들쭉날쭉하다
	b.fur = 0.7
	b.fur_length = 0.018 * s
	var skirt: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 1.06, -0.01 - belly * 0.5), (0.16 + belly) * s * bulk, (0.13 + belly) * s, &"root"),
		RigBuilder.pt(P.call(0, 0.9, 0.0), 0.175 * s * bulk, 0.135 * s, &"root"),
		RigBuilder.pt(P.call(0, 0.74, 0.0), 0.2 * s * bulk, 0.15 * s, &"root"),
	]
	var pelt: Color = p.get("pelt", PELT)
	b.loft(skirt, K.FUR, pelt, pelt.darkened(0.3), 18, 3, Vector3.FORWARD, false, false,
		func(v: Vector3, _n: Vector3, c: Color) -> Color:
			var spot := smoothstep(0.35, 0.6, SpeciesModels.noise3(v * 7.0 / s + Vector3(3, 1, 7)))
			return Color(c.lerp(PELT_DARK, spot * 0.6), c.a))
	# 왼쪽 어깨에서 오른쪽 허리로 걸친 가죽 띠
	var strap: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(-0.14 * bulk, 1.47, -0.0), 0.06 * s, 0.07 * s, &"chest"),
		RigBuilder.pt(P.call(-0.02, 1.3, -0.12 - belly * 0.3), 0.07 * s, 0.025 * s, &"chest"),
		RigBuilder.pt(P.call(0.12 * bulk, 1.12, -0.12 - belly * 0.8), 0.07 * s, 0.025 * s, &"spine"),
	]
	b.loft(strap, K.FUR, pelt, pelt.darkened(0.2), 10, 3, Vector3.FORWARD)
	b.fur = 0.0
	# 짐승 이빨 목걸이
	for i in 9:
		var a := lerpf(-1.1, 1.1, float(i) / 8.0)
		var at: Vector3 = P.call(sin(a) * 0.1, 1.5 - cos(a) * 0.02, -0.06 - cos(a) * 0.07)
		b.cone(at, at + Vector3(0, -0.05, -0.01) * s, 0.009 * s, &"chest", K.TEETH, BONE, Vector3.ZERO, 6)
	b.socket(&"hand_r", &"hand_r", Transform3D(Basis(), Vector3(0, -0.07, -0.02) * s))
	b.socket(&"hand_l", &"hand_l", Transform3D(Basis(), Vector3(0, -0.07, -0.02) * s))
	b.socket(&"head", &"head", Transform3D(Basis(), FACE_CENTER * s))
	b.socket(&"face", &"head", Transform3D(Basis(), FACE_CENTER * s))
	b.socket(&"forehead", &"head", Transform3D(Basis(), Vector3(0, 0.1, -0.1) * s))
	b.socket(&"back", &"chest", Transform3D(Basis(), Vector3(0, 0.0, 0.15) * s))
	return b


## 손에 쥔 긴 막대(창·지팡이): 손 자리에서 아래 below, 위 above만큼. 몸 앞쪽으로 조금 기운다.
static func _pole(b: RigBuilder, hand: StringName, below: float, above: float, r: float, col: Color, s: float) -> Vector3:
	var h := b.bone_pos(hand) + Vector3(0, -0.07, -0.02) * s
	var lean := Vector3(0, 1.0, -0.12).normalized()
	var a := h - lean * below
	var top := h + lean * above
	var shaft: Array[RigBuilder.P] = [
		RigBuilder.pt(a, r, r, hand),
		RigBuilder.pt(a.lerp(top, 0.5), r * 0.92, r * 0.92, hand),
		RigBuilder.pt(top, r * 0.85, r * 0.85, hand),
	]
	b.loft(shaft, K.WOOD, col, col.darkened(0.2), 8, 2, Vector3.FORWARD)
	return top


# --- 부족 전사들 ---

static func spear_warrior() -> RigBuilder:
	var s := 1.04
	var b := tribesman({"scale": s, "bulk": 1.08, "skin": Color(0.58, 0.41, 0.29), "forehead": true})
	# 돌촉 긴 창: 나무 자루, 가죽으로 동여맨 뾰족한 부싯돌 촉
	var top := _pole(b, &"hand_r", 0.75, 1.35, 0.022 * s, WOOD, s)
	var dir := Vector3(0, 1.0, -0.12).normalized()
	b.ellipsoid(top - dir * 0.03 * s, Vector3(0.03, 0.03, 0.06) * s, &"hand_r", K.LEATHER, PELT_DARK, PELT_DARK, 8,
		Basis.looking_at(-dir, Vector3.FORWARD))
	b.cone(top - dir * 0.02 * s, top + dir * 0.26 * s, 0.045 * s, &"hand_r", K.STONE, FLINT, Vector3.ZERO, 6, FLINT.lightened(0.3))
	# 작은 짐승 두개골 머리띠
	var hb := b.bone_pos(&"head")
	b.ellipsoid(hb + Vector3(0, 0.15, -0.05) * s, Vector3(0.05, 0.035, 0.06) * s, &"head", K.TEETH, BONE)
	for side: float in [-1.0, 1.0]:
		b.cone(hb + Vector3(side * 0.04, 0.17, -0.06) * s, hb + Vector3(side * 0.12, 0.27, -0.02) * s, 0.014 * s, &"head", K.HORN,
			BONE, Vector3(0, 0.02, 0) * s, 6, BONE.darkened(0.4))
	var band: Array[RigBuilder.P] = [
		RigBuilder.pt(hb + Vector3(0, 0.12, -0.03) * s, 0.112 * s, 0.124 * s, &"head"),
		RigBuilder.pt(hb + Vector3(0, 0.1, -0.03) * s, 0.112 * s, 0.124 * s, &"head"),
	]
	b.loft(band, K.LEATHER, PELT_DARK, PELT_DARK, 18, 2, Vector3(0, 0, -1), false, false)
	return b


static func sling_hunter() -> RigBuilder:
	var s := 0.97
	var b := tribesman({"scale": s, "bulk": 0.9, "skin": Color(0.66, 0.47, 0.33), "hair": Color(0.2, 0.13, 0.08), "beard": false})
	# 가죽 팔매 끈: 오른손에서 늘어진 두 줄과 돌을 감싼 가죽 주머니
	var h := b.bone_pos(&"hand_r") + Vector3(0, -0.07, -0.02) * s
	for k in 2:
		var off := Vector3(0.015 * (k * 2 - 1), 0, 0) * s
		var cord: Array[RigBuilder.P] = [
			RigBuilder.pt(h + off, 0.006 * s, 0.006 * s, &"hand_r"),
			RigBuilder.pt(h + off + Vector3(0.02, -0.22, -0.03) * s, 0.006 * s, 0.006 * s, &"hand_r"),
			RigBuilder.pt(h + Vector3(0.03, -0.42, -0.05) * s, 0.006 * s, 0.006 * s, &"hand_r"),
		]
		b.loft(cord, K.LEATHER, PELT_DARK, PELT_DARK, 5, 2, Vector3.FORWARD)
	b.ellipsoid(h + Vector3(0.03, -0.45, -0.05) * s, Vector3(0.05, 0.04, 0.05) * s, &"hand_r", K.LEATHER, PELT)
	b.ellipsoid(h + Vector3(0.03, -0.43, -0.05) * s, Vector3(0.035, 0.03, 0.035) * s, &"hand_r", K.STONE, FLINT)
	# 허리의 불룩한 돌주머니(약점): 가죽 주머니에서 돌이 삐죽 나왔다
	var pouch := Vector3(0.17, 0.98, -0.07) * s
	b.ellipsoid(pouch, Vector3(0.08, 0.1, 0.075) * s, &"root", K.LEATHER, Color(0.56, 0.4, 0.25), PELT_DARK, 14)
	for k in 4:
		var a := TAU * float(k) / 4.0
		b.ellipsoid(pouch + Vector3(cos(a) * 0.035, 0.09, sin(a) * 0.035) * s, Vector3(0.03, 0.026, 0.03) * s, &"root", K.STONE,
			FLINT.lightened(0.1 * k))
	b.socket(&"pouch", &"root", Transform3D(Basis(), pouch - b.bone_pos(&"root")))
	# 등에 맨 나무 몽둥이
	var back := b.bone_pos(&"chest") + Vector3(0.05, 0.05, 0.16) * s
	b.cone(back + Vector3(-0.15, -0.35, 0) * s, back + Vector3(0.18, 0.3, 0.02) * s, 0.05 * s, &"chest", K.WOOD, WOOD,
		Vector3.ZERO, 8, WOOD.darkened(0.3))
	b.ellipsoid(back + Vector3(0.15, 0.25, 0.02) * s, Vector3(0.07, 0.07, 0.07) * s, &"chest", K.WOOD, WOOD.darkened(0.15))
	return b


static func drum_shaman() -> RigBuilder:
	var s := 1.0
	var b := tribesman({"scale": s, "bulk": 0.95, "skin": Color(0.52, 0.38, 0.28), "hair": Color(0.25, 0.24, 0.22), "paint": false})
	# 짐승 뼈 가면: 얼굴을 덮는 길쭉한 두개골, 까만 눈구멍, 뒤로 휜 뿔 둘
	var hb := b.bone_pos(&"head")
	var mask := hb + Vector3(0, 0.06, -0.15) * s
	b.ellipsoid(mask, Vector3(0.09, 0.12, 0.05) * s, &"head", K.TEETH, BONE, BONE.darkened(0.2), 14)
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(mask + Vector3(side * 0.04, 0.03, -0.04) * s, Vector3(0.025, 0.022, 0.012) * s, &"head", K.SKIN,
			Color(0.04, 0.03, 0.03))
		b.cone(mask + Vector3(side * 0.06, 0.1, 0.02) * s, mask + Vector3(side * 0.2, 0.24, 0.16) * s, 0.025 * s, &"head", K.HORN,
			BONE.darkened(0.1), Vector3(side * 0.03, 0.05, 0) * s, 8, BONE.darkened(0.5))
	b.ellipsoid(mask + Vector3(0, -0.08, -0.03) * s, Vector3(0.05, 0.04, 0.045) * s, &"head", K.TEETH, BONE.darkened(0.1))
	# 가슴의 큰 가죽 북(약점): 나무 테에 팽팽한 가죽, 붉은 흙으로 그린 동그라미
	var drum := b.bone_pos(&"chest") + Vector3(0, -0.12, -0.24) * s
	var rim: Array[RigBuilder.P] = [
		RigBuilder.pt(drum + Vector3(0, 0, 0.09) * s, 0.2 * s, 0.2 * s, &"chest"),
		RigBuilder.pt(drum + Vector3(0, 0, -0.09) * s, 0.21 * s, 0.21 * s, &"chest"),
	]
	b.loft(rim, K.WOOD, WOOD, WOOD.darkened(0.25), 20, 2, Vector3.UP, true, true,
		func(v: Vector3, n: Vector3, c: Color) -> Color:
			if absf(n.z) < 0.6:
				return c
			var d := Vector2(v.x - drum.x, v.y - drum.y).length() / s
			var col := Color(0.86, 0.74, 0.55)
			col = col.lerp(OCHRE, smoothstep(0.012, 0.0, absf(d - 0.12)) * 0.9)
			col = col.lerp(OCHRE, smoothstep(0.04, 0.03, d) * 0.9)
			return Color(col, c.a))
	b.socket(&"drum", &"chest", Transform3D(Basis(), drum - b.bone_pos(&"chest")))
	# 해골을 얹은 뼈 지팡이(오른손)
	var top := _pole(b, &"hand_r", 0.7, 0.95, 0.02 * s, BONE.darkened(0.25), s)
	b.ellipsoid(top + Vector3(0, 0.06, 0) * s, Vector3(0.07, 0.07, 0.08) * s, &"hand_r", K.TEETH, BONE)
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(top + Vector3(side * 0.025, 0.07, -0.06) * s, Vector3(0.017, 0.017, 0.01) * s, &"hand_r", K.SKIN,
			Color(0.04, 0.03, 0.03))
	# 북채(왼손)
	var lh := b.bone_pos(&"hand_l") + Vector3(0, -0.07, -0.02) * s
	b.cone(lh, lh + Vector3(0.1, 0.12, -0.18) * s, 0.016 * s, &"hand_l", K.WOOD, WOOD, Vector3.ZERO, 6)
	b.ellipsoid(lh + Vector3(0.1, 0.12, -0.18) * s, Vector3(0.035, 0.035, 0.035) * s, &"hand_l", K.LEATHER, PELT)
	return b


# --- 두 추장 ---

## 고추 왕관: 머리 둘레에 붉은 고추 count개를 위로 세워 꽂았다(약점: 머리 위 고추 장식). 초록 꼭지.
static func _chili_crown(b: RigBuilder, s: float, count: int, length: float) -> void:
	var hb := b.bone_pos(&"head")
	var c := hb + Vector3(0, 0.15, -0.03) * s
	var band: Array[RigBuilder.P] = [
		RigBuilder.pt(c + Vector3(0, -0.02, 0) * s, 0.115 * s, 0.128 * s, &"head"),
		RigBuilder.pt(c + Vector3(0, 0.02, 0) * s, 0.112 * s, 0.125 * s, &"head"),
	]
	b.loft(band, K.LEATHER, Color(0.42, 0.3, 0.12), Color(0.3, 0.2, 0.1), 18, 2, Vector3(0, 0, -1), false, false)
	for i in count:
		var a := TAU * float(i) / float(count)
		var out := Vector3(sin(a), 0.0, -cos(a))
		var base := c + out * 0.11 * s + Vector3(0, 0.01, 0) * s
		var tip := base + (Vector3.UP * 0.9 + out * 0.35).normalized() * length * s
		b.cone(base, tip, 0.032 * s, &"head", K.WET_SKIN, Color(0.85, 0.08, 0.04), out * 0.03 * s, 10, Color(0.6, 0.02, 0.02))
		b.cone(base + Vector3(0, -0.005, 0) * s, base + Vector3(0, -0.035, 0) * s - out * 0.01 * s, 0.014 * s, &"head", K.SKIN_THIN,
			Color(0.2, 0.5, 0.12), Vector3.ZERO, 6)
	b.socket(&"crown", &"head", Transform3D(Basis(), c + Vector3(0, 0.08, 0) * s - hb))


static func gochu_chief() -> RigBuilder:
	var s := CHIEF_SCALE
	var b := tribesman({"scale": s, "bulk": 1.25, "belly": 0.07, "skin": Color(0.66, 0.46, 0.33), "hair": Color(0.08, 0.06, 0.05),
		"pelt": Color(0.6, 0.45, 0.25)})
	_chili_crown(b, s, 7, 0.16)
	# 가슴에 안은 붉은 고추장 항아리(질그릇): 둥근 몸, 좁은 목, 넘칠 듯한 고추장
	var jar := b.bone_pos(&"chest") + Vector3(0, -0.2, -0.3) * s
	b.ellipsoid(jar, Vector3(0.2, 0.19, 0.17) * s, &"chest", K.STONE, CLAY, CLAY.darkened(0.3), 18, Basis(Vector3.RIGHT, PI * 0.5),
		func(v: Vector3, _n: Vector3, c: Color) -> Color:
			var band := smoothstep(0.012, 0.004, absf((v.y - jar.y) / s - 0.06))
			return Color(c.lerp(Color(0.3, 0.14, 0.08), band * 0.8), c.a))
	var neck: Array[RigBuilder.P] = [
		RigBuilder.pt(jar + Vector3(0, 0.15, 0) * s, 0.11 * s, 0.1 * s, &"chest"),
		RigBuilder.pt(jar + Vector3(0, 0.22, 0) * s, 0.09 * s, 0.085 * s, &"chest"),
		RigBuilder.pt(jar + Vector3(0, 0.25, 0) * s, 0.105 * s, 0.1 * s, &"chest"),
	]
	b.loft(neck, K.STONE, CLAY, CLAY.darkened(0.2), 16, 2, Vector3.FORWARD, false, false)
	b.ellipsoid(jar + Vector3(0, 0.25, 0) * s, Vector3(0.09, 0.035, 0.085) * s, &"chest", K.WET_SKIN, GOCHUJANG, GOCHUJANG.darkened(0.3),
		14, Basis(Vector3.RIGHT, PI * 0.5))
	b.ellipsoid(jar + Vector3(0.06, 0.2, -0.07) * s, Vector3(0.025, 0.05, 0.02) * s, &"chest", K.WET_SKIN, GOCHUJANG)
	b.socket(&"jar", &"chest", Transform3D(Basis(), jar + Vector3(0, 0.27, 0) * s - b.bone_pos(&"chest")))
	# 어깨의 짐승 가죽 망토
	b.fur = 1.0
	b.fur_length = 0.03 * s
	var cape: Array[RigBuilder.P] = [
		RigBuilder.pt(b.bone_pos(&"chest") + Vector3(0, 0.14, 0.05) * s, 0.26 * s, 0.13 * s, &"chest"),
		RigBuilder.pt(b.bone_pos(&"chest") + Vector3(0, -0.15, 0.1) * s, 0.3 * s, 0.15 * s, &"spine"),
		RigBuilder.pt(b.bone_pos(&"root") + Vector3(0, -0.2, 0.12) * s, 0.3 * s, 0.13 * s, &"root"),
	]
	b.loft(cape, K.FUR, Color(0.4, 0.27, 0.15), PELT_DARK, 16, 3, Vector3.FORWARD, false, false, Callable(),
		Vector2(deg_to_rad(-200.0), deg_to_rad(20.0)))
	b.fur = 0.0
	return b


static func cho_gochujang() -> RigBuilder:
	var s := CHO_SCALE
	var b := tribesman({"scale": s, "bulk": 1.3, "belly": 0.05, "skin": Color(0.68, 0.48, 0.34), "hair": Color(0.05, 0.04, 0.04),
		"pelt": Color(0.78, 0.62, 0.3)})
	_chili_crown(b, s, 9, 0.2)
	# 정수리의 상투
	var hb := b.bone_pos(&"head")
	b.fur = 1.0
	b.ellipsoid(hb + Vector3(0, 0.3, 0.0) * s, Vector3(0.05, 0.06, 0.05) * s, &"head", K.FUR, Color(0.05, 0.04, 0.04))
	b.fur = 0.0
	# 오른손의 주홍빛 초고추장 병: 둥근 몸에 긴 목, 나무 마개, 흘러내린 초고추장
	var h := b.bone_pos(&"hand_r") + Vector3(0, -0.12, -0.04) * s
	var bottle := h + Vector3(0, -0.12, 0) * s
	b.ellipsoid(bottle, Vector3(0.13, 0.16, 0.13) * s, &"hand_r", K.STONE, Color(0.92, 0.88, 0.8), Color(0.7, 0.66, 0.6), 16,
		Basis(Vector3.RIGHT, PI * 0.5), func(v: Vector3, _n: Vector3, c: Color) -> Color:
			# 아래 절반은 속에 찬 초고추장이 비쳐 주홍빛
			return Color(c.lerp(CHO_RED, smoothstep(0.02, -0.04, (v.y - bottle.y) / s) * 0.85), c.a))
	var bneck: Array[RigBuilder.P] = [
		RigBuilder.pt(bottle + Vector3(0, 0.13, 0) * s, 0.06 * s, 0.06 * s, &"hand_r"),
		RigBuilder.pt(bottle + Vector3(0, 0.26, 0) * s, 0.035 * s, 0.035 * s, &"hand_r"),
	]
	b.loft(bneck, K.STONE, Color(0.92, 0.88, 0.8), Color(0.7, 0.66, 0.6), 12, 2, Vector3.FORWARD)
	b.ellipsoid(bottle + Vector3(0, 0.29, 0) * s, Vector3(0.03, 0.035, 0.03) * s, &"hand_r", K.WOOD, WOOD)
	b.ellipsoid(bottle + Vector3(0.09, 0.02, -0.06) * s, Vector3(0.03, 0.07, 0.02) * s, &"hand_r", K.WET_SKIN, CHO_RED)
	b.socket(&"bottle", &"hand_r", Transform3D(Basis(), bottle + Vector3(0, 0.3, 0) * s - b.bone_pos(&"hand_r")))
	# 짐승 가죽 망토와 큰 이빨 목걸이
	b.fur = 1.0
	b.fur_length = 0.035 * s
	var cape: Array[RigBuilder.P] = [
		RigBuilder.pt(b.bone_pos(&"chest") + Vector3(0, 0.14, 0.05) * s, 0.27 * s, 0.13 * s, &"chest"),
		RigBuilder.pt(b.bone_pos(&"chest") + Vector3(0, -0.15, 0.1) * s, 0.31 * s, 0.15 * s, &"spine"),
		RigBuilder.pt(b.bone_pos(&"root") + Vector3(0, -0.3, 0.12) * s, 0.32 * s, 0.13 * s, &"root"),
	]
	b.loft(cape, K.FUR, Color(0.75, 0.6, 0.32), Color(0.45, 0.32, 0.16), 16, 3, Vector3.FORWARD, false, false,
		func(v: Vector3, _n: Vector3, c: Color) -> Color:
			var stripe := smoothstep(0.55, 0.85, sin(v.x / s * 30.0 + SpeciesModels.noise3(v * 3.0) * 3.0))
			return Color(c.lerp(PELT_DARK, stripe * 0.7), c.a),
		Vector2(deg_to_rad(-200.0), deg_to_rad(20.0)))
	b.fur = 0.0
	var nb := b.bone_pos(&"chest")
	for i in 5:
		var a := lerpf(-0.9, 0.9, float(i) / 4.0)
		var at := nb + Vector3(sin(a) * 0.17, 0.08 - cos(a) * 0.03, -0.14 - cos(a) * 0.02) * s
		b.cone(at, at + Vector3(0, -0.12, -0.03) * s, 0.025 * s, &"chest", K.TEETH, BONE, Vector3(0, 0, -0.02) * s, 8)
	return b


# --- 옛날 짐승 ---

## 만든 뒤 털 표면 정점 색에 무늬를 칠한다(JungleModels.repaint와 같다).
static func _repaint(b: RigBuilder, fn: Callable) -> void:
	JungleModels.repaint(b, [K.FUR, K.FUR_THIN], fn)


static func _socket_pos(b: RigBuilder, socket_name: StringName) -> Vector3:
	var sk: Array = b.sockets.get(socket_name, [])
	if sk.is_empty():
		return Vector3.ZERO
	var xf: Transform3D = sk[1]
	return b.bone_pos(sk[0]) + xf.origin


static func sabertooth() -> RigBuilder:
	var sc := 1.7
	var b := SpeciesModels.wolf({"scale": sc, "top": Color(0.66, 0.48, 0.28), "bottom": Color(0.9, 0.82, 0.66),
		"saddle": Color(0.52, 0.36, 0.2), "legs": Color(0.7, 0.52, 0.3), "mane": 0.55, "ears": 0.55, "eye": Color(0.95, 0.7, 0.15)})
	# 희미한 가로 줄무늬
	_repaint(b, func(v: Vector3, n: Vector3, c: Color) -> Color:
		var band := smoothstep(0.62, 0.9, sin(v.z * 16.0 + SpeciesModels.noise3(v * 4.0) * 2.0)) * smoothstep(-0.1, 0.5, n.y)
		return Color(c.lerp(Color(0.32, 0.2, 0.1), band * 0.45), c.a))
	# 윗입술 밖으로 길게 내려온 두 송곳니(약점)
	var m := _socket_pos(b, &"mouth")
	var hb := b.bone_pos(&"head")
	var up := Vector3(0, 0.03, 0.06) * sc
	for side: float in [-1.0, 1.0]:
		var base := m + up + Vector3(side * 0.035, 0.0, 0.0) * sc
		b.cone(base, base + Vector3(side * 0.008, -0.2, 0.025) * sc, 0.018 * sc, &"head", K.TEETH, Color(0.95, 0.92, 0.82),
			Vector3(0, 0, -0.025) * sc, 8, Color(0.85, 0.8, 0.62))
	b.socket(&"fangs", &"head", Transform3D(Basis(), m + up + Vector3(0, -0.08, 0) * sc - hb))
	return b


static func cave_bear() -> RigBuilder:
	var top := Color(0.27, 0.18, 0.11)
	var bottom := Color(0.36, 0.25, 0.16)
	var q := {
		"scale": 1.0, "height": 1.45, "length": 1.25, "chest": Vector2(0.55, 0.62), "waist": Vector2(0.5, 0.55),
		"hip": Vector2(0.5, 0.56), "belly": 0.05, "kind": K.FUR, "top": top, "bottom": bottom, "fur_length": 0.07,
		"neck_len": 0.28, "neck_pitch": 0.0, "neck_r": Vector2(0.36, 0.4), "skull_len": 0.36, "skull": Vector2(0.26, 0.26),
		"snout_len": 0.26, "snout": Vector2(0.13, 0.12), "head_drop": 0.15, "leg_upper": 0.21, "leg_lower": 0.17, "foot": 0.16,
		"hoof": false, "tail_len": 0.1, "tail_r": 0.05, "ear_len": 0.09, "ear_w": 0.07, "ear_dir": Vector3(0.6, 0.8, 0.1),
		"eye": Color(0.12, 0.07, 0.04), "eye_scale": 0.8, "pattern": SpeciesModels.mottle(0.1, 2.5),
	}
	var b := BeastModels.heavy_quad(q)
	# 어깨의 큰 혹(약점)
	var hump := b.bone_pos(&"chest") + Vector3(0, 0.62, 0.05)
	b.ellipsoid(hump, Vector3(0.36, 0.2, 0.36), &"chest", K.FUR, top.darkened(0.1), top)
	b.socket(&"hump", &"chest", Transform3D(Basis(), hump + Vector3(0, 0.12, 0) - b.bone_pos(&"chest")))
	# 앞발의 굵은 발톱
	b.fur = 0.0
	for sn: String in ["l", "r"]:
		var f := b.bone_pos(StringName("fl_foot_" + sn))
		for k in 4:
			var x := (float(k) - 1.5) * 0.045
			b.cone(f + Vector3(x, -0.02, -0.12), f + Vector3(x, -0.08, -0.24), 0.02, StringName("fl_foot_" + sn), K.HORN,
				Color(0.85, 0.8, 0.7), Vector3(0, 0.02, 0), 6)
	return b


static func woolly_rhino() -> RigBuilder:
	var top := Color(0.36, 0.22, 0.13)
	var bottom := Color(0.26, 0.17, 0.1)
	var q := {
		"scale": 1.0, "height": 1.6, "length": 1.7, "chest": Vector2(0.6, 0.7), "waist": Vector2(0.58, 0.66),
		"hip": Vector2(0.55, 0.62), "belly": 0.08, "kind": K.FUR, "top": top, "bottom": bottom, "fur_length": 0.09,
		"neck_len": 0.22, "neck_pitch": -15.0, "neck_r": Vector2(0.45, 0.5), "skull_len": 0.55, "skull": Vector2(0.3, 0.32),
		"snout_len": 0.35, "snout": Vector2(0.2, 0.18), "head_drop": 0.6, "leg_upper": 0.2, "leg_lower": 0.16, "foot": 0.17,
		"hoof": false, "tail_len": 0.25, "tail_r": 0.05, "ear_len": 0.12, "ear_w": 0.06, "ear_dir": Vector3(0.7, 0.7, 0.2),
		"eye": Color(0.1, 0.06, 0.03), "eye_scale": 0.7, "pattern": SpeciesModels.mottle(0.12, 1.8),
	}
	var b := BeastModels.heavy_quad(q)
	# 어깨 혹과 목덜미 갈기(약점)
	b.ellipsoid(b.bone_pos(&"chest") + Vector3(0, 0.62, 0.05), Vector3(0.45, 0.25, 0.55), &"chest", K.FUR, top.darkened(0.15), top)
	var mane := b.bone_pos(&"neck") + Vector3(0, 0.42, 0.0)
	b.ellipsoid(mane, Vector3(0.22, 0.16, 0.4), &"neck", K.FUR, top.darkened(0.35), top.darkened(0.2))
	b.socket(&"mane", &"neck", Transform3D(Basis(), mane - b.bone_pos(&"neck")))
	# 콧등의 긴 뿔과 이마의 짧은 뿔
	b.fur = 0.0
	var m := _socket_pos(b, &"mouth")
	var horn := Color(0.45, 0.4, 0.32)
	b.cone(m + Vector3(0, 0.18, 0.1), m + Vector3(0, 0.85, -0.55), 0.14, &"head", K.HORN, horn, Vector3(0, -0.05, -0.12), 10,
		Color(0.75, 0.7, 0.6))
	b.cone(m + Vector3(0, 0.3, 0.38), m + Vector3(0, 0.6, 0.25), 0.1, &"head", K.HORN, horn, Vector3.ZERO, 8, Color(0.7, 0.66, 0.56))
	return b


static func woolly_mammoth() -> RigBuilder:
	var top := Color(0.42, 0.22, 0.12)
	var bottom := Color(0.3, 0.16, 0.09)
	var q := {
		"scale": 1.0, "height": 3.1, "length": 2.5, "chest": Vector2(1.0, 1.15), "waist": Vector2(0.95, 1.05),
		"hip": Vector2(0.9, 0.98), "belly": 0.12, "kind": K.FUR, "top": top, "bottom": bottom, "fur_length": 0.14,
		"fur_density": 5.0, "neck_len": 0.3, "neck_pitch": -5.0, "neck_r": Vector2(0.75, 0.8), "skull_len": 0.75,
		"skull": Vector2(0.6, 0.72), "snout_len": 0.2, "snout": Vector2(0.3, 0.3), "head_drop": 0.55, "leg_upper": 0.42,
		"leg_lower": 0.36, "foot": 0.38, "hoof": false, "tail_len": 0.45, "tail_r": 0.08, "ear_len": 0.22, "ear_w": 0.18,
		"ear_dir": Vector3(1.0, -0.2, 0.3), "eye": Color(0.1, 0.06, 0.03), "eye_scale": 0.6,
		"pattern": SpeciesModels.mottle(0.12, 1.2),
	}
	var b := BeastModels.heavy_quad(q)
	var hb := b.bone_pos(&"head")
	# 둥근 머리 혹과 어깨 혹
	b.ellipsoid(hb + Vector3(0, 0.55, -0.1), Vector3(0.5, 0.4, 0.5), &"head", K.FUR, top, top.darkened(0.1))
	b.ellipsoid(b.bone_pos(&"chest") + Vector3(0, 1.05, 0.15), Vector3(0.8, 0.45, 0.9), &"chest", K.FUR, top, top)
	# 긴 코: 얼굴에서 아래로 늘어져 끝이 앞으로 말린다
	var m := _socket_pos(b, &"face")
	var trunk: Array[RigBuilder.P] = [
		RigBuilder.pt(m + Vector3(0, -0.05, -0.15), 0.26, 0.24, &"head"),
		RigBuilder.pt(m + Vector3(0, -0.6, -0.42), 0.19, 0.18, &"head"),
		RigBuilder.pt(m + Vector3(0, -1.3, -0.5), 0.14, 0.14, &"head"),
		RigBuilder.pt(m + Vector3(0, -1.9, -0.42), 0.11, 0.11, &"head"),
		RigBuilder.pt(m + Vector3(0, -2.2, -0.62), 0.09, 0.09, &"head"),
	]
	b.fur = 0.35
	b.loft(trunk, K.FUR, top, bottom, 14, 3, Vector3.FORWARD)
	b.fur = 0.0
	# 둥글게 휜 두 상아
	for side: float in [-1.0, 1.0]:
		var base := m + Vector3(side * 0.3, -0.45, -0.2)
		b.cone(base, base + Vector3(side * 0.55, 0.25, -1.65), 0.14, &"head", K.HORN, Color(0.9, 0.85, 0.7),
			Vector3(side * 0.25, -0.75, 0.0), 12, Color(0.96, 0.93, 0.84))
	# 짧은 꼬리 밑(약점)
	var tail := b.bone_pos(&"tail1")
	b.socket(&"tail_root", &"pelvis", Transform3D(Basis(), tail + Vector3(0, -0.1, -0.05) - b.bone_pos(&"pelvis")))
	return b


static func giant_elk() -> RigBuilder:
	var top := Color(0.4, 0.27, 0.15)
	var bottom := Color(0.78, 0.68, 0.52)
	var q := {
		"scale": 1.0, "height": 2.0, "length": 1.7, "chest": Vector2(0.45, 0.6), "waist": Vector2(0.4, 0.5),
		"hip": Vector2(0.42, 0.55), "belly": 0.03, "kind": K.FUR, "top": top, "bottom": bottom, "fur_length": 0.04,
		"neck_len": 0.62, "neck_pitch": 38.0, "neck_r": Vector2(0.22, 0.3), "skull_len": 0.42, "skull": Vector2(0.16, 0.18),
		"snout_len": 0.32, "snout": Vector2(0.09, 0.1), "head_drop": 0.65, "leg_upper": 0.13, "leg_lower": 0.07, "foot": 0.07,
		"hoof": true, "tail_len": 0.16, "tail_r": 0.05, "ear_len": 0.17, "ear_w": 0.06, "ear_dir": Vector3(1.0, 0.4, 0.2),
		"eye": Color(0.1, 0.06, 0.03), "pattern": SpeciesModels.mottle(0.1, 3.0),
	}
	var b := BeastModels.heavy_quad(q)
	var hb := b.bone_pos(&"head")
	# 목의 짙은 갈기
	b.fur = 1.0
	b.ellipsoid(b.bone_pos(&"neck") + Vector3(0, 0.05, -0.1), Vector3(0.2, 0.28, 0.32), &"neck", K.FUR, top.darkened(0.3), top.darkened(0.2))
	b.fur = 0.0
	# 두 뿔 사이의 하얀 이마(약점)
	var brow := hb + Vector3(0, 0.12, -0.12)
	b.ellipsoid(brow, Vector3(0.1, 0.06, 0.1), &"head", K.FUR_THIN, Color(0.92, 0.9, 0.84))
	b.socket(&"brow", &"head", Transform3D(Basis(), brow - hb))
	# 손바닥 모양 큰 뿔: 굵은 줄기가 옆으로 뻗고, 그 끝에서 위로 비스듬히 펼친 넓은 손바닥 판, 바깥 가장자리의 가지 여섯
	var antler := Color(0.72, 0.64, 0.5)
	for side: float in [-1.0, 1.0]:
		var base := hb + Vector3(side * 0.09, 0.12, -0.08)
		var bend := base + Vector3(side * 0.45, 0.14, 0.04)
		b.cone(base, bend + Vector3(side * 0.05, 0.02, 0), 0.085, &"head", K.HORN, antler, Vector3(0, 0.04, 0), 10, antler.darkened(0.1))
		var tilt := Basis(Vector3.FORWARD, -side * 0.5)
		var palm := bend + tilt * Vector3(side * 0.42, 0.0, 0.0) + Vector3(0, 0.06, 0.04)
		b.ellipsoid(palm, Vector3(0.48, 0.05, 0.34), &"head", K.HORN, antler, antler.darkened(0.15), 14, tilt)
		for k in 6:
			var t := float(k) / 5.0
			var edge := palm + tilt * Vector3(side * 0.42, 0.0, lerpf(-0.26, 0.28, t))
			var out := (tilt * Vector3(side * 0.6, 1.0, lerpf(-0.3, 0.4, t))).normalized()
			b.cone(edge, edge + out * (0.2 + 0.07 * sin(t * 5.0)), 0.035, &"head", K.HORN, antler, Vector3.ZERO, 6,
				Color(0.92, 0.88, 0.78))
		# 이마 쪽 작은 가지
		b.cone(base + Vector3(side * 0.1, 0.03, -0.02), base + Vector3(side * 0.18, 0.12, -0.3), 0.03, &"head", K.HORN, antler)
	return b


# --- 공룡(식#@싯2347..?티): 털 없는 두꺼운 가죽(HIDE), 길게 뻗은 꼬리. 모두 코드로 만든 오리지널 모양 ---

## 긴 공룡 꼬리: 엉덩이에서 뒤로 뻗어 끝이 조금 처진다. 끝점을 돌려준다.
static func _dino_tail(b: RigBuilder, length: float, r: float, top: Color, bottom: Color, droop: float) -> Vector3:
	var base := b.bone_pos(&"tail1") + Vector3(0, 0.05, -0.1)
	var bones: Array[StringName] = [&"tail1", &"tail2", &"tail3", &"tail3", &"tail3"]
	var pts: Array[RigBuilder.P] = []
	for i in 5:
		var t := float(i) / 4.0
		var rr := r * (1.0 - 0.82 * t) + 0.015
		pts.append(RigBuilder.pt(base + Vector3(0, -droop * t * t, length * t), rr, rr * 0.9, bones[i]))
	b.loft(pts, K.HIDE, top, bottom, 14, 3)
	return base + Vector3(0, -droop, length)


## 공룡 가죽 무늬: 등의 짙은 가로 띠와 얼룩
static func _dino_paint(b: RigBuilder, band: Color, freq: float) -> void:
	JungleModels.repaint(b, [K.HIDE], func(v: Vector3, n: Vector3, c: Color) -> Color:
		var stripe := smoothstep(0.55, 0.85, sin(v.z * freq + SpeciesModels.noise3(v * 1.5) * 2.5)) * smoothstep(0.0, 0.6, n.y)
		return Color(c.lerp(band, stripe * 0.55), c.a))


## 세뿔 방패룡: 머리 뒤의 커다란 뼈 프릴(앞에서 쏘면 피해가 크게 준다), 이마의 긴 뿔 둘과 콧등의 짧은 뿔. 약점은 꼬리 뿌리.
static func tri_horn() -> RigBuilder:
	var top := Color(0.36, 0.4, 0.26)
	var bottom := Color(0.62, 0.58, 0.42)
	var q := {
		"scale": 1.0, "height": 2.0, "length": 2.5, "chest": Vector2(0.78, 0.82), "waist": Vector2(0.85, 0.88),
		"hip": Vector2(0.78, 0.84), "belly": 0.12, "kind": K.HIDE, "fur": 0.0, "top": top, "bottom": bottom,
		"neck_len": 0.3, "neck_pitch": -12.0, "neck_r": Vector2(0.5, 0.55), "skull_len": 0.8, "skull": Vector2(0.4, 0.42),
		"snout_len": 0.5, "snout": Vector2(0.2, 0.24), "head_drop": 0.35, "leg_upper": 0.27, "leg_lower": 0.23, "foot": 0.24,
		"hoof": false, "tail_len": 0.25, "tail_r": 0.25, "ear_len": 0.02, "ear_w": 0.02, "eye": Color(0.85, 0.55, 0.1),
		"eye_scale": 0.7, "pattern": SpeciesModels.mottle(0.14, 1.4),
	}
	var b := BeastModels.heavy_quad(q)
	b.fur = 0.0
	_dino_tail(b, 2.2, 0.38, top, bottom, 0.5)
	_dino_paint(b, Color(0.2, 0.24, 0.14), 5.0)
	var hb := b.bone_pos(&"head")
	# 프릴: 머리 뒤로 세운 넓은 뼈 판과 가장자리의 뾰족한 돌기
	var frill := hb + Vector3(0, 0.55, 0.3)
	b.ellipsoid(frill, Vector3(1.1, 0.9, 0.12), &"head", K.HORN, Color(0.62, 0.36, 0.2), Color(0.8, 0.6, 0.34))
	for i in 9:
		var a := PI * (0.05 + 0.9 * float(i) / 8.0)
		var rim := frill + Vector3(cos(a) * 1.05, sin(a) * 0.85, 0.0)
		b.cone(rim, rim + Vector3(cos(a) * 0.28, sin(a) * 0.28, 0.05), 0.07, &"head", K.HORN, Color(0.85, 0.78, 0.6),
			Vector3.ZERO, 6, Color(0.95, 0.9, 0.75))
	b.socket(&"frill", &"head", Transform3D(Basis(), frill - hb))
	# 이마의 긴 뿔 둘(앞·위로), 콧등의 짧은 뿔
	var m := _socket_pos(b, &"mouth")
	var face := _socket_pos(b, &"face")
	for side: float in [-1.0, 1.0]:
		var base := face + Vector3(side * 0.24, 0.32, 0.05)
		b.cone(base, base + Vector3(side * 0.12, 0.55, -1.05), 0.11, &"head", K.HORN, Color(0.86, 0.8, 0.66),
			Vector3(0, 0.15, 0.0), 10, Color(0.95, 0.92, 0.82))
	b.cone(m + Vector3(0, 0.25, 0.15), m + Vector3(0, 0.6, -0.1), 0.09, &"head", K.HORN, Color(0.8, 0.74, 0.6), Vector3.ZERO, 8,
		Color(0.92, 0.88, 0.76))
	# 앵무새 같은 부리
	b.cone(m + Vector3(0, 0.0, 0.08), m + Vector3(0, -0.2, -0.18), 0.12, &"head", K.HORN, Color(0.2, 0.18, 0.16), Vector3.ZERO, 8)
	# 꼬리 뿌리(약점)
	var tail := b.bone_pos(&"tail1")
	b.socket(&"tail_root", &"pelvis", Transform3D(Basis(), tail + Vector3(0, 0.1, 0.1) - b.bone_pos(&"pelvis")))
	return b


## 곤봉꼬리 갑옷룡: 낮고 넓적한 몸, 등을 덮은 뼈 골판과 옆구리 가시, 꼬리 끝의 무거운 뼈 곤봉. 약점은 목 밑의 부드러운 살.
static func club_tail() -> RigBuilder:
	var top := Color(0.42, 0.34, 0.24)
	var bottom := Color(0.66, 0.56, 0.42)
	var q := {
		"scale": 1.0, "height": 1.45, "length": 2.4, "chest": Vector2(0.95, 0.6), "waist": Vector2(1.05, 0.62),
		"hip": Vector2(0.98, 0.6), "belly": 0.08, "kind": K.HIDE, "fur": 0.0, "top": top, "bottom": bottom,
		"neck_len": 0.22, "neck_pitch": -8.0, "neck_r": Vector2(0.45, 0.36), "skull_len": 0.45, "skull": Vector2(0.38, 0.3),
		"snout_len": 0.22, "snout": Vector2(0.2, 0.16), "head_drop": 0.3, "leg_upper": 0.22, "leg_lower": 0.19, "foot": 0.21,
		"hoof": false, "tail_len": 0.25, "tail_r": 0.25, "ear_len": 0.02, "ear_w": 0.02, "eye": Color(0.6, 0.35, 0.1),
		"eye_scale": 0.6, "pattern": SpeciesModels.mottle(0.12, 1.6),
	}
	var b := BeastModels.heavy_quad(q)
	b.fur = 0.0
	var tip := _dino_tail(b, 2.6, 0.34, top, bottom, 0.2)
	_dino_paint(b, Color(0.25, 0.2, 0.13), 7.0)
	# 꼬리 끝의 뼈 곤봉(양쪽으로 불룩한 혹 둘)
	b.ellipsoid(tip + Vector3(0, 0.0, -0.1), Vector3(0.5, 0.3, 0.42), &"tail3", K.HORN, Color(0.55, 0.47, 0.36), Color(0.7, 0.62, 0.48))
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(tip + Vector3(side * 0.38, 0.0, 0.0), Vector3(0.26, 0.24, 0.3), &"tail3", K.HORN, Color(0.6, 0.52, 0.4))
	b.socket(&"club", &"tail3", Transform3D(Basis(), tip - b.bone_pos(&"tail3")))
	# 등 골판: 세 줄로 늘어선 뼈 판과 옆구리의 긴 가시
	var spine := b.bone_pos(&"spine")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7313
	for row in 3:
		var x := (float(row) - 1.0) * 0.48
		for k in 6:
			var z := -1.0 + float(k) * 0.42
			var at := spine + Vector3(x, 0.55 - absf(x) * 0.35, z)
			var bone: StringName = &"chest" if z < -0.3 else (&"spine" if z < 0.5 else &"pelvis")
			b.cone(at, at + Vector3(x * 0.15, 0.22 + rng.randf() * 0.08, 0.05), 0.13, bone, K.HORN, Color(0.5, 0.42, 0.32), Vector3.ZERO, 6,
				Color(0.72, 0.64, 0.5))
	for side: float in [-1.0, 1.0]:
		for k in 4:
			var at := spine + Vector3(side * 0.98, 0.1, -0.8 + float(k) * 0.55)
			b.cone(at, at + Vector3(side * 0.55, 0.05, 0.1), 0.08, &"spine", K.HORN, Color(0.62, 0.55, 0.42), Vector3.ZERO, 6,
				Color(0.85, 0.8, 0.68))
	b.socket(&"plates", &"spine", Transform3D(Basis(), Vector3(0, 0.62, 0)))
	# 목 밑의 부드러운 살(약점): 옅은 살빛
	var neck := b.bone_pos(&"neck")
	b.ellipsoid(neck + Vector3(0, -0.3, -0.12), Vector3(0.28, 0.16, 0.3), &"neck", K.SKIN, Color(0.85, 0.62, 0.5))
	b.socket(&"throat", &"neck", Transform3D(Basis(), Vector3(0, -0.32, -0.12)))
	return b


## 긴목 땅울림룡: 아주 긴 목과 꼬리, 기둥 같은 네 다리. 머리는 몸에 비해 아주 작고 높이 달렸다(약점).
static func long_neck() -> RigBuilder:
	var top := Color(0.4, 0.38, 0.34)
	var bottom := Color(0.6, 0.56, 0.48)
	var q := {
		"scale": 1.0, "height": 3.4, "length": 3.8, "chest": Vector2(1.25, 1.35), "waist": Vector2(1.35, 1.45),
		"hip": Vector2(1.25, 1.35), "belly": 0.18, "kind": K.HIDE, "fur": 0.0, "top": top, "bottom": bottom,
		"neck_len": 0.6, "neck_pitch": 40.0, "neck_r": Vector2(0.6, 0.65), "skull_len": 0.12, "skull": Vector2(0.1, 0.1),
		"snout_len": 0.05, "snout": Vector2(0.05, 0.05), "head_drop": 0.2, "leg_upper": 0.46, "leg_lower": 0.42, "foot": 0.44,
		"hoof": false, "tail_len": 0.3, "tail_r": 0.4, "ear_len": 0.02, "ear_w": 0.02, "eye": Color(0.3, 0.2, 0.1),
		"eye_scale": 0.6, "pattern": SpeciesModels.mottle(0.1, 0.9),
	}
	var b := BeastModels.heavy_quad(q)
	b.fur = 0.0
	_dino_tail(b, 5.5, 0.6, top, bottom, 1.4)
	_dino_paint(b, Color(0.28, 0.26, 0.22), 3.0)
	# 긴 목: 목 뼈에서 위·앞으로 길게(머리 높이 약 7m), 끝에 작은 머리(heavy_quad의 머리는 아주 작게 만들어 목 속에 묻었다)
	var nb := b.bone_pos(&"neck")
	var dir := Vector3(0, 0.78, -0.62).normalized()
	var neck_len := 4.4
	var head_at := nb + dir * neck_len
	var pts: Array[RigBuilder.P] = []
	for i in 5:
		var t := float(i) / 4.0
		var rr := lerpf(0.62, 0.22, t)
		pts.append(RigBuilder.pt(nb + dir * neck_len * t + Vector3(0, -0.25 * sin(t * PI), 0), rr, rr * 1.05, &"neck"))
	b.loft(pts, K.HIDE, top, bottom, 16, 3)
	b.ellipsoid(head_at + Vector3(0, 0.05, -0.12), Vector3(0.24, 0.24, 0.42), &"neck", K.HIDE, top, bottom)
	b.ellipsoid(head_at + Vector3(0, -0.05, -0.5), Vector3(0.16, 0.14, 0.22), &"neck", K.HIDE, top, bottom)
	for side: float in [-1.0, 1.0]:
		b.eye(head_at + Vector3(side * 0.2, 0.1, -0.2), 0.05, &"neck", Vector3(side * 0.8, 0.1, -0.5), Color(0.3, 0.2, 0.1))
	b.socket(&"small_head", &"neck", Transform3D(Basis(), head_at - nb))
	b.socket(&"neck_mid", &"neck", Transform3D(Basis(), dir * neck_len * 0.45))
	return b


# --- 스포츠카(초~고추장이 되살아날 때 나온다) ---

## 낮고 납작한 빨간 스포츠카(길이 4.3m, 폭 1.95m, 높이 1.15m). 코드로 만든 오리지널 모양 — 실제 상표·차 이름·엠블럼은 없다.
## 쐐기 모양 앞코, 검은 유리 지붕, 뒤의 작은 날개(스포일러), 큰 바퀴 넷(검은 고무와 은빛 휠), 노란 앞등과 붉은 뒷등,
## 뒤범퍼 밑의 굵은 배기구 둘(약점, 주황으로 달아 있다). 앞 = -Z.
static func sports_car() -> RigBuilder:
	var b := RigBuilder.new()
	b.fur = 0.0
	var red := Color(0.82, 0.06, 0.05)
	var dark := Color(0.06, 0.06, 0.07)
	var glass := Color(0.08, 0.1, 0.13)
	var silver := Color(0.78, 0.79, 0.82)
	b.bone(&"root", &"", Vector3(0, 0.0, 0))
	b.bone(&"chassis", &"root", Vector3(0, 0.55, 0))
	b.bone(&"cabin", &"chassis", Vector3(0, 1.0, 0.2))
	b.bone(&"exhaust", &"chassis", Vector3(0, 0.32, 2.12))
	for k in 4:
		var x := -0.86 if k % 2 == 0 else 0.86
		var z := -1.35 if k < 2 else 1.3
		b.bone(StringName("wheel%d" % k), &"root", Vector3(x, 0.36, z))
	# 차체: 아래 몸통, 낮은 앞코(쐐기), 높은 뒤 덮개, 옆 문턱
	CityModels.box(b, Vector3(0, 0.55, 0.05), Vector3(1.9, 0.42, 4.1), &"chassis", K.ALLOY, red)
	CityModels.box(b, Vector3(0, 0.74, -1.45), Vector3(1.84, 0.12, 1.3), &"chassis", K.ALLOY, red.lightened(0.06),
		Basis(Vector3.RIGHT, -0.12))
	CityModels.box(b, Vector3(0, 0.8, 1.45), Vector3(1.86, 0.18, 1.2), &"chassis", K.ALLOY, red)
	CityModels.box(b, Vector3(0, 0.36, 0.0), Vector3(1.96, 0.1, 3.3), &"chassis", K.LEATHER, dark)
	# 앞뒤 범퍼(검은 띠)와 앞 흡기구
	CityModels.box(b, Vector3(0, 0.42, -2.08), Vector3(1.86, 0.16, 0.08), &"chassis", K.LEATHER, dark)
	CityModels.box(b, Vector3(0, 0.45, 2.12), Vector3(1.86, 0.2, 0.08), &"chassis", K.LEATHER, dark)
	# 유리 지붕(검은 유리)과 빨간 지붕 판
	CityModels.box(b, Vector3(0, 1.0, 0.2), Vector3(1.4, 0.34, 1.7), &"cabin", K.METAL, glass)
	CityModels.box(b, Vector3(0, 1.18, 0.3), Vector3(1.3, 0.05, 1.1), &"cabin", K.ALLOY, red)
	CityModels.box(b, Vector3(0, 0.95, -0.72), Vector3(1.36, 0.06, 0.5), &"cabin", K.METAL, glass, Basis(Vector3.RIGHT, -0.75))
	# 뒤의 작은 날개(스포일러)
	for side: float in [-1.0, 1.0]:
		CityModels.box(b, Vector3(side * 0.62, 1.0, 1.85), Vector3(0.06, 0.24, 0.12), &"chassis", K.METAL, dark)
	CityModels.box(b, Vector3(0, 1.13, 1.88), Vector3(1.7, 0.05, 0.32), &"chassis", K.ALLOY, dark)
	# 앞등(노랑)과 뒷등(빨강)
	for side: float in [-1.0, 1.0]:
		CityModels.light(b, Vector3(side * 0.7, 0.68, -2.05), 0.09, &"chassis", Color(1.0, 0.92, 0.6))
		CityModels.box(b, Vector3(side * 0.66, 0.78, 2.07), Vector3(0.42, 0.07, 0.04), &"chassis", K.GLOW, Color(1.0, 0.12, 0.08))
	# 배기구 둘(약점): 은빛 관 끝이 주황으로 달아 있다.
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 0.32, 0.32, 2.05)
		CityModels.tube(b, at, at + Vector3(0, 0, 0.22), 0.07, 0.08, &"exhaust", K.METAL, silver, 10)
		CityModels.light(b, at + Vector3(0, 0, 0.23), 0.055, &"exhaust", Color(1.0, 0.45, 0.1))
	# 바퀴: 검은 고무와 은빛 휠
	for k in 4:
		var wb := StringName("wheel%d" % k)
		var c := b.bone_pos(wb)
		var sx := -1.0 if k % 2 == 0 else 1.0
		CityModels.tube(b, c - Vector3(0.13 * sx, 0, 0), c + Vector3(0.13 * sx, 0, 0), 0.36, 0.36, wb, K.LEATHER, dark, 18)
		b.ellipsoid(c + Vector3(0.13 * sx, 0, 0), Vector3(0.03, 0.24, 0.24), wb, K.METAL, silver, silver, 14)
	b.socket(&"chassis", &"chassis", Transform3D(Basis(), Vector3(0, 0.0, 0)))
	b.socket(&"cabin", &"cabin", Transform3D(Basis(), Vector3(0, 0.0, 0)))
	b.socket(&"exhaust", &"exhaust", Transform3D(Basis(), Vector3(0, 0.0, 0.1)))
	return b
