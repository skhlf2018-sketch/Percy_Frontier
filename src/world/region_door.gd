@tool
class_name RegionDoor
extends RegionPortal
## 실내 구역(대피라미드 안)을 드나드는 문. 보스 포탈과 같은 길(Game.use_portal)로 지역을 옮기지만,
## 열쇠 보스가 없어 누구나 보고 지나간다(RegionPortal.can_pass). 모양은 문이 선 건물(피라미드 입구)이 맡고,
## 여기에는 상호작용 판정과 이름표만 둔다. 노드의 +Z 쪽이 문 앞(나온 사람이 서는 곳)이다.

## 안내 문구(비우면 "○○(으)로 간다")
@export var door_prompt: String = ""
## 이름표(비우면 없음)
@export var door_label: String = ""
## 판정 상자 크기(문 구멍 크기)
@export var opening := Vector3(3.2, 3.6, 2.0)


func _build() -> void:
	var dest_name := RegionDB.region_name(destination)
	prompt = door_prompt if door_prompt != "" else "들어간다 · %s%s 간다" % [dest_name, ro_particle(dest_name)]
	label_text = door_label
	_visual = Node3D.new()
	_visual.name = "DoorVisual"
	_add_internal(_visual)
	if door_label != "":
		var l := Label3D.new()
		l.text = door_label
		l.position = Vector3(0, opening.y + 0.9, 0.4)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 48
		l.pixel_size = 0.005
		l.outline_size = 12
		l.modulate = Color(1.0, 0.88, 0.62)
		_visual.add_child(l)
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = opening
	_shape.shape = bs
	_shape.position = Vector3(0, opening.y * 0.5, 0)
	_add_internal(_shape)
	_apply_open(false)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	refresh_for(_local_viewer())
