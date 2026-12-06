class_name JungleModels
extends RefCounted
## 3지역 써디 정글의 몬스터 모델(RigBuilder로 만든 절차적 모델, SpeciesModels가 찾는다).
## 좌표: 앞 = -Z, 위 = +Y, 원점 = 몸 아래 땅(m). 날짐승은 원점이 몸 가운데다(공중에 뜬다).
## 정글투숭이·방울독 개구리·덩굴흉내 뱀·밤그늘 표범·왕부리새·꿀꺽 파리지옥·뿔장수 철갑충·이끼섬 거북과
## 보스 「동물의 왕-국」(사자 몸에 철갑충 뿔·왕부리새 머리와 날개·거북 등딱지·뱀 꼬리·표범 무늬 앞발·개구리 심장 주머니),
## 보스의 분신(같은 몸을 작게, 짙은 이끼색으로). 정글 고블린의 몸은 SpeciesModels.goblin이고 차림만 여기서 입힌다.
## 알아볼 수 있는 실루엣과 색까지 만들어 두었다(세부는 다듬을 수 있다).

const K := CreatureMaterials.Kind
const IDS: Array[StringName] = [&"jungle_monkey", &"dart_frog", &"vine_snake", &"shadow_jaguar", &"great_beak", &"gulp_trap",
	&"rhino_beetle", &"moss_tortoise", &"beast_kingdom", &"beast_kingdom_clone"]
## 분신: 본체(크기 2.9)의 약 60%, 짙은 이끼색 털과 검푸른 갈기, 초록으로 빛나는 눈
const CLONE_LOOK := {"scale": 1.7, "tawny": Color(0.25, 0.33, 0.19), "cream": Color(0.46, 0.53, 0.36),
	"legs": Color(0.3, 0.38, 0.22), "mane": Color(0.08, 0.15, 0.09), "eye": Color(0.45, 1.0, 0.5)}


static func has_model(id: StringName) -> bool:
	return IDS.has(id)


static func build(id: StringName) -> RigBuilder:
	match id:
		&"jungle_monkey":
			return jungle_monkey()
		&"dart_frog":
			return dart_frog()
		&"vine_snake":
			return vine_snake()
		&"shadow_jaguar":
			return shadow_jaguar()
		&"great_beak":
			return great_beak()
		&"gulp_trap":
			return gulp_trap()
		&"rhino_beetle":
			return rhino_beetle()
		&"moss_tortoise":
			return moss_tortoise()
		&"beast_kingdom":
			return beast_kingdom()
		&"beast_kingdom_clone":
			return beast_kingdom(CLONE_LOOK)
	return null


## 만든 뒤 털 표면의 정점 색에 무늬를 더 칠한다(늑대형 몸에 표범 무늬를 입힐 때).
static func repaint(b: RigBuilder, kinds: Array, fn: Callable) -> void:
	for kind: int in kinds:
		if not b._surfs.has(kind):
			continue
		var s: RigBuilder.Surf = b._surfs[kind]
		for i in s.verts.size():
			s.colors[i] = fn.call(s.verts[i], s.normals[i], s.colors[i])


## 표범 고리 무늬(rosette): 둥근 고리 안쪽은 조금 옅고 테두리는 짙다.
static func rosette(v: Vector3, freq: float) -> float:
	var q := v * freq
	var cell := Vector3(floorf(q.x), floorf(q.y), floorf(q.z))
	var best := 9.0
	for dx in [-1.0, 0.0, 1.0]:
		for dy in [-1.0, 0.0, 1.0]:
			for dz in [-1.0, 0.0, 1.0]:
				var c := cell + Vector3(dx, dy, dz)
				var h := Vector3(fposmod(sin(c.dot(Vector3(12.9, 78.2, 37.7))) * 43758.5, 1.0),
					fposmod(sin(c.dot(Vector3(39.3, 11.1, 83.4))) * 24634.6, 1.0),
					fposmod(sin(c.dot(Vector3(73.1, 52.2, 9.1))) * 17351.2, 1.0))
				best = minf(best, (c + h * 0.8 + Vector3(0.1, 0.1, 0.1) - q).length())
	return smoothstep(0.42, 0.3, best) - smoothstep(0.28, 0.14, best) * 0.8


# --- 정글투숭이: 구부정한 원숭이. 귤빛 도는 갈색 털, 크림빛 배, 맨살 얼굴(분홍 주둥이)과 큰 갈색 눈,
# 둥근 귀, 정수리의 삐죽 솟은 털, 무릎까지 닿는 긴 팔, 둥글게 말아 올린 꼬리 ---

static func jungle_monkey() -> RigBuilder:
	var b := RigBuilder.new()
	var fur := Color(0.5, 0.32, 0.17)
	var belly := Color(0.78, 0.62, 0.42)
	var face := Color(0.82, 0.6, 0.5)
	var dark := Color(0.2, 0.13, 0.08)
	b.fur_length = 0.022
	b.pattern = SpeciesModels.mottle(0.14, 9.0)
	b.bone(&"root", &"", Vector3(0, 0.62, 0))
	b.bone(&"spine", &"root", Vector3(0, 0.7, 0.02))
	b.bone(&"chest", &"spine", Vector3(0, 0.88, 0.0))
	b.bone(&"neck", &"chest", Vector3(0, 1.0, -0.05))
	b.bone(&"head", &"neck", Vector3(0, 1.08, -0.08))
	b.bone(&"jaw", &"head", Vector3(0, 1.03, -0.17))
	for s: float in [-1.0, 1.0]:
		var sn := "l" if s < 0.0 else "r"
		b.bone(StringName("ear_" + sn), &"head", Vector3(s * 0.11, 1.12, -0.06))
		b.bone(StringName("arm_upper_" + sn), &"chest", Vector3(s * 0.17, 0.96, 0.0))
		b.bone(StringName("arm_lower_" + sn), StringName("arm_upper_" + sn), Vector3(s * 0.21, 0.69, 0.02))
		b.bone(StringName("hand_" + sn), StringName("arm_lower_" + sn), Vector3(s * 0.22, 0.43, -0.02))
		b.bone(StringName("leg_upper_" + sn), &"root", Vector3(s * 0.1, 0.6, 0.03))
		b.bone(StringName("leg_lower_" + sn), StringName("leg_upper_" + sn), Vector3(s * 0.11, 0.34, -0.04))
		b.bone(StringName("foot_" + sn), StringName("leg_lower_" + sn), Vector3(s * 0.11, 0.07, 0.02))
	b.bone(&"tail1", &"root", Vector3(0, 0.6, 0.13))
	b.bone(&"tail2", &"tail1", Vector3(0, 0.48, 0.42))
	b.bone(&"tail3", &"tail2", Vector3(0, 0.66, 0.72))
	# 몸통: 엉덩이 → 허리 → 가슴(앞으로 조금 숙였다)
	var body: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.56, 0.04), 0.13, 0.11, &"root"),
		RigBuilder.pt(Vector3(0, 0.66, 0.03), 0.15, 0.13, &"root"),
		RigBuilder.pt(Vector3(0, 0.78, 0.02), 0.14, 0.13, &"spine"),
		RigBuilder.pt(Vector3(0, 0.9, -0.01), 0.17, 0.14, &"chest"),
		RigBuilder.pt(Vector3(0, 0.99, -0.04), 0.12, 0.1, &"chest"),
	]
	b.loft(body, K.FUR, fur, belly, 18, 3)
	# 머리: 둥근 정수리, 맨살 얼굴과 튀어나온 주둥이
	b.ellipsoid(Vector3(0, 1.12, -0.07), Vector3(0.12, 0.115, 0.11), &"head", K.FUR, fur, fur.darkened(0.1), 16)
	b.fur = 0.0
	b.ellipsoid(Vector3(0, 1.1, -0.15), Vector3(0.09, 0.08, 0.05), &"head", K.SKIN, face, face.darkened(0.1), 14)
	b.ellipsoid(Vector3(0, 1.06, -0.19), Vector3(0.06, 0.045, 0.045), &"jaw", K.SKIN, face.lightened(0.05), face, 12)
	b.ellipsoid(Vector3(0, 1.075, -0.228), Vector3(0.025, 0.012, 0.01), &"head", K.SKIN, Color(0.3, 0.16, 0.14))
	for s: float in [-1.0, 1.0]:
		b.eye(Vector3(s * 0.038, 1.13, -0.18), 0.024, &"head", Vector3(s * 0.15, 0.05, -1.0), Color(0.45, 0.25, 0.08),
			Color(0.95, 0.92, 0.86), 0.45, 0.85)
		b.ellipsoid(Vector3(s * 0.04, 1.165, -0.17), Vector3(0.04, 0.012, 0.02), &"head", K.SKIN, face.darkened(0.25))
		var ear := StringName("ear_" + ("l" if s < 0.0 else "r"))
		b.flap(Vector3(s * 0.125, 1.12, -0.06), Vector2(0.05, 0.045), 0.012, ear, K.SKIN_THIN, face.darkened(0.1),
			Basis(Vector3.UP, s * 1.4))
	# 정수리의 삐죽 솟은 털(익살스러운 실루엣)
	b.fur = 1.0
	for k in 3:
		var base := Vector3((k - 1) * 0.03, 1.21, -0.06 + k * 0.02)
		b.cone(base, base + Vector3((k - 1) * 0.05, 0.12 - absf(k - 1) * 0.03, 0.03), 0.03, &"head", K.FUR, fur.darkened(0.2),
			Vector3.ZERO, 6, dark)
	# 팔(무릎까지 닿게 길다)과 다리, 손발은 맨살
	for s: float in [-1.0, 1.0]:
		var sn := "l" if s < 0.0 else "r"
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		DesertModelKit.segment(b, b.bone_pos(au), b.bone_pos(al), 0.06, 0.05, au, K.FUR, fur, belly, 10, Vector3.FORWARD)
		DesertModelKit.segment(b, b.bone_pos(al), b.bone_pos(hd), 0.05, 0.04, al, K.FUR, fur, belly, 10, Vector3.FORWARD)
		b.fur = 0.0
		b.ellipsoid(b.bone_pos(hd) + Vector3(0, -0.04, -0.01), Vector3(0.04, 0.06, 0.03), hd, K.SKIN, face.darkened(0.2))
		b.fur = 1.0
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		DesertModelKit.segment(b, b.bone_pos(lu), b.bone_pos(ll), 0.075, 0.055, lu, K.FUR, fur, belly, 10, Vector3.FORWARD)
		DesertModelKit.segment(b, b.bone_pos(ll), b.bone_pos(ft), 0.055, 0.04, ll, K.FUR, fur, belly, 10, Vector3.FORWARD)
		b.fur = 0.0
		b.ellipsoid(b.bone_pos(ft) + Vector3(0, -0.03, -0.06), Vector3(0.045, 0.03, 0.09), ft, K.SKIN, face.darkened(0.25))
		b.fur = 1.0
	# 둥글게 말아 올린 꼬리
	var tail: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.6, 0.12), 0.04, 0.04, &"tail1"),
		RigBuilder.pt(Vector3(0, 0.5, 0.3), 0.032, 0.032, &"tail1"),
		RigBuilder.pt(Vector3(0, 0.5, 0.52), 0.028, 0.028, &"tail2"),
		RigBuilder.pt(Vector3(0, 0.68, 0.7), 0.024, 0.024, &"tail3"),
		RigBuilder.pt(Vector3(0, 0.84, 0.64), 0.02, 0.02, &"tail3"),
		RigBuilder.pt(Vector3(0, 0.86, 0.52), 0.014, 0.014, &"tail3"),
	]
	b.loft(tail, K.FUR, fur, fur.darkened(0.1), 10, 3)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.04, -0.02)))
	b.socket(&"hand_r", &"hand_r", Transform3D(Basis(), Vector3(0, -0.06, 0)))
	return b


# --- 방울독 개구리: 반들거리는 파란 몸에 검은 점, 노란 줄무늬 다리, 검은 큰 눈, 목의 노란 울음주머니(약점) ---

static func dart_frog() -> RigBuilder:
	var s := 0.8
	var b := RigBuilder.new()
	var blue := Color(0.1, 0.36, 0.86)
	var deep := Color(0.05, 0.16, 0.5)
	var yellow := Color(1.0, 0.82, 0.12)
	b.pattern = func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var spot := smoothstep(0.32, 0.46, SpeciesModels.noise3(v * 9.0 + Vector3(2, 5, 1)))
		return Color(c.lerp(Color(0.02, 0.02, 0.03), spot * 0.95), c.a)
	var P := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) * s
	b.bone(&"root", &"", P.call(0, 0.35, 0.05))
	b.bone(&"pelvis", &"root", P.call(0, 0.32, 0.3))
	b.bone(&"spine", &"root", P.call(0, 0.38, 0.05))
	b.bone(&"chest", &"spine", P.call(0, 0.38, -0.2))
	b.bone(&"neck", &"chest", P.call(0, 0.4, -0.35))
	b.bone(&"head", &"neck", P.call(0, 0.42, -0.45))
	b.bone(&"jaw", &"head", P.call(0, 0.32, -0.42))
	b.bone(&"throat", &"jaw", P.call(0, 0.24, -0.46))
	b.bone(&"ear_l", &"head", P.call(-0.15, 0.55, -0.5))
	b.bone(&"ear_r", &"head", P.call(0.15, 0.55, -0.5))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.bone(StringName("fl_upper_" + sn), &"chest", P.call(side * 0.24, 0.3, -0.28))
		b.bone(StringName("fl_lower_" + sn), StringName("fl_upper_" + sn), P.call(side * 0.34, 0.16, -0.36))
		b.bone(StringName("fl_foot_" + sn), StringName("fl_lower_" + sn), P.call(side * 0.36, 0.03, -0.42))
		b.bone(StringName("hl_upper_" + sn), &"pelvis", P.call(side * 0.28, 0.3, 0.3))
		b.bone(StringName("hl_lower_" + sn), StringName("hl_upper_" + sn), P.call(side * 0.44, 0.2, 0.05))
		b.bone(StringName("hl_foot_" + sn), StringName("hl_lower_" + sn), P.call(side * 0.42, 0.05, 0.45))
	var body: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 0.32, 0.46), 0.2 * s, 0.14 * s, &"pelvis"),
		RigBuilder.pt(P.call(0, 0.36, 0.28), 0.32 * s, 0.22 * s, &"pelvis"),
		RigBuilder.pt(P.call(0, 0.39, 0.05), 0.36 * s, 0.25 * s, &"spine"),
		RigBuilder.pt(P.call(0, 0.39, -0.2), 0.33 * s, 0.23 * s, &"chest"),
		RigBuilder.pt(P.call(0, 0.4, -0.36), 0.3 * s, 0.18 * s, &"neck"),
	]
	b.loft(body, K.WET_SKIN, blue, deep, 22, 4)
	var head: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 0.43, -0.36), 0.29 * s, 0.16 * s, &"head"),
		RigBuilder.pt(P.call(0, 0.43, -0.5), 0.25 * s, 0.13 * s, &"head"),
		RigBuilder.pt(P.call(0, 0.41, -0.6), 0.15 * s, 0.09 * s, &"head"),
	]
	b.loft(head, K.WET_SKIN, blue, deep, 20, 4)
	var jaw: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 0.31, -0.34), 0.27 * s, 0.09 * s, &"jaw"),
		RigBuilder.pt(P.call(0, 0.3, -0.5), 0.22 * s, 0.06 * s, &"jaw"),
		RigBuilder.pt(P.call(0, 0.31, -0.58), 0.13 * s, 0.05 * s, &"jaw"),
	]
	b.loft(jaw, K.WET_SKIN, deep, deep, 18, 3)
	# 울음주머니(약점): 턱 아래 노란 방울
	b.pattern = Callable()
	b.ellipsoid(P.call(0, 0.24, -0.46), Vector3(0.14, 0.09, 0.12) * s, &"throat", K.WET_SKIN, yellow, yellow.darkened(0.15), 16)
	b.pattern = func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var spot := smoothstep(0.32, 0.46, SpeciesModels.noise3(v * 9.0 + Vector3(2, 5, 1)))
		return Color(c.lerp(Color(0.02, 0.02, 0.03), spot * 0.95), c.a)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var eb := b.bone_pos(StringName("ear_" + sn))
		b.ellipsoid(eb + P.call(0, -0.02, 0), Vector3(0.07, 0.06, 0.07) * s, &"head", K.WET_SKIN, blue)
		b.eye(eb + P.call(side * 0.01, 0.02, -0.03), 0.058 * s, &"head", Vector3(side * 0.6, 0.35, -0.7), Color(0.05, 0.05, 0.06),
			Color(0.02, 0.02, 0.03), 0.6, 1.2)
		# 다리: 노랑·검정 줄무늬
		var stripe := func(v: Vector3, _n: Vector3, c: Color) -> Color:
			return Color(yellow if sin((v.x + v.z) * 70.0) > 0.0 else Color(0.03, 0.03, 0.04), c.a)
		for chain: Array in [["fl_upper_", "fl_lower_", "fl_foot_"], ["hl_upper_", "hl_lower_", "hl_foot_"]]:
			var a := b.bone_pos(StringName(String(chain[0]) + sn))
			var m := b.bone_pos(StringName(String(chain[1]) + sn))
			var f := b.bone_pos(StringName(String(chain[2]) + sn))
			var leg: Array[RigBuilder.P] = [
				RigBuilder.pt(a, 0.07 * s, 0.07 * s, StringName(String(chain[0]) + sn)),
				RigBuilder.pt(m, 0.05 * s, 0.05 * s, StringName(String(chain[1]) + sn)),
				RigBuilder.pt(f, 0.035 * s, 0.035 * s, StringName(String(chain[2]) + sn)),
			]
			b.loft(leg, K.WET_SKIN, yellow, yellow, 10, 3, Vector3.FORWARD, true, true, stripe)
			# 발가락 끝의 둥근 빨판
			for t: float in [-1.0, 0.0, 1.0]:
				var tip := f + Vector3(t * 0.05, -0.02, -0.07) * s
				b.ellipsoid(tip, Vector3(0.022, 0.016, 0.022) * s, StringName(String(chain[2]) + sn), K.WET_SKIN, deep)
	b.socket(&"head", &"head", Transform3D(Basis(), P.call(0, 0.0, -0.05)))
	b.socket(&"throat", &"throat", Transform3D.IDENTITY)
	return b


# --- 덩굴흉내 뱀: 덩굴처럼 가늘고 긴 초록 몸, 마름모 줄무늬, 잎 모양 비늘 돌기, 삼각형 머리와 노란 눈 ---

static func vine_snake() -> RigBuilder:
	var b := RigBuilder.new()
	var green := Color(0.24, 0.45, 0.13)
	var belly := Color(0.68, 0.7, 0.3)
	var dark := Color(0.1, 0.2, 0.06)
	b.pattern = func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var diamond := absf(fposmod(v.z * 3.0, 1.0) - 0.5) * 2.0 - absf(v.x) * 6.0
		return Color(c.lerp(dark, smoothstep(0.3, 0.55, diamond) * 0.7), c.a)
	b.bone(&"root", &"", Vector3(0, 0.12, 0))
	b.bone(&"neck", &"root", Vector3(0, 0.25, -0.45))
	b.bone(&"head", &"neck", Vector3(0, 0.42, -0.72))
	b.bone(&"jaw", &"head", Vector3(0, 0.39, -0.78))
	var spine_pts: Array[Vector3] = []
	var prev := &"root"
	for i in 10:
		var t := float(i) / 9.0
		var p := Vector3(sin(t * 5.0) * 0.18, 0.1 - t * 0.04, -0.3 + t * 2.9)
		spine_pts.append(p)
		var bn := StringName("spine%d" % i)
		b.bone(bn, prev, p)
		prev = bn
	# 몸: 목에서 꼬리 끝까지 가늘어진다(머리 쪽은 들려 있다).
	var pts: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.4, -0.7), 0.06, 0.05, &"head"),
		RigBuilder.pt(Vector3(0, 0.32, -0.55), 0.075, 0.065, &"neck"),
		RigBuilder.pt(Vector3(0, 0.18, -0.4), 0.085, 0.075, &"neck"),
	]
	for i in 10:
		var t := float(i) / 9.0
		var r := lerpf(0.1, 0.018, t * t)
		pts.append(RigBuilder.pt(spine_pts[i], r, r * 0.85, StringName("spine%d" % i)))
	b.loft(pts, K.SCALE, green, belly, 14, 3)
	# 덩굴 잎 같은 돌기(몸 위에 듬성듬성)
	b.pattern = Callable()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 9:
		var p := spine_pts[i]
		var side := -1.0 if i % 2 == 0 else 1.0
		b.flap(p + Vector3(side * 0.08, 0.07, 0), Vector2(0.06, 0.1), 0.006, StringName("spine%d" % i), K.SKIN_THIN,
			Color(0.3, 0.52, 0.16) * rng.randf_range(0.85, 1.1), Basis(Vector3.FORWARD, side * 0.6))
	# 삼각형 머리, 노란 눈, 갈라진 혀
	var head: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.42, -0.66), 0.075, 0.05, &"head"),
		RigBuilder.pt(Vector3(0, 0.42, -0.74), 0.09, 0.05, &"head"),
		RigBuilder.pt(Vector3(0, 0.41, -0.86), 0.05, 0.035, &"head"),
	]
	b.loft(head, K.SCALE, green.darkened(0.1), belly, 14, 3)
	for s: float in [-1.0, 1.0]:
		b.eye(Vector3(s * 0.06, 0.445, -0.76), 0.018, &"head", Vector3(s * 0.8, 0.2, -0.6), Color(0.95, 0.85, 0.15),
			Color(0.7, 0.6, 0.1), 0.25, 0.95)
	b.cone(Vector3(0, 0.4, -0.88), Vector3(0, 0.39, -1.0), 0.008, &"jaw", K.SKIN, Color(0.75, 0.15, 0.2))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.0, -0.06)))
	return b


# --- 밤그늘 표범: 늑대형 몸(긴 몸통)을 검게 칠하고 희미한 고리 무늬, 짧고 둥근 귀, 빛나는 연두빛 눈, 흰 수염 ---

static func shadow_jaguar() -> RigBuilder:
	var black := Color(0.07, 0.07, 0.075)
	var b := SpeciesModels.wolf({"scale": 1.25, "top": black, "bottom": Color(0.14, 0.13, 0.13), "saddle": black,
		"legs": Color(0.09, 0.085, 0.085), "mane": 0.85, "ears": 0.7, "eye": Color(0.7, 1.0, 0.2)})
	# 희미한 고리 무늬(빛을 받으면 갈색으로 비친다)
	repaint(b, [K.FUR, K.FUR_THIN], func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var ring := rosette(v, 7.0)
		return Color(c.lerp(Color(0.2, 0.14, 0.09), clampf(ring, 0.0, 1.0) * 0.8), c.a))
	var head := b.bone_pos(&"head")
	b.fur = 0.0
	for s: float in [-1.0, 1.0]:
		for k in 3:
			var base := head + Vector3(s * 0.05, -0.05 - k * 0.012, -0.2) * 1.25
			b.cone(base, base + Vector3(s * 0.2, 0.02 - k * 0.03, 0.02), 0.003, &"head", K.HORN, Color(0.85, 0.85, 0.8))
	# 길게 늘어진 고양이 꼬리
	var t0 := b.bone_pos(&"tail1")
	var tail: Array[RigBuilder.P] = [
		RigBuilder.pt(t0, 0.05, 0.05, &"tail1"),
		RigBuilder.pt(t0 + Vector3(0, -0.25, 0.3), 0.045, 0.045, &"tail2"),
		RigBuilder.pt(t0 + Vector3(0, -0.45, 0.6), 0.04, 0.04, &"tail3"),
		RigBuilder.pt(t0 + Vector3(0, -0.4, 0.9), 0.035, 0.035, &"tail3"),
	]
	b.fur = 1.0
	b.loft(tail, K.FUR, black, black, 10, 3)
	return b


# --- 왕부리새: 검은 몸과 흰 목, 노란 눈테와 파란 눈, 몸통만 한 귤빛 부리(끝은 붉고 위 선은 연두), 넓은 검은 날개,
# 붉은 꼬리 밑깃 ---

static func great_beak() -> RigBuilder:
	var b := RigBuilder.new()
	var black := Color(0.06, 0.06, 0.07)
	var white := Color(0.95, 0.93, 0.8)
	var orange := Color(1.0, 0.55, 0.1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5151
	b.fur_length = 0.018
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"head", &"root", Vector3(0, 0.12, -0.2))
	b.bone(&"jaw", &"head", Vector3(0, 0.1, -0.3))
	b.bone(&"ear_l", &"head", Vector3(-0.05, 0.18, -0.22))
	b.bone(&"ear_r", &"head", Vector3(0.05, 0.18, -0.22))
	b.ellipsoid(Vector3(0, 0.0, 0.02), Vector3(0.14, 0.15, 0.26), &"root", K.FUR, black, black, 16)
	b.ellipsoid(Vector3(0, 0.07, -0.16), Vector3(0.1, 0.09, 0.08), &"root", K.FUR, white, white.darkened(0.1), 14)
	b.ellipsoid(Vector3(0, 0.14, -0.22), Vector3(0.095, 0.1, 0.1), &"head", K.FUR, black, black, 14)
	b.fur = 0.0
	for s: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(s * 0.07, 0.16, -0.27), Vector3(0.03, 0.03, 0.015), &"head", K.SKIN, Color(0.6, 0.85, 0.2))
		b.eye(Vector3(s * 0.075, 0.16, -0.275), 0.016, &"head", Vector3(s * 0.8, 0.1, -0.5), Color(0.2, 0.5, 0.95))
	# 큰 부리(위·아래): 머리에서 앞으로 길게, 끝이 아래로 휜다.
	var beak_fn := func(v: Vector3, _n: Vector3, _c: Color) -> Color:
		var t := clampf((-v.z - 0.3) / 0.5, 0.0, 1.0)
		var col := Color(0.65, 0.85, 0.2).lerp(orange, smoothstep(0.0, 0.25, t)).lerp(Color(0.85, 0.12, 0.08), smoothstep(0.75, 1.0, t))
		return Color(col, 0.0)
	var upper: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.15, -0.3), 0.05, 0.075, &"head"),
		RigBuilder.pt(Vector3(0, 0.14, -0.48), 0.042, 0.06, &"head"),
		RigBuilder.pt(Vector3(0, 0.11, -0.66), 0.03, 0.04, &"head"),
		RigBuilder.pt(Vector3(0, 0.07, -0.78), 0.012, 0.015, &"head"),
	]
	b.loft(upper, K.HORN, orange, orange, 14, 3, Vector3.UP, true, true, beak_fn)
	var lower: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.085, -0.3), 0.04, 0.03, &"jaw"),
		RigBuilder.pt(Vector3(0, 0.08, -0.5), 0.032, 0.025, &"jaw"),
		RigBuilder.pt(Vector3(0, 0.07, -0.68), 0.015, 0.012, &"jaw"),
	]
	b.loft(lower, K.HORN, orange, orange, 12, 3, Vector3.UP, true, true, beak_fn)
	# 날개
	for s: float in [-1.0, 1.0]:
		var sn := "l" if s < 0.0 else "r"
		var up := StringName("wing_upper_" + sn)
		var lo := StringName("wing_lower_" + sn)
		b.bone(up, &"root", Vector3(s * 0.12, 0.06, -0.04))
		b.bone(lo, up, Vector3(s * 0.48, 0.07, -0.02))
		b.fur = 0.3
		b.flap(Vector3(s * 0.3, 0.065, 0.02), Vector2(0.2, 0.18), 0.02, up, K.FUR_THIN, black, Basis.IDENTITY)
		DesertModelKit.feather_row(b, Vector3(s * 0.16, 0.06, 0.04), Vector3(s * 0.48, 0.07, 0.06), 6, Vector3(s * 0.1, -0.03, 1.0),
			0.24, 0.05, up, black, Color(0.15, 0.15, 0.18), rng, s * 0.1)
		DesertModelKit.feather_row(b, Vector3(s * 0.5, 0.07, 0.0), Vector3(s * 0.86, 0.07, -0.02), 7, Vector3(s * 0.7, -0.05, 0.7),
			0.28, 0.05, lo, black, black, rng, s * 0.15)
		b.fur = 0.0
	# 꼬리깃(검정, 밑은 붉은 깃)
	b.fur = 0.3
	DesertModelKit.feather_row(b, Vector3(-0.06, 0.0, 0.24), Vector3(0.06, 0.0, 0.24), 5, Vector3(0, -0.15, 1.0), 0.3, 0.05, &"root",
		black, black, rng)
	b.ellipsoid(Vector3(0, -0.08, 0.2), Vector3(0.06, 0.04, 0.06), &"root", K.FUR, Color(0.85, 0.1, 0.1), Color(0.85, 0.1, 0.1), 10)
	b.fur = 0.0
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.02, -0.04)))
	b.socket(&"beak", &"head", Transform3D(Basis(), Vector3(0, 0.12, -0.52)))
	return b


# --- 꿀꺽 파리지옥: 땅에 펼친 넓은 잎 다섯 장(바깥은 초록, 안은 붉다), 가운데 짧은 줄기 위의 큰 덫(조개처럼 여닫는 두 잎,
# 가장자리의 긴 가시 이빨, 안쪽의 붉은 속살) ---

static func gulp_trap() -> RigBuilder:
	var b := RigBuilder.new()
	var green := Color(0.3, 0.5, 0.14)
	var red := Color(0.75, 0.12, 0.1)
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"body", &"root", Vector3(0, 0.35, 0))
	b.bone(&"head", &"body", Vector3(0, 0.6, 0))
	b.bone(&"jaw_l", &"head", Vector3(-0.05, 0.62, 0.2))
	b.bone(&"jaw_r", &"head", Vector3(0.05, 0.62, 0.2))
	for i in 5:
		var a := TAU * float(i) / 5.0
		b.bone(StringName("petal%d" % i), &"root", Vector3(sin(a) * 0.25, 0.08, cos(a) * 0.25))
	# 바닥에 펼친 잎(초록, 가운데 붉은 줄)
	for i in 5:
		var a := TAU * float(i) / 5.0
		var out := Vector3(sin(a), 0.0, cos(a))
		var c := out * 0.75 + Vector3.UP * 0.1
		var basis := Basis.looking_at(-out, Vector3.UP) * Basis(Vector3.RIGHT, -0.15)
		b.ellipsoid(c, Vector3(0.28, 0.035, 0.6), StringName("petal%d" % i), K.SKIN_THIN, green, red.darkened(0.3), 12, basis)
	# 줄기
	var stalk: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.0, 0), 0.16, 0.16, &"root"),
		RigBuilder.pt(Vector3(0, 0.3, 0), 0.12, 0.12, &"body"),
		RigBuilder.pt(Vector3(0, 0.55, 0.05), 0.1, 0.1, &"head"),
	]
	b.loft(stalk, K.SKIN, green.darkened(0.1), green.darkened(0.25), 12, 3)
	# 덫: 위로 벌어진 두 잎(경첩은 뒤쪽 아래). 바깥 초록, 안 붉은 속살, 가장자리의 가시 이빨.
	for s: float in [-1.0, 1.0]:
		var bn := StringName("jaw_l" if s < 0.0 else "jaw_r")
		var basis := Basis(Vector3.FORWARD, s * 0.35)
		var inside := func(_v: Vector3, n: Vector3, c: Color) -> Color:
			return Color(red.lerp(Color(1.0, 0.4, 0.3), 0.2) if n.x * s < -0.1 else green, c.a)
		b.ellipsoid(Vector3(s * 0.32, 0.78, -0.05), Vector3(0.36, 0.08, 0.5), bn, K.SKIN_THIN, green, red, 18, basis, inside)
		for k in 9:
			var t := float(k) / 8.0
			var root := Vector3(s * 0.16, 0.92, lerpf(-0.48, 0.38, t))
			b.cone(root, root + Vector3(s * -0.04, 0.3 - absf(t - 0.5) * 0.18, 0.0), 0.016, bn, K.HORN, Color(0.85, 0.8, 0.5))
	b.ellipsoid(Vector3(0, 0.72, -0.05), Vector3(0.18, 0.08, 0.3), &"head", K.WET_SKIN, red, red.darkened(0.3), 12)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.25, 0)))
	b.socket(&"maw", &"head", Transform3D(Basis(), Vector3(0, 0.28, -0.05)))
	return b


# --- 뿔장수 철갑충: 반들거리는 검푸른 딱지날개, 앞가슴 방패, 머리에서 위로 휘어 오른 큰 뿔과 앞가슴의 작은 뿔,
# 가시 돋은 다리 여섯. 딱지날개를 펴면 얇은 속날개가 드러난다 ---

static func rhino_beetle() -> RigBuilder:
	var b := RigBuilder.new()
	var shell := Color(0.07, 0.1, 0.16)
	var under := Color(0.16, 0.12, 0.08)
	var horn := Color(0.12, 0.09, 0.07)
	b.bone(&"root", &"", Vector3(0, 0.55, 0))
	b.bone(&"neck", &"root", Vector3(0, 0.58, -0.45))
	b.bone(&"head", &"neck", Vector3(0, 0.55, -0.72))
	b.bone(&"jaw", &"head", Vector3(0, 0.42, -0.86))
	b.bone(&"abdomen", &"root", Vector3(0, 0.6, 0.3))
	b.bone(&"wing_l", &"abdomen", Vector3(-0.08, 0.92, -0.1))
	b.bone(&"wing_r", &"abdomen", Vector3(0.08, 0.92, -0.1))
	# 배(아래)와 딱지날개(위, 두 쪽)
	var belly: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.5, -0.3), 0.38, 0.22, &"root"),
		RigBuilder.pt(Vector3(0, 0.55, 0.1), 0.46, 0.28, &"abdomen"),
		RigBuilder.pt(Vector3(0, 0.55, 0.55), 0.4, 0.26, &"abdomen"),
		RigBuilder.pt(Vector3(0, 0.52, 0.85), 0.2, 0.15, &"abdomen"),
	]
	b.loft(belly, K.CHITIN, under, under.darkened(0.3), 18, 3)
	for s: float in [-1.0, 1.0]:
		var bn := StringName("wing_l" if s < 0.0 else "wing_r")
		var elytron := func(v: Vector3, _n: Vector3, c: Color) -> Color:
			var gloss := smoothstep(0.85, 1.05, v.y) * 0.25
			return Color(c.lightened(gloss), c.a)
		b.ellipsoid(Vector3(s * 0.24, 0.8, 0.3), Vector3(0.26, 0.22, 0.62), bn, K.CHITIN, shell, shell.darkened(0.3), 16,
			Basis.IDENTITY, elytron)
		# 속날개(접힌 얇은 막: 딱지날개 밑에 숨어 있다가 펴면 보인다)
		b.flap(Vector3(s * 0.2, 0.74, 0.55), Vector2(0.18, 0.4), 0.008, bn, K.SKIN_THIN, Color(0.55, 0.45, 0.3), Basis.IDENTITY)
	# 앞가슴 방패와 작은 뿔
	b.ellipsoid(Vector3(0, 0.72, -0.4), Vector3(0.36, 0.24, 0.26), &"neck", K.CHITIN, shell, shell.darkened(0.3), 16)
	b.cone(Vector3(0, 0.9, -0.42), Vector3(0, 1.08, -0.62), 0.08, &"neck", K.CHITIN, horn, Vector3(0, 0.03, -0.02), 8,
		Color(0.03, 0.03, 0.03))
	# 머리와 큰 뿔(앞으로 뻗다 위로 휜다, 끝이 갈라진다)
	b.ellipsoid(Vector3(0, 0.55, -0.7), Vector3(0.2, 0.15, 0.18), &"head", K.CHITIN, shell, shell.darkened(0.2), 14)
	b.cone(Vector3(0, 0.55, -0.78), Vector3(0, 1.05, -1.25), 0.11, &"head", K.CHITIN, horn, Vector3(0, -0.12, -0.1), 10,
		Color(0.05, 0.04, 0.04))
	for s: float in [-1.0, 1.0]:
		b.cone(Vector3(s * 0.015, 1.0, -1.2), Vector3(s * 0.09, 1.12, -1.28), 0.03, &"head", K.CHITIN, horn)
		b.eye(Vector3(s * 0.15, 0.6, -0.78), 0.035, &"head", Vector3(s, 0.0, -0.5), Color(0.15, 0.1, 0.05))
		b.cone(Vector3(s * 0.1, 0.45, -0.85), Vector3(s * 0.03, 0.4, -0.96), 0.03, &"jaw", K.CHITIN, horn)
	# 다리 여섯(가시 돋은 마디)
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var row := i / 2
		var z := lerpf(-0.35, 0.45, float(row) / 2.0)
		var up := StringName("leg%d_upper" % i)
		var lo := StringName("leg%d_lower" % i)
		var hip := Vector3(side * 0.3, 0.5, z)
		var knee := Vector3(side * 0.62, 0.62, z + (row - 1) * 0.12)
		var foot := Vector3(side * 0.82, 0.0, z + (row - 1) * 0.28)
		b.bone(up, &"root", hip)
		b.bone(lo, up, knee)
		DesertModelKit.segment(b, hip, knee, 0.06, 0.05, up, K.CHITIN, shell, under, 8, Vector3.UP)
		DesertModelKit.segment(b, knee, foot, 0.045, 0.025, lo, K.CHITIN, shell, under, 8, Vector3.UP)
		for k in 2:
			var sp := knee.lerp(foot, 0.3 + k * 0.3)
			b.cone(sp, sp + Vector3(side * 0.06, 0.02, -0.05), 0.012, lo, K.CHITIN, horn)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.05, -0.05)))
	return b


# --- 이끼섬 거북: 이끼와 풀이 자란 높은 등딱지(굵은 판 무늬), 주름진 목과 부리 머리, 코끼리 같은 굵은 다리 ---

static func moss_tortoise() -> RigBuilder:
	var b := RigBuilder.new()
	var shell := Color(0.32, 0.27, 0.18)
	var moss := Color(0.2, 0.36, 0.1)
	var skin := Color(0.42, 0.4, 0.32)
	var skin_under := Color(0.62, 0.56, 0.42)
	b.bone(&"root", &"", Vector3(0, 1.0, 0))
	b.bone(&"pelvis", &"root", Vector3(0, 0.95, 0.9))
	b.bone(&"spine", &"root", Vector3(0, 1.0, 0.2))
	b.bone(&"chest", &"spine", Vector3(0, 1.0, -0.7))
	b.bone(&"neck", &"chest", Vector3(0, 1.05, -1.4))
	b.bone(&"head", &"neck", Vector3(0, 1.3, -2.05))
	b.bone(&"jaw", &"head", Vector3(0, 1.2, -2.25))
	b.bone(&"tail1", &"pelvis", Vector3(0, 0.8, 1.6))
	b.bone(&"tail2", &"tail1", Vector3(0, 0.7, 1.85))
	b.bone(&"tail3", &"tail2", Vector3(0, 0.6, 2.05))
	for s: float in [-1.0, 1.0]:
		var sn := "l" if s < 0.0 else "r"
		b.bone(StringName("fl_upper_" + sn), &"chest", Vector3(s * 0.95, 0.9, -0.85))
		b.bone(StringName("fl_lower_" + sn), StringName("fl_upper_" + sn), Vector3(s * 1.15, 0.45, -0.95))
		b.bone(StringName("fl_foot_" + sn), StringName("fl_lower_" + sn), Vector3(s * 1.15, 0.1, -1.0))
		b.bone(StringName("hl_upper_" + sn), &"pelvis", Vector3(s * 0.95, 0.9, 0.95))
		b.bone(StringName("hl_lower_" + sn), StringName("hl_upper_" + sn), Vector3(s * 1.1, 0.45, 1.05))
		b.bone(StringName("hl_foot_" + sn), StringName("hl_lower_" + sn), Vector3(s * 1.1, 0.1, 1.05))
	# 등딱지: 높은 돔. 굵은 판(육각) 이음매와 위쪽의 이끼
	var scutes := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var q := Vector2(v.x * 1.3, v.z * 1.1)
		var cell := Vector2(floorf(q.x + 0.5), floorf(q.y + 0.5 * fposmod(floorf(q.x + 0.5), 2.0)))
		var d := (q - Vector2(cell.x, cell.y - 0.5 * fposmod(cell.x, 2.0) + 0.0)).length()
		var seam := smoothstep(0.42, 0.5, d)
		var col := c.darkened(seam * 0.5)
		var top := smoothstep(0.35, 0.85, n.y) * (0.6 + 0.4 * SpeciesModels.noise3(v * 2.0))
		return Color(col.lerp(moss, clampf(top, 0.0, 1.0)), c.a)
	var dome: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.05, -1.35), 0.7, 0.35, &"chest"),
		RigBuilder.pt(Vector3(0, 1.4, -0.9), 1.25, 0.95, &"chest"),
		RigBuilder.pt(Vector3(0, 1.55, 0.1), 1.45, 1.15, &"spine"),
		RigBuilder.pt(Vector3(0, 1.45, 1.0), 1.3, 0.95, &"pelvis"),
		RigBuilder.pt(Vector3(0, 1.1, 1.55), 0.8, 0.45, &"pelvis"),
	]
	b.loft(dome, K.PLATED, shell, shell.darkened(0.35), 26, 4, Vector3.UP, true, true, scutes)
	# 배딱지(아래의 평평한 판)
	b.ellipsoid(Vector3(0, 0.62, 0.1), Vector3(1.15, 0.18, 1.35), &"spine", K.PLATED, skin_under, skin_under.darkened(0.3), 18)
	# 목과 머리(주름진 피부, 갈고리 부리)
	var neck: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.0, -1.2), 0.34, 0.32, &"chest"),
		RigBuilder.pt(Vector3(0, 1.1, -1.6), 0.26, 0.25, &"neck"),
		RigBuilder.pt(Vector3(0, 1.25, -1.95), 0.22, 0.22, &"head"),
	]
	b.loft(neck, K.SKIN, skin, skin_under, 16, 3, Vector3.UP, true, true,
		func(v: Vector3, _n: Vector3, c: Color) -> Color: return Color(c.darkened(0.25 * maxf(sin(v.z * 40.0), 0.0)), c.a))
	b.ellipsoid(Vector3(0, 1.32, -2.12), Vector3(0.24, 0.22, 0.3), &"head", K.SKIN, skin, skin_under, 16)
	b.cone(Vector3(0, 1.28, -2.36), Vector3(0, 1.16, -2.5), 0.1, &"jaw", K.HORN, Color(0.25, 0.22, 0.16), Vector3(0, 0.02, -0.01))
	for s: float in [-1.0, 1.0]:
		b.eye(Vector3(s * 0.17, 1.4, -2.22), 0.045, &"head", Vector3(s, 0.1, -0.6), Color(0.6, 0.4, 0.1))
	# 다리(코끼리처럼 굵다)와 발톱
	for s: float in [-1.0, 1.0]:
		var sn := "l" if s < 0.0 else "r"
		for pre: String in ["fl_", "hl_"]:
			var u := StringName(pre + "upper_" + sn)
			var l := StringName(pre + "lower_" + sn)
			var f := StringName(pre + "foot_" + sn)
			DesertModelKit.segment(b, b.bone_pos(u), b.bone_pos(l), 0.3, 0.26, u, K.SKIN, skin, skin_under, 12, Vector3.FORWARD)
			DesertModelKit.segment(b, b.bone_pos(l), b.bone_pos(f), 0.26, 0.28, l, K.SKIN, skin, skin_under, 12, Vector3.FORWARD)
			for k in 3:
				var tp := b.bone_pos(f) + Vector3((k - 1) * 0.12, -0.05, -0.22)
				b.cone(tp, tp + Vector3(0, -0.05, -0.08), 0.04, f, K.HORN, Color(0.2, 0.18, 0.14))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.05, -0.1)))
	b.socket(&"shell", &"spine", Transform3D(Basis(), Vector3(0, 1.62, 0.1)))
	return b


# --- 보스 「동물의 왕-국」: 사자 몸(늑대형 몸을 크게, 금갈색)과 짙은 갈기, 철갑충의 큰 뿔, 표범 무늬 앞발,
# 오른 어깨에서 솟은 왕부리새의 머리, 등의 큰 날개 둘(검은 깃에 귤빛 끝), 엉덩이를 덮은 이끼 낀 거북 등딱지,
# 끝에 머리가 달린 초록 뱀 꼬리, 가슴의 개구리 울음주머니 같은 「왕국의 심장」(약점) ---

## look(분신 등): scale, tawny(등), cream(배), legs, mane(갈기 색), eye. 비우면 본체.
static func beast_kingdom(look: Dictionary = {}) -> RigBuilder:
	var s: float = float(look.get("scale", 2.9))
	var tawny: Color = look.get("tawny", Color(0.72, 0.52, 0.28))
	var cream: Color = look.get("cream", Color(0.88, 0.76, 0.54))
	var legs_col: Color = look.get("legs", Color(0.78, 0.6, 0.32))
	var eye_col: Color = look.get("eye", Color(1.0, 0.75, 0.15))
	var b := SpeciesModels.wolf({"scale": s, "top": tawny, "bottom": cream, "saddle": tawny.darkened(0.15),
		"legs": legs_col, "mane": 1.8, "eye": eye_col})
	# 표범 무늬 앞발과 옆구리
	var chest_p := b.bone_pos(&"chest")
	repaint(b, [K.FUR, K.FUR_THIN], func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var legs := smoothstep(chest_p.y * 0.9, chest_p.y * 0.5, v.y) * smoothstep(0.2 * s, -0.4 * s, v.z)
		var ring := clampf(rosette(v, 2.6), 0.0, 1.0)
		return Color(c.lerp(Color(0.12, 0.08, 0.05), ring * legs * 0.9), c.a))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9090
	var head := b.bone_pos(&"head")
	var chest := b.bone_pos(&"chest")
	var pelvis := b.bone_pos(&"pelvis")
	# 짙은 사자 갈기
	b.fur = 1.0
	b.fur_length = 0.06 * s
	var mane_col: Color = look.get("mane", Color(0.42, 0.24, 0.1))
	for k in 4:
		var c := head.lerp(chest, 0.1 + k * 0.2) + Vector3(0, 0.0, 0.02) * s
		b.ellipsoid(c, Vector3(0.17 + k * 0.015, 0.17 + k * 0.01, 0.12) * s, &"neck" if k < 2 else &"chest", K.FUR, mane_col,
			mane_col.darkened(0.3), 18)
	b.fur = 0.0
	# 철갑충의 큰 뿔(이마에서 위로 휘어 오른다)
	var horn_col := Color(0.08, 0.1, 0.15)
	b.cone(head + Vector3(0, 0.07, -0.12) * s, head + Vector3(0, 0.42, -0.3) * s, 0.06 * s, &"head", K.CHITIN, horn_col,
		Vector3(0, -0.05, -0.06) * s, 10, Color(0.02, 0.02, 0.03))
	# 왕부리새의 머리: 오른 어깨에서 솟은 목 끝에(검은 깃, 귤빛 큰 부리)
	var bird_base := chest + Vector3(0.12, 0.12, 0.05) * s
	var bird_head := bird_base + Vector3(0.18, 0.28, -0.12) * s
	b.bone(&"bird_neck", &"chest", bird_base)
	b.bone(&"bird_head", &"bird_neck", bird_head)
	var bneck: Array[RigBuilder.P] = [
		RigBuilder.pt(bird_base, 0.07 * s, 0.07 * s, &"bird_neck"),
		RigBuilder.pt(bird_base.lerp(bird_head, 0.5) + Vector3(0.02, 0.02, 0) * s, 0.055 * s, 0.055 * s, &"bird_neck"),
		RigBuilder.pt(bird_head, 0.05 * s, 0.05 * s, &"bird_head"),
	]
	b.fur = 0.4
	b.loft(bneck, K.FUR, Color(0.06, 0.06, 0.07), Color(0.9, 0.88, 0.75), 12, 3)
	b.fur = 0.0
	b.ellipsoid(bird_head, Vector3(0.06, 0.065, 0.07) * s, &"bird_head", K.FUR, Color(0.06, 0.06, 0.07), Color(0.06, 0.06, 0.07), 12)
	var orange := Color(1.0, 0.55, 0.1)
	b.cone(bird_head + Vector3(0, 0.0, -0.05) * s, bird_head + Vector3(0, -0.06, -0.34) * s, 0.04 * s, &"bird_head", K.HORN, orange,
		Vector3(0, 0.03, 0) * s, 10, Color(0.85, 0.12, 0.08))
	b.eye(bird_head + Vector3(0.04, 0.02, -0.03) * s, 0.012 * s, &"bird_head", Vector3(1.0, 0.1, -0.5), Color(0.2, 0.5, 0.95))
	# 큰 날개 둘(등에 접혀 있다가 돌풍 때 편다)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var wb := StringName("wing_" + sn)
		var root := chest + Vector3(side * 0.12, 0.18, 0.1) * s
		b.bone(wb, &"chest", root)
		b.fur = 0.3
		b.flap(root + Vector3(side * 0.1, 0.05, 0.25) * s, Vector2(0.12, 0.3) * s, 0.02 * s, wb, K.FUR_THIN, Color(0.08, 0.08, 0.09),
			Basis(Vector3.FORWARD, side * 0.5))
		DesertModelKit.feather_row(b, root + Vector3(side * 0.05, 0.06, 0.0) * s, root + Vector3(side * 0.22, 0.2, 0.3) * s, 8,
			Vector3(side * 0.35, 0.2, 1.0), 0.42 * s, 0.06 * s, wb, Color(0.08, 0.08, 0.09), orange, rng, side * 0.3)
		b.fur = 0.0
		b.socket(wb, wb, Transform3D(Basis(), Vector3(side * 0.12, 0.1, 0.25) * s))
	# 엉덩이를 덮은 이끼 낀 거북 등딱지
	var shell_c := pelvis.lerp(b.bone_pos(&"spine"), 0.35) + Vector3(0, 0.12, 0) * s
	b.ellipsoid(shell_c, Vector3(0.2, 0.12, 0.32) * s, &"pelvis", K.PLATED, Color(0.3, 0.26, 0.17), Color(0.2, 0.17, 0.1), 20,
		Basis.IDENTITY, func(v: Vector3, n: Vector3, c: Color) -> Color:
			var seam := smoothstep(0.86, 0.98, absf(sin(v.x * 9.0 / s)) * absf(sin(v.z * 7.0 / s)))
			return Color(c.darkened(seam * 0.5).lerp(Color(0.2, 0.36, 0.1), smoothstep(0.55, 0.95, n.y) * 0.7), c.a))
	b.socket(&"shell", &"pelvis", Transform3D(Basis(), shell_c - pelvis))
	# 뱀 꼬리: 꼬리 끝에서 이어져 길게 뻗고, 끝에 초록 뱀 머리
	var t3 := b.bone_pos(&"tail3")
	var t4 := t3 + Vector3(0, 0.02, 0.25) * s
	var t5 := t4 + Vector3(0.05, 0.12, 0.22) * s
	var th := t5 + Vector3(0.0, 0.16, 0.05) * s
	b.bone(&"tail4", &"tail3", t4)
	b.bone(&"tail5", &"tail4", t5)
	b.bone(&"tail_head", &"tail5", th)
	var green := Color(0.24, 0.45, 0.13)
	var snake: Array[RigBuilder.P] = [
		RigBuilder.pt(b.bone_pos(&"tail2"), 0.045 * s, 0.045 * s, &"tail2"),
		RigBuilder.pt(t3, 0.04 * s, 0.04 * s, &"tail3"),
		RigBuilder.pt(t4, 0.038 * s, 0.038 * s, &"tail4"),
		RigBuilder.pt(t5, 0.036 * s, 0.036 * s, &"tail5"),
		RigBuilder.pt(th, 0.042 * s, 0.035 * s, &"tail_head"),
	]
	b.loft(snake, K.SCALE, green, Color(0.68, 0.7, 0.3), 12, 3, Vector3.UP, true, true,
		func(v: Vector3, _n: Vector3, c: Color) -> Color:
			return Color(c.lerp(Color(0.1, 0.2, 0.06), smoothstep(0.3, 0.6, absf(fposmod(v.z * 4.0, 1.0) - 0.5) * 2.0) * 0.6), c.a))
	b.ellipsoid(th + Vector3(0, 0.02, -0.04) * s, Vector3(0.05, 0.035, 0.07) * s, &"tail_head", K.SCALE, green, green.darkened(0.2), 12)
	for side: float in [-1.0, 1.0]:
		b.eye(th + Vector3(side * 0.035, 0.03, -0.07) * s, 0.01 * s, &"tail_head", Vector3(side, 0.2, -0.5), Color(0.95, 0.85, 0.15))
	b.cone(th + Vector3(0, 0.0, -0.1) * s, th + Vector3(0, -0.01, -0.16) * s, 0.006 * s, &"tail_head", K.SKIN, Color(0.75, 0.15, 0.2))
	b.socket(&"tail_head", &"tail_head", Transform3D.IDENTITY)
	# 가슴의 「왕국의 심장」: 개구리 울음주머니처럼 부푼 청록 주머니(평소에는 갈기에 반쯤 가려진다)
	var heart := chest + Vector3(0, -0.12, -0.16) * s
	b.ellipsoid(heart, Vector3(0.07, 0.07, 0.05) * s, &"chest", K.WET_SKIN, Color(0.15, 0.7, 0.65), Color(0.05, 0.35, 0.4), 14)
	b.socket(&"heart", &"chest", Transform3D(Basis(), heart - chest))
	return b


# --- 정글 고블린의 차림: 얼굴을 다 가리는 긴 코의 나무 가면(흰·붉은 칠), 머리 뒤로 부채처럼 펼친 큰 잎 장식,
# 어깨의 잎 망토와 잎 치마, 허리 뒤에 찬 독 박(약점), 손목·발목의 덩굴 띠. 바람총은 JungleGoblin이 손에 쥐여 준다.
# 몸(SpeciesModels.goblin)을 다 만든 뒤에 부른다. 차림에는 몸의 무늬(얼룩·흙·칠)를 입히지 않는다. ---

static func jungle_goblin_gear(b: RigBuilder, s: float) -> void:
	b.pattern = Callable()
	var P := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) * s
	var wood := Color(0.46, 0.3, 0.16)
	var paint_w := Color(0.9, 0.86, 0.74)
	var paint_r := Color(0.72, 0.16, 0.1)
	var leaf := Color(0.2, 0.42, 0.12)
	var leaf_dark := Color(0.12, 0.27, 0.08)
	var vine := Color(0.24, 0.34, 0.12)
	# 나무 가면: 세로로 긴 타원 판. 흰 눈 테두리와 검은 눈구멍, 이마에서 턱까지 붉은 줄 셋, 이빨 무늬 입
	var mc: Vector3 = P.call(0, 1.17, -0.39)
	b.ellipsoid(mc, Vector3(0.13, 0.19, 0.032) * s, &"head", K.WOOD, wood, wood.darkened(0.25), 18, Basis.IDENTITY,
		func(v: Vector3, n: Vector3, c: Color) -> Color:
			var d := (v - mc) / s
			var col := c
			if n.z < -0.2:
				for sx: float in [-1.0, 1.0]:
					var e := Vector2(d.x - sx * 0.052, d.y - 0.035).length()
					col = col.lerp(paint_w, smoothstep(0.05, 0.04, e))
					col = col.lerp(Color(0.03, 0.02, 0.02), smoothstep(0.026, 0.02, e))
				var stripe := smoothstep(0.012, 0.006, absf(fposmod(d.x + 0.035, 0.07) - 0.035)) * smoothstep(0.17, 0.12, absf(d.y))
				col = col.lerp(paint_r, stripe * smoothstep(0.03, 0.06, absf(d.y - 0.035)) * 0.9)
				var mouth := smoothstep(0.03, 0.02, absf(d.y + 0.1)) * smoothstep(0.08, 0.07, absf(d.x))
				var tooth := 1.0 if fposmod(d.x * 60.0, 1.0) > 0.5 else 0.0
				col = col.lerp(paint_w.lerp(Color(0.05, 0.03, 0.02), tooth), mouth)
			return Color(col, c.a))
	b.socket(&"mask", &"head", Transform3D(Basis(), mc - b.bone_pos(&"head")))
	# 가면의 긴 코(깎아 낸 매부리)와 이마의 작은 뿔 둘
	b.cone(P.call(0, 1.19, -0.41), P.call(0, 1.1, -0.56), 0.035 * s, &"head", K.WOOD, wood, Vector3(0, 0.03, 0) * s, 8,
		paint_r)
	for sx: float in [-1.0, 1.0]:
		b.cone(P.call(sx * 0.07, 1.33, -0.38), P.call(sx * 0.12, 1.45, -0.36), 0.022 * s, &"head", K.WOOD, wood.darkened(0.15),
			Vector3.ZERO, 6, paint_w)
	# 머리 뒤로 부채처럼 펼친 큰 잎 일곱(실루엣: 둥근 볏)
	var fan_base: Vector3 = P.call(0, 1.24, -0.12)
	for i in 7:
		var a := lerpf(-1.25, 1.25, float(i) / 6.0)
		var dir := Vector3(sin(a) * 0.85, cos(a), 0.35).normalized()
		var length := (0.34 if i % 2 == 0 else 0.27) * s
		var basis := Basis.looking_at(dir, Vector3.BACK)
		var col := leaf if i % 2 == 0 else leaf_dark
		b.ellipsoid(fan_base + dir * length * 0.55, Vector3(0.055 * s, 0.008 * s, length * 0.55), &"head", K.SKIN_THIN, col,
			col.darkened(0.2), 10, basis)
	# 어깨의 잎 망토: 양 어깨에서 등으로 늘어진 큰 잎
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			var base: Vector3 = P.call(sx * (0.08 + 0.05 * k), 1.0, -0.02 + 0.05 * k)
			var dir := Vector3(sx * 0.35, -1.0, 0.35 + 0.1 * k).normalized()
			var basis := Basis.looking_at(dir, Vector3(sx, 0.0, 0.6).normalized())
			b.ellipsoid(base + dir * 0.13 * s, Vector3(0.06 * s, 0.008 * s, 0.15 * s), &"chest", K.SKIN_THIN,
				leaf if k != 1 else leaf_dark, leaf_dark, 10, basis)
	# 잎 치마: 허리 둘레로 늘어진 잎 열
	for i in 10:
		var a := TAU * float(i) / 10.0
		var out := Vector3(sin(a), 0.0, cos(a))
		var base: Vector3 = P.call(0, 0.6, 0) + out * 0.15 * s
		var dir := (Vector3.DOWN + out * 0.3).normalized()
		var basis := Basis.looking_at(dir, out)
		b.ellipsoid(base + dir * 0.1 * s, Vector3(0.05 * s, 0.007 * s, 0.12 * s), &"root", K.SKIN_THIN,
			leaf if i % 2 == 0 else leaf_dark, leaf_dark, 10, basis)
	# 허리 뒤의 독 박(누런 박 + 목 + 나무 마개, 초록 독이 배어 나온 자국): 약점
	var gourd: Vector3 = P.call(0.09, 0.6, 0.23)
	b.ellipsoid(gourd, Vector3(0.075, 0.095, 0.075) * s, &"root", K.WOOD, Color(0.74, 0.58, 0.26), Color(0.5, 0.38, 0.16), 14,
		Basis.IDENTITY, func(v: Vector3, _n: Vector3, c: Color) -> Color:
			var drip := smoothstep(0.6, 0.85, SpeciesModels.noise3(v * 30.0)) * smoothstep(gourd.y + 0.02 * s, gourd.y + 0.09 * s, v.y)
			return Color(c.lerp(Color(0.3, 0.7, 0.15), drip * 0.7), c.a))
	b.ellipsoid(gourd + Vector3(0, 0.11, 0) * s, Vector3(0.028, 0.035, 0.028) * s, &"root", K.WOOD, Color(0.68, 0.52, 0.22))
	b.ellipsoid(gourd + Vector3(0, 0.15, 0) * s, Vector3(0.02, 0.014, 0.02) * s, &"root", K.WOOD, wood.darkened(0.3))
	b.socket(&"gourd", &"root", Transform3D(Basis(), gourd - b.bone_pos(&"root")))
	# 손목·발목의 덩굴 띠
	for sn: String in ["l", "r"]:
		for bone: StringName in [StringName("hand_" + sn), StringName("foot_" + sn)]:
			var bp := b.bone_pos(bone)
			var band: Array[RigBuilder.P] = [
				RigBuilder.pt(bp + Vector3(0, 0.035, 0) * s, 0.032 * s, 0.03 * s, bone),
				RigBuilder.pt(bp + Vector3(0, 0.01, 0) * s, 0.032 * s, 0.03 * s, bone),
			]
			b.loft(band, K.SKIN_THIN, vine, vine.darkened(0.2), 10, 2, Vector3.UP, false, false)
