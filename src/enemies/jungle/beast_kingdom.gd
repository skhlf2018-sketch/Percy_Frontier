class_name BeastKingdom
extends Enemy
## 「동물의 왕-국」(3지역 베르데온 밀림 보스, 사장님 지정 이름): 밀림의 모든 생물이 하나로 합쳐진 짐승의 왕.
## 사자 몸과 갈기, 철갑충의 뿔, 표범 무늬 앞발, 오른 어깨의 왕부리새 머리, 등의 큰 날개, 엉덩이의 거북 등딱지, 뱀 꼬리,
## 가슴의 「왕국의 심장」(개구리 울음주머니 같은 청록 주머니, 약점). 짐승왕의 광장 왕좌 앞에 웅크려 잠들어 있다.
##
## 핵심 질문(기획서 §16.2): 소환물 처리. 스핑크스의 소환 구조(summoned: 경험치만, 드롭 없음, 싸움이 처음으로 돌아가면 사라짐)를
## 다시 쓰되, 결계 대신 「백성의 방패」를 둔다.
##  - 「왕국의 부름」: 깨어날 때와 단계가 바뀔 때 포효하며 밀림의 생물을 종류마다 한 마리씩 부른다(JungleSpecies.SUBJECTS 8종,
##    정글투숭이는 「무조건 둘」이라 한 쌍 → 모두 9마리). 이미 살아 있는 종은 다시 부르지 않는다.
##    소환수는 약하게 부른다(HP 60%, 주는 피해 70%).
##  - 「백성의 방패」: 백성(소환수)이 하나라도 남아 있으면 받는 피해가 65% 줄고 초록빛 기운을 두른다(맞기는 한다).
##  - 백성을 다 쓰러뜨리면 「왕국이 흔들린다」: 4초 동안 휘청이고, 14초 동안 가슴의 「왕국의 심장」(배율 2.8)이 드러난다.
## 부위마다 다른 공격:
##  - 1단계: 사자 발톱(정면, 막을 수 있다), 철갑충 뿔 돌진(막을 수 없다, 광장의 짐승 석상에 부딪히면 3.6초 기절),
##    뱀 꼬리 독(옆·뒤에 있을 때만, 독 누적, 머리 쪽 앞은 비어 있다)
##  - 2단계(HP 65% 미만): 날개 돌풍(앞쪽을 멀리 밀쳐 냄)과 왕부리 씨앗 세례(다섯 발 부채꼴)
##  - 3단계(HP 30% 미만): 등딱지 지진(둘레 14m를 흔든다: 땅에 서 있으면 맞는다 — 뛰거나 회피로 피한다), 전조 15% 짧아짐
##  - 단계가 바뀔 때마다 다시 「왕국의 부름」.
## 싸움터(광장) 밖에서 쏘기만 하면 날개로 몸을 감싸 상처를 아문다. 기절·포효·왕국이 흔들릴 때 심장이 드러난다.

signal phase_changed(phase: int)
signal awakened
## 백성을 불러냈다 / 백성이 다 쓰러져 왕국이 흔들렸다
signal subjects_summoned(minions: Array)
signal kingdom_shaken

const PHASE2_RATIO := 0.65
const PHASE3_RATIO := 0.30
const PHASE3_WINDUP_MULT := 0.85
## 백성이 남아 있는 동안 받는 피해 배율
const GUARD_DAMAGE_MULT := 0.35
const SHAKEN_TIME := 4.0
const HEART_WINDOW := 14.0
const SUMMON_HP_MULT := 0.6
const SUMMON_DAMAGE_MULT := 0.7
const TAIL_SAFE_FRONT_DEG := 50.0
const GALE_ANGLE_DEG := 70.0
const SEED_COUNT := 5
const SEED_SPREAD_DEG := 12.0
const HIDE_REGEN := 0.02
const HIDE_DELAY := 2.5
## 소환수가 나오는 둘레(광장 가운데에서)
const SUMMON_RING := 13.0

var phase: int = 1
var dormant: bool = true
var arena_center := Vector3.ZERO
var arena_radius: float = 22.0
var fight_radius: float = 30.0
## 지금 불러낸 백성(살아 있는 것만 센다)과 부른 횟수
var minions: Array[Enemy] = []
var waves: int = 0
## 백성이 남아 있다(받는 피해가 준다)
var guarded: bool = false

var _heart: Hurtbox = null
var _heart_glow: MeshInstance3D = null
var _heart_light: OmniLight3D = null
var _glow_mat: StandardMaterial3D = null
var _aura: MeshInstance3D = null
var _aura_mat: ShaderMaterial = null
var _heart_left: float = 0.0
var _pending_roar: bool = false
var _pending_summon: bool = false
var _sheltering: bool = false
var _outside_time: float = 0.0
var _arena_set: bool = false
var _wing_spread: float = 0.0
var _dead_time: float = 0.0


func _on_ready() -> void:
	for hb in find_children("HeartHurtbox", "Hurtbox", true, false):
		_heart = hb
	if not _arena_set:
		arena_center = global_position


func set_arena(center: Vector3, floor_radius: float, fight_r: float) -> void:
	_arena_set = true
	arena_center = center
	arena_radius = floor_radius
	fight_radius = fight_r


func _on_body_built(rig_node: CreatureRig) -> void:
	# 몸통 충돌체는 가슴에 있으므로 앞으로 뻗은 머리에도 충돌체를 붙인다(석상에 뿔이 박히도록).
	var cs := CollisionShape3D.new()
	cs.name = "HeadCollision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.75
	cap.height = 2.6
	cs.shape = cap
	cs.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 2.0, -1.7))
	add_child(cs)
	_heart_glow = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.42
	sm.height = 0.6
	_heart_glow.mesh = sm
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow_mat.albedo_color = Color(0.3, 1.0, 0.85, 0.0)
	_heart_glow.material_override = _glow_mat
	_heart_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heart_glow.visible = false
	rig_node.attach_socket(&"heart", _heart_glow)
	_heart_light = OmniLight3D.new()
	_heart_light.light_color = Color(0.35, 1.0, 0.8)
	_heart_light.omni_range = 5.0
	_heart_light.light_energy = 0.0
	_heart_light.shadow_enabled = false
	_heart_glow.add_child(_heart_light)
	# 백성의 방패: 초록빛으로 일렁이는 기운(가장자리만 빛난다, 스핑크스의 결계와 같은 셰이더에 초록빛)
	_aura = MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 3.6
	bs.height = 5.4
	_aura.mesh = bs
	_aura_mat = ShaderMaterial.new()
	_aura_mat.shader = Sphinx._barrier_shader()
	_aura_mat.set_shader_parameter(&"tint", Color(0.35, 1.0, 0.45))
	_aura.material_override = _aura_mat
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura.position = Vector3(0, 2.0, 0.0)
	_aura.visible = false
	add_child(_aura)


# --- 공개 조회 ---

func shows_overhead_health() -> bool:
	return false


func marker_position() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"head") + Vector3.UP * 1.8
	return super.marker_position()


func heart_exposed() -> bool:
	return _heart != null and _heart.is_enabled()


func heart_time_left() -> float:
	return maxf(_heart_left, 0.0)


func minions_alive() -> int:
	var n := 0
	for m in minions:
		if is_instance_valid(m) and m.is_alive():
			n += 1
	return n


## 살아 있는 백성의 종 id 목록
func minion_species() -> Array[StringName]:
	var out: Array[StringName] = []
	for m in minions:
		if is_instance_valid(m) and m.is_alive():
			out.append(m.data.id)
	return out


func telegraph_info() -> Dictionary:
	if _attack and _attack.id == &"roar":
		return {}
	return super.telegraph_info()


func awaken(p: Player) -> void:
	if not dormant or state == State.DEAD:
		return
	dormant = false
	_pending_roar = true
	_pending_summon = true
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * 3.0, 4.0, 0.9)
	awakened.emit()
	if p:
		alert(p)


func reset_fight() -> void:
	if state == State.DEAD:
		return
	if _attack:
		_end_attack(false)
	_cooldowns.clear()
	velocity = Vector3.ZERO
	global_position = home_position
	rotation.y = home_yaw
	reset_physics_interpolation()
	hp = data.max_hp
	poise = data.poise
	status.clear_all()
	for hb in _hurtboxes:
		hb.restore_armor()
	target = null
	awareness = 0.0
	_pending_roar = false
	_pending_summon = false
	_sheltering = false
	_heart_left = 0.0
	despawn_minions()
	guarded = false
	waves = 0
	if phase != 1:
		phase = 1
		phase_changed.emit(phase)
	dormant = true
	_set_state(State.IDLE)


# --- 감지: 싸움이 시작되면 상대를 늘 안다 ---

func _perceive() -> void:
	if dormant:
		return
	super._perceive()
	var p := _find_player()
	if p and p.alive and target == p:
		last_known_position = p.global_position
		_lost_sight_time = 0.0


func hear_noise(position: Vector3, radius: float, source: Node, kind: int) -> void:
	if dormant:
		return
	super.hear_noise(position, radius, source, kind)


func _lose_target() -> void:
	if _attack:
		_end_attack(false)
	_release_token()
	target = null
	_sees_target = false
	_set_state(State.IDLE)


func _investigate(_point: Vector3) -> void:
	pass


# --- 상태 ---

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	_tick_summons()
	_heart_left = maxf(0.0, _heart_left - delta)
	var exposed := _heart_left > 0.0 or state == State.STUNNED or state == State.STAGGER \
		or (state == State.ATTACK and _attack != null and _attack.id == &"roar")
	if _heart and _heart.is_enabled() != exposed:
		_heart.set_enabled(exposed)
	if _heart_glow:
		_heart_glow.visible = exposed
		if exposed:
			_glow_mat.albedo_color.a = 0.3 + 0.2 * sin(_clock * 8.0)
			_heart_light.light_energy = 2.2
	if _aura:
		_aura.visible = guarded and not dormant
		if guarded:
			_aura_mat.set_shader_parameter(&"strength", 0.8 + 0.25 * sin(_clock * 4.0))


func _process_idle(delta: float) -> void:
	_stop(delta)


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_stop(delta)
		return
	var outside := _outside_fight(target.global_position)
	_outside_time = _outside_time + delta if outside else 0.0
	if _sheltering:
		_stop(delta)
		hp = minf(data.max_hp, hp + data.max_hp * HIDE_REGEN * delta)
		if not outside:
			_sheltering = false
		return
	if _outside_time > HIDE_DELAY:
		_sheltering = true
		GameEvents.notify("%s이(가) 날개로 몸을 감싸 상처를 아문다 — 광장 안으로 들어가라" % data.display_name,
			GameEvents.NoticeKind.INFO)
		return
	if _pending_roar:
		_pending_roar = false
		_force_attack(&"roar")
		return
	if _try_start_attack():
		return
	var goal := _clamp_to_floor(target.global_position, 2.0)
	var dist := _flat_distance(target.global_position)
	if dist < 4.0:
		_stop(delta)
		_face_toward(target.global_position, delta)
	elif global_position.distance_to(goal) > 1.5:
		_move_toward(goal, data.run_speed if dist > 12.0 else data.walk_speed, delta)
	else:
		_stop(delta)
		_face_toward(target.global_position, delta)


func _flat_distance(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


func _outside_fight(point: Vector3) -> bool:
	return Vector2(point.x - arena_center.x, point.z - arena_center.z).length() > fight_radius


func _clamp_to_floor(point: Vector3, margin: float) -> Vector3:
	var off := Vector2(point.x - arena_center.x, point.z - arena_center.z)
	var r := maxf(arena_radius - margin, 1.0)
	if off.length() > r:
		off = off.normalized() * r
	return Vector3(arena_center.x + off.x, point.y, arena_center.z + off.y)


# --- 피해·단계 ---

func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if dormant:
		if info.is_from_player() and info.attacker is Player:
			awaken(info.attacker)
		return null
	return super.receive_hit(info, hurtbox)


## 백성이 남아 있는 동안은 받는 피해가 크게 준다(화상·폭발 포함).
func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	super._apply_damage(amount * (GUARD_DAMAGE_MULT if guarded else 1.0), info, zone)
	if state == State.DEAD:
		return
	var r := health_ratio()
	var want := 3 if r < PHASE3_RATIO else (2 if r < PHASE2_RATIO else 1)
	if want > phase:
		phase = want
		_pending_roar = true
		_pending_summon = true
		phase_changed.emit(phase)


# --- 공격 ---

func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"roar":
			return false
		&"lion_claw":
			return ang <= 50.0
		&"horn_charge":
			return ang <= 25.0
		&"serpent_tail":
			return ang >= 70.0
		&"wing_gale":
			return phase >= 2 and ang <= GALE_ANGLE_DEG
		&"seed_barrage":
			return phase >= 2 and ang <= 60.0
		&"shell_quake":
			return phase >= 3
	return true


func _force_attack(id: StringName) -> void:
	for a in data.attacks:
		if a.id == id:
			_start_attack(a)
			return


func _start_attack(a: EnemyAttackData) -> void:
	super._start_attack(a)
	if phase >= 3 and a.id != &"roar":
		_attack_timer *= PHASE3_WINDUP_MULT


func _on_attack_windup(a: EnemyAttackData) -> void:
	var at := global_position + Vector3.UP * eye_height
	match a.id:
		&"horn_charge":
			Sfx.play_at(&"charger_roar", at, 3.0, 0.6)
		&"roar":
			Sfx.play_at(&"predator_growl", at, 3.0, 0.7)
		&"wing_gale":
			Sfx.play_at(&"frost_mist", at, 2.0, 0.7)
		&"seed_barrage":
			Sfx.play_at(&"bird_trill", at, 4.0, 0.6)
		&"serpent_tail":
			Sfx.play_at(&"spit_charge", at, 2.0, 1.2)
		&"shell_quake":
			Sfx.play_at(&"charger_roar", at, 4.0, 0.45)
			GameEvents.notify("%s이(가) 몸을 높이 든다 — 땅이 흔들린다! 뛰어오르거나 피하라" % data.display_name,
				GameEvents.NoticeKind.WARNING)


func _on_attack_active(a: EnemyAttackData) -> void:
	match a.id:
		&"roar":
			_roar()
			if _pending_summon:
				_pending_summon = false
				summon_subjects()
		&"wing_gale":
			_gale(a)
		&"shell_quake":
			_quake(a)


func _roar() -> void:
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * eye_height, 4.0, 1.0)
	var p := _find_player()
	if p and p.global_position.distance_to(global_position) < 40.0:
		p.camera_rig.add_trauma(0.3)
	Hearing.emit(get_tree(), global_position, 40.0, self, Hearing.Kind.IMPACT)
	match phase:
		2:
			GameEvents.notify("%s이(가) 날개를 편다 — 날개 돌풍과 왕부리 씨앗 세례" % data.display_name, GameEvents.NoticeKind.WARNING)
		3:
			GameEvents.notify("%s의 등딱지가 울린다 — 등딱지 지진이 온다" % data.display_name, GameEvents.NoticeKind.WARNING)


## 날개 돌풍: 앞쪽 넓은 범위의 상대를 멀리 밀쳐 낸다(막을 수 없다, 회피로 피한다).
func _gale(a: EnemyAttackData) -> void:
	CombatFx.ring(self, global_position + Vector3.UP * 0.3, a.max_range, Color(0.85, 0.95, 0.8), 0.5)
	var p := _find_player()
	if p == null or not p.alive:
		return
	var to := p.global_position - global_position
	to.y = 0.0
	if to.length() > a.max_range + Player.RADIUS or facing_angle_to(p.global_position) > GALE_ANGLE_DEG:
		return
	var info := DamageInfo.create(a.damage, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = false
	info.knockback = a.knockback
	info.direction = to.normalized() if to.length_squared() > 0.001 else -global_basis.z
	info.hit_position = global_position
	p.receive_area_damage(info)


## 등딱지 지진: 둘레 max_range 안에서 땅에 서 있는 상대를 친다(뛰어올라 있거나 회피 중이면 피한다).
func _quake(a: EnemyAttackData) -> void:
	CombatFx.ring(self, global_position + Vector3.UP * 0.2, a.max_range, Color(0.6, 0.5, 0.35), 0.6)
	Sfx.play_at(&"wall_crash", global_position, 6.0, 0.4)
	var p := _find_player()
	if p == null or not p.alive:
		return
	if p.global_position.distance_to(global_position) < 30.0:
		p.camera_rig.add_trauma(0.45)
	if _flat_distance(p.global_position) > a.max_range or not p.is_on_floor():
		return
	var info := DamageInfo.create(a.damage, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = false
	info.knockback = a.knockback
	var to := p.global_position - global_position
	to.y = 0.0
	info.direction = to.normalized() if to.length_squared() > 0.001 else -global_basis.z
	info.hit_position = global_position
	p.receive_area_damage(info)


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
	var info := DamageInfo.create(a.damage, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = false
	info.knockback = a.knockback
	info.status_buildup = a.status_buildup()
	info.direction = to.normalized() if to.length_squared() > 0.0001 else global_basis.z
	info.hit_position = global_position
	target.receive_enemy_attack(info)
	return true


func _fire_projectile(a: EnemyAttackData) -> void:
	_fire_projectile_fan(a, SEED_COUNT, SEED_SPREAD_DEG)


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"bird_head") - global_basis.z * 0.6
	return super._projectile_origin()


func _projectile_color() -> Color:
	return Color(0.55, 0.38, 0.18)


func _projectile_size() -> float:
	return 1.5


func _projectile_blast_sound() -> StringName:
	return &"mud_spit"


func _crash(stun_time: float) -> void:
	super._crash(stun_time)
	var p := _find_player()
	if p and p.global_position.distance_to(global_position) < 20.0:
		p.camera_rig.add_trauma(0.3)
	GameEvents.notify("%s의 뿔이 석상에 박혀 정신을 잃었다 — 가슴의 「왕국의 심장」을 노려라" % data.display_name,
		GameEvents.NoticeKind.INFO)


# --- 동작 ---

func _anim_action() -> StringName:
	if dormant:
		return &"hide"
	if state == State.ATTACK and _attack:
		match _attack.id:
			&"roar", &"shell_quake":
				return &"howl"
			&"wing_gale":
				return &"howl" if _attack_phase == AttackPhase.WINDUP else &"strike"
	if _sheltering:
		return &"crouch"
	return super._anim_action()


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	var want := 0.0
	if state == State.ATTACK and _attack and _attack.id in [&"roar", &"wing_gale"]:
		want = 1.0
	if _sheltering:
		want = -0.3
	_wing_spread = move_toward(_wing_spread, want, delta * 3.0)
	var flap := sin(_clock * 9.0) * 0.25 * (1.0 if state == State.ATTACK and _attack and _attack.id == &"wing_gale" else 0.0)
	_rig.rot(&"wing_l", Vector3(0, 0, -0.9 * _wing_spread - flap))
	_rig.rot(&"wing_r", Vector3(0, 0, 0.9 * _wing_spread + flap))
	# 뱀 꼬리 머리는 따로 고개를 흔든다(꼬리 독을 쓸 때는 앞으로 내지른다).
	var tail_strike := 1.0 if state == State.ATTACK and _attack and _attack.id == &"serpent_tail" else 0.0
	_rig.rot(&"tail4", Vector3(sin(_clock * 1.7) * 0.2 - tail_strike * 0.6, sin(_clock * 1.3) * 0.4, 0))
	_rig.rot(&"tail_head", Vector3(sin(_clock * 2.3) * 0.2, sin(_clock * 1.9) * 0.3, 0))
	_rig.rot(&"bird_neck", Vector3(sin(_clock * 1.1) * 0.1, sin(_clock * 0.8) * 0.3, 0))


func _die(info: DamageInfo, zone: int) -> void:
	guarded = false
	despawn_minions()
	super._die(info, zone)
	if _heart_glow:
		_heart_glow.visible = false
	if _aura:
		_aura.visible = false


func _process_dead(delta: float) -> void:
	_dead_time += delta
	if not is_on_floor() and _dead_time < 3.0:
		velocity.y -= GRAVITY * delta
		move_and_slide()
	if _visual:
		_visual.rotation.z = lerpf(0.0, 1.2, smoothstep(0.0, 1.6, _dead_time))
		_visual.position.y = -maxf(_dead_time - 12.0, 0.0) * 0.25
	if _dead_time > 20.0:
		queue_free()


# --- 왕국의 부름(소환)과 백성의 방패 ---

## 밀림의 생물을 종류마다 한 마리씩 부른다(정글투숭이는 한 쌍). 이미 살아 있는 종은 다시 부르지 않는다.
func summon_subjects() -> Array[Enemy]:
	var made: Array[Enemy] = []
	if state == State.DEAD:
		return made
	var alive: Array[Enemy] = []
	for m in minions:
		if is_instance_valid(m) and m.is_alive():
			alive.append(m)
	minions = alive
	var have := minion_species()
	var ids := JungleSpecies.SUBJECTS
	waves += 1
	for i in ids.size():
		var id: StringName = ids[i]
		if have.has(id):
			continue
		var a := TAU * (float(i) + 0.5) / float(ids.size()) + rotation.y
		var at := arena_center + Vector3(sin(a), 0.0, cos(a)) * SUMMON_RING
		if id == &"jungle_monkey":
			var side := Vector3(cos(a), 0.0, -sin(a)) * 1.0
			var m1 := _spawn_minion(id, at - side)
			var m2 := _spawn_minion(id, at + side)
			if m1 is JungleMonkey and m2 is JungleMonkey:
				JungleMonkey.make_pair(m1 as JungleMonkey, m2 as JungleMonkey)
			for m: Enemy in [m1, m2]:
				if m:
					made.append(m)
		else:
			var e := _spawn_minion(id, at)
			if e:
				made.append(e)
	guarded = minions_alive() > 0
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * 3.0, 2.0, 1.4)
	Sfx.play_at(&"rustle", global_position, 4.0, 0.6)
	GameEvents.notify("%s: 「왕국의 부름!」 — 밀림의 생물이 모두 모여든다 (백성이 남아 있으면 받는 피해가 크게 준다)" %
		data.display_name, GameEvents.NoticeKind.WARNING)
	subjects_summoned.emit(made.duplicate())
	return made


func _spawn_minion(id: StringName, at: Vector3) -> Enemy:
	var parent := get_parent() as Node3D
	if parent == null:
		return null
	var e := EnemyBody.create(id)
	if e == null:
		return null
	e.summoned = true
	e.damage_mult = SUMMON_DAMAGE_MULT
	var ground := at
	if is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 8.0, at + Vector3.DOWN * 12.0, CombatLayers.WORLD)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			ground = hit.position
	e.position = parent.to_local(ground + Vector3.UP * 0.1)
	e.rotation.y = atan2(-(global_position.x - ground.x), -(global_position.z - ground.z)) + PI
	parent.add_child(e)
	e.reset_physics_interpolation()
	e.hp = e.data.max_hp * SUMMON_HP_MULT
	if target and target.alive:
		e.alert(target)
	CombatFx.explosion(self, ground + Vector3.UP * 0.6, 1.3, Color(0.45, 0.85, 0.35, 0.6))
	minions.append(e)
	return e


## 백성이 다 쓰러지면 왕국이 흔들린다(휘청이고 심장이 드러난다).
func _tick_summons() -> void:
	if dormant or state == State.DEAD or not guarded:
		return
	if minions_alive() == 0:
		_kingdom_shaken()


func _kingdom_shaken() -> void:
	guarded = false
	minions.clear()
	_heart_left = HEART_WINDOW
	if _attack:
		_end_attack(false)
	_state_timer = SHAKEN_TIME
	_set_state(State.STUNNED)
	Sfx.play_at(&"armor_break", global_position + Vector3.UP * 3.0, 4.0, 0.6)
	CombatFx.explosion(self, global_position + Vector3.UP * 2.0, 3.4, Color(0.45, 1.0, 0.5, 0.5))
	var p := _find_player()
	if p:
		p.camera_rig.add_trauma(0.2)
	GameEvents.notify("왕국이 흔들린다! %s의 가슴에 「왕국의 심장」이 드러났다 (%d초)" % [data.display_name, int(HEART_WINDOW)],
		GameEvents.NoticeKind.INFO)
	kingdom_shaken.emit()


## 백성을 모두 없앤다(싸움이 처음으로 돌아갈 때, 왕이 쓰러질 때).
func despawn_minions(fx: bool = true) -> void:
	for m in minions:
		if is_instance_valid(m) and not m.is_queued_for_deletion():
			if fx and m.is_inside_tree():
				CombatFx.explosion(m, m.global_position + Vector3.UP * 0.6, 1.0, Color(0.45, 0.85, 0.35, 0.5))
			m.queue_free()
	minions.clear()


func _exit_tree() -> void:
	despawn_minions(false)
