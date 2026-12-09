class_name SikBeast
extends Enemy
## 식시티(6지역)의 옛날 짐승: 검치호랑이·동굴곰·털북숭이 매머드·큰뿔사슴.
## - 검치호랑이: 송곳니 물기(막을 수 있다, 출혈)와 덮치기(막을 수 없다). 덮치기 전조 동안 몸을 낮게 엎드린다. 약점은 긴 송곳니.
## - 동굴곰: 앞발 할퀴기(막을 수 있다)와 일어서 내리찍기(막을 수 없다 — 전조 동안 뒷발로 일어선다). 약점은 어깨 혹.
## - 털북숭이 매머드: 상아 돌진(바위·고인돌에 부딪히면 STUN 동안 어지러워한다), 코 내려치기, 상아 휘두르기. 약점은 꼬리 밑.
## - 큰뿔사슴: 큰뿔 돌진(부딪히면 뿔이 걸려 어지러워한다), 앞발 내려찍기(전조 동안 일어선다), 뿔 걷어올리기. 약점은 하얀 이마.
## 공격은 상대를 앞쪽에 둘 때만 한다.

## 돌진에 부딪혀 어지러워한 횟수(테스트용)
var crashes: int = 0

var _rear: float = 0.0
var _crouch: float = 0.0


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.kind:
		EnemyAttackData.Kind.LUNGE, EnemyAttackData.Kind.CHARGE:
			return ang <= 22.0
		EnemyAttackData.Kind.STRIKE:
			return ang <= (60.0 if a.hit_angle_deg >= 110.0 else 45.0)
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	var at := global_position + Vector3.UP * eye_height
	match a.id:
		&"tusk_charge", &"antler_charge":
			Sfx.play_at(&"charger_roar", at, 2.0, 0.55 if a.id == &"tusk_charge" else 0.8)
		&"rear_slam", &"trunk_slam":
			Sfx.play_at(&"maw_roar", at, 0.0, 0.9)
		&"pounce":
			Sfx.play_at(&"charger_roar", at, -4.0, 1.5)


func _crash(stun_time: float) -> void:
	crashes += 1
	super._crash(stun_time)
	CombatFx.float_text(self, global_position + Vector3.UP * (eye_height + 0.6), "어질어질", Color(1.0, 0.9, 0.5))


## 일어서기(곰의 내리찍기·사슴의 앞발)와 엎드리기(호랑이의 덮치기 전조)
func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	var winding := state == State.ATTACK and _attack != null and _attack_phase == AttackPhase.WINDUP
	var rear_want := 1.0 if winding and _attack.id in [&"rear_slam", &"hoof_stamp"] else 0.0
	var crouch_want := 1.0 if winding and _attack.id == &"pounce" else 0.0
	_rear = move_toward(_rear, rear_want, delta * (2.2 if rear_want > _rear else 8.0))
	_crouch = move_toward(_crouch, crouch_want, delta * (3.0 if crouch_want > _crouch else 8.0))
	if _rear > 0.001:
		_rig.rot(&"root", Vector3(0.75 * _rear, 0, 0))
		for sn: String in ["l", "r"]:
			_rig.rot(StringName("fl_upper_" + sn), Vector3(-0.9 * _rear, 0, 0))
			_rig.rot(StringName("hl_upper_" + sn), Vector3(-0.6 * _rear, 0, 0))
		_rig.move(&"root", Vector3(0, 0.25 * _rear * eye_height, 0.2 * _rear))
	if _crouch > 0.001:
		_rig.move(&"root", Vector3(0, -0.22 * _crouch * eye_height, 0))
		for sn: String in ["l", "r"]:
			_rig.rot(StringName("fl_upper_" + sn), Vector3(0.5 * _crouch, 0, 0))
			_rig.rot(StringName("hl_upper_" + sn), Vector3(-0.4 * _crouch, 0, 0))
