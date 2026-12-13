class_name BeastKingClone
extends Enemy
## 「동물의 왕-국의 분신」(보스 3단계, 카탈로그에 세지 않는다): 왕이 스스로를 나누어 만든 분신.
## 본체를 꼭 닮았지만 작고(본체의 약 60%), 몸빛이 짙은 이끼색이며 은은한 초록빛을 낸다(막은 두르지 않는다: 맞는다).
## 본체의 1단계 공격을 그대로 쓴다: 사자 발톱(정면, 막을 수 있다), 철갑충 뿔 돌진(막을 수 없다, 벽·바위에 부딪히면 기절 —
## 분신은 보스가 아닌 정예라 벽 기절이 남아 있다. 사장님 결정 2026-12의 "보스는 부딪혀서 기절하지 않는다"는 본체에만),
## 뱀 꼬리 독(옆·뒤에 있을 때만, 머리 쪽 앞은 비어 있다). 가슴의 심장이 늘 드러나 있다(약점). 체력은 본체보다 훨씬 낮다.
## 분신이 하나라도 남아 있으면 본체는 방벽 안에 있다(BeastKingdom). 레벨은 본체와 같은 Lv 50.

const TAIL_SAFE_FRONT_DEG := 50.0
const AURA_TINT := Color(0.3, 1.0, 0.5)

var _glow: OmniLight3D = null
var _dead_time: float = 0.0


func _on_body_built(rig_node: CreatureRig) -> void:
	# 몸통 충돌체는 가슴에 있으므로 앞으로 뻗은 머리에도 충돌체를 붙인다(벽·바위에 뿔이 박히도록).
	var cs := CollisionShape3D.new()
	cs.name = "HeadCollision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.5
	cs.shape = cap
	cs.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.2, -1.0))
	add_child(cs)
	# 초록 그림자 기운: 몸 둘레의 은은한 초록빛(막은 두르지 않는다 — 막은 "맞지 않는다"는 표시라 본체 방벽에만 쓴다)
	_glow = OmniLight3D.new()
	_glow.light_color = AURA_TINT
	_glow.light_energy = 1.2
	_glow.omni_range = 4.5
	_glow.shadow_enabled = false
	_glow.position = Vector3(0, 1.4, 0.0)
	add_child(_glow)
	# 늘 드러난 심장(약점): 가슴의 작은 청록 빛
	var heart := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.15
	hs.height = 0.24
	heart.mesh = hs
	heart.material_override = CombatFx.glow_material(Color(0.3, 1.0, 0.85), 2.0)
	heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig_node.attach_socket(&"heart", heart)


func marker_position() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"head") + Vector3.UP * 1.1
	return super.marker_position()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _glow and state != State.DEAD:
		_glow.light_energy = 1.0 + 0.4 * sin(_clock * 5.0)


# --- 공격(본체의 1단계와 같다) ---

func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"lion_claw":
			return ang <= 50.0
		&"horn_charge":
			return ang <= 25.0
		&"serpent_tail":
			return ang >= 70.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	var at := global_position + Vector3.UP * eye_height
	match a.id:
		&"horn_charge":
			Sfx.play_at(&"charger_roar", at, 0.0, 0.9)
		&"serpent_tail":
			Sfx.play_at(&"spit_charge", at, 0.0, 1.5)


## 뱀 꼬리 독: 둘레를 쓸지만 머리 쪽 앞은 비워 둔다. 나머지 공격은 기본 판정.
func _try_hit_target(a: EnemyAttackData) -> bool:
	if a.id != &"serpent_tail":
		return super._try_hit_target(a)
	if target == null or not target.alive or _attack_hit_done:
		return false
	if facing_angle_to(target.global_position) < TAIL_SAFE_FRONT_DEG:
		return false
	var to := target.global_position - global_position
	to.y = 0.0
	if to.length() > a.reach + Player.RADIUS:
		return false
	_attack_hit_done = true
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = false
	info.knockback = a.knockback
	info.status_buildup = a.status_buildup()
	info.direction = to.normalized() if to.length_squared() > 0.0001 else global_basis.z
	info.hit_position = global_position
	target.receive_enemy_attack(info)
	return true


# --- 동작 ---

func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	var tail_strike := 1.0 if state == State.ATTACK and _attack and _attack.id == &"serpent_tail" else 0.0
	_rig.rot(&"tail4", Vector3(sin(_clock * 1.9) * 0.2 - tail_strike * 0.6, sin(_clock * 1.5) * 0.4, 0))
	_rig.rot(&"tail_head", Vector3(sin(_clock * 2.6) * 0.2, sin(_clock * 2.1) * 0.3, 0))
	_rig.rot(&"bird_neck", Vector3(sin(_clock * 1.3) * 0.1, sin(_clock * 0.9) * 0.3, 0))


## 쓰러지면 그림자처럼 흩어진다(초록 빛이 터지고 몸이 가라앉는다).
func _die(info: DamageInfo, zone: int) -> void:
	super._die(info, zone)
	if _glow:
		_glow.visible = false
	if is_inside_tree():
		CombatFx.explosion(self, global_position + Vector3.UP * 1.2, 2.2, Color(0.35, 1.0, 0.5, 0.5))


func _process_dead(delta: float) -> void:
	_dead_time += delta
	if _visual:
		_visual.rotation.z = lerpf(0.0, 1.1, smoothstep(0.0, 0.8, _dead_time))
		_visual.position.y = -maxf(_dead_time - 0.8, 0.0) * 0.8
	if _dead_time > 3.0:
		queue_free()
