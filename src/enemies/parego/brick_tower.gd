class_name BrickTower
extends Enemy
## 흔들 블록탑(5지역 파레고, 강화): 무지개 탑 언덕의 알록달록 블록 탑(ParegoDecor.tower)과 똑같이 생긴 탑. 움직이지 못한다.
## - 숨어 있을 때는 장식 탑과 구별되지 않는다(이름표·체력바·나침반 표시 없음, 「알록달록 블록 탑」). WAKE_RANGE(7.5m) 안으로
##   오거나 맞으면 깨어난다.
## - 와르르 넘어지기: 흔들흔들(1.3초)하다가 바라보는 쪽으로 넘어진다. 앞으로 TOPPLE_LENGTH(8.6m), 폭 TOPPLE_HALF_WIDTH×2 안이
##   깔린다(막을 수 없다 — 옆으로 비키거나 회피 무적으로 피한다).
## - 넘어진 뒤에는 LIE_TIME 동안 누워 있다가 REBUILD_TIME(4초) 동안 블록이 굴러와 다시 쌓인다. 넘어져 있는 동안
##   받침판의 「주춧돌 블록」(약점, 배율 2.6)이 드러나고 다른 공격은 하지 않는다.
## - 멀리 있으면 꼭대기 블록을 던진다.

const WAKE_RANGE := 7.5
const TOPPLE_LENGTH := 8.6
const TOPPLE_HALF_WIDTH := 1.4
const LIE_TIME := 0.8
const REBUILD_TIME := 4.0
const FALL_TIME := 0.35

## 장식 탑인 척 잠들어 있다
var dormant: bool = true
## 넘어져 다시 쌓는 중
var toppled: bool = false
## 넘어진 횟수(테스트용)
var topples: int = 0

var _base: Hurtbox = null
var _down_left: float = 0.0
var _fall: float = 0.0
var _rise: float = 0.0


func _on_ready() -> void:
	for hb in find_children("BaseHurtbox", "Hurtbox", true, false):
		_base = hb


func display_label() -> String:
	return "알록달록 블록 탑" if dormant else super.display_label()


func shows_overhead_health() -> bool:
	return not dormant


func shows_name_tag() -> bool:
	return not dormant


func hidden_from_hud() -> bool:
	return dormant


func base_exposed() -> bool:
	return _base != null and _base.is_enabled()


## 깨어난다(흔들흔들 몸을 턴다).
func wake(p: Player) -> void:
	if state == State.DEAD:
		return
	if dormant:
		dormant = false
		_spawn_grace = 0.6
		Sfx.play_at(&"armor_break", global_position + Vector3.UP * 3.0, 0.0, 0.6)
	if p and target == null:
		alert(p)


func alert(p: Player) -> void:
	dormant = false
	super.alert(p)


func _perceive() -> void:
	if dormant:
		var p := _find_player()
		if p and p.alive and flat_distance_to(p.global_position) <= WAKE_RANGE:
			wake(p)
		return
	super._perceive()


func _check_observed(p: Player) -> void:
	if dormant:
		return
	super._check_observed(p)


func hear_noise(position: Vector3, radius: float, source: Node, kind: int) -> void:
	if dormant:
		return
	super.hear_noise(position, radius, source, kind)


func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if dormant and info.is_from_player() and info.attacker is Player:
		wake(info.attacker as Player)
	return super.receive_hit(info, hurtbox)


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	_stop(delta)
	if toppled:
		return
	_face_toward(target.global_position, delta)
	_try_start_attack()


func _process_return(delta: float) -> void:
	_stop(delta)
	hp = minf(data.max_hp, hp + data.max_hp * RETURN_HEAL_PER_SEC * delta)
	if hp >= data.max_hp and not toppled:
		status.clear_all()
		awareness = 0.0
		_set_state(State.IDLE)


func _process_investigate(delta: float) -> void:
	_stop(delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_set_state(State.IDLE)


func _try_start_attack() -> bool:
	if toppled or dormant:
		return false
	return super._try_start_attack()


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"topple":
			return ang <= 25.0 and flat_distance_to(target.global_position) <= TOPPLE_LENGTH - 0.6
		&"top_toss":
			return ang <= 40.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"topple":
		Sfx.play_at(&"armor_break", global_position + Vector3.UP * 4.0, -2.0, 0.5)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"topple":
		topple(a)


## 와르르 넘어진다: 앞쪽 띠 안의 상대를 깔아뭉갠다(막을 수 없다). 넘어지면 주춧돌이 드러난다.
func topple(a: EnemyAttackData) -> bool:
	toppled = true
	topples += 1
	_down_left = LIE_TIME + REBUILD_TIME
	if _base:
		_base.set_enabled(true)
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP)
	var land := global_position + fwd * TOPPLE_LENGTH * 0.55
	BrickDebris.burst(self, land + Vector3.UP * 0.5, global_position.y, ParegoKit.RAINBOW, 10, 2.2, LIE_TIME + REBUILD_TIME * 0.6,
		global_position + Vector3.UP * 2.0, 1.6)
	CombatFx.ring(self, land + Vector3.UP * 0.1, 2.6, Color(1.0, 0.85, 0.4), 0.4)
	Sfx.play_at(&"wall_crash", land, 4.0, 0.7)
	var p := _find_player()
	if p == null or not p.alive:
		return false
	if p.global_position.distance_to(global_position) < 20.0:
		p.camera_rig.add_trauma(0.3)
	var to := p.global_position - global_position
	to.y = 0.0
	var along := to.dot(fwd)
	var side := absf(to.dot(right))
	if along < 0.0 or along > TOPPLE_LENGTH + Player.RADIUS or side > TOPPLE_HALF_WIDTH + Player.RADIUS:
		return false
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = false
	info.knockback = a.knockback
	info.direction = right * signf(to.dot(right) + 0.001)
	info.hit_position = land
	p.receive_area_damage(info)
	return true


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	if toppled:
		_down_left -= delta
		if _down_left <= 0.0:
			toppled = false
			if _base:
				_base.set_enabled(false)
			Sfx.play_at(&"pickup", global_position + Vector3.UP * 2.0, 0.0, 0.6)
	# 넘어지는 모습(0 서 있음 … 1 누움): 빨리 넘어지고, 다시 쌓일 때는 천천히 일어선다.
	if toppled and _down_left > REBUILD_TIME:
		_fall = move_toward(_fall, 1.0, delta / FALL_TIME)
	elif toppled:
		_fall = clampf(_down_left / REBUILD_TIME, 0.0, 1.0)
	else:
		_fall = move_toward(_fall, 0.0, delta / FALL_TIME)


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	var wobble := 0.0
	if state == State.ATTACK and _attack and _attack.id == &"topple" and _attack_phase == AttackPhase.WINDUP:
		wobble = sin(_clock * 18.0) * 0.09
	elif not dormant and not toppled:
		wobble = sin(_clock * 2.0) * 0.015
	# 기둥(root)만 앞(-Z)으로 넘어진다. 받침판(base)은 그대로다.
	_rig.rot(&"root", Vector3(-PI * 0.5 * ease(_fall, 0.6) + wobble, 0, wobble * 0.6))


func _projectile_origin() -> Vector3:
	return global_position + Vector3.UP * 7.6 - global_basis.z * 0.3


func _projectile_color() -> Color:
	return ParegoKit.RAINBOW[randi() % ParegoKit.RAINBOW.size()]


func _projectile_size() -> float:
	return 1.4


func _projectile_blast_sound() -> StringName:
	return &"armor_break"


func _die(info: DamageInfo, zone: int) -> void:
	super._die(info, zone)
	BrickDebris.burst(self, global_position + Vector3.UP * 3.0, global_position.y, ParegoKit.RAINBOW, 16, 3.0, 1.2, Vector3.INF, 1.8)
