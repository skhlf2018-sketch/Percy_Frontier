class_name SnapVine
extends Enemy
## 덩굴 아귀꽃(1지역 그늘 숲 바닥): 커다란 꽃처럼 보이는 육식 식물. 움직이지 못한다.
## - 꽃인 척하는 동안: 꽃머리를 숙이고 입을 닫고 있으며, 도감에 관찰로 오르지 않는다.
##   5m 안으로 오거나 맞으면 고개를 든다.
## - 꽃머리 물기: 덩굴 줄기를 채찍처럼 뻗어 4.6m 밖까지 문다(막을 수 있다, 독 누적).
## - 씨앗 뱉기: 멀어지면 씨앗을 뱉는다.
## - 땅에 반쯤 묻힌 자줏빛 알뿌리가 약점이다(배율 2.2). 불에 잘 탄다.

const WAKE_TIME := 0.6
const RESETTLE_TIME := 4.0
const VINE_COLOR := Color(0.3, 0.45, 0.2)

var disguised: bool = true

var _settle: float = 0.0
var _rise: float = 0.0
var _reach: float = 0.0


func wake(p: Player) -> void:
	if not disguised or state == State.DEAD:
		return
	disguised = false
	_settle = 0.0
	_spawn_grace = maxf(_spawn_grace, WAKE_TIME)
	Sfx.play_at(&"rustle", global_position + Vector3.UP, 2.0, 0.8)
	if p:
		alert(p)


func display_label() -> String:
	return "꽃" if disguised else super.display_label()


func shows_overhead_health() -> bool:
	return not disguised


func _perceive() -> void:
	if disguised:
		var p := _find_player()
		if p and p.alive and p.global_position.distance_to(global_position) <= data.proximity_sense * (0.75 if p.crouching else 1.0):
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


## 뿌리를 내린 식물: 제자리에서 몸만 돌린다.
func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	_stop(delta)
	_face_toward(target.global_position, delta)
	_try_start_attack()


func _process_return(delta: float) -> void:
	_stop(delta)
	hp = minf(data.max_hp, hp + data.max_hp * RETURN_HEAL_PER_SEC * delta)
	if hp >= data.max_hp:
		status.clear_all()
		awareness = 0.0
		_set_state(State.IDLE)


func _process_investigate(delta: float) -> void:
	_stop(delta)
	_set_state(State.RETURN)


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
	var ang := facing_angle_to(target.global_position)
	return ang <= (30.0 if a.id == &"vine_bite" else 40.0)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"vine_bite" and _rig:
		var from := _rig.bone_global_position(&"stem3")
		var to := global_position + Vector3.UP * 1.2 - global_basis.z * a.reach
		if target and target.alive and flat_distance_to(target.global_position) <= a.reach + 0.5:
			to = target.get_chest_position()
		CombatFx.tracer(self, from, to, VINE_COLOR, 0.07, 0.3)
		Sfx.play_at(&"spear_whoosh", from, 0.0, 0.8)


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"head") + Vector3.UP * 0.1 - global_basis.z * 0.3
	return super._projectile_origin()


func _projectile_color() -> Color:
	return Color(0.55, 0.7, 0.25)


func _projectile_size() -> float:
	return 0.7


## 꽃인 척: 고개를 숙이고 입을 닫는다. 깨어나면 고개를 들고 입을 벌리며, 물 때 꽃머리를 앞으로 내지른다.
func _animate(delta: float) -> void:
	if _rig == null:
		return
	_rise = move_toward(_rise, 0.0 if disguised else 1.0, delta * 2.0)
	var biting := state == State.ATTACK and _attack != null and _attack.id == &"vine_bite"
	var wind := biting and _attack_phase == AttackPhase.WINDUP
	var strike := biting and _attack_phase != AttackPhase.WINDUP
	_reach = move_toward(_reach, 1.0 if strike else 0.0, delta * (12.0 if strike else 3.0))
	var sway := sin(_clock * 1.2) * 0.05
	var droop := (1.0 - _rise) * 0.7
	var back := 0.4 if wind else 0.0
	_rig.rot(&"stem1", Vector3(-droop * 0.3 + back * 0.4 - _reach * 0.2, sway, 0))
	_rig.rot(&"stem2", Vector3(-droop * 0.5 + back * 0.5 + _reach * 0.6, sway, 0))
	_rig.rot(&"stem3", Vector3(-droop * 0.6 + _reach * 0.5, sway, 0))
	var reach_len := (data.attacks[0].reach - 1.2) if not data.attacks.is_empty() else 3.0
	_rig.move(&"head", Vector3(0, 0, -_reach * reach_len))
	var jaw := 0.0
	if not disguised:
		jaw = 0.25 + 0.1 * sin(_clock * 3.0)
		if wind:
			jaw = 0.9
		elif strike:
			jaw = 0.05
	_rig.rot(&"jaw", Vector3(jaw, 0, 0))
	_rig.rot(&"head", Vector3(droop * 0.8, 0, 0))
	_rig.scale_bone(&"body", Vector3.ONE * (1.0 + sin(_clock * 1.5) * 0.02 * _rise))
