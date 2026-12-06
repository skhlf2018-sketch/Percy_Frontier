class_name ShadowJaguar
extends Enemy
## 밤그늘 표범(3지역 베르데온 밀림, 밤에만, 정예): 희미한 고리 무늬의 검은 표범.
## - 그늘 숨기: 풀숲이 흔들리는 소리와 함께 모습을 감춘다(최대 FADE_TIME 동안 보이지 않고 맞지도 않는다).
##   그동안 플레이어 등 뒤로 빠르게 돌아가, 두 눈이 먼저 번쩍인 뒤(단서) 나타나며 곧바로 덮친다.
## - 그늘 덮치기(막을 수 없다, 출혈)와 앞발 할퀴기. 덮친 뒤에는 잠깐 물러난다(틈).
## - 머리가 약점이다.

const FADE_TIME := 2.4
const REAPPEAR_DIST := 5.5
const RETREAT_TIME := 1.2

var faded: bool = false

var _fade_left: float = 0.0
var _retreat_left: float = 0.0
var _eye_glint: OmniLight3D = null


func _on_body_built(rig_node: CreatureRig) -> void:
	_eye_glint = OmniLight3D.new()
	_eye_glint.light_color = Color(0.75, 1.0, 0.3)
	_eye_glint.light_energy = 0.0
	_eye_glint.omni_range = 2.2
	_eye_glint.shadow_enabled = false
	rig_node.attach_socket(&"head", _eye_glint)


func shows_overhead_health() -> bool:
	return not faded


func display_label() -> String:
	return "" if faded else super.display_label()


## 숨어 있는 동안은 맞지 않는다.
func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if faded:
		return null
	return super.receive_hit(info, hurtbox)


func _set_faded(on: bool) -> void:
	faded = on
	if _visual:
		_visual.visible = not on
	for hb in _hurtboxes:
		hb.set_enabled(not on)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	if faded:
		_fade_left -= delta
		if _eye_glint:
			_eye_glint.light_energy = 3.0 if _fade_left < 0.5 else 0.0
		if _fade_left <= 0.0 or target == null:
			_reappear()
	elif _eye_glint:
		_eye_glint.light_energy = move_toward(_eye_glint.light_energy, 0.4, delta * 4.0)


func _reappear() -> void:
	_set_faded(false)
	_fade_left = 0.0
	Sfx.play_at(&"predator_growl", global_position + Vector3.UP * eye_height, 2.0, 1.1)
	if target and target.alive and state != State.DEAD:
		for a in data.attacks:
			if a.id == &"shadow_pounce":
				_cooldowns.erase(a.id)
				if flat_distance_to(target.global_position) >= a.min_range:
					_attack = null
					_set_state(State.CHASE)
					_start_attack(a)
				break


func _end_attack(completed: bool) -> void:
	var was := _attack
	super._end_attack(completed)
	if completed and was != null and was.id == &"shadow_pounce" and target != null:
		_retreat_left = RETREAT_TIME


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if faded:
		# 숨어서 플레이어 등 뒤로 돌아간다(빠르다).
		var yaw := target.yaw
		var back := Vector3(sin(yaw), 0.0, cos(yaw))
		var goal := target.global_position + back * REAPPEAR_DIST
		_move_toward(goal, data.run_speed * 1.2, delta)
		if global_position.distance_to(goal) < 1.5 and _fade_left > 0.5:
			_fade_left = 0.5
		return
	if _retreat_left > 0.0:
		_retreat_left -= delta
		var away := global_position - target.global_position
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = global_basis.z
		_move_toward(global_position + away.normalized() * 6.0, data.run_speed, delta)
		return
	super._process_chase(delta)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or faded or _retreat_left > 0.0:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"shadow_pounce":
			return ang <= 25.0
		&"rake":
			return ang <= 60.0
		&"fade":
			return flat_distance_to(target.global_position) > 4.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"shadow_pounce":
			Sfx.play_at(&"predator_growl", global_position + Vector3.UP * eye_height, 0.0, 1.2)
		&"fade":
			Sfx.play_at(&"rustle", global_position + Vector3.UP * 0.5, 4.0, 0.7)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"fade":
		_fade_left = FADE_TIME
		_set_faded(true)
		Sfx.play_at(&"predator_vanish", global_position + Vector3.UP * eye_height, 0.0, 1.2)


func _die(info: DamageInfo, zone: int) -> void:
	if faded:
		_set_faded(false)
	super._die(info, zone)


func _anim_action() -> StringName:
	if state == State.ATTACK and _attack and _attack.id == &"shadow_pounce" and _attack_phase == AttackPhase.WINDUP:
		return &"crouch"
	return super._anim_action()
