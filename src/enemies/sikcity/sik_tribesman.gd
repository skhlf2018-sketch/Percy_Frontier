class_name SikTribesman
extends Enemy
## 식시티(6지역)의 부족 사람: 돌창 전사·돌팔매꾼(북 치는 주술사는 DrumShaman이 이어받는다).
## - 돌창 전사: 돌창 찌르기(막을 수 있다), 돌창 돌격(곧게 달려든다, 막을 수 없다). 붉게 칠한 이마가 약점.
## - 돌팔매꾼: 거리를 둔다(KEEP_NEAR보다 가까우면 물러나고 너무 멀면 다가온다). 팔매 돌(막을 수 없다)과 몽둥이(막을 수 있다).
##   허리의 돌주머니가 약점.
## 공격은 상대를 앞쪽에 둘 때만 한다(등 뒤로 돌아가면 돌아설 때까지 틈이 있다).

const KEEP_NEAR := 7.0
const KEEP_FAR := 18.0


## 멀리서 쏘는 종인지(돌팔매꾼)
func is_ranged() -> bool:
	for a in data.attacks:
		if a.kind == EnemyAttackData.Kind.PROJECTILE:
			return true
	return false


func _process_chase(delta: float) -> void:
	if not is_ranged():
		super._process_chase(delta)
		return
	if target == null or not target.alive:
		_lose_target()
		return
	if _try_start_attack():
		return
	var to_me := global_position - target.global_position
	to_me.y = 0.0
	var dist := to_me.length()
	if dist < KEEP_NEAR:
		_move_toward(global_position + to_me.normalized() * 5.0, data.run_speed * 0.8, delta)
		_face_toward(target.global_position, delta * 0.5)
	elif dist > KEEP_FAR or not _sees_target:
		_move_toward(last_known_position, data.run_speed, delta)
	else:
		_stop(delta)
		_face_toward(target.global_position, delta)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.kind:
		EnemyAttackData.Kind.LUNGE, EnemyAttackData.Kind.CHARGE:
			return ang <= 25.0
		EnemyAttackData.Kind.PROJECTILE:
			return ang <= 35.0
		EnemyAttackData.Kind.STRIKE:
			return ang <= 50.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"spear_rush":
			Sfx.play_at(&"charger_roar", global_position + Vector3.UP * 1.5, -6.0, 1.6)
		&"sling_stone":
			Sfx.play_at(&"spear_whoosh", global_position + Vector3.UP * 1.6, -2.0, 0.8)


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"hand_r") + Vector3.UP * 0.4
	return super._projectile_origin()


func _projectile_color() -> Color:
	return Color(0.42, 0.41, 0.4)


func _projectile_size() -> float:
	return 0.7
