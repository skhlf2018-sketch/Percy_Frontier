class_name BrickGate
extends Node3D
## 블록성 성문의 블록 창살(5지역 파레고). 대피라미드·기계성의 철창(IronGate)과 같은 쓰임새: 잠기면 창살이 바닥에서 솟아올라
## 문을 막고(충돌 WORLD), 열리면 땅속으로 내려가 숨는다(장난감 성문처럼). 검은 1×1 블록 기둥과 빨간 가로 판으로 쌓은 창살이다.
## 문 가운데(벽 두께의 가운데, 바닥 높이)와 안에서 바깥을 보는 방향, 문 너비·높이로 놓는다(setup).

signal locked
signal unlocked

const GATE_TIME := 0.5

var door_center := Vector3.ZERO
var door_normal := Vector3.BACK
var width: float = 6.4
var height: float = 7.68
var is_locked: bool = false
## 문을 막는 충돌체(잠기면 collision_layer = WORLD)
var body: StaticBody3D

var _bars: Node3D
var _gate_t: float = 0.0


func setup(door_at: Vector3, out_dir: Vector3, w: float, h: float) -> void:
	door_center = door_at
	door_normal = out_dir.normalized()
	width = w
	height = h
	name = "BrickGate"


func _ready() -> void:
	_build()
	_apply(1.0 if is_locked else 0.0)


## 잠근다(쿵 소리). 이미 잠겼으면 false.
func lock() -> bool:
	if is_locked:
		return false
	is_locked = true
	if body:
		body.collision_layer = CombatLayers.WORLD
	Sfx.play_at(&"wall_crash", door_center + Vector3.UP * 2.0, 2.0, 0.8)
	Sfx.play_at(&"anvil_strike", door_center + Vector3.UP * 3.0, 0.0, 0.7)
	locked.emit()
	return true


## 연다. 이미 열렸으면 false.
func unlock() -> bool:
	if not is_locked:
		return false
	is_locked = false
	if body:
		body.collision_layer = 0
	Sfx.play_at(&"anvil_strike", door_center + Vector3.UP * 3.0, -2.0, 1.0)
	unlocked.emit()
	return true


## 창살이 내려온 정도(0 열림 .. 1 닫힘)
func closed_amount() -> float:
	return _gate_t


func _process(delta: float) -> void:
	var want := 1.0 if is_locked else 0.0
	if not is_equal_approx(_gate_t, want):
		_apply(move_toward(_gate_t, want, delta / GATE_TIME))


func _build() -> void:
	var along := Vector3(-door_normal.z, 0.0, door_normal.x)
	var basis := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	body = StaticBody3D.new()
	body.name = "Gate"
	body.collision_layer = CombatLayers.WORLD if is_locked else 0
	body.collision_mask = 0
	body.transform = Transform3D(basis, door_center)
	add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, height, 0.5)
	cs.shape = bs
	cs.position = Vector3(0, height * 0.5, 0)
	body.add_child(cs)
	_bars = Node3D.new()
	_bars.name = "Bars"
	body.add_child(_bars)
	# 검은 1×1 블록 기둥(칸마다 이음 줄이 보이게 한 칸씩 쌓는다)과 빨간 가로 판, 맨 위의 노란 판
	var bricks := ParegoKit.Bricks.new()
	var u := ParegoKit.U
	var cols := int(width / u)
	var rows := int(ceilf(height / ParegoKit.BRICK_H))
	var bars := maxi(int(width / 1.4) + 1, 2)
	var xs: Array[float] = []
	for k in bars:
		xs.append(lerpf(-width * 0.5 + u * 0.5, width * 0.5 - u * 0.5, float(k) / float(bars - 1)))
	for x in xs:
		for r in rows:
			bricks.box(Vector3(x, r * ParegoKit.BRICK_H + ParegoKit.BRICK_H * 0.5, 0.0), Vector3(u * 0.62, ParegoKit.BRICK_H - 0.02,
				u * 0.62), ParegoKit.BLACK)
	for r in range(1, rows, 3):
		var y := r * ParegoKit.BRICK_H
		bricks.box(Vector3(0, y, 0.0), Vector3(width - 0.1, ParegoKit.PLATE_H, u * 0.5), ParegoKit.RED)
		for c in cols:
			var sx := -width * 0.5 + (c + 0.5) * u
			var near_bar := false
			for x in xs:
				if absf(x - sx) < u * 0.45:
					near_bar = true
			if not near_bar:
				bricks.stud(Vector3(sx, y + ParegoKit.PLATE_H * 0.5, 0.0), ParegoKit.RED, Basis.IDENTITY, ParegoKit.STUD_R * 0.7,
					ParegoKit.STUD_H * 0.8)
	bricks.box(Vector3(0, rows * ParegoKit.BRICK_H, 0.0), Vector3(width - 0.1, ParegoKit.PLATE_H, u * 0.7), ParegoKit.YELLOW)
	var mi := MeshInstance3D.new()
	mi.name = "Bars"
	mi.mesh = bricks.commit()
	mi.material_override = ParegoKit.plastic_material()
	_bars.add_child(mi)


## 0이면 열림(땅속으로 내려가 숨는다), 1이면 닫힘
func _apply(t: float) -> void:
	_gate_t = t
	if _bars:
		_bars.position.y = -(1.0 - ease(t, 0.4)) * (height + 1.0)
		_bars.visible = t > 0.001
