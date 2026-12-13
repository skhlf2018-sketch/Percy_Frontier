class_name FirstPersonBodyMesh
extends RefCounted
## 1인칭 몸의 보이는 메시(FirstPersonBody). 캐릭터 모델(HumanoidModel)과 같은 뼈대·외형 색을 쓰되,
## 아래를 내려다볼 때 가까이 보이는 부분(가슴·배·허리·다리·장화)을 훨씬 정교하게 만든다. 머리·목·팔은 없다.
##  - 몸통: 높이마다 단면 모양이 바뀐다(가슴은 모난 타원, 허리는 둥글게, 가슴근·견갑골 볼록). 앞섶 여밈 선과 박음질,
##    옆 솔기, 천 주름, 단추, 덮개 달린 가슴 주머니, 공명 장치, 옷깃, 가방끈(죔쇠·D고리).
##  - 허리: 가죽 허리띠(벨트 고리, 사각 버클과 혀, 남은 끝), 허리 가방(덮개·걸쇠), 작은 탄띠 주머니.
##  - 외투 자락: 좌우 두 쪽으로 갈라져(앞트임·뒤트임) 허벅지를 반쯤 따라간다(skirt 뼈). 물결 주름과 짙은 단.
##  - 바지: 허벅지 앞 근육·종아리 볼록·무릎뼈가 살아 있는 단면, 무릎 뒤·앞 구김, 옆 솔기, 허벅지 바깥 덮개 주머니.
##  - 장화: 목·혀·끈(엇갈린 끈과 금속 끈 구멍, 위 매듭), 뒤 고리, 앞코 덧댐과 박음질, 굽 보강, 고무 밑창(홈·테두리 박음질),
##    닳은 앞코. 발가락 쪽은 toe 뼈에 입혀 발끝으로 설 때 꺾인다.
## 색은 모두 sRGB 정점 색(CreatureMaterials가 vertex_color_is_srgb를 켠다).
## 좌표: 앞 = +Z, 위 = +Y, 원점 = 발밑. 모델 -X 쪽이 플레이어의 오른쪽.

const K := CreatureMaterials.Kind
const SOLE := Color(0.09, 0.085, 0.08)
## 밑창 둘레(웰트): 장화 가죽보다 밝은 회갈색 띠라 위에서 봐도 발의 윤곽이 또렷하다.
const WELT := Color(0.36, 0.31, 0.25)
## 끈: 짙은 장화 위에서 읽히도록 밝은 황갈색
const LACE := Color(0.62, 0.5, 0.33)
## 바지: 외투(외형 색)와 확실히 갈리는 돌빛 회색 작업 바지(외투 색을 조금만 섞는다)
const PANTS := Color(0.3, 0.29, 0.265)
## 무릎 보호대: 거의 검은 단단한 고무
const KNEE_PAD := Color(0.1, 0.1, 0.105)

## 몸통 단면 제어점: [높이, 너비 반지름(체형 배율 곱함), 앞뒤 반지름, 앞뒤 중심, 뼈]
const TORSO := [
	[0.965, 0.138, 0.098, 0.0, &"root"],
	[1.03, 0.149, 0.105, 0.0, &"root"],
	[1.12, 0.143, 0.101, 0.006, &"spine"],
	[1.21, 0.151, 0.108, 0.01, &"chest"],
	[1.3, 0.166, 0.118, 0.012, &"chest"],
	[1.38, 0.173, 0.114, 0.004, &"chest"],
	[1.44, 0.152, 0.092, -0.004, &"chest"],
	[1.475, 0.105, 0.07, -0.008, &"chest"],
]


static func build(full: RigTemplate, look: Dictionary, lod: int) -> RigTemplate:
	var outfit: Color = HumanoidModel.OUTFIT_COLORS[clampi(int(look.get("outfit", 0)), 0, HumanoidModel.OUTFIT_COLORS.size() - 1)]
	var accent: Color = HumanoidModel.ACCENT_COLORS[clampi(int(look.get("accent", 0)), 0, HumanoidModel.ACCENT_COLORS.size() - 1)]
	var w := HumanoidModel.build_width(int(look.get("build", 0)))
	var sides: int = [12, 16, 22][clampi(lod, 0, 2)]
	var sub: int = [2, 3, 4][clampi(lod, 0, 2)]
	var b := RigBuilder.new()
	b.fur = 0.0
	# 뼈대: 캐릭터 모델과 같다 + 발가락, 외투 자락
	for i in full.names.size():
		var parent: StringName = full.names[full.parents[i]] if full.parents[i] >= 0 else &""
		b.bone(full.names[i], parent, full.positions[i])
	for sn: String in ["l", "r"]:
		var fp := b.bone_pos(StringName("foot_" + sn))
		b.bone(StringName("toe_" + sn), StringName("foot_" + sn), fp + Vector3(0.0, -0.06, 0.1))
		var hp := b.bone_pos(StringName("leg_upper_" + sn))
		b.bone(StringName("skirt_" + sn), &"root", Vector3(hp.x * 0.9, 1.0, 0.0))
	var coat := outfit
	var coat_dark := outfit.darkened(0.22)
	var pants := PANTS.lerp(outfit.darkened(0.45), 0.16)
	# 모든 면에 주변광 가림(AO) 느낌: 아래를 보는 면, 가랑이·허리띠 밑, 무릎 뒤가 어둡다.
	b.pattern = _ambient_occlusion
	_torso(b, w, coat, coat_dark, sides + 6, sub)
	_chest_details(b, w, coat, coat_dark, accent, sides, lod)
	_belt(b, w, coat_dark, accent, sides + 4, lod)
	_skirt(b, w, coat, coat_dark, sides + 6, sub)
	_legs(b, w, pants, sides, sub, lod)
	_boots(b, w, sides, sub, lod)
	var t := b.build()
	t.fur_mesh = null
	return t


# --- 도움 ---

## 정점 색으로 굽는 주변광 가림(AO): 아래를 보는 면과 몸 안쪽 틈을 어둡게 해 부위가 덩어리로 뭉개지지 않게 한다.
static func _ambient_occlusion(v: Vector3, n: Vector3, c: Color) -> Color:
	var k := 1.0 - 0.3 * smoothstep(0.05, -0.85, n.y)
	# 가랑이(두 다리 사이 위쪽)
	k *= 1.0 - 0.35 * smoothstep(0.06, 0.0, absf(v.x)) * smoothstep(0.6, 0.86, v.y) * smoothstep(1.0, 0.9, v.y)
	# 허리띠 바로 밑 그늘
	k *= 1.0 - 0.22 * smoothstep(0.03, 0.0, absf(v.y - 0.975)) * smoothstep(-0.2, 0.4, n.z)
	return Color(c.r * k, c.g * k, c.b * k, c.a)

## 몸통 단면 모양: 위로 갈수록 모난 타원(가슴·어깨), 가슴근·견갑골·배의 볼록.
## theta: 0 = 옆(+X), PI/2 = 앞(+Z), 3PI/2 = 뒤.
static func _torso_section(th: float, c: Vector3) -> float:
	var y := c.y
	var n := 2.0 + 0.75 * smoothstep(1.12, 1.32, y) - 0.25 * smoothstep(1.4, 1.47, y)
	var cs := absf(cos(th))
	var sn := absf(sin(th))
	var r := pow(pow(cs, n) + pow(sn, n), -1.0 / n)
	var front := maxf(sin(th), 0.0)
	var back := maxf(-sin(th), 0.0)
	# 가슴근: 앞의 양옆(가운데는 오목)
	var pec := exp(-pow((y - 1.31) / 0.06, 2.0)) * pow(front, 2.0) * (0.55 + 0.45 * absf(cos(th * 2.0)))
	# 견갑골
	var blade := exp(-pow((y - 1.37) / 0.07, 2.0)) * pow(back, 2.0) * absf(sin(th * 2.0))
	# 배(허리띠 위)
	var belly := exp(-pow((y - 1.1) / 0.06, 2.0)) * pow(front, 3.0)
	return r * (1.0 + 0.045 * pec + 0.05 * blade + 0.025 * belly)


## 높이 y에서 몸통 앞면(앞 +Z)의 x 자리 z 값(주머니·단추를 앞면에 붙인다)
static func _torso_front_z(w: float, x: float, y: float) -> float:
	var rows := TORSO
	var i := 0
	while i < rows.size() - 2 and float(rows[i + 1][0]) < y:
		i += 1
	var a: Array = rows[i]
	var c: Array = rows[i + 1]
	var t := clampf((y - float(a[0])) / maxf(float(c[0]) - float(a[0]), 0.001), 0.0, 1.0)
	var rx := lerpf(float(a[1]), float(c[1]), t) * w
	var ry := lerpf(float(a[2]), float(c[2]), t)
	var cz := lerpf(float(a[3]), float(c[3]), t)
	var th := acos(clampf(x / rx, -1.0, 1.0))
	# 단면 모양 배율을 반복해 맞춘다(모난 타원이라 x에 따른 각이 조금 다르다).
	for _k in 3:
		var m := _torso_section(th, Vector3(0, y, 0))
		th = acos(clampf(x / (rx * m), -1.0, 1.0))
	var m2 := _torso_section(th, Vector3(0, y, 0))
	return cz + sin(th) * ry * m2


## 천 주름: 세로로 늘어진 결과 가는 가로 구김(정점 색 명암)
static func _folds(strength: float, vertical: float = 26.0) -> Callable:
	return func(v: Vector3, n: Vector3, c: Color) -> Color:
		var ang := atan2(n.x, n.z)
		var fold := sin(ang * vertical * 0.25 + SpeciesModels.noise3(v * 6.0) * 2.0)
		var crease := SpeciesModels.noise3(Vector3(v.x * 9.0, v.y * 30.0, v.z * 9.0))
		var grain := SpeciesModels.noise3(v * 90.0) * 0.5
		var k := 1.0 + fold * strength * 0.5 + crease * strength * 0.35 + grain * strength * 0.25
		return Color(c.r * k, c.g * k, c.b * k, c.a)


## 박음질(점선): 선에서 dist만큼 떨어진 곳에 along 방향으로 끊어진 밝은 땀
static func _stitch(col: Color, dist: float, along: float, width: float = 0.0018, pitch: float = 380.0) -> Color:
	var on := smoothstep(width, width * 0.3, absf(dist)) * smoothstep(0.1, 0.5, sin(along * pitch))
	return col.lerp(col.lightened(0.28), on * 0.75)


# --- 몸통 ---

static func _torso(b: RigBuilder, w: float, coat: Color, coat_dark: Color, sides: int, sub: int) -> void:
	var folds := _folds(0.12)
	var pts: Array[RigBuilder.P] = []
	for row: Array in TORSO:
		pts.append(RigBuilder.pt(Vector3(0.0, float(row[0]), float(row[3])), float(row[1]) * w, float(row[2]), row[4]))
	var fn := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col: Color = folds.call(v, n, c)
		# 앞섶: 가운데에서 조금 오른쪽(모델 +X)으로 여민 선, 겹친 천의 그늘, 박음질 두 줄
		if n.z > 0.25 and v.y < 1.445:
			var d := v.x - 0.012
			col = col.lerp(col.darkened(0.5), smoothstep(0.0035, 0.0008, absf(d)) * 0.85)
			col = col.lerp(col.darkened(0.16), smoothstep(0.045, 0.012, absf(d)) * 0.35 * (1.0 if d < 0.0 else 0.4))
			col = _stitch(col, d - 0.022, v.y)
			col = _stitch(col, d + 0.009, v.y)
		# 옆 솔기
		var seam := absf(n.z)
		col = col.lerp(col.darkened(0.35), smoothstep(0.05, 0.01, seam) * 0.6)
		# 어깨 솔기와 요크(등 위쪽 덧댄 천)
		col = col.lerp(col.darkened(0.25), smoothstep(0.006, 0.0, absf(v.y - 1.405)) * 0.5)
		if v.y > 1.405:
			col = col.darkened(0.06)
		# 겨드랑이·옆구리 아래로 갈수록 그늘(빛 가림)
		col = col.darkened(0.12 * smoothstep(0.6, 0.98, absf(n.x)) * smoothstep(1.35, 1.2, v.y))
		return col
	b.section = _torso_section
	b.loft(pts, K.CLOTH, coat, coat_dark, sides, sub, Vector3.BACK, false, true, fn)
	b.section = Callable()
	# 어깨 둥근 덮개(팔은 1인칭 무기 손이 그린다)
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(side * 0.162 * w, 1.42, -0.004), Vector3(0.072 * w, 0.05, 0.078), &"chest", K.CLOTH,
			coat, coat_dark, maxi(sides - 4, 10), Basis(), folds)
	# 옷깃(목을 두르는 세운 깃)
	b.loft([
		RigBuilder.pt(Vector3(0, 1.44, -0.006), 0.102, 0.085, &"chest"),
		RigBuilder.pt(Vector3(0, 1.495, -0.012), 0.08, 0.07, &"neck"),
		RigBuilder.pt(Vector3(0, 1.53, -0.016), 0.076, 0.066, &"neck"),
	] as Array[RigBuilder.P], K.CLOTH, coat_dark, coat_dark.darkened(0.15), sides, 2, Vector3.BACK, false, false)


static func _chest_details(b: RigBuilder, w: float, coat: Color, coat_dark: Color, accent: Color, sides: int, lod: int) -> void:
	var brass := HumanoidModel.BRASS
	var iron := HumanoidModel.IRON
	var leather := HumanoidModel.LEATHER
	var seg := maxi(sides - 6, 8)
	# 단추(앞섶을 따라) — 실로 꿰맨 십자
	for i in 4:
		var y := 1.08 + i * 0.09
		var bone: StringName = &"chest" if y > 1.2 else &"spine"
		var z := _torso_front_z(w, 0.034, y)
		b.ellipsoid(Vector3(0.034, y, z + 0.002), Vector3(0.0095, 0.0095, 0.0045), bone, K.METAL, brass, brass.darkened(0.3), seg)
		if lod >= 1:
			b.ellipsoid(Vector3(0.034, y, z + 0.0058), Vector3(0.0055, 0.0012, 0.0012), bone, K.CLOTH, coat_dark, coat_dark, 6)
			b.ellipsoid(Vector3(0.034, y, z + 0.0058), Vector3(0.0012, 0.0055, 0.0012), bone, K.CLOTH, coat_dark, coat_dark, 6)
	# 가슴 주머니: 볼록한 주머니, 덮개, 덮개 단추, 박음질
	for side: float in [-1.0, 1.0]:
		var x := side * 0.088 * w
		var zp := _torso_front_z(w, x, 1.27)
		var pocket_fn := func(v: Vector3, n: Vector3, c: Color) -> Color:
			var col := c
			var e := maxf(absf(v.x - x) / 0.044, absf(v.y - 1.27) / 0.05)
			col = _stitch(col, e - 0.86, v.x + v.y, 0.03, 300.0)
			return col
		b.ellipsoid(Vector3(x, 1.268, zp - 0.003), Vector3(0.046, 0.052, 0.007), &"chest", K.CLOTH, coat, coat_dark, seg,
			Basis(), pocket_fn)
		var zf := _torso_front_z(w, x, 1.318)
		b.ellipsoid(Vector3(x, 1.318, zf - 0.001), Vector3(0.05, 0.016, 0.007), &"chest", K.CLOTH, coat_dark, coat_dark.darkened(0.2), seg)
		b.ellipsoid(Vector3(x, 1.31, zf + 0.006), Vector3(0.007, 0.007, 0.003), &"chest", K.METAL, brass, brass.darkened(0.3), 8)
	# 공명 장치(오른가슴, 모델 -X): 쇠 틀 + 빛나는 판 + 나사 넷
	var px := -0.088 * w
	var pz := _torso_front_z(w, px, 1.372)
	var plate := Vector3(px, 1.372, pz)
	b.ellipsoid(plate, Vector3(0.034, 0.024, 0.007), &"chest", K.METAL, iron.lightened(0.1), iron.darkened(0.2), seg)
	b.ellipsoid(plate + Vector3(0, 0, 0.004), Vector3(0.024, 0.014, 0.005), &"chest", K.GLOW, accent.lightened(0.35), accent, seg)
	if lod >= 1:
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				b.ellipsoid(plate + Vector3(sx * 0.027, sy * 0.016, 0.007), Vector3(0.0035, 0.0035, 0.002), &"chest", K.METAL,
					brass, brass, 6)
	# 가방끈(왼어깨 → 오른허리, 모델 +X 어깨에서 -X 허리로): 가장자리 박음질, 죔쇠, D고리
	var strap_pts: Array[Vector3] = [
		Vector3(0.1 * w, 1.432, 0.0),
		Vector3(0.068 * w, 1.39, 0.0),
		Vector3(0.0, 1.29, 0.0),
		Vector3(-0.1 * w, 1.13, 0.0),
		Vector3(-0.162 * w, 0.99, 0.0),
	]
	var strap: Array[RigBuilder.P] = []
	var bones: Array[StringName] = [&"chest", &"chest", &"chest", &"spine", &"root"]
	for i in strap_pts.size():
		var p := strap_pts[i]
		p.z = _torso_front_z(w, p.x, p.y) + 0.004
		strap.append(RigBuilder.pt(p, 0.024, 0.0065, bones[i]))
	var strap_fn := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col := c
		# 끈 가장자리의 박음질: 바깥을 보는 면 근처
		col = _stitch(col, absf(n.z) - 0.35, v.y * 1.4, 0.12, 260.0)
		col = col.lerp(col.lightened(0.15), SpeciesModels.noise3(v * 70.0) * 0.3)
		return col
	b.loft(strap, K.LEATHER, leather.lightened(0.1), leather, 8, 3, Vector3.BACK, true, true, strap_fn)
	var mid := strap_pts[2]
	mid.z = _torso_front_z(w, mid.x, mid.y) + 0.016
	b.ellipsoid(mid, Vector3(0.03, 0.012, 0.005), &"chest", K.METAL, iron.lightened(0.2), iron, 8,
		Basis(Vector3.FORWARD, deg_to_rad(-48.0)))


# --- 허리 ---

static func _belt(b: RigBuilder, w: float, coat_dark: Color, accent: Color, sides: int, lod: int) -> void:
	var leather := HumanoidModel.LEATHER
	var brass := HumanoidModel.BRASS
	var belt_fn := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col := c
		# 위아래 가장자리 박음질과 닳아 밝아진 모서리
		col = _stitch(col, absf(v.y - 1.02) - 0.019, atan2(n.x, n.z) * 0.15, 0.0018, 300.0)
		col = col.lerp(col.lightened(0.22), smoothstep(0.019, 0.024, absf(v.y - 1.02)) * 0.6)
		col = col.lerp(col.darkened(0.2), SpeciesModels.noise3(v * 60.0) * 0.4)
		return col
	b.loft([
		RigBuilder.pt(Vector3(0, 1.047, 0.0), 0.158 * w, 0.114, &"root"),
		RigBuilder.pt(Vector3(0, 1.02, 0.0), 0.159 * w, 0.115, &"root"),
		RigBuilder.pt(Vector3(0, 0.993, 0.0), 0.16 * w, 0.116, &"root"),
	] as Array[RigBuilder.P], K.LEATHER, leather, leather.darkened(0.2), sides, 2, Vector3.BACK, false, false, belt_fn)
	# 벨트 고리
	if lod >= 1:
		for ang: float in [35.0, 70.0, 110.0, 145.0, 250.0, 290.0]:
			var a := deg_to_rad(ang)
			var p := Vector3(cos(a) * 0.164 * w, 1.02, sin(a) * 0.12)
			b.ellipsoid(p, Vector3(0.008, 0.03, 0.003), &"root", K.CLOTH, coat_dark, coat_dark.darkened(0.2), 6,
				Basis(Vector3.UP, -a + PI * 0.5))
	# 사각 버클(틀) + 혀 + 남은 띠 끝
	var bc := Vector3(0.0, 1.02, 0.121)
	var frame: Array[RigBuilder.P] = []
	var corners: Array[Vector3] = [Vector3(-0.026, 0.022, 0), Vector3(0.026, 0.022, 0), Vector3(0.026, -0.022, 0),
		Vector3(-0.026, -0.022, 0), Vector3(-0.026, 0.022, 0), Vector3(0.026, 0.022, 0)]
	for cpos in corners:
		frame.append(RigBuilder.pt(bc + cpos, 0.0042, 0.0042, &"root"))
	b.loft(frame, K.METAL, brass.lightened(0.1), brass.darkened(0.25), 7, 2, Vector3.BACK, false, false)
	b.ellipsoid(bc + Vector3(0.0, 0.0, -0.002), Vector3(0.024, 0.02, 0.003), &"root", K.LEATHER, leather.darkened(0.1), leather, 8)
	b.ellipsoid(bc + Vector3(0.006, 0.0, 0.003), Vector3(0.022, 0.0032, 0.0028), &"root", K.METAL, brass, brass.darkened(0.3), 6)
	b.ellipsoid(Vector3(0.07 * w, 1.02, _belt_z(w, 0.07 * w) + 0.004), Vector3(0.04, 0.02, 0.004), &"root", K.LEATHER,
		leather.lightened(0.08), leather, 8, Basis(Vector3.UP, deg_to_rad(-22.0)))
	# 허리 가방(오른허리, 모델 -X): 몸통·덮개·걸쇠
	var bag := Vector3(-0.19 * w, 0.92, 0.04)
	var bag_fn := func(v: Vector3, n: Vector3, c: Color) -> Color:
		return _stitch(c, absf(n.y) - 0.6, v.z * 2.0, 0.08, 220.0)
	b.ellipsoid(bag, Vector3(0.04, 0.075, 0.085), &"root", K.LEATHER, leather.lightened(0.15), leather.darkened(0.1), sides - 6,
		Basis(), bag_fn)
	b.ellipsoid(bag + Vector3(-0.022, 0.035, 0.0), Vector3(0.026, 0.042, 0.086), &"root", K.LEATHER, leather, leather.darkened(0.2),
		sides - 6)
	b.ellipsoid(bag + Vector3(-0.044, 0.0, 0.0), Vector3(0.004, 0.012, 0.01), &"root", K.METAL, brass, brass, 6)
	# 작은 탄띠 주머니(왼허리 앞, 모델 +X): 포인트 색 박음질
	var pouch := Vector3(0.12 * w, 0.985, 0.0)
	pouch.z = _belt_z(w, pouch.x) + 0.018
	var pouch_fn := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col := _stitch(c, absf(n.x) - 0.7, v.y * 2.0, 0.08, 260.0)
		return col.lerp(accent.darkened(0.2), smoothstep(0.004, 0.0, absf(v.y - (pouch.y + 0.01))) * 0.7)
	b.ellipsoid(pouch, Vector3(0.032, 0.04, 0.02), &"root", K.LEATHER, leather.darkened(0.05), leather.darkened(0.25), 10,
		Basis(Vector3.UP, deg_to_rad(-38.0)), pouch_fn)
	b.ellipsoid(pouch + Vector3(0.0, 0.026, 0.004), Vector3(0.034, 0.012, 0.021), &"root", K.LEATHER, leather, leather.darkened(0.2),
		10, Basis(Vector3.UP, deg_to_rad(-38.0)))


static func _belt_z(w: float, x: float) -> float:
	var rx := 0.16 * w
	var t := clampf(x / rx, -1.0, 1.0)
	return sqrt(maxf(1.0 - t * t, 0.0)) * 0.116


# --- 외투 자락 ---

static func _skirt(b: RigBuilder, w: float, coat: Color, coat_dark: Color, sides: int, sub: int) -> void:
	var folds := _folds(0.16)
	# 단면을 물결지게(늘어진 주름): 아래로 갈수록 깊다.
	b.section = func(th: float, c: Vector3) -> float:
		var depth := clampf((1.0 - c.y) / 0.36, 0.0, 1.0)
		return 1.0 + sin(th * 9.0 + 0.7) * 0.035 * depth + sin(th * 5.0 + 2.1) * 0.025 * depth
	var hem := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col: Color = folds.call(v, n, c)
		# 트임 가장자리(앞·뒤 가운데)는 접힌 단으로 짙고, 밑단은 짙은 띠 + 박음질
		col = col.lerp(col.darkened(0.4), smoothstep(0.022, 0.004, absf(v.x)) * 0.7)
		col = col.lerp(coat_dark.darkened(0.2), smoothstep(0.77, 0.745, v.y) * 0.7)
		col = _stitch(col, v.y - 0.77, atan2(n.x, n.z) * 0.2, 0.0016, 320.0)
		return col
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var bone := StringName("skirt_" + sn)
		var pts: Array[RigBuilder.P] = [
			RigBuilder.pt(Vector3(0, 1.0, 0.0), 0.154 * w, 0.109, &"root"),
			RigBuilder.pt(Vector3(0, 0.92, 0.0), 0.166 * w, 0.12, &"root"),
			RigBuilder.pt(Vector3(0, 0.84, -0.006), 0.178 * w, 0.13, bone),
			RigBuilder.pt(Vector3(0, 0.74, -0.014), 0.188 * w, 0.138, bone),
		]
		# 아래로 내려가는 관: 각 0 = -X, PI/2 = 앞(+Z), 3PI/2 = 뒤.
		# 앞은 터 두고(허리 아래에서 바로 바지가 보이게) 옆에서 뒤까지만 두른 짧은 뒷자락이다.
		# 아래를 내려다볼 때 넓은 천 원뿔이 두 다리를 덮어 초록 덩어리로 보이던 것을 없앤다.
		var arc := Vector2(-PI * 0.5, PI * 0.06) if side < 0.0 else Vector2(PI * 0.94, PI * 1.5)
		b.loft(pts, K.CLOTH, coat, coat_dark, sides / 2, sub, Vector3.BACK, false, false, hem, arc)
	b.section = Callable()


# --- 다리 ---

static func _legs(b: RigBuilder, w: float, pants: Color, sides: int, sub: int, lod: int) -> void:
	var folds := _folds(0.2, 18.0)
	# 엉덩이 아래(가랑이)를 채우는 바지 덩어리
	b.ellipsoid(Vector3(0, 0.9, -0.005), Vector3(0.13 * w, 0.09, 0.095), &"root", K.CLOTH, pants, pants.darkened(0.15), sides)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		var l0 := b.bone_pos(lu)
		var l1 := b.bone_pos(ll)
		var l2 := b.bone_pos(ft)
		var knee_y := l1.y
		# 허벅지 앞 근육·종아리 볼록·무릎뼈. 아래로 가는 관: 각 0 = -X, PI/2 = 앞, 3PI/2 = 뒤
		b.section = func(th: float, c: Vector3) -> float:
			var y := c.y
			var front := maxf(sin(th), 0.0)
			var back := maxf(-sin(th), 0.0)
			var quad := exp(-pow((y - (knee_y + 0.25)) / 0.12, 2.0)) * pow(front, 1.5)
			var calf := exp(-pow((y - (knee_y - 0.12)) / 0.07, 2.0)) * pow(back, 1.6)
			var patella := exp(-pow((y - (knee_y + 0.02)) / 0.03, 2.0)) * pow(front, 6.0)
			var outer := exp(-pow((y - (knee_y + 0.33)) / 0.1, 2.0)) * pow(absf(cos(th)), 2.0) * 0.5
			return 1.0 + 0.07 * quad + 0.11 * calf + 0.08 * patella + 0.03 * outer
		var leg: Array[RigBuilder.P] = [
			RigBuilder.pt(l0 + Vector3(-side * 0.02, 0.05, 0), 0.086 * w, 0.09, &"root"),
			RigBuilder.pt(l0, 0.082 * w, 0.087, lu),
			RigBuilder.pt(l0.lerp(l1, 0.35), 0.076 * w, 0.08, lu),
			RigBuilder.pt(l0.lerp(l1, 0.72), 0.064 * w, 0.067, lu),
			RigBuilder.pt(l1 + Vector3(0, 0.02, 0.004), 0.057 * w, 0.06, ll),
			RigBuilder.pt(l1.lerp(l2, 0.28), 0.056 * w, 0.06, ll),
			RigBuilder.pt(l1.lerp(l2, 0.5), 0.05 * w, 0.054, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.24, 0), 0.047 * w, 0.05, ll),
		]
		var outer_sign := side
		var leg_fn := func(v: Vector3, n: Vector3, c: Color) -> Color:
			var col: Color = folds.call(v, n, c)
			# 무릎 구김: 뒤는 깊은 가로 주름, 앞은 늘어난 밝은 결
			var kd := smoothstep(0.08, 0.0, absf(v.y - knee_y))
			var back := smoothstep(0.0, -0.6, n.z)
			col = col.lerp(col.darkened(0.4), kd * back * (0.5 + 0.5 * sin(v.y * 170.0)) * 0.8)
			col = col.lerp(col.lightened(0.1), kd * smoothstep(0.2, 0.8, n.z) * 0.5)
			# 옆 솔기(바깥쪽)와 박음질
			var seam_d := absf(n.z) if signf(n.x) == outer_sign else 1.0
			col = col.lerp(col.darkened(0.35), smoothstep(0.06, 0.015, seam_d) * 0.7)
			col = _stitch(col, seam_d - 0.09, v.y, 0.03, 260.0)
			# 허벅지 바깥 덧댄 주머니 판(덮개는 따로)
			if signf(n.x) == outer_sign and absf(n.z) < 0.55:
				var py := v.y - (knee_y + 0.2)
				var e := maxf(absf(py) / 0.075, absf(n.z) / 0.5)
				if e < 1.0:
					col = col.darkened(0.06)
					col = _stitch(col, e - 0.9, v.y + n.z * 0.1, 0.035, 300.0)
			# 엉덩이 아래·허벅지 안쪽 그늘
			col = col.darkened(0.12 * smoothstep(-0.2, -0.9, n.x * outer_sign) * smoothstep(l0.y - 0.25, l0.y, v.y))
			return col
		b.loft(leg, K.CLOTH, pants, pants.darkened(0.15), sides, sub + 1, Vector3.BACK, false, false, leg_fn)
		b.section = Callable()
		# 무릎: 굽혀도 둥글게 남도록 정강이 뼈에 붙은 둥근 덩어리(두 뼈 사이에서 살이 꺼지는 것을 메운다)
		b.ellipsoid(l1 + Vector3(0, 0.005, 0.006), Vector3(0.056 * w, 0.058, 0.062), ll, K.CLOTH, pants, pants.darkened(0.15),
			sides, Basis(), leg_fn)
		# 무릎 보호대: 정강이 뼈에 붙은 단단한 고무 껍데기(가운데 홈, 밝게 닳은 윗면)와 위·아래 띠.
		# 바지(회색)·장화(갈색)와 명암이 확 달라서 내려다볼 때 무릎 자리가 또렷하다.
		var pad_c := l1 + Vector3(0.0, 0.004, 0.05)
		var pad_fn := func(v: Vector3, n: Vector3, c: Color) -> Color:
			var col := c
			var groove := smoothstep(0.006, 0.0, absf(v.y - pad_c.y)) * smoothstep(0.3, 0.8, n.z)
			col = col.darkened(0.45 * groove)
			col = col.lerp(Color(0.32, 0.32, 0.33), smoothstep(0.55, 0.95, n.z) * smoothstep(0.0, 0.5, n.y) * 0.6)
			return col.lerp(col.lightened(0.12), SpeciesModels.noise3(v * 120.0) * 0.25)
		b.ellipsoid(pad_c, Vector3(0.05 * w, 0.064, 0.024), ll, K.PLASTIC, KNEE_PAD.lightened(0.12), KNEE_PAD, sides,
			Basis(Vector3.RIGHT, deg_to_rad(-8.0)), pad_fn)
		for k in 2:
			var sy := 0.07 if k == 0 else -0.068
			var sb := lu if k == 0 else ll
			var at2 := l1 + Vector3(0.0, sy, 0.004)
			b.loft([
				RigBuilder.pt(at2 + Vector3(0, 0.009, 0), (0.06 if k == 0 else 0.056) * w + 0.004, 0.066, sb),
				RigBuilder.pt(at2 + Vector3(0, -0.009, 0), (0.06 if k == 0 else 0.056) * w + 0.004, 0.066, sb),
			] as Array[RigBuilder.P], K.CLOTH, KNEE_PAD.lightened(0.05), KNEE_PAD, sides, 2, Vector3.BACK, false, false)
		# 바지 밑단을 장화 목 위로 접어 넣은 주름 띠(바지와 장화의 경계가 보이게)
		var cuff_y := l2.y + 0.3
		var cuff_fn := func(v: Vector3, n: Vector3, c: Color) -> Color:
			return c.darkened(0.25 * (0.5 + 0.5 * sin(atan2(n.x, n.z) * 7.0 + v.y * 80.0)))
		b.loft([
			RigBuilder.pt(Vector3(l2.x, cuff_y + 0.035, l2.z), 0.05 * w, 0.054, ll),
			RigBuilder.pt(Vector3(l2.x, cuff_y + 0.005, l2.z + 0.002), 0.06 * w, 0.066, ll),
			RigBuilder.pt(Vector3(l2.x, cuff_y - 0.02, l2.z + 0.002), 0.058 * w, 0.064, ll),
		] as Array[RigBuilder.P], K.CLOTH, pants, pants.darkened(0.2), sides, 2, Vector3.BACK, false, true, cuff_fn)
		# 허벅지 주머니 덮개와 단추
		if lod >= 1:
			var py := knee_y + 0.265
			var at := l0.lerp(l1, (l0.y - py) / (l0.y - l1.y))
			var rx := 0.074 * w
			var flap := at + Vector3(side * (rx + 0.004), 0.0, 0.0)
			b.ellipsoid(flap, Vector3(0.006, 0.018, 0.048), lu, K.CLOTH, pants.darkened(0.08), pants.darkened(0.25), 10)
			b.ellipsoid(flap + Vector3(side * 0.007, -0.006, 0.0), Vector3(0.003, 0.0065, 0.0065), lu, K.METAL,
				HumanoidModel.IRON, HumanoidModel.IRON, 6)


# --- 장화 ---

static func _boots(b: RigBuilder, w: float, sides: int, sub: int, lod: int) -> void:
	# 캐릭터 모델과 같은 장화 색을 조금 짙고 따뜻하게(위에서 내려다보면 하늘빛을 받아 바래 보인다)
	var boot := HumanoidModel.BOOT.lerp(Color(0.26, 0.15, 0.08), 0.45)
	var bw := 0.5 + 0.5 * w
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		var tb := StringName("toe_" + sn)
		var l2 := b.bone_pos(ft)
		var top := l2 + Vector3(0, 0.27, 0)
		var leather_fn := func(v: Vector3, n: Vector3, c: Color) -> Color:
			var col := c
			# 가죽 주름(발목 접히는 곳)과 얼룩, 닳아 밝아진 모서리
			var ankle := smoothstep(0.05, 0.0, absf(v.y - (l2.y + 0.07)))
			col = col.lerp(col.darkened(0.35), ankle * (0.5 + 0.5 * sin(v.y * 220.0 + v.x * 40.0)) * 0.6)
			col = col.lerp(col.lightened(0.18), smoothstep(0.2, 0.6, SpeciesModels.noise3(v * 40.0)) * 0.35)
			# 굽 보강(뒤꿈치 덧댐)
			if n.z < -0.3 and v.y < l2.y + 0.07:
				col = col.darkened(0.15)
				col = _stitch(col, v.y - (l2.y + 0.065), v.x * 3.0, 0.002, 400.0)
			return col
		# 목: 종아리까지(위 끝은 접힌 단)
		b.loft([
			RigBuilder.pt(top + Vector3(0, 0.004, 0), 0.06 * bw, 0.064, ll),
			RigBuilder.pt(top + Vector3(0, -0.02, 0), 0.058 * bw, 0.062, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.13, -0.004), 0.05 * bw, 0.056, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.05, -0.008), 0.05, 0.058, ft),
			RigBuilder.pt(l2 + Vector3(0, 0.0, -0.01), 0.052, 0.062, ft),
		] as Array[RigBuilder.P], K.LEATHER, boot.lightened(0.08), boot, sides, sub, Vector3.BACK, false, true, leather_fn)
		b.loft([
			RigBuilder.pt(top + Vector3(0, 0.01, 0), 0.064 * bw, 0.068, ll),
			RigBuilder.pt(top + Vector3(0, -0.022, 0), 0.064 * bw, 0.068, ll),
		] as Array[RigBuilder.P], K.LEATHER, boot.lightened(0.15), boot, sides, 2, Vector3.BACK, false, false)
		# 발등과 앞코: 뒤꿈치 → 발볼 → 앞코(발가락 쪽은 toe 뼈)
		var toe_fn := func(v: Vector3, n: Vector3, c: Color) -> Color:
			var col: Color = leather_fn.call(v, n, c)
			var zrel := v.z - l2.z
			# 앞코 덧댐: 짙고 매끈, 둘레 박음질
			col = col.lerp(col.darkened(0.12), smoothstep(0.088, 0.096, zrel))
			col = _stitch(col, zrel - 0.093, v.x * 2.0 + v.y, 0.0022, 420.0)
			# 닳은 앞코 끝(위를 보는 면)
			col = col.lerp(col.lightened(0.35), smoothstep(0.13, 0.16, zrel) * smoothstep(-0.2, 0.5, n.y) * 0.55)
			return col
		b.loft([
			RigBuilder.pt(l2 + Vector3(0, -0.03, -0.058), 0.044, 0.044, ft),
			RigBuilder.pt(l2 + Vector3(0, -0.028, 0.01), 0.05, 0.05, ft),
			RigBuilder.pt(l2 + Vector3(0, -0.04, 0.075), 0.05, 0.036, tb),
			RigBuilder.pt(l2 + Vector3(0, -0.05, 0.13), 0.045, 0.028, tb),
			RigBuilder.pt(l2 + Vector3(0, -0.055, 0.16), 0.034, 0.022, tb),
		] as Array[RigBuilder.P], K.LEATHER, boot.lightened(0.12), boot, sides, sub, Vector3.UP, true, true, toe_fn)
		# 고무 밑창: 바닥 홈, 테두리 박음질
		var sole_fn := func(v: Vector3, n: Vector3, c: Color) -> Color:
			var col := c
			if n.y < -0.4:
				col = col.darkened(0.35 * smoothstep(0.2, 0.6, sin(v.z * 190.0)) + 0.1)
			else:
				col = col.lightened(0.08)
				col = _stitch(col, v.y - (l2.y - 0.074), v.z * 2.0, 0.0018, 360.0)
			return col
		b.loft([
			RigBuilder.pt(l2 + Vector3(0, -0.081, -0.066), 0.046, 0.014, ft),
			RigBuilder.pt(l2 + Vector3(0, -0.082, 0.02), 0.054, 0.014, ft),
			RigBuilder.pt(l2 + Vector3(0, -0.082, 0.1), 0.054, 0.013, tb),
			RigBuilder.pt(l2 + Vector3(0, -0.076, 0.168), 0.04, 0.012, tb),
		] as Array[RigBuilder.P], K.PLASTIC, SOLE.lightened(0.1), SOLE, sides, sub, Vector3.UP, true, true, sole_fn)
		# 웰트(밑창과 가죽 사이의 밝은 띠): 발 둘레의 윤곽선
		b.loft([
			RigBuilder.pt(l2 + Vector3(0, -0.07, -0.064), 0.05, 0.008, ft),
			RigBuilder.pt(l2 + Vector3(0, -0.071, 0.02), 0.057, 0.008, ft),
			RigBuilder.pt(l2 + Vector3(0, -0.071, 0.1), 0.056, 0.008, tb),
			RigBuilder.pt(l2 + Vector3(0, -0.066, 0.166), 0.042, 0.008, tb),
		] as Array[RigBuilder.P], K.LEATHER, WELT.lightened(0.08), WELT.darkened(0.2), sides, sub, Vector3.UP, true, true)
		# 혀(발등에서 목 앞까지)
		b.loft([
			RigBuilder.pt(l2 + Vector3(0, -0.005, 0.07), 0.026, 0.01, ft),
			RigBuilder.pt(l2 + Vector3(0, 0.06, 0.052), 0.027, 0.011, ft),
			RigBuilder.pt(l2 + Vector3(0, 0.16, 0.05), 0.026, 0.011, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.285, 0.058), 0.025, 0.012, ll),
		] as Array[RigBuilder.P], K.LEATHER, boot.lightened(0.2), boot, 10, 2, Vector3.BACK, true, true)
		# 끈: 엇갈린 끈, 금속 끈 구멍, 위의 매듭과 늘어진 끈
		var rows := 7 if lod >= 2 else (5 if lod == 1 else 3)
		for i in rows:
			var t := float(i) / float(rows - 1)
			var y := lerpf(l2.y + 0.0, top.y - 0.02, t)
			var bone: StringName = ft if y < l2.y + 0.05 else ll
			var front_z := l2.z + lerpf(0.082, 0.062, smoothstep(0.0, 0.25, t))
			var half := lerpf(0.024, 0.02, t)
			if lod >= 1:
				for sx: float in [-1.0, 1.0]:
					b.ellipsoid(Vector3(l2.x + sx * (half + 0.004), y, front_z - 0.002), Vector3(0.0045, 0.0045, 0.003), bone,
						K.METAL, HumanoidModel.BRASS.darkened(0.2), HumanoidModel.IRON, 6)
			if i < rows - 1:
				var y2 := lerpf(l2.y + 0.0, top.y - 0.02, float(i + 1) / float(rows - 1))
				var dy := y2 - y
				var ang := atan2(dy, half * 2.0)
				for sx: float in [-1.0, 1.0]:
					b.ellipsoid(Vector3(l2.x, y + dy * 0.5, front_z + 0.004 + (0.0015 if sx > 0.0 else 0.0)),
						Vector3(sqrt(half * half * 4.0 + dy * dy) * 0.5, 0.003, 0.0028), bone, K.CLOTH, LACE, LACE.darkened(0.3), 6,
						Basis(Vector3.BACK, sx * ang))
		if lod >= 1:
			var knot := Vector3(l2.x, top.y - 0.02, l2.z + 0.068)
			for sx: float in [-1.0, 1.0]:
				b.ellipsoid(knot + Vector3(sx * 0.016, 0.004, 0.004), Vector3(0.014, 0.008, 0.004), ll, K.CLOTH, LACE, LACE.darkened(0.3),
					8, Basis(Vector3.BACK, sx * 0.35))
				b.loft([
					RigBuilder.pt(knot + Vector3(sx * 0.004, -0.004, 0.006), 0.0028, 0.0028, ll),
					RigBuilder.pt(knot + Vector3(sx * 0.014, -0.03, 0.012), 0.0026, 0.0026, ll),
					RigBuilder.pt(knot + Vector3(sx * 0.018, -0.055, 0.01), 0.0024, 0.0024, ll),
				] as Array[RigBuilder.P], K.CLOTH, LACE, LACE.darkened(0.3), 6, 2)
			# 뒤 고리(신을 때 잡아당기는 가죽 고리)
			b.loft([
				RigBuilder.pt(top + Vector3(-0.012, -0.01, -0.062), 0.004, 0.0025, ll),
				RigBuilder.pt(top + Vector3(-0.008, 0.022, -0.066), 0.004, 0.0025, ll),
				RigBuilder.pt(top + Vector3(0.008, 0.022, -0.066), 0.004, 0.0025, ll),
				RigBuilder.pt(top + Vector3(0.012, -0.01, -0.062), 0.004, 0.0025, ll),
			] as Array[RigBuilder.P], K.LEATHER, boot.lightened(0.1), boot, 6, 2, Vector3.BACK)
