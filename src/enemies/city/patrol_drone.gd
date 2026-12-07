class_name PatrolDrone
extends CaveBat
## 감시 드론(4지역 포르스 시티, 일반): 네 날개로 공중(4~5.5m)에 떠 순찰하는 원반 드론.
## - 레이저 사격: 붉은 조준선으로 겨누다 쏘기 직전 조준을 멈춘다(그 순간 옆으로 비키면 피한다).
## - 경보 사이렌: 사람을 보면 빨강·파랑 불을 번쩍이며 사이렌을 울려 둘레 30m의 로봇을 모두 깨워 부른다.
## - 내리꽂지 않고 거리를 두고 맴돈다. 카메라 렌즈가 약점이다(배율 2.4). 날개(회전 날개)는 박쥐처럼 퍼덕이지 않고 돈다.

const ORBIT := 9.0
const ALARM_RADIUS := 30.0

## 경보를 울린 횟수(테스트용)
var alarms: int = 0

var _spin: float = 0.0


func _on_ready() -> void:
	super._on_ready()
	fly_height = randf_range(4.0, 5.5)


func _fly_target_y() -> float:
	return _ground_y + fly_height


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if _try_start_attack():
		return
	var to_me := global_position - target.global_position
	to_me.y = 0.0
	var ang := atan2(to_me.x, to_me.z) + _orbit_sign * 0.45
	var goal := target.global_position + Vector3(sin(ang), 0.0, cos(ang)) * ORBIT
	_move_toward(goal, data.run_speed * 0.7, delta)
	_face_toward(target.global_position, delta)


func muzzle_position() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"head") + Vector3.DOWN * 0.05 - global_basis.z * 0.12
	return super.muzzle_position()


func _shot_sound() -> StringName:
	return &"shot_energy"


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"alarm":
		Sfx.play_at(&"goblin_whistle", global_position, 4.0, 1.6)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"alarm":
		sound_alarm()


## 경보: 둘레의 로봇(종을 가리지 않는다)을 모두 깨워 상대에게 보낸다.
func sound_alarm() -> int:
	if target == null or state == State.DEAD:
		return 0
	alarms += 1
	CombatFx.ring(self, global_position, ALARM_RADIUS * 0.4, Color(1.0, 0.2, 0.2), 0.6)
	Sfx.play_at(&"goblin_whistle", global_position, 6.0, 2.0)
	var n := 0
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if e == self or not (e is Enemy) or not (e as Enemy).is_alive():
			continue
		if (e as Enemy).global_position.distance_to(global_position) <= ALARM_RADIUS:
			(e as Enemy).alert(target)
			n += 1
	GameEvents.notify("감시 드론이 경보를 울렸다! 둘레의 로봇이 몰려온다", GameEvents.NoticeKind.WARNING)
	return n


func _anim_action() -> StringName:
	# 내리꽂지 않는다: 날개를 접는 자세 없이 늘 떠 있다.
	return &""


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	# 회전 날개: 팔은 퍼덕이지 않고 살짝 기울기만 하고, 날개 끝이 빠르게 돈다.
	_spin += delta * 40.0
	var tilt := clampf(Vector2(velocity.x, velocity.z).length() / 8.0, 0.0, 1.0) * 0.2
	_rig.rot(&"wing_upper_l", Vector3(0, 0, 0.05))
	_rig.rot(&"wing_upper_r", Vector3(0, 0, -0.05))
	_rig.rot(&"wing_lower_l", Vector3(0, _spin, 0))
	_rig.rot(&"wing_lower_r", Vector3(0, -_spin, 0))
	_rig.rot(&"root", Vector3(-tilt, 0, 0))
	# 경보 동안 경광등처럼 번쩍인다(전조·판정 동안 몸을 흔든다).
	if state == State.ATTACK and _attack and _attack.id == &"alarm":
		_rig.rot(&"root", Vector3(sin(_clock * 30.0) * 0.08, 0, cos(_clock * 30.0) * 0.08))
