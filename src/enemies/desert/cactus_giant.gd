class_name CactusGiant
extends CactusMimic
## 선인장 거인(정예): 팔을 하늘로 쳐든 커다란 선인장. 깨어나면 두 다리로 걸어 나와 팔로 휩쓸고,
## 두 팔을 들어 땅을 내리쳐 둘레에 가시를 솟게 하며, 가시 폭풍을 다섯 줄기로 쏜다.
## 팔을 쳐들 때(내리치기 전조)와 경직·기절했을 때 가슴의 붉은 심장꽃(약점)이 드러난다.

const STORM_COUNT := 5
const STORM_SPREAD_DEG := 9.0

var _heart: Hurtbox = null
var _heart_glow: OmniLight3D = null


func _feature_scale() -> float:
	return 2.0


func _on_ready() -> void:
	for hb in find_children("HeartHurtbox", "Hurtbox", true, false):
		_heart = hb


func _on_body_built(rig_node: CreatureRig) -> void:
	super._on_body_built(rig_node)
	_heart_glow = OmniLight3D.new()
	_heart_glow.light_color = Color(1.0, 0.3, 0.3)
	_heart_glow.light_energy = 0.0
	_heart_glow.omni_range = 3.0
	_heart_glow.shadow_enabled = false
	rig_node.attach_socket(&"heart", _heart_glow, Transform3D(Basis(), Vector3(0, 0, -0.3)))


func heart_exposed() -> bool:
	return _heart != null and _heart.is_enabled()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	var exposed := not disguised and (state == State.STUNNED or state == State.STAGGER \
		or (state == State.ATTACK and _attack != null and _attack.id == &"ground_slam" and _attack_phase == AttackPhase.WINDUP))
	if _heart and _heart.is_enabled() != exposed:
		_heart.set_enabled(exposed)
	if _heart_glow:
		_heart_glow.light_energy = (1.8 + 0.6 * sin(_clock * 10.0)) if exposed else 0.0


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	match a.id:
		&"arm_sweep":
			return facing_angle_to(target.global_position) <= 70.0
		&"needle_storm":
			return facing_angle_to(target.global_position) <= 45.0
	return true


func _fire_projectile(a: EnemyAttackData) -> void:
	_fire_projectile_fan(a, STORM_COUNT, STORM_SPREAD_DEG)
	Sfx.play_at(&"spear_whoosh", global_position + Vector3.UP * 3.0, 2.0, 1.1)


func _projectile_origin() -> Vector3:
	return global_position + Vector3.UP * 3.2 - global_basis.z * 0.6


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"ground_slam":
			Sfx.play_at(&"charger_roar", global_position + Vector3.UP * 3.0, 2.0, 0.5)
		&"needle_storm":
			Sfx.play_at(&"spit_charge", global_position + Vector3.UP * 3.0, 2.0, 0.9)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"ground_slam":
		CombatFx.ring(self, global_position + Vector3.UP * 0.15, a.reach, Color(0.85, 0.7, 0.45), 0.5)
		Sfx.play_at(&"wall_crash", global_position + Vector3.UP, 4.0, 0.7)
		var p := _find_player()
		if p and p.global_position.distance_to(global_position) < 18.0:
			p.camera_rig.add_trauma(0.35)
		Hearing.emit(get_tree(), global_position, 25.0, self, Hearing.Kind.IMPACT)


func _anim_action() -> StringName:
	if state == State.ATTACK and _attack and _attack.id == &"ground_slam":
		return &"cast" if _attack_phase == AttackPhase.WINDUP else &"strike"
	return super._anim_action()


## 깨어 있으면 두 발 걸음(동작기), 선인장인 척할 때는 두 팔을 하늘로 쳐든 채 꼼짝 않는다.
func _pose(delta: float) -> void:
	if _anim == null or _rig == null:
		return
	_animate_body(delta)
	var still := 1.0 - rise
	if still > 0.01:
		_rig.rot(&"arm_upper_l", Vector3(0, 0, -1.45 * still))
		_rig.rot(&"arm_lower_l", Vector3(0, 0, -1.5 * still))
		_rig.rot(&"arm_upper_r", Vector3(0, 0, 1.45 * still))
		_rig.rot(&"arm_lower_r", Vector3(0, 0, 1.5 * still))
		_rig.move(&"root", Vector3(0, -0.06 * still, 0))
