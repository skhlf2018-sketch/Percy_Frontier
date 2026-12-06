class_name RhinoBeetle
extends Enemy
## 뿔장수 철갑충(3지역 베르데온 밀림, 신전·뿌리 둘레, 강화): 큰 뿔을 단 검푸른 딱정벌레.
## - 머리(뿔)와 딱지날개는 장갑이라 총알이 잘 박히지 않는다.
## - 뿔 돌진: 뿔을 낮추고 곧게 돌진한다(막을 수 없다). 나무·바위·기둥에 부딪히면 뒤집혀 한참 버둥대고 배(약점)를 드러낸다.
## - 뿔 퍼올리기: 곁의 상대를 뿔로 퍼올린다(막을 수 있다).
## - 날개 펴고 뛰기: 딱지날개를 펴고 날아올라 덮친다. 날개를 편 동안 날개 밑(약점)이 드러난다.
## - 감전에 약하다. 2지역 모래 풍뎅이와 달리 공을 굴리지 않는다.

var _belly: Hurtbox = null
var _wings: Hurtbox = null
var _shell: Hurtbox = null
var _spread: float = 0.0


func _on_ready() -> void:
	for hb in find_children("BellyHurtbox", "Hurtbox", true, false):
		_belly = hb
	for hb in find_children("WingHurtbox", "Hurtbox", true, false):
		_wings = hb
	for hb in find_children("ShellHurtbox", "Hurtbox", true, false):
		_shell = hb


func flipped() -> bool:
	return state == State.STUNNED


func wings_open() -> bool:
	return state == State.ATTACK and _attack != null and _attack.id == &"wing_hop" and _attack_phase != AttackPhase.RECOVERY


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	# 뒤집히면 배가 위를 본다: 배(약점)를 등 높이로 올리고 딱지날개(장갑)는 아래로 깔린다.
	var up := flipped()
	if _belly and _belly.is_enabled() != up:
		_belly.set_enabled(up)
		_belly.position.y = 0.95 if up else 0.3
		if _shell:
			_shell.set_enabled(not up)
	var open := wings_open()
	if _wings and _wings.is_enabled() != open:
		_wings.set_enabled(open)
	_spread = move_toward(_spread, 1.0 if open else 0.0, delta * 4.0)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"horn_charge":
			return ang <= 18.0
		&"horn_toss":
			return ang <= 50.0
		&"wing_hop":
			return ang <= 30.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"horn_charge":
			Sfx.play_at(&"charger_roar", global_position + Vector3.UP * 0.6, 0.0, 1.5)
		&"wing_hop":
			Sfx.play_at(&"rustle", global_position + Vector3.UP * 0.8, 2.0, 1.6)


func _crash(stun_time: float) -> void:
	super._crash(stun_time)
	GameEvents.notify("%s이(가) 뒤집혔다 — 드러난 배를 노려라" % data.display_name, GameEvents.NoticeKind.INFO)


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	# 딱지날개를 편다(양옆 위로 들린다).
	_rig.rot(&"wing_l", Vector3(-_spread * 0.5, 0, -_spread * 1.0))
	_rig.rot(&"wing_r", Vector3(-_spread * 0.5, 0, _spread * 1.0))
	# 뒤집혀 버둥대는 동안은 몸을 뒤집는다.
	if state == State.STUNNED:
		_rig.rot(&"root", Vector3(0, 0, PI * 0.92 + sin(_clock * 14.0) * 0.06))
