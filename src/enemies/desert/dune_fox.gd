class_name DuneFox
extends Enemy
## 사막 여우(세디아, 밤에만): 머리만 한 큰 귀의 작은 여우. 귀가 아주 밝아 멀리서도 발소리를 듣는다(청각 2.2배).
## 치고 빠지기: 물고 나면 곧바로 뒤로 물러났다가(1.4초) 다시 파고든다. 물러날 때가 틈이다. 머리가 약점이다.

const RETREAT_TIME := 1.4

var _retreat_left: float = 0.0


func _end_attack(completed: bool) -> void:
	var was := _attack
	super._end_attack(completed)
	if completed and was != null and target != null:
		_retreat_left = RETREAT_TIME


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if _retreat_left > 0.0:
		_retreat_left -= delta
		var away := global_position - target.global_position
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = global_basis.z
		_move_toward(global_position + away.normalized() * 5.0, data.run_speed, delta)
		return
	super._process_chase(delta)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or _retreat_left > 0.0:
		return false
	return facing_angle_to(target.global_position) <= (45.0 if a.id == &"nip" else 25.0)


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"leap_bite":
		Sfx.play_at(&"wolf_growl", global_position + Vector3.UP * 0.4, -6.0, 1.7)
