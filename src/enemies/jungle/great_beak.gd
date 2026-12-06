class_name GreatBeak
extends CaveBat
## 왕부리새(3지역 베르데온 밀림, 낮에만 강가·숲 가장자리): 몸통만 한 귤빛 부리의 검은 새.
## - 나무 꼭대기 높이(5~6.5m)를 맴돌며 부리로 씨앗을 세 알씩 뱉는다(씨앗 연발, 부채꼴).
## - 틈이 보이면 부리를 앞세워 내리꽂는다(막을 수 있다). 내리꽂을 때만 가슴 높이까지 내려온다.
## - 큰 부리는 단단해 총알을 튕겨 낸다(장갑). 머리와 몸통을 노려라.

const ORBIT := 8.0
const SEED_COUNT := 3
const SEED_SPREAD_DEG := 9.0


func _on_ready() -> void:
	super._on_ready()
	fly_height = randf_range(5.0, 6.5)


func _fly_target_y() -> float:
	if state == State.ATTACK and _attack and _attack.id == &"seed_volley":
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
	var ang := atan2(to_me.x, to_me.z) + _orbit_sign * 0.65
	var goal := target.global_position + Vector3(sin(ang), 0.0, cos(ang)) * ORBIT
	_move_toward(goal, data.run_speed * 0.8, delta)
	_face_toward(target.global_position, delta)


func _fire_projectile(a: EnemyAttackData) -> void:
	_fire_projectile_fan(a, SEED_COUNT, SEED_SPREAD_DEG)


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"jaw") - global_basis.z * 0.3
	return super._projectile_origin()


func _projectile_color() -> Color:
	return Color(0.45, 0.3, 0.15)


func _projectile_size() -> float:
	return 0.6


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"seed_volley":
			Sfx.play_at(&"bird_trill", global_position, 2.0, 0.8)
		&"beak_dive":
			Sfx.play_at(&"spear_whoosh", global_position, 0.0, 0.8)
