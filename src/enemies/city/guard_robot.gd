class_name GuardRobot
extends Enemy
## 경비 로봇(4지역 포르스 시티, 강화): 머리에 경광등을 단 키 큰 경비 로봇.
## - 왼팔의 방패(장갑)가 앞에서 오는 총알을 막는다. 쫓는 동안 방패를 앞으로 든다(동작 「block」).
## - 전기봉 내려치기: 막을 수 있다(감전 누적).
## - 방패 돌진: 막을 수 없다. 벽·차·건물에 부딪히면 한참(2.6초) 멈춰 휘청이며 등의 배터리(약점)를 보인다.
## - 정지 경고: 「정지!」 하고 외쳐 둘레 24m의 로봇을 부른다.
## 등의 배터리 통이 약점이다(배율 2.2) — 옆이나 뒤로 돌아가 노린다.

const CALL_RADIUS := 24.0


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"baton_strike":
			return ang <= 50.0
		&"shield_charge":
			return ang <= 20.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"shield_charge":
			Sfx.play_at(&"charger_roar", global_position + Vector3.UP * 1.5, -2.0, 1.4)
		&"baton_strike":
			Sfx.play_at(&"shock", global_position + Vector3.UP * 1.8, -6.0, 1.2)
		&"halt_warning":
			Sfx.play_at(&"goblin_shout", global_position + Vector3.UP * 2.0, 2.0, 0.7)
			CombatFx.float_text(self, global_position + Vector3.UP * 2.6, "정지!", Color(1.0, 0.35, 0.3))


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"halt_warning":
		call_backup()


## 정지 경고: 둘레의 로봇을 깨워 상대에게 보낸다.
func call_backup() -> int:
	if target == null:
		return 0
	var n := 0
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if e == self or not (e is Enemy) or not (e as Enemy).is_alive():
			continue
		if (e as Enemy).global_position.distance_to(global_position) <= CALL_RADIUS:
			(e as Enemy).alert(target)
			n += 1
	return n


func _crash(stun_time: float) -> void:
	super._crash(stun_time)
	GameEvents.notify("%s이(가) 부딪혀 휘청인다 — 등의 배터리를 노려라" % data.display_name, GameEvents.NoticeKind.INFO)


func _anim_action() -> StringName:
	# 쫓는 동안은 방패를 앞으로 든다.
	if state == State.CHASE and target:
		return &"block"
	return super._anim_action()
