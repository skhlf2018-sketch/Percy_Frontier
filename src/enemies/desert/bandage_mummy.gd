class_name BandageMummy
extends Enemy
## 붕대 미라: 밤에만 무너진 신전에서 깨어난다. 느리지만 붕대를 길게 뻗어 사람을 끌어당긴 뒤 두 손으로 움켜쥐고,
## 숨을 크게 들이쉬면 독이 섞인 저주 숨결(독 누적)을 내뿜는다. 마른 붕대라 불(화상)에 아주 약하다.


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"bandage_lash":
			return ang <= 15.0
		&"crushing_grab":
			return ang <= 60.0
		&"curse_breath":
			return ang <= 35.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"curse_breath":
			Sfx.play_at(&"predator_growl", global_position + Vector3.UP * 1.6, 0.0, 1.3)
		&"bandage_lash":
			Sfx.play_at(&"rustle", global_position + Vector3.UP * 1.4, 0.0, 1.4)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"bandage_lash":
		# 붕대가 날아가는 모습(맞든 안 맞든 보인다)
		var from := global_position + Vector3.UP * 1.3 - global_basis.z * 0.3
		var to := from + _attack_dir * a.reach
		if target and target.alive and target.global_position.distance_to(global_position) <= a.reach + 0.5:
			to = target.get_chest_position()
		CombatFx.tracer(self, from, to, Color(0.88, 0.82, 0.66), 0.05, 0.3)


func _projectile_origin() -> Vector3:
	return global_position + Vector3.UP * 1.65 - global_basis.z * 0.25


func _projectile_color() -> Color:
	return Color(0.5, 0.85, 0.55)


func _projectile_size() -> float:
	return 1.8
