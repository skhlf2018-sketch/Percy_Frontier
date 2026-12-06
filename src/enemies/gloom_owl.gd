class_name GloomOwl
extends CaveBat
## 그늘 올빼미(1지역 그늘 숲, 밤에만): 둥근 얼굴의 큰 올빼미. 날갯소리가 나지 않는다.
## - 높은 가지 높이(4~5m)에서 넓게 맴돈다. 플레이어가 등을 보일 때만(바라보는 방향에서 75도 넘게 벗어나 있을 때)
##   내리꽂혀 할퀸다. 마주 보고 있으면 덮치지 않고 맴돈다.
## - 날카로운 울음: 둘레 12m 안의 상대를 잠깐 굳게 한다(둔화).
## - 큰 눈이 박힌 머리가 약점이다.

const ORBIT := 6.5
const BEHIND_DEG := 75.0
const SCREECH_RANGE := 12.0


func _on_ready() -> void:
	super._on_ready()
	fly_height = randf_range(3.8, 5.0)


## 플레이어가 이 올빼미를 보고 있지 않은지(등 뒤나 옆)
func behind_target() -> bool:
	if target == null:
		return false
	var look := -target.look_basis().z
	look.y = 0.0
	var to_me := global_position - target.global_position
	to_me.y = 0.0
	if look.length_squared() < 0.001 or to_me.length_squared() < 0.001:
		return true
	return rad_to_deg(look.angle_to(to_me)) > BEHIND_DEG


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	match a.id:
		&"silent_dive":
			return behind_target()
		&"screech":
			return flat_distance_to(target.global_position) <= SCREECH_RANGE
	return true


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if _try_start_attack():
		return
	# 플레이어의 등 뒤 쪽으로 돌아 들어간다.
	var to_me := global_position - target.global_position
	to_me.y = 0.0
	var ang := atan2(to_me.x, to_me.z) + _orbit_sign * 0.6
	var goal := target.global_position + Vector3(sin(ang), 0.0, cos(ang)) * ORBIT
	_move_toward(goal, data.run_speed * 0.8, delta)
	_face_toward(target.global_position, delta)


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"screech":
		Sfx.play_at(&"owl_hoot", global_position, 6.0, 1.6)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"screech":
		var p := _find_player()
		if p and p.alive and p.global_position.distance_to(global_position) <= SCREECH_RANGE:
			p.status.apply_snare(1.2, 0.5)
			GameEvents.notify("%s의 날카로운 울음 — 몸이 잠깐 굳는다" % data.display_name, GameEvents.NoticeKind.WARNING)
