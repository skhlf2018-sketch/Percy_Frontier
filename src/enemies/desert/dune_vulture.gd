class_name DuneVulture
extends CaveBat
## 모래 독수리: 동굴 박쥐보다 높이(5~7m) 넓게 맴돌며 머리 위에서 돌을 떨어뜨리고, 틈이 보이면 내리꽂혀 할퀸다.
## 내리꽂힐 때만 가슴 높이까지 내려온다(그때 맞혀라). 돌은 높은 곳에서 떨어지므로 그림자처럼 바로 아래를 피하면 된다.

const WIDE_ORBIT := 9.0


func _on_ready() -> void:
	super._on_ready()
	fly_height = randf_range(5.0, 7.0)


func _fly_target_y() -> float:
	if state == State.ATTACK and _attack and _attack.id == &"stone_drop":
		return _ground_y + fly_height
	return super._fly_target_y()


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if _try_start_attack():
		return
	var to_me := global_position - target.global_position
	to_me.y = 0.0
	var ang := atan2(to_me.x, to_me.z) + _orbit_sign * 0.7
	var goal := target.global_position + Vector3(sin(ang), 0.0, cos(ang)) * WIDE_ORBIT
	_move_toward(goal, data.run_speed * 0.8, delta)
	_face_toward(target.global_position, delta)


func _projectile_origin() -> Vector3:
	return global_position - Vector3.UP * 0.3


func _projectile_color() -> Color:
	return Color(0.55, 0.45, 0.36)


func _projectile_blast_sound() -> StringName:
	return &"wall_crash"


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"dive_rake":
		Sfx.play_at(&"spear_whoosh", global_position, 0.0, 0.6)
