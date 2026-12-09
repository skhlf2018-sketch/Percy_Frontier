class_name DrumShaman
extends SikTribesman
## 북 치는 주술사(6지역 식시티, 일반·지원): 짐승 뼈 가면을 쓰고 가슴에 큰 가죽 북을 멨다.
## - 전쟁 북: 둥둥 북을 울려 둘레 BUFF_RADIUS(18m) 안의 몬스터(자기 포함, 보스는 빼고)가 BUFF_TIME(10초) 동안 붉게 달아올라
##   공격력이 BUFF_DAMAGE(×1.3)가 된다. 이미 달아오른 몬스터는 시간만 처음으로 돌아간다(겹쳐 세지지 않는다).
## - 북소리 충격파: 북을 세게 쳐서 둘레 공격 사거리(5m) 안의 상대를 밀어낸다(막을 수 없다).
## - 뼈 지팡이 찌르기(막을 수 있다). 가슴의 가죽 북이 약점이다(배율 2.2).

const BUFF_RADIUS := 18.0
const BUFF_TIME := 10.0
const BUFF_DAMAGE := 1.3
const BUFF_COLOR := Color(1.0, 0.3, 0.15)

## 전쟁 북을 울린 횟수(테스트용)
var drums: int = 0


## 몬스터 하나를 달아오르게 한다(이미 달아올랐으면 시간만 처음으로). 보스·죽은 것은 빼고, 달아오르게 했으면 true.
static func rally(e: Enemy) -> bool:
	if e == null or not is_instance_valid(e) or not e.is_alive() or e.is_boss():
		return false
	for c in e.get_children():
		if c is DrumBuff:
			(c as DrumBuff).left = BUFF_TIME
			return true
	var buff := DrumBuff.new()
	buff.name = "DrumBuff"
	e.add_child(buff)
	return true


## 몬스터가 전쟁 북으로 달아올라 있는지
static func is_rallied(e: Enemy) -> bool:
	if e == null or not is_instance_valid(e):
		return false
	for c in e.get_children():
		if c is DrumBuff and not (c as DrumBuff).is_queued_for_deletion():
			return true
	return false


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"war_drum", &"drum_boom":
			Sfx.play_at(&"anvil_strike", global_position + Vector3.UP * 1.3, -2.0, 0.45)


func _on_attack_active(a: EnemyAttackData) -> void:
	match a.id:
		&"war_drum":
			_war_drum()
		&"drum_boom":
			_drum_boom(a)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if a.id == &"war_drum":
		return target != null
	if a.id == &"drum_boom":
		return target != null and flat_distance_to(target.global_position) <= a.max_range
	return super._attack_allowed(a)


func _war_drum() -> void:
	drums += 1
	var at := global_position + Vector3.UP * 1.2
	Sfx.play_at(&"anvil_strike", at, 2.0, 0.4)
	CombatFx.ring(self, global_position + Vector3.UP * 0.2, BUFF_RADIUS, BUFF_COLOR, 0.7)
	CombatFx.float_text(self, at + Vector3.UP * 0.8, "둥! 둥! 둥!", BUFF_COLOR)
	Hearing.emit(get_tree(), global_position, BUFF_RADIUS * 1.5, self, Hearing.Kind.IMPACT)
	if not is_inside_tree():
		return
	for n in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var e := n as Enemy
		if e and e.global_position.distance_to(global_position) <= BUFF_RADIUS:
			rally(e)


## 북소리 충격파: 둘레 사거리 안의 상대를 친다(뛰어도 피하지 못한다 — 물러나야 한다).
func _drum_boom(a: EnemyAttackData) -> void:
	CombatFx.ring(self, global_position + Vector3.UP * 0.3, a.max_range, Color(1.0, 0.8, 0.5), 0.5)
	Sfx.play_at(&"wall_crash", global_position + Vector3.UP, 0.0, 0.7)
	var p := _find_player()
	if p == null or not p.alive:
		return
	var to := p.global_position - global_position
	to.y = 0.0
	if to.length() > a.max_range + Player.RADIUS:
		return
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = false
	info.knockback = a.knockback
	info.direction = to.normalized() if to.length_squared() > 0.001 else -global_basis.z
	info.hit_position = global_position
	p.receive_area_damage(info)


## 전쟁 북으로 달아오른 상태(몬스터의 자식): 공격력 ×BUFF_DAMAGE, 붉은 빛. 시간이 다 되면 되돌리고 사라진다.
class DrumBuff extends Node3D:
	var left: float = DrumShaman.BUFF_TIME
	var _light: OmniLight3D

	func _ready() -> void:
		var e := get_parent() as Enemy
		if e:
			e.damage_mult *= DrumShaman.BUFF_DAMAGE
			position = Vector3.UP * e.eye_height * 0.6
		_light = OmniLight3D.new()
		_light.light_color = DrumShaman.BUFF_COLOR
		_light.light_energy = 1.4
		_light.omni_range = 2.6
		_light.shadow_enabled = false
		add_child(_light)

	func _process(delta: float) -> void:
		left -= delta
		if _light:
			_light.light_energy = 1.1 + 0.4 * sin(left * 9.0)
		var e := get_parent() as Enemy
		if left <= 0.0 or e == null or not e.is_alive():
			_end()

	func _end() -> void:
		if is_queued_for_deletion():
			return
		var e := get_parent() as Enemy
		if e and is_instance_valid(e):
			e.damage_mult /= DrumShaman.BUFF_DAMAGE
		queue_free()
