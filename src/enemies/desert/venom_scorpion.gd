class_name VenomScorpion
extends Enemy
## 독전갈: 집게로 찝고, 등 위로 말아 올린 꼬리의 독침으로 찔러 독을 올린다(독: 걸려 있는 동안 꾸준히 피해, 시간이 지나면 풀린다).
## 거리가 벌어지면 독을 뱉어 웅덩이를 만든다. 꼬리 끝 독주머니가 약점이고 등딱지는 단단하다(장갑).
## 독침은 막을 수 없다(빨간 ▲ 전조): 꼬리를 뒤로 당기는 순간 옆으로 비켜라.


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"tail_sting":
			return ang <= 50.0
		&"pincer":
			return ang <= 60.0
		&"venom_spit":
			return ang <= 40.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"tail_sting":
			Sfx.play_at(&"spit_charge", global_position + Vector3.UP * 1.4, -2.0, 1.6)
		&"venom_spit":
			Sfx.play_at(&"spit_charge", global_position + Vector3.UP * 0.8, 0.0, 1.2)


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"tail5") + Vector3.UP * 0.1
	return super._projectile_origin()


func _projectile_color() -> Color:
	return Color(0.45, 0.95, 0.25)


func _projectile_blast_sound() -> StringName:
	return &"mud_spit"


## 꼬리: 쉴 때 천천히 흔들리고, 독침 전조에 뒤로 당겼다가 판정 때 앞으로 내리꽂는다.
func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	var wind := 0.0
	var strike := 0.0
	if state == State.ATTACK and _attack and _attack.id == &"tail_sting":
		if _attack_phase == AttackPhase.WINDUP:
			wind = 1.0
		else:
			strike = 1.0
	var sway := sin(_clock * 1.4) * 0.06
	_rig.rot(&"tail1", Vector3(-0.25 * wind + 0.35 * strike, sway, 0))
	_rig.rot(&"tail2", Vector3(-0.2 * wind + 0.4 * strike, sway * 0.8, 0))
	_rig.rot(&"tail3", Vector3(-0.15 * wind + 0.45 * strike, 0, 0))
	_rig.rot(&"tail4", Vector3(0.3 * strike, 0, 0))
