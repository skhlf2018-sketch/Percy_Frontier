class_name SentryTurret
extends Enemy
## 파수 포탑(4지역 포르스 시티, 일반): 길바닥의 둥근 덮개 속에 숨어 있다가 솟아오르는 기관포 포탑. 움직이지 못한다.
## - 숨어 있을 때는 덮개만 보인다(이름표·체력바 없음, 「길바닥 덮개」). 14m 안으로 오거나 맞으면 솟아오른다(1초).
## - 세 발 끊어 쏘기: 붉은 조준선으로 겨누다 조준을 멈추고 세 발을 잇달아 쏜다(같은 선, 비키면 모두 피한다).
## - 소형 미사일: 멀리 있으면 포물선으로 미사일을 쏜다(화상 누적).
## - 포대는 천천히 돈다(초당 70도): 옆·뒤로 돌아가면 쫓아 돌지 못한다. 앞의 포신 덮개는 장갑, 등의 냉각 핀이 약점(배율 2.2).
## - 상대가 사라지고 한참(6초) 지나면 다시 덮개 속으로 내려간다.

const WAKE_RANGE := 14.0
const RISE_TIME := 1.0
const HIDE_DEPTH := 1.25
const BURST := 3
const BURST_GAP := 0.13
const REHIDE_TIME := 6.0

var hidden: bool = true

## 0 숨음 … 1 솟아오름
var _rise: float = 0.0
var _burst_left: int = 0
var _burst_timer: float = 0.0
var _burst_attack: EnemyAttackData = null
var _idle_time: float = 0.0


func display_label() -> String:
	return "길바닥 덮개" if hidden else super.display_label()


func shows_overhead_health() -> bool:
	return not hidden


func shows_name_tag() -> bool:
	return not hidden


func is_raised() -> bool:
	return _rise >= 1.0


## 솟아오른다(덮개가 열리고 포대가 올라온다).
func wake(p: Player) -> void:
	if state == State.DEAD:
		return
	if hidden:
		hidden = false
		_spawn_grace = RISE_TIME + 0.2
		Sfx.play_at(&"anvil_strike", global_position + Vector3.UP * 0.5, 0.0, 0.7)
		Sfx.play_at(&"overheat", global_position + Vector3.UP * 0.5, -2.0, 0.6)
	if p and target == null:
		alert(p)


func alert(p: Player) -> void:
	if hidden:
		hidden = false
		_spawn_grace = RISE_TIME + 0.2
	super.alert(p)


func _perceive() -> void:
	if hidden:
		var p := _find_player()
		if p and p.alive and flat_distance_to(p.global_position) <= WAKE_RANGE:
			wake(p)
		return
	super._perceive()


func _check_observed(p: Player) -> void:
	if hidden:
		return
	super._check_observed(p)


func hear_noise(position: Vector3, radius: float, source: Node, kind: int) -> void:
	if hidden:
		return
	super.hear_noise(position, radius, source, kind)


func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if hidden and info.is_from_player() and info.attacker is Player:
		wake(info.attacker as Player)
	return super.receive_hit(info, hurtbox)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	_rise = move_toward(_rise, 0.0 if hidden else 1.0, delta / RISE_TIME)
	if _burst_left > 0:
		_burst_timer -= delta
		if _burst_timer <= 0.0 and _burst_attack:
			_burst_left -= 1
			_burst_timer = BURST_GAP
			super._fire_shot(_burst_attack)


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	_stop(delta)
	if _rise < 1.0:
		return
	_face_toward(target.global_position, delta)
	_try_start_attack()


func _process_return(delta: float) -> void:
	_stop(delta)
	hp = minf(data.max_hp, hp + data.max_hp * RETURN_HEAL_PER_SEC * delta)
	if hp >= data.max_hp:
		status.clear_all()
		awareness = 0.0
		_set_state(State.IDLE)


func _process_investigate(delta: float) -> void:
	_stop(delta)
	_face_toward(_investigate_point, delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_set_state(State.IDLE)


func _process_idle(delta: float) -> void:
	_stop(delta)
	if not hidden:
		_idle_time += delta
		if _idle_time >= REHIDE_TIME:
			_idle_time = 0.0
			hidden = true
	else:
		_idle_time = 0.0


func _set_state(new_state: int) -> void:
	if new_state != State.IDLE:
		_idle_time = 0.0
	super._set_state(new_state)


func muzzle_position() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"barrel") - global_basis.z * 0.66
	return super.muzzle_position()


func _projectile_origin() -> Vector3:
	return muzzle_position() + Vector3.UP * 0.25


func _projectile_color() -> Color:
	return Color(1.0, 0.5, 0.2)


func _projectile_size() -> float:
	return 0.6


func _projectile_blast_sound() -> StringName:
	return &"explosion"


func _shot_sound() -> StringName:
	return &"shot_rifle"


## 세 발 끊어 쏘기: 첫 발을 쏘고 나머지 두 발을 같은 조준선으로 잇달아 쏜다.
func _fire_shot(a: EnemyAttackData) -> void:
	super._fire_shot(a)
	if a.id == &"burst_fire":
		_burst_attack = a
		_burst_left = BURST - 1
		_burst_timer = BURST_GAP


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	# 덮개 속에서 기둥과 포대가 솟아오른다(덮개 테는 땅에 남는다).
	_rig.move(&"column", Vector3(0, -HIDE_DEPTH * (1.0 - ease(_rise, 0.6)), 0))
	# 총열이 쏠 때 뒤로 튄다.
	var kick := 0.06 if _burst_left > 0 and fmod(_burst_timer, BURST_GAP) > BURST_GAP * 0.5 else 0.0
	_rig.move(&"barrel", Vector3(0, 0, kick))
	_rig.rot(&"turret", Vector3(-_anim.look_pitch * 0.4, 0, 0))
