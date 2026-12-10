class_name SupplyLoot
extends RefCounted
## 몬스터가 떨어뜨린 탄약의 모양(사장님 결정: 전리품을 실제 물건처럼).
## 탄약 상자는 줍는 사람의 총이 쓰는 탄 종류만큼 채워 주므로(Pickup._give), 바닥에도 그 탄들이 놓여 보인다:
##   권총탄 → 뚜껑 열린 종이 상자(탄두가 줄지어 보인다)와 낱알 두 발 · 소총탄 → 굽은 탄창과 낱알 두 발
##   · 산탄 → 붉은 산탄 네 발(하나는 서 있다) · 저격탄 → 클립에 끼운 긴 탄 다섯 발
##   · 탄을 쓰는 총이 없으면(에너지 무기는 탄 대신 열을 쓴다) 국방색 탄약통.
## (회복품 「응급 봉합제」·「정화 앰플」의 모양은 두 소모품을 없애며 지웠다: 사장님 결정, 치유 스킬로 대신)
## 크기는 실제 물건의 1~1.5배쯤으로, 3~5m에서 무엇인지 알아보게 했다. 색은 sRGB로 적는다.

enum Ammo { PISTOL, RIFLE, SHELL, SNIPER, CAN }

const AMMO_NAMES: Array[String] = ["권총탄 종이 상자", "소총 탄창", "산탄", "저격탄 클립", "탄약통"]
## 탄 종류 → 모양
const AMMO_SHAPES := {&"pistol": Ammo.PISTOL, &"rifle": Ammo.RIFLE, &"shell": Ammo.SHELL, &"sniper": Ammo.SNIPER}

const BRASS := Color(0.84, 0.64, 0.3)
const COPPER := Color(0.76, 0.43, 0.24)
const STEEL := Color(0.55, 0.56, 0.58)
const GUNMETAL := Color(0.12, 0.12, 0.13)
const CARD := Color(0.86, 0.83, 0.75)
const PRINT := Color(0.6, 0.13, 0.1)
const OLIVE := Color(0.27, 0.3, 0.17)
const STENCIL := Color(0.86, 0.76, 0.3)
const HULL := Color(0.66, 0.1, 0.08)
## 빛기둥 색(탄약): 놋쇠빛
const AMMO_BEAM := Color(1.0, 0.8, 0.4)


static func ammo_shape_of(type: StringName) -> int:
	return int(AMMO_SHAPES.get(type, Ammo.CAN))


static func ammo_name(shape: int) -> String:
	return AMMO_NAMES[clampi(shape, 0, AMMO_NAMES.size() - 1)]


## 줍는 사람의 탄 종류들 → 놓일 모양들(없으면 탄약통 하나)
static func ammo_shapes_for(types: Array[StringName]) -> Array[int]:
	var out: Array[int] = []
	for t in types:
		var s := ammo_shape_of(t)
		if not out.has(s):
			out.append(s)
	if out.is_empty():
		out.append(Ammo.CAN)
	return out


## 이름표 글: "권총탄 · 소총탄"(탄을 쓰는 총이 없으면 "탄약")
static func ammo_label(types: Array[StringName]) -> String:
	var names: Array[String] = []
	for t in types:
		var n := AmmoInventory.type_name(t)
		if n != "" and not names.has(n):
			names.append(n)
	return "탄약" if names.is_empty() else " · ".join(names)


static func ammo_shape(shape: int) -> LootMesh.Shape:
	var s := clampi(shape, 0, Ammo.size() - 1)
	return LootMesh.shape_of(StringName("ammo_%d" % s), func(p: LootMesh.Parts) -> void: _build_ammo(p, s))


## 땅에 놓인 탄약: 탄 종류마다 그 모양을 나란히 둔다.
static func build_ammo(types: Array[StringName]) -> LootMesh.View:
	var shapes := ammo_shapes_for(types)
	var root := Node3D.new()
	var spacing := 0.25
	for i in shapes.size():
		var mi := LootMesh.instance(ammo_shape(shapes[i]))
		mi.name = "Ammo_%d" % shapes[i]
		mi.position = Vector3((float(i) - float(shapes.size() - 1) * 0.5) * spacing, 0.0, 0.03 * float(i % 2))
		mi.rotation.y = 0.35 * float(i) - 0.2
		root.add_child(mi)
	var v := LootMesh.View.new()
	v.setup(root, ammo_label(types), AMMO_BEAM, Vector3(0.55, 0.06, 0.12), 0.28)
	v.shapes = shapes
	return v


# --- 탄 ---

## 탄 한 발(원점 = 탄피 밑, 축 = 지역 +Y). spec: [탄피 반지름, 탄피 길이, 어깨 시작, 목 반지름, 탄두 끝 높이]
## 목 반지름이 0이면 병목 없는 곧은 탄피(권총탄). top_only면 탄피 윗부분과 탄두만 그린다(상자 속에서 보이는 만큼).
static func cartridge(st: SurfaceTool, xf: Transform3D, spec: Array[float], segs: int, top_only: bool = false) -> void:
	var r := spec[0]
	var length := spec[1]
	var shoulder := spec[2]
	var neck := spec[3]
	var tip := spec[4]
	var case_prof: Array[Vector2] = []
	if top_only:
		case_prof.append(Vector2(r, length - 0.012))
	else:
		# 밑면 → 테두리 → 빼기 홈 → 몸통
		var rim: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(r, r * 0.34), Vector2(r * 0.84, r * 0.42),
			Vector2(r * 0.84, r * 0.62), Vector2(r * 0.99, r * 0.72)]
		case_prof.append_array(rim)
	var bullet_r := r * 0.9
	if neck > 0.0:
		var neck_prof: Array[Vector2] = [Vector2(r * 0.95, shoulder), Vector2(neck, shoulder + (r - neck) * 1.1), Vector2(neck, length)]
		case_prof.append_array(neck_prof)
		bullet_r = neck * 0.94
	else:
		var mouth: Array[Vector2] = [Vector2(r * 0.97, length), Vector2(bullet_r, length + 0.0003)]
		case_prof.append_array(mouth)
	LootMesh.lathe_hard(st, xf, case_prof, segs, BRASS)
	# 탄두(둥근 끝은 권총탄, 뾰족한 끝은 소총·저격탄)
	var nose: Array[Vector2] = []
	var h := tip - length
	if neck > 0.0:
		nose = [Vector2(bullet_r, length - 0.001), Vector2(bullet_r, length + h * 0.22), Vector2(bullet_r * 0.86, length + h * 0.55),
			Vector2(bullet_r * 0.5, length + h * 0.84), Vector2(0.0, tip)]
	else:
		nose = [Vector2(bullet_r, length - 0.001), Vector2(bullet_r, length + h * 0.28), Vector2(bullet_r * 0.86, length + h * 0.62),
			Vector2(bullet_r * 0.55, length + h * 0.88), Vector2(0.0, tip)]
	LootMesh.lathe(st, xf, nose, segs, COPPER)


## 탄 종류별 치수(m). 권총탄·소총탄·저격탄은 바닥에서 알아보게 실제의 1.3~1.5배.
const PISTOL_ROUND: Array[float] = [0.0074, 0.029, 0.0, 0.0, 0.0445]
const RIFLE_ROUND: Array[float] = [0.0062, 0.056, 0.038, 0.0041, 0.074]
const SNIPER_ROUND: Array[float] = [0.0079, 0.07, 0.055, 0.0054, 0.097]


## 누운 탄 한 발: 축이 땅과 나란하다(yaw로 돌린다). 원점 = 땅 위 탄피 밑 자리.
static func _lying(at: Vector3, yaw: float, r: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -PI * 0.5), at + Vector3(0.0, r, 0.0))


static func _build_ammo(p: LootMesh.Parts, shape: int) -> void:
	match shape:
		Ammo.PISTOL:
			_pistol_box(p)
		Ammo.RIFLE:
			_rifle_mag(p)
		Ammo.SHELL:
			_shells(p)
		Ammo.SNIPER:
			_sniper_clip(p)
		_:
			_ammo_can(p)


## 권총탄: 뚜껑이 뒤로 젖혀진 종이 상자에 탄두가 줄지어 솟아 있고, 옆에 낱알 두 발이 굴러 나와 있다.
static func _pistol_box(p: LootMesh.Parts) -> void:
	var card := p.kit(LootMesh.Mat.PAPER)
	var w := 0.12
	var d := 0.085
	var h := 0.05
	var t := 0.0025
	card.box(Vector3(0.0, t * 0.5, 0.0), Vector3(w, t, d), CARD.darkened(0.1))
	for s: float in [-1.0, 1.0]:
		card.box(Vector3(0.0, h * 0.5, s * (d - t) * 0.5), Vector3(w, h, t), CARD)
		card.box(Vector3(s * (w - t) * 0.5, h * 0.5, 0.0), Vector3(t, h, d - t * 2.0), CARD)
		# 옆면의 인쇄 띠
		card.box(Vector3(0.0, h * 0.55, s * (d * 0.5 + 0.0004)), Vector3(w * 0.995, h * 0.36, 0.0008), PRINT)
		card.box(Vector3(s * (w * 0.5 + 0.0004), h * 0.55, 0.0), Vector3(0.0008, h * 0.36, d * 0.99), PRINT)
	# 뒤로 젖혀진 뚜껑(경첩 = 윗면 뒤 모서리)
	var hinge := Vector3(0.0, h, d * 0.5)
	# 뒤로 넘어가 끝이 땅에 닿는다(닫힌 뚜껑에서 216° 돌았다: 안쪽 면이 위를 본다).
	var lid := Basis(Vector3.RIGHT, deg_to_rad(216.0))
	card.box(hinge + lid * Vector3(0.0, t * 0.5, -d * 0.5), Vector3(w, t, d), CARD.darkened(0.06), lid)
	card.box(hinge + lid * Vector3(0.0, -0.008, -d + 0.001), Vector3(w * 0.98, 0.016, t), CARD, lid)
	# 상자 속: 탄 5×3줄(탄두가 위로)
	var metal := p.st(LootMesh.Mat.METAL)
	var base_y := h - PISTOL_ROUND[1] + 0.004
	for i in 5:
		for j in 3:
			var at := Vector3(-0.044 + 0.022 * float(i), base_y, -0.026 + 0.026 * float(j))
			cartridge(metal, Transform3D(Basis.IDENTITY, at), PISTOL_ROUND, 8, true)
	# 굴러 나온 낱알 두 발
	cartridge(metal, _lying(Vector3(0.025, 0.0, -0.07), 0.4, PISTOL_ROUND[0]), PISTOL_ROUND, 10)
	cartridge(metal, _lying(Vector3(-0.05, 0.0, -0.075), 2.6, PISTOL_ROUND[0]), PISTOL_ROUND, 10)


## 소총탄: 옆으로 누운 굽은 탄창(맨 위 탄이 입구에 물려 있다)과 낱알 두 발
static func _rifle_mag(p: LootMesh.Parts) -> void:
	var paint := p.st(LootMesh.Mat.PAINT)
	var rc := 0.38
	var sweep := 0.52
	var thick := 0.026
	var n := 12
	var centre := func(t: float) -> Vector2:
		var th := sweep * t
		return Vector2(rc * sin(th) - 0.1, rc * (1.0 - cos(th)) - 0.03)
	var normal_at := func(t: float) -> Vector2:
		var th := sweep * t
		return Vector2(-sin(th), cos(th))
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for k in n + 1:
		var t := float(k) / float(n)
		var c: Vector2 = centre.call(t)
		var nn: Vector2 = normal_at.call(t)
		var w := 0.064 + 0.006 * t
		left.append(c + nn * w * 0.5)
		right.append(c - nn * w * 0.5)
	var outline := PackedVector2Array()
	outline.append_array(left)
	for k in range(n, -1, -1):
		outline.append(right[k])
	LootMesh.extrude(paint, Transform3D.IDENTITY, outline, 0.0, thick, GUNMETAL, GUNMETAL.darkened(0.25))
	# 옆면의 보강 줄 두 개(굽은 몸을 따라 도드라진다)
	for off: float in [-0.013, 0.013]:
		var rib := PackedVector2Array()
		var back := PackedVector2Array()
		for k in range(1, n):
			var t := float(k) / float(n)
			var c: Vector2 = centre.call(t)
			var nn: Vector2 = normal_at.call(t)
			rib.append(c + nn * (off + 0.0025))
			back.append(c + nn * (off - 0.0025))
		back.reverse()
		rib.append_array(back)
		LootMesh.extrude(paint, Transform3D.IDENTITY, rib, thick, thick + 0.0022, GUNMETAL.lightened(0.08), GUNMETAL)
	# 바닥 판(조금 넓다)
	var kit := p.kit(LootMesh.Mat.PAINT)
	var end_c: Vector2 = centre.call(1.0)
	var tang := Vector2(cos(sweep), sin(sweep))
	var bp := end_c + tang * 0.004
	kit.box(Vector3(bp.x, thick * 0.5 + 0.0005, bp.y), Vector3(0.012, thick + 0.003, 0.082), GUNMETAL.lightened(0.05),
		Basis(Vector3.UP, -sweep), Color(0, 0, 0, 0), 0.0015)
	# 입구에 물린 맨 위 탄(탄창 폭 방향으로 누워 탄두가 앞을 본다)
	var metal := p.st(LootMesh.Mat.METAL)
	var top_c: Vector2 = centre.call(0.0)
	var mouth := top_c - Vector2(1.0, 0.0) * 0.004
	var round_xf := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(mouth.x, thick * 0.5, mouth.y - 0.034))
	cartridge(metal, round_xf, RIFLE_ROUND, 10)
	# 낱알 두 발
	cartridge(metal, _lying(Vector3(0.02, 0.0, 0.07), 0.2, RIFLE_ROUND[0]), RIFLE_ROUND, 10)
	cartridge(metal, _lying(Vector3(0.05, 0.0, 0.1), -0.25, RIFLE_ROUND[0]), RIFLE_ROUND, 10)


## 산탄 한 발(원점 = 놋쇠 머리 밑, 축 = +Y): 놋쇠 머리와 붉은 플라스틱 몸, 별 모양으로 접힌 끝
static func _shell(metal: SurfaceTool, plastic: SurfaceTool, xf: Transform3D) -> void:
	var head: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.0145, 0.0), Vector2(0.0145, 0.0018), Vector2(0.0137, 0.0024),
		Vector2(0.0137, 0.019)]
	LootMesh.lathe_hard(metal, xf, head, 18, BRASS)
	var hull: Array[Vector2] = [Vector2(0.0136, 0.0185), Vector2(0.0136, 0.085), Vector2(0.0126, 0.0885), Vector2(0.0, 0.0868)]
	# 몸의 세로 골(옅은 줄)과 끝의 여섯 접힘
	var crease := func(u: float, v: float) -> Color:
		if v > 0.6:
			return HULL * (0.62 if fposmod(u * 6.0, 1.0) < 0.18 else 0.95)
		return HULL * (0.9 + 0.1 * float(int(u * 18.0) % 2))
	LootMesh.lathe_hard(plastic, xf, hull, 18, HULL, -1.0, crease)


## 산탄: 붉은 산탄 세 발이 누워 있고 한 발은 서 있다.
static func _shells(p: LootMesh.Parts) -> void:
	var metal := p.st(LootMesh.Mat.METAL)
	var plastic := p.st(LootMesh.Mat.PLASTIC)
	var r := 0.0145
	_shell(metal, plastic, _lying(Vector3(-0.05, 0.0, -0.02), 0.1, r))
	_shell(metal, plastic, _lying(Vector3(-0.04, 0.0, 0.012), 0.35, r))
	_shell(metal, plastic, _lying(Vector3(0.0, 0.0, -0.06), -0.6, r))
	_shell(metal, plastic, Transform3D(Basis.IDENTITY, Vector3(0.07, 0.0, 0.04)))


## 저격탄: 쇠 클립에 밑동이 끼워진 긴 탄 다섯 발이 나란히 누워 있다.
static func _sniper_clip(p: LootMesh.Parts) -> void:
	var metal := p.st(LootMesh.Mat.METAL)
	var r := SNIPER_ROUND[0]
	var x0 := -0.05
	for k in 5:
		var z := (float(k) - 2.0) * (r * 2.0 + 0.0006)
		cartridge(metal, _lying(Vector3(x0, 0.0, z), 0.0, r), SNIPER_ROUND, 10)
	var kit := p.kit(LootMesh.Mat.METAL)
	var span := 5.0 * (r * 2.0 + 0.0006) + 0.004
	kit.box(Vector3(x0 + 0.0035, r, 0.0), Vector3(0.0055, r * 2.0 + 0.003, span), STEEL, Basis.IDENTITY, Color(0, 0, 0, 0), 0.0008)
	kit.box(Vector3(x0 + 0.0035, r, span * 0.5 + 0.001), Vector3(0.007, r * 1.6, 0.002), STEEL.darkened(0.2))
	kit.box(Vector3(x0 + 0.0035, r, -span * 0.5 - 0.001), Vector3(0.007, r * 1.6, 0.002), STEEL.darkened(0.2))


## 탄약통(탄을 쓰는 총이 없을 때): 국방색 쇠 상자, 뚜껑의 손잡이와 걸쇠, 노란 글씨 띠
static func _ammo_can(p: LootMesh.Parts) -> void:
	var paint := p.kit(LootMesh.Mat.PAINT)
	var w := 0.24
	var h := 0.15
	var d := 0.12
	paint.box(Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d), OLIVE, Basis.IDENTITY, Color(0, 0, 0, 0), 0.004)
	paint.box(Vector3(0.0, h + 0.011, 0.0), Vector3(w + 0.006, 0.022, d + 0.006), OLIVE.lightened(0.05), Basis.IDENTITY,
		Color(0, 0, 0, 0), 0.003)
	paint.box(Vector3(0.0, h + 0.023, 0.0), Vector3(w - 0.03, 0.004, d - 0.03), OLIVE.darkened(0.08))
	# 앞면 노란 글씨(줄 지은 짧은 막대)
	var rng := RandomNumberGenerator.new()
	rng.seed = 881
	for row in 2:
		var x := -0.09
		var y := h * (0.62 - 0.17 * float(row))
		while x < 0.085:
			var lw := rng.randf_range(0.006, 0.016)
			paint.box(Vector3(x + lw * 0.5, y, -d * 0.5 - 0.0005), Vector3(lw, 0.012 if row == 0 else 0.008, 0.001), STENCIL)
			x += lw + rng.randf_range(0.003, 0.009)
	paint.box(Vector3(0.0, h * 0.3, -d * 0.5 - 0.0005), Vector3(w * 0.85, 0.006, 0.001), STENCIL)
	# 손잡이(뚜껑 위에 눕혀 접었다)와 걸쇠
	var metal := p.st(LootMesh.Mat.METAL)
	var pts: Array[Vector3] = [Vector3(-0.05, h + 0.026, -0.012), Vector3(-0.045, h + 0.029, 0.018), Vector3(0.045, h + 0.029, 0.018),
		Vector3(0.05, h + 0.026, -0.012)]
	var radii: Array[float] = [0.004, 0.004, 0.004, 0.004]
	LootMesh.tube(metal, Transform3D.IDENTITY, pts, radii, 6, GUNMETAL.lightened(0.1), false, true)
	var kit := p.kit(LootMesh.Mat.METAL)
	kit.box(Vector3(w * 0.5 + 0.004, h * 0.8, 0.0), Vector3(0.008, 0.07, 0.04), GUNMETAL.lightened(0.15), Basis.IDENTITY,
		Color(0, 0, 0, 0), 0.0015)
