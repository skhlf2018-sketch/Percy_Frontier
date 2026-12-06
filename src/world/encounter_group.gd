class_name EncounterGroup
extends Node3D
## 야외 무리. 시작할 때 적을 배치하고 규칙에 따라 다시 배치한다(기획서 §19.1, §19.3).
## - 거점에서 휴식하면 모든 야외 무리가 다시 나타난다.
## - 플레이어가 쓰러지면 교전 중이던 무리만 처음 상태로 돌아간다.

signal engaged

@export var enemy_scene: PackedScene
## 종 id로 만들 때(EnemyBody). 비어 있으면 enemy_scene을 쓴다.
@export var species: StringName
## 섞어 넣을 종: [[종 id, 수], [종 id, 수, "night"|"day"], ...]. 지정하면 count·species 대신 이 목록대로 만든다.
@export var mix: Array = []
## 무리 전체가 나타나는 때: "" 언제나, "night" 밤에만, "day" 낮에만
@export var condition: String = ""
## 지금이 밤인지 알려 주는 함수(야외에서 FieldEncounters가 넣는다). 비어 있으면 낮으로 본다.
var is_night: Callable = Callable()
@export var count: int = 1
## 여러 마리일 때 원형 배치 반경
@export var spread: float = 2.5
@export var ambush: bool = false
## 바닥을 찾는 광선을 이만큼 위에서 쏜다(탑 위처럼 높은 자리에 세울 때 크게).
@export var drop_height: float = 4.0
## 높은 자리(탑 위)의 반경. 0보다 크면 구성원이 그 자리를 지킨다(set_perch가 있는 종).
@export var perch: float = 0.0
## 적을 붙일 노드(비우면 부모)
@export var spawn_parent: NodePath

## true면 시작할 때 만들지 않는다(RegionEncounters가 플레이어 가까이에서 만들고, 다치지 않은 채 멀어지면 치운다).
var lazy: bool = false
## lazy 무리를 지금 만들어도 되는지(플레이어가 가까운지) 알려 주는 함수(EncounterGroup → bool)
var spawn_gate: Callable = Callable()
## 지금 구성원을 만들어 두었는지
var spawned: bool = false

var members: Array[Enemy] = []


func _ready() -> void:
	if not lazy:
		spawn_all.call_deferred()


func _night() -> bool:
	return is_night.is_valid() and bool(is_night.call())


func _time_ok(cond: String) -> bool:
	match cond:
		"night":
			return _night()
		"day":
			return not _night()
	return true


## 시간에 따라 구성이 달라지는 무리인지
func has_time_condition() -> bool:
	if condition != "":
		return true
	for m: Array in mix:
		if m.size() > 2:
			return true
	return false


## 이번에 만들 종 목록(무리 구성). 지금 시간에 맞지 않는 종은 뺀다.
func roster() -> Array[StringName]:
	var out: Array[StringName] = []
	if not _time_ok(condition):
		return out
	if not mix.is_empty():
		for m: Array in mix:
			if m.size() > 2 and not _time_ok(String(m[2])):
				continue
			for i in int(m[1]):
				out.append(StringName(m[0]))
		return out
	for i in count:
		out.append(species)
	return out


func _make(id: StringName) -> Enemy:
	if id != &"":
		return EnemyBody.create(id)
	return enemy_scene.instantiate() if enemy_scene else null


func spawn_all() -> void:
	despawn_all()
	spawned = true
	if enemy_scene == null and species == &"" and mix.is_empty():
		return
	var parent: Node3D = get_node_or_null(spawn_parent) if not spawn_parent.is_empty() else get_parent()
	var list := roster()
	var n := list.size()
	for i in n:
		var offset := Vector3.ZERO
		if n > 1:
			var angle := TAU * float(i) / float(n)
			offset = Vector3(cos(angle), 0.0, sin(angle)) * spread
		var point := _ground(global_position + offset)
		var e: Enemy = _make(list[i])
		if e == null:
			continue
		e.position = parent.to_local(point)
		e.rotation.y = global_rotation.y + randf_range(-0.4, 0.4)
		e.ambush = ambush
		e.encounter = self
		if perch > 0.0 and e.has_method("set_perch"):
			e.set_perch(perch)
		parent.add_child(e)
		e.reset_physics_interpolation()
		members.append(e)


func despawn_all() -> void:
	for e in members:
		if is_instance_valid(e):
			e.queue_free()
	members.clear()
	spawned = false


## 처음 상태로 되돌린다. lazy 무리가 플레이어에게서 멀면 만들지 않고 치워 둔다(가까이 오면 새로 생긴다).
func reset() -> void:
	if lazy and spawn_gate.is_valid() and not bool(spawn_gate.call(self)):
		despawn_all()
		return
	spawn_all()


## 처음 그대로인지(모두 살아 있고 다치지 않았고 싸우지 않는다). 이런 무리는 치웠다가 다시 만들어도 같다.
func is_pristine() -> bool:
	for e in members:
		if not is_instance_valid(e) or not e.is_alive() or e.is_engaged() or e.health_ratio() < 0.999:
			return false
	return true


func notify_engaged() -> void:
	engaged.emit()


## 살아 있는 구성원 중 하나라도 교전 중이면 true
func is_engaged() -> bool:
	for e in members:
		if is_instance_valid(e) and e.is_alive() and e.is_engaged():
			return true
	return false


func alive_count() -> int:
	var n := 0
	for e in members:
		if is_instance_valid(e) and e.is_alive():
			n += 1
	return n


func _ground(point: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(point + Vector3.UP * drop_height, point + Vector3.DOWN * 10.0, CombatLayers.WORLD)
	var hit := space.intersect_ray(q)
	return hit.position if not hit.is_empty() else point
