class_name CityModels
extends RefCounted
## 4지역 포르스 시티의 로봇 모델(RigBuilder로 만든 절차적 모델, SpeciesModels가 찾는다). 적은 모두 로봇이다.
## 좌표: 앞 = -Z, 위 = +Y, 원점 = 몸 아래 땅(m). 드론은 원점이 몸 가운데다(공중에 뜬다).
## 재질: 칠한 금속 판(ALLOY, 판 이음 홈과 나사), 녹슨 쇠·관절(METAL), 고무(LEATHER), 빛나는 눈·전지·회로(GLOW).
## 판은 평평한 면의 상자(box)로, 팔다리 관절은 둥근 관(segment)으로 만든다. 색은 정점 색(sRGB)이다.
## - 「오)?,<류]난 로#@봇」: 칠이 벗겨진 흰 사람 모양 로봇, 깨진 머리 회로(초록빛, 약점), 끊어진 안테나, 늘어진 전선
## - 로봇 거미: 검푸른 몸통, 여섯 개의 붉은 눈, 등에 맨 파란 전지 통(약점), 가는 금속 다리 여덟
## - 감시 드론: 흰 원반 몸, 아래로 달린 큰 카메라 눈(약점), 네 팔 끝의 회전 날개, 빨강·파랑 경광등
## - 파수 포탑: 길바닥 덮개 속 노란 기둥 위의 회전 포대, 앞 장갑 덮개, 두 총열, 등의 냉각 핀(약점, 주황 열빛)
## - 경비 로봇: 남색 장갑의 키 큰 로봇, 머리의 경광등, 왼팔 방패(장갑), 오른손 전기봉, 등 배터리(약점)
## - 고철 거인: 차 문·드럼통·타이어·파이프가 엉겨 붙은 거인, 가슴의 파란 자석 코어(약점)
## - 황금 배달 로봇: 네 바퀴 금빛 상자 몸, 위에 실은 금빛 택배 상자(짐칸, 약점), 귀여운 두 눈
## - 파멸된 로봇(보스): 무릎 꿇고 무너진 거대 로봇, 떨어져 나간 왼팔, 금 간 가슴 속 붉은 「멈춘 심장」(약점)

const K := CreatureMaterials.Kind
const IDS: Array[StringName] = [&"glitch_robot", &"robot_spider", &"patrol_drone", &"sentry_turret", &"guard_robot",
	&"scrap_golem", &"gold_courier", &"ruined_robot"]


static func has_model(id: StringName) -> bool:
	return IDS.has(id)


static func build(id: StringName) -> RigBuilder:
	match id:
		&"glitch_robot":
			return glitch_robot()
		&"robot_spider":
			return robot_spider()
		&"patrol_drone":
			return patrol_drone()
		&"sentry_turret":
			return sentry_turret()
		&"guard_robot":
			return guard_robot()
		&"scrap_golem":
			return scrap_golem()
		&"gold_courier":
			return gold_courier()
		&"ruined_robot":
			return ruined_robot()
	return null


# --- 부품 ---

## 평평한 면의 상자(한 뼈에 붙는다). 금속 판·장갑·덮개처럼 모서리가 곧은 부품.
static func box(b: RigBuilder, center: Vector3, size: Vector3, bone_name: StringName, kind: int, col: Color,
		basis := Basis.IDENTITY, bottom := Color(0, 0, 0, 0)) -> void:
	var s: RigBuilder.Surf = b._surf(kind)
	var bi := b.bone_index(bone_name)
	var h := size * 0.5
	var bot := bottom if bottom.a > 0.0 else col.darkened(0.22)
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for a in 3:
		for sgn: float in [-1.0, 1.0]:
			var n := axes[a] * sgn
			var u := axes[(a + 1) % 3]
			var v := axes[(a + 2) % 3]
			var wn := (basis * n).normalized()
			var base := s.verts.size()
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := center + basis * (n * h[a] + u * h[(a + 1) % 3] * c.x + v * h[(a + 2) % 3] * c.y)
				s.verts.append(p)
				s.normals.append(wn)
				s.colors.append(b._shade(p, wn, col, bot, Callable(), kind))
				b._add_weights(s, bi, bi, 0.0)
			b._tri_out(s, base, base + 1, base + 2)
			b._tri_out(s, base, base + 2, base + 3)


## 둥근 관(a에서 bb까지, 끝은 둥글게): 관절·총열·파이프
static func tube(b: RigBuilder, a: Vector3, bb: Vector3, r0: float, r1: float, bone_name: StringName, kind: int, col: Color,
		sides: int = 10) -> void:
	var pts: Array[RigBuilder.P] = [
		RigBuilder.pt(a, r0, r0, bone_name),
		RigBuilder.pt(a.lerp(bb, 0.5), (r0 + r1) * 0.5, (r0 + r1) * 0.5, bone_name),
		RigBuilder.pt(bb, r1, r1, bone_name),
	]
	var axis := (bb - a).normalized()
	var up := Vector3.UP if absf(axis.y) < 0.9 else Vector3.BACK
	b.loft(pts, kind, col, col.darkened(0.2), sides, 2, up, true, true)


## 빛나는 작은 공(눈·표시등·회로)
static func light(b: RigBuilder, center: Vector3, r: float, bone_name: StringName, col: Color) -> void:
	b.ellipsoid(center, Vector3(r, r, r), bone_name, K.GLOW, col, col, 10)


## 칠이 벗겨지고 녹이 흐른 얼룩(로봇 공통 무늬): 아래쪽일수록 때가 끼고, 군데군데 그을음이 있다.
static func grime(amount: float, rust: Color = Color(0.45, 0.28, 0.16)) -> Callable:
	return func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var n1 := SpeciesModels.noise3(v * 6.0 + Vector3(3, 9, 1))
		var n2 := SpeciesModels.noise3(v * 2.3 + Vector3(7, 1, 5))
		var col := c.lerp(rust, smoothstep(0.25, 0.6, n1) * amount)
		col = col.lerp(col.darkened(0.5), smoothstep(0.35, 0.65, n2) * amount * 0.6)
		return Color(col, c.a)


## 사람 모양 로봇의 뼈대(BIPED 동작기의 뼈 이름). s는 크기 배율.
static func biped_bones(b: RigBuilder, s: float) -> void:
	var P := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) * s
	b.bone(&"root", &"", P.call(0, 0.95, 0))
	b.bone(&"spine", &"root", P.call(0, 1.05, 0))
	b.bone(&"chest", &"spine", P.call(0, 1.3, 0))
	b.bone(&"neck", &"chest", P.call(0, 1.52, 0))
	b.bone(&"head", &"neck", P.call(0, 1.62, 0))
	b.bone(&"jaw", &"head", P.call(0, 1.56, -0.1))
	b.bone(&"ear_l", &"head", P.call(-0.11, 1.8, 0.0))
	b.bone(&"ear_r", &"head", P.call(0.11, 1.8, 0.0))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.bone(StringName("arm_upper_" + sn), &"chest", P.call(side * 0.29, 1.45, 0))
		b.bone(StringName("arm_lower_" + sn), StringName("arm_upper_" + sn), P.call(side * 0.33, 1.15, 0))
		b.bone(StringName("hand_" + sn), StringName("arm_lower_" + sn), P.call(side * 0.34, 0.88, -0.03))
		b.bone(StringName("leg_upper_" + sn), &"root", P.call(side * 0.13, 0.92, 0))
		b.bone(StringName("leg_lower_" + sn), StringName("leg_upper_" + sn), P.call(side * 0.14, 0.5, 0.02))
		b.bone(StringName("foot_" + sn), StringName("leg_lower_" + sn), P.call(side * 0.14, 0.08, 0))


## 사람 모양 로봇의 팔다리(관절은 둥근 공, 마디는 관, 손발은 상자)
static func biped_limbs(b: RigBuilder, s: float, plate: Color, joint: Color, limb_r: float) -> void:
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		tube(b, b.bone_pos(au), b.bone_pos(al), limb_r * s, limb_r * 0.9 * s, au, K.ALLOY, plate)
		tube(b, b.bone_pos(al), b.bone_pos(hd), limb_r * 0.9 * s, limb_r * 0.75 * s, al, K.ALLOY, plate.darkened(0.06))
		for j: StringName in [au, al]:
			b.ellipsoid(b.bone_pos(j), Vector3.ONE * limb_r * 1.15 * s, j, K.METAL, joint, joint.darkened(0.2), 10)
		box(b, b.bone_pos(hd) + Vector3(0, -0.06, -0.01) * s, Vector3(0.08, 0.12, 0.07) * s, hd, K.METAL, joint)
		tube(b, b.bone_pos(lu), b.bone_pos(ll), limb_r * 1.25 * s, limb_r * 1.05 * s, lu, K.ALLOY, plate)
		tube(b, b.bone_pos(ll), b.bone_pos(ft), limb_r * 1.05 * s, limb_r * 0.85 * s, ll, K.ALLOY, plate.darkened(0.08))
		b.ellipsoid(b.bone_pos(ll), Vector3.ONE * limb_r * 1.3 * s, ll, K.METAL, joint, joint.darkened(0.2), 10)
		box(b, b.bone_pos(ft) + Vector3(0, -0.02, -0.05) * s, Vector3(0.13, 0.07, 0.26) * s, ft, K.ALLOY, plate.darkened(0.15))


# --- 「오)?,<류]난 로#@봇」 ---

## 칠이 벗겨진 흰 사람 모양 로봇. 주황 경고 줄무늬 가슴판, 한쪽만 켜진 눈, 깨져 드러난 머리 회로(약점),
## 한쪽이 부러진 안테나, 가슴 틈으로 늘어진 빨강·노랑 전선.
static func glitch_robot() -> RigBuilder:
	var s := 1.0
	var b := RigBuilder.new()
	b.fur = 0.0
	var white := Color(0.8, 0.79, 0.74)
	var steel := Color(0.42, 0.43, 0.45)
	var dark := Color(0.13, 0.13, 0.14)
	var orange := Color(0.92, 0.46, 0.12)
	b.pattern = grime(0.55)
	biped_bones(b, s)
	# 골반·드러난 등뼈·몸통
	box(b, Vector3(0, 0.95, 0), Vector3(0.34, 0.18, 0.24), &"root", K.ALLOY, steel)
	tube(b, Vector3(0, 0.98, 0.02), Vector3(0, 1.16, 0.02), 0.07, 0.07, &"spine", K.METAL, dark, 8)
	box(b, Vector3(0, 1.32, 0), Vector3(0.5, 0.42, 0.3), &"chest", K.ALLOY, white)
	# 찌그러진 가슴판(주황 줄무늬)과 등의 배전함
	box(b, Vector3(0.02, 1.3, -0.165), Vector3(0.36, 0.26, 0.04), &"chest", K.ALLOY, orange, Basis(Vector3.BACK, 0.08))
	box(b, Vector3(0, 1.34, 0.18), Vector3(0.3, 0.26, 0.08), &"chest", K.METAL, steel)
	box(b, Vector3(0, 1.21, -0.17), Vector3(0.38, 0.03, 0.03), &"chest", K.METAL, dark)
	# 어깨 덮개
	for side: float in [-1.0, 1.0]:
		box(b, Vector3(side * 0.3, 1.5, 0), Vector3(0.18, 0.1, 0.22), &"chest", K.ALLOY, white, Basis(Vector3.BACK, side * -0.3))
	# 늘어진 전선(빨강·노랑) — 가슴 아래 틈에서
	for k in 3:
		var x := -0.1 + k * 0.08
		var col := [Color(0.85, 0.12, 0.1), Color(0.95, 0.8, 0.15), Color(0.2, 0.4, 0.9)][k] as Color
		b.cone(Vector3(x, 1.13, -0.12), Vector3(x + 0.04 * (k - 1), 0.96 - k * 0.04, -0.17), 0.014, &"chest", K.LEATHER, col,
			Vector3(0, 0, -0.03), 6)
	# 목과 머리: 네모 머리, 가는 눈 띠, 한쪽 눈만 켜졌다. 오른쪽 위 덮개가 떨어져 회로가 드러났다.
	tube(b, Vector3(0, 1.5, 0), Vector3(0, 1.6, 0), 0.05, 0.05, &"neck", K.METAL, dark, 8)
	box(b, Vector3(-0.03, 1.7, -0.01), Vector3(0.26, 0.26, 0.28), &"head", K.ALLOY, white)
	box(b, Vector3(0.1, 1.66, -0.01), Vector3(0.08, 0.18, 0.28), &"head", K.ALLOY, white.darkened(0.1))
	box(b, Vector3(0, 1.71, -0.152), Vector3(0.24, 0.07, 0.02), &"head", K.METAL, dark)
	light(b, Vector3(-0.06, 1.71, -0.165), 0.028, &"head", Color(0.35, 0.95, 1.0))
	b.ellipsoid(Vector3(0.06, 1.71, -0.163), Vector3(0.026, 0.026, 0.01), &"head", K.METAL, Color(0.06, 0.05, 0.05))
	# 깨진 머리 회로(약점): 초록 회로판과 지직이는 빛
	box(b, Vector3(0.1, 1.82, -0.01), Vector3(0.1, 0.03, 0.2), &"head", K.GLOW, Color(0.2, 0.75, 0.35))
	for k in 4:
		light(b, Vector3(0.07 + 0.02 * (k % 2), 1.845, -0.07 + k * 0.045), 0.012, &"head", Color(0.6, 1.0, 0.5))
	box(b, Vector3(0, 1.58, -0.11), Vector3(0.2, 0.06, 0.12), &"jaw", K.ALLOY, steel)
	# 안테나: 왼쪽은 길게 휘었고 오른쪽은 부러졌다.
	b.cone(Vector3(-0.1, 1.82, 0.02), Vector3(-0.15, 2.08, 0.05), 0.012, &"ear_l", K.METAL, dark, Vector3(-0.03, 0, 0), 6)
	light(b, Vector3(-0.15, 2.08, 0.05), 0.02, &"ear_l", Color(1.0, 0.3, 0.2))
	b.cone(Vector3(0.1, 1.82, 0.02), Vector3(0.13, 1.9, 0.02), 0.014, &"ear_r", K.METAL, dark, Vector3.ZERO, 6)
	biped_limbs(b, s, white, steel, 0.065)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(-0.03, 0.08, -0.01)))
	b.socket(&"circuit", &"head", Transform3D(Basis(), Vector3(0.09, 0.2, -0.01)))
	b.socket(&"hand_r", &"hand_r", Transform3D(Basis(), Vector3(0, -0.06, 0)))
	return b


# --- 로봇 거미 ---

## 개만 한 거미 로봇: 검푸른 몸통, 붉은 눈 여섯, 집게 턱, 등에 맨 파란 전지 통(약점), 가는 금속 다리 여덟.
static func robot_spider() -> RigBuilder:
	var b := RigBuilder.new()
	b.fur = 0.0
	var shell := Color(0.17, 0.2, 0.25)
	var steel := Color(0.5, 0.52, 0.56)
	b.pattern = grime(0.3, Color(0.3, 0.22, 0.16))
	b.bone(&"root", &"", Vector3(0, 0.45, 0))
	b.bone(&"chest", &"root", Vector3(0, 0.45, -0.12))
	b.bone(&"abdomen", &"root", Vector3(0, 0.5, 0.28))
	b.bone(&"neck", &"chest", Vector3(0, 0.46, -0.3))
	b.bone(&"head", &"neck", Vector3(0, 0.45, -0.38))
	b.bone(&"jaw", &"head", Vector3(0, 0.38, -0.46))
	# 몸통: 납작한 팔각 판 두 겹
	b.ellipsoid(Vector3(0, 0.46, -0.1), Vector3(0.26, 0.11, 0.24), &"chest", K.ALLOY, shell.lightened(0.08), shell, 12)
	box(b, Vector3(0, 0.55, -0.1), Vector3(0.3, 0.04, 0.3), &"chest", K.ALLOY, shell.lightened(0.12), Basis(Vector3.UP, PI * 0.25))
	# 등의 전지 통(약점): 둥근 통에 파랗게 빛나는 띠 셋, 위의 단자
	tube(b, Vector3(0, 0.52, 0.06), Vector3(0, 0.6, 0.52), 0.16, 0.15, &"abdomen", K.ALLOY, shell, 14)
	for k in 3:
		var at := Vector3(0, 0.52, 0.06).lerp(Vector3(0, 0.6, 0.52), 0.25 + k * 0.25)
		tube(b, at - Vector3(0, 0.005, 0.015), at + Vector3(0, 0.005, 0.015), 0.165, 0.165, &"abdomen", K.GLOW,
			Color(0.3, 0.85, 1.0), 14)
	box(b, Vector3(0, 0.74, 0.3), Vector3(0.08, 0.05, 0.08), &"abdomen", K.METAL, steel)
	# 머리: 납작한 상자, 붉은 눈 여섯(두 줄), 집게 턱
	box(b, Vector3(0, 0.46, -0.38), Vector3(0.2, 0.12, 0.14), &"head", K.ALLOY, shell.lightened(0.05))
	for k in 6:
		var row := k / 3
		var col := (k % 3) - 1
		light(b, Vector3(col * 0.055, 0.49 - row * 0.04, -0.455), 0.018 if col == 0 else 0.014, &"head", Color(1.0, 0.12, 0.08))
	for side: float in [-1.0, 1.0]:
		b.cone(Vector3(side * 0.05, 0.42, -0.45), Vector3(side * 0.02, 0.36, -0.56), 0.022, &"jaw", K.METAL, steel,
			Vector3(-side * 0.02, 0, 0), 6)
	# 다리 여덟(가는 금속 관, 끝은 주황 발톱)
	var angles := [-60.0, -25.0, 15.0, 50.0]
	var i := 0
	for k in 4:
		for side: float in [-1.0, 1.0]:
			var a := deg_to_rad(float(angles[k]))
			var outv := Vector3(side * cos(a), 0, sin(a))
			var hip := Vector3(side * 0.14, 0.46, -0.2 + 0.1 * k)
			var knee := hip + outv * 0.45 + Vector3(0, 0.3, 0)
			var foot := hip + outv * 0.9 + Vector3(0, -0.46, 0)
			CrawlerModels._leg(b, i, hip, knee, foot, 0.03, 0.022, K.METAL, steel, steel.darkened(0.3), &"chest",
				Color(0.9, 0.45, 0.1))
			i += 1
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.01, -0.05)))
	b.socket(&"battery", &"abdomen", Transform3D(Basis(), Vector3(0, 0.08, 0.02)))
	b.socket(&"mouth", &"jaw", Transform3D(Basis(), Vector3(0, -0.04, -0.06)))
	return b


# --- 감시 드론 ---

## 흰 원반 몸과 아래로 달린 큰 카메라 눈(약점), 네 팔 끝의 회전 날개, 아래쪽 빨강·파랑 경광등. 원점은 몸 가운데.
static func patrol_drone() -> RigBuilder:
	var b := RigBuilder.new()
	b.fur = 0.0
	var white := Color(0.86, 0.87, 0.88)
	var dark := Color(0.12, 0.13, 0.15)
	var cyan := Color(0.3, 0.9, 1.0)
	b.pattern = grime(0.2)
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"head", &"root", Vector3(0, -0.06, -0.16))
	b.bone(&"jaw", &"head", Vector3(0, -0.1, -0.2))
	b.bone(&"ear_l", &"root", Vector3(-0.1, 0.1, 0.1))
	b.bone(&"ear_r", &"root", Vector3(0.1, 0.1, 0.1))
	b.bone(&"wing_upper_l", &"root", Vector3(-0.16, 0.0, 0.0))
	b.bone(&"wing_upper_r", &"root", Vector3(0.16, 0.0, 0.0))
	b.bone(&"wing_lower_l", &"wing_upper_l", Vector3(-0.3, 0.02, 0.0))
	b.bone(&"wing_lower_r", &"wing_upper_r", Vector3(0.3, 0.02, 0.0))
	# 몸: 납작한 원반 두 겹과 가운데 띠의 파란 빛
	b.ellipsoid(Vector3(0, 0.02, 0), Vector3(0.28, 0.08, 0.3), &"root", K.ALLOY, white, white.darkened(0.25), 18)
	b.ellipsoid(Vector3(0, 0.08, 0.02), Vector3(0.16, 0.06, 0.18), &"root", K.ALLOY, white.lightened(0.05), white, 14)
	tube(b, Vector3(0, 0.0, -0.005), Vector3(0, 0.005, 0.005), 0.285, 0.285, &"root", K.GLOW, cyan, 20)
	# 카메라 눈(약점): 검은 공에 큰 렌즈, 렌즈 둘레의 붉은 고리
	b.ellipsoid(Vector3(0, -0.07, -0.17), Vector3(0.11, 0.1, 0.11), &"head", K.METAL, dark, dark, 14)
	b.eye(Vector3(0, -0.075, -0.26), 0.055, &"head", Vector3(0, -0.15, -1.0), Color(0.25, 0.55, 1.0), Color(0.05, 0.05, 0.06), 0.45,
		0.9)
	tube(b, Vector3(0, -0.075, -0.255), Vector3(0, -0.075, -0.245), 0.07, 0.07, &"head", K.GLOW, Color(1.0, 0.2, 0.15), 16)
	# 네 팔과 회전 날개(앞뒤 둘씩, 양쪽 팔 뼈에 붙는다)
	for side: float in [-1.0, 1.0]:
		var arm := StringName("wing_upper_" + ("l" if side < 0.0 else "r"))
		var tip := StringName("wing_lower_" + ("l" if side < 0.0 else "r"))
		for fz: float in [-1.0, 1.0]:
			var end := Vector3(side * 0.42, 0.04, fz * 0.3)
			tube(b, Vector3(side * 0.12, 0.02, fz * 0.08), end, 0.025, 0.02, arm, K.ALLOY, white.darkened(0.1), 8)
			tube(b, end - Vector3(0, 0.04, 0), end + Vector3(0, 0.04, 0), 0.04, 0.04, tip, K.METAL, dark, 10)
			# 날개: 얇은 판 두 장(빠르게 돌아 흐릿하다)
			for k in 2:
				var basis := Basis(Vector3.UP, k * PI * 0.5 + 0.3)
				b.ellipsoid(end + Vector3(0, 0.06, 0), Vector3(0.18, 0.006, 0.025), tip, K.METAL, dark.lightened(0.15),
					dark, 8, basis)
	# 아래의 경광등(빨강·파랑)과 안테나
	light(b, Vector3(-0.06, -0.06, 0.14), 0.03, &"root", Color(1.0, 0.15, 0.12))
	light(b, Vector3(0.06, -0.06, 0.14), 0.03, &"root", Color(0.2, 0.4, 1.0))
	b.cone(Vector3(-0.08, 0.1, 0.12), Vector3(-0.1, 0.3, 0.16), 0.01, &"ear_l", K.METAL, dark, Vector3.ZERO, 5)
	b.cone(Vector3(0.08, 0.1, 0.12), Vector3(0.1, 0.24, 0.16), 0.01, &"ear_r", K.METAL, dark, Vector3.ZERO, 5)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0, -0.02)))
	b.socket(&"lens", &"head", Transform3D(Basis(), Vector3(0, -0.015, -0.1)))
	b.socket(&"mouth", &"head", Transform3D(Basis(), Vector3(0, -0.02, -0.12)))
	return b


# --- 파수 포탑 ---

## 길바닥 덮개(맨홀) 속의 노랑·검정 기둥 위에 회전 포대가 앉아 있다. 앞의 장갑 덮개, 두 총열, 붉은 감지 눈,
## 등의 냉각 핀(약점: 핀 사이로 주황 열빛이 샌다). 숨어 있을 때는 기둥이 땅속으로 내려가 덮개만 보인다(SentryTurret).
static func sentry_turret() -> RigBuilder:
	var b := RigBuilder.new()
	b.fur = 0.0
	var grey := Color(0.3, 0.32, 0.35)
	var dark := Color(0.12, 0.12, 0.13)
	var yellow := Color(0.95, 0.75, 0.12)
	b.pattern = grime(0.35)
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"column", &"root", Vector3(0, 0.5, 0))
	b.bone(&"turret", &"column", Vector3(0, 1.0, 0))
	b.bone(&"barrel", &"turret", Vector3(0, 1.05, -0.35))
	# 덮개 테(땅에 남는다)와 노랑·검정 줄무늬 기둥
	tube(b, Vector3(0, -0.04, 0), Vector3(0, 0.06, 0), 0.78, 0.78, &"root", K.METAL, dark, 20)
	var stripes := func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var band := 1.0 if fposmod(v.y * 6.0 + atan2(v.x, v.z) * 0.5, 1.0) >= 0.5 else 0.0
		return Color(c.lerp(dark, band), c.a)
	b.loft([RigBuilder.pt(Vector3(0, 0.05, 0), 0.3, 0.3, &"column"), RigBuilder.pt(Vector3(0, 0.85, 0), 0.28, 0.28, &"column")]
		as Array[RigBuilder.P], K.ALLOY, yellow, yellow.darkened(0.2), 16, 2, Vector3.BACK, true, true, stripes)
	# 포대
	box(b, Vector3(0, 1.05, 0.05), Vector3(0.78, 0.44, 0.68), &"turret", K.ALLOY, grey)
	box(b, Vector3(0, 1.3, 0.05), Vector3(0.6, 0.08, 0.5), &"turret", K.ALLOY, grey.lightened(0.08))
	# 앞 장갑 덮개(총알이 튕긴다)
	box(b, Vector3(0, 1.05, -0.32), Vector3(0.86, 0.54, 0.07), &"turret", K.ALLOY, grey.darkened(0.15), Basis(Vector3.RIGHT, -0.12))
	box(b, Vector3(0, 1.05, -0.365), Vector3(0.86, 0.06, 0.02), &"turret", K.ALLOY, yellow)
	light(b, Vector3(0, 1.24, -0.37), 0.035, &"turret", Color(1.0, 0.1, 0.08))
	# 두 총열
	for side: float in [-1.0, 1.0]:
		tube(b, Vector3(side * 0.13, 1.03, -0.36), Vector3(side * 0.13, 1.03, -0.98), 0.05, 0.045, &"barrel", K.METAL, dark, 10)
		tube(b, Vector3(side * 0.13, 1.03, -0.94), Vector3(side * 0.13, 1.03, -1.0), 0.065, 0.065, &"barrel", K.METAL, dark, 10)
	# 등의 냉각 핀(약점)과 핀 사이의 열빛
	for k in 6:
		box(b, Vector3(-0.2 + k * 0.08, 1.05, 0.44), Vector3(0.02, 0.36, 0.16), &"turret", K.METAL, Color(0.6, 0.62, 0.64))
	box(b, Vector3(0, 1.05, 0.42), Vector3(0.46, 0.3, 0.06), &"turret", K.GLOW, Color(1.0, 0.45, 0.12))
	b.socket(&"turret", &"turret", Transform3D(Basis(), Vector3(0, 0.05, 0.05)))
	b.socket(&"shield", &"turret", Transform3D(Basis(), Vector3(0, 0.05, -0.36)))
	b.socket(&"fins", &"turret", Transform3D(Basis(), Vector3(0, 0.05, 0.46)))
	b.socket(&"muzzle", &"barrel", Transform3D(Basis(), Vector3(0, -0.02, -0.65)))
	return b


# --- 경비 로봇 ---

## 남색 장갑의 키 큰(약 2.1m) 경비 로봇. 머리 위 빨강·파랑 경광등, 노란 눈 띠, 가슴의 별 배지,
## 왼팔에 붙인 큰 방패(장갑), 오른손 전기봉(끝이 파랗게 빛난다), 등의 배터리 통(약점, 초록 표시등).
static func guard_robot() -> RigBuilder:
	var s := 1.2
	var b := RigBuilder.new()
	b.fur = 0.0
	var navy := Color(0.14, 0.19, 0.33)
	var steel := Color(0.38, 0.4, 0.44)
	var white := Color(0.86, 0.87, 0.88)
	var dark := Color(0.1, 0.1, 0.12)
	b.pattern = grime(0.18)
	biped_bones(b, s)
	var P := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) * s
	box(b, P.call(0, 0.95, 0), Vector3(0.4, 0.2, 0.28) * s, &"root", K.ALLOY, steel)
	tube(b, P.call(0, 0.98, 0), P.call(0, 1.16, 0), 0.1 * s, 0.11 * s, &"spine", K.METAL, dark, 10)
	box(b, P.call(0, 1.33, 0), Vector3(0.58, 0.46, 0.34) * s, &"chest", K.ALLOY, navy)
	box(b, P.call(0, 1.4, -0.175), Vector3(0.5, 0.06, 0.02) * s, &"chest", K.ALLOY, white)
	light(b, P.call(-0.14, 1.28, -0.18), 0.035 * s, &"chest", Color(1.0, 0.82, 0.3))
	for side: float in [-1.0, 1.0]:
		box(b, P.call(side * 0.34, 1.52, 0), Vector3(0.22, 0.13, 0.28) * s, &"chest", K.ALLOY, navy.lightened(0.06),
			Basis(Vector3.BACK, side * -0.25))
	# 등의 배터리 통(약점)
	box(b, P.call(0, 1.36, 0.22), Vector3(0.32, 0.36, 0.12) * s, &"chest", K.ALLOY, steel.darkened(0.2))
	for k in 3:
		light(b, P.call(-0.08 + k * 0.08, 1.46, 0.285), 0.02 * s, &"chest", Color(0.3, 1.0, 0.45))
	# 머리: 둥근 헬멧, 노란 눈 띠, 머리 위 경광등
	tube(b, P.call(0, 1.5, 0), P.call(0, 1.6, 0), 0.06 * s, 0.06 * s, &"neck", K.METAL, dark, 8)
	b.ellipsoid(P.call(0, 1.71, 0), Vector3(0.17, 0.16, 0.18) * s, &"head", K.ALLOY, navy, navy.darkened(0.2), 14)
	box(b, P.call(0, 1.72, -0.155), Vector3(0.24, 0.05, 0.03) * s, &"head", K.GLOW, Color(1.0, 0.85, 0.25))
	box(b, P.call(0, 1.6, -0.12), Vector3(0.18, 0.06, 0.08) * s, &"jaw", K.ALLOY, steel)
	box(b, P.call(0, 1.87, 0.02), Vector3(0.22, 0.05, 0.08) * s, &"head", K.METAL, dark)
	light(b, P.call(-0.06, 1.9, 0.02), 0.03 * s, &"head", Color(1.0, 0.12, 0.1))
	light(b, P.call(0.06, 1.9, 0.02), 0.03 * s, &"head", Color(0.15, 0.35, 1.0))
	biped_limbs(b, s, navy, steel, 0.075)
	# 왼팔 방패: 아래팔에 붙인 큰 판(노란 띠)
	var shield_at := (b.bone_pos(&"arm_lower_l") + b.bone_pos(&"hand_l")) * 0.5 + Vector3(-0.05, 0.0, -0.12) * s
	box(b, shield_at, Vector3(0.06, 0.95, 0.62) * s, &"arm_lower_l", K.ALLOY, steel.darkened(0.25), Basis(Vector3.UP, -0.15))
	box(b, shield_at + Vector3(-0.035, 0.2, 0) * s, Vector3(0.01, 0.08, 0.56) * s, &"arm_lower_l", K.ALLOY,
		Color(0.95, 0.78, 0.15), Basis(Vector3.UP, -0.15))
	# 오른손 전기봉(끝이 파랗게 빛난다)
	var hand_r := b.bone_pos(&"hand_r") + Vector3(0, -0.06, 0) * s
	tube(b, hand_r + Vector3(0, 0.05, 0.08) * s, hand_r + Vector3(0, -0.05, -0.62) * s, 0.025 * s, 0.022 * s, &"hand_r", K.METAL,
		dark, 8)
	tube(b, hand_r + Vector3(0, -0.04, -0.5) * s, hand_r + Vector3(0, -0.06, -0.66) * s, 0.03 * s, 0.03 * s, &"hand_r", K.GLOW,
		Color(0.4, 0.75, 1.0), 8)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.1, 0) * s))
	b.socket(&"battery", &"chest", Transform3D(Basis(), Vector3(0, 0.07, 0.24) * s))
	b.socket(&"shield", &"arm_lower_l", Transform3D(Basis(Vector3.UP, -0.15), shield_at - b.bone_pos(&"arm_lower_l")))
	b.socket(&"hand_r", &"hand_r", Transform3D(Basis(), Vector3(0, -0.06, 0) * s))
	b.socket(&"baton", &"hand_r", Transform3D(Basis(), Vector3(0, -0.1, -0.6) * s))
	return b


# --- 고철 거인 ---

## 차 문·드럼통·타이어·파이프가 엉겨 붙은 거인(약 3.4m). 가슴 한가운데 파란 자석 코어(약점),
## 작은 네모 머리에 노란 눈 둘, 커다란 집게손.
static func scrap_golem() -> RigBuilder:
	var s := 1.95
	var b := RigBuilder.new()
	b.fur = 0.0
	var rust := Color(0.45, 0.28, 0.17)
	var steel := Color(0.4, 0.4, 0.42)
	var dark := Color(0.1, 0.1, 0.1)
	b.pattern = grime(0.8, Color(0.5, 0.3, 0.16))
	biped_bones(b, s)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4407
	var P := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) * s
	var junk_cols: Array[Color] = [rust, Color(0.25, 0.36, 0.55), Color(0.62, 0.15, 0.12), Color(0.7, 0.62, 0.2), steel,
		Color(0.2, 0.38, 0.22)]
	box(b, P.call(0, 0.95, 0), Vector3(0.48, 0.24, 0.32) * s, &"root", K.METAL, rust)
	# 몸통: 엉겨 붙은 판(차 문·간판·철판)이 겹겹이 기울어 붙었다.
	for k in 14:
		var at: Vector3 = P.call(rng.randf_range(-0.22, 0.22), rng.randf_range(1.12, 1.5), rng.randf_range(-0.1, 0.12))
		var sz := Vector3(rng.randf_range(0.18, 0.36), rng.randf_range(0.14, 0.3), rng.randf_range(0.05, 0.16)) * s
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.6, 0.6), rng.randf_range(-0.5, 0.5)))
		box(b, at, sz, &"chest", K.METAL if k % 3 else K.ALLOY, junk_cols[k % junk_cols.size()], basis)
	box(b, P.call(0, 1.3, 0.02), Vector3(0.5, 0.42, 0.3) * s, &"chest", K.METAL, rust.darkened(0.1))
	# 드럼통(등)과 어깨의 타이어
	tube(b, P.call(0, 1.18, 0.2), P.call(0, 1.5, 0.22), 0.13 * s, 0.13 * s, &"chest", K.ALLOY, Color(0.7, 0.55, 0.15), 14)
	for side: float in [-1.0, 1.0]:
		var c: Vector3 = P.call(side * 0.32, 1.5, 0)
		b.ellipsoid(c, Vector3(0.08, 0.17, 0.17) * s, &"chest", K.LEATHER, dark, dark, 14)
		b.ellipsoid(c + Vector3(side * 0.02, 0, 0) * s, Vector3(0.07, 0.07, 0.07) * s, &"chest", K.METAL, steel, steel, 10)
	# 자석 코어(약점): 가슴 앞의 파란 공과 감긴 구리선
	light(b, P.call(0, 1.33, -0.17), 0.1 * s, &"chest", Color(0.3, 0.6, 1.0))
	tube(b, P.call(0, 1.33, -0.14), P.call(0, 1.33, -0.12), 0.14 * s, 0.14 * s, &"chest", K.METAL, Color(0.75, 0.42, 0.2), 16)
	# 머리: 작은 상자, 노란 두 눈
	tube(b, P.call(0, 1.5, 0), P.call(0, 1.6, 0), 0.07 * s, 0.07 * s, &"neck", K.METAL, dark, 8)
	box(b, P.call(0, 1.68, -0.02), Vector3(0.2, 0.16, 0.2) * s, &"head", K.METAL, steel.darkened(0.2))
	for side: float in [-1.0, 1.0]:
		light(b, P.call(side * 0.05, 1.69, -0.12), 0.022 * s, &"head", Color(1.0, 0.82, 0.2))
	box(b, P.call(0, 1.6, -0.08), Vector3(0.16, 0.05, 0.1) * s, &"jaw", K.METAL, rust)
	# 팔다리: 굵은 파이프와 집게손
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		tube(b, b.bone_pos(au), b.bone_pos(al), 0.09 * s, 0.08 * s, au, K.METAL, steel, 10)
		tube(b, b.bone_pos(al), b.bone_pos(hd), 0.1 * s, 0.11 * s, al, K.METAL, rust, 10)
		box(b, b.bone_pos(al).lerp(b.bone_pos(hd), 0.5), Vector3(0.16, 0.22, 0.16) * s, al, K.ALLOY, junk_cols[1 if side < 0.0 else 2],
			Basis(Vector3.BACK, side * 0.2))
		var hand := b.bone_pos(hd)
		for k in 3:
			var a := (k - 1) * 0.5
			b.cone(hand, hand + Vector3(side * 0.06 + sin(a) * 0.05, -0.2, -0.04 + cos(a) * 0.02) * s, 0.045 * s, hd, K.METAL,
				dark, Vector3(0, 0, -0.03) * s, 6)
		tube(b, b.bone_pos(lu), b.bone_pos(ll), 0.12 * s, 0.11 * s, lu, K.METAL, steel.darkened(0.1), 10)
		tube(b, b.bone_pos(ll), b.bone_pos(ft), 0.12 * s, 0.13 * s, ll, K.METAL, rust, 10)
		box(b, b.bone_pos(ft) + Vector3(0, -0.02, -0.04) * s, Vector3(0.18, 0.08, 0.3) * s, ft, K.METAL, dark)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.06, -0.02) * s))
	b.socket(&"core", &"chest", Transform3D(Basis(), Vector3(0, 0.03, -0.19) * s))
	b.socket(&"hand_r", &"hand_r", Transform3D(Basis(), Vector3(0, -0.1, 0) * s))
	return b


# --- 황금 배달 로봇 ---

## 네 바퀴 위의 금빛 상자 몸. 위에 실은 금빛 택배 상자(짐칸, 약점), 앞의 둥근 머리에 파란 두 눈, 주황 표시등과 깃발 안테나.
static func gold_courier() -> RigBuilder:
	var b := RigBuilder.new()
	b.fur = 0.0
	var gold := Color(0.95, 0.74, 0.24)
	var dark := Color(0.08, 0.08, 0.09)
	b.bone(&"root", &"", Vector3(0, 0.5, 0))
	b.bone(&"chassis", &"root", Vector3(0, 0.6, 0))
	b.bone(&"head", &"chassis", Vector3(0, 1.0, -0.42))
	b.bone(&"cargo", &"chassis", Vector3(0, 1.05, 0.12))
	for k in 4:
		var x := -0.44 if k % 2 == 0 else 0.44
		var z := -0.36 if k < 2 else 0.38
		b.bone(StringName("wheel%d" % k), &"root", Vector3(x, 0.28, z))
	# 몸: 둥근 모서리 금빛 상자와 검은 범퍼
	box(b, Vector3(0, 0.62, 0), Vector3(0.78, 0.5, 1.08), &"chassis", K.ALLOY, gold)
	box(b, Vector3(0, 0.88, 0), Vector3(0.7, 0.06, 1.0), &"chassis", K.ALLOY, gold.lightened(0.12))
	box(b, Vector3(0, 0.45, -0.56), Vector3(0.82, 0.14, 0.06), &"chassis", K.LEATHER, dark)
	box(b, Vector3(0, 0.45, 0.56), Vector3(0.82, 0.14, 0.06), &"chassis", K.LEATHER, dark)
	light(b, Vector3(-0.3, 0.6, -0.55), 0.04, &"chassis", Color(1.0, 0.95, 0.75))
	light(b, Vector3(0.3, 0.6, -0.55), 0.04, &"chassis", Color(1.0, 0.95, 0.75))
	light(b, Vector3(-0.3, 0.6, 0.55), 0.035, &"chassis", Color(1.0, 0.15, 0.1))
	light(b, Vector3(0.3, 0.6, 0.55), 0.035, &"chassis", Color(1.0, 0.15, 0.1))
	# 짐칸(약점): 금빛 택배 상자와 붉은 리본
	box(b, Vector3(0, 1.08, 0.12), Vector3(0.5, 0.36, 0.5), &"cargo", K.ALLOY, Color(1.0, 0.8, 0.3))
	box(b, Vector3(0, 1.08, 0.12), Vector3(0.52, 0.37, 0.08), &"cargo", K.CLOTH, Color(0.85, 0.12, 0.12))
	box(b, Vector3(0, 1.08, 0.12), Vector3(0.08, 0.37, 0.52), &"cargo", K.CLOTH, Color(0.85, 0.12, 0.12))
	# 머리: 둥근 공에 파란 두 눈
	b.ellipsoid(Vector3(0, 1.0, -0.42), Vector3(0.18, 0.15, 0.16), &"head", K.ALLOY, gold.lightened(0.08), gold, 14)
	box(b, Vector3(0, 1.0, -0.56), Vector3(0.26, 0.12, 0.04), &"head", K.METAL, dark)
	for side: float in [-1.0, 1.0]:
		light(b, Vector3(side * 0.06, 1.01, -0.585), 0.03, &"head", Color(0.3, 0.85, 1.0))
	# 위의 주황 표시등과 깃발 안테나
	light(b, Vector3(0.25, 0.95, 0.42), 0.05, &"chassis", Color(1.0, 0.55, 0.1))
	tube(b, Vector3(-0.28, 0.9, 0.44), Vector3(-0.28, 1.5, 0.48), 0.012, 0.01, &"chassis", K.METAL, dark, 5)
	box(b, Vector3(-0.2, 1.44, 0.48), Vector3(0.16, 0.1, 0.01), &"chassis", K.CLOTH, Color(1.0, 0.85, 0.2))
	# 바퀴: 검은 고무와 금빛 바퀴통
	for k in 4:
		var wb := StringName("wheel%d" % k)
		var c := b.bone_pos(wb)
		var sx := -1.0 if k % 2 == 0 else 1.0
		tube(b, c - Vector3(0.1 * sx, 0, 0), c + Vector3(0.1 * sx, 0, 0), 0.28, 0.28, wb, K.LEATHER, dark, 16)
		b.ellipsoid(c + Vector3(0.1 * sx, 0, 0), Vector3(0.03, 0.14, 0.14), wb, K.ALLOY, gold, gold, 12)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0, -0.02)))
	b.socket(&"cargo", &"cargo", Transform3D(Basis(), Vector3(0, 0.03, 0)))
	b.socket(&"chassis", &"chassis", Transform3D(Basis(), Vector3(0, 0.02, 0)))
	return b


# --- 파멸된 로봇(보스) ---

## 무릎 꿇고 앞으로 무너진 거대 로봇(앉은 키 약 6.5m). 짙은 쇳빛 장갑은 녹슬고 금이 갔다. 왼팔은 어깨에서 떨어져 나가
## 끊어진 전선이 늘어졌고, 오른팔은 땅을 짚었다. 머리는 옆으로 기울었고 한쪽 눈만 붉게 깜빡인다.
## 금 간 가슴판 사이로 붉은 「멈춘 심장」(약점)이 보인다.
static func ruined_robot() -> RigBuilder:
	var b := RigBuilder.new()
	b.fur = 0.0
	var gun := Color(0.27, 0.28, 0.3)
	var dark := Color(0.08, 0.08, 0.09)
	var rust := Color(0.42, 0.25, 0.15)
	var red := Color(1.0, 0.16, 0.1)
	b.pattern = grime(0.75, rust)
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"hips", &"root", Vector3(0, 1.7, 0.4))
	b.bone(&"chest", &"hips", Vector3(0, 3.5, 0.1))
	b.bone(&"neck", &"chest", Vector3(0, 5.0, -0.2))
	b.bone(&"head", &"neck", Vector3(0.2, 5.6, -0.5))
	b.bone(&"jaw", &"head", Vector3(0.2, 5.3, -0.9))
	b.bone(&"arm_upper_r", &"chest", Vector3(1.75, 4.6, 0.0))
	b.bone(&"arm_lower_r", &"arm_upper_r", Vector3(2.15, 2.8, -0.7))
	b.bone(&"hand_r", &"arm_lower_r", Vector3(2.2, 0.6, -1.4))
	b.bone(&"stump", &"chest", Vector3(-1.7, 4.6, 0.0))
	# 무릎 꿇은 다리: 허벅지는 앞으로, 정강이는 땅에 누웠다.
	for side: float in [-1.0, 1.0]:
		var hip := Vector3(side * 0.8, 1.6, 0.4)
		var knee := Vector3(side * 0.95, 0.55, -1.2)
		var heel := Vector3(side * 0.95, 0.45, 1.3)
		tube(b, hip, knee, 0.55, 0.5, &"hips", K.ALLOY, gun, 14)
		b.ellipsoid(knee, Vector3(0.6, 0.55, 0.6), &"hips", K.METAL, dark, dark, 12)
		box(b, knee.lerp(heel, 0.5) + Vector3(0, 0.02, 0), Vector3(0.95, 0.85, 2.5), &"root", K.ALLOY, gun.darkened(0.1),
			Basis(Vector3.RIGHT, 0.04))
		box(b, heel + Vector3(0, -0.1, 0.4), Vector3(1.0, 0.6, 0.9), &"root", K.METAL, dark)
		box(b, knee + Vector3(0, 0.3, -0.35), Vector3(0.8, 0.6, 0.25), &"hips", K.ALLOY, rust, Basis(Vector3.RIGHT, -0.4))
	box(b, Vector3(0, 1.7, 0.4), Vector3(2.0, 0.95, 1.3), &"hips", K.ALLOY, gun)
	tube(b, Vector3(0, 2.0, 0.4), Vector3(0, 2.7, 0.3), 0.45, 0.42, &"hips", K.METAL, dark, 12)
	# 몸통: 앞으로 숙인 큰 상자와 어긋난 장갑판, 금 간 가슴판 사이의 심장
	var lean := Basis(Vector3.RIGHT, -0.22)
	box(b, Vector3(0, 3.55, 0.1), Vector3(2.9, 2.2, 1.7), &"chest", K.ALLOY, gun, lean)
	box(b, Vector3(-0.75, 3.75, -0.82), Vector3(1.2, 1.4, 0.18), &"chest", K.ALLOY, gun.lightened(0.05),
		lean * Basis(Vector3.UP, 0.15) * Basis(Vector3.BACK, 0.08))
	box(b, Vector3(0.8, 3.6, -0.8), Vector3(1.1, 1.5, 0.18), &"chest", K.ALLOY, gun.darkened(0.06),
		lean * Basis(Vector3.UP, -0.25) * Basis(Vector3.BACK, -0.12))
	box(b, Vector3(0, 3.65, -0.62), Vector3(0.9, 1.2, 0.3), &"chest", K.METAL, dark, lean)
	light(b, Vector3(0, 3.72, -0.84), 0.42, &"chest", red)
	for k in 5:
		var a := TAU * float(k) / 5.0
		tube(b, Vector3(cos(a) * 0.3, 3.72 + sin(a) * 0.3, -0.84), Vector3(cos(a) * 0.62, 3.72 + sin(a) * 0.62, -0.7), 0.05, 0.04,
			&"chest", K.METAL, Color(0.6, 0.38, 0.2), 6)
	# 어깨와 등의 부러진 배기관·안테나
	for side: float in [-1.0, 1.0]:
		box(b, Vector3(side * 1.55, 4.55, 0.0), Vector3(0.9, 0.7, 1.2), &"chest", K.ALLOY, gun.lightened(0.04),
			Basis(Vector3.BACK, side * -0.25))
		tube(b, Vector3(side * 0.7, 4.4, 0.9), Vector3(side * 0.9, 5.4, 1.3), 0.18, 0.16, &"chest", K.METAL, dark, 10)
	b.cone(Vector3(0.4, 4.6, 0.7), Vector3(0.9, 6.2, 1.2), 0.06, &"chest", K.METAL, dark, Vector3(0.3, 0, 0), 6)
	# 머리: 옆으로 기운 네모 머리, 붉은 한쪽 눈과 깨진 다른 눈
	tube(b, Vector3(0, 4.85, -0.1), Vector3(0.15, 5.3, -0.35), 0.3, 0.28, &"neck", K.METAL, dark, 10)
	var tilt := Basis(Vector3.BACK, 0.3) * Basis(Vector3.RIGHT, 0.25)
	box(b, Vector3(0.2, 5.6, -0.5), Vector3(1.1, 0.9, 1.0), &"head", K.ALLOY, gun, tilt)
	box(b, Vector3(0.2, 5.62, -1.02), Vector3(0.9, 0.22, 0.06), &"head", K.METAL, dark, tilt)
	light(b, Vector3(-0.05, 5.55, -1.06), 0.11, &"head", red)
	b.ellipsoid(Vector3(0.45, 5.68, -1.04), Vector3(0.1, 0.1, 0.04), &"head", K.METAL, Color(0.15, 0.13, 0.12))
	box(b, Vector3(0.2, 5.3, -0.92), Vector3(0.7, 0.2, 0.4), &"jaw", K.ALLOY, gun.darkened(0.1), tilt)
	# 오른팔: 땅을 짚었다.
	tube(b, b.bone_pos(&"arm_upper_r"), b.bone_pos(&"arm_lower_r"), 0.45, 0.4, &"arm_upper_r", K.ALLOY, gun, 12)
	b.ellipsoid(b.bone_pos(&"arm_lower_r"), Vector3(0.48, 0.48, 0.48), &"arm_lower_r", K.METAL, dark, dark, 12)
	tube(b, b.bone_pos(&"arm_lower_r"), b.bone_pos(&"hand_r"), 0.4, 0.36, &"arm_lower_r", K.ALLOY, gun.darkened(0.05), 12)
	box(b, b.bone_pos(&"hand_r") + Vector3(0, -0.15, -0.2), Vector3(0.8, 0.4, 0.9), &"hand_r", K.METAL, dark)
	for k in 3:
		b.cone(b.bone_pos(&"hand_r") + Vector3(-0.25 + k * 0.25, -0.25, -0.55), b.bone_pos(&"hand_r") + Vector3(-0.3 + k * 0.3, -0.4, -1.05),
			0.08, &"hand_r", K.METAL, dark, Vector3(0, -0.06, 0), 6)
	# 떨어져 나간 왼팔 자리: 짧은 그루터기와 늘어진 전선
	tube(b, Vector3(-1.55, 4.5, 0.0), Vector3(-1.95, 4.1, -0.1), 0.38, 0.32, &"stump", K.METAL, dark, 10)
	for k in 5:
		var col := [Color(0.85, 0.12, 0.1), Color(0.95, 0.8, 0.15), Color(0.2, 0.4, 0.9), Color(0.2, 0.2, 0.2), Color(0.9, 0.5, 0.1)][k] as Color
		b.cone(Vector3(-1.95, 4.1 + (k - 2) * 0.08, -0.1 + (k % 2) * 0.1), Vector3(-2.15 - k * 0.04, 2.9 + k * 0.2, -0.2 + k * 0.05),
			0.04, &"stump", K.LEATHER, col, Vector3(-0.2, 0, 0), 6)
	b.socket(&"heart", &"chest", Transform3D(Basis(), Vector3(0, 0.22, -0.95)))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0.0, 0.0, 0.0)))
	b.socket(&"stump", &"stump", Transform3D(Basis(), Vector3(-0.3, -0.5, -0.1)))
	return b
