class_name WildModels
extends RefCounted
## 1지역 퍼시 외곽권의 새 종 모델(그늘 올빼미, 강 가재, 덩굴 아귀꽃).
## 좌표: 앞 = -Z, 위 = +Y, 원점 = 몸 아래 땅(m). 날짐승은 원점이 몸 가운데다(공중에 뜬다).

const K := CreatureMaterials.Kind


# --- 그늘 올빼미: 둥근 몸과 큰 머리, 가장자리가 짙은 하트꼴 얼굴 접시, 귀깃, 큰 귤빛 눈, 갈고리 부리,
# 가로 줄무늬 가슴, 깃이 겹겹이 난 넓고 둥근 날개와 부채 꼬리(소리 없이 난다) ---

static func gloom_owl() -> RigBuilder:
	var b := RigBuilder.new()
	var brown := Color(0.36, 0.28, 0.2)
	var dark := Color(0.18, 0.13, 0.09)
	var pale := Color(0.78, 0.7, 0.56)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4141
	var mot := SpeciesModels.mottle(0.22, 14.0)
	b.pattern = func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col: Color = mot.call(v, n, c)
		# 가슴·배: 가로 줄무늬(짙은 갈색 띠)와 세로 줄
		var front := smoothstep(0.0, -0.6, n.z) + smoothstep(0.0, -0.7, n.y)
		var bar := smoothstep(0.55, 0.9, sin(v.y * 95.0 + SpeciesModels.noise3(v * 20.0) * 2.0))
		var streak := smoothstep(0.7, 0.95, sin(v.x * 70.0))
		col = col.lerp(dark, clampf(front, 0.0, 1.0) * (bar * 0.45 + streak * 0.3))
		# 등: 옅은 반점
		var spot := smoothstep(0.62, 0.75, SpeciesModels.noise3(v * 26.0 + Vector3(4, 2, 9)))
		col = col.lerp(pale, spot * smoothstep(0.2, 0.7, n.y) * 0.6)
		return Color(col, c.a)
	b.fur_length = 0.02
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"neck", &"root", Vector3(0, 0.16, -0.06))
	b.bone(&"head", &"neck", Vector3(0, 0.26, -0.1))
	b.bone(&"jaw", &"head", Vector3(0, 0.22, -0.24))
	b.bone(&"ear_l", &"head", Vector3(-0.08, 0.38, -0.14))
	b.bone(&"ear_r", &"head", Vector3(0.08, 0.38, -0.14))
	# 몸(위는 갈색, 배는 옅은 황갈색)과 큰 머리
	b.ellipsoid(Vector3(0, 0.0, 0.0), Vector3(0.18, 0.2, 0.27), &"root", K.FUR, brown, pale, 18)
	b.ellipsoid(Vector3(0, 0.27, -0.1), Vector3(0.165, 0.145, 0.135), &"head", K.FUR, brown, pale.darkened(0.1), 18)
	# 얼굴 접시: 두 쪽이 만나는 하트꼴(옅은 털), 가장자리를 두른 짙은 테
	b.fur = 0.3
	for s: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(s * 0.055, 0.265, -0.2), Vector3(0.075, 0.1, 0.03), &"head", K.FUR_THIN, pale.lightened(0.12), pale, 14)
		var rim: Array[RigBuilder.P] = []
		for k in 7:
			var a := lerpf(-0.2, PI + 0.2, float(k) / 6.0)
			rim.append(RigBuilder.pt(Vector3(s * (0.055 + cos(a - PI * 0.5) * 0.0) + s * sin(a) * 0.072, 0.265 + cos(a) * 0.098,
				-0.205), 0.012, 0.012, &"head"))
		b.loft(rim, K.FUR_THIN, dark, dark, 6, 2, Vector3.BACK)
	b.fur = 0.0
	for s: float in [-1.0, 1.0]:
		b.eye(Vector3(s * 0.058, 0.282, -0.226), 0.036, &"head", Vector3(s * 0.12, 0.0, -1.0), Color(1.0, 0.62, 0.08),
			Color(0.08, 0.06, 0.04), 0.58, 0.92)
		# 눈 둘레의 짙은 깃과 하얀 눈썹 깃(V자)
		b.ellipsoid(Vector3(s * 0.058, 0.282, -0.214), Vector3(0.05, 0.05, 0.012), &"head", K.FUR_THIN, dark, dark, 12)
		b.ellipsoid(Vector3(s * 0.04, 0.33, -0.222), Vector3(0.045, 0.012, 0.01), &"head", K.FUR_THIN, Color(0.92, 0.88, 0.8),
			Color(0.92, 0.88, 0.8), 8, Basis(Vector3.BACK, s * 0.45))
		# 귀깃: 깃 셋을 모아 세웠다.
		var ear := StringName("ear_" + ("l" if s < 0.0 else "r"))
		for f in 3:
			var base := Vector3(s * (0.07 + f * 0.012), 0.36, -0.13 + f * 0.015)
			b.cone(base, base + Vector3(s * (0.03 + f * 0.015), 0.11 - f * 0.015, 0.02), 0.022, ear, K.FUR_THIN, brown.darkened(0.25 - f * 0.08),
				Vector3.ZERO, 6, dark)
	# 갈고리 부리(위는 굽어 내려온다)
	b.cone(Vector3(0, 0.26, -0.225), Vector3(0, 0.205, -0.262), 0.02, &"jaw", K.HORN, Color(0.38, 0.34, 0.26), Vector3(0, 0.012, -0.012), 8,
		Color(0.16, 0.14, 0.1))
	# 날개: 넓은 날개 판 위에 덮깃·둘째날개깃(위팔)과 첫째날개깃(아래팔)이 겹겹이 난다. 깃 끝은 짙은 줄.
	for s: float in [-1.0, 1.0]:
		var sn := "l" if s < 0.0 else "r"
		var up := StringName("wing_upper_" + sn)
		var lo := StringName("wing_lower_" + sn)
		b.bone(up, &"root", Vector3(s * 0.15, 0.08, -0.05))
		b.bone(lo, up, Vector3(s * 0.55, 0.1, -0.02))
		b.fur = 0.35
		b.flap(Vector3(s * 0.36, 0.085, 0.02), Vector2(0.23, 0.2), 0.022, up, K.FUR_THIN, brown, Basis.IDENTITY)
		b.flap(Vector3(s * 0.74, 0.092, 0.03), Vector2(0.2, 0.18), 0.018, lo, K.FUR_THIN, brown.darkened(0.08), Basis.IDENTITY)
		var back := Vector3(s * 0.15, -0.05, 1.0)
		DesertModelKit.feather_row(b, Vector3(s * 0.2, 0.1, -0.02), Vector3(s * 0.55, 0.11, 0.0), 6, back, 0.16, 0.05, up, pale.darkened(0.15),
			brown, rng, s * 0.1)
		DesertModelKit.feather_row(b, Vector3(s * 0.2, 0.085, 0.08), Vector3(s * 0.56, 0.09, 0.1), 7, back, 0.24, 0.06, up, brown,
			dark, rng, s * 0.1)
		DesertModelKit.feather_row(b, Vector3(s * 0.58, 0.095, 0.0), Vector3(s * 0.95, 0.09, -0.04), 7,
			Vector3(s * 0.7, -0.05, 0.75), 0.3, 0.055, lo, brown.lightened(0.05), dark, rng, s * 0.15)
		b.fur = 0.0
		# 발: 깃털 덮인 다리와 노란 발가락, 검은 발톱
		var foot := Vector3(s * 0.06, -0.18, -0.02)
		for c: float in [-1.0, 0.0, 1.0]:
			var toe := foot + Vector3(c * 0.03, -0.02, -0.03)
			b.cone(foot, toe, 0.014, &"root", K.SKIN, Color(0.7, 0.6, 0.3), Vector3.ZERO, 5)
			b.cone(toe, toe + Vector3(c * 0.01, -0.03, -0.02), 0.009, &"root", K.HORN, Color(0.08, 0.07, 0.06), Vector3(0, 0, -0.008), 4)
	# 부채 꼬리
	b.fur = 0.3
	DesertModelKit.feather_row(b, Vector3(-0.07, -0.01, 0.22), Vector3(0.07, -0.01, 0.22), 6, Vector3(0, -0.1, 1.0), 0.17, 0.045,
		&"root", brown, dark, rng)
	b.fur = 0.0
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.02, -0.06)))
	return b


# --- 강 가재: 짙은 올리브 갈색 갑각(목 홈이 파인 머리가슴, 뾰족한 이마뿔), 마디진 배와 다섯 장의 부채 꼬리,
# 돌기 난 붉은 큰 집게 둘(아래는 귤빛), 자루 끝의 눈, 긴 더듬이, 걷는 다리 여섯(약점은 꼬리 마디) ---

static func river_crayfish() -> RigBuilder:
	var b := RigBuilder.new()
	var top := Color(0.26, 0.22, 0.17)
	var bottom := Color(0.62, 0.48, 0.34)
	var claw := Color(0.55, 0.16, 0.1)
	var claw_under := Color(0.86, 0.46, 0.22)
	var edge := Color(0.5, 0.18, 0.1)
	var mot := SpeciesModels.mottle(0.14, 8.0)
	b.pattern = func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col: Color = mot.call(v, n, c)
		var speck := smoothstep(0.55, 0.75, SpeciesModels.noise3(v * 40.0))
		return Color(col.lerp(col.darkened(0.35), speck * smoothstep(0.0, 0.6, n.y) * 0.5), c.a)
	b.bone(&"root", &"", Vector3(0, 0.36, 0))
	b.bone(&"neck", &"root", Vector3(0, 0.38, -0.36))
	b.bone(&"head", &"neck", Vector3(0, 0.38, -0.52))
	b.bone(&"jaw", &"head", Vector3(0, 0.32, -0.62))
	b.bone(&"abdomen", &"root", Vector3(0, 0.36, 0.26))
	b.bone(&"tail1", &"abdomen", Vector3(0, 0.34, 0.55))
	b.bone(&"tail2", &"tail1", Vector3(0, 0.3, 0.82))
	b.bone(&"tail3", &"tail2", Vector3(0, 0.24, 1.05))
	# 머리가슴 갑각: 앞이 좁고 뒤가 넓은 원통, 가운데를 가로지르는 목 홈(짙은 줄)과 옆 가장자리의 붉은 테
	var shell: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.4, -0.66), 0.08, 0.06, &"head"),
		RigBuilder.pt(Vector3(0, 0.41, -0.52), 0.15, 0.11, &"head"),
		RigBuilder.pt(Vector3(0, 0.42, -0.3), 0.23, 0.16, &"root"),
		RigBuilder.pt(Vector3(0, 0.42, -0.05), 0.26, 0.18, &"root"),
		RigBuilder.pt(Vector3(0, 0.4, 0.14), 0.23, 0.16, &"root"),
	]
	b.loft(shell, K.CHITIN, top, bottom, 20, 4, Vector3.UP, true, true,
		func(v: Vector3, n: Vector3, c: Color) -> Color:
			var groove := smoothstep(0.018, 0.0, absf(v.z + 0.28 - absf(v.x) * 0.35)) * smoothstep(0.2, 0.6, n.y)
			var col := c.lerp(Color(0.08, 0.06, 0.05), groove * 0.8)
			return Color(col.lerp(edge, smoothstep(0.2, -0.1, n.y) * smoothstep(-0.6, -0.2, n.y) * 0.5), c.a))
	# 이마뿔(가시처럼 앞으로)과 눈자루, 더듬이 둘(길다)과 작은 더듬이 넷
	b.cone(Vector3(0, 0.44, -0.62), Vector3(0, 0.45, -0.8), 0.035, &"head", K.CHITIN, top, Vector3(0, 0.01, 0), 6, Color(0.1, 0.08, 0.06))
	for s: float in [-1.0, 1.0]:
		b.cone(Vector3(s * 0.05, 0.44, -0.63), Vector3(s * 0.09, 0.49, -0.68), 0.016, &"head", K.CHITIN, bottom, Vector3.ZERO, 6)
		b.ellipsoid(Vector3(s * 0.095, 0.495, -0.685), Vector3(0.024, 0.024, 0.024), &"head", K.EYE, Color(0.03, 0.03, 0.03))
		b.cone(Vector3(s * 0.06, 0.41, -0.66), Vector3(s * 0.42, 0.5, -1.6), 0.012, &"head", K.CHITIN, edge,
			Vector3(s * 0.14, 0.2, 0.0), 5, Color(0.25, 0.1, 0.06))
		for k in 2:
			b.cone(Vector3(s * 0.025, 0.4, -0.68), Vector3(s * (0.06 + k * 0.04), 0.43 + k * 0.03, -0.92 + k * 0.08), 0.006, &"head", K.CHITIN,
				bottom.darkened(0.2), Vector3.ZERO, 4)
		# 턱다리(입 앞의 작은 다리 둘)
		b.cone(Vector3(s * 0.04, 0.33, -0.62), Vector3(s * 0.06, 0.28, -0.74), 0.012, &"jaw", K.CHITIN, bottom, Vector3.ZERO, 5)
	# 배 마디 넷: 가운데가 부푼 마디와 양옆으로 늘어진 옆판, 부채 꼬리(가운데 꼬리판 + 양옆 두 장씩)
	var segs: Array[StringName] = [&"abdomen", &"tail1", &"tail2", &"tail3"]
	for i in 4:
		var z := 0.2 + i * 0.24
		var w := 0.21 - i * 0.025
		var y := 0.37 - i * 0.035
		DesertModelKit.segment(b, Vector3(0, y + 0.01, z - 0.12), Vector3(0, y - 0.01, z + 0.12), w, w * 0.92, segs[i], K.CHITIN, top,
			bottom, 16, Vector3.UP, 0.62)
		for s: float in [-1.0, 1.0]:
			b.flap(Vector3(s * (w * 0.92), y - 0.07, z), Vector2(0.06, 0.09), 0.012, segs[i], K.CHITIN, top.lerp(edge, 0.3),
				Basis(Vector3.BACK, s * 1.2))
	var fan := Vector3(0, 0.22, 1.2)
	b.flap(fan + Vector3(0, 0, 0.04), Vector2(0.07, 0.13), 0.014, &"tail3", K.CHITIN, top.lerp(bottom, 0.25), Basis.IDENTITY)
	for s: float in [-1.0, 1.0]:
		for k in 2:
			var a := s * (0.35 + k * 0.4)
			b.flap(fan + Vector3(sin(a) * 0.1, -0.005 * k, cos(a) * 0.04), Vector2(0.065, 0.13), 0.012, &"tail3", K.CHITIN,
				top.lerp(edge, 0.25 + k * 0.15), Basis(Vector3.UP, a))
	# 큰 집게: 위팔 마디 → 손목 마디 → 크게 부푼 손바닥(돌기가 돋았다, 아래는 귤빛) → 톱니 난 두 손가락
	for s: float in [-1.0, 1.0]:
		var sn := "l" if s < 0.0 else "r"
		var up := StringName("arm_upper_" + sn)
		var lo := StringName("arm_lower_" + sn)
		b.bone(up, &"root", Vector3(s * 0.2, 0.38, -0.5))
		b.bone(lo, up, Vector3(s * 0.38, 0.42, -0.82))
		var a0 := b.bone_pos(up)
		var a1 := b.bone_pos(lo)
		DesertModelKit.segment(b, Vector3(s * 0.12, 0.37, -0.42), a0, 0.045, 0.05, up, K.CHITIN, claw.darkened(0.3), claw_under, 10)
		DesertModelKit.segment(b, a0, a1, 0.058, 0.064, up, K.CHITIN, claw.darkened(0.2), claw_under, 12)
		var c := a1 + Vector3(s * 0.04, 0.0, -0.26)
		var palm: Array[RigBuilder.P] = [
			RigBuilder.pt(a1 + Vector3(0, 0, -0.02), 0.07, 0.06, lo),
			RigBuilder.pt(c + Vector3(0, 0, 0.12), 0.12, 0.085, lo),
			RigBuilder.pt(c, 0.13, 0.09, lo),
			RigBuilder.pt(c + Vector3(0, 0, -0.12), 0.1, 0.07, lo),
		]
		b.loft(palm, K.CHITIN, claw, claw_under, 16, 3, Vector3.UP)
		for k in 7:
			var p := c + Vector3((float(k % 3) - 1.0) * 0.05, 0.085, -0.1 + float(k) * 0.035)
			b.ellipsoid(p, Vector3(0.012, 0.01, 0.012), lo, K.CHITIN, claw.lightened(0.15), claw)
		var f0 := c + Vector3(-s * 0.04, 0.02, -0.18)
		var f1 := c + Vector3(s * 0.05, -0.02, -0.16)
		b.cone(f0, f0 + Vector3(-s * 0.03, 0.0, -0.3), 0.05, lo, K.CHITIN, claw, Vector3(-s * 0.02, 0, 0), 8, Color(0.16, 0.05, 0.03))
		b.cone(f1, f1 + Vector3(s * 0.0, -0.01, -0.25), 0.042, lo, K.CHITIN, claw, Vector3(s * 0.02, 0, 0), 8, Color(0.16, 0.05, 0.03))
		for k in 3:
			var tz := -0.06 - k * 0.07
			var tb := f0 + Vector3(s * 0.025, -0.01, tz)
			b.cone(tb, tb + Vector3(s * 0.03, -0.012, 0), 0.01, lo, K.HORN, claw_under, Vector3.ZERO, 3)
	# 걷는 다리 여섯(끝마디는 짙다)
	for k in 3:
		for s: float in [-1.0, 1.0]:
			var i := k * 2 + (0 if s < 0.0 else 1)
			var z := -0.3 + k * 0.17
			CrawlerModels._leg(b, i, Vector3(s * 0.2, 0.32, z), Vector3(s * 0.45, 0.46, z + (k - 1) * 0.06),
				Vector3(s * 0.62, 0.02, z + (k - 1) * 0.16), 0.032, 0.022, K.CHITIN, top.lerp(edge, 0.3), bottom, &"root",
				Color(0.12, 0.08, 0.05))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.03, -0.02)))
	b.socket(&"claw_l", &"arm_lower_l", Transform3D(Basis(), Vector3(-0.04, 0.0, -0.26)))
	b.socket(&"claw_r", &"arm_lower_r", Transform3D(Basis(), Vector3(0.04, 0.0, -0.26)))
	b.socket(&"tail", &"tail1", Transform3D(Basis(), Vector3(0, 0.0, 0.05)))
	return b


# --- 덩굴 아귀꽃: 땅속 알뿌리(약점, 핏줄이 비치는 자줏빛 덩이와 뿌리 덩굴), 마디진 덩굴 줄기와 잎,
# 끈끈이주걱처럼 두 장의 잎이 맞물린 꽃머리(가장자리에 긴 가시 털, 안쪽은 붉다), 바닥의 톱니 진 긴 잎 ---

static func snap_vine() -> RigBuilder:
	var b := RigBuilder.new()
	var green := Color(0.28, 0.42, 0.17)
	var dark := Color(0.13, 0.22, 0.09)
	var lip := Color(0.62, 0.14, 0.2)
	var inner := Color(0.9, 0.28, 0.3)
	var cilia := Color(0.72, 0.8, 0.46)
	b.pattern = SpeciesModels.mottle(0.12, 5.0)
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"body", &"root", Vector3(0, 0.25, 0))
	b.bone(&"stem1", &"body", Vector3(0, 0.45, 0))
	b.bone(&"stem2", &"stem1", Vector3(0, 0.95, -0.08))
	b.bone(&"stem3", &"stem2", Vector3(0, 1.4, -0.2))
	b.bone(&"head", &"stem3", Vector3(0, 1.65, -0.35))
	b.bone(&"jaw", &"head", Vector3(0, 1.62, -0.38))
	# 알뿌리(약점): 반쯤 땅에 묻힌 자줏빛 덩이, 세로 골과 붉은 핏줄, 땅으로 뻗은 뿌리 덩굴
	b.ellipsoid(Vector3(0, 0.22, 0), Vector3(0.34, 0.26, 0.34), &"body", K.SKIN, Color(0.48, 0.22, 0.36), Color(0.3, 0.14, 0.22), 18,
		Basis.IDENTITY,
		func(v: Vector3, _n: Vector3, c: Color) -> Color:
			var rib := 0.5 + 0.5 * cos(atan2(v.x, v.z) * 7.0)
			var vein := smoothstep(0.05, 0.0, absf(SpeciesModels.noise3(v * Vector3(8.0, 3.0, 8.0))))
			var col := c * (0.82 + 0.25 * rib)
			return Color(col.lerp(Color(0.75, 0.12, 0.18), vein * 0.6), c.a))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	for k in 7:
		var a := TAU * float(k) / 7.0 + rng.randf_range(-0.2, 0.2)
		var d := Vector3(sin(a), 0, cos(a))
		b.cone(d * 0.26 + Vector3.UP * 0.1, d * rng.randf_range(0.55, 0.75) + Vector3.UP * 0.01, 0.035, &"body", K.SKIN,
			Color(0.36, 0.2, 0.22), Vector3(0, 0.06, 0), 6, Color(0.22, 0.14, 0.1))
	# 줄기: 마디가 도드라진 덩굴, 마디마다 작은 잎
	var stem: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.4, 0), 0.1, 0.1, &"body"),
		RigBuilder.pt(Vector3(0, 0.8, -0.05), 0.075, 0.075, &"stem1"),
		RigBuilder.pt(Vector3(0, 1.2, -0.14), 0.066, 0.066, &"stem2"),
		RigBuilder.pt(Vector3(0, 1.55, -0.3), 0.062, 0.062, &"stem3"),
	]
	b.loft(stem, K.SKIN, green, dark, 12, 5, Vector3.FORWARD, true, true,
		func(v: Vector3, _n: Vector3, c: Color) -> Color:
			var stripe := 0.5 + 0.5 * sin(atan2(v.x, v.z + 0.1) * 6.0)
			return Color(c * (0.85 + 0.2 * stripe), c.a))
	var nodes: Array[Array] = [[Vector3(0, 0.78, -0.05), &"stem1", 1.0], [Vector3(0, 1.08, -0.11), &"stem2", -1.0],
		[Vector3(0, 1.38, -0.22), &"stem3", 1.0]]
	for nd: Array in nodes:
		var at: Vector3 = nd[0]
		var bone: StringName = nd[1]
		var sd: float = nd[2]
		b.ellipsoid(at, Vector3(0.085, 0.03, 0.085), bone, K.SKIN, green.darkened(0.1), dark)
		var leaf: Array[RigBuilder.P] = [
			RigBuilder.pt(at + Vector3(sd * 0.06, 0.0, 0), 0.015, 0.006, bone),
			RigBuilder.pt(at + Vector3(sd * 0.16, 0.05, 0.02), 0.06, 0.008, bone),
			RigBuilder.pt(at + Vector3(sd * 0.28, 0.04, 0.03), 0.045, 0.007, bone),
			RigBuilder.pt(at + Vector3(sd * 0.36, 0.0, 0.03), 0.008, 0.004, bone),
		]
		b.loft(leaf, K.SKIN_THIN, green.lightened(0.05), dark, 8, 3, Vector3.UP)
	# 바닥의 긴 잎 여섯: 가운데 잎맥이 옅고 가장자리가 톱니처럼 들쭉날쭉, 끝이 땅으로 처진다.
	for k in 6:
		var a := TAU * float(k) / 6.0 + 0.3
		var d := Vector3(sin(a), 0.0, cos(a))
		var side := Vector3(-d.z, 0, d.x)
		var blade: Array[RigBuilder.P] = [
			RigBuilder.pt(d * 0.22 + Vector3.UP * 0.12, 0.05, 0.012, &"root"),
			RigBuilder.pt(d * 0.45 + Vector3.UP * 0.17, 0.13, 0.014, &"root"),
			RigBuilder.pt(d * 0.72 + Vector3.UP * 0.12, 0.12, 0.012, &"root"),
			RigBuilder.pt(d * 0.95 + Vector3.UP * 0.04, 0.05, 0.008, &"root"),
			RigBuilder.pt(d * 1.05 + Vector3.UP * 0.01, 0.01, 0.004, &"root"),
		]
		b.loft(blade, K.SKIN_THIN, green.lerp(dark, 0.2), dark, 10, 3, Vector3.UP, true, true,
			func(v: Vector3, _n: Vector3, c: Color) -> Color:
				var across := absf((v - Vector3.ZERO).dot(side))
				var rib := smoothstep(0.015, 0.0, across)
				return Color(c.lerp(Color(0.6, 0.7, 0.36), rib * 0.6), c.a))
		for t in 4:
			for sg: float in [-1.0, 1.0]:
				var p := d * (0.4 + t * 0.15) + side * sg * (0.11 - t * 0.015) + Vector3.UP * (0.16 - t * 0.03)
				b.cone(p, p + side * sg * 0.04 + d * 0.02, 0.01, &"root", K.SKIN_THIN, dark, Vector3.ZERO, 3)
	# 꽃머리: 위·아래 두 잎(바깥은 초록에서 붉게, 안쪽은 붉은 살), 가장자리를 따라 깍지 끼듯 맞물리는 긴 가시 털
	var head_c := Vector3(0, 1.7, -0.5)
	var lobe_paint := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var to_rim := smoothstep(0.08, 0.22, Vector2(v.x, v.z - head_c.z).length())
		var col := green.lerp(lip, to_rim * 0.8)
		var spot := smoothstep(0.6, 0.75, SpeciesModels.noise3(v * 30.0))
		col = col.lerp(lip.darkened(0.3), spot * 0.4)
		return Color(col.lerp(c, smoothstep(0.2, -0.4, n.y * signf(v.y - head_c.y + 0.0001))), c.a)
	b.ellipsoid(head_c + Vector3(0, 0.075, 0), Vector3(0.23, 0.08, 0.27), &"head", K.SKIN, inner, inner, 16, Basis.IDENTITY, lobe_paint)
	b.ellipsoid(head_c + Vector3(0, -0.075, 0), Vector3(0.22, 0.075, 0.26), &"jaw", K.SKIN, inner, inner, 16, Basis.IDENTITY, lobe_paint)
	b.ellipsoid(head_c + Vector3(0, 0.0, 0.02), Vector3(0.17, 0.045, 0.2), &"jaw", K.WET_SKIN, inner, inner.darkened(0.3), 12)
	for i in 13:
		var a := lerpf(-1.45, 1.45, float(i) / 12.0)
		var out := Vector3(sin(a), 0, -cos(a))
		var rim := head_c + Vector3(sin(a) * 0.215, 0.0, -cos(a) * 0.255)
		b.cone(rim + Vector3(0, 0.035, 0), rim + out * 0.07 + Vector3(0, -0.1, 0), 0.012, &"head", K.HORN, cilia, out * 0.03, 5,
			Color(0.95, 0.9, 0.7))
		b.cone(rim + Vector3(0, -0.035, 0), rim + out * 0.07 + Vector3(0, 0.1, 0), 0.011, &"jaw", K.HORN, cilia, out * 0.03, 5,
			Color(0.95, 0.9, 0.7))
	# 안쪽의 짧은 송곳 이빨(입 안 깊숙이)
	for i in 5:
		var a := lerpf(-0.8, 0.8, float(i) / 4.0)
		var p := head_c + Vector3(sin(a) * 0.13, 0.03, -cos(a) * 0.16)
		b.cone(p, p + Vector3(0, -0.06, 0), 0.014, &"head", K.TEETH, Color(0.95, 0.92, 0.82), Vector3.ZERO, 5)
	# 꽃머리 뒤의 꽃잎(위장할 때 봉오리처럼 보인다)
	for k in 5:
		var a := TAU * float(k) / 5.0
		b.flap(head_c + Vector3(sin(a) * 0.16, cos(a) * 0.12, 0.18), Vector2(0.1, 0.2), 0.015, &"head", K.SKIN_THIN,
			Color(0.75, 0.25, 0.4).lerp(Color(0.9, 0.6, 0.2), float(k % 2) * 0.5), Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, 0.6))
	b.socket(&"head", &"head", Transform3D(Basis(), head_c - Vector3(0, 1.65, -0.35)))
	b.socket(&"bulb", &"body", Transform3D(Basis(), Vector3(0, -0.03, 0)))
	return b
