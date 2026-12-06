class_name WildModels
extends RefCounted
## 1지역 퍼시 외곽권의 새 종 모델(그늘 올빼미, 강 가재, 덩굴 아귀꽃).
## 좌표: 앞 = -Z, 위 = +Y, 원점 = 몸 아래 땅(m). 날짐승은 원점이 몸 가운데다(공중에 뜬다).

const K := CreatureMaterials.Kind


# --- 그늘 올빼미: 둥근 몸과 큰 머리, 얼굴 접시, 귀깃, 큰 노란 눈, 넓고 둥근 날개(소리 없이 난다) ---

static func gloom_owl() -> RigBuilder:
	var b := RigBuilder.new()
	var brown := Color(0.34, 0.28, 0.22)
	var pale := Color(0.72, 0.66, 0.56)
	var mot := SpeciesModels.mottle(0.2, 14.0)
	b.pattern = func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col: Color = mot.call(v, n, c)
		# 가슴의 세로 줄무늬
		var streak := smoothstep(0.6, 0.95, sin(v.x * 70.0)) * smoothstep(0.0, -0.6, n.z) * smoothstep(0.1, -0.1, v.y)
		return Color(col.lerp(brown.darkened(0.4), streak * 0.6), c.a)
	b.fur_length = 0.018
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"neck", &"root", Vector3(0, 0.16, -0.06))
	b.bone(&"head", &"neck", Vector3(0, 0.26, -0.1))
	b.bone(&"jaw", &"head", Vector3(0, 0.22, -0.24))
	b.bone(&"ear_l", &"head", Vector3(-0.08, 0.38, -0.14))
	b.bone(&"ear_r", &"head", Vector3(0.08, 0.38, -0.14))
	b.ellipsoid(Vector3(0, 0.0, 0.0), Vector3(0.18, 0.2, 0.26), &"root", K.FUR, brown, pale, 16)
	b.ellipsoid(Vector3(0, 0.27, -0.1), Vector3(0.16, 0.14, 0.13), &"head", K.FUR, brown, pale, 16)
	# 얼굴 접시(옅은 원판)와 큰 눈
	b.fur = 0.3
	b.ellipsoid(Vector3(0, 0.26, -0.2), Vector3(0.14, 0.12, 0.03), &"head", K.FUR_THIN, pale.lightened(0.1), pale, 16)
	b.fur = 0.0
	for s: float in [-1.0, 1.0]:
		b.eye(Vector3(s * 0.055, 0.28, -0.225), 0.035, &"head", Vector3(s * 0.15, 0.0, -1.0), Color(1.0, 0.75, 0.1),
			Color(0.1, 0.07, 0.04), 0.55, 0.9)
		# 귀깃
		b.fur = 0.5
		b.cone(Vector3(s * 0.08, 0.36, -0.13), Vector3(s * 0.11, 0.46, -0.12), 0.03, StringName("ear_" + ("l" if s < 0.0 else "r")),
			K.FUR_THIN, brown.darkened(0.2), Vector3.ZERO, 6)
		b.fur = 0.0
	b.cone(Vector3(0, 0.25, -0.23), Vector3(0, 0.2, -0.27), 0.018, &"jaw", K.HORN, Color(0.25, 0.22, 0.18), Vector3(0, 0, -0.01), 6)
	# 날개: 넓고 둥근 깃(끝이 짙은 줄무늬)
	for s: float in [-1.0, 1.0]:
		var sn := "l" if s < 0.0 else "r"
		var up := StringName("wing_upper_" + sn)
		var lo := StringName("wing_lower_" + sn)
		b.bone(up, &"root", Vector3(s * 0.15, 0.08, -0.05))
		b.bone(lo, up, Vector3(s * 0.55, 0.1, -0.02))
		b.fur = 0.4
		b.flap(Vector3(s * 0.36, 0.08, 0.04), Vector2(0.24, 0.26), 0.025, up, K.FUR_THIN, brown, Basis.IDENTITY)
		b.flap(Vector3(s * 0.76, 0.09, 0.08), Vector2(0.24, 0.24), 0.02, lo, K.FUR_THIN, brown.darkened(0.1), Basis.IDENTITY)
		for f in 4:
			b.flap(Vector3(s * 1.0, 0.09, -0.04 + f * 0.07), Vector2(0.12, 0.035), 0.01, lo, K.FUR_THIN,
				pale.darkened(0.25) if f % 2 == 0 else brown.darkened(0.3), Basis(Vector3.UP, s * (0.2 - f * 0.1)))
		b.fur = 0.0
		# 발톱
		var foot := Vector3(s * 0.06, -0.18, -0.02)
		for c: float in [-1.0, 0.0, 1.0]:
			b.cone(foot, foot + Vector3(c * 0.035, -0.05, -0.05), 0.012, &"root", K.HORN, Color(0.12, 0.1, 0.08), Vector3.ZERO, 4)
	b.flap(Vector3(0, -0.02, 0.3), Vector2(0.12, 0.12), 0.02, &"root", K.FUR_THIN, brown.darkened(0.15), Basis.IDENTITY)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.02, -0.06)))
	return b


# --- 강 가재: 짙은 청갈색 갑각, 붉은 큰 집게 둘, 다리 여섯, 부채 꼬리(약점은 꼬리 마디) ---

static func river_crayfish() -> RigBuilder:
	var b := RigBuilder.new()
	var top := Color(0.2, 0.22, 0.24)
	var bottom := Color(0.5, 0.42, 0.34)
	var claw := Color(0.55, 0.16, 0.1)
	b.pattern = SpeciesModels.mottle(0.12, 8.0)
	b.bone(&"root", &"", Vector3(0, 0.36, 0))
	b.bone(&"neck", &"root", Vector3(0, 0.38, -0.36))
	b.bone(&"head", &"neck", Vector3(0, 0.38, -0.52))
	b.bone(&"jaw", &"head", Vector3(0, 0.32, -0.62))
	b.bone(&"abdomen", &"root", Vector3(0, 0.36, 0.26))
	b.bone(&"tail1", &"abdomen", Vector3(0, 0.34, 0.55))
	b.bone(&"tail2", &"tail1", Vector3(0, 0.3, 0.82))
	b.bone(&"tail3", &"tail2", Vector3(0, 0.24, 1.05))
	# 머리가슴 갑각
	b.ellipsoid(Vector3(0, 0.4, -0.2), Vector3(0.26, 0.18, 0.4), &"root", K.CHITIN, top, bottom, 16)
	b.ellipsoid(Vector3(0, 0.38, -0.52), Vector3(0.14, 0.1, 0.14), &"head", K.CHITIN, top, bottom, 12)
	b.cone(Vector3(0, 0.42, -0.62), Vector3(0, 0.44, -0.76), 0.04, &"head", K.CHITIN, top, Vector3.ZERO, 6)
	for s: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(s * 0.07, 0.47, -0.6), Vector3(0.025, 0.025, 0.025), &"head", K.EYE, Color(0.05, 0.04, 0.03))
		b.cone(Vector3(s * 0.05, 0.42, -0.64), Vector3(s * 0.3, 0.6, -1.4), 0.012, &"head", K.CHITIN, bottom,
			Vector3(s * 0.1, 0.15, 0.0), 4)
	# 배 마디와 부채 꼬리
	var segs: Array[StringName] = [&"abdomen", &"tail1", &"tail2", &"tail3"]
	for i in 4:
		var z := 0.2 + i * 0.26
		var w := 0.22 - i * 0.03
		b.ellipsoid(Vector3(0, 0.36 - i * 0.03, z), Vector3(w, 0.12 - i * 0.015, 0.14), segs[i], K.CHITIN, top, bottom, 12)
	for f in 5:
		var a := lerpf(-0.8, 0.8, float(f) / 4.0)
		b.flap(Vector3(sin(a) * 0.12, 0.22, 1.18 + cos(a) * 0.08), Vector2(0.07, 0.12), 0.015, &"tail3", K.CHITIN,
			top.lerp(bottom, 0.3), Basis(Vector3.UP, a))
	# 큰 집게
	for s: float in [-1.0, 1.0]:
		var sn := "l" if s < 0.0 else "r"
		var up := StringName("arm_upper_" + sn)
		var lo := StringName("arm_lower_" + sn)
		b.bone(up, &"root", Vector3(s * 0.2, 0.38, -0.5))
		b.bone(lo, up, Vector3(s * 0.38, 0.42, -0.82))
		var a0 := b.bone_pos(up)
		var a1 := b.bone_pos(lo)
		var arm: Array[RigBuilder.P] = [
			RigBuilder.pt(a0, 0.06, 0.05, up),
			RigBuilder.pt(a0.lerp(a1, 0.5), 0.055, 0.05, up),
			RigBuilder.pt(a1, 0.07, 0.06, lo),
		]
		b.loft(arm, K.CHITIN, claw.darkened(0.3), bottom, 10, 3)
		var c := a1 + Vector3(s * 0.04, 0.0, -0.26)
		b.ellipsoid(c, Vector3(0.12, 0.08, 0.24), lo, K.CHITIN, claw, claw.darkened(0.35), 12)
		b.cone(c + Vector3(-s * 0.04, 0.02, -0.2), c + Vector3(-s * 0.06, 0.02, -0.46), 0.05, lo, K.CHITIN, claw,
			Vector3(-s * 0.02, 0, 0), 6, Color(0.2, 0.06, 0.04))
		b.cone(c + Vector3(s * 0.05, -0.02, -0.18), c + Vector3(s * 0.02, -0.02, -0.4), 0.04, lo, K.CHITIN, claw,
			Vector3(s * 0.02, 0, 0), 6, Color(0.2, 0.06, 0.04))
	# 걷는 다리 여섯
	for k in 3:
		for s: float in [-1.0, 1.0]:
			var i := k * 2 + (0 if s < 0.0 else 1)
			var z := -0.3 + k * 0.17
			CrawlerModels._leg(b, i, Vector3(s * 0.2, 0.32, z), Vector3(s * 0.45, 0.46, z + (k - 1) * 0.06),
				Vector3(s * 0.62, 0.02, z + (k - 1) * 0.16), 0.035, 0.025, K.CHITIN, top, bottom, &"root")
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.03, -0.02)))
	b.socket(&"claw_l", &"arm_lower_l", Transform3D(Basis(), Vector3(-0.04, 0.0, -0.26)))
	b.socket(&"claw_r", &"arm_lower_r", Transform3D(Basis(), Vector3(0.04, 0.0, -0.26)))
	b.socket(&"tail", &"tail1", Transform3D(Basis(), Vector3(0, 0.0, 0.05)))
	return b


# --- 덩굴 아귀꽃: 땅속 알뿌리(약점), 굵은 덩굴 줄기, 이빨 달린 두 입술의 꽃머리, 바닥의 넓은 잎 ---

static func snap_vine() -> RigBuilder:
	var b := RigBuilder.new()
	var green := Color(0.24, 0.36, 0.16)
	var dark := Color(0.14, 0.22, 0.1)
	var lip := Color(0.55, 0.12, 0.22)
	var inner := Color(0.85, 0.3, 0.32)
	b.pattern = SpeciesModels.mottle(0.12, 5.0)
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"body", &"root", Vector3(0, 0.25, 0))
	b.bone(&"stem1", &"body", Vector3(0, 0.45, 0))
	b.bone(&"stem2", &"stem1", Vector3(0, 0.95, -0.08))
	b.bone(&"stem3", &"stem2", Vector3(0, 1.4, -0.2))
	b.bone(&"head", &"stem3", Vector3(0, 1.65, -0.35))
	b.bone(&"jaw", &"head", Vector3(0, 1.62, -0.38))
	# 알뿌리(약점): 반쯤 땅에 묻힌 자줏빛 덩이
	b.ellipsoid(Vector3(0, 0.22, 0), Vector3(0.34, 0.26, 0.34), &"body", K.SKIN, Color(0.45, 0.22, 0.35), Color(0.3, 0.15, 0.22), 16)
	# 줄기
	var stem: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.4, 0), 0.1, 0.1, &"body"),
		RigBuilder.pt(Vector3(0, 0.8, -0.05), 0.075, 0.075, &"stem1"),
		RigBuilder.pt(Vector3(0, 1.2, -0.14), 0.065, 0.065, &"stem2"),
		RigBuilder.pt(Vector3(0, 1.55, -0.3), 0.06, 0.06, &"stem3"),
	]
	b.loft(stem, K.SKIN, green, dark, 10, 4, Vector3.FORWARD)
	# 바닥의 넓은 잎 여섯
	for k in 6:
		var a := TAU * float(k) / 6.0 + 0.3
		var dir := Vector3(sin(a), 0.0, cos(a))
		b.flap(dir * 0.55 + Vector3.UP * 0.08, Vector2(0.22, 0.42), 0.02, &"root", K.SKIN_THIN, green.lerp(dark, 0.3),
			Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.25))
	# 꽃머리: 위·아래 두 입술(가장자리에 가시 이빨), 안쪽은 붉다.
	var head_c := Vector3(0, 1.7, -0.5)
	b.ellipsoid(head_c + Vector3(0, 0.08, 0), Vector3(0.22, 0.09, 0.26), &"head", K.SKIN, lip, inner, 14)
	b.ellipsoid(head_c + Vector3(0, -0.08, 0), Vector3(0.21, 0.08, 0.25), &"jaw", K.SKIN, lip.darkened(0.15), inner, 14)
	b.ellipsoid(head_c + Vector3(0, 0.0, 0.02), Vector3(0.17, 0.05, 0.2), &"jaw", K.WET_SKIN, inner, inner.darkened(0.3), 12)
	for i in 9:
		var a := lerpf(-1.3, 1.3, float(i) / 8.0)
		var rim := head_c + Vector3(sin(a) * 0.21, 0.0, -cos(a) * 0.24)
		b.cone(rim + Vector3(0, 0.04, 0), rim + Vector3(0, -0.06, 0) + Vector3(sin(a), 0, -cos(a)) * 0.03, 0.018, &"head",
			K.TEETH, Color(0.92, 0.9, 0.78), Vector3.ZERO, 5)
		b.cone(rim + Vector3(0, -0.04, 0), rim + Vector3(0, 0.06, 0) + Vector3(sin(a), 0, -cos(a)) * 0.03, 0.016, &"jaw",
			K.TEETH, Color(0.92, 0.9, 0.78), Vector3.ZERO, 5)
	# 꽃머리 뒤의 꽃잎(위장할 때 봉오리처럼 보인다)
	for k in 5:
		var a := TAU * float(k) / 5.0
		b.flap(head_c + Vector3(sin(a) * 0.16, cos(a) * 0.12, 0.18), Vector2(0.1, 0.2), 0.015, &"head", K.SKIN_THIN,
			Color(0.75, 0.25, 0.4).lerp(Color(0.9, 0.6, 0.2), float(k % 2) * 0.5), Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, 0.6))
	b.socket(&"head", &"head", Transform3D(Basis(), head_c - Vector3(0, 1.65, -0.35)))
	b.socket(&"bulb", &"body", Transform3D(Basis(), Vector3(0, -0.03, 0)))
	return b
