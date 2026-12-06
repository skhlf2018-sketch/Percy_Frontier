class_name TreasureRoom
extends Node3D
## 보물상자 방(대피라미드 미로 중간, 문 하나). 방 안쪽 구석의 보물상자는 미믹(ChestMimic)이다.
## - 플레이어가 방에 들어와 미믹이 깨어나는 순간(조우) 들어온 문이 철창으로 잠긴다. 미믹을 쓰러뜨려야 열린다.
## - 밖에서 쏘아 깨우면(플레이어가 방 밖에 있으면) 잠그지 않는다. 미믹이 문 밖으로 쫓아 나온다.
## - 쓰러지거나 쉬면 미믹이 다시 상자인 척하고(야외 무리와 같은 규칙) 철창은 열린다.
## - 철창은 IronGate(스핑크스의 방과 함께 쓴다).

signal locked
signal unlocked

var index: int = 0
## 방 안(x, z)
var rect := Rect2()
## 문 가운데(벽 두께의 가운데, 바닥 높이)와 방 안에서 바깥을 보는 방향
var door_center := Vector3.ZERO
var door_normal := Vector3.BACK
var chest_point := Vector3.ZERO
var group: EncounterGroup
var mimic: Enemy = null
var gate: IronGate
## 철창이 잠겼는지
var is_locked: bool:
	get:
		return gate != null and gate.is_locked


func setup(i: int, room_rect: Rect2, door_at: Vector3, out_dir: Vector3, chest_at: Vector3) -> void:
	index = i
	name = "TreasureRoom%d" % i
	rect = room_rect
	door_center = door_at
	door_normal = out_dir.normalized()
	chest_point = chest_at


func _ready() -> void:
	gate = IronGate.new()
	gate.setup(door_center, door_normal)
	add_child(gate)
	gate.locked.connect(func() -> void: locked.emit())
	gate.unlocked.connect(func() -> void: unlocked.emit())
	group = EncounterGroup.new()
	group.name = "Mimic%d" % index
	group.mix = [[&"chest_mimic", 1]]
	group.spread = 0.0
	group.drop_height = 1.5
	group.position = chest_point
	add_child(group)


## 플레이어가 방 안에 있는지(문턱은 안에 들지 않는다)
func player_inside(p: Node3D) -> bool:
	return p != null and rect.grow(-0.4).has_point(Vector2(p.global_position.x, p.global_position.z))


func lock() -> void:
	if gate and gate.lock():
		GameEvents.notify("철창이 내려왔다! 미믹을 쓰러뜨려야 방을 나갈 수 있다", GameEvents.NoticeKind.WARNING)


func unlock() -> void:
	if gate:
		gate.unlock()


func _process(_delta: float) -> void:
	_watch()
	if is_locked and (mimic == null or not is_instance_valid(mimic) or not mimic.is_alive() \
			or (mimic is ChestMimic and (mimic as ChestMimic).disguised)):
		var killed := mimic != null and is_instance_valid(mimic) and not mimic.is_alive()
		unlock()
		if killed:
			GameEvents.notify("미믹을 쓰러뜨렸다 — 철창이 올라간다", GameEvents.NoticeKind.INFO)


## 무리가 새로 만든 미믹을 찾아 신호를 잇고 문 쪽을 보게 한다.
func _watch() -> void:
	if group == null or group.members.is_empty():
		return
	var m: Enemy = group.members[0]
	if m == mimic or not is_instance_valid(m):
		return
	mimic = m
	var to_door := door_center - m.global_position
	m.rotation.y = atan2(-to_door.x, -to_door.z)
	m.home_yaw = m.rotation.y
	if m.has_signal(&"revealed"):
		m.connect(&"revealed", _on_revealed)


func _on_revealed(p: Player) -> void:
	if player_inside(p):
		lock()
