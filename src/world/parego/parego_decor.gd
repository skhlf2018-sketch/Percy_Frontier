class_name ParegoDecor
extends Node3D
## 파레고의 블록 장식(기획서 §23.1 사실적 재질과 조명의 스타일화된 리얼리즘): 모두 돌기 달린 블록을 쌓아 만들었다.
## - 블록 나무: 갈색 2×2 줄기에 초록 블록을 계단처럼 쌓은 둥근 나무·뾰족 나무, 빨간 열매가 달린 열매 나무
## - 블록 바위: 회색 블록을 엇갈려 쌓은 바위. 꽃 블록: 초록 줄기 위에 알록달록 꽃판. 여기저기 흩어진 블록 한두 개
## - 무지개 탑 언덕의 알록달록 블록 탑(「흔들 블록탑」과 똑같이 생겼다), 꽃 블록 들판의 무지개 블록 다리
## - 장난감 공사장: 블록 기중기, 블록 더미, 짓다 만 벽. 가장자리: 블록을 높이 쌓은 산(눈 덮인 하얀 꼭대기)
## 블록은 모두 돌기 격자에 맞춰 놓인다. 128m 구역마다 메시 하나로 묶고(같은 플라스틱 재질), 멀리서는 돌기를 뺀다(LOD).
## 충돌체는 나무 밑동·바위·탑·다리 발·공사장 물건·산마다 하나(내비게이션 원본: nav_source 그룹).

const CHUNK := 128.0
const U := ParegoKit.U
const BH := ParegoKit.BRICK_H
const PH := ParegoKit.PLATE_H
const MOUNTAIN_STEP := 36.0

var layout: ParegoLayout
var terrain: ParegoTerrain
var body: StaticBody3D
## 세운 장식 수(테스트용): 종류(ParegoLayout.Deco) → 수
var counts: Dictionary = {}
var tower_count: int = 0
var mountain_count: int = 0
## 메시의 삼각형 수(성능 확인용)
var triangles: int = 0

var _chunks: Dictionary = {}


func build(t: ParegoTerrain, l: ParegoLayout) -> void:
	terrain = t
	layout = l
	body = StaticBody3D.new()
	body.name = "ParegoColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	for item: Array in layout.decor():
		var kind: int = item[0]
		var p: Vector2 = item[1]
		var s: float = item[2]
		var rng := RandomNumberGenerator.new()
		rng.seed = int(item[3])
		var b := _chunk(p)
		var y := terrain.height_at(p.x, p.y)
		match kind:
			ParegoLayout.Deco.TREE_ROUND, ParegoLayout.Deco.TREE_FRUIT:
				_round_tree(b, p, y, s, kind == ParegoLayout.Deco.TREE_FRUIT, rng)
			ParegoLayout.Deco.TREE_PINE:
				_pine_tree(b, p, y, s, rng)
			ParegoLayout.Deco.ROCK:
				_rock(b, p, y, s, rng)
			ParegoLayout.Deco.FLOWER:
				_flower(b, p, y, rng)
			ParegoLayout.Deco.LOOSE:
				_loose(b, p, y, rng)
			ParegoLayout.Deco.TOWER:
				var n := 5 + int(s * 5.0) + rng.randi_range(0, 2)
				tower(b, p, y, n, rng.randi() % ParegoKit.RAINBOW.size())
				_box_shape(Vector3(p.x, y + n * BH * 0.5, p.y), Vector3(1.7, n * BH + PH, 1.7))
				tower_count += 1
		counts[kind] = int(counts.get(kind, 0)) + 1
	_arch()
	_yard()
	_mountains()
	for key: Vector2i in _chunks:
		var bb: ParegoKit.Bricks = _chunks[key]
		if bb.is_empty():
			continue
		triangles += bb.triangle_count()
		var mi := MeshInstance3D.new()
		mi.name = "Bricks_%d_%d" % [key.x, key.y]
		mi.mesh = bb.commit()
		mi.material_override = ParegoKit.plastic_material()
		mi.visibility_range_end = 900.0
		add_child(mi)


func _chunk(p: Vector2) -> ParegoKit.Bricks:
	var key := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
	if not _chunks.has(key):
		_chunks[key] = ParegoKit.Bricks.new()
	return _chunks[key]


func _box_shape(center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	body.add_child(cs)


func _cyl_shape(center: Vector3, radius: float, height: float) -> void:
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position = center
	body.add_child(cs)


## 가운데 c(격자점), 크기 n칸 정사각 층의 덮인 사각형(위층이 가리는 돌기를 빼려고)
static func _rect(c: Vector2, n: int) -> Rect2:
	var h := n * U * 0.5
	return Rect2(c.x - h, c.y - h, n * U, n * U)


# --- 나무 ---

## 둥근 나무: 갈색 2×2 줄기 위에 초록 블록 층을 4·6·6·4·2칸으로 쌓았다. 열매 나무는 빨간 열매 블록이 붙는다.
func _round_tree(b: ParegoKit.Bricks, c: Vector2, y: float, s: float, fruit: bool, rng: RandomNumberGenerator) -> void:
	var trunk := 2 + (1 if s > 1.1 else 0)
	for k in trunk:
		b.brick_at(c, y + k * BH, 2, 2, BH, ParegoKit.BROWN if k % 2 == 0 else ParegoKit.DARK_BROWN, false)
	var sizes: Array[int] = [4, 6, 6, 4, 2]
	if s >= 1.15:
		sizes.assign([6, 8, 8, 6, 4, 2])
	var greens: Array[Color] = [ParegoKit.GREEN, ParegoKit.GREEN, ParegoKit.LIME, ParegoKit.GREEN, ParegoKit.LIME, ParegoKit.GREEN]
	if rng.randf() < 0.3:
		greens = [ParegoKit.DARK_GREEN, ParegoKit.GREEN, ParegoKit.GREEN, ParegoKit.DARK_GREEN, ParegoKit.GREEN, ParegoKit.LIME]
	var cy := y + trunk * BH
	for i in sizes.size():
		var next := sizes[i + 1] if i + 1 < sizes.size() else 0
		var col := greens[i % greens.size()]
		if next >= sizes[i]:
			b.brick_at(c, cy, sizes[i], sizes[i], BH, col, false)
		else:
			b.brick_at(c, cy, sizes[i], sizes[i], BH, col, true, _rect(c, next) if next > 0 else Rect2())
		cy += BH
	if fruit:
		var mid_y := y + trunk * BH + BH * 1.5
		var half := 3.0 * U
		for k in 5:
			var side := k % 4
			var off := rng.randf_range(-1.6, 1.6)
			var at := Vector3(c.x, mid_y + rng.randf_range(-0.6, 0.6), c.y)
			match side:
				0: at += Vector3(half + 0.2, 0, off)
				1: at += Vector3(-half - 0.2, 0, off)
				2: at += Vector3(off, 0, half + 0.2)
				_: at += Vector3(off, 0, -half - 0.2)
			b.box(at, Vector3(0.5, 0.5, 0.5), ParegoKit.RED)
			b.stud(at + Vector3.UP * 0.25, ParegoKit.GREEN, Basis.IDENTITY, 0.1, 0.12)
	_cyl_shape(Vector3(c.x, y + 1.6, c.y), 0.85, 3.2)


## 뾰족 나무: 줄기 위에 초록 판과 블록을 번갈아 6·6·4·4·2칸으로 쌓은 계단 원뿔
func _pine_tree(b: ParegoKit.Bricks, c: Vector2, y: float, s: float, rng: RandomNumberGenerator) -> void:
	var trunk := 2
	for k in trunk:
		b.brick_at(c, y + k * BH, 2, 2, BH, ParegoKit.DARK_BROWN if k % 2 == 0 else ParegoKit.BROWN, false)
	var sizes: Array[int] = [6, 6, 4, 4, 2, 2]
	if s >= 1.15:
		sizes.assign([8, 8, 6, 6, 4, 4, 2, 2])
	var dark := rng.randf() < 0.5
	var cy := y + trunk * BH
	for i in sizes.size():
		var plate := i % 2 == 0
		var h := PH if plate else BH
		var col := (ParegoKit.DARK_GREEN if dark else ParegoKit.GREEN) if plate else (ParegoKit.GREEN if dark else ParegoKit.LIME)
		var covered := i + 1 < sizes.size() and sizes[i + 1] == sizes[i]
		var hide := _rect(c, sizes[i + 1]) if i + 1 < sizes.size() else Rect2()
		b.brick_at(c, cy, sizes[i], sizes[i], h, col, not covered, hide)
		cy += h
	_cyl_shape(Vector3(c.x, y + 1.6, c.y), 0.85, 3.2)


# --- 바위·꽃·흩어진 블록 ---

## 블록 바위: 회색 블록 두세 개를 엇갈려 쌓았다(가끔 모래빛 블록이 섞인다).
func _rock(b: ParegoKit.Bricks, c: Vector2, y: float, s: float, rng: RandomNumberGenerator) -> void:
	var big := 2 if s > 1.12 else 1
	var nx := 3 * big + rng.randi_range(0, 1)
	var nz := 2 * big + rng.randi_range(0, 2)
	var cols: Array[Color] = [ParegoKit.GREY, ParegoKit.DARK_GREY, ParegoKit.GREY.darkened(0.1)]
	if rng.randf() < 0.25:
		cols[1] = ParegoKit.TAN
	var corner := Vector3(c.x - nx * U * 0.5, y, c.y - nz * U * 0.5)
	var nx2 := maxi(2, nx - 2)
	var nz2 := maxi(2, nz - 1)
	var c2 := Vector3(corner.x + U, y + BH * big, corner.z)
	var third := rng.randf() < 0.7
	b.brick(corner, nx, nz, BH * big, cols[0], true, Rect2(c2.x, c2.z, nx2 * U, nz2 * U))
	b.brick(c2, nx2, nz2, BH, cols[1], true, Rect2(c2.x, c2.z, 2 * U, 2 * U) if third else Rect2())
	if third:
		b.brick(Vector3(c2.x, c2.y + BH, c2.z), 2, 2, BH, cols[2], true)
	var top := BH * big + BH * 2.0
	_box_shape(Vector3(c.x, y + top * 0.5, c.y), Vector3(nx * U, top, nz * U))


## 꽃 블록: 초록 1×1 줄기 위에 둥근 꽃잎 판 넷을 십자로 붙이고 가운데에 노란 꽃술. 줄기 옆에 잎 판.
func _flower(b: ParegoKit.Bricks, c: Vector2, y: float, rng: RandomNumberGenerator) -> void:
	var petal: Array[Color] = [ParegoKit.RED, ParegoKit.PINK, ParegoKit.YELLOW, ParegoKit.WHITE, ParegoKit.AZURE, ParegoKit.PURPLE, ParegoKit.ORANGE]
	var col := petal[rng.randi() % petal.size()]
	var stem := BH * (1.0 + float(rng.randi_range(0, 1)))
	b.brick(Vector3(c.x, y, c.y), 1, 1, stem, ParegoKit.GREEN, false)
	var head := Vector3(c.x + U * 0.5, y + stem, c.y + U * 0.5)
	for o: Vector2 in [Vector2(0.42, 0), Vector2(-0.42, 0), Vector2(0, 0.42), Vector2(0, -0.42)]:
		b.stud(head + Vector3(o.x, 0.0, o.y), col, Basis.IDENTITY, 0.34, PH * 0.6)
	b.stud(head, ParegoKit.YELLOW if col != ParegoKit.YELLOW else ParegoKit.ORANGE, Basis.IDENTITY, 0.26, PH * 0.9)
	# 잎: 줄기 옆의 초록 판
	b.brick(Vector3(c.x - U, y + PH, c.y), 1, 1, PH, ParegoKit.LIME, true)


## 흩어진 블록: 바닥에 떨어진 블록 하나(가끔 둘)
func _loose(b: ParegoKit.Bricks, c: Vector2, y: float, rng: RandomNumberGenerator) -> void:
	var shapes: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 2), Vector2i(2, 4), Vector2i(1, 4), Vector2i(2, 3)]
	var sh := shapes[rng.randi() % shapes.size()]
	if rng.randf() < 0.5:
		sh = Vector2i(sh.y, sh.x)
	var col := ParegoKit.PALETTE[rng.randi() % ParegoKit.PALETTE.size()]
	var corner := Vector3(c.x - sh.x * U * 0.5, y, c.y - sh.y * U * 0.5)
	b.brick(corner, sh.x, sh.y, BH, col, true)
	if rng.randf() < 0.35:
		b.brick(corner + Vector3(0, BH, 0), mini(sh.x, 2), mini(sh.y, 2), BH, ParegoKit.PALETTE[rng.randi() % ParegoKit.PALETTE.size()], true)
	_box_shape(Vector3(c.x, y + BH * 0.5, c.y), Vector3(sh.x * U, BH, sh.y * U))


## 알록달록 블록 탑: 4×4 받침판 위에 2×2 블록을 무지개 차례로 n개 쌓았다. 「흔들 블록탑」(BrickTower)과 똑같이 생겼다.
static func tower(b: ParegoKit.Bricks, c: Vector2, y: float, n: int, color_start: int) -> void:
	b.brick_at(c, y, 4, 4, PH, ParegoKit.WHITE, true, _rect(c, 2))
	for k in n:
		var col := ParegoKit.RAINBOW[(color_start + k) % ParegoKit.RAINBOW.size()]
		b.brick_at(c, y + PH + k * BH, 2, 2, BH, col, k == n - 1)


# --- 무지개 다리 ---

## 꽃 블록 들판 남쪽 큰길 위에 걸친 무지개 블록 다리: 여섯 빛깔 띠가 반원으로 계단지게 쌓였다(아래로 지나간다).
func _arch() -> void:
	var c := ParegoLayout.ARCH
	var b := _chunk(c)
	var y0 := terrain.height_at(c.x, c.y)
	var r0 := ParegoLayout.ARCH_RADIUS
	var band_w := 0.88
	var r1 := r0 + ParegoLayout.ARCH_BANDS * band_w
	# 반원을 블록 칸(가로 U, 세로 블록 높이)으로 나눠, 칸 가운데가 띠 안에 들면 그 띠의 빛깔 블록을 놓는다.
	var nx := int(ceil(r1 / U))
	var ny := int(ceil(r1 / BH))
	for j in ny:
		for i in range(-nx, nx):
			var x := c.x + (i + 0.5) * U
			var yy := (j + 0.5) * BH
			var rho := Vector2(x - c.x, yy).length()
			if rho < r0 or rho >= r1:
				continue
			var band := clampi(int((rho - r0) / band_w), 0, ParegoLayout.ARCH_BANDS - 1)
			# 바로 위 칸도 다리면 돌기가 가린다.
			var above := Vector2(x - c.x, yy + BH).length()
			var covered := above >= r0 and above < r1
			b.brick(Vector3(x - U * 0.5, y0 + j * BH, c.y - U), 1, 2, BH, ParegoKit.RAINBOW[band % ParegoKit.RAINBOW.size()], not covered)
	var foot := ParegoLayout.ARCH_RADIUS + ParegoLayout.ARCH_BANDS * U * 0.5
	for s: float in [-1.0, 1.0]:
		_box_shape(Vector3(c.x + s * foot, y0 + 2.0, c.y), Vector3(ParegoLayout.ARCH_BANDS * U, 4.0, 1.6))


# --- 장난감 공사장 ---

func _yard() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ParegoLayout.SEED + 55
	for prop: Array in ParegoLayout.YARD_PROPS:
		var at := ParegoLayout.snap(prop[1])
		var y := terrain.height_at(at.x, at.y)
		var b := _chunk(at)
		match int(prop[0]):
			0:
				_crane(b, at, y)
			1:
				_brick_pile(b, at, y, rng)
			_:
				_half_wall(b, at, y)


## 블록 기중기: 노란 2×2 기둥(14단), 꼭대기의 긴 팔(노란 1×12), 뒤의 회색 무게추, 팔 끝에 매달린 검은 갈고리
func _crane(b: ParegoKit.Bricks, c: Vector2, y: float) -> void:
	var n := 14
	b.brick_at(c, y, 4, 4, BH, ParegoKit.DARK_GREY, true, _rect(c, 2))
	for k in n:
		b.brick_at(c, y + BH + k * BH, 2, 2, BH, ParegoKit.YELLOW if k % 2 == 0 else ParegoKit.BLACK.lightened(0.15), false)
	var top := y + BH * (n + 1)
	b.brick(Vector3(c.x - 12 * U, top, c.y - U * 0.5), 15, 1, BH, ParegoKit.YELLOW, true)
	b.brick(Vector3(c.x + U, top + BH, c.y - U), 2, 2, BH * 2.0, ParegoKit.GREY, true)
	var hook := Vector3(c.x - 11.5 * U, top, c.y)
	b.box(hook - Vector3(0, 3.0, 0), Vector3(0.08, 6.0, 0.08), ParegoKit.BLACK)
	b.brick(Vector3(hook.x - U * 0.5, top - 6.6, c.y - U * 0.5), 1, 1, BH * 0.6, ParegoKit.BLACK, false)
	# 갈고리에 매달린 블록 하나
	b.brick(Vector3(hook.x - U, top - 6.6 - BH, c.y - U), 2, 2, BH, ParegoKit.RED, true)
	_box_shape(Vector3(c.x, y + BH * (n + 1) * 0.5, c.y), Vector3(3.2, BH * (n + 1), 3.2))


## 블록 더미: 2×4 블록을 엇갈려 3~5단 쌓았다(빛깔은 제각각).
func _brick_pile(b: ParegoKit.Bricks, c: Vector2, y: float, rng: RandomNumberGenerator) -> void:
	var levels := rng.randi_range(3, 5)
	for k in levels:
		var along_x := k % 2 == 0
		for j in 2:
			var off := (float(j) - 0.5) * 2.0 * U
			var col := ParegoKit.PALETTE[rng.randi() % ParegoKit.PALETTE.size()]
			if along_x:
				b.brick(Vector3(c.x - 2 * U, y + k * BH, c.y + off - U), 4, 2, BH, col, k == levels - 1)
			else:
				b.brick(Vector3(c.x + off - U, y + k * BH, c.y - 2 * U), 2, 4, BH, col, k == levels - 1)
	_box_shape(Vector3(c.x, y + levels * BH * 0.5, c.y), Vector3(4 * U, levels * BH, 4 * U))


## 짓다 만 벽: 빨간 1×4 블록을 엇갈려 쌓다 만 계단 모양 벽(12칸 길이)
func _half_wall(b: ParegoKit.Bricks, c: Vector2, y: float) -> void:
	var length := 12
	var x0 := c.x - length * U * 0.5
	for row in 6:
		var shift := 2 if row % 2 == 1 else 0
		var upto := length - row * 2
		var x := shift
		while x + 4 <= upto:
			b.brick(Vector3(x0 + x * U, y + row * BH, c.y - U * 0.5), 4, 1, BH, ParegoKit.RED if (x / 4 + row) % 3 != 0 else ParegoKit.WHITE,
				true)
			x += 4
	_box_shape(Vector3(c.x - 1.0, y + 2.0, c.y), Vector3(length * U - 2.0, 4.0, U))


# --- 가장자리 산 ---

## 가장자리를 두른 블록 산: 큰 블록 덩어리를 계단처럼 서너 층 쌓고 꼭대기는 하얀 눈 블록(쌓은 줄과 돌기는 셰이더가 그린다).
func _mountains() -> void:
	var mb := MeshKit.Builder.new()
	mb.grain = false
	var rng := RandomNumberGenerator.new()
	rng.seed = ParegoLayout.SEED + 77
	var half := ParegoLayout.HALF_SIZE
	var n := int(half * 2.0 / MOUNTAIN_STEP)
	for side in 4:
		for i in n:
			var a := -half + (i + 0.5) * MOUNTAIN_STEP
			if side >= 2 and absf(a) > half - 46.0:
				continue
			var width := snappedf(MOUNTAIN_STEP + rng.randf_range(4.0, 14.0), U * 2.0)
			var depth := snappedf(rng.randf_range(34.0, 46.0), U * 2.0)
			var inner := ParegoLayout.RIM + depth * 0.5
			var c := Vector2(a, -inner) if side == 0 else (Vector2(a, inner) if side == 1 else \
				(Vector2(-inner, a) if side == 2 else Vector2(inner, a)))
			c = ParegoLayout.snap(c)
			var size := Vector2(width, depth) if side < 2 else Vector2(depth, width)
			var tiers := rng.randi_range(3, 5)
			# 이웃 산의 같은 높이 면이 겹쳐 깜빡이지 않게 바닥을 조금씩 어긋나게 둔다.
			var y := -2.0 - 0.07 * float((i + side) % 4)
			var palette: Array[Color] = [ParegoKit.GREY, ParegoKit.DARK_GREY, ParegoKit.GREY.lightened(0.1)]
			if rng.randf() < 0.3:
				palette = [ParegoKit.DARK_GREEN, ParegoKit.GREEN, ParegoKit.GREY]
			for t in tiers:
				var h := float(rng.randi_range(4, 8)) * BH
				var col := palette[t % palette.size()]
				if t == tiers - 1:
					col = ParegoKit.WHITE
				mb.box(Vector3(c.x, y + h * 0.5, c.y), Vector3(size.x, h, size.y), col, Basis.IDENTITY, Color(0, 0, 0, 0), 0.0)
				if t == 0:
					_box_shape(Vector3(c.x, y + h * 0.5, c.y), Vector3(size.x, h, size.y))
				y += h
				size = Vector2(maxf(size.x - snappedf(rng.randf_range(5.0, 9.0), U * 2.0), 8.0),
					maxf(size.y - snappedf(rng.randf_range(5.0, 9.0), U * 2.0), 8.0))
			mountain_count += 1
	var mi := MeshInstance3D.new()
	mi.name = "Mountains"
	mi.mesh = mb.commit()
	mi.material_override = ParegoKit.studded_material()
	add_child(mi)
