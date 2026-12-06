class_name DartFrog
extends Enemy
## 방울독 개구리(3지역 베르데온 밀림, 낮에만 물가): 파란 몸에 검은 점의 커다란 독개구리.
## - 독 점액 뱉기: 목의 울음주머니를 방울처럼 부풀렸다가(전조) 독 점액을 뱉는다. 부푼 울음주머니가 약점이다(배율 2.4).
## - 독혀 채찍: 긴 혀로 휘감아 끌어당긴다(막을 수 없다, 독 누적).
## - 공격한 뒤에는 폴짝 뛰어 물러난다(물러나는 동안은 공격하지 않는다).
## - 독은 듣지 않고(독 저항), 냉기에 약하다.

const HOP_BACK := 1.1
const TONGUE_COLOR := Color(0.95, 0.35, 0.4)

var _hop_left: float = 0.0
var _throat: Hurtbox = null
var _puff: float = 0.0


func _on_ready() -> void:
	for hb in find_children("ThroatHurtbox", "Hurtbox", true, false):
		_throat = hb


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	var puffing := state == State.ATTACK and _attack != null and _attack.id == &"poison_spit" and _attack_phase == AttackPhase.WINDUP
	if _throat and _throat.is_enabled() != puffing:
		_throat.set_enabled(puffing)
	_puff = move_toward(_puff, 1.0 if puffing else 0.0, delta * 3.0)


## 울음주머니가 부풀어 약점이 드러났는지
func throat_exposed() -> bool:
	return _throat != null and _throat.is_enabled()


func _end_attack(completed: bool) -> void:
	var was := _attack
	super._end_attack(completed)
	if completed and was != null and target != null:
		_hop_left = HOP_BACK


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if _hop_left > 0.0:
		_hop_left -= delta
		var away := global_position - target.global_position
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = global_basis.z
		_move_toward(global_position + away.normalized() * 4.0, data.run_speed, delta)
		return
	if _try_start_attack():
		return
	# 혀가 닿는 거리 밖, 침을 뱉기 좋은 거리를 지킨다.
	var dist := flat_distance_to(target.global_position)
	if dist > 9.0:
		_move_toward(target.global_position, data.run_speed, delta)
	elif dist < 3.0:
		var away := global_position - target.global_position
		away.y = 0.0
		_move_toward(global_position + away.normalized() * 3.0, data.walk_speed * 1.5, delta)
	else:
		_stop(delta)
	_face_toward(target.global_position, delta)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or _hop_left > 0.0:
		return false
	return facing_angle_to(target.global_position) <= (20.0 if a.id == &"toxic_lick" else 40.0)


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"poison_spit":
		Sfx.play_at(&"spit_charge", global_position + Vector3.UP * 0.5, 0.0, 1.6)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"toxic_lick" and _rig:
		var from := _rig.bone_global_position(&"jaw")
		var to := from - global_basis.z * a.reach
		if target and target.alive and flat_distance_to(target.global_position) <= a.reach + 0.5:
			to = target.get_chest_position()
		CombatFx.tracer(self, from, to, TONGUE_COLOR, 0.04, 0.25)
		Sfx.play_at(&"spear_whoosh", from, -2.0, 1.4)


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"jaw") + Vector3.UP * 0.15
	return super._projectile_origin()


func _projectile_color() -> Color:
	return Color(0.35, 0.95, 0.3)


func _projectile_size() -> float:
	return 0.8


func _projectile_blast_sound() -> StringName:
	return &"mud_spit"


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig:
		_rig.scale_bone(&"throat", Vector3.ONE * (1.0 + _puff * 0.9 + sin(_clock * 4.0) * 0.04))
