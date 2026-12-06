class_name SediaModels
extends RefCounted
## 2지역 세디아의 새 종 모델(보물상자 미믹, 모래 도마뱀, 모래 풍뎅이, 석상 수호자).
## 사막 고블린은 SpeciesModels.goblin, 사막 여우는 SpeciesModels.wolf, 미라 사제는 DesertModels.bandage_mummy를
## 매개변수로 고쳐 쓴다. 좌표: 앞 = -Z, 위 = +Y, 원점 = 몸 아래 땅(m).

const K := CreatureMaterials.Kind


# --- 보물상자 미믹: 나무 상자 안의 입(잇몸·이빨 두 줄·긴 혀·뚜껑 안쪽의 노란 눈) ---
## 상자의 나무판·쇠띠·자물쇠는 ChestMimic이 뼈(body, lid)에 붙인다(구조물 재질). 여기는 살아 있는 부분만 만든다.

const CHEST_SIZE := Vector3(1.1, 0.62, 0.72)
const CHEST_HINGE := Vector3(0, 0.64, 0.34)


static func chest_mimic() -> RigBuilder:
	var b := RigBuilder.new()
	var gum := Color(0.42, 0.08, 0.08)
	var flesh := Color(0.62, 0.16, 0.16)
	var tooth := Color(0.92, 0.88, 0.74)
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"body", &"root", Vector3(0, 0.32, 0))
	b.bone(&"lid", &"body", CHEST_HINGE)
	b.bone(&"tongue1", &"body", Vector3(0, 0.5, 0.05))
	b.bone(&"tongue2", &"tongue1", Vector3(0, 0.53, -0.3))
	b.bone(&"tongue3", &"tongue2", Vector3(0, 0.5, -0.62))
	var hx := CHEST_SIZE.x * 0.5 - 0.07
	var hz := CHEST_SIZE.z * 0.5 - 0.07
	# 상자 안을 채운 붉은 입속(잇몸)
	b.ellipsoid(Vector3(0, 0.5, 0), Vector3(hx, 0.13, hz), &"body", K.WET_SKIN, flesh, gum, 16)
	# 아랫니: 상자 가장자리를 따라 위로
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	for i in 11:
		var x := lerpf(-hx, hx, float(i) / 10.0)
		var h := rng.randf_range(0.07, 0.12)
		b.cone(Vector3(x, 0.6, -hz), Vector3(x, 0.6 + h, -hz - 0.01), 0.022, &"body", K.TEETH, tooth, Vector3.ZERO, 6)
		b.cone(Vector3(x * 0.95, 0.6, hz), Vector3(x * 0.95, 0.6 + h * 0.7, hz), 0.018, &"body", K.TEETH, tooth, Vector3.ZERO, 6)
	for i in 6:
		var z := lerpf(-hz, hz, float(i) / 5.0)
		for s: float in [-1.0, 1.0]:
			b.cone(Vector3(s * hx, 0.6, z), Vector3(s * hx, 0.6 + rng.randf_range(0.06, 0.1), z), 0.02, &"body", K.TEETH, tooth,
				Vector3.ZERO, 6)
	# 윗니: 뚜껑 앞쪽 가장자리를 따라 아래로(뚜껑과 함께 움직인다)
	for i in 11:
		var x := lerpf(-hx, hx, float(i) / 10.0)
		var h := rng.randf_range(0.08, 0.14)
		b.cone(Vector3(x, 0.66, -hz), Vector3(x, 0.66 - h, -hz - 0.01), 0.024, &"lid", K.TEETH, tooth, Vector3.ZERO, 6)
	for i in 5:
		var z := lerpf(-hz, hz * 0.6, float(i) / 4.0)
		for s: float in [-1.0, 1.0]:
			b.cone(Vector3(s * hx, 0.66, z), Vector3(s * hx, 0.66 - rng.randf_range(0.06, 0.11), z), 0.02, &"lid", K.TEETH,
				tooth, Vector3.ZERO, 6)
	# 뚜껑 안쪽 잇몸과 노란 눈 둘(닫혀 있으면 상자 안에 가려진다)
	b.ellipsoid(Vector3(0, 0.7, 0.0), Vector3(hx * 0.95, 0.05, hz * 0.95), &"lid", K.WET_SKIN, gum, gum.darkened(0.2), 14)
	for s: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(s * 0.22, 0.68, -hz + 0.12), Vector3(0.07, 0.05, 0.05), &"lid", K.GLOW, Color(1.0, 0.85, 0.2))
		b.ellipsoid(Vector3(s * 0.22, 0.66, -hz + 0.07), Vector3(0.02, 0.035, 0.012), &"lid", K.EYE, Color(0.05, 0.02, 0.0))
	# 혀: 길고 끝이 둘로 갈라졌다(약점).
	var tongue: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.5, 0.15), 0.12, 0.05, &"tongue1"),
		RigBuilder.pt(Vector3(0, 0.53, -0.12), 0.11, 0.045, &"tongue1"),
		RigBuilder.pt(Vector3(0, 0.53, -0.4), 0.09, 0.04, &"tongue2"),
		RigBuilder.pt(Vector3(0, 0.5, -0.62), 0.07, 0.035, &"tongue3"),
		RigBuilder.pt(Vector3(0, 0.48, -0.78), 0.04, 0.025, &"tongue3"),
	]
	b.loft(tongue, K.WET_SKIN, Color(0.85, 0.3, 0.36), Color(0.6, 0.15, 0.2), 12, 3, Vector3.UP)
	for s: float in [-1.0, 1.0]:
		b.cone(Vector3(s * 0.02, 0.48, -0.76), Vector3(s * 0.08, 0.47, -0.92), 0.025, &"tongue3", K.WET_SKIN, Color(0.8, 0.25, 0.3))
	b.socket(&"tongue", &"tongue2", Transform3D(Basis(), Vector3(0, 0.0, -0.06)))
	b.socket(&"lid", &"lid", Transform3D(Basis(), Vector3(0, 0.1, -0.36)))
	b.socket(&"mouth", &"body", Transform3D(Basis(), Vector3(0, 0.3, -0.3)))
	return b


# --- 모래 도마뱀: 납작하고 긴 몸, 옆으로 벌린 네 다리, 긴 꼬리, 목에 접힌 목도리(펼치면 약점) ---

static func sand_lizard() -> RigBuilder:
	var b := RigBuilder.new()
	var top := Color(0.72, 0.58, 0.38)
	var bottom := Color(0.9, 0.82, 0.64)
	var band := Color(0.48, 0.34, 0.2)
	var mot := SpeciesModels.mottle(0.12, 9.0)
	b.pattern = func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col: Color = mot.call(v, n, c)
		# 등의 가로 띠 무늬
		var stripe := smoothstep(0.55, 0.85, sin(v.z * 11.0)) * smoothstep(0.2, 0.7, n.y)
		return Color(col.lerp(band, stripe * 0.55), c.a)
	b.bone(&"root", &"", Vector3(0, 0.28, 0))
	b.bone(&"abdomen", &"root", Vector3(0, 0.27, 0.28))
	b.bone(&"neck", &"root", Vector3(0, 0.3, -0.42))
	b.bone(&"head", &"neck", Vector3(0, 0.34, -0.62))
	b.bone(&"jaw", &"head", Vector3(0, 0.3, -0.66))
	b.bone(&"frill", &"neck", Vector3(0, 0.33, -0.5))
	b.bone(&"tail1", &"abdomen", Vector3(0, 0.24, 0.62))
	b.bone(&"tail2", &"tail1", Vector3(0, 0.2, 1.0))
	b.bone(&"tail3", &"tail2", Vector3(0, 0.16, 1.4))
	var body: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.3, -0.5), 0.09, 0.08, &"neck"),
		RigBuilder.pt(Vector3(0, 0.29, -0.3), 0.16, 0.11, &"root"),
		RigBuilder.pt(Vector3(0, 0.28, 0.0), 0.19, 0.12, &"root"),
		RigBuilder.pt(Vector3(0, 0.27, 0.3), 0.17, 0.11, &"abdomen"),
		RigBuilder.pt(Vector3(0, 0.25, 0.6), 0.1, 0.08, &"tail1"),
		RigBuilder.pt(Vector3(0, 0.21, 0.98), 0.06, 0.05, &"tail2"),
		RigBuilder.pt(Vector3(0, 0.17, 1.38), 0.03, 0.025, &"tail3"),
		RigBuilder.pt(Vector3(0, 0.15, 1.62), 0.008, 0.008, &"tail3"),
	]
	b.loft(body, K.SCALE, top, bottom, 16, 4, Vector3.UP)
	var head: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.33, -0.55), 0.08, 0.06, &"head"),
		RigBuilder.pt(Vector3(0, 0.345, -0.65), 0.085, 0.055, &"head"),
		RigBuilder.pt(Vector3(0, 0.33, -0.76), 0.055, 0.035, &"head"),
		RigBuilder.pt(Vector3(0, 0.32, -0.82), 0.02, 0.015, &"head"),
	]
	b.loft(head, K.SCALE, top, bottom, 14, 3, Vector3.UP)
	b.ellipsoid(Vector3(0, 0.3, -0.7), Vector3(0.06, 0.02, 0.1), &"jaw", K.SCALE, bottom, bottom)
	for s: float in [-1.0, 1.0]:
		b.eye(Vector3(s * 0.06, 0.37, -0.66), 0.018, &"head", Vector3(s, 0.3, -0.5), Color(0.9, 0.65, 0.1))
	# 목도리: 목 둘레의 얇은 막 여섯 장(펼치면 크게 선다)
	for k in 6:
		var a := lerpf(-1.3, 1.3, float(k) / 5.0)
		var dir := Vector3(sin(a), cos(a) * 0.8, 0.05)
		b.flap(Vector3(0, 0.33, -0.5) + dir * 0.12, Vector2(0.09, 0.07), 0.01, &"frill", K.SKIN_THIN,
			Color(0.9, 0.45, 0.2).lerp(Color(0.95, 0.8, 0.3), float(k % 2)), Basis(Vector3.BACK, -a) * Basis(Vector3.RIGHT, PI * 0.5))
	# 다리 넷(옆으로 벌린 다리)
	var legs := [[-0.28, true], [0.22, false]]
	var i := 0
	for spec: Array in legs:
		for s: float in [-1.0, 1.0]:
			var z: float = spec[0]
			var hip := Vector3(s * 0.15, 0.27, z)
			var knee := Vector3(s * 0.36, 0.3, z - 0.04)
			var foot := Vector3(s * 0.46, 0.02, z - (0.12 if bool(spec[1]) else -0.06))
			CrawlerModels._leg(b, i, hip, knee, foot, 0.05, 0.035, K.SCALE, top, bottom, &"root" if z < 0.0 else &"abdomen")
			for c: float in [-1.0, 0.0, 1.0]:
				b.cone(foot, foot + Vector3(s * 0.05 + c * 0.03, -0.01, -0.07), 0.012, StringName("leg%d_lower" % i), K.HORN,
					Color(0.3, 0.25, 0.18), Vector3.ZERO, 4)
			i += 1
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.0, -0.06)))
	b.socket(&"frill", &"frill", Transform3D(Basis(), Vector3(0, 0.02, 0.02)))
	return b


# --- 모래 풍뎅이: 둥근 금빛 등딱지(장갑), 이마의 뿔, 다리 여섯, 뒷다리로 굴리는 모래 공 ---

static func sand_scarab() -> RigBuilder:
	var b := RigBuilder.new()
	var shell := Color(0.32, 0.26, 0.12)
	var sheen := Color(0.62, 0.5, 0.2)
	var under := Color(0.15, 0.12, 0.08)
	b.pattern = func(v: Vector3, n: Vector3, c: Color) -> Color:
		# 등딱지의 금빛 광택 줄(가운데 이음매)
		var seam := smoothstep(0.03, 0.0, absf(v.x)) * smoothstep(0.3, 0.8, n.y)
		return Color(c.lerp(Color(0.12, 0.1, 0.05), seam * 0.7), c.a)
	b.bone(&"root", &"", Vector3(0, 0.42, 0))
	b.bone(&"abdomen", &"root", Vector3(0, 0.44, 0.15))
	b.bone(&"neck", &"root", Vector3(0, 0.4, -0.42))
	b.bone(&"head", &"neck", Vector3(0, 0.38, -0.55))
	b.bone(&"jaw", &"head", Vector3(0, 0.32, -0.7))
	b.ellipsoid(Vector3(0, 0.46, 0.1), Vector3(0.5, 0.3, 0.6), &"abdomen", K.CHITIN, sheen, shell, 18)
	b.ellipsoid(Vector3(0, 0.36, 0.08), Vector3(0.46, 0.14, 0.55), &"root", K.CHITIN, under, under, 14)
	b.ellipsoid(Vector3(0, 0.42, -0.4), Vector3(0.3, 0.16, 0.18), &"neck", K.CHITIN, sheen, shell, 14)
	b.ellipsoid(Vector3(0, 0.38, -0.58), Vector3(0.22, 0.1, 0.12), &"head", K.CHITIN, shell, under, 12)
	# 이마의 뿔과 앞니 같은 큰턱
	b.cone(Vector3(0, 0.44, -0.62), Vector3(0, 0.72, -0.86), 0.06, &"head", K.HORN, Color(0.25, 0.2, 0.1),
		Vector3(0, 0.05, 0.04), 8, Color(0.55, 0.42, 0.15))
	for s: float in [-1.0, 1.0]:
		b.cone(Vector3(s * 0.1, 0.33, -0.66), Vector3(s * 0.04, 0.3, -0.84), 0.035, &"jaw", K.HORN, Color(0.18, 0.14, 0.08))
		b.ellipsoid(Vector3(s * 0.15, 0.42, -0.62), Vector3(0.035, 0.035, 0.035), &"head", K.EYE, Color(0.05, 0.04, 0.02))
	# 다리 여섯
	for k in 3:
		for s: float in [-1.0, 1.0]:
			var i := k * 2 + (0 if s < 0.0 else 1)
			var z := -0.28 + k * 0.3
			CrawlerModels._leg(b, i, Vector3(s * 0.3, 0.36, z), Vector3(s * 0.62, 0.5, z + (k - 1) * 0.12),
				Vector3(s * 0.82, 0.02, z + (k - 1) * 0.28), 0.05, 0.035, K.CHITIN, shell, under, &"root",
				Color(0.1, 0.08, 0.05))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.06, -0.02)))
	b.socket(&"back", &"abdomen", Transform3D(Basis(), Vector3(0, 0.22, -0.05)))
	b.socket(&"belly", &"root", Transform3D(Basis(), Vector3(0, -0.1, 0.0)))
	b.socket(&"ball", &"abdomen", Transform3D(Basis(), Vector3(0, 0.05, 0.85)))
	return b


# --- 석상 수호자: 승냥이 머리의 사암 석상(2.7m), 금빛 두건 띠, 가슴의 푸른 보석(팔을 쳐들 때만 빛난다) ---

static func stone_guardian() -> RigBuilder:
	var b := RigBuilder.new()
	var stone := Color(0.74, 0.62, 0.45)
	var shade := Color(0.55, 0.45, 0.32)
	var gold := Color(0.85, 0.66, 0.28)
	var lapis := Color(0.16, 0.26, 0.55)
	var mot := SpeciesModels.mottle(0.1, 3.0, Vector3(2, 9, 4))
	b.pattern = func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col: Color = mot.call(v, n, c)
		# 갈라진 금(가는 어두운 줄)
		var crack := smoothstep(0.03, 0.0, absf(SpeciesModels.noise3(v * 2.2 + Vector3(5, 1, 3))))
		return Color(col.lerp(col.darkened(0.45), crack * 0.6), c.a)
	var s := 1.45
	var P := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) * s
	b.bone(&"root", &"", P.call(0, 0.95, 0))
	b.bone(&"spine", &"root", P.call(0, 1.15, 0))
	b.bone(&"chest", &"spine", P.call(0, 1.4, -0.02))
	b.bone(&"neck", &"chest", P.call(0, 1.58, -0.04))
	b.bone(&"head", &"neck", P.call(0, 1.72, -0.06))
	b.bone(&"jaw", &"head", P.call(0, 1.68, -0.2))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.bone(StringName("arm_upper_" + sn), &"chest", P.call(side * 0.24, 1.5, -0.02))
		b.bone(StringName("arm_lower_" + sn), StringName("arm_upper_" + sn), P.call(side * 0.3, 1.2, 0.0))
		b.bone(StringName("hand_" + sn), StringName("arm_lower_" + sn), P.call(side * 0.32, 0.95, -0.05))
		b.bone(StringName("leg_upper_" + sn), &"root", P.call(side * 0.12, 0.93, 0))
		b.bone(StringName("leg_lower_" + sn), StringName("leg_upper_" + sn), P.call(side * 0.13, 0.5, -0.02))
		b.bone(StringName("foot_" + sn), StringName("leg_lower_" + sn), P.call(side * 0.13, 0.08, 0.02))
		b.bone(StringName("ear_" + sn), &"head", P.call(side * 0.07, 1.85, -0.04))
	var torso: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 0.86, 0), 0.19 * s, 0.13 * s, &"root"),
		RigBuilder.pt(P.call(0, 1.05, -0.01), 0.17 * s, 0.12 * s, &"root"),
		RigBuilder.pt(P.call(0, 1.24, -0.02), 0.2 * s, 0.13 * s, &"spine"),
		RigBuilder.pt(P.call(0, 1.44, -0.03), 0.25 * s, 0.14 * s, &"chest"),
		RigBuilder.pt(P.call(0, 1.56, -0.04), 0.2 * s, 0.11 * s, &"chest"),
	]
	b.loft(torso, K.STONE, stone, shade, 16, 4, Vector3.FORWARD)
	# 허리 치마(주름진 돌)와 금빛 허리띠
	var kilt: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 0.92, 0), 0.21 * s, 0.15 * s, &"root"),
		RigBuilder.pt(P.call(0, 0.7, 0.0), 0.24 * s, 0.17 * s, &"root"),
		RigBuilder.pt(P.call(0, 0.56, 0.0), 0.25 * s, 0.18 * s, &"root"),
	]
	b.loft(kilt, K.STONE, stone.lightened(0.08), shade, 18, 3, Vector3.FORWARD, false, true,
		func(v: Vector3, _n: Vector3, c: Color) -> Color:
			return Color(c * (0.85 + 0.15 * sin(atan2(v.x, v.z) * 24.0)), c.a))
	var belt: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 0.94, 0), 0.215 * s, 0.155 * s, &"root"),
		RigBuilder.pt(P.call(0, 0.89, 0), 0.215 * s, 0.155 * s, &"root"),
	]
	b.loft(belt, K.METAL, gold, gold.darkened(0.2), 18, 2, Vector3.FORWARD, false, false)
	# 넓은 목장식(청금석·금 띠)
	for k in 3:
		var r := (0.2 + k * 0.035) * s
		var collar: Array[RigBuilder.P] = [
			RigBuilder.pt(P.call(0, 1.57 - k * 0.04, -0.03), r, r * 0.6, &"chest"),
			RigBuilder.pt(P.call(0, 1.54 - k * 0.04, -0.03), r, r * 0.6, &"chest"),
		]
		b.loft(collar, K.METAL, gold if k % 2 == 0 else lapis, gold.darkened(0.2), 18, 2, Vector3.FORWARD, false, false)
	# 승냥이 머리: 긴 주둥이, 높이 선 뾰족한 귀
	b.ellipsoid(P.call(0, 1.74, -0.06), Vector3(0.11, 0.12, 0.13) * s, &"head", K.STONE, stone.darkened(0.25), shade)
	var snout: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 1.73, -0.14), 0.07 * s, 0.07 * s, &"head"),
		RigBuilder.pt(P.call(0, 1.7, -0.26), 0.05 * s, 0.05 * s, &"head"),
		RigBuilder.pt(P.call(0, 1.68, -0.34), 0.025 * s, 0.03 * s, &"head"),
	]
	b.loft(snout, K.STONE, stone.darkened(0.25), shade, 12, 3)
	b.ellipsoid(P.call(0, 1.65, -0.22), Vector3(0.04, 0.02, 0.09) * s, &"jaw", K.STONE, shade, shade)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var eb := b.bone_pos(StringName("ear_" + sn))
		b.cone(eb, eb + P.call(side * 0.04, 0.24, 0.02), 0.06 * s, StringName("ear_" + sn), K.STONE, stone.darkened(0.25),
			Vector3.ZERO, 6)
		b.ellipsoid(P.call(side * 0.05, 1.77, -0.15), Vector3(0.022, 0.012, 0.012) * s, &"head", K.GLOW, Color(0.35, 0.75, 1.0))
		# 금빛 두건 자락(귀 뒤로 늘어진 줄무늬 천)
		b.flap(P.call(side * 0.12, 1.58, 0.02), Vector2(0.07, 0.17) * s, 0.012 * s, &"neck", K.METAL,
			gold if side > 0 else lapis, Basis(Vector3.FORWARD, side * 0.15))
		# 팔다리
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		var a0 := b.bone_pos(au)
		var a1 := b.bone_pos(al)
		var a2 := b.bone_pos(hd)
		var arm: Array[RigBuilder.P] = [
			RigBuilder.pt(a0 + Vector3(-side * 0.04, 0.03, 0), 0.1 * s, 0.1 * s, &"chest"),
			RigBuilder.pt(a0.lerp(a1, 0.5), 0.075 * s, 0.075 * s, au),
			RigBuilder.pt(a1, 0.065 * s, 0.065 * s, al),
			RigBuilder.pt(a1.lerp(a2, 0.6), 0.06 * s, 0.06 * s, al),
			RigBuilder.pt(a2, 0.065 * s, 0.05 * s, hd),
		]
		b.loft(arm, K.STONE, stone, shade, 12, 3, Vector3.FORWARD)
		b.ellipsoid(a2 + P.call(0, -0.08, -0.02), Vector3(0.07, 0.09, 0.06) * s, hd, K.STONE, stone, shade)
		# 손목의 금 팔찌
		var cuff: Array[RigBuilder.P] = [
			RigBuilder.pt(a1.lerp(a2, 0.72), 0.068 * s, 0.068 * s, al),
			RigBuilder.pt(a1.lerp(a2, 0.86), 0.066 * s, 0.066 * s, al),
		]
		b.loft(cuff, K.METAL, gold, gold.darkened(0.2), 12, 2, Vector3.FORWARD, false, false)
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		var l0 := b.bone_pos(lu)
		var l1 := b.bone_pos(ll)
		var l2 := b.bone_pos(ft)
		var leg: Array[RigBuilder.P] = [
			RigBuilder.pt(l0 + Vector3(0, 0.05, 0), 0.11 * s, 0.11 * s, &"root"),
			RigBuilder.pt(l0.lerp(l1, 0.5), 0.085 * s, 0.085 * s, lu),
			RigBuilder.pt(l1, 0.07 * s, 0.07 * s, ll),
			RigBuilder.pt(l1.lerp(l2, 0.6), 0.065 * s, 0.065 * s, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.02, 0), 0.06 * s, 0.06 * s, ft),
		]
		b.loft(leg, K.STONE, stone, shade, 12, 3, Vector3.FORWARD)
		b.ellipsoid(l2 + P.call(0, -0.03, -0.08), Vector3(0.08, 0.04, 0.14) * s, ft, K.STONE, stone, shade)
	# 가슴의 보석 자리(빛은 StoneGuardian이 따로 단다)
	b.ellipsoid(P.call(0, 1.42, -0.2), Vector3(0.07, 0.07, 0.03) * s, &"chest", K.METAL, gold, gold.darkened(0.3))
	b.socket(&"head", &"head", Transform3D(Basis(), P.call(0, 0.02, -0.05)))
	b.socket(&"core", &"chest", Transform3D(Basis(), P.call(0, 0.02, -0.19)))
	b.socket(&"hand_r", &"hand_r", Transform3D(Basis(), P.call(0, -0.1, -0.02)))
	return b
