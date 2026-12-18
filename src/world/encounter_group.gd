class_name EncounterGroup
extends Node3D
## 야외 무리. 시작할 때 적을 배치하고 규칙에 따라 다시 배치한다(기획서 §19.1, §19.3).
## - 거점에서 휴식하면 모든 야외 무리가 다시 나타난다.
## - 플레이어가 쓰러지면 교전 중이던 무리만 처음 상태로 돌아간다.
## - 다 쓰러진 무리는 RESPAWN_SECONDS(무리에서 가장 높은 위협 등급)가 지난 뒤, 플레이어 눈에 띄지 않을 때만 다시 생긴다
##   (사장님 결정: 리스폰은 느리게). 이 시간은 여기 한 곳에서 정하고, 야외 무리·새 종 무리·피라미드 미로·보물상자 방이
##   모두 이 무리의 함수(update_wiped, respawn_due, seen_by)로 묻는다.
## - 다 쓰러진 기록은 GameState에 남아(지역 경로 이름으로) 지역을 떠났다 오거나 저장을 불러와도 이어진다.

signal engaged

## 다 쓰러진 무리가 다시 생기기까지의 시간(초): 일반 약 10분, 강화·정예 약 15분, 희귀 약 30분.
const RESPAWN_SECONDS := {
	EnemyData.ThreatTier.NORMAL: 600.0,
	EnemyData.ThreatTier.ENHANCED: 900.0,
	EnemyData.ThreatTier.ELITE: 900.0,
	EnemyData.ThreatTier.RARE: 1800.0,
	EnemyData.ThreatTier.BOSS: 1800.0,
}
## 이 거리(m)보다 멀고 바라보는 쪽(반각 VIEW_HALF_ANGLE)에 가리는 것 없이 보이면 "보인다"로 친다.
## 생물 모델이 그려지는 거리(CreatureRig.VISIBILITY_END)에 여유를 더했다.
const VIEW_DISTANCE := 240.0
const VIEW_HALF_ANGLE := 70.0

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
## 다 쓰러진 시각(GameState.play_time). 0 이상이면 다시 생기기를 기다리는 중이다.
var wiped_at: float = -1.0
## 다 쓰러진 기록의 이름("지역:지역 안 경로"). 지역(RegionWorld) 밖의 무리(훈련장)는 비어 있고 기록하지 않는다.
var memory_key: String = ""


func _ready() -> void:
	memory_key = _memory_key()
	var at := GameState.wiped_time(memory_key)
	if at >= 0.0:
		# 지역을 떠나기 전에(또는 저장하기 전에) 다 쓰러뜨린 무리: 비어 있는 채로 시간을 이어 간다.
		restore_wiped(at)
	elif not lazy:
		spawn_all.call_deferred()


func _memory_key() -> String:
	var n := get_parent()
	while n != null and not (n is RegionWorld):
		n = n.get_parent()
	if n == null:
		return ""
	return "%s:%s" % [String((n as RegionWorld).region_id()), String(n.get_path_to(self))]


# --- 다시 생기기 ---

## 이 무리가 다시 생기기까지의 시간(초): 구성 가운데 가장 높은 위협 등급(밤·낮 구성 모두 센다)
func respawn_seconds() -> float:
	var worst: int = EnemyData.ThreatTier.NORMAL
	var ids: Array[StringName] = []
	for m: Array in mix:
		ids.append(StringName(m[0]))
	if species != &"":
		ids.append(species)
	for id in ids:
		var d := GameDB.enemy(id)
		if d and int(d.threat_tier) > worst:
			worst = int(d.threat_tier)
	return float(RESPAWN_SECONDS.get(worst, RESPAWN_SECONDS[EnemyData.ThreatTier.NORMAL]))


## 다 쓰러져 다시 생기기를 기다리는 중인지
func is_wiped() -> bool:
	return wiped_at >= 0.0


## 살핀다(무리를 맡은 쪽이 주기적으로 부른다): 막 다 쓰러졌으면 그 시각을 적고 기억해 두며,
## 살아 있는 구성원이 생겼으면 기록을 지운다.
func update_wiped(now: float) -> void:
	if not spawned:
		return
	if alive_count() > 0:
		if wiped_at >= 0.0:
			_forget_wiped()
		return
	if wiped_at < 0.0 and not members.is_empty():
		wiped_at = now
		GameState.remember_wiped(memory_key, now)


## 다시 생길 시간이 됐는지(시간만 본다. 눈에 띄는지는 seen_by)
func respawn_due(now: float) -> bool:
	return wiped_at >= 0.0 and now - wiped_at >= respawn_seconds()


## 다 쓰러진 채로 되돌린다(구성원 없이, 다 쓰러진 시각 at부터 시간을 센다).
func restore_wiped(at: float) -> void:
	for e in members:
		if is_instance_valid(e):
			e.queue_free()
	members.clear()
	spawned = true
	wiped_at = at


func _forget_wiped() -> void:
	wiped_at = -1.0
	GameState.forget_wiped(memory_key)


## 플레이어(viewer)가 이 무리 자리를 보고 있는지: near(m) 안이면 늘 보인다고 보고, 그보다 멀면
## VIEW_DISTANCE 안에서 바라보는 쪽이고 벽·지형에 가리지 않을 때. 다시 생기는 것을 눈앞에서 보이지 않게 쓴다.
func seen_by(viewer: Node3D, near: float) -> bool:
	if viewer == null or not is_instance_valid(viewer) or not is_inside_tree():
		return false
	var spot := global_position + Vector3.UP * 1.0
	var flat := Vector2(spot.x - viewer.global_position.x, spot.z - viewer.global_position.z).length()
	if flat < near:
		return true
	if flat > VIEW_DISTANCE:
		return false
	var eye := viewer.global_position + Vector3.UP * 1.6
	var look := -viewer.global_basis.z
	if viewer is Player:
		eye = (viewer as Player).get_eye_position()
		look = -(viewer as Player).look_basis().z
	var to := spot - eye
	if to.length_squared() < 0.0001:
		return true
	if look.normalized().dot(to.normalized()) < cos(deg_to_rad(VIEW_HALF_ANGLE)):
		return false
	return CombatQuery.has_line_of_sight(get_world_3d(), eye, spot)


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
	# 지역이 만들어진 프레임에 바로 떠나면 예약된 호출이 트리 밖에서 돈다(에러가 쏟아진다, 주임이 찾음).
	if not is_inside_tree():
		return
	despawn_all()
	if wiped_at >= 0.0:
		_forget_wiped()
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


## 싸우는 도중 생긴 몬스터(복제된 고블린의 복제본 같은 것)를 이 무리에 넣는다. 무리를 처음으로 되돌리거나(reset·spawn_all)
## 치우면(despawn_all) 함께 사라지고, 다 쓰러졌는지 셀 때도 함께 센다.
func adopt(e: Enemy) -> void:
	if e == null or members.has(e):
		return
	e.encounter = self
	members.append(e)


func despawn_all() -> void:
	for e in members:
		if is_instance_valid(e):
			e.queue_free()
	members.clear()
	spawned = false


## 처음 상태로 되돌린다(휴식·사망·다시 생길 때). 다 쓰러진 기록도 지운다.
## lazy 무리가 플레이어에게서 멀면 만들지 않고 치워 둔다(가까이 오면 새로 생긴다).
func reset() -> void:
	if wiped_at >= 0.0:
		_forget_wiped()
	if lazy and spawn_gate.is_valid() and not bool(spawn_gate.call(self)):
		despawn_all()
		return
	spawn_all()


## 처음 그대로인지(모두 살아 있고 다치지 않았고 싸우지 않는다). 이런 무리는 치웠다가 다시 만들어도 같다.
## 다 쓰러져 다시 생기기를 기다리는 무리는 처음 그대로가 아니다(치웠다 다시 만들면 곧바로 살아나 버린다).
func is_pristine() -> bool:
	if wiped_at >= 0.0:
		return false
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
