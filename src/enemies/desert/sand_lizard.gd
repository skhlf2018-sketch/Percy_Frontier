class_name SandLizard
extends Enemy
## 모래 도마뱀(세디아 모래 언덕, 낮에만): 납작하고 긴 몸, 옆으로 벌린 네 다리, 목에 접힌 주황 목도리.
## - 질주 물기: 멀리서 쏜살같이 달려와 물고 지나간다(막을 수 없다, 옆으로 비키면 지나쳐 간다).
## - 목도리 펼쳐 모래 뱉기: 목도리를 활짝 펼친 동안(전조) 목도리가 약점이다(배율 2.4).
## - 꼬리 후려치기: 등 뒤나 옆에 서 있을 때만.

var _frill_hb: Hurtbox = null
var _frill: float = 0.0
var _whip: float = 0.0


func _on_ready() -> void:
	for hb in find_children("FrillHurtbox", "Hurtbox", true, false):
		_frill_hb = hb


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	var displaying := frill_open()
	if _frill_hb and _frill_hb.is_enabled() != displaying:
		_frill_hb.set_enabled(displaying)


## 목도리를 펼쳤는지(모래 뱉기 전조와 뱉는 순간)
func frill_open() -> bool:
	return state == State.ATTACK and _attack != null and _attack.id == &"frill_spit" and _attack_phase != AttackPhase.RECOVERY


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"dash_bite":
			return ang <= 20.0
		&"frill_spit":
			return ang <= 35.0
		&"tail_whip":
			return ang >= 100.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"frill_spit":
			Sfx.play_at(&"spit_charge", global_position + Vector3.UP * 0.4, 0.0, 1.5)
		&"dash_bite":
			Sfx.play_at(&"rustle", global_position, 0.0, 1.6)


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"head") + Vector3.UP * 0.1 - global_basis.z * 0.15
	return super._projectile_origin()


func _projectile_color() -> Color:
	return Color(0.88, 0.74, 0.5)


func _projectile_blast_sound() -> StringName:
	return &"mud_spit"


## 목도리를 펼치고(전조), 꼬리를 휘두른다.
func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	_frill = move_toward(_frill, 1.0 if frill_open() else 0.0, delta * 6.0)
	# 고르게 키운다(약점 판정도 이 뼈를 따라가므로 물리가 받는 고른 배율로).
	_rig.scale_bone(&"frill", Vector3.ONE * (1.0 + _frill * 1.5))
	var whip := state == State.ATTACK and _attack != null and _attack.id == &"tail_whip" and _attack_phase != AttackPhase.WINDUP
	_whip = move_toward(_whip, 1.0 if whip else 0.0, delta * 8.0)
	var sway := sin(_clock * 6.0) * 0.12 * clampf(Vector2(velocity.x, velocity.z).length() / 3.0, 0.2, 1.0)
	_rig.rot(&"tail1", Vector3(0, sway + _whip * 1.1, 0))
	_rig.rot(&"tail2", Vector3(0, sway * 1.2 + _whip * 0.8, 0))
	_rig.rot(&"tail3", Vector3(0, sway * 1.4 + _whip * 0.5, 0))
