class_name ParegoCastle
extends Node3D
## 5지역 보스 「거대 렉오」의 성 「블록성」(파레고 북쪽, ParegoLayout.CASTLE): 블록을 높이 쌓은 네모난 성벽(블록 13단, 12.5m,
## 두께 3.2m)과 모서리 탑 넷(빨강·파랑·초록·노랑 계단 지붕), 남쪽 성문 양옆의 문탑 둘, 성벽 위의 하얀 흉벽 블록.
## 남쪽 성문(너비 6.4m, 높이 7.7m)에는 무지개 블록 문틀과 블록 창살(BrickGate, 보스전 동안 잠긴다)이 있다.
## 안뜰(73.6m 네모)이 보스 전장이고, 북쪽 끝에 블록 왕좌(빨강·노랑·파랑 등받이)가 있다. 성문에서 왕좌까지 빨강·하양 타일 길,
## 안뜰 네 귀퉁이에 블록 등불이 선다.
## 성벽·탑은 큰 블록 덩어리(쌓은 줄과 윗면 돌기를 셰이더로 그린다)이고, 흉벽·지붕·왕좌·문틀·등불은 돌기 달린 블록이다.
## 충돌체는 WORLD 층이고 내비게이션 원본 그룹에 들어간다(성문 창살은 열려 있을 때는 충돌하지 않는다).

const U := ParegoKit.U
const BH := ParegoKit.BRICK_H
## 성벽 아래가 땅에 묻히는 깊이
const SINK := 0.48
const TOWER := 9.6
const TOWER_H := 16.32
const GATE_TOWER := 6.4
const GATE_TOWER_H := 15.36
const ROOF_COLORS: Array[Color] = [ParegoKit.RED, ParegoKit.BLUE, ParegoKit.GREEN, ParegoKit.YELLOW]

var gate: BrickGate
var body: StaticBody3D
## 안뜰 가운데(땅 높이)와 왕좌 앞(보스가 앉는 자리)
var courtyard_center := Vector3.ZERO
var throne_at := Vector3.ZERO
## 성문 가운데(벽 두께 가운데, 땅 높이)와 바깥(남쪽) 방향
var gate_center := Vector3.ZERO
var gate_out := Vector3.BACK
## 지은 것 수(테스트용): 성벽·탑 덩어리, 흉벽 블록, 탑
var wall_boxes: int = 0
var merlons: int = 0
var towers: int = 0

var _ground: float = 0.0
var _mass: MeshKit.Builder
var _bricks: ParegoKit.Bricks
var _glow: ParegoKit.Bricks


func build(world: ParegoWorld) -> void:
	name = "BrickCastle"
	_ground = world.terrain.point_at(ParegoLayout.CASTLE.get_center()).y
	var cc := ParegoLayout.COURTYARD.get_center()
	courtyard_center = Vector3(cc.x, _ground, cc.y)
	throne_at = Vector3(ParegoLayout.THRONE.x, _ground, ParegoLayout.THRONE.y)
	gate_center = Vector3(ParegoLayout.CASTLE_GATE.x, _ground, ParegoLayout.CASTLE_GATE.y)
	gate_out = Vector3.BACK
	body = StaticBody3D.new()
	body.name = "CastleColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	_mass = MeshKit.Builder.new()
	_mass.grain = false
	_bricks = ParegoKit.Bricks.new()
	_glow = ParegoKit.Bricks.new()
	_walls()
	_towers()
	_gate_frame()
	_throne()
	_carpet()
	_lamps()
	var mi := MeshInstance3D.new()
	mi.name = "CastleMass"
	mi.mesh = _mass.commit()
	mi.material_override = ParegoKit.studded_material()
	add_child(mi)
	var bi := MeshInstance3D.new()
	bi.name = "CastleBricks"
	bi.mesh = _bricks.commit()
	bi.material_override = ParegoKit.plastic_material()
	add_child(bi)
	if not _glow.is_empty():
		var gi := MeshInstance3D.new()
		gi.name = "CastleLamps"
		gi.mesh = _glow.commit()
		gi.material_override = ParegoKit.glow_material()
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(gi)
	gate = BrickGate.new()
	gate.setup(gate_center, gate_out, ParegoLayout.CASTLE_GATE_W, ParegoLayout.CASTLE_GATE_H)
	add_child(gate)


## 성 안뜰 사각형(x, z)
func courtyard() -> Rect2:
	return ParegoLayout.COURTYARD


# --- 성벽 ---

## 덩어리 하나(아래 y0에서 위 y1, x·z 사각형): 메시와 충돌체를 함께 만든다.
func _mass_box(r: Rect2, y0: float, y1: float, col: Color, collide: bool = true) -> void:
	var c := Vector3(r.get_center().x, _ground + (y0 + y1) * 0.5, r.get_center().y)
	var size := Vector3(r.size.x, y1 - y0, r.size.y)
	_mass.box(c, size, col, Basis.IDENTITY, Color(0, 0, 0, 0), 0.0)
	wall_boxes += 1
	if collide:
		_shape(c, size)


## 성벽 한 토막: 아래 두 단은 짙은 회색, 몸은 회색, 위에서 두 번째 단은 하얀 띠, 맨 윗단은 파랑. from_y부터 쌓는다.
func _wall_piece(r: Rect2, from_y: float = -SINK) -> void:
	var h := ParegoLayout.CASTLE_WALL_H
	var bands: Array = [[-SINK, BH * 2.0, ParegoKit.DARK_GREY], [BH * 2.0, h - BH * 2.0, ParegoKit.GREY],
		[h - BH * 2.0, h - BH, ParegoKit.WHITE], [h - BH, h, ParegoKit.BLUE]]
	for band: Array in bands:
		var y0 := maxf(float(band[0]), from_y)
		var y1 := float(band[1])
		if y1 <= y0 + 0.01:
			continue
		_mass_box(r, y0, y1, band[2], false)
	var y_lo := maxf(-SINK, from_y)
	_shape(Vector3(r.get_center().x, _ground + (y_lo + h) * 0.5, r.get_center().y), Vector3(r.size.x, h - y_lo, r.size.y))


func _walls() -> void:
	var c := ParegoLayout.CASTLE
	var t := ParegoLayout.CASTLE_WALL
	var gw := ParegoLayout.CASTLE_GATE_W
	var north := Rect2(c.position.x, c.position.y, c.size.x, t)
	# 성문 옆 토막의 끝은 문탑 속에 묻는다(문탑 안쪽 면과 겹쳐 깜빡이지 않게).
	var gx := ParegoLayout.CASTLE_GATE.x
	var south_l := Rect2(c.position.x, c.end.y - t, (gx - gw * 0.5 - U) - c.position.x, t)
	var south_r := Rect2(gx + gw * 0.5 + U, c.end.y - t, c.end.x - (gx + gw * 0.5 + U), t)
	var west := Rect2(c.position.x, c.position.y + t, t, c.size.y - t * 2.0)
	var east := Rect2(c.end.x - t, c.position.y + t, t, c.size.y - t * 2.0)
	for r in [north, south_l, south_r, west, east]:
		_wall_piece(r)
	# 성문 위 상인방
	_wall_piece(Rect2(ParegoLayout.CASTLE_GATE.x - gw * 0.5, c.end.y - t, gw, t), ParegoLayout.CASTLE_GATE_H)
	# 흉벽: 성벽 위 바깥 가장자리에 2×2 하얀 블록을 한 칸 걸러 세운다(탑 자리는 뺀다).
	var top := _ground + ParegoLayout.CASTLE_WALL_H
	var step := U * 4.0
	for side in 4:
		var along_x := side < 2
		var length := c.size.x if along_x else c.size.y
		var n := int(length / step)
		for k in n:
			var a := (c.position.x if along_x else c.position.y) + (k + 0.5) * step
			var p := Vector2.ZERO
			match side:
				0:
					p = Vector2(a, c.position.y + U)
				1:
					p = Vector2(a, c.end.y - U)
				2:
					p = Vector2(c.position.x + U, a)
				_:
					p = Vector2(c.end.x - U, a)
			if _near_tower(p):
				continue
			_bricks.brick(Vector3(p.x - U, top, p.y - U), 2, 2, BH, ParegoKit.WHITE)
			merlons += 1
	# 바깥 남쪽 벽의 깃발 판 둘(빨간 판에 노란 돌기)
	for sx: float in [-1.0, 1.0]:
		var x := sx * 20.0
		var z := c.end.y + 0.1
		_bricks.box(Vector3(x, _ground + 7.2, z), Vector3(3.2, 6.4, 0.16), ParegoKit.RED)
		_bricks.box(Vector3(x, _ground + 10.56, z), Vector3(3.6, 0.32, 0.32), ParegoKit.YELLOW)
		for k in 3:
			_bricks.stud(Vector3(x, _ground + 5.6 + k * 1.6, z + 0.08), ParegoKit.YELLOW, _up(Vector3.BACK), ParegoKit.STUD_R * 1.4,
				ParegoKit.STUD_H)


func _near_tower(p: Vector2) -> bool:
	var c := ParegoLayout.CASTLE
	for corner: Vector2 in [c.position, Vector2(c.end.x, c.position.y), Vector2(c.position.x, c.end.y), c.end]:
		if absf(p.x - corner.x) < TOWER * 0.5 + U and absf(p.y - corner.y) < TOWER * 0.5 + U:
			return true
	for sx: float in [-1.0, 1.0]:
		var g := Vector2(ParegoLayout.CASTLE_GATE.x + sx * (ParegoLayout.CASTLE_GATE_W * 0.5 + GATE_TOWER * 0.5), ParegoLayout.CASTLE_GATE.y)
		if absf(p.x - g.x) < GATE_TOWER * 0.5 + U and absf(p.y - g.y) < GATE_TOWER * 0.5 + U:
			return true
	# 성문 위(상인방 흉벽은 문틀 장식이 대신한다)
	return absf(p.x - ParegoLayout.CASTLE_GATE.x) < ParegoLayout.CASTLE_GATE_W * 0.5 and absf(p.y - ParegoLayout.CASTLE_GATE.y) < U * 3.0


# --- 탑 ---

## 네모 탑: 성벽과 같은 띠, 꼭대기에 계단 지붕(돌기 블록)과 깃대
func _tower(center: Vector2, size: float, h: float, roof: Color) -> void:
	var r := Rect2(center - Vector2(size, size) * 0.5, Vector2(size, size))
	var bands: Array = [[-SINK, BH * 2.0, ParegoKit.DARK_GREY], [BH * 2.0, h - BH * 2.0, ParegoKit.GREY],
		[h - BH * 2.0, h - BH, ParegoKit.WHITE], [h - BH, h, roof.darkened(0.15)]]
	for band: Array in bands:
		_mass_box(r, float(band[0]), float(band[1]), band[2], false)
	_shape(Vector3(center.x, _ground + (h - SINK) * 0.5, center.y), Vector3(size, h + SINK, size))
	# 계단 지붕: 한 단마다 두 칸씩 좁아진다.
	var cells := int(roundf(size / U)) - 2
	var y := _ground + h
	var lvl := 0
	while cells >= 2:
		var next := cells - 3 if cells - 3 >= 2 else 0
		var hide := Rect2()
		if next >= 2:
			hide = Rect2(center.x - next * U * 0.5, center.y - next * U * 0.5, next * U, next * U)
		var col := roof if lvl % 2 == 0 else roof.lightened(0.18)
		_bricks.brick(Vector3(center.x - cells * U * 0.5, y, center.y - cells * U * 0.5), cells, cells, BH, col, true, hide)
		y += BH
		cells = next
		lvl += 1
	# 깃대와 깃발
	_bricks.box(Vector3(center.x, y + 1.6, center.y), Vector3(0.16, 3.2, 0.16), ParegoKit.WHITE)
	_bricks.box(Vector3(center.x + 0.7, y + 2.6, center.y), Vector3(1.2, 0.8, 0.08), roof.lightened(0.1))
	towers += 1


func _towers() -> void:
	var c := ParegoLayout.CASTLE
	var corners: Array[Vector2] = [c.position, Vector2(c.end.x, c.position.y), Vector2(c.position.x, c.end.y), c.end]
	for i in corners.size():
		_tower(corners[i], TOWER, TOWER_H, ROOF_COLORS[i % ROOF_COLORS.size()])
	for sx: float in [-1.0, 1.0]:
		var g := Vector2(ParegoLayout.CASTLE_GATE.x + sx * (ParegoLayout.CASTLE_GATE_W * 0.5 + GATE_TOWER * 0.5), ParegoLayout.CASTLE_GATE.y)
		_tower(g, GATE_TOWER, GATE_TOWER_H, ParegoKit.RED if sx < 0.0 else ParegoKit.BLUE)


# --- 성문 ---

## 성문 바깥쪽(문탑 앞면)의 무지개 블록 문틀(돌기가 바깥을 본다)과 안뜰 쪽의 하얀 문틀
func _gate_frame() -> void:
	var gx := ParegoLayout.CASTLE_GATE.x
	var gw := ParegoLayout.CASTLE_GATE_W
	var gh := ParegoLayout.CASTLE_GATE_H
	var gz := ParegoLayout.CASTLE_GATE.y
	var faces: Array = [[gz + GATE_TOWER * 0.5, 1.0], [gz - GATE_TOWER * 0.5, -1.0]]
	for f: Array in faces:
		var z: float = f[0]
		var sgn: float = f[1]
		var out := Vector3(0, 0, sgn)
		var depth := 0.4
		var k := 0
		# 양쪽 기둥(블록 한 단씩)
		for side: float in [-1.0, 1.0]:
			var x := gx + side * (gw * 0.5 + U * 0.5)
			var y := 0.0
			while y < gh - 0.01:
				var col := ParegoKit.RAINBOW[k % ParegoKit.RAINBOW.size()] if sgn > 0.0 else ParegoKit.WHITE
				_bricks.box(Vector3(x, _ground + y + BH * 0.5, z + sgn * depth * 0.5), Vector3(U, BH - 0.02, depth), col)
				_bricks.stud(Vector3(x, _ground + y + BH * 0.5, z + sgn * depth), col, _up(out))
				y += BH
				k += 1
		# 위 가로대
		var cells := int(roundf(gw / U)) + 2
		for i in cells:
			var x := gx - gw * 0.5 - U + (i + 0.5) * U
			var col := ParegoKit.RAINBOW[(k + i) % ParegoKit.RAINBOW.size()] if sgn > 0.0 else ParegoKit.WHITE
			_bricks.box(Vector3(x, _ground + gh + BH * 0.5, z + sgn * depth * 0.5), Vector3(U - 0.02, BH, depth), col)
			_bricks.stud(Vector3(x, _ground + gh + BH * 0.5, z + sgn * depth), col, _up(out))


# --- 왕좌 ---

## 블록 왕좌: 앉는 자리·팔걸이(짙은 회색), 빨강·노랑·파랑 줄무늬 등받이와 꼭대기의 큰 금빛 돌기 셋
func _throne() -> void:
	var tx := ParegoLayout.THRONE.x
	var seat_z := ParegoLayout.THRONE.y - 3.2
	_bricks.brick(Vector3(tx - 2.4, _ground, seat_z - 1.6), 6, 4, BH, ParegoKit.DARK_GREY, false)
	_bricks.brick(Vector3(tx - 2.4, _ground + BH, seat_z - 1.6), 6, 4, BH * 0.67, ParegoKit.RED, true)
	_shape(Vector3(tx, _ground + BH * 0.83, seat_z), Vector3(4.8, BH * 1.67, 3.2))
	for sx: float in [-1.0, 1.0]:
		var ax := tx + sx * 3.2
		_bricks.brick(Vector3(ax - 0.8, _ground, seat_z - 1.6), 2, 4, BH * 3.0, ParegoKit.DARK_GREY, true)
		_shape(Vector3(ax, _ground + BH * 1.5, seat_z), Vector3(1.6, BH * 3.0, 3.2))
	# 등받이
	var back_z := seat_z - 2.0
	var cols: Array[Color] = [ParegoKit.RED, ParegoKit.YELLOW, ParegoKit.BLUE]
	var rows := 10
	for r in rows:
		_bricks.brick(Vector3(tx - 4.0, _ground + r * BH, back_z - 0.4), 10, 1, BH, cols[(r / 2) % cols.size()], r == rows - 1)
	_shape(Vector3(tx, _ground + rows * BH * 0.5, back_z), Vector3(8.0, rows * BH, 0.8))
	for k in 3:
		var x := tx + (k - 1) * 2.4
		_bricks.stud(Vector3(x, _ground + rows * BH, back_z), Color(1.0, 0.8, 0.22), Basis.IDENTITY, 0.7, 0.5)


## 성문에서 왕좌까지 빨강·하양 타일 길(돌기 없는 얇은 판, 충돌 없음)
func _carpet() -> void:
	var z0 := ParegoLayout.COURTYARD.end.y
	var z1 := ParegoLayout.THRONE.y + 2.4
	var n := int((z0 - z1) / 1.6)
	for i in n:
		for j in 2:
			var col := ParegoKit.RED if (i + j) % 2 == 0 else ParegoKit.WHITE
			_bricks.box(Vector3(ParegoLayout.CASTLE_GATE.x + (j - 0.5) * 1.6, _ground + 0.05, z0 - (i + 0.5) * 1.6),
				Vector3(1.58, 0.1, 1.58), col)


## 안뜰 네 귀퉁이의 블록 등불: 성벽 귀퉁이에 붙인 검은 받침 위에 빛나는 노란 블록과 불빛.
## 사장님 결정(2026-12): 보스방(안뜰) 안에는 기둥이 없다. 예전의 등불 기둥(검은 1×1 기둥 셋)을 없애고 등불을 벽 귀퉁이에 붙였다
## (머리 위 높이라 충돌은 두지 않는다).
func _lamps() -> void:
	var r := ParegoLayout.COURTYARD.grow(-U * 0.8)
	for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		var x := corner.x
		var z := corner.y
		var into := Vector3(signf(x - ParegoLayout.COURTYARD.get_center().x), 0.0, signf(z - ParegoLayout.COURTYARD.get_center().y))
		_bricks.box(Vector3(x, _ground + 3.0 * BH - 0.08, z) + into * U * 0.2, Vector3(U * 1.6, 0.16, U * 1.6), ParegoKit.BLACK)
		_glow.box(Vector3(x, _ground + 3.5 * BH, z), Vector3(U * 1.4, BH, U * 1.4), Color(1.0, 0.85, 0.45))
		_bricks.box(Vector3(x, _ground + 4.0 * BH + 0.08, z) + into * U * 0.2, Vector3(U * 1.6, 0.16, U * 1.6), ParegoKit.BLACK)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.82, 0.55)
		l.light_energy = 1.4
		l.omni_range = 20.0
		l.shadow_enabled = false
		l.position = Vector3(x, _ground + 4.2, z)
		add_child(l)


# --- 도움 ---

func _shape(center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	body.add_child(cs)


## 위(+Y)가 dir을 보는 basis
static func _up(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var ref := Vector3.UP if absf(y.y) < 0.9 else Vector3.BACK
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)
