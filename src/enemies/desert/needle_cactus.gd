class_name NeedleCactus
extends CactusMimic
## 가시 선인장: 팔을 든 키 큰 선인장. 깨어나면 뿌리로 느릿느릿 움직이며 가시를 부채꼴(세 줄기)로 쏘고,
## 곁에 붙으면 팔로 후려친다. 머리 위 꽃봉오리가 약점.

const VOLLEY_COUNT := 3
const VOLLEY_SPREAD_DEG := 11.0

var _bob: float = 0.0


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"needle_volley":
			return ang <= 50.0
		&"arm_slap":
			return ang <= 70.0
	return true


func _fire_projectile(a: EnemyAttackData) -> void:
	_fire_projectile_fan(a, VOLLEY_COUNT, VOLLEY_SPREAD_DEG)
	Sfx.play_at(&"spear_whoosh", global_position + Vector3.UP * 1.8, 0.0, 1.3)


func _projectile_origin() -> Vector3:
	return global_position + Vector3.UP * 1.9 - global_basis.z * 0.35


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"needle_volley":
		Sfx.play_at(&"spit_charge", global_position + Vector3.UP * 1.6, 0.0, 1.4)


func _pose(delta: float) -> void:
	var r := _rig
	if r == null:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	_bob += delta * (6.0 if speed > 0.2 else 1.5)
	var wind := _attack_weight(&"needle_volley", AttackPhase.WINDUP) + _attack_weight(&"arm_slap", AttackPhase.WINDUP)
	var fire := _attack_weight(&"needle_volley", AttackPhase.ACTIVE) + _attack_weight(&"needle_volley", AttackPhase.RECOVERY)
	var slap := _attack_weight(&"arm_slap", AttackPhase.ACTIVE) + _attack_weight(&"arm_slap", AttackPhase.RECOVERY)
	var stun := 1.0 if state in [State.STAGGER, State.STUNNED] else 0.0
	# 선인장 자세: 땅에 조금 박혀 꼼짝 않는다. 깨어나면 뿌리를 뽑고 한 뼘 솟아 깡충깡충 움직인다.
	var hop := absf(sin(_bob)) * 0.12 * clampf(speed, 0.0, 1.0) * rise
	r.move(&"root", Vector3(0, lerpf(-0.18, 0.0, rise) + hop, 0))
	r.rot(&"body", Vector3(-0.15 * wind * rise + 0.2 * fire + 0.2 * slap, 0, sin(_bob * 0.5) * 0.06 * rise + sin(_clock * 25.0) * 0.08 * stun))
	r.rot(&"trunk", Vector3(-0.12 * wind + 0.1 * fire, 0, 0))
	r.scale_bone(&"trunk", Vector3.ONE * (1.0 + 0.08 * wind))
	# 팔: 깨어나면 흔들고, 후려칠 때 앞으로 내린다.
	var sway := sin(_bob * 0.7) * 0.15 * rise
	r.rot(&"arm_upper_l", Vector3(-0.9 * slap, 0, -0.1 * wind + sway))
	r.rot(&"arm_upper_r", Vector3(-1.1 * slap, 0, 0.1 * wind - sway))
	r.rot(&"arm_lower_l", Vector3(-0.5 * slap, 0, 0))
	r.rot(&"arm_lower_r", Vector3(-0.6 * slap, 0, 0))
	r.rot(&"head", Vector3(0, 0, sin(_clock * 1.3) * 0.03 * rise))
