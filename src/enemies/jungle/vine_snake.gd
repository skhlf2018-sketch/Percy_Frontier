class_name VineSnake
extends Enemy
## 덩굴흉내 뱀(3지역 베르데온 밀림): 덩굴처럼 늘어져 있는 초록 뱀.
## - 덩굴인 척하는 동안: 몸을 늘어뜨린 채 움직이지 않고 이름표·체력바가 없다(「덩굴」). 4.5m 안으로 오거나 맞으면 고개를 쳐든다.
## - 독니 튀어 물기: 멀리서 몸을 튕겨 문다(독). 튀어 문 뒤 몸을 거두는 동안이 틈이다.
## - 휘감아 조이기: 곁에 붙으면 몸으로 휘감아 조인다(막을 수 없다, 잠깐 느려진다).
## - 머리가 약점이다. 불에 잘 탄다. 한동안 아무도 없으면 다시 덩굴인 척한다.

const WAKE_TIME := 0.5
const RESETTLE_TIME := 6.0
const SQUEEZE_SNARE := 1.8

var disguised: bool = true

var _settle: float = 0.0
var _rise: float = 0.0


func wake(p: Player) -> void:
	if not disguised or state == State.DEAD:
		return
	disguised = false
	_settle = 0.0
	_spawn_grace = maxf(_spawn_grace, WAKE_TIME)
	Sfx.play_at(&"rustle", global_position + Vector3.UP * 0.4, 2.0, 1.2)
	if p:
		alert(p)


func display_label() -> String:
	return "덩굴" if disguised else super.display_label()


func shows_overhead_health() -> bool:
	return not disguised


func _perceive() -> void:
	if disguised:
		var p := _find_player()
		if p and p.alive and p.global_position.distance_to(global_position) <= data.proximity_sense * (0.7 if p.crouching else 1.0):
			wake(p)
		return
	super._perceive()


func _check_observed(p: Player) -> void:
	if disguised:
		return
	super._check_observed(p)


func hear_noise(position: Vector3, radius: float, source: Node, kind: int) -> void:
	if disguised:
		return
	super.hear_noise(position, radius, source, kind)


func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if disguised and info.is_from_player() and info.attacker is Player:
		wake(info.attacker as Player)
	return super.receive_hit(info, hurtbox)


## 보스가 불렀을 때처럼 곧바로 싸우게 될 때는 덩굴인 척하지 않는다.
func alert(p: Player) -> void:
	disguised = false
	super.alert(p)


func _process_idle(delta: float) -> void:
	_stop(delta)
	if not disguised:
		_settle += delta
		if _settle >= RESETTLE_TIME:
			disguised = true
			rotation.y = home_yaw


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or disguised:
		return false
	return facing_angle_to(target.global_position) <= (25.0 if a.id == &"strike_bite" else 70.0)


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"strike_bite":
		Sfx.play_at(&"spit_charge", global_position + Vector3.UP * 0.4, -4.0, 1.8)


## 휘감아 조이기가 맞으면 잠깐 느려진다.
func _try_hit_target(a: EnemyAttackData) -> bool:
	var hit := super._try_hit_target(a)
	if hit and a.id == &"coil_squeeze" and target:
		target.status.apply_snare(SQUEEZE_SNARE, 0.45)
		GameEvents.notify("%s이(가) 몸을 휘감아 조인다 — 잠깐 움직임이 느려진다" % data.display_name, GameEvents.NoticeKind.WARNING)
	return hit


func _animate(delta: float) -> void:
	_rise = move_toward(_rise, 0.0 if disguised else 1.0, delta * 2.5)
	if disguised:
		# 덩굴인 척: 물결 없이 늘어져 있다.
		if _rig:
			_rig.rot(&"neck", Vector3(-0.5, 0, 0))
			_rig.rot(&"head", Vector3(-0.4, 0, 0))
		return
	super._animate(delta)
	if _rig:
		_rig.rot(&"neck", Vector3(0.25 * _rise + _anim.look_pitch * 0.3, _anim.look_yaw * 0.5, 0))
