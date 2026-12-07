class_name RainbowDragon
extends Enemy
## 무지개 블록 용(5지역 파레고, 희귀): 일곱 빛깔 블록으로 쌓은 네 발 용. 낮에만 파란 판 호수 둘레에 나타난다.
## - 무지개 블록 숨결: 가슴을 부풀리며 숨을 들이쉰 뒤(1.2초) 빛깔이 다른 블록 다섯 개를 부채꼴로 뿜는다(막을 수 없다).
## - 덥석 물기(막을 수 있다), 꼬리 한 바퀴: 몸을 한 바퀴 돌려 꼬리로 둘레를 친다(막을 수 없다).
## - 가슴의 「무지개 블록」(약점, 배율 2.6)은 숨을 들이쉬는 동안과 뿜은 뒤 GEM_AFTER(2초) 동안만 드러난다.
## - 처음 쓰러뜨리면 「무지개 블록 도끼」를 반드시 떨어뜨린다(ParegoDrops).

const BREATH_COUNT := 5
const BREATH_SPREAD := 12.0
const GEM_AFTER := 2.0

var _gem: Hurtbox = null
var _gem_left: float = 0.0
var _color_i: int = 0
var _spin: float = 0.0


func _on_ready() -> void:
	for hb in find_children("GemHurtbox", "Hurtbox", true, false):
		_gem = hb


func gem_exposed() -> bool:
	return _gem != null and _gem.is_enabled()


func _breathing() -> bool:
	return state == State.ATTACK and _attack != null and _attack.id == &"rainbow_breath"


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	_gem_left = maxf(0.0, _gem_left - delta)
	var exposed := _breathing() or _gem_left > 0.0
	if _gem and _gem.is_enabled() != exposed:
		_gem.set_enabled(exposed)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"dragon_bite":
			return ang <= 50.0
		&"rainbow_breath":
			return ang <= 35.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"rainbow_breath":
			Sfx.play_at(&"spit_charge", global_position + Vector3.UP * 2.6, 2.0, 0.7)
		&"tail_spin":
			Sfx.play_at(&"charger_roar", global_position + Vector3.UP * 2.0, 0.0, 1.1)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"tail_spin":
		CombatFx.ring(self, global_position + Vector3.UP * 0.3, a.reach, Color(0.8, 0.6, 1.0), 0.45)
		_spin = 0.0


## 무지개 블록 숨결: 빛깔이 다른 블록 다섯 개를 부채꼴로 뿜는다. 뿜은 뒤에도 잠깐 가슴이 드러난다.
func _fire_projectile(a: EnemyAttackData) -> void:
	if a.id == &"rainbow_breath":
		_color_i = 0
		_fire_projectile_fan(a, BREATH_COUNT, BREATH_SPREAD)
		_gem_left = GEM_AFTER
		return
	super._fire_projectile(a)


func _projectile_color() -> Color:
	var c := ParegoKit.RAINBOW[(_color_i * 2) % ParegoKit.RAINBOW.size()]
	_color_i += 1
	return c


func _projectile_size() -> float:
	return 1.5


func _projectile_blast_sound() -> StringName:
	return &"armor_break"


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"jaw") - global_basis.z * 0.5
	return super._projectile_origin()


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	# 날개: 천천히 펄럭인다. 숨을 들이쉴 때 가슴이 부풀고 머리를 든다.
	var flap := sin(_clock * 2.2) * 0.25
	_rig.rot(&"wing_l", Vector3(0, 0, -0.3 - flap))
	_rig.rot(&"wing_r", Vector3(0, 0, 0.3 + flap))
	if _breathing() and _attack_phase == AttackPhase.WINDUP:
		_rig.scale_bone(&"chest", Vector3.ONE * (1.0 + 0.12 * sin(_clock * 6.0) + 0.1))
	# 꼬리 한 바퀴: 몸 전체가 한 바퀴 돈다.
	if state == State.ATTACK and _attack and _attack.id == &"tail_spin" and _attack_phase != AttackPhase.WINDUP:
		_spin = minf(_spin + delta * TAU / 0.45, TAU)
		_rig.rot(&"root", Vector3(0, _spin, 0))


func _die(info: DamageInfo, zone: int) -> void:
	super._die(info, zone)
	BrickDebris.burst(self, global_position + Vector3.UP * 2.0, global_position.y, ParegoKit.RAINBOW, 24, 3.6, 1.5, Vector3.INF, 1.8)
