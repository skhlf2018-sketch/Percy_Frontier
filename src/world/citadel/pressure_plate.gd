class_name PressurePlate
extends Node3D
## 화살 함정의 발판: 바닥에 박힌 살짝 짙은 네모 판(가는 틈이 보인다). 플레이어가 밟으면 딸깍 하고 3cm 내려가고,
## 이어진 발사기들(ArrowTrap, Mode.PLATE)이 전조 뒤 화살을 쏜다. 다시 밟을 수 있기까지 잠깐 쉰다.

signal pressed

const SIZE := 1.6
const REARM := 1.6

var traps: Array[ArrowTrap] = []
var press_count: int = 0

var _top: MeshInstance3D
var _cool: float = 0.0
var _down: float = 0.0


func setup(at: Vector3, linked: Array[ArrowTrap]) -> PressurePlate:
	position = at
	traps = linked
	return self


func _ready() -> void:
	_top = MeshInstance3D.new()
	_top.name = "Plate"
	var b := MeshKit.Builder.new()
	b.grain = false
	b.default_bevel = 0.02
	b.box(Vector3(0, 0.01, 0), Vector3(SIZE, 0.04, SIZE), Color(0.24, 0.24, 0.26))
	b.box(Vector3(0, 0.032, 0), Vector3(SIZE - 0.3, 0.01, SIZE - 0.3), Color(0.2, 0.2, 0.22))
	_top.mesh = b.commit()
	_top.material_override = CityKit.metal_material()
	add_child(_top)
	var area := Area3D.new()
	area.name = "Trigger"
	area.collision_layer = 0
	area.collision_mask = CombatLayers.PLAYER
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(SIZE, 0.6, SIZE)
	cs.shape = bs
	cs.position = Vector3(0, 0.3, 0)
	area.add_child(cs)
	add_child(area)
	area.body_entered.connect(_on_body_entered)


func _on_body_entered(b: Node3D) -> void:
	if b is Player and (b as Player).alive:
		press()


## 밟았다: 이어진 발사기들이 쏜다.
func press() -> void:
	if _cool > 0.0:
		return
	_cool = REARM
	_down = 1.0
	press_count += 1
	Sfx.play_at(&"reload_out", global_position, 2.0, 0.6)
	for t in traps:
		if is_instance_valid(t):
			t.warn()
	pressed.emit()


func _physics_process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	_down = move_toward(_down, 0.0, delta * 1.2)
	if _top:
		_top.position.y = -0.03 * minf(_down * 3.0, 1.0)
