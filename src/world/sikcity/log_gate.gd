class_name LogGate
extends Node3D
## 고인돌 제단 싸움터 문의 통나무 창살(6지역 식시티). 대피라미드·기계성의 철창(IronGate)·블록성의 블록 창살(BrickGate)과 같은
## 쓰임새: 잠기면 끝이 뾰족한 통나무 창살이 땅에서 솟아 문을 막고(충돌 WORLD), 열리면 땅속으로 내려가 숨는다.
## 문 가운데(벽 두께의 가운데, 바닥 높이)와 안에서 바깥을 보는 방향, 문 너비·높이로 놓는다(setup).

signal locked
signal unlocked

const GATE_TIME := 0.5

var door_center := Vector3.ZERO
var door_normal := Vector3.BACK
var width: float = 6.0
var height: float = 5.2
var is_locked: bool = false
var body: StaticBody3D

var _bars: Node3D
var _gate_t: float = 0.0


func setup(door_at: Vector3, out_dir: Vector3, w: float, h: float) -> void:
	door_center = door_at
	door_normal = out_dir.normalized()
	width = w
	height = h
	name = "LogGate"


func _ready() -> void:
	_build()
	_apply(1.0 if is_locked else 0.0)


func lock() -> bool:
	if is_locked:
		return false
	is_locked = true
	if body:
		body.collision_layer = CombatLayers.WORLD
	Sfx.play_at(&"wall_crash", door_center + Vector3.UP * 2.0, 2.0, 0.7)
	locked.emit()
	return true


func unlock() -> bool:
	if not is_locked:
		return false
	is_locked = false
	if body:
		body.collision_layer = 0
	Sfx.play_at(&"wall_crash", door_center + Vector3.UP * 2.0, -2.0, 0.9)
	unlocked.emit()
	return true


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
	bs.size = Vector3(width, height, 0.6)
	cs.shape = bs
	cs.position = Vector3(0, height * 0.5, 0)
	body.add_child(cs)
	_bars = Node3D.new()
	_bars.name = "Bars"
	body.add_child(_bars)
	var k := MeshKit.Builder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6611
	var n := int(width / 0.55)
	for i in n:
		var x := lerpf(-width * 0.5 + 0.25, width * 0.5 - 0.25, float(i) / float(maxi(n - 1, 1)))
		var h := height * rng.randf_range(0.92, 1.0)
		k.frustum(Vector3(x, -0.2, 0), Vector3(x, h, 0), 0.2, 0.18, 8, SikKit.LOG, 0.0, 0.0, false, 0.02, rng)
		k.frustum(Vector3(x, h, 0), Vector3(x, h + 0.5, 0), 0.18, 0.02, 8, SikKit.LOG.lightened(0.15), 0.0, 0.0, true)
	for y: float in [height * 0.3, height * 0.75]:
		k.box(Vector3(0, y, -0.22), Vector3(width, 0.18, 0.14), SikKit.LOG_DARK)
		k.box(Vector3(0, y, 0.22), Vector3(width, 0.18, 0.14), SikKit.LOG_DARK)
	var mi := MeshInstance3D.new()
	mi.name = "Logs"
	mi.mesh = k.commit()
	mi.material_override = MeshKit.solid_material()
	_bars.add_child(mi)


func _apply(t: float) -> void:
	_gate_t = t
	if _bars:
		_bars.position.y = -(1.0 - ease(t, 0.4)) * (height + 1.0)
		_bars.visible = t > 0.001
