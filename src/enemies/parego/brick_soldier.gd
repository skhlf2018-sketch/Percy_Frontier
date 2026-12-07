class_name BrickSoldier
extends Enemy
## 조립 병정(5지역 파레고, 일반): 빨간 몸통·노란 머리·파란 다리의 블록 병정.
## - 블록 창 찌르기(막을 수 있다), 창 크게 휘두르기(둘레 170도, 막을 수 없다).
## - 맞으면 블록이 흩어졌다 다시 조립된다(사장님 아이디어): 체력이 SCATTER_AT(40%) 아래로 떨어지면(쓰러지지 않았으면)
##   한 번 와르르 흩어져 바닥에 블록 더미가 된다. SCATTER_TIME(3초) 동안은 블록 더미 가운데의 노랗게 빛나는 「조립 핵」(약점,
##   배율 2.6)만 맞고 다른 곳은 아무것도 맞지 않는다. 그 사이 핵을 부수지 못하면 블록이 다시 모여 일어나고 체력이 REBUILD_HEAL(30%)
##   만큼 찬다. 흩어지는 것은 한 번뿐이다.
## - 투구 꼭대기의 빨간 돌기가 늘 맞힐 수 있는 약점(배율 2.2)이다. 블록이라 피를 흘리지 않고 독이 듣지 않는다.

signal scattered_changed(scattered: bool)

const SCATTER_AT := 0.4
const SCATTER_TIME := 3.0
const REBUILD_HEAL := 0.3
const COLORS: Array[Color] = [ParegoKit.RED, ParegoKit.YELLOW, ParegoKit.BLUE, ParegoKit.GREY, ParegoKit.RED, ParegoKit.BLUE]

## 흩어져 있는지(조립 핵만 맞는다)
var scattered: bool = false
## 흩어진 횟수(한 번뿐)
var scatter_count: int = 0
## 다시 조립한 횟수(테스트용)
var rebuild_count: int = 0

var _core: Hurtbox = null
var _scatter_left: float = 0.0
var _debris: BrickDebris = null
var _was_enabled: Dictionary = {}


func _on_ready() -> void:
	for hb in find_children("CoreHurtbox", "Hurtbox", true, false):
		_core = hb


func core_exposed() -> bool:
	return _core != null and _core.is_enabled()


func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	if scattered and info != null and info.kind != DamageInfo.Kind.STATUS and zone != Hurtbox.Zone.WEAK_POINT:
		return
	super._apply_damage(amount, info, zone)
	if state != State.DEAD and not scattered and scatter_count == 0 and hp <= data.max_hp * SCATTER_AT:
		scatter()


## 흩어진 동안은 조립 핵이 아닌 곳(범위 피해 포함)은 맞지 않는다.
func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if scattered and (hurtbox == null or hurtbox != _core):
		return null
	return super.receive_hit(info, hurtbox)


func stagger(duration: float, forced: bool) -> void:
	if scattered:
		return
	super.stagger(duration, forced)


## 와르르 흩어진다: 몸이 블록 더미가 되고 조립 핵만 드러난다.
func scatter() -> void:
	if scattered or state == State.DEAD:
		return
	scattered = true
	scatter_count += 1
	_scatter_left = SCATTER_TIME
	if _attack:
		_end_attack(false)
	velocity = Vector3.ZERO
	_was_enabled.clear()
	for hb in _hurtboxes:
		_was_enabled[hb] = hb.is_enabled()
		hb.set_enabled(hb == _core)
	if _visual:
		_visual.visible = false
	var center := global_position + Vector3.UP * 1.0
	_debris = BrickDebris.burst(self, center, global_position.y, COLORS, 16, 1.9, SCATTER_TIME - 0.5, center, 1.3)
	Sfx.play_at(&"armor_break", center, 2.0, 0.8)
	CombatFx.float_text(self, center + Vector3.UP * 0.8, "와르르!", Color(1.0, 0.85, 0.3))
	_state_timer = SCATTER_TIME + 0.3
	_set_state(State.STUNNED)
	scattered_changed.emit(true)


## 블록이 다시 모여 일어난다(체력이 조금 찬다).
func rebuild() -> void:
	if not scattered or state == State.DEAD:
		return
	scattered = false
	rebuild_count += 1
	hp = minf(data.max_hp, hp + data.max_hp * REBUILD_HEAL)
	for hb in _hurtboxes:
		hb.set_enabled(bool(_was_enabled.get(hb, true)) and hb != _core)
	if _core:
		_core.set_enabled(false)
	if _visual:
		_visual.visible = true
	_debris = null
	Sfx.play_at(&"pickup", global_position + Vector3.UP, 2.0, 0.7)
	CombatFx.explosion(self, global_position + Vector3.UP * 1.0, 1.4, Color(1.0, 0.85, 0.3, 0.5))
	CombatFx.float_text(self, global_position + Vector3.UP * 2.2, "다시 조립!", Color(0.6, 0.9, 1.0))
	_set_state(State.CHASE if target else State.RETURN)
	scattered_changed.emit(false)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD or not scattered:
		return
	velocity.x = 0.0
	velocity.z = 0.0
	_scatter_left -= delta
	if _scatter_left <= 0.0:
		rebuild()


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or scattered:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"spear_thrust":
			return ang <= 30.0
		&"spear_sweep":
			return ang <= 70.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"spear_sweep":
		Sfx.play_at(&"spear_whoosh", global_position + Vector3.UP * 1.2, 0.0, 0.8)


func _die(info: DamageInfo, zone: int) -> void:
	var was_scattered := scattered
	scattered = false
	super._die(info, zone)
	if was_scattered:
		# 흩어진 채 조립 핵이 부서졌다: 블록 더미가 그대로 흩어져 사라진다.
		if _debris and is_instance_valid(_debris):
			_debris.dissolve()
		_debris = null
	else:
		BrickDebris.burst(self, global_position + Vector3.UP * 1.0, global_position.y, COLORS, 12, 1.6, 1.2)
