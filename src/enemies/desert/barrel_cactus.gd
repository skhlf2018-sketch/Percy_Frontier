class_name BarrelCactus
extends CactusMimic
## 통선인장: 둥글고 땅딸막한 선인장. 깨어나면 데굴데굴 굴러와 들이받고(바위·기둥에 부딪히면 뒤집혀 기절),
## 곁에 붙으면 온몸의 가시를 한꺼번에 세운다. 꼭대기 꽃이 약점.

const RADIUS := 0.6

var _roll: float = 0.0


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	if a.id == &"roll_charge":
		return facing_angle_to(target.global_position) <= 25.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"roll_charge":
		Sfx.play_at(&"rustle", global_position + Vector3.UP * 0.6, 2.0, 0.5)
	elif a.id == &"spine_burst":
		Sfx.play_at(&"spit_charge", global_position + Vector3.UP * 0.6, 0.0, 1.2)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"spine_burst":
		CombatFx.ring(self, global_position + Vector3.UP * 0.2, a.reach, Color(0.9, 0.85, 0.5), 0.35)
		Sfx.play_at(&"spear_whoosh", global_position + Vector3.UP * 0.6, 2.0, 0.8)


func _pose(delta: float) -> void:
	var r := _rig
	if r == null:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	_roll += speed * delta / RADIUS
	var stun := 1.0 if state == State.STUNNED else 0.0
	var burst := _attack_weight(&"spine_burst", AttackPhase.WINDUP)
	var charge_wind := _attack_weight(&"roll_charge", AttackPhase.WINDUP)
	r.move(&"root", Vector3(0, lerpf(-0.15, 0.0, rise), 0))
	# 구를 때는 몸 전체가 앞으로 돈다(가운데 뼈를 축으로). 기절하면 옆으로 넘어져 있다.
	var shake := sin(_clock * 40.0) * 0.06 * charge_wind
	r.rot(&"body", Vector3(-_roll * rise, shake, lerpf(0.0, 1.3, stun)))
	r.scale_bone(&"body", Vector3.ONE * (1.0 + 0.14 * burst + 0.03 * sin(_clock * 2.0) * rise))
