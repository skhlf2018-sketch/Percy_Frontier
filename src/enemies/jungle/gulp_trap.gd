class_name GulpTrap
extends Enemy
## 꿀꺽 파리지옥(3지역 베르데온 밀림, 늪·강가): 진흙에 넓게 펼친 붉은 덫 잎. 움직이지 못한다.
## - 평범한 풀숲처럼 보인다(이름표·체력바가 없다, 「풀숲」). 바로 곁(3m)을 밟거나 맞으면 깨어난다.
## - 덫 덥석: 곁의 상대를 가시 돋친 덫으로 덥석 문다(막을 수 없다). 물리면 잠깐 붙잡혀 거의 움직이지 못한다.
## - 덫을 닫은 뒤 천천히 다시 벌리는 동안 붉은 속살이 드러난다(약점, 배율 2.6).
## - 소화액 뿌리기: 멀리 있는 상대에게 소화액을 뿌린다(독).
## - 1지역 덩굴 아귀꽃과 달리 줄기를 뻗지 않고, 밟는 자리를 덮친다. 불에 아주 약하다.

const GRAB_TIME := 1.6
const RESETTLE_TIME := 6.0

var disguised: bool = true

var _settle: float = 0.0
var _maw: Hurtbox = null
var _open: float = 0.3


func _on_ready() -> void:
	for hb in find_children("MawHurtbox", "Hurtbox", true, false):
		_maw = hb


func wake(p: Player) -> void:
	if not disguised or state == State.DEAD:
		return
	disguised = false
	_settle = 0.0
	Sfx.play_at(&"rustle", global_position + Vector3.UP, 2.0, 0.6)
	if p:
		alert(p)


func display_label() -> String:
	return "풀숲" if disguised else super.display_label()


func shows_overhead_health() -> bool:
	return not disguised


func alert(p: Player) -> void:
	disguised = false
	super.alert(p)


func _perceive() -> void:
	if disguised:
		var p := _find_player()
		if p and p.alive and p.global_position.distance_to(global_position) <= data.proximity_sense:
			wake(p)
			# 밟자마자 덮친다(생성 직후의 유예 없이).
			_spawn_grace = 0.0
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


## 속살이 드러났는지(덫을 닫은 뒤 다시 벌리는 동안)
func maw_exposed() -> bool:
	return _maw != null and _maw.is_enabled()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	var exposed := state == State.ATTACK and _attack != null and _attack.id == &"trap_snap" and _attack_phase == AttackPhase.RECOVERY
	if _maw and _maw.is_enabled() != exposed:
		_maw.set_enabled(exposed)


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


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or disguised:
		return false
	return a.id == &"trap_snap" or facing_angle_to(target.global_position) <= 50.0


## 덫에 물리면 잠깐 붙잡힌다.
func _try_hit_target(a: EnemyAttackData) -> bool:
	var hit := super._try_hit_target(a)
	if hit and a.id == &"trap_snap" and target:
		target.status.apply_snare(GRAB_TIME, 0.15)
		Sfx.play_at(&"wall_crash", global_position + Vector3.UP * 0.6, 0.0, 1.5)
		GameEvents.notify("%s에 물렸다 — 잠깐 붙잡힌다" % data.display_name, GameEvents.NoticeKind.WARNING)
	return hit


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"acid_spray":
		Sfx.play_at(&"spit_charge", global_position + Vector3.UP * 0.8, 0.0, 0.8)


func _projectile_origin() -> Vector3:
	return global_position + Vector3.UP * 1.1


func _projectile_color() -> Color:
	return Color(0.75, 0.85, 0.25)


func _projectile_size() -> float:
	return 1.3


func _projectile_blast_sound() -> StringName:
	return &"mud_spit"


## 덫: 평소 살짝 벌어져 있다가, 전조에 활짝 벌리고, 판정 때 닫히며, 회복 동안 천천히 다시 벌어진다.
func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	var want := 0.35 if disguised else 0.55
	if state == State.ATTACK and _attack and _attack.id == &"trap_snap":
		match _attack_phase:
			AttackPhase.WINDUP:
				want = 1.0
			AttackPhase.ACTIVE:
				want = 0.0
			AttackPhase.RECOVERY:
				want = 0.8
	var rate := 14.0 if want < _open else 1.2
	_open = move_toward(_open, want, delta * rate)
	_rig.rot(&"jaw_l", Vector3(0, 0, _open * 0.7))
	_rig.rot(&"jaw_r", Vector3(0, 0, -_open * 0.7))
