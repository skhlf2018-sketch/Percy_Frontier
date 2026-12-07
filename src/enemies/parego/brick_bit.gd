class_name BrickBit
extends Enemy
## 꼬마 블록이(5지역 파레고, 일반): 큰 눈이 달린 하늘색 2×2 블록 꼬마. 넷다섯이 떼로 깡충깡충 뛰어다니며 박치기한다(막을 수 있다).
## - 합체(사장님 아이디어: 여러 마리가 합체하는 몬스터): 싸운 지 MERGE_DELAY(6초)가 지나도 MERGE_COUNT(3) 마리 이상이
##   MERGE_RADIUS(14m) 안에 살아 있으면, 한데 뛰어올라 MERGE_TIME(0.9초) 뒤 「합체 블록 거인」(정예) 하나가 된다.
##   뛰어오르는 동안은 아무것도 맞지 않는다. 거인의 체력은 합체한 꼬마들이 남긴 체력의 평균 비율(50% 아래로는 안 내려간다)이다.
##   합체한 꼬마들은 사라지고(보상 없음) 거인이 그 무리의 구성원이 된다(거인을 쓰러뜨려야 무리가 다 쓰러진 것이다).
##   거인이 던진 꼬마(소환)는 다시 합체하지 않는다.
## - 머리 위 금빛 반짝 돌기가 약점이다(배율 2.2).

signal merged(titan: Enemy)

const MERGE_COUNT := 3
const MERGE_DELAY := 6.0
const MERGE_RADIUS := 14.0
const MERGE_TIME := 0.9
const MERGE_HOP := 2.4
const TITAN_ID := &"brick_titan"
const MIN_TITAN_HP := 0.5

## 합체하러 뛰어오르는 중
var merging: bool = false
## 싸운 시간(합체 시계)
var fight_time: float = 0.0

var _merge_left: float = 0.0
var _merge_from := Vector3.ZERO
var _merge_to := Vector3.ZERO
var _group: Array[BrickBit] = []


func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	if merging:
		return
	super._apply_damage(amount, info, zone)


func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if merging:
		return null
	return super.receive_hit(info, hurtbox)


func _physics_process(delta: float) -> void:
	if merging:
		_process_merge(delta)
		return
	super._physics_process(delta)
	if state == State.DEAD:
		return
	if is_engaged():
		fight_time += delta
		if fight_time >= MERGE_DELAY:
			try_merge()


## 합체할 수 있는 무리(자기 포함): 살아 있고, 합체 중이 아니고, 소환된 꼬마가 아니고, 싸우는 중인 가까운 꼬마 블록이
func merge_candidates() -> Array[BrickBit]:
	var out: Array[BrickBit] = []
	if not is_inside_tree():
		return out
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var bit := e as BrickBit
		if bit == null or not bit.is_alive() or bit.merging or bit.summoned or bit.is_queued_for_deletion():
			continue
		if bit.global_position.distance_to(global_position) > MERGE_RADIUS:
			continue
		if bit != self and not bit.is_engaged():
			continue
		out.append(bit)
	return out


## 합체를 시도한다. 셋 이상 모였으면 이 꼬마가 이끌어 시작한다. 시작했으면 true.
## force: 싸운 시간을 기다리지 않는다(시험용).
func try_merge(force: bool = false) -> bool:
	if merging or summoned or state == State.DEAD:
		return false
	if not force and fight_time < MERGE_DELAY:
		return false
	# 먼저 부른 꼬마가 이끈다(같은 프레임에 둘이 불러도, 먼저 부른 쪽이 무리를 모두 합체 중으로 바꿔 두므로 한 번만 합체한다).
	var group := merge_candidates()
	if group.size() < MERGE_COUNT:
		return false
	var center := Vector3.ZERO
	for bit in group:
		center += bit.global_position
	center /= float(group.size())
	for bit in group:
		bit._begin_merge(center)
	_group = group
	Sfx.play_at(&"skill_launch", center + Vector3.UP, 2.0, 1.3)
	CombatFx.float_text(self, center + Vector3.UP * 2.0, "합체!", Color(1.0, 0.85, 0.3))
	return true


func _begin_merge(center: Vector3) -> void:
	merging = true
	if _attack:
		_end_attack(false)
	_release_token()
	velocity = Vector3.ZERO
	_merge_from = global_position
	_merge_to = center
	_merge_left = MERGE_TIME
	for hb in _hurtboxes:
		hb.set_enabled(false)


func _process_merge(delta: float) -> void:
	_merge_left -= delta
	var t := clampf(1.0 - _merge_left / MERGE_TIME, 0.0, 1.0)
	global_position = _merge_from.lerp(_merge_to, t) + Vector3.UP * MERGE_HOP * 4.0 * t * (1.0 - t)
	if _visual:
		_visual.rotation.y = t * TAU
	if _merge_left <= 0.0 and not _group.is_empty():
		finish_merge()


## 모인 꼬마들을 「합체 블록 거인」 하나로 바꾼다. 만든 거인을 돌려준다(이끄는 꼬마만 부른다).
func finish_merge() -> Enemy:
	var group := _group.duplicate()
	_group.clear()
	var alive: Array[BrickBit] = []
	var ratio := 0.0
	for bit: BrickBit in group:
		if is_instance_valid(bit) and bit.state != State.DEAD:
			alive.append(bit)
			ratio += bit.health_ratio()
	if alive.is_empty():
		return null
	ratio /= float(alive.size())
	var parent := get_parent() as Node3D
	var titan := EnemyBody.create(TITAN_ID)
	if titan == null or parent == null:
		return null
	var at := _merge_to
	if is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 8.0, CombatLayers.WORLD)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			at = hit.position
	titan.position = parent.to_local(at + Vector3.UP * 0.1)
	titan.rotation.y = rotation.y
	titan.encounter = encounter
	parent.add_child(titan)
	titan.reset_physics_interpolation()
	titan.hp = titan.data.max_hp * clampf(ratio, MIN_TITAN_HP, 1.0)
	if encounter and "members" in encounter:
		(encounter.members as Array).append(titan)
	var who := target
	for bit in alive:
		if bit.target:
			who = bit.target
		bit.merging = false
		bit.queue_free()
	CombatFx.explosion(titan, at + Vector3.UP * 1.6, 3.0, Color(0.6, 0.85, 1.0, 0.5))
	BrickDebris.burst(titan, at + Vector3.UP * 2.0, at.y, [ParegoKit.AZURE, ParegoKit.YELLOW, ParegoKit.RED], 10, 2.6, 0.4)
	Sfx.play_at(&"charger_roar", at + Vector3.UP * 2.0, 2.0, 1.2)
	GameEvents.notify("꼬마 블록이들이 합체했다! — %s" % titan.data.display_name, GameEvents.NoticeKind.WARNING)
	if who and is_instance_valid(who):
		titan.alert(who)
	merged.emit(titan)
	return titan


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or a.id == &"merge":
		return false
	return facing_angle_to(target.global_position) <= 40.0


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"hop_bump":
		Sfx.play_at(&"spear_whoosh", global_position + Vector3.UP * 0.5, -6.0, 1.6)


func _die(info: DamageInfo, zone: int) -> void:
	super._die(info, zone)
	BrickDebris.burst(self, global_position + Vector3.UP * 0.5, global_position.y, [ParegoKit.AZURE, ParegoKit.YELLOW], 6, 1.0, 0.8)
