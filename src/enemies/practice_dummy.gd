class_name PracticeDummy
extends TrainingDummy
## 조작 튜토리얼의 연습 허수아비(TutorialGuide가 세운다). 훈련용 표적과 같은 몸이지만, 시키면 전조가 있는 공격을 한다.
## 공격 모양(mode):
##   IDLE  서 있기만 한다(쏘기·베기 연습).
##   HEAVY 빨간 ▲ 공격. 보스의 공격처럼 패리가 통하지 않으니 굴러서 피해야 한다(구르기 연습).
##   LIGHT 노란 ◇ 공격. 막기·패리 연습.
## 피해는 아주 작고, 플레이어가 가까이(ATTACK_RANGE) 있을 때만 공격한다. 도감·분석·보상 대상이 아니다.

## 플레이어가 빨간 ▲ 공격을 구르기로 피했다: 전조 동안 굴렀고 맞지 않았다(무적으로 흘렸든 굴러서 벗어났든).
signal attack_dodged

enum Mode { IDLE, HEAVY, LIGHT }

## 이만큼(m) 안에 플레이어가 있으면 공격한다.
const ATTACK_RANGE := 4.5
## 공격 사이 쉬는 시간(초)
const ATTACK_GAP := 1.8
## 맞으면 받는 피해(아주 작다)
const HIT_DAMAGE := 3.0
## 전조 시간(초). 늪턱 구렁(0.4~0.8초)보다 넉넉하다.
const WINDUP := 0.9

var mode: int = Mode.IDLE
## 공격할 플레이어(튜토리얼이 정한다)
var player: Player = null

var _gap: float = 1.0
var _lean: float = 0.0
## 이번 공격의 전조 동안 플레이어가 굴렀는지 / 공격이 플레이어의 HP를 깎았는지
var _dodged_this: bool = false
var _landed_this: bool = false


func _ready() -> void:
	data = make_data(data)
	super._ready()


## 훈련용 표적 자료를 바탕으로 이름과 연습 공격 하나를 넣은 자료를 만든다(원본 자료는 건드리지 않는다).
static func make_data(base: EnemyData) -> EnemyData:
	var d: EnemyData = base.duplicate() if base else EnemyData.new()
	d.id = &"practice_dummy"
	d.display_name = "연습 허수아비"
	d.description = "튜토리얼의 연습 상대. 공격하기 전에 머리 위에 전조가 뜬다."
	var a := EnemyAttackData.new()
	a.id = &"practice_swing"
	a.display_name = "연습 휘두르기"
	a.kind = EnemyAttackData.Kind.STRIKE
	a.windup = WINDUP
	a.active_time = 0.15
	a.recovery = 0.5
	a.cooldown = 0.1
	a.damage = HIT_DAMAGE
	a.reach = ATTACK_RANGE - 0.6
	a.hit_angle_deg = 170.0
	a.knockback = 1.5
	a.max_range = ATTACK_RANGE
	var attacks: Array[EnemyAttackData] = [a]
	d.attacks = attacks
	return d


## 빨간 ▲ 공격일 때는 보스의 공격처럼 패리가 통하지 않는다(전조 모양·소리도 그에 맞춰 바뀐다).
func parry_skill_works() -> bool:
	return mode != Mode.HEAVY


func set_mode(m: int) -> void:
	if mode == m:
		return
	mode = m
	if _attack:
		_end_attack(false)
	_gap = 0.8


## 맞아도 경계·추적 상태로 바뀌지 않는다(제자리에서 연습 공격만 한다).
func _on_damaged_by(_p: Player) -> void:
	pass


func _process_state(delta: float) -> void:
	if state == State.ATTACK:
		_process_attack(delta)
		_update_lean(delta)
		return
	if state == State.STAGGER or state == State.STUNNED:
		super._process_state(delta)
		return
	_stop(delta)
	if _clock - _last_damaged_time > REGEN_DELAY and hp < data.max_hp:
		hp = minf(data.max_hp, hp + data.max_hp * delta)
	_update_lean(delta)
	if mode == Mode.IDLE or player == null or not is_instance_valid(player) or not player.alive:
		return
	_gap -= delta
	if _gap > 0.0:
		return
	if global_position.distance_to(player.global_position) > ATTACK_RANGE:
		return
	target = player
	_sees_target = true
	_start_attack(data.attacks[0])


func _on_attack_active(a: EnemyAttackData) -> void:
	_landed_this = false
	_dodged_this = player != null and is_instance_valid(player) \
		and player.time_since_dodge() <= a.windup * _telegraph_mult() + 0.05


func _try_hit_target(a: EnemyAttackData) -> bool:
	var before := target.stats.hp if target else 0.0
	var hit := super._try_hit_target(a)
	if hit and target and target.stats.hp < before - 0.001:
		_landed_this = true
	return hit


func _end_attack(completed: bool) -> void:
	if completed and mode == Mode.HEAVY and _dodged_this and not _landed_this:
		attack_dodged.emit()
	_dodged_this = false
	super._end_attack(completed)
	_gap = ATTACK_GAP
	if state == State.CHASE or state == State.RETURN:
		_set_state(State.IDLE)


## 전조 동안 뒤로 젖혔다가 때릴 때 앞으로 숙인다(몸짓으로도 공격이 보이게).
func _update_lean(delta: float) -> void:
	if _visual == null:
		return
	var want := 0.0
	if _attack:
		match _attack_phase:
			AttackPhase.WINDUP:
				want = 0.32 * float(telegraph_info().get("progress", 0.0))
			AttackPhase.ACTIVE:
				want = -0.45
			AttackPhase.RECOVERY:
				want = -0.15
	_lean = lerpf(_lean, want, 1.0 - exp(-14.0 * delta))
	_visual.rotation.x = _lean
