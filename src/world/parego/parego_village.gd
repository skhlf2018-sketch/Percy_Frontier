class_name ParegoVillage
extends Node3D
## 파레고의 「블록 마을」: 도착 지점이자 이 지역의 마을. 집·분수·등불·꽃밭이 모두 돌기 달린 블록이다.
## - 집: 알록달록한 블록 벽(1칸 두께, 네 단)에 하얀 창틀과 투명 창, 문, 계단처럼 물러나며 쌓은 지붕. 충돌이 있다.
## - 마당 가운데에 블록 분수(파란 투명 물 블록), 그 아래(남쪽)에 거점 「블록 마을」(휴식·부활·저장).
## - 대장간·금전점 노점과 주인은 RegionVillage가 세우고, ParegoWorld가 노점을 장난감 플라스틱으로 바꾼다.
## - 남쪽 끝에 기계성 왕좌의 방으로 돌아가는 포탈(ParegoWorld), 마당 네 귀퉁이의 블록 등불은 밤에 켜진다.

const U := ParegoKit.U
const BH := ParegoKit.BRICK_H
const PH := ParegoKit.PLATE_H
## 집: 마을 한가운데에서의 자리(x, z, 돌기 격자에 맞춘다), 크기(가로 칸, 세로 칸), 벽 색, 지붕 색
const HOUSES := [
	[Vector2(-28.8, -22.4), Vector2i(10, 8), ParegoKit.RED, ParegoKit.DARK_GREY],
	[Vector2(28.8, -22.4), Vector2i(10, 8), ParegoKit.YELLOW, ParegoKit.BLUE],
	[Vector2(-34.4, 4.8), Vector2i(8, 10), ParegoKit.AZURE, ParegoKit.RED],
	[Vector2(34.4, 4.8), Vector2i(8, 10), ParegoKit.WHITE, ParegoKit.GREEN],
	[Vector2(-24.0, 30.4), Vector2i(10, 6), ParegoKit.ORANGE, ParegoKit.BROWN],
	[Vector2(24.0, 30.4), Vector2i(10, 6), ParegoKit.LIME, ParegoKit.PURPLE],
]
const WALL_ROWS := 4
const WORDS: Array[String] = ["빨간 집", "블록 빵집", "꽃 블록 가게", "장난감 가게", "쉼터", "블록 도서관"]

var center := Vector3.ZERO
var supply: SupplyPoint
## 집 수(테스트용)
var house_count: int = 0
## 등불(밤에 켜진다)
var lamps: Array[OmniLight3D] = []
## 블록 수(테스트용)
var brick_count: int = 0

var _body: StaticBody3D
var _lamp_mat: ShaderMaterial


func build(world: RegionWorld) -> void:
	name = "BrickVillage"
	center = world.ground_point(ParegoLayout.VILLAGE)
	_body = StaticBody3D.new()
	_body.name = "VillageColliders"
	_body.collision_layer = CombatLayers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	var b := ParegoKit.Bricks.new()
	var windows := ParegoKit.Bricks.new()
	var glow := ParegoKit.Bricks.new()
	for i in HOUSES.size():
		var spec: Array = HOUSES[i]
		_house(b, windows, spec[0], spec[1], spec[2], spec[3], i)
	_fountain(b, windows)
	_lamps(b, glow)
	_flowerbeds(b)
	brick_count = b.bricks
	_emit(b, "VillageBricks", ParegoKit.plastic_material())
	_emit(windows, "VillageWindows", ParegoKit.clear_material(Color(0.55, 0.8, 1.0), 0.42), false)
	_lamp_mat = ParegoKit.glow_material()
	_emit(glow, "VillageLamps", _lamp_mat, false)
	var title := _label("블록 마을", 120, 0.03, Color(1.0, 0.85, 0.3))
	title.position = center + Vector3(0, 9.0, -16.0)
	title.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(title)
	var welcome := _label("어서 오세요! · 대장간 · 금전점 · 쉼터", 64, 0.012, Color(1.0, 1.0, 0.95))
	welcome.position = center + Vector3(0, 7.2, -16.0)
	welcome.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(welcome)
	# 거점(휴식·부활·저장): 분수 남쪽, 포탈(남쪽)을 등지고 북쪽을 본다.
	supply = SupplyPoint.new()
	supply.name = "Supply_brick_village"
	supply.label_text = "블록 마을"
	supply.position = center + Vector3(-4.0, 0, 9.6)
	supply.rotation.y = 0.0
	add_child(supply)


func _emit(b: ParegoKit.Bricks, node_name: String, mat: Material, shadows := true) -> void:
	if b.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = b.commit()
	mi.material_override = mat
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _shape(c: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = c
	_body.add_child(cs)


## 블록 집: 벽은 1칸 두께로 네 단(줄마다 엇갈린 블록), 마당 쪽 벽에 문과 창 둘, 지붕은 한 칸씩 물러나며 쌓은 계단 지붕.
func _house(b: ParegoKit.Bricks, windows: ParegoKit.Bricks, at: Vector2, size: Vector2i, wall: Color, roof: Color, idx: int) -> void:
	var c := Vector2(center.x + at.x, center.z + at.y)
	var y := center.y
	var w := size.x
	var d := size.y
	var x0 := c.x - w * U * 0.5
	var z0 := c.y - d * U * 0.5
	# 마당 쪽 면(문과 창이 나는 면)
	var to_center := Vector2(center.x, center.z) - c
	var face := 0  # 0 북(-z), 1 남(+z), 2 서(-x), 3 동(+x)
	if absf(to_center.x) > absf(to_center.y):
		face = 3 if to_center.x > 0.0 else 2
	else:
		face = 1 if to_center.y > 0.0 else 0
	# 바닥 판
	b.brick(Vector3(x0 - U, y, z0 - U), w + 2, d + 2, PH, ParegoKit.TAN, false)
	var fy := y + PH
	for row in WALL_ROWS:
		var stagger := 1 if row % 2 == 1 else 0
		var col := wall if row % 2 == 0 else wall.darkened(0.06)
		# 네 벽을 둘레 칸으로 돈다: 앞뒤 벽은 가로로, 옆 벽은 세로로(모서리는 앞뒤 벽이 맡는다). 줄마다 이음이 엇갈린다.
		for side in 4:
			var along_x := side < 2
			var length := w if along_x else d - 2
			var pieces: Array[Vector2i] = []
			var k := 0
			if stagger > 0:
				pieces.append(Vector2i(0, 2))
				k = 2
			while k < length:
				var n := mini(4, length - k)
				pieces.append(Vector2i(k, n))
				k += n
			for pc: Vector2i in pieces:
				var open_cells := 0
				for cell in range(pc.x, pc.x + pc.y):
					if _cell_open(side, face, cell, length, row):
						open_cells += 1
				if open_cells == 0:
					_wall_brick(b, side, x0, z0, w, d, fy + row * BH, pc.x, pc.y, col)
					continue
				# 문·창에 걸친 블록은 1칸 블록으로 나눠 열린 칸만 비운다.
				for cell in range(pc.x, pc.x + pc.y):
					if not _cell_open(side, face, cell, length, row):
						_wall_brick(b, side, x0, z0, w, d, fy + row * BH, cell, 1, col)
	# 문(어두운 갈색 판)과 창(하얀 창틀 + 투명 창)
	_openings(b, windows, x0, z0, w, d, face, fy)
	# 지붕: 벽 위로 한 칸 내민 판에서 시작해 한 칸씩 물러나며 쌓은 계단 지붕(보이는 가장자리마다 돌기)
	var roof_y := fy + WALL_ROWS * BH
	var ry := roof_y
	var steps := mini(w, d) / 2 + 1
	for k in steps:
		var nx := w + 2 - k * 2
		var nz := d + 2 - k * 2
		if nx <= 0 or nz <= 0:
			break
		var last := k == steps - 1 or nx - 2 <= 0 or nz - 2 <= 0
		var corner := Vector3(x0 - U + k * U, ry, z0 - U + k * U)
		var hide := Rect2(corner.x + U, corner.z + U, (nx - 2) * U, (nz - 2) * U) if not last else Rect2()
		var h := PH if k == 0 else BH * 0.5
		var rc := roof.darkened(0.12) if k == 0 else (roof if k % 2 == 1 else roof.lightened(0.08))
		b.brick(corner, nx, nz, h, rc, true, hide)
		ry += h
		if last:
			break
	# 굴뚝: 지붕 둘째 단의 귀퉁이 칸 위
	b.brick(Vector3(x0, roof_y + PH + BH * 0.5, z0), 1, 1, BH * 1.5, ParegoKit.DARK_GREY, true)
	_shape(Vector3(c.x, y + (ry - y) * 0.5, c.y), Vector3(w * U, ry - y, d * U))
	var sign := _label(WORDS[idx % WORDS.size()], 72, 0.014, Color(1.0, 1.0, 0.95))
	sign.position = Vector3(c.x, ry + 1.4, c.y)
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(sign)
	house_count += 1


## 벽 칸(cell)이 문·창 자리인지: 마당 쪽 벽 가운데에 문(2칸, 아래 두 단), 문 양옆에 창(2칸, 가운데 두 단)
func _cell_open(side: int, face: int, cell: int, length: int, row: int) -> bool:
	if side != face:
		return false
	var mid := length / 2
	if cell >= mid - 1 and cell < mid + 1:
		return row < 2
	var window := (cell >= 1 and cell < 3) or (cell >= length - 3 and cell < length - 1)
	return window and (row == 1 or row == 2)


## 벽 블록 하나: side 벽의 start칸부터 n칸
func _wall_brick(b: ParegoKit.Bricks, side: int, x0: float, z0: float, w: int, d: int, y: float, start: int, n: int, col: Color) -> void:
	match side:
		0: b.brick(Vector3(x0 + start * U, y, z0), n, 1, BH, col, false)
		1: b.brick(Vector3(x0 + start * U, y, z0 + (d - 1) * U), n, 1, BH, col, false)
		2: b.brick(Vector3(x0, y, z0 + (start + 1) * U), 1, n, BH, col, false)
		_: b.brick(Vector3(x0 + (w - 1) * U, y, z0 + (start + 1) * U), 1, n, BH, col, false)


## 문과 창: 비운 벽 칸에 문판과 창틀·투명 창을 끼우고, 칸 둘레의 남은 틈은 벽 색 1칸 블록으로 메운다.
func _openings(b: ParegoKit.Bricks, windows: ParegoKit.Bricks, x0: float, z0: float, w: int, d: int, face: int, fy: float) -> void:
	var along_x := face < 2
	var length := w if along_x else d - 2
	var mid := length / 2
	var spans: Array[Vector2i] = [Vector2i(mid - 1, mid + 1), Vector2i(1, 3), Vector2i(length - 3, length - 1)]
	for i in spans.size():
		var sp := spans[i]
		var is_door := i == 0
		var y0 := fy if is_door else fy + BH
		var h := BH * 2.0
		var a0 := float(sp.x) * U
		var a1 := float(sp.y) * U
		var center_a := (a0 + a1) * 0.5
		var pos := Vector3.ZERO
		var size := Vector3.ZERO
		match face:
			0: pos = Vector3(x0 + center_a, y0 + h * 0.5, z0 + U * 0.5)
			1: pos = Vector3(x0 + center_a, y0 + h * 0.5, z0 + (d - 0.5) * U)
			2: pos = Vector3(x0 + U * 0.5, y0 + h * 0.5, z0 + U + center_a)
			_: pos = Vector3(x0 + (w - 0.5) * U, y0 + h * 0.5, z0 + U + center_a)
		size = Vector3(a1 - a0, h, U) if along_x else Vector3(U, h, a1 - a0)
		if is_door:
			var door_size := size - (Vector3(0.0, 0.0, U * 0.6) if along_x else Vector3(U * 0.6, 0.0, 0.0))
			b.box(pos, door_size, ParegoKit.DARK_BROWN)
			# 문고리
			var knob := pos + (Vector3(0.45, -0.1, 0.0) if along_x else Vector3(0.0, -0.1, 0.45))
			var out := Vector3(0, 0, 0.18) if face == 1 else (Vector3(0, 0, -0.18) if face == 0 else (Vector3(-0.18, 0, 0) if face == 2 else Vector3(0.18, 0, 0)))
			b.box(knob + out, Vector3(0.12, 0.12, 0.12), ParegoKit.YELLOW)
		else:
			# 하얀 창틀(위아래 판)과 투명 창
			var frame_h := 0.12
			b.box(pos + Vector3.UP * (h * 0.5 - frame_h * 0.5), Vector3(size.x, frame_h, size.z), ParegoKit.WHITE)
			b.box(pos - Vector3.UP * (h * 0.5 - frame_h * 0.5), Vector3(size.x, frame_h, size.z), ParegoKit.WHITE)
			var pane := size - Vector3(0.0, frame_h * 2.0, 0.0)
			pane = Vector3(pane.x, pane.y, U * 0.25) if along_x else Vector3(U * 0.25, pane.y, pane.z)
			windows.box(pos, pane, Color(0.6, 0.85, 1.0))


## 마당 가운데의 블록 분수: 둥글게 둘러쌓은 하얀 블록 테, 파란 투명 물 블록, 가운데 기둥과 위로 솟는 물 블록
func _fountain(b: ParegoKit.Bricks, windows: ParegoKit.Bricks) -> void:
	var c := Vector2(center.x, center.z)
	var y := center.y
	var r := 4
	for iz in range(-r, r):
		for ix in range(-r, r):
			var p := Vector2(ix + 0.5, iz + 0.5)
			var d := p.length()
			if d > r:
				continue
			var corner := Vector3(c.x + ix * U, y, c.y + iz * U)
			if d > r - 1.2:
				b.brick(corner, 1, 1, BH, ParegoKit.WHITE if (ix + iz) % 2 == 0 else ParegoKit.GREY.lightened(0.2), true)
			else:
				b.brick(corner, 1, 1, PH, ParegoKit.BLUE.darkened(0.2), false)
	windows.box(Vector3(c.x, y + BH * 0.55, c.y), Vector3((r - 1) * 2 * U, BH * 0.5, (r - 1) * 2 * U), Color(0.4, 0.7, 1.0))
	for k in 3:
		b.brick(Vector3(c.x - U, y + k * BH, c.y - U), 2, 2, BH, ParegoKit.WHITE if k % 2 == 0 else ParegoKit.AZURE, k == 2)
	windows.box(Vector3(c.x, y + 3.0 * BH + 0.9, c.y), Vector3(0.5, 1.8, 0.5), Color(0.5, 0.8, 1.0))
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r * U
	cyl.height = BH * 3.0
	cs.shape = cyl
	cs.position = Vector3(c.x, y + BH * 1.5, c.y)
	_body.add_child(cs)


## 마당 네 귀퉁이의 블록 등불: 검은 1×1 기둥(다섯 단) 위의 노란 빛 블록. 밤에 켜진다.
func _lamps(b: ParegoKit.Bricks, glow: ParegoKit.Bricks) -> void:
	for p: Vector2 in [Vector2(-15.2, -15.2), Vector2(15.2, -15.2), Vector2(-15.2, 15.2), Vector2(15.2, 15.2)]:
		var c := Vector2(center.x + p.x, center.z + p.y)
		var y := center.y
		for k in 5:
			b.brick(Vector3(c.x, y + k * BH, c.y), 1, 1, BH, ParegoKit.BLACK.lightened(0.1), false)
		glow.box(Vector3(c.x + U * 0.5, y + 5.0 * BH + U * 0.5, c.y + U * 0.5), Vector3(U, U, U), Color(1.0, 0.85, 0.45))
		b.brick(Vector3(c.x - U * 0.5, y + 5.0 * BH + U, c.y - U * 0.5), 2, 2, PH, ParegoKit.BLACK.lightened(0.1), true)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.82, 0.5)
		l.omni_range = 14.0
		l.light_energy = 0.0
		l.position = Vector3(c.x + U * 0.5, y + 5.0 * BH + U * 0.5, c.y + U * 0.5)
		add_child(l)
		lamps.append(l)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(U, 5.0 * BH, U)
		cs.shape = bs
		cs.position = Vector3(c.x + U * 0.5, y + 2.5 * BH, c.y + U * 0.5)
		_body.add_child(cs)


## 마당 가장자리의 꽃밭(낮은 판 위의 꽃 블록)
func _flowerbeds(b: ParegoKit.Bricks) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ParegoLayout.SEED + 41
	var petal: Array[Color] = [ParegoKit.RED, ParegoKit.YELLOW, ParegoKit.PINK, ParegoKit.WHITE, ParegoKit.PURPLE]
	for p: Vector2 in [Vector2(-19.2, -4.0), Vector2(19.2, -4.0), Vector2(-8.0, -19.2), Vector2(8.0, -19.2)]:
		var c := Vector2(center.x + p.x, center.z + p.y)
		var y := center.y
		b.brick(Vector3(c.x - 2 * U, y, c.y - U), 4, 2, PH, ParegoKit.BROWN, false)
		for k in 4:
			var fx := c.x - 2 * U + (k + 0.5) * U
			var fz := c.y + (0.5 if k % 2 == 0 else -0.5) * U
			b.brick(Vector3(fx - U * 0.5, y + PH, fz - U * 0.5), 1, 1, PH * 2.0, ParegoKit.GREEN, false)
			b.stud(Vector3(fx, y + PH * 3.0, fz), petal[rng.randi() % petal.size()], Basis.IDENTITY, 0.34, 0.2)


func _label(text: String, size: int, pixel: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = pixel
	l.outline_size = maxi(size / 6, 8)
	l.modulate = col
	l.outline_modulate = Color(0.1, 0.08, 0.05)
	return l


## 밤의 정도(0..1)에 맞춰 등불을 켠다.
func set_night(amount: float) -> void:
	for l in lamps:
		l.light_energy = 2.4 * amount
	if _lamp_mat:
		_lamp_mat.set_shader_parameter(&"energy", lerpf(1.0, 3.0, amount))
