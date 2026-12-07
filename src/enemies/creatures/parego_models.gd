class_name ParegoModels
extends RefCounted
## 5지역 파레고의 블록 몬스터 모델(RigBuilder로 만든 절차적 모델, SpeciesModels가 찾는다). 몬스터는 모두 여러 블록을 조립해 만들었다.
## 좌표: 앞 = -Z, 위 = +Y, 원점 = 몸 아래 땅(m). 태엽 블록새는 원점이 몸 가운데다(공중에 뜬다).
## 재질: 반들한 플라스틱(PLASTIC), 빛나는 약점(GLOW). 블록은 모서리를 조금 깎은 상자(pbox)와 윗면의 둥근 돌기(pstud)로 만든다.
## 몬스터마다 블록 한 칸 크기(u)가 다르다(작은 블록으로 조립한 장난감). 눈은 하얀 둥근 판 위의 까만 둥근 판(오리지널 모양)이다.
## - 조립 병정: 빨간 몸통·노란 머리·파란 다리, 회색 투구와 뾰족한 꼭대기의 빨간 돌기(약점), 긴 블록 창, 파란 방패
## - 꼬마 블록이: 하늘색 2×2 상자 몸에 큰 눈, 머리 위의 금빛 돌기(약점), 작은 검은 발
## - 합체 블록 거인: 하늘색 꼬마 블록이 상자들이 모여 된 몸(몸 곳곳에 눈), 큰 회색 다리, 등의 무지개 이음새(약점)
## - 블록 투척꾼: 주황 몸의 땅딸막한 인형, 등의 커다란 갈색 블록 가방(약점, 알록달록 블록이 삐죽 나왔다)
## - 블록 멍멍이: 모래빛 몸에 갈색 얼룩 블록, 까만 코, 네모 귀, 꼬리 끝 하얀 돌기(약점)
## - 태엽 블록새: 노란 몸과 판 날개, 주황 부리, 등의 회색 태엽 열쇠(약점)
## - 흔들 블록탑: 장식 탑(ParegoDecor.tower)과 똑같은 하얀 받침판 + 2×2 무지개 블록 여덟 단(받침판의 주춧돌이 약점)
## - 무지개 블록 용: 일곱 빛깔 블록을 몸통 마디마다 쌓은 네 발 용, 하얀 뿔, 판 날개, 가슴의 무지개 블록(약점)
## - 보스 「거대 렉오」: 작은 회색 블록을 층층이 쌓은 키 8.5m 거인, 노란 블록 주먹, 검은 눈가리개와 하늘빛 눈, 머리 꼭대기 금빛 돌기(약점),
##   가슴의 무지개빛 핵 블록(약점). 몸을 덮은 알록달록한 갑옷 블록 24개는 따로 붙어 하나씩 떨어진다(REKO_ARMOR).

const K := CreatureMaterials.Kind
const IDS: Array[StringName] = [&"brick_soldier", &"brick_bit", &"brick_titan", &"brick_thrower", &"brick_hound", &"brick_bird",
	&"brick_tower", &"rainbow_dragon", &"giant_reko"]


static func has_model(id: StringName) -> bool:
	return IDS.has(id)


static func build(id: StringName) -> RigBuilder:
	match id:
		&"brick_soldier":
			return brick_soldier()
		&"brick_bit":
			return brick_bit()
		&"brick_titan":
			return brick_titan()
		&"brick_thrower":
			return brick_thrower()
		&"brick_hound":
			return brick_hound()
		&"brick_bird":
			return brick_bird()
		&"brick_tower":
			return brick_tower()
		&"rainbow_dragon":
			return rainbow_dragon()
		&"giant_reko":
			return giant_reko()
	return null


# --- 부품 ---

## 모서리를 깎은 플라스틱 상자(한 뼈에 붙는다)
static func pbox(b: RigBuilder, center: Vector3, size: Vector3, bone_name: StringName, col: Color, basis := Basis.IDENTITY,
		kind: int = K.PLASTIC) -> void:
	var s: RigBuilder.Surf = b._surf(kind)
	var bi := b.bone_index(bone_name)
	var h := size * 0.5
	var r := minf(0.018, minf(h.x, minf(h.y, h.z)) * 0.35)
	var bot := col.darkened(0.12)
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var emit := func(pts: Array, n: Vector3) -> void:
		var base := s.verts.size()
		var wn := (basis * n).normalized()
		for p: Vector3 in pts:
			var wp := center + basis * p
			s.verts.append(wp)
			s.normals.append(wn)
			s.colors.append(b._shade(wp, wn, col, bot, Callable(), kind))
			b._add_weights(s, bi, bi, 0.0)
		b._tri_out(s, base, base + 1, base + 2)
		if pts.size() == 4:
			b._tri_out(s, base, base + 2, base + 3)
	for a in 3:
		var c1 := (a + 1) % 3
		var c2 := (a + 2) % 3
		for sgn: float in [-1.0, 1.0]:
			var n := axes[a] * sgn
			var pts: Array = []
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				pts.append(n * h[a] + axes[c1] * q.x * (h[c1] - r) + axes[c2] * q.y * (h[c2] - r))
			emit.call(pts, n)
	if r <= 0.0:
		return
	for a in 3:
		var c1 := (a + 1) % 3
		var c2 := (a + 2) % 3
		for sa: float in [-1.0, 1.0]:
			for sb: float in [-1.0, 1.0]:
				var p0 := axes[a] * sa * h[a] + axes[c1] * sb * (h[c1] - r) - axes[c2] * (h[c2] - r)
				var p1 := axes[a] * sa * h[a] + axes[c1] * sb * (h[c1] - r) + axes[c2] * (h[c2] - r)
				var p2 := axes[a] * sa * (h[a] - r) + axes[c1] * sb * h[c1] + axes[c2] * (h[c2] - r)
				var p3 := axes[a] * sa * (h[a] - r) + axes[c1] * sb * h[c1] - axes[c2] * (h[c2] - r)
				emit.call([p0, p1, p2, p3], (axes[a] * sa + axes[c1] * sb).normalized())
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				emit.call([Vector3(sx * h.x, sy * (h.y - r), sz * (h.z - r)), Vector3(sx * (h.x - r), sy * h.y, sz * (h.z - r)),
					Vector3(sx * (h.x - r), sy * (h.y - r), sz * h.z)], Vector3(sx, sy, sz).normalized())


## 둥근 돌기(원기둥): 바닥 가운데 bottom에서 basis의 위쪽으로 선다. 윗면 가장자리 법선을 기울여 둥근 모서리처럼 빛난다.
static func pstud(b: RigBuilder, bottom: Vector3, radius: float, height: float, bone_name: StringName, col: Color,
		basis := Basis.IDENTITY, kind: int = K.PLASTIC, sides: int = 12) -> void:
	var s: RigBuilder.Surf = b._surf(kind)
	var bi := b.bone_index(bone_name)
	var up := (basis * Vector3.UP).normalized()
	var sx := (basis * Vector3.RIGHT).normalized()
	var sz := (basis * Vector3.BACK).normalized()
	var top := bottom + up * height
	var base := s.verts.size()
	for i in sides:
		var ang := TAU * float(i) / float(sides)
		var radial := sx * cos(ang) + sz * sin(ang)
		for k in 2:
			var p := (bottom if k == 0 else top) + radial * radius
			var n := radial if k == 0 else (radial + up * 0.35).normalized()
			s.verts.append(p)
			s.normals.append(n)
			s.colors.append(b._shade(p, n, col, col.darkened(0.1), Callable(), kind))
			b._add_weights(s, bi, bi, 0.0)
	for i in sides:
		var j := (i + 1) % sides
		b._tri_out(s, base + i * 2, base + j * 2, base + i * 2 + 1)
		b._tri_out(s, base + j * 2, base + j * 2 + 1, base + i * 2 + 1)
	var cap := s.verts.size()
	s.verts.append(top)
	s.normals.append(up)
	s.colors.append(b._shade(top, up, col, col, Callable(), kind))
	b._add_weights(s, bi, bi, 0.0)
	for i in sides:
		var ang := TAU * float(i) / float(sides)
		var radial := sx * cos(ang) + sz * sin(ang)
		var p := top + radial * radius
		var n := (up + radial * 0.45).normalized()
		s.verts.append(p)
		s.normals.append(n)
		s.colors.append(b._shade(p, n, col, col, Callable(), kind))
		b._add_weights(s, bi, bi, 0.0)
	for i in sides:
		b._tri_out(s, cap, cap + 1 + i, cap + 1 + (i + 1) % sides)


## 블록 하나: 바닥 가운데 bottom, nx × nz 칸(칸 크기 u), 높이 h. studs면 윗면에 돌기(hide 사각형 안은 뺀다, 몸 기준 x·z).
static func pbrick(b: RigBuilder, u: float, bottom: Vector3, nx: int, nz: int, h: float, bone_name: StringName, col: Color,
		studs: bool = true, basis := Basis.IDENTITY, hide := Rect2()) -> void:
	var size := Vector3(nx * u - u * 0.03, h, nz * u - u * 0.03)
	pbox(b, bottom + basis * Vector3(0, h * 0.5, 0), size, bone_name, col, basis)
	if not studs:
		return
	for iz in nz:
		for ix in nx:
			var local := Vector3((ix + 0.5 - nx * 0.5) * u, h, (iz + 0.5 - nz * 0.5) * u)
			if hide.size != Vector2.ZERO and hide.has_point(Vector2(local.x, local.z)):
				continue
			pstud(b, bottom + basis * local, u * 0.3, u * 0.21, bone_name, col, basis)


## 동그란 눈: 하얀 둥근 판 위의 까만 둥근 판. forward 쪽을 본다.
static func eye(b: RigBuilder, at: Vector3, radius: float, bone_name: StringName, forward := Vector3.FORWARD) -> void:
	var basis := _basis_up(forward)
	pstud(b, at, radius, radius * 0.25, bone_name, Color(0.96, 0.96, 0.94), basis, K.PLASTIC, 14)
	pstud(b, at + forward.normalized() * radius * 0.25, radius * 0.5, radius * 0.2, bone_name, Color(0.03, 0.03, 0.04), basis, K.PLASTIC, 12)
	pstud(b, at + forward.normalized() * radius * 0.45 + Vector3(radius * 0.18, radius * 0.18, 0), radius * 0.14, radius * 0.06, bone_name,
		Color(1, 1, 1), basis, K.GLOW, 8)


## 위(+Y)가 dir을 보는 basis
static func _basis_up(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var ref := Vector3.UP if absf(y.y) < 0.9 else Vector3.BACK
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


## 빛나는 상자(약점·눈빛)
static func glow_box(b: RigBuilder, center: Vector3, size: Vector3, bone_name: StringName, col: Color, basis := Basis.IDENTITY) -> void:
	pbox(b, center, size, bone_name, col, basis, K.GLOW)


# --- 조립 병정 ---

## 빨간 몸통·노란 머리·파란 다리의 블록 병정. 회색 투구 위 뾰족한 꼭대기의 빨간 돌기(약점), 오른손 긴 블록 창, 왼팔 파란 방패.
static func brick_soldier() -> RigBuilder:
	var s := 1.06
	var u := 0.12 * s
	var b := RigBuilder.new()
	b.fur = 0.0
	var red := ParegoKit.RED
	var blue := ParegoKit.BLUE
	var yellow := ParegoKit.YELLOW
	var grey := ParegoKit.GREY
	var black := ParegoKit.BLACK
	CityModels.biped_bones(b, s)
	# 다리: 파란 1×2 블록 기둥, 검은 발판
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		pbox(b, b.bone_pos(lu) + Vector3(0, -0.2, 0) * s, Vector3(0.2, 0.44, 0.26) * s, lu, blue)
		pbox(b, b.bone_pos(ll) + Vector3(0, -0.2, 0) * s, Vector3(0.2, 0.42, 0.24) * s, ll, blue.darkened(0.08))
		pbrick(b, u, b.bone_pos(ft) - Vector3(0, 0.08, 0.06) * s, 2, 3, 0.09 * s, ft, black, true)
	# 골반·허리띠·몸통(빨간 블록 두 단), 가슴의 노란 배지
	pbrick(b, u, b.bone_pos(&"root") - Vector3(0, 0.08, 0) * s, 4, 3, 0.14 * s, &"root", grey, false)
	pbox(b, Vector3(0, 1.08, 0) * s, Vector3(0.5, 0.08, 0.34) * s, &"spine", ParegoKit.WHITE)
	pbrick(b, u, Vector3(0, 1.12, 0) * s, 4, 3, 0.22 * s, &"chest", red, false)
	pbrick(b, u, Vector3(0, 1.34, 0) * s, 4, 3, 0.2 * s, &"chest", red.lightened(0.04), true, Basis.IDENTITY, Rect2(-0.12 * s, -0.1 * s, 0.24 * s, 0.2 * s))
	pbox(b, Vector3(0, 1.32, -0.2) * s, Vector3(0.14, 0.14, 0.03) * s, &"chest", yellow)
	# 팔: 빨간 위팔, 노란 아래팔, 회색 둥근 주먹
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		pbox(b, (b.bone_pos(au) + b.bone_pos(al)) * 0.5, Vector3(0.14, 0.34, 0.14) * s, au, red)
		pbox(b, (b.bone_pos(al) + b.bone_pos(hd)) * 0.5, Vector3(0.13, 0.3, 0.13) * s, al, yellow)
		pstud(b, b.bone_pos(hd) - Vector3(0, 0.1, 0) * s, 0.08 * s, 0.12 * s, hd, grey)
	# 머리: 노란 2×2 블록, 동그란 눈, 까만 입 판
	pbrick(b, u, Vector3(0, 1.55, 0) * s, 2, 2, 0.24 * s, &"head", yellow, false)
	for side: float in [-1.0, 1.0]:
		eye(b, Vector3(side * 0.055, 1.69, -0.125) * s, 0.04 * s, &"head")
	pbox(b, Vector3(0, 1.6, -0.122) * s, Vector3(0.1, 0.02, 0.01) * s, &"head", black)
	# 투구: 회색 판과 뾰족한 원뿔 꼭대기, 맨 위의 빨간 돌기(약점)
	pbrick(b, u, Vector3(0, 1.79, 0) * s, 3, 3, 0.06 * s, &"head", grey, false)
	b.cone(Vector3(0, 1.85, 0) * s, Vector3(0, 2.02, 0) * s, 0.09 * s, &"head", K.PLASTIC, grey.lightened(0.1), Vector3.ZERO, 10)
	pstud(b, Vector3(0, 2.0, 0) * s, 0.06 * s, 0.08 * s, &"head", red)
	# 창: 오른손에서 앞으로 길게(회색 둥근 막대, 주황 끝)
	var hr := b.bone_pos(&"hand_r") - Vector3(0, 0.1, 0) * s
	var tip := hr + Vector3(0, 0.1, -1.5) * s
	CityModels.tube(b, hr + Vector3(0, -0.04, 0.55) * s, tip, 0.03 * s, 0.03 * s, &"hand_r", K.PLASTIC, grey.darkened(0.2), 8)
	b.cone(tip, tip + Vector3(0, 0.0, -0.3) * s, 0.07 * s, &"hand_r", K.PLASTIC, ParegoKit.ORANGE, Vector3.ZERO, 8)
	# 방패: 왼팔 바깥의 파란 판, 가운데 하얀 둥근 판
	var hl := b.bone_pos(&"arm_lower_l") + Vector3(-0.1, -0.05, -0.02) * s
	pbox(b, hl, Vector3(0.05, 0.46, 0.36) * s, &"arm_lower_l", blue)
	pstud(b, hl + Vector3(-0.025, 0, 0) * s, 0.09 * s, 0.03 * s, &"arm_lower_l", ParegoKit.WHITE, _basis_up(Vector3.LEFT))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.07, 0) * s))
	b.socket(&"helm", &"head", Transform3D(Basis(), Vector3(0, 0.42, 0) * s))
	b.socket(&"hand_r", &"hand_r", Transform3D(Basis(), Vector3(0, -0.06, 0)))
	return b


# --- 꼬마 블록이 ---

## 하늘색 2×2 상자 몸(높이 두 단)에 큰 눈, 윗면 돌기 넷 가운데 금빛 반짝 돌기(약점), 작은 검은 발과 1×1 팔.
static func brick_bit() -> RigBuilder:
	var b := RigBuilder.new()
	b.fur = 0.0
	var body := ParegoKit.AZURE
	var u := 0.3
	b.bone(&"root", &"", Vector3(0, 0.38, 0))
	b.bone(&"chest", &"root", Vector3(0, 0.42, 0))
	b.bone(&"neck", &"chest", Vector3(0, 0.6, 0))
	b.bone(&"head", &"neck", Vector3(0, 0.7, 0))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.bone(StringName("hl_upper_" + sn), &"root", Vector3(side * 0.15, 0.2, 0.02))
		b.bone(StringName("hl_lower_" + sn), StringName("hl_upper_" + sn), Vector3(side * 0.15, 0.1, 0.02))
		b.bone(StringName("hl_foot_" + sn), StringName("hl_lower_" + sn), Vector3(side * 0.15, 0.03, 0.0))
		b.bone(StringName("fl_upper_" + sn), &"chest", Vector3(side * 0.31, 0.44, -0.02))
		b.bone(StringName("fl_lower_" + sn), StringName("fl_upper_" + sn), Vector3(side * 0.36, 0.36, -0.04))
	# 몸: 2×2 블록 두 단(가운데 이음 줄이 보인다)
	pbox(b, Vector3(0, 0.31, 0), Vector3(0.58, 0.29, 0.58), &"chest", body)
	pbox(b, Vector3(0, 0.6, 0), Vector3(0.58, 0.29, 0.58), &"head", body.lightened(0.05))
	for iz in 2:
		for ix in 2:
			var gold := ix == 1 and iz == 0
			var at := Vector3((ix - 0.5) * u, 0.745, (iz - 0.5) * u)
			pstud(b, at, u * 0.3 * (1.15 if gold else 1.0), u * 0.22, &"head", Color(1.0, 0.85, 0.3) if gold else body)
	for side: float in [-1.0, 1.0]:
		eye(b, Vector3(side * 0.12, 0.6, -0.29), 0.085, &"head")
	pbox(b, Vector3(0, 0.5, -0.292), Vector3(0.12, 0.025, 0.01), &"head", ParegoKit.BLACK)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		pbox(b, Vector3(side * 0.15, 0.06, -0.05), Vector3(0.18, 0.1, 0.3), StringName("hl_foot_" + sn), ParegoKit.BLACK)
		pbox(b, Vector3(side * 0.15, 0.14, 0.02), Vector3(0.1, 0.12, 0.1), StringName("hl_lower_" + sn), ParegoKit.YELLOW)
		pbox(b, Vector3(side * 0.36, 0.38, -0.03), Vector3(0.12, 0.16, 0.12), StringName("fl_upper_" + sn), ParegoKit.YELLOW)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, -0.1, 0)))
	b.socket(&"top", &"head", Transform3D(Basis(), Vector3(u * 0.5, 0.06, -u * 0.5)))
	return b


# --- 합체 블록 거인 ---

## 꼬마 블록이 상자들이 모여 된 거인(3.2m): 몸통은 하늘·노랑·빨강 상자 여섯(곳곳에 눈), 큰 회색 다리,
## 머리는 큰 꼬마 블록이 하나(금빛 돌기 왕관), 등의 무지개 이음새(빛나는 띠, 약점).
static func brick_titan() -> RigBuilder:
	var s := 1.9
	var b := RigBuilder.new()
	b.fur = 0.0
	CityModels.biped_bones(b, s)
	var cube_cols: Array[Color] = [ParegoKit.AZURE, ParegoKit.YELLOW, ParegoKit.RED, ParegoKit.AZURE, ParegoKit.LIME, ParegoKit.ORANGE]
	# 다리: 회색 큰 블록 기둥
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		pbox(b, b.bone_pos(lu) + Vector3(0, -0.2, 0) * s, Vector3(0.26, 0.44, 0.28) * s, lu, ParegoKit.GREY)
		pbox(b, b.bone_pos(ll) + Vector3(0, -0.2, 0) * s, Vector3(0.24, 0.42, 0.26) * s, ll, ParegoKit.DARK_GREY)
		pbrick(b, 0.2, b.bone_pos(ft) - Vector3(0, 0.07, 0.07) * s, 3, 4, 0.14 * s * 0.5, ft, ParegoKit.BLACK, true)
	# 몸통: 꼬마 블록이 상자 3×2(앞 줄 셋에는 눈)
	pbox(b, Vector3(0, 0.98, 0) * s, Vector3(0.5, 0.12, 0.34) * s, &"root", ParegoKit.DARK_GREY)
	var cube := 0.27 * s
	for row in 2:
		for col in 3:
			var at := Vector3((col - 1) * cube, (1.1 + row * 0.28) * s, 0)
			var c := cube_cols[(row * 3 + col) % cube_cols.size()]
			pbox(b, at + Vector3(0, cube * 0.5, 0), Vector3(cube * 0.97, cube * 0.97, cube * 1.25), &"chest", c)
			if (row + col) % 2 == 0:
				for side: float in [-1.0, 1.0]:
					eye(b, at + Vector3(side * cube * 0.2, cube * 0.6, -cube * 0.63), cube * 0.12, &"chest")
	# 어깨 위 돌기
	for col in 3:
		pstud(b, Vector3((col - 1) * cube, (1.1 + 2 * 0.28) * s, -cube * 0.25), cube * 0.12, cube * 0.08, &"chest", ParegoKit.WHITE)
	# 등의 무지개 이음새(약점): 몸통 뒤의 빛나는 띠 셋
	for k in 3:
		var col := ParegoKit.RAINBOW[(k * 2) % ParegoKit.RAINBOW.size()]
		glow_box(b, Vector3(0, (1.2 + k * 0.14) * s, cube * 0.64), Vector3(cube * 2.2, 0.05 * s, 0.03 * s), &"chest", col)
	# 팔: 상자 두 개씩, 주먹은 큰 노란 상자
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		pbox(b, (b.bone_pos(au) + b.bone_pos(al)) * 0.5 + Vector3(side * 0.04, 0, 0) * s, Vector3(0.2, 0.3, 0.2) * s, au, ParegoKit.AZURE)
		pbox(b, (b.bone_pos(al) + b.bone_pos(hd)) * 0.5 + Vector3(side * 0.04, 0, 0) * s, Vector3(0.19, 0.28, 0.19) * s, al, ParegoKit.RED)
		pbrick(b, 0.2, b.bone_pos(hd) - Vector3(-side * 0.04, 0.2, 0) * s, 2, 2, 0.2 * s, hd, ParegoKit.YELLOW, true)
	# 머리: 큰 꼬마 블록이 하나, 금빛 돌기 왕관
	pbox(b, Vector3(0, 1.73, 0) * s, Vector3(0.3, 0.26, 0.3) * s, &"head", ParegoKit.AZURE.lightened(0.05))
	for side: float in [-1.0, 1.0]:
		eye(b, Vector3(side * 0.07, 1.76, -0.15) * s, 0.045 * s, &"head")
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI * 0.25
		pstud(b, Vector3(cos(a) * 0.08, 1.86, sin(a) * 0.08) * s, 0.035 * s, 0.05 * s, &"head", Color(1.0, 0.82, 0.25))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.1, 0) * s))
	b.socket(&"seam", &"chest", Transform3D(Basis(), Vector3(0, -0.05, 0.14) * s))
	b.socket(&"hand_r", &"hand_r", Transform3D(Basis(), Vector3(0, -0.15, 0) * s))
	return b


# --- 블록 투척꾼 ---

## 주황 몸의 땅딸막한 블록 인형(1.4m): 하얀 머리, 동그란 눈, 등의 커다란 갈색 블록 가방(약점, 알록달록 블록이 삐죽 나왔다).
static func brick_thrower() -> RigBuilder:
	var s := 0.78
	var u := 0.12
	var b := RigBuilder.new()
	b.fur = 0.0
	CityModels.biped_bones(b, s)
	var body := ParegoKit.ORANGE
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		pbox(b, b.bone_pos(lu) + Vector3(0, -0.2, 0) * s, Vector3(0.24, 0.44, 0.26) * s, lu, ParegoKit.DARK_GREY)
		pbox(b, b.bone_pos(ll) + Vector3(0, -0.2, 0) * s, Vector3(0.22, 0.42, 0.24) * s, ll, ParegoKit.DARK_GREY.lightened(0.08))
		pbrick(b, u, b.bone_pos(ft) - Vector3(0, 0.08, 0.05) * s, 2, 3, 0.1 * s, ft, ParegoKit.BROWN, true)
	# 몸통: 넓적한 주황 블록 두 단
	pbrick(b, u, Vector3(0, 0.92, 0) * s, 5, 3, 0.22 * s, &"spine", body.darkened(0.06), false)
	pbrick(b, u, Vector3(0, 1.14, 0) * s, 5, 3, 0.24 * s, &"chest", body, true, Basis.IDENTITY, Rect2(-0.18, -0.2, 0.36, 0.4))
	# 머리: 하얀 2×2 블록, 동그란 눈, 웃는 입
	pbrick(b, u, Vector3(0, 1.48, 0) * s, 3, 3, 0.26 * s, &"head", ParegoKit.WHITE, true)
	for side: float in [-1.0, 1.0]:
		eye(b, Vector3(side * 0.08, 1.64, -0.18) * s, 0.05 * s, &"head")
	pbox(b, Vector3(0, 1.55, -0.177) * s, Vector3(0.12, 0.025, 0.01) * s, &"head", ParegoKit.BLACK)
	# 등의 블록 가방: 갈색 상자와 위로 삐죽 나온 알록달록 블록
	var bag := Vector3(0, 1.18, 0.28) * s
	pbox(b, bag, Vector3(0.46, 0.5, 0.28) * s, &"chest", ParegoKit.BROWN)
	pbox(b, bag + Vector3(0, -0.05, 0.145) * s, Vector3(0.3, 0.2, 0.02) * s, &"chest", ParegoKit.DARK_BROWN)
	var poke: Array[Color] = [ParegoKit.RED, ParegoKit.YELLOW, ParegoKit.BLUE, ParegoKit.LIME]
	for k in 4:
		pbrick(b, 0.1, bag + Vector3((k - 1.5) * 0.1, 0.22, (0.04 if k % 2 == 0 else -0.04)) * s, 1, 2, 0.12 * s, &"chest",
			poke[k], true, Basis(Vector3.BACK, (k - 1.5) * 0.15))
	# 팔: 굵은 주황 팔과 노란 손
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		pbox(b, (b.bone_pos(au) + b.bone_pos(al)) * 0.5, Vector3(0.16, 0.32, 0.16) * s, au, body)
		pbox(b, (b.bone_pos(al) + b.bone_pos(hd)) * 0.5, Vector3(0.15, 0.3, 0.15) * s, al, body.lightened(0.05))
		pstud(b, b.bone_pos(hd) - Vector3(0, 0.1, 0) * s, 0.09 * s, 0.12 * s, hd, ParegoKit.YELLOW)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.0, 0) * s))
	b.socket(&"bag", &"chest", Transform3D(Basis(), Vector3(0, -0.1, 0.28) * s))
	b.socket(&"hand_r", &"hand_r", Transform3D(Basis(), Vector3(0, -0.08, 0)))
	return b


# --- 블록 멍멍이 ---

## 모래빛 몸에 갈색 얼룩 블록을 얹은 블록 강아지: 네모 머리와 까만 코, 접힌 네모 귀, 1×1 다리, 꼬리 끝 하얀 돌기(약점).
static func brick_hound() -> RigBuilder:
	var b := RigBuilder.new()
	b.fur = 0.0
	var tan := ParegoKit.TAN
	var brown := ParegoKit.BROWN
	b.bone(&"root", &"", Vector3(0, 0.62, 0))
	b.bone(&"pelvis", &"root", Vector3(0, 0.62, 0.32))
	b.bone(&"spine", &"root", Vector3(0, 0.63, 0.0))
	b.bone(&"chest", &"spine", Vector3(0, 0.64, -0.3))
	b.bone(&"neck", &"chest", Vector3(0, 0.76, -0.44))
	b.bone(&"head", &"neck", Vector3(0, 0.86, -0.56))
	b.bone(&"jaw", &"head", Vector3(0, 0.76, -0.68))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.bone(StringName("ear_" + sn), &"head", Vector3(side * 0.13, 1.03, -0.52))
		b.bone(StringName("fl_upper_" + sn), &"chest", Vector3(side * 0.17, 0.56, -0.32))
		b.bone(StringName("fl_lower_" + sn), StringName("fl_upper_" + sn), Vector3(side * 0.17, 0.3, -0.32))
		b.bone(StringName("fl_foot_" + sn), StringName("fl_lower_" + sn), Vector3(side * 0.17, 0.06, -0.34))
		b.bone(StringName("hl_upper_" + sn), &"pelvis", Vector3(side * 0.17, 0.56, 0.36))
		b.bone(StringName("hl_lower_" + sn), StringName("hl_upper_" + sn), Vector3(side * 0.17, 0.3, 0.38))
		b.bone(StringName("hl_meta_" + sn), StringName("hl_lower_" + sn), Vector3(side * 0.17, 0.16, 0.4))
		b.bone(StringName("hl_foot_" + sn), StringName("hl_meta_" + sn), Vector3(side * 0.17, 0.06, 0.38))
	b.bone(&"tail1", &"pelvis", Vector3(0, 0.72, 0.5))
	b.bone(&"tail2", &"tail1", Vector3(0, 0.84, 0.6))
	b.bone(&"tail3", &"tail2", Vector3(0, 0.96, 0.66))
	# 몸통: 모래빛 블록 둘(앞·뒤)과 등의 갈색 얼룩 판
	pbox(b, Vector3(0, 0.63, -0.18), Vector3(0.42, 0.34, 0.46), &"chest", tan)
	pbox(b, Vector3(0, 0.62, 0.24), Vector3(0.4, 0.32, 0.42), &"pelvis", tan.darkened(0.04))
	pbrick(b, 0.1, Vector3(0.06, 0.8, -0.2), 2, 3, 0.05, &"chest", brown, true)
	pbrick(b, 0.1, Vector3(-0.08, 0.78, 0.26), 2, 2, 0.05, &"pelvis", brown, true)
	# 머리: 네모 머리, 앞으로 내민 주둥이, 까만 코, 눈, 접힌 귀
	pbox(b, Vector3(0, 0.88, -0.54), Vector3(0.32, 0.28, 0.28), &"head", tan.lightened(0.04))
	pbox(b, Vector3(0, 0.8, -0.74), Vector3(0.2, 0.14, 0.18), &"jaw", tan)
	pstud(b, Vector3(0, 0.84, -0.83), 0.04, 0.03, &"jaw", ParegoKit.BLACK, _basis_up(Vector3.FORWARD))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		eye(b, Vector3(side * 0.08, 0.94, -0.68), 0.04, &"head")
		pbox(b, Vector3(side * 0.16, 0.98, -0.52), Vector3(0.08, 0.16, 0.12), StringName("ear_" + sn), brown, Basis(Vector3.BACK, side * 0.4))
	# 다리: 1×1 블록 기둥과 검은 발
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		for front: bool in [true, false]:
			var pre := "fl_" if front else "hl_"
			var up := StringName(pre + "upper_" + sn)
			var lo := StringName(pre + "lower_" + sn)
			var ft := StringName(pre + "foot_" + sn)
			pbox(b, (b.bone_pos(up) + b.bone_pos(lo)) * 0.5, Vector3(0.12, 0.28, 0.12), up, tan.darkened(0.06))
			pbox(b, (b.bone_pos(lo) + b.bone_pos(ft)) * 0.5, Vector3(0.11, 0.26, 0.11), lo, tan.darkened(0.1))
			pbox(b, b.bone_pos(ft) + Vector3(0, -0.02, -0.03), Vector3(0.13, 0.06, 0.18), ft, ParegoKit.BLACK)
	# 꼬리: 1×1 블록 셋, 끝의 하얀 돌기(약점)
	pbox(b, Vector3(0, 0.78, 0.55), Vector3(0.08, 0.14, 0.08), &"tail1", brown, Basis(Vector3.RIGHT, -0.5))
	pbox(b, Vector3(0, 0.9, 0.63), Vector3(0.08, 0.14, 0.08), &"tail2", brown, Basis(Vector3.RIGHT, -0.3))
	pstud(b, Vector3(0, 0.98, 0.67), 0.07, 0.08, &"tail3", ParegoKit.WHITE)
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.02, -0.06)))
	b.socket(&"mouth", &"jaw", Transform3D(Basis(), Vector3(0, 0, -0.1)))
	b.socket(&"tail_tip", &"tail3", Transform3D(Basis(), Vector3(0, 0.06, 0.01)))
	return b


# --- 태엽 블록새 ---

## 노란 블록 몸과 판 날개, 주황 부리, 동그란 눈, 꽁지판, 등의 회색 태엽 열쇠(약점). 원점은 몸 가운데.
static func brick_bird() -> RigBuilder:
	var b := RigBuilder.new()
	b.fur = 0.0
	var yellow := ParegoKit.YELLOW
	b.bone(&"root", &"", Vector3.ZERO)
	b.bone(&"head", &"root", Vector3(0, 0.12, -0.32))
	b.bone(&"jaw", &"head", Vector3(0, 0.1, -0.46))
	b.bone(&"key", &"root", Vector3(0, 0.26, 0.12))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.bone(StringName("wing_upper_" + sn), &"root", Vector3(side * 0.22, 0.06, 0))
		b.bone(StringName("wing_lower_" + sn), StringName("wing_upper_" + sn), Vector3(side * 0.62, 0.06, 0.04))
	pbox(b, Vector3(0, 0, 0.02), Vector3(0.42, 0.36, 0.6), &"root", yellow)
	pbrick(b, 0.1, Vector3(0, 0.18, 0.08), 2, 3, 0.04, &"root", yellow.darkened(0.08), true)
	pbox(b, Vector3(0, 0.15, -0.36), Vector3(0.3, 0.28, 0.28), &"head", yellow.lightened(0.04))
	b.cone(Vector3(0, 0.12, -0.5), Vector3(0, 0.1, -0.7), 0.07, &"jaw", K.PLASTIC, ParegoKit.ORANGE, Vector3.ZERO, 8)
	for side: float in [-1.0, 1.0]:
		eye(b, Vector3(side * 0.15, 0.2, -0.4), 0.05, &"head", Vector3(side * 0.6, 0, -0.8))
	# 날개: 노란 판 두 겹(안쪽·바깥쪽), 끝의 주황 판
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var wu := StringName("wing_upper_" + sn)
		var wl := StringName("wing_lower_" + sn)
		pbrick(b, 0.1, Vector3(side * 0.42, 0.03, 0.02), 4, 4, 0.04, wu, yellow, true)
		pbrick(b, 0.1, Vector3(side * 0.82, 0.03, 0.05), 4, 3, 0.035, wl, yellow.lightened(0.05), true)
		pbox(b, Vector3(side * 1.02, 0.05, 0.06), Vector3(0.06, 0.04, 0.3), wl, ParegoKit.ORANGE)
	# 꽁지판
	pbrick(b, 0.1, Vector3(0, 0.02, 0.36), 3, 2, 0.04, &"root", ParegoKit.ORANGE, true, Basis(Vector3.RIGHT, -0.25))
	# 다리(접은 발)
	for side: float in [-1.0, 1.0]:
		pbox(b, Vector3(side * 0.1, -0.22, 0.05), Vector3(0.05, 0.1, 0.05), &"root", ParegoKit.ORANGE)
	# 태엽 열쇠: 회색 막대와 두 고리판
	pbox(b, Vector3(0, 0.3, 0.12), Vector3(0.05, 0.1, 0.05), &"key", ParegoKit.GREY)
	for side: float in [-1.0, 1.0]:
		pbox(b, Vector3(side * 0.08, 0.38, 0.12), Vector3(0.12, 0.1, 0.03), &"key", ParegoKit.GREY.lightened(0.1))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.03, -0.04)))
	b.socket(&"key", &"key", Transform3D(Basis(), Vector3(0, 0.1, 0)))
	return b


# --- 흔들 블록탑 ---

## 탑 높이(블록 단 수): 장식 탑(ParegoDecor.tower)과 같은 크기
const TOWER_LEVELS := 8


## 장식 탑과 똑같은 하얀 4×4 받침판 + 2×2 무지개 블록 여덟 단(블록 크기도 세상 블록과 같다). 받침판은 base 뼈,
## 블록 기둥은 root 뼈(받침판 위 가운데가 축)라서 기둥만 넘어진다. mid·top은 판정 상자를 붙이는 자리.
static func brick_tower() -> RigBuilder:
	var b := RigBuilder.new()
	b.fur = 0.0
	var u := ParegoKit.U
	var bh := ParegoKit.BRICK_H
	var ph := ParegoKit.PLATE_H
	b.bone(&"base", &"", Vector3.ZERO)
	b.bone(&"root", &"base", Vector3(0, ph, 0))
	b.bone(&"mid", &"root", Vector3(0, ph + bh * 2.0, 0))
	b.bone(&"top", &"mid", Vector3(0, ph + bh * 6.0, 0))
	pbrick(b, u, Vector3.ZERO, 4, 4, ph, &"base", ParegoKit.WHITE, true, Basis.IDENTITY, Rect2(-u, -u, 2.0 * u, 2.0 * u))
	for k in TOWER_LEVELS:
		var bone := &"root" if k < 2 else (&"mid" if k < 6 else &"top")
		var col := ParegoKit.RAINBOW[k % ParegoKit.RAINBOW.size()]
		pbrick(b, u, Vector3(0, ph + k * bh, 0), 2, 2, bh, bone, col, k == TOWER_LEVELS - 1)
	b.socket(&"mid", &"mid", Transform3D(Basis(), Vector3(0, bh * 1.5, 0)))
	b.socket(&"top", &"top", Transform3D(Basis(), Vector3(0, bh * 1.0, 0)))
	b.socket(&"head", &"top", Transform3D(Basis(), Vector3(0, bh * 2.0, 0)))
	return b


# --- 무지개 블록 용 ---

## 일곱 빛깔 블록을 몸통 마디마다 쌓은 네 발 용(몸길이 약 6m, 등 높이 2.2m): 마디마다 다른 빛깔, 등줄기의 흰 돌기 줄,
## 네모 머리와 하얀 뿔·까만 콧구멍·동그란 눈, 판 날개 둘, 점점 가늘어지는 블록 꼬리, 가슴의 빛나는 무지개 블록(약점).
static func rainbow_dragon() -> RigBuilder:
	var s := 2.6
	var b := RigBuilder.new()
	b.fur = 0.0
	var P := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) * s
	b.bone(&"root", &"", P.call(0, 0.62, 0))
	b.bone(&"pelvis", &"root", P.call(0, 0.64, 0.34))
	b.bone(&"spine", &"root", P.call(0, 0.66, 0.0))
	b.bone(&"chest", &"spine", P.call(0, 0.68, -0.32))
	b.bone(&"neck", &"chest", P.call(0, 0.86, -0.5))
	b.bone(&"head", &"neck", P.call(0, 1.0, -0.66))
	b.bone(&"jaw", &"head", P.call(0, 0.92, -0.8))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.bone(StringName("ear_" + sn), &"head", P.call(side * 0.1, 1.12, -0.62))
		b.bone(StringName("wing_" + sn), &"chest", P.call(side * 0.2, 0.86, -0.26))
		b.bone(StringName("fl_upper_" + sn), &"chest", P.call(side * 0.2, 0.58, -0.36))
		b.bone(StringName("fl_lower_" + sn), StringName("fl_upper_" + sn), P.call(side * 0.2, 0.3, -0.36))
		b.bone(StringName("fl_foot_" + sn), StringName("fl_lower_" + sn), P.call(side * 0.2, 0.06, -0.38))
		b.bone(StringName("hl_upper_" + sn), &"pelvis", P.call(side * 0.2, 0.58, 0.4))
		b.bone(StringName("hl_lower_" + sn), StringName("hl_upper_" + sn), P.call(side * 0.2, 0.3, 0.42))
		b.bone(StringName("hl_meta_" + sn), StringName("hl_lower_" + sn), P.call(side * 0.2, 0.16, 0.44))
		b.bone(StringName("hl_foot_" + sn), StringName("hl_meta_" + sn), P.call(side * 0.2, 0.06, 0.42))
	b.bone(&"tail1", &"pelvis", P.call(0, 0.66, 0.6))
	b.bone(&"tail2", &"tail1", P.call(0, 0.6, 0.86))
	b.bone(&"tail3", &"tail2", P.call(0, 0.52, 1.1))
	var rb := ParegoKit.RAINBOW
	# 몸통 마디: 앞에서 뒤로 빨강 → 보라
	var segs: Array[Array] = [[&"chest", -0.34, 0.36], [&"chest", -0.18, 0.4], [&"spine", 0.0, 0.42], [&"pelvis", 0.18, 0.4],
		[&"pelvis", 0.34, 0.34]]
	for i in segs.size():
		var seg: Array = segs[i]
		var z: float = seg[1]
		var w: float = seg[2]
		pbox(b, P.call(0, 0.66, z), Vector3(w, 0.34, 0.15) * s, seg[0], rb[i % rb.size()])
		# 등줄기 돌기
		pstud(b, P.call(0, 0.83, z), 0.04 * s, 0.05 * s, seg[0], ParegoKit.WHITE)
		pstud(b, P.call(0.1, 0.83, z), 0.03 * s, 0.03 * s, seg[0], rb[(i + 1) % rb.size()])
		pstud(b, P.call(-0.1, 0.83, z), 0.03 * s, 0.03 * s, seg[0], rb[(i + 1) % rb.size()])
	# 배판
	pbox(b, P.call(0, 0.5, 0), Vector3(0.3, 0.04, 0.78) * s, &"spine", ParegoKit.WHITE)
	# 가슴의 무지개 블록(약점): 빛나는 상자
	glow_box(b, P.call(0, 0.62, -0.425), Vector3(0.16, 0.16, 0.03) * s, &"chest", Color(1.0, 0.55, 0.85))
	# 목과 머리
	pbox(b, P.call(0, 0.86, -0.5), Vector3(0.18, 0.24, 0.14) * s, &"neck", rb[0].lightened(0.05))
	pbox(b, P.call(0, 1.0, -0.66), Vector3(0.24, 0.2, 0.22) * s, &"head", ParegoKit.RED)
	pbox(b, P.call(0, 0.94, -0.84), Vector3(0.2, 0.12, 0.18) * s, &"jaw", ParegoKit.RED.lightened(0.05))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		eye(b, P.call(side * 0.07, 1.06, -0.775), 0.035 * s, &"head")
		b.cone(P.call(side * 0.08, 1.1, -0.6), P.call(side * 0.12, 1.28, -0.5), 0.035 * s, StringName("ear_" + sn), K.PLASTIC,
			ParegoKit.WHITE, Vector3.ZERO, 8)
		pstud(b, P.call(side * 0.04, 0.98, -0.93), 0.015 * s, 0.01 * s, &"jaw", ParegoKit.BLACK, _basis_up(Vector3.FORWARD))
	# 날개: 보라·하늘 판(뼈대 블록 + 막 판)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var wb := StringName("wing_" + sn)
		pbox(b, P.call(side * 0.42, 0.98, -0.24), Vector3(0.46, 0.04, 0.06) * s, wb, ParegoKit.PURPLE, Basis(Vector3.BACK, side * 0.35))
		pbrick(b, 0.08 * s, P.call(side * 0.42, 0.92, -0.12), 5, 3, 0.02 * s, wb, ParegoKit.AZURE, true, Basis(Vector3.BACK, side * 0.35))
	# 다리: 굵은 블록
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		for front: bool in [true, false]:
			var pre := "fl_" if front else "hl_"
			var up := StringName(pre + "upper_" + sn)
			var lo := StringName(pre + "lower_" + sn)
			var ft := StringName(pre + "foot_" + sn)
			var col := rb[(1 if front else 4) % rb.size()]
			pbox(b, (b.bone_pos(up) + b.bone_pos(lo)) * 0.5, Vector3(0.12, 0.28, 0.14) * s, up, col)
			pbox(b, (b.bone_pos(lo) + b.bone_pos(ft)) * 0.5, Vector3(0.11, 0.26, 0.12) * s, lo, col.darkened(0.08))
			pbox(b, b.bone_pos(ft) + P.call(0, -0.02, -0.03), Vector3(0.15, 0.06, 0.2) * s, ft, ParegoKit.WHITE)
	# 꼬리: 점점 가늘어지는 블록 셋
	pbox(b, P.call(0, 0.64, 0.68), Vector3(0.22, 0.2, 0.22) * s, &"tail1", rb[5])
	pbox(b, P.call(0, 0.58, 0.92), Vector3(0.16, 0.15, 0.22) * s, &"tail2", rb[6])
	pbox(b, P.call(0, 0.52, 1.14), Vector3(0.1, 0.1, 0.2) * s, &"tail3", rb[7 % rb.size()])
	pstud(b, P.call(0, 0.57, 1.14), 0.03 * s, 0.04 * s, &"tail3", ParegoKit.WHITE)
	b.socket(&"head", &"head", Transform3D(Basis(), P.call(0, 0.0, -0.04)))
	b.socket(&"mouth", &"jaw", Transform3D(Basis(), P.call(0, 0, -0.1)))
	b.socket(&"chest_gem", &"chest", Transform3D(Basis(), P.call(0, -0.06, -0.1)))
	b.socket(&"tail", &"tail2", Transform3D(Basis(), P.call(0, -0.02, 0.06)))
	return b


# --- 보스 「거대 렉오」 ---

## 몸을 덮은 알록달록한 갑옷 블록 24개(떨어지는 차례대로). 뼈에 따로 붙는 메시라 하나씩 떼어 낼 수 있다(GiantReko).
## bone: 붙는 뼈, at: 블록 가운데(모델 좌표, m), out: 돌기가 향하는 쪽(몸 바깥), nx·nz: 칸 수(세상 블록과 같은 칸 U), h: 두께,
## col: 빛깔. 8~11번은 가슴의 「핵 블록」을 덮는 가슴 블록(2단계에 한꺼번에 떨어진다).
const REKO_ARMOR: Array[Dictionary] = [
	{"bone": &"arm_upper_l", "at": Vector3(-2.35, 7.18, 0.0), "out": Vector3.UP, "nx": 2, "nz": 3, "h": 0.96, "col": ParegoKit.RED},
	{"bone": &"arm_upper_r", "at": Vector3(2.35, 7.18, 0.0), "out": Vector3.UP, "nx": 2, "nz": 3, "h": 0.96, "col": ParegoKit.BLUE},
	{"bone": &"chest", "at": Vector3(-0.82, 5.82, 1.32), "out": Vector3.BACK, "nx": 2, "nz": 2, "h": 0.64, "col": ParegoKit.YELLOW},
	{"bone": &"chest", "at": Vector3(0.82, 5.82, 1.32), "out": Vector3.BACK, "nx": 2, "nz": 2, "h": 0.64, "col": ParegoKit.GREEN},
	{"bone": &"arm_lower_l", "at": Vector3(-3.57, 3.9, 0.0), "out": Vector3.LEFT, "nx": 2, "nz": 2, "h": 0.64, "col": ParegoKit.ORANGE},
	{"bone": &"arm_lower_r", "at": Vector3(3.57, 3.9, 0.0), "out": Vector3.RIGHT, "nx": 2, "nz": 2, "h": 0.64, "col": ParegoKit.AZURE},
	{"bone": &"head", "at": Vector3(-0.72, 8.29, 0.0), "out": Vector3.UP, "nx": 1, "nz": 2, "h": 0.48, "col": ParegoKit.PINK},
	{"bone": &"head", "at": Vector3(0.72, 8.29, 0.0), "out": Vector3.UP, "nx": 1, "nz": 2, "h": 0.48, "col": ParegoKit.PURPLE},
	{"bone": &"chest", "at": Vector3(-0.82, 5.82, -1.32), "out": Vector3.FORWARD, "nx": 2, "nz": 2, "h": 0.64, "col": ParegoKit.RED},
	{"bone": &"chest", "at": Vector3(0.82, 5.82, -1.32), "out": Vector3.FORWARD, "nx": 2, "nz": 2, "h": 0.64, "col": ParegoKit.YELLOW},
	{"bone": &"chest", "at": Vector3(-0.82, 4.2, -1.32), "out": Vector3.FORWARD, "nx": 2, "nz": 2, "h": 0.64, "col": ParegoKit.BLUE},
	{"bone": &"chest", "at": Vector3(0.82, 4.2, -1.32), "out": Vector3.FORWARD, "nx": 2, "nz": 2, "h": 0.64, "col": ParegoKit.GREEN},
	{"bone": &"arm_upper_l", "at": Vector3(-3.39, 5.35, 0.0), "out": Vector3.LEFT, "nx": 2, "nz": 2, "h": 0.64, "col": ParegoKit.LIME},
	{"bone": &"arm_upper_r", "at": Vector3(3.39, 5.35, 0.0), "out": Vector3.RIGHT, "nx": 2, "nz": 2, "h": 0.64, "col": ParegoKit.ORANGE},
	{"bone": &"chest", "at": Vector3(-0.82, 4.2, 1.32), "out": Vector3.BACK, "nx": 2, "nz": 2, "h": 0.64, "col": ParegoKit.AZURE},
	{"bone": &"chest", "at": Vector3(0.82, 4.2, 1.32), "out": Vector3.BACK, "nx": 2, "nz": 2, "h": 0.64, "col": ParegoKit.RED},
	{"bone": &"root", "at": Vector3(-0.82, 2.85, -1.32), "out": Vector3.FORWARD, "nx": 2, "nz": 1, "h": 0.64, "col": ParegoKit.YELLOW},
	{"bone": &"root", "at": Vector3(0.82, 2.85, -1.32), "out": Vector3.FORWARD, "nx": 2, "nz": 1, "h": 0.64, "col": ParegoKit.BLUE},
	{"bone": &"leg_upper_l", "at": Vector3(-1.07, 2.35, -0.92), "out": Vector3.FORWARD, "nx": 2, "nz": 1, "h": 0.64, "col": ParegoKit.GREEN},
	{"bone": &"leg_upper_r", "at": Vector3(1.07, 2.35, -0.92), "out": Vector3.FORWARD, "nx": 2, "nz": 1, "h": 0.64, "col": ParegoKit.PINK},
	{"bone": &"leg_lower_l", "at": Vector3(-1.1, 1.25, -0.87), "out": Vector3.FORWARD, "nx": 2, "nz": 1, "h": 0.64, "col": ParegoKit.ORANGE},
	{"bone": &"leg_lower_r", "at": Vector3(1.1, 1.25, -0.87), "out": Vector3.FORWARD, "nx": 2, "nz": 1, "h": 0.64, "col": ParegoKit.LIME},
	{"bone": &"head", "at": Vector3(-1.32, 7.45, 0.0), "out": Vector3.LEFT, "nx": 2, "nz": 1, "h": 0.64, "col": ParegoKit.AZURE},
	{"bone": &"head", "at": Vector3(1.32, 7.45, 0.0), "out": Vector3.RIGHT, "nx": 2, "nz": 1, "h": 0.64, "col": ParegoKit.ORANGE},
]
## 가슴 블록(「핵 블록」을 덮는다)의 번호
const REKO_CHEST: Array[int] = [8, 9, 10, 11]

static var _reko_meshes: Dictionary = {}


## 갑옷 블록 i의 메시(가운데가 원점, 돌기는 +Y). 세상 블록과 같은 칸·돌기로 만든다(블록 조립기).
static func reko_armor_mesh(i: int) -> ArrayMesh:
	var spec: Dictionary = REKO_ARMOR[i]
	var nx: int = spec.nx
	var nz: int = spec.nz
	var h: float = spec.h
	var col: Color = spec.col
	var key := "%d_%d_%.2f_%s" % [nx, nz, h, col.to_html(false)]
	if _reko_meshes.has(key):
		return _reko_meshes[key]
	var bricks := ParegoKit.Bricks.new()
	bricks.stud_sides = 14
	bricks.brick(Vector3(-nx * ParegoKit.U * 0.5, -h * 0.5, -nz * ParegoKit.U * 0.5), nx, nz, h, col)
	var mesh := bricks.commit()
	_reko_meshes[key] = mesh
	return mesh


## 갑옷 블록 i가 붙는 방향: 돌기(+Y)가 몸 바깥(out)을 본다.
static func reko_armor_basis(i: int) -> Basis:
	var out: Vector3 = REKO_ARMOR[i].out
	return _basis_up(out)


## 「거대 렉오」(키 8.5m): 셀 수 없이 많은 작은 블록(칸 0.4m)을 층층이 쌓은 회색 몸 — 넓은 어깨와 무릎까지 늘어진
## 굵은 팔, 짧고 굵은 다리, 커다란 노란 블록 주먹. 머리는 옅은 회색 큰 블록에 검은 눈가리개 판과 하늘빛으로 빛나는 둥근 눈 둘,
## 꼭대기에 큰 금빛 돌기(약점). 가슴 가운데 무지개빛 「핵 블록」(약점)은 처음에는 가슴 블록에 가려 있다.
## 몸을 덮은 알록달록한 갑옷 블록은 REKO_ARMOR(부착점 armor_0~23)에 따로 붙는다.
static func giant_reko() -> RigBuilder:
	var b := RigBuilder.new()
	b.fur = 0.0
	var u := 0.4
	var grey := ParegoKit.GREY
	var dark := ParegoKit.DARK_GREY
	var black := ParegoKit.BLACK
	var pale := ParegoKit.GREY.lightened(0.3)
	b.bone(&"root", &"", Vector3(0, 3.0, 0))
	b.bone(&"spine", &"root", Vector3(0, 3.5, 0))
	b.bone(&"chest", &"spine", Vector3(0, 4.4, 0))
	b.bone(&"neck", &"chest", Vector3(0, 6.5, 0))
	b.bone(&"head", &"neck", Vector3(0, 6.8, 0))
	b.bone(&"jaw", &"head", Vector3(0, 7.0, -0.7))
	b.bone(&"ear_l", &"head", Vector3(-1.0, 7.6, 0))
	b.bone(&"ear_r", &"head", Vector3(1.0, 7.6, 0))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.bone(StringName("arm_upper_" + sn), &"chest", Vector3(side * 2.35, 6.2, 0))
		b.bone(StringName("arm_lower_" + sn), StringName("arm_upper_" + sn), Vector3(side * 2.6, 4.5, 0))
		b.bone(StringName("hand_" + sn), StringName("arm_lower_" + sn), Vector3(side * 2.7, 2.9, -0.15))
		b.bone(StringName("leg_upper_" + sn), &"root", Vector3(side * 1.05, 2.9, 0))
		b.bone(StringName("leg_lower_" + sn), StringName("leg_upper_" + sn), Vector3(side * 1.1, 1.6, 0.05))
		b.bone(StringName("foot_" + sn), StringName("leg_lower_" + sn), Vector3(side * 1.1, 0.35, 0))
	# 다리: 검은 큰 발판, 회색 블록을 층층이 쌓은 정강이·허벅지, 검은 무릎
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		var x := side * 1.1
		pbrick(b, u, Vector3(x, 0.0, -0.3), 4, 6, 0.4, ft, black, true, Basis.IDENTITY, Rect2(-0.6, -0.25, 1.2, 1.2))
		pbrick(b, u, Vector3(x, 0.4, 0.05), 3, 3, 0.4, ft, dark, false)
		for k in 3:
			pbrick(b, u, Vector3(x, 0.8 + k * 0.32, 0.05), 3, 3, 0.32, ll, grey if k % 2 == 0 else grey.darkened(0.08), false)
		pbox(b, Vector3(x, 1.85, 0.02), Vector3(1.0, 0.42, 1.0), ll, black)
		for k in 2:
			pbrick(b, u, Vector3(side * 1.07, 2.05 + k * 0.42, 0.0), 3, 3, 0.42, lu, dark if k == 0 else grey, false)
	# 골반·허리띠·허리
	pbrick(b, u, Vector3(0, 2.6, 0), 8, 5, 0.5, &"root", dark, false)
	pbox(b, Vector3(0, 3.18, 0), Vector3(3.0, 0.2, 1.9), &"root", black)
	pbrick(b, u, Vector3(0, 3.26, 0), 7, 5, 0.44, &"spine", grey, false)
	# 몸통: 블록 여섯 단(위로 갈수록 넓어진다), 맨 윗단은 목 둘레를 빼고 돌기
	for k in 6:
		var wide := 8 if k < 3 else 9
		var col := dark if k % 2 == 0 else grey
		pbrick(b, u, Vector3(0, 3.7 + k * 0.48, 0), wide, 5, 0.48, &"chest", col, k == 5, Basis.IDENTITY, Rect2(-0.6, -0.6, 1.2, 1.2))
	# 가슴 가운데의 무지개빛 「핵 블록」(약점): 빛나는 블록 넷과 가운데 하얀 돌기, 둘레의 검은 틀
	pbox(b, Vector3(0, 5.0, -1.02), Vector3(1.5, 1.5, 0.08), &"chest", black)
	var core_cols: Array[Color] = [ParegoKit.RED, ParegoKit.YELLOW, ParegoKit.BLUE, ParegoKit.GREEN]
	for iy in 2:
		for ix in 2:
			glow_box(b, Vector3((ix - 0.5) * 0.6, 5.0 + (0.5 - iy) * 0.6, -1.1), Vector3(0.56, 0.56, 0.16), &"chest",
				core_cols[iy * 2 + ix].lightened(0.15))
	pstud(b, Vector3(0, 5.0, -1.18), 0.16, 0.1, &"chest", Color(1, 1, 1), _basis_up(Vector3.FORWARD), K.GLOW)
	# 목
	pbox(b, Vector3(0, 6.72, 0), Vector3(1.0, 0.36, 1.0), &"neck", black)
	# 머리: 옅은 회색 큰 블록(5×4칸), 검은 눈가리개 판과 하늘빛 둥근 눈, 입 쪽의 검은 홈 셋, 꼭대기의 큰 금빛 돌기(약점)
	pbrick(b, u, Vector3(0, 6.85, 0), 5, 4, 1.2, &"head", pale, true, Basis.IDENTITY, Rect2(-0.2, -0.4, 0.4, 0.8))
	pbox(b, Vector3(0, 7.55, -0.82), Vector3(1.84, 0.46, 0.08), &"head", black)
	for side: float in [-1.0, 1.0]:
		pstud(b, Vector3(side * 0.45, 7.55, -0.86), 0.17, 0.05, &"head", ParegoKit.AZURE.lightened(0.35), _basis_up(Vector3.FORWARD),
			K.GLOW, 14)
	for k in 3:
		pbox(b, Vector3((k - 1) * 0.32, 7.1, -0.81), Vector3(0.16, 0.26, 0.04), &"head", black)
	pstud(b, Vector3(0, 8.05, 0), 0.3, 0.26, &"head", Color(1.0, 0.8, 0.22), Basis.IDENTITY, K.PLASTIC, 16)
	pstud(b, Vector3(0, 8.31, 0), 0.18, 0.04, &"head", Color(1.0, 0.92, 0.55), Basis.IDENTITY, K.GLOW, 14)
	# 팔: 어깨 관절, 층층이 쌓은 위팔, 검은 팔꿈치, 아래팔, 커다란 노란 블록 주먹(손가락 홈)
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		pbox(b, Vector3(side * 2.35, 6.2, 0), Vector3(1.3, 1.0, 1.3), au, dark)
		for k in 3:
			var t := (float(k) + 0.5) / 3.0
			var x := lerpf(side * 2.4, side * 2.58, t)
			pbrick(b, u, Vector3(x, 4.7 + (2 - k) * 0.48, 0), 3, 3, 0.48, au, grey if k % 2 == 0 else grey.darkened(0.08), false)
		pbox(b, Vector3(side * 2.6, 4.5, 0), Vector3(1.0, 0.44, 1.0), al, black)
		for k in 2:
			pbrick(b, u, Vector3(side * 2.65, 3.4 + k * 0.5, -0.05), 3, 3, 0.5, al, dark if k == 0 else grey, false)
		pbrick(b, u, Vector3(side * 2.7, 2.15, -0.15), 4, 4, 1.2, hd, ParegoKit.YELLOW, true)
		for k in 3:
			pbox(b, Vector3(side * 2.7 + (k - 1) * 0.42, 2.5, -0.97), Vector3(0.05, 0.7, 0.04), hd, ParegoKit.YELLOW.darkened(0.35))
	for i in REKO_ARMOR.size():
		var spec: Dictionary = REKO_ARMOR[i]
		var bone: StringName = spec.bone
		var at: Vector3 = spec.at
		b.socket(StringName("armor_%d" % i), bone, Transform3D(reko_armor_basis(i), at - b.bone_pos(bone)))
	b.socket(&"head", &"head", Transform3D(Basis(), Vector3(0, 0.65, 0)))
	b.socket(&"crown", &"head", Transform3D(Basis(), Vector3(0, 1.4, 0)))
	b.socket(&"core", &"chest", Transform3D(Basis(), Vector3(0, 0.6, -1.0)))
	b.socket(&"torso", &"chest", Transform3D(Basis(), Vector3(0, 0.55, 0)))
	b.socket(&"arm_l", &"arm_upper_l", Transform3D(Basis(), Vector3(-0.15, -1.6, 0)))
	b.socket(&"arm_r", &"arm_upper_r", Transform3D(Basis(), Vector3(0.15, -1.6, 0)))
	b.socket(&"hand_r", &"hand_r", Transform3D(Basis(), Vector3(0, -0.2, -0.2)))
	b.socket(&"hand_l", &"hand_l", Transform3D(Basis(), Vector3(0, -0.2, -0.2)))
	return b
