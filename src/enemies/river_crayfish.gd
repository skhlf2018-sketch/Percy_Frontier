class_name RiverCrayfish
extends Enemy
## 강 가재(1지역 경계 강·늪가): 붉은 큰 집게 둘(장갑), 부채 꼬리.
## - 정면에서 마주하면 집게를 들어 얼굴을 가린다. 집게에 막힌 공격은 거의 들지 않고(장갑),
##   막자마자 집게로 되받아친다(다음 「집게 찝기」를 곧바로 쓴다).
## - 집게 조이기는 막을 수 없다.
## - 옆이나 뒤로 돌아가 꼬리 마디(약점)를 노려라.

const GUARD_DEG := 55.0

var _guard: float = 0.0


func guarding() -> bool:
	return target != null and state != State.ATTACK and state != State.STAGGER and state != State.STUNNED \
		and facing_angle_to(target.global_position) <= GUARD_DEG


func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	var r := super.receive_hit(info, hurtbox)
	if r and r.zone == Hurtbox.Zone.ARMOR and state != State.DEAD and guarding():
		# 막고 되받아친다: 집게 찝기의 재사용 대기를 지운다.
		_cooldowns.erase(&"pincer_snap")
		Sfx.play_at(&"block", global_position + Vector3.UP * 0.5, 0.0, 0.8)
	return r


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"pincer_snap":
			return ang <= 60.0
		&"claw_crush":
			return ang <= 45.0
	return true


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	_guard = move_toward(_guard, 1.0 if guarding() else 0.0, delta * 5.0)
	if _guard > 0.01:
		for i in 2:
			var sn := "l" if i == 0 else "r"
			var sx := -1.0 if i == 0 else 1.0
			_rig.rot(StringName("arm_upper_" + sn), Vector3(-0.55 * _guard, -sx * 0.35 * _guard, 0))
			_rig.rot(StringName("arm_lower_" + sn), Vector3(-0.2 * _guard, -sx * 0.5 * _guard, 0))
	var sway := sin(_clock * 1.3) * 0.08
	_rig.rot(&"tail1", Vector3(sway, 0, 0))
	_rig.rot(&"tail2", Vector3(sway * 1.2, 0, 0))
	_rig.rot(&"tail3", Vector3(sway * 1.5, 0, 0))
