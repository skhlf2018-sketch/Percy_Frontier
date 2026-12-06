class_name StoneGuardian
extends Enemy
## 석상 수호자(대피라미드 통로·무너진 신전): 승냥이 머리의 사암 석상. 정예.
## - 석상인 척하는 동안: 움직이지 않고, 도감에 관찰로 오르지 않으며, 머리 위 표시도 없다.
##   5m 안으로 오거나 맞으면 눈에 푸른 빛이 들고 걸어 나온다(깨어나는 1.2초 동안은 공격하지 않는다).
## - 돌 주먹(막을 수 있다), 땅 내리치기(두 팔을 하늘로 쳐들었다가 둘레를 흔든다, 막을 수 없다), 돌진(벽에 부딪히면 기절).
## - 몸은 돌(장갑)이라 아주 단단하다. 팔을 쳐들 때, 경직·기절했을 때 가슴의 청금석(약점, 배율 2.6)이 빛나며 드러난다.
## - 싸움이 끝나 제자리로 돌아오면 다시 석상처럼 선다.

const WAKE_TIME := 1.2
const RESETTLE_TIME := 3.0

var dormant: bool = true

var _core: Hurtbox = null
var _core_glow: MeshInstance3D = null
var _core_light: OmniLight3D = null
var _settle: float = 0.0


func _on_ready() -> void:
	for hb in find_children("CoreHurtbox", "Hurtbox", true, false):
		_core = hb


func _on_body_built(rig_node: CreatureRig) -> void:
	_core_glow = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.26
	_core_glow.mesh = sm
	_core_glow.material_override = CombatFx.glow_material(Color(0.3, 0.55, 1.0), 3.0)
	_core_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core_glow.visible = false
	rig_node.attach_socket(&"core", _core_glow)
	_core_light = OmniLight3D.new()
	_core_light.light_color = Color(0.35, 0.6, 1.0)
	_core_light.light_energy = 1.6
	_core_light.omni_range = 4.0
	_core_glow.add_child(_core_light)


func display_label() -> String:
	return "석상" if dormant else super.display_label()


func shows_overhead_health() -> bool:
	return not dormant


func wake(p: Player) -> void:
	if not dormant or state == State.DEAD:
		return
	dormant = false
	_settle = 0.0
	_spawn_grace = maxf(_spawn_grace, WAKE_TIME)
	Sfx.play_at(&"wall_crash", global_position + Vector3.UP * 2.0, 2.0, 0.55)
	CombatFx.ring(self, global_position + Vector3.UP * 0.1, 2.4, Color(0.85, 0.75, 0.55), 0.5)
	if p:
		alert(p)


func settle() -> void:
	dormant = true
	rotation.y = home_yaw


func _perceive() -> void:
	if dormant:
		var p := _find_player()
		if p and p.alive and p.global_position.distance_to(global_position) <= data.proximity_sense * (0.8 if p.crouching else 1.0):
			wake(p)
		return
	super._perceive()


func _check_observed(p: Player) -> void:
	if dormant:
		return
	super._check_observed(p)


func hear_noise(position: Vector3, radius: float, source: Node, kind: int) -> void:
	if dormant:
		return
	super.hear_noise(position, radius, source, kind)


func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if dormant and info.is_from_player() and info.attacker is Player:
		wake(info.attacker as Player)
	return super.receive_hit(info, hurtbox)


func _process_idle(delta: float) -> void:
	_stop(delta)
	if not dormant:
		_settle += delta
		if _settle >= RESETTLE_TIME and Vector2(global_position.x - home_position.x, global_position.z - home_position.z).length() < 1.5:
			settle()


func _process_investigate(delta: float) -> void:
	_stop(delta)
	_set_state(State.RETURN)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	var exposed := (state == State.STUNNED or state == State.STAGGER) \
		or (state == State.ATTACK and _attack != null and _attack.id == &"quake_slam" and _attack_phase == AttackPhase.WINDUP)
	if _core and _core.is_enabled() != exposed:
		_core.set_enabled(exposed)
	if _core_glow:
		_core_glow.visible = exposed


func core_exposed() -> bool:
	return _core != null and _core.is_enabled()


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or dormant:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"stone_fist":
			return ang <= 45.0
		&"pillar_charge":
			return ang <= 20.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"quake_slam":
			Sfx.play_at(&"predator_growl", global_position + Vector3.UP * 2.5, 2.0, 0.5)
		&"pillar_charge":
			Sfx.play_at(&"charger_roar", global_position + Vector3.UP * 2.0, 2.0, 0.6)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"quake_slam":
		Sfx.play_at(&"wall_crash", global_position, 4.0, 0.5)
		CombatFx.ring(self, global_position + Vector3.UP * 0.1, a.reach, Color(0.85, 0.72, 0.5), 0.5)
		var p := _find_player()
		if p and p.global_position.distance_to(global_position) < 14.0:
			p.camera_rig.add_trauma(0.3)


func _anim_action() -> StringName:
	if dormant:
		return &""
	if state == State.ATTACK and _attack and _attack.id == &"quake_slam" and _attack_phase == AttackPhase.WINDUP:
		return &"cast"
	return super._anim_action()


## 석상인 척하는 동안은 꼼짝하지 않는다.
func _animate(delta: float) -> void:
	if dormant:
		return
	super._animate(delta)
