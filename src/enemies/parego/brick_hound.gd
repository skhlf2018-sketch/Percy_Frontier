class_name BrickHound
extends Enemy
## 블록 멍멍이(5지역 파레고, 일반): 모래빛 블록 강아지. 셋이 떼로 다닌다(하나가 알아채면 둘레의 멍멍이를 부른다).
## - 블록 물기(막을 수 있다).
## - 데굴데굴 돌진: 몸을 동그랗게 말아 굴러 온다(막을 수 없다). 나무·바위·벽에 부딪히면 블록이 흐트러져 한참(2.2초) 어지러워한다
##   — 그때가 꼬리를 노릴 틈이다.
## - 꼬리 끝의 하얀 돌기가 약점이다(배율 2.2). 옆이나 뒤로 돌아가야 보인다.

## 굴러가는 중인지(모습: 몸을 말고 앞으로 구른다)
var rolling: bool = false
## 벽에 부딪혀 흐트러진 횟수(테스트용)
var crashes: int = 0

var _roll_angle: float = 0.0


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"brick_bite":
			return ang <= 45.0
		&"roll_charge":
			return ang <= 25.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"roll_charge":
		Sfx.play_at(&"charger_roar", global_position + Vector3.UP * 0.6, -4.0, 1.8)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		rolling = false
		return
	rolling = state == State.ATTACK and _attack != null and _attack.id == &"roll_charge" and _attack_phase == AttackPhase.ACTIVE


func _crash(stun_time: float) -> void:
	crashes += 1
	super._crash(stun_time)
	BrickDebris.burst(self, global_position + Vector3.UP * 0.6, global_position.y, [ParegoKit.TAN, ParegoKit.BROWN], 6, 1.2,
		stun_time * 0.8, global_position + Vector3.UP * 0.6)
	CombatFx.float_text(self, global_position + Vector3.UP * 1.4, "어질어질", Color(1.0, 0.9, 0.5))


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	# 구르기: 몸을 말아(다리를 접고) 앞으로 돈다.
	if rolling:
		_roll_angle -= delta * 14.0
	else:
		_roll_angle = lerp_angle(_roll_angle, 0.0, 1.0 - exp(-10.0 * delta))
	if rolling or absf(_roll_angle) > 0.01:
		_rig.rot(&"root", Vector3(_roll_angle, 0, 0))
		var tuck := 1.4 if rolling else 0.0
		for side in ["l", "r"]:
			_rig.rot(StringName("fl_upper_" + side), Vector3(-tuck, 0, 0))
			_rig.rot(StringName("hl_upper_" + side), Vector3(tuck, 0, 0))
		_rig.move(&"root", Vector3(0, 0.08 if rolling else 0.0, 0))


func _die(info: DamageInfo, zone: int) -> void:
	super._die(info, zone)
	BrickDebris.burst(self, global_position + Vector3.UP * 0.6, global_position.y, [ParegoKit.TAN, ParegoKit.BROWN, ParegoKit.BLACK],
		9, 1.3, 1.0)
