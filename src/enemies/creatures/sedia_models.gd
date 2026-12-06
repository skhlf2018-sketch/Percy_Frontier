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


## 혀 고리 뼈(tongue1)가 도는 자리. ChestMimic이 혀를 접을 때 이 점을 향해 줄인다.
const TONGUE_ROOT := Vector3(0, 0.5, 0.0)
## 상자 벽 두께(ChestMimic의 판자와 같다). 입속 살은 이 안쪽에만 둔다.
const CHEST_WALL := 0.055


static func chest_mimic() -> RigBuilder:
	var b := RigBuilder.new()
	var gum := Color(0.5, 0.1, 0.11)
	var flesh := Color(0.72, 0.22, 0.22)
	var throat := Color(0.08, 0.015, 0.02)
	var tooth := Color(0.95, 0.91, 0.78)
	var tooth_root := Color(0.72, 0.6, 0.42)
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"body", &"root", Vector3(0, 0.32, 0))
	b.bone(&"lid", &"body", CHEST_HINGE)
	b.bone(&"tongue1", &"body", TONGUE_ROOT)
	b.bone(&"tongue2", &"tongue1", Vector3(0, 0.68, -0.4))
	b.bone(&"tongue3", &"tongue2", Vector3(0, 0.52, -0.64))
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	# 입속 살: 잔 핏줄과 축축한 얼룩(어두운 상자 안에서도 붉게 보이게 밝은 살빛)
	var veins := func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var vein := smoothstep(0.05, 0.0, absf(SpeciesModels.noise3(v * Vector3(9.0, 4.0, 9.0))))
		var blot := SpeciesModels.noise3(v * 5.0 + Vector3(3, 7, 1))
		var col := Color(c.r * (1.0 + blot * 0.12), c.g * (1.0 + blot * 0.08), c.b * (1.0 + blot * 0.08))
		return Color(col.lerp(Color(0.32, 0.03, 0.06), vein * 0.5), c.a)
	var ix := CHEST_SIZE.x * 0.5 - CHEST_WALL
	var iz := CHEST_SIZE.z * 0.5 - CHEST_WALL
	var rim := CHEST_SIZE.y - 0.02
	# 상자 안을 채운 입속: 가장자리는 높고 가운데로 깊게 꺼진 혀 바닥, 뒤쪽의 검은 목구멍
	b.ellipsoid(Vector3(0, 0.4, 0.0), Vector3(ix - 0.01, 0.13, iz - 0.01), &"body", K.WET_SKIN, flesh, gum, 18, Basis.IDENTITY, veins)
	b.ellipsoid(Vector3(0, 0.5, 0.12), Vector3(0.2, 0.05, 0.12), &"body", K.WET_SKIN, throat, throat, 14)
	# 잇몸 둑: 네 벽 안쪽 위 가장자리를 두른 붉은 살(이빨이 여기서 돋는다)
	var gum_ridge := func(a: Vector3, c: Vector3, bone: StringName, y: float) -> void:
		var pts: Array[RigBuilder.P] = [
			RigBuilder.pt(Vector3(a.x, y, a.z), 0.04, 0.035, bone),
			RigBuilder.pt(Vector3(c.x, y, c.z), 0.04, 0.035, bone),
		]
		b.loft(pts, K.WET_SKIN, flesh.lightened(0.08), gum, 10, 3, Vector3.UP, true, true, veins)
	for s: float in [-1.0, 1.0]:
		gum_ridge.call(Vector3(-ix + 0.03, 0, s * (iz - 0.02)), Vector3(ix - 0.03, 0, s * (iz - 0.02)), &"body", rim - 0.03)
		gum_ridge.call(Vector3(s * (ix - 0.02), 0, -iz + 0.03), Vector3(s * (ix - 0.02), 0, iz - 0.03), &"body", rim - 0.03)
	# 이빨 하나: 굵은 밑동(누런빛) → 끝이 희고 뾰족한 송곳니, 조금 바깥으로 휜다.
	var fang := func(base: Vector3, length: float, radius: float, out: Vector3, down: bool, bone: StringName) -> void:
		var dir := Vector3(0, -1.0 if down else 1.0, 0)
		var tip := base + dir * length + out * length * 0.28
		b.cone(base, tip, radius, bone, K.TEETH, tooth_root, out * length * 0.08, 7, tooth)
	# 아랫니: 앞 가장자리에 크고 들쭉날쭉한 송곳니 줄(가운데는 혀가 넘어오는 자리라 비었다), 옆·뒤는 조금 작다.
	for i in 14:
		var x := lerpf(-ix + 0.05, ix - 0.05, float(i) / 13.0)
		if absf(x) < 0.11:
			continue
		var big := 1.0 if i % 3 == 1 else 0.72
		fang.call(Vector3(x, rim - 0.05, -iz + 0.01), rng.randf_range(0.1, 0.14) * big + 0.02, 0.032 * big + 0.008,
			Vector3(0, 0, -1), false, &"body")
	for i in 11:
		var x := lerpf(-ix + 0.06, ix - 0.06, float(i) / 10.0)
		fang.call(Vector3(x, rim - 0.04, iz - 0.02), rng.randf_range(0.06, 0.1), 0.026, Vector3(0, 0, 1), false, &"body")
	for i in 6:
		var z := lerpf(-iz + 0.08, iz - 0.06, float(i) / 5.0)
		for s: float in [-1.0, 1.0]:
			fang.call(Vector3(s * (ix - 0.01), rim - 0.04, z), rng.randf_range(0.08, 0.13), 0.028, Vector3(s, 0, 0), false, &"body")
	# 뚜껑 안쪽: 축축한 입천장(가로 주름)과 앞·옆 가장자리의 윗니, 입천장 앞쪽의 노란 눈 둘
	var lid_y := CHEST_HINGE.y
	b.ellipsoid(Vector3(0, lid_y - 0.012, -0.02), Vector3(ix - 0.02, 0.028, iz - 0.03), &"lid", K.WET_SKIN, gum.lightened(0.05),
		gum, 16, Basis.IDENTITY,
		func(v: Vector3, _n: Vector3, c: Color) -> Color:
			return Color(c.lerp(c.darkened(0.35), smoothstep(0.4, 0.9, sin(v.z * 70.0)) * 0.6), c.a))
	for s: float in [-1.0, 1.0]:
		gum_ridge.call(Vector3(-ix + 0.03, 0, s * (iz - 0.01)), Vector3(ix - 0.03, 0, s * (iz - 0.01)), &"lid", lid_y - 0.02)
		gum_ridge.call(Vector3(s * (ix - 0.01), 0, -iz + 0.03), Vector3(s * (ix - 0.01), 0, iz - 0.05), &"lid", lid_y - 0.02)
	for i in 13:
		var x := lerpf(-ix + 0.04, ix - 0.04, float(i) / 12.0)
		var big := 1.0 if i % 3 == 0 else 0.75
		fang.call(Vector3(x, lid_y - 0.03, -iz - 0.005), rng.randf_range(0.12, 0.17) * big + 0.02, 0.034 * big + 0.008,
			Vector3(0, 0, -1), true, &"lid")
	for i in 5:
		var z := lerpf(-iz + 0.1, iz - 0.12, float(i) / 4.0)
		for s: float in [-1.0, 1.0]:
			fang.call(Vector3(s * (ix - 0.005), lid_y - 0.03, z), rng.randf_range(0.08, 0.12), 0.026, Vector3(s, 0, 0), true, &"lid")
	# 눈: 입천장에 박힌 핏발 선 눈알, 빛나는 노란 홍채와 세로로 찢어진 동공, 그 위를 덮은 두툼한 살 눈꺼풀.
	# 뚜껑이 열리면 앞을 내려다본다.
	var look := Vector3(0, -1.0, -0.55).normalized()
	var lb := Basis.looking_at(-look, Vector3.BACK)
	for s: float in [-1.0, 1.0]:
		var ec := Vector3(s * 0.2, lid_y - 0.045, -0.06)
		b.ellipsoid(ec, Vector3(0.075, 0.075, 0.06), &"lid", K.EYE, Color(0.85, 0.72, 0.6), Color(0.6, 0.35, 0.3), 14, lb)
		b.ellipsoid(ec + look * 0.05, Vector3(0.052, 0.052, 0.014), &"lid", K.GLOW, Color(1.0, 0.82, 0.18), Color(0, 0, 0, 0), 14, lb)
		b.ellipsoid(ec + look * 0.06, Vector3(0.015, 0.044, 0.012), &"lid", K.EYE, Color(0.02, 0.01, 0.0), Color(0, 0, 0, 0), 10, lb)
		b.ellipsoid(ec + Vector3(0, 0.01, 0.045), Vector3(0.095, 0.04, 0.06), &"lid", K.WET_SKIN, gum, gum.darkened(0.25), 12)
	# 혀(약점): 입속에서 앞 가장자리를 넘어 길게 늘어진다. 가운데 골이 파이고 잔 돌기가 돋은 붉은 혀, 끝은 둘로 갈라졌다.
	var tongue_paint := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var groove := smoothstep(0.02, 0.0, absf(v.x)) * smoothstep(0.2, 0.7, absf(n.y) + absf(n.z))
		var bumps := smoothstep(0.35, 0.6, SpeciesModels.noise3(v * 40.0))
		var col := c.lerp(c.darkened(0.4), groove * 0.7)
		return Color(col.lerp(col.lightened(0.15), bumps * 0.4), c.a)
	var tongue: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.44, 0.2), 0.1, 0.045, &"tongue1"),
		RigBuilder.pt(Vector3(0, 0.55, -0.06), 0.12, 0.05, &"tongue1"),
		RigBuilder.pt(Vector3(0, 0.69, -0.3), 0.115, 0.045, &"tongue2"),
		RigBuilder.pt(Vector3(0, 0.67, -0.45), 0.105, 0.04, &"tongue2"),
		RigBuilder.pt(Vector3(0, 0.52, -0.62), 0.09, 0.036, &"tongue3"),
		RigBuilder.pt(Vector3(0, 0.33, -0.74), 0.075, 0.032, &"tongue3"),
		RigBuilder.pt(Vector3(0, 0.17, -0.8), 0.055, 0.026, &"tongue3"),
	]
	b.loft(tongue, K.WET_SKIN, Color(0.92, 0.36, 0.4), Color(0.62, 0.14, 0.2), 14, 4, Vector3.UP, true, true, tongue_paint)
	for s: float in [-1.0, 1.0]:
		b.cone(Vector3(s * 0.02, 0.18, -0.8), Vector3(s * 0.075, 0.05, -0.84), 0.034, &"tongue3", K.WET_SKIN, Color(0.88, 0.3, 0.36),
			Vector3(0, 0, -0.02), 8, Color(0.7, 0.18, 0.24))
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
		# 등의 가로 띠 무늬(가장자리가 들쭉날쭉한 짙은 띠)와 잔 비늘 점
		var wob := SpeciesModels.noise3(v * 14.0) * 0.6
		var stripe := smoothstep(0.45, 0.8, sin(v.z * 11.0 + wob)) * smoothstep(0.2, 0.7, n.y)
		col = col.lerp(band, stripe * 0.65)
		var dots := smoothstep(0.55, 0.75, SpeciesModels.noise3(v * 55.0)) * smoothstep(0.0, 0.6, n.y)
		col = col.lerp(Color(0.95, 0.85, 0.62), dots * 0.35)
		# 옆구리의 흰 테 줄
		col = col.lerp(Color(0.92, 0.86, 0.72), smoothstep(0.25, 0.0, absf(n.y - 0.05)) * 0.25)
		return Color(col, c.a)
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
		# 눈두덩 비늘과 콧구멍, 입선
		b.ellipsoid(Vector3(s * 0.058, 0.388, -0.655), Vector3(0.022, 0.008, 0.026), &"head", K.SCALE, band, band)
		b.ellipsoid(Vector3(s * 0.022, 0.335, -0.8), Vector3(0.006, 0.004, 0.005), &"head", K.SKIN, Color(0.1, 0.07, 0.05))
		b.ellipsoid(Vector3(s * 0.05, 0.312, -0.7), Vector3(0.006, 0.004, 0.07), &"jaw", K.SKIN, Color(0.2, 0.14, 0.1))
	# 등줄기의 돌기 비늘(목에서 꼬리 밑동까지 한 줄)
	for k in 16:
		var z := lerpf(-0.45, 0.75, float(k) / 15.0)
		var bone := &"neck" if z < -0.38 else (&"root" if z < 0.15 else (&"abdomen" if z < 0.55 else &"tail1"))
		var y := 0.29 + (0.12 if z < 0.4 else 0.08) - absf(z) * 0.03
		b.cone(Vector3(0, y, z), Vector3(0, y + 0.035, z + 0.02), 0.014, bone, K.SCALE, band.darkened(0.2), Vector3.ZERO, 4)
	# 목도리: 목 둘레의 얇은 막(펼치면 크게 선다). 가는 뼈대 살이 부채처럼 뻗고, 막은 안쪽이 노랗고 가장자리는 짙은 주황·검은 테.
	var frill_c := Vector3(0, 0.33, -0.5)
	for k in 13:
		var a := lerpf(-1.45, 1.45, float(k) / 12.0)
		var dir := Vector3(sin(a), cos(a) * 0.85, 0.06).normalized()
		var col := Color(0.96, 0.78, 0.28).lerp(Color(0.88, 0.36, 0.14), absf(a) / 1.45)
		b.flap(frill_c + dir * 0.11, Vector2(0.06, 0.085), 0.008, &"frill", K.SKIN_THIN, col,
			Basis(Vector3.BACK, -a) * Basis(Vector3.RIGHT, PI * 0.5))
		b.flap(frill_c + dir * 0.19, Vector2(0.03, 0.022), 0.008, &"frill", K.SKIN_THIN, Color(0.18, 0.08, 0.05),
			Basis(Vector3.BACK, -a) * Basis(Vector3.RIGHT, PI * 0.5))
		if k % 2 == 0:
			b.cone(frill_c + dir * 0.05, frill_c + dir * 0.21, 0.006, &"frill", K.HORN, Color(0.45, 0.2, 0.1), Vector3.ZERO, 4)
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
			# 발가락 다섯(가늘고 길게 벌어졌다, 끝에 검은 발톱)
			for c in 5:
				var a := lerpf(-0.9, 0.9, float(c) / 4.0) + s * 0.4
				var d := Vector3(sin(a) * s, -0.012, -cos(a))
				var toe_l := 0.07 if c == 3 else 0.055
				b.cone(foot, foot + d * toe_l, 0.011, StringName("leg%d_lower" % i), K.SCALE, top.darkened(0.1), Vector3(0, 0.01, 0), 5,
					Color(0.12, 0.09, 0.06))
			i += 1
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.0, -0.06)))
	b.socket(&"frill", &"frill", Transform3D(Basis(), Vector3(0, 0.02, 0.02)))
	return b


# --- 모래 풍뎅이: 금속빛 겉날개 두 장(가운데 이음매와 세로 홈), 넓은 앞가슴 방패, 톱니 난 삽 모양 머리와 이마의 뿔,
# 땅을 파는 넓적한 앞다리(바깥 톱니), 가시 돋친 가운데·뒷다리, 뒷다리로 굴리는 모래 공 ---

static func sand_scarab() -> RigBuilder:
	var b := RigBuilder.new()
	var bronze := Color(0.5, 0.38, 0.13)
	var dark := Color(0.17, 0.12, 0.05)
	var green := Color(0.2, 0.3, 0.14)
	var under := Color(0.12, 0.09, 0.06)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3311
	# 껍질 결: 겉날개의 세로 홈(짙은 줄), 가장자리로 갈수록 짙고, 위쪽은 초록빛 금속 광택이 돈다.
	var striae := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var groove := smoothstep(0.75, 1.0, absf(sin(atan2(v.x, maxf(v.y - 0.3, 0.01)) * 9.0)))
		var col := c.lerp(green, smoothstep(0.55, 0.95, n.y) * 0.35)
		col = col.lerp(dark, groove * 0.5 + smoothstep(0.2, -0.3, n.y) * 0.5)
		return Color(col, c.a)
	b.bone(&"root", &"", Vector3(0, 0.42, 0))
	b.bone(&"abdomen", &"root", Vector3(0, 0.44, 0.15))
	b.bone(&"neck", &"root", Vector3(0, 0.4, -0.42))
	b.bone(&"head", &"neck", Vector3(0, 0.38, -0.55))
	b.bone(&"jaw", &"head", Vector3(0, 0.32, -0.7))
	# 배(아래)
	b.ellipsoid(Vector3(0, 0.34, 0.08), Vector3(0.44, 0.13, 0.55), &"root", K.CHITIN, under, under, 16)
	# 겉날개 두 장: 가운데가 살짝 벌어진 둥근 반쪽 껍질(이음매 홈이 또렷하다)
	for side: float in [-1.0, 1.0]:
		var el: Array[RigBuilder.P] = [
			RigBuilder.pt(Vector3(side * 0.24, 0.5, -0.24), 0.2, 0.18, &"abdomen"),
			RigBuilder.pt(Vector3(side * 0.25, 0.52, 0.0), 0.25, 0.26, &"abdomen"),
			RigBuilder.pt(Vector3(side * 0.24, 0.5, 0.3), 0.24, 0.24, &"abdomen"),
			RigBuilder.pt(Vector3(side * 0.18, 0.44, 0.56), 0.16, 0.16, &"abdomen"),
			RigBuilder.pt(Vector3(side * 0.08, 0.4, 0.68), 0.06, 0.06, &"abdomen"),
		]
		b.loft(el, K.CHITIN, bronze, dark, 20, 4, Vector3.UP, true, true, striae)
		# 겉날개 바깥 가장자리의 접힌 테
		var rim: Array[RigBuilder.P] = [
			RigBuilder.pt(Vector3(side * 0.44, 0.4, -0.2), 0.02, 0.03, &"abdomen"),
			RigBuilder.pt(Vector3(side * 0.49, 0.4, 0.1), 0.025, 0.035, &"abdomen"),
			RigBuilder.pt(Vector3(side * 0.4, 0.38, 0.45), 0.02, 0.03, &"abdomen"),
		]
		b.loft(rim, K.CHITIN, dark, dark, 8, 3, Vector3.UP)
	# 이음매(가운데 검은 홈)
	b.ellipsoid(Vector3(0, 0.66, 0.15), Vector3(0.025, 0.1, 0.5), &"abdomen", K.CHITIN, dark.darkened(0.4), dark.darkened(0.4), 8)
	# 앞가슴 방패: 넓고 둥근 판, 앞 가장자리가 오목하다. 가운데 낮은 등줄과 양옆 오목한 자리.
	var shield: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.46, -0.24), 0.42, 0.16, &"neck"),
		RigBuilder.pt(Vector3(0, 0.5, -0.36), 0.4, 0.17, &"neck"),
		RigBuilder.pt(Vector3(0, 0.47, -0.48), 0.32, 0.13, &"neck"),
		RigBuilder.pt(Vector3(0, 0.42, -0.54), 0.2, 0.08, &"neck"),
	]
	b.loft(shield, K.CHITIN, bronze.lightened(0.05), dark, 20, 3, Vector3.UP, true, true, striae)
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(side * 0.2, 0.6, -0.38), Vector3(0.08, 0.03, 0.07), &"neck", K.CHITIN, dark, dark, 8)
	# 머리: 납작한 삽 모양 앞머리(앞 가장자리에 톱니 여섯), 겹눈, 이마의 휜 뿔
	b.ellipsoid(Vector3(0, 0.38, -0.62), Vector3(0.24, 0.07, 0.14), &"head", K.CHITIN, bronze.darkened(0.15), dark, 14)
	for k in 6:
		var x := lerpf(-0.18, 0.18, float(k) / 5.0)
		b.cone(Vector3(x, 0.37, -0.72), Vector3(x * 1.25, 0.35, -0.8), 0.028, &"head", K.HORN, dark, Vector3.ZERO, 5)
	b.cone(Vector3(0, 0.43, -0.62), Vector3(0, 0.72, -0.84), 0.065, &"head", K.HORN, Color(0.24, 0.17, 0.07),
		Vector3(0, 0.06, 0.06), 10, Color(0.6, 0.46, 0.18))
	for s: float in [-1.0, 1.0]:
		b.cone(Vector3(s * 0.09, 0.33, -0.66), Vector3(s * 0.035, 0.3, -0.84), 0.034, &"jaw", K.HORN, Color(0.16, 0.12, 0.06))
		b.ellipsoid(Vector3(s * 0.19, 0.41, -0.6), Vector3(0.045, 0.04, 0.05), &"head", K.EYE, Color(0.06, 0.05, 0.03))
		# 더듬이(끝이 부채처럼 갈라진 곤봉)
		b.cone(Vector3(s * 0.14, 0.36, -0.68), Vector3(s * 0.24, 0.42, -0.8), 0.012, &"head", K.HORN, dark, Vector3.ZERO, 4)
		b.ellipsoid(Vector3(s * 0.25, 0.43, -0.82), Vector3(0.035, 0.02, 0.04), &"head", K.CHITIN, Color(0.4, 0.3, 0.12), dark, 8)
	# 다리 여섯: 앞다리는 넓적하고 바깥 가장자리에 톱니(땅을 판다), 가운데·뒷다리는 가시가 돋았다.
	for k in 3:
		for s: float in [-1.0, 1.0]:
			var i := k * 2 + (0 if s < 0.0 else 1)
			var z := -0.28 + k * 0.3
			var hip := Vector3(s * 0.3, 0.36, z)
			var knee := Vector3(s * 0.62, 0.5, z + (k - 1) * 0.12)
			var foot := Vector3(s * 0.82, 0.02, z + (k - 1) * 0.28)
			CrawlerModels._leg(b, i, hip, knee, foot, 0.055 if k == 0 else 0.048, 0.042 if k == 0 else 0.032, K.CHITIN, dark,
				under, &"root", Color(0.08, 0.06, 0.04))
			var lo := StringName("leg%d_lower" % i)
			var spikes := 4 if k == 0 else 3
			for t in spikes:
				var f := 0.3 + 0.6 * float(t) / spikes
				var p := knee.lerp(foot, f)
				var outd := Vector3(s, 0.25, -0.4 if k == 0 else 0.2).normalized()
				b.cone(p, p + outd * (0.07 if k == 0 else 0.05), 0.016, lo, K.HORN, dark, Vector3.ZERO, 4)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.06, -0.02)))
	b.socket(&"back", &"abdomen", Transform3D(Basis(), Vector3(0, 0.22, -0.05)))
	b.socket(&"belly", &"root", Transform3D(Basis(), Vector3(0, -0.1, 0.0)))
	b.socket(&"ball", &"abdomen", Transform3D(Basis(), Vector3(0, 0.05, 0.85)))
	return b


# --- 석상 수호자: 승냥이 머리의 사암 석상(2.7m). 정으로 다듬은 모난 몸(둥근 네모 단면), 줄무늬 머릿수건,
# 주름 잡힌 돌 치마와 금 허리띠, 넓은 목장식, 가슴의 푸른 보석(팔을 쳐들 때만 빛난다). 금 가고 이 빠진 돌. ---

## 둥근 네모 단면(돌을 깎은 모서리): 관 단면 각도 th에서의 반지름 배율
static func _squarish(n: float) -> Callable:
	return func(th: float, _c: Vector3) -> float:
		return pow(pow(absf(cos(th)), n) + pow(absf(sin(th)), n), -1.0 / n)


static func stone_guardian() -> RigBuilder:
	var b := RigBuilder.new()
	var stone := Color(0.76, 0.62, 0.43)
	var shade := Color(0.46, 0.36, 0.25)
	var gold := Color(0.88, 0.68, 0.3)
	var lapis := Color(0.14, 0.24, 0.55)
	var mot := SpeciesModels.mottle(0.16, 3.0, Vector3(2, 9, 4))
	b.pattern = func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col: Color = mot.call(v, n, c)
		# 갈라진 금(가는 어두운 줄)과 떨어져 나간 자리(옅은 새 돌), 위를 보는 면의 모래 먼지
		# 사암 층(가로 줄): 층마다 빛이 조금 다르다.
		var layer := sin(v.y * 34.0 + SpeciesModels.noise3(v * 1.5) * 3.0)
		col = col * (0.92 + 0.08 * layer)
		var crack := smoothstep(0.035, 0.0, absf(SpeciesModels.noise3(v * 3.4 + Vector3(5, 1, 3))))
		col = col.lerp(col.darkened(0.6), crack * 0.75)
		var chip := smoothstep(0.5, 0.6, SpeciesModels.noise3(v * 6.0 + Vector3(1, 8, 2)))
		col = col.lerp(col.lightened(0.18), chip * 0.5)
		# 아래를 보는 면과 오목한 자리는 그늘·때가 끼어 짙다(돌의 모난 꼴이 드러나게).
		col = col.lerp(col.darkened(0.35), smoothstep(-0.1, -0.7, n.y) * 0.8)
		col = col.lerp(Color(0.9, 0.76, 0.54), smoothstep(0.6, 0.95, n.y) * 0.35)
		return Color(col, c.a)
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
	# 몸통: 넓은 어깨와 가슴(도드라진 가슴판), 잘록한 허리 — 모서리를 둥글린 네모 단면
	b.section = _squarish(4.5)
	var torso: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 0.86, 0), 0.17 * s, 0.12 * s, &"root"),
		RigBuilder.pt(P.call(0, 1.05, -0.01), 0.155 * s, 0.11 * s, &"root"),
		RigBuilder.pt(P.call(0, 1.24, -0.02), 0.19 * s, 0.12 * s, &"spine"),
		RigBuilder.pt(P.call(0, 1.42, -0.03), 0.25 * s, 0.135 * s, &"chest"),
		RigBuilder.pt(P.call(0, 1.53, -0.04), 0.25 * s, 0.11 * s, &"chest"),
		RigBuilder.pt(P.call(0, 1.6, -0.045), 0.14 * s, 0.08 * s, &"chest"),
	]
	b.loft(torso, K.STONE, stone, shade, 20, 4, Vector3.FORWARD)
	b.section = Callable()
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(P.call(side * 0.1, 1.43, -0.13), Vector3(0.1, 0.07, 0.04) * s, &"chest", K.STONE, stone.lightened(0.04), shade, 12)
	# 허리 치마: 주름 잡힌 돌 치마(주름마다 그늘)와 금·청금석 허리띠, 앞으로 늘어진 띠
	var kilt: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 0.94, 0), 0.19 * s, 0.135 * s, &"root"),
		RigBuilder.pt(P.call(0, 0.74, 0.0), 0.23 * s, 0.16 * s, &"root"),
		RigBuilder.pt(P.call(0, 0.58, 0.0), 0.25 * s, 0.175 * s, &"root"),
	]
	b.loft(kilt, K.STONE, stone.lightened(0.1), shade, 32, 3, Vector3.FORWARD, false, true,
		func(v: Vector3, _n: Vector3, c: Color) -> Color:
			var pleat := 0.5 + 0.5 * sin(atan2(v.x, v.z) * 26.0)
			return Color(c * (0.78 + 0.25 * pleat), c.a))
	# 앞으로 늘어진 띠(위가 좁고 아래가 넓은 금·청금석 줄무늬 판)
	var apron: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 0.9, -0.145), 0.035 * s, 0.008 * s, &"root"),
		RigBuilder.pt(P.call(0, 0.74, -0.165), 0.05 * s, 0.008 * s, &"root"),
		RigBuilder.pt(P.call(0, 0.6, -0.18), 0.06 * s, 0.008 * s, &"root"),
	]
	b.loft(apron, K.METAL, gold, gold, 8, 3, Vector3.FORWARD, true, true,
		func(v: Vector3, _n: Vector3, c: Color) -> Color:
			return Color(gold if fposmod(v.y / s * 18.0, 1.0) < 0.6 else lapis, c.a))
	for k in 2:
		var belt: Array[RigBuilder.P] = [
			RigBuilder.pt(P.call(0, 0.955 - k * 0.04, 0), 0.198 * s, 0.142 * s, &"root"),
			RigBuilder.pt(P.call(0, 0.925 - k * 0.04, 0), 0.198 * s, 0.142 * s, &"root"),
		]
		b.loft(belt, K.METAL, gold if k == 0 else lapis, gold.darkened(0.2), 20, 2, Vector3.FORWARD, false, false)
	# 넓은 목장식: 금·청금석·금 띠 세 줄과 아래 가장자리의 물방울 구슬
	for k in 3:
		var r := (0.2 + k * 0.032) * s
		var collar: Array[RigBuilder.P] = [
			RigBuilder.pt(P.call(0, 1.575 - k * 0.035, -0.035), r, r * 0.58, &"chest"),
			RigBuilder.pt(P.call(0, 1.545 - k * 0.035, -0.035), r, r * 0.58, &"chest"),
		]
		b.loft(collar, K.METAL, gold if k % 2 == 0 else lapis, gold.darkened(0.2), 20, 2, Vector3.FORWARD, false, false)
	for k in 11:
		var a := lerpf(-1.25, 1.25, float(k) / 10.0)
		b.ellipsoid(P.call(sin(a) * 0.27, 1.45, -0.035 - cos(a) * 0.17), Vector3(0.014, 0.022, 0.012) * s, &"chest", K.METAL,
			lapis if k % 2 == 0 else gold, lapis)
	# 승냥이 머리: 긴 두개골과 가늘고 긴 주둥이(모난 콧등), 도드라진 눈두덩, 아래턱, 높이 선 뾰족한 귀(안쪽은 파였다)
	b.section = _squarish(2.6)
	var skull: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 1.75, 0.04), 0.075 * s, 0.075 * s, &"head"),
		RigBuilder.pt(P.call(0, 1.77, -0.05), 0.1 * s, 0.1 * s, &"head"),
		RigBuilder.pt(P.call(0, 1.76, -0.13), 0.085 * s, 0.08 * s, &"head"),
		RigBuilder.pt(P.call(0, 1.72, -0.22), 0.05 * s, 0.052 * s, &"head"),
		RigBuilder.pt(P.call(0, 1.7, -0.32), 0.035 * s, 0.04 * s, &"head"),
		RigBuilder.pt(P.call(0, 1.69, -0.37), 0.022 * s, 0.03 * s, &"head"),
	]
	b.loft(skull, K.STONE, stone.darkened(0.3), shade.darkened(0.15), 16, 4, Vector3.UP)
	var jaw: Array[RigBuilder.P] = [
		RigBuilder.pt(P.call(0, 1.68, -0.1), 0.06 * s, 0.03 * s, &"jaw"),
		RigBuilder.pt(P.call(0, 1.66, -0.24), 0.035 * s, 0.022 * s, &"jaw"),
		RigBuilder.pt(P.call(0, 1.66, -0.33), 0.022 * s, 0.016 * s, &"jaw"),
	]
	b.loft(jaw, K.STONE, shade.darkened(0.15), shade.darkened(0.25), 12, 3, Vector3.UP)
	b.section = Callable()
	b.ellipsoid(P.call(0, 1.705, -0.375), Vector3(0.02, 0.016, 0.014) * s, &"head", K.STONE, Color(0.12, 0.1, 0.08))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var eb := b.bone_pos(StringName("ear_" + sn))
		var ear: Array[RigBuilder.P] = [
			RigBuilder.pt(eb, 0.05 * s, 0.018 * s, StringName("ear_" + sn)),
			RigBuilder.pt(eb + P.call(side * 0.02, 0.12, 0.01), 0.035 * s, 0.014 * s, StringName("ear_" + sn)),
			RigBuilder.pt(eb + P.call(side * 0.035, 0.24, 0.02), 0.006 * s, 0.006 * s, StringName("ear_" + sn)),
		]
		b.loft(ear, K.STONE, stone.darkened(0.3), stone.darkened(0.3), 10, 3, Vector3.BACK, true, true,
			func(_v: Vector3, n: Vector3, c: Color) -> Color:
				return Color(c.lerp(Color(0.16, 0.12, 0.09), smoothstep(0.3, 0.8, -n.z) * 0.7), c.a))
		b.ellipsoid(P.call(side * 0.052, 1.78, -0.14), Vector3(0.03, 0.012, 0.03) * s, &"head", K.STONE, stone.darkened(0.2))
		b.ellipsoid(P.call(side * 0.05, 1.77, -0.152), Vector3(0.022, 0.011, 0.012) * s, &"head", K.GLOW, Color(0.35, 0.75, 1.0))
		# 줄무늬 머릿수건: 귀 뒤로 정수리를 덮고 어깨 앞으로 늘어진 자락(금·청금석 줄)
		var lap: Array[RigBuilder.P] = [
			RigBuilder.pt(P.call(side * 0.095, 1.8, 0.0), 0.016 * s, 0.06 * s, &"head"),
			RigBuilder.pt(P.call(side * 0.12, 1.66, -0.02), 0.018 * s, 0.07 * s, &"neck"),
			RigBuilder.pt(P.call(side * 0.13, 1.52, -0.04), 0.016 * s, 0.065 * s, &"chest"),
		]
		b.loft(lap, K.METAL, gold, gold, 10, 3, Vector3.FORWARD, true, true,
			func(v: Vector3, _n: Vector3, c: Color) -> Color:
				return Color(gold if sin(v.y * 55.0) > 0.0 else lapis, c.a))
		# 팔다리: 모난 단면의 굵은 돌 팔(팔꿈치·무릎이 도드라진다)
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		var a0 := b.bone_pos(au)
		var a1 := b.bone_pos(al)
		var a2 := b.bone_pos(hd)
		b.section = _squarish(4.2)
		var arm: Array[RigBuilder.P] = [
			RigBuilder.pt(a0 + Vector3(-side * 0.04, 0.03, 0), 0.1 * s, 0.1 * s, &"chest"),
			RigBuilder.pt(a0.lerp(a1, 0.5), 0.075 * s, 0.072 * s, au),
			RigBuilder.pt(a1, 0.066 * s, 0.066 * s, al),
			RigBuilder.pt(a1.lerp(a2, 0.6), 0.06 * s, 0.058 * s, al),
			RigBuilder.pt(a2, 0.062 * s, 0.05 * s, hd),
		]
		b.loft(arm, K.STONE, stone, shade, 14, 3, Vector3.FORWARD)
		b.section = Callable()
		# 어깨의 둥근 돌 덩이와 주먹(손가락 마디 줄)
		b.ellipsoid(a0 + P.call(side * 0.01, 0.02, 0), Vector3(0.1, 0.085, 0.095) * s, &"chest", K.STONE, stone.lightened(0.03), shade)
		b.ellipsoid(a2 + P.call(0, -0.08, -0.02), Vector3(0.068, 0.088, 0.062) * s, hd, K.STONE, stone, shade)
		for f in 4:
			b.ellipsoid(a2 + P.call((f - 1.5) * 0.03, -0.12, -0.065), Vector3(0.015, 0.02, 0.016) * s, hd, K.STONE,
				stone.lightened(0.05), shade)
		var cuff: Array[RigBuilder.P] = [
			RigBuilder.pt(a1.lerp(a2, 0.68), 0.07 * s, 0.068 * s, al),
			RigBuilder.pt(a1.lerp(a2, 0.85), 0.068 * s, 0.066 * s, al),
		]
		b.loft(cuff, K.METAL, gold, gold.darkened(0.2), 14, 2, Vector3.FORWARD, false, false)
		var band: Array[RigBuilder.P] = [
			RigBuilder.pt(a0.lerp(a1, 0.3), 0.08 * s, 0.077 * s, au),
			RigBuilder.pt(a0.lerp(a1, 0.38), 0.079 * s, 0.076 * s, au),
		]
		b.loft(band, K.METAL, lapis, lapis, 14, 2, Vector3.FORWARD, false, false)
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		var l0 := b.bone_pos(lu)
		var l1 := b.bone_pos(ll)
		var l2 := b.bone_pos(ft)
		b.section = _squarish(4.2)
		var leg: Array[RigBuilder.P] = [
			RigBuilder.pt(l0 + Vector3(0, 0.05, 0), 0.11 * s, 0.11 * s, &"root"),
			RigBuilder.pt(l0.lerp(l1, 0.5), 0.088 * s, 0.085 * s, lu),
			RigBuilder.pt(l1, 0.072 * s, 0.07 * s, ll),
			RigBuilder.pt(l1.lerp(l2, 0.6), 0.064 * s, 0.062 * s, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.02, 0), 0.06 * s, 0.06 * s, ft),
		]
		b.loft(leg, K.STONE, stone, shade, 14, 3, Vector3.FORWARD)
		# 발: 네모난 돌 발
		var foot: Array[RigBuilder.P] = [
			RigBuilder.pt(l2 + P.call(0, -0.035, 0.04), 0.075 * s, 0.045 * s, ft),
			RigBuilder.pt(l2 + P.call(0, -0.04, -0.06), 0.085 * s, 0.04 * s, ft),
			RigBuilder.pt(l2 + P.call(0, -0.045, -0.15), 0.075 * s, 0.03 * s, ft),
		]
		b.loft(foot, K.STONE, stone, shade, 14, 3, Vector3.UP)
		b.section = Callable()
		b.ellipsoid(l1 + P.call(0, 0.01, -0.06), Vector3(0.05, 0.05, 0.03) * s, ll, K.STONE, stone.lightened(0.04), shade)
	# 가슴의 보석 자리(빛은 StoneGuardian이 따로 단다): 금 받침과 둘레의 날개 무늬
	b.ellipsoid(P.call(0, 1.42, -0.17), Vector3(0.075, 0.075, 0.03) * s, &"chest", K.METAL, gold, gold.darkened(0.3))
	for side: float in [-1.0, 1.0]:
		for k in 3:
			b.ellipsoid(P.call(side * (0.1 + k * 0.045), 1.43 - k * 0.012, -0.16 + k * 0.006), Vector3(0.024, 0.012, 0.008) * s,
				&"chest", K.METAL, gold if k % 2 == 0 else lapis, gold.darkened(0.2), 8, Basis(Vector3.BACK, side * (0.2 + k * 0.1)))
	b.socket(&"head", &"head", Transform3D(Basis(), P.call(0, 0.02, -0.05)))
	b.socket(&"core", &"chest", Transform3D(Basis(), P.call(0, 0.02, -0.19)))
	b.socket(&"hand_r", &"hand_r", Transform3D(Basis(), P.call(0, -0.1, -0.02)))
	return b
