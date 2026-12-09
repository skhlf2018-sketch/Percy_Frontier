class_name SportsCar
extends Enemy
## 「스포츠카」(사장님 결정): 「고추장고추장 초~고추장」이 처음 쓰러졌다 유령의 마법으로 되살아날 때 둥지에 3대가 달려 들어온다.
## 옛날 세상에 뜬금없이 나오는 것이 사장님 의도다. 코드로 만든 오리지널 모양(SikModels.sports_car), 실제 상표·차 이름은 없다.
##  - 체력 5,000, 공격은 한 번에 30(들이받기·앞범퍼 받기 둘 다, 막을 수 없다).
##  - 바퀴가 굴러가며 상대를 쫓다 앞을 겨누면 곧게 들이받는다. 약점은 뒤의 뜨거운 배기구.
##  - 둥지(room_rect) 밖으로 나가지 않는다. 싸움을 처음으로 되돌리거나 초~고추장이 쓰러지면 ChoArena가 없앤다.

var room_rect := Rect2()

var _wheel_spin: float = 0.0
var _rev: float = 0.0


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	if a.kind == EnemyAttackData.Kind.CHARGE:
		return ang <= 18.0
	return ang <= 40.0


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if _try_start_attack():
		return
	var goal := target.global_position
	if room_rect.size != Vector2.ZERO:
		var r := room_rect.grow(-1.5)
		goal = Vector3(clampf(goal.x, r.position.x, r.end.x), goal.y, clampf(goal.z, r.position.y, r.end.y))
	_move_toward(goal, data.run_speed, delta)
	_face_toward(target.global_position, delta)


func _on_attack_windup(a: EnemyAttackData) -> void:
	# 들이받기 전에 엔진을 부릉부릉 올린다(차체가 떨린다).
	_rev = 1.0
	Sfx.play_at(&"overheat", global_position + Vector3.UP * 0.8, 2.0 if a.kind == EnemyAttackData.Kind.CHARGE else -2.0, 1.7)


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	var v := Vector2(velocity.x, velocity.z).length()
	_wheel_spin += v * delta / 0.36
	for k in 4:
		_rig.rot(StringName("wheel%d" % k), Vector3(-_wheel_spin, 0, 0))
	var revving := state == State.ATTACK and _attack_phase == AttackPhase.WINDUP
	_rev = move_toward(_rev, 1.0 if revving else 0.0, delta * 3.0)
	var shake := sin(_clock * 55.0) * 0.015 * _rev
	_rig.move(&"chassis", Vector3(shake, absf(shake), 0))
