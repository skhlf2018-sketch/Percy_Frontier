class_name WardenBoss
extends Enemy
## 7지역 보스 「교도관 대표」(이름은 사장님 말 그대로 임시, Lv 190 임시, 체력 500,000 — 사장님 결정). 정문 앞 광장(WardenArena).
## "쫓는 사람"답게: 쇠사슬 휘두르기, 수갑 던져 끌어당기기, 대표 돌진, 호루라기로 교도관 부르기, 탐조등 비추기.
##  - 광장 가운데에서 등을 돌리고 서서 기다린다(dormant). 광장 안으로 들어서면 돌아서며 싸움이 시작된다.
##  - 수갑 던지기: 전조 동안 붉은 줄로 겨누다 던진다. 줄 위에 있으면 맞아 끌려온다(막을 수 없다 — 옆으로 비켜라).
##  - 탐조등 비추기: 어깨의 탐조등이 광장 바닥을 비추며 천천히 쫓아온다. 빛 안에 CAUGHT_TIME초 머물면 수갑이 날아와 맞고 끌려온다.
##    빛 밖으로 달려 나가거나(달리기 8.2m/s가 빛 5.5m/s보다 빠르다) 구르기로 빛 밖으로 빠져나가라(구르는 동안은 붙잡히지 않는다).
##    사장님 결정(2026-12): 광장의 기둥을 없앴다(보스방에 기둥 없음). 그래서 전조(데이터 windup) 동안 빛이 켜질 자리를
##    희미하게 미리 보여 주고(is_light_warning), 구르기 무적 중에는 붙잡히는 시간이 쌓이지 않는다.
##  - 호루라기: 교도관 둘을 광장으로 부른다(살아 있는 것은 MAX_SUMMONS까지). 남아 있어도 대표를 때릴 수 있다.
##  - 체력 절반: 「비상 사태」— 사이렌이 울리고 더 세게(공격력 ×ENRAGE_MULT), 더 빨리 쫓는다.
## 보스 규칙상 패리는 통하지 않는다. 광장 밖에서 한 공격은 무효(BossRoom).

signal awakened
signal enraged_now

const ENRAGE_RATIO := 0.5
const ENRAGE_MULT := 1.25
const ENRAGE_MOVE := 1.2
const CUFF_ID := &"cuff_throw"
const WHISTLE_ID := &"whistle_call"
const LIGHT_ID := &"searchlight"
const CHARGE_ID := &"warden_charge"
## 수갑 줄의 굵기(이 거리 안이면 맞는다)
const CUFF_WIDTH := 1.3
const PULL_SPEED := 18.0
## 탐조등 빛 반지름과 붙잡히는 시간, 빛이 쫓아오는 속도
const LIGHT_RADIUS := 3.4
const CAUGHT_TIME := 0.9
const LIGHT_SPEED := 5.5
## 호루라기로 부르는 교도관
const SUMMONS: Array[StringName] = [&"patrol_guard", &"shock_guard"]
const MAX_SUMMONS := 4

var dormant: bool = true
var enraged: bool = false
var room_rect := Rect2()
var sealed_rects: Array[Rect2] = []
var room_sealed: bool = false
var nullified_hits: int = 0
## 부른 교도관(싸움터가 정리한다)
var summons: Array[Enemy] = []
## 수갑에 맞아 끌려온 횟수·탐조등에 붙잡힌 횟수(시험용)
var pulls: int = 0
var light_catches: int = 0
## 탐조등 빛이 닿는 자리(비추는 동안)
var light_at := Vector3.ZERO

var _base_damage_mult: float = 1.0
var _void_notice: float = 0.0
var _dead_time: float = 0.0
var _caught: float = 0.0
var _chain: MeshInstance3D
var _chain_t: float = 0.0
var _spot: SpotLight3D
var _disk: MeshInstance3D
var _aim_line: MeshInstance3D


func _on_ready() -> void:
	_base_damage_mult = damage_mult
	_spot = SpotLight3D.new()
	_spot.light_color = Color(1.0, 0.96, 0.85)
	_spot.light_energy = 0.0
	_spot.spot_range = 40.0
	_spot.spot_angle = 10.0
	_spot.shadow_enabled = false
	_spot.top_level = true
	add_child(_spot)
	_disk = _flat_disk(LIGHT_RADIUS, Color(1.0, 0.95, 0.8, 0.22))
	_disk.visible = false
	add_child(_disk)
	_chain = _line_mesh(Color(0.6, 0.62, 0.66))
	_chain.visible = false
	add_child(_chain)
	_aim_line = _line_mesh(Color(1.0, 0.15, 0.1))
	_aim_line.visible = false
	add_child(_aim_line)


static func _flat_disk(r: float, col: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.02
	cm.radial_segments = 32
	m.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = col
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.top_level = true
	return m


static func _line_mesh(col: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.06, 1.0)
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.top_level = true
	return m


static func _place_line(m: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	if d.length() < 0.05:
		m.visible = false
		return
	var up := Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.BACK
	m.global_transform = Transform3D(Basis.looking_at(d.normalized(), up) * Basis.from_scale(Vector3(1, 1, d.length())), (a + b) * 0.5)


# --- 공개 조회 ---

func shows_overhead_health() -> bool:
	return false


func marker_position() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"head") + Vector3.UP * 0.9
	return super.marker_position()


func is_lighting() -> bool:
	return state == State.ATTACK and _attack != null and _attack.id == LIGHT_ID and _attack_phase == AttackPhase.ACTIVE


## 탐조등 전조 중인지: 빛이 켜질 자리(light_at)에 희미한 원이 깜빡인다(아직 붙잡히지 않는다).
func is_light_warning() -> bool:
	return state == State.ATTACK and _attack != null and _attack.id == LIGHT_ID and _attack_phase == AttackPhase.WINDUP


func _show_light_warning() -> void:
	if _disk == null:
		return
	_disk.visible = fmod(_clock, 0.3) < 0.2
	_disk.global_position = light_at + Vector3.UP * 0.05


func summons_alive() -> int:
	var n := 0
	for e in summons:
		if is_instance_valid(e) and e.is_alive():
			n += 1
	return n


# --- 깨어나기·처음으로 ---

func awaken(p: Player) -> void:
	if not dormant or state == State.DEAD:
		return
	dormant = false
	awakened.emit()
	Sfx.play_at(&"goblin_whistle", global_position + Vector3.UP * eye_height, 6.0, 0.8)
	if p:
		alert(p)


func reset_fight() -> void:
	if state == State.DEAD:
		return
	if _attack:
		_end_attack(false)
	_cooldowns.clear()
	hp = data.max_hp
	poise = data.poise
	status.clear_all()
	for hb in _hurtboxes:
		hb.restore_armor()
	target = null
	awareness = 0.0
	enraged = false
	damage_mult = _base_damage_mult
	_caught = 0.0
	_hide_fx()
	clear_summons()
	dormant = true
	velocity = Vector3.ZERO
	global_position = home_position
	rotation.y = home_yaw
	reset_physics_interpolation()
	_set_state(State.IDLE)


func clear_summons() -> void:
	for e in summons:
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			e.queue_free()
	summons.clear()


func _hide_fx() -> void:
	if _spot:
		_spot.light_energy = 0.0
	if _disk:
		_disk.visible = false
	if _chain:
		_chain.visible = false
	if _aim_line:
		_aim_line.visible = false


# --- 감지: 싸움이 시작되면 상대를 늘 안다 ---

func _perceive() -> void:
	if dormant:
		return
	var p := _find_player()
	if p and p.alive:
		if target == null:
			target = p
		last_known_position = p.global_position
		_sees_target = can_see(p)
	elif target:
		_lose_target()


func hear_noise(position: Vector3, radius: float, source: Node, kind: int) -> void:
	if dormant:
		return
	super.hear_noise(position, radius, source, kind)


func _investigate(_point: Vector3) -> void:
	pass


# --- 피해 ---

func attack_from_outside(info: DamageInfo) -> bool:
	return BossRoom.attack_from_outside(info, room_rect, sealed_rects, room_sealed)


func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if attack_from_outside(info):
		_nullify(info)
		return null
	if dormant:
		if info.is_from_player() and info.attacker is Player:
			awaken(info.attacker)
		return null
	return super.receive_hit(info, hurtbox)


func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	if dormant or amount <= 0.0 or state == State.DEAD or attack_from_outside(info):
		return
	super._apply_damage(amount, info, zone)
	if state != State.DEAD and not enraged and health_ratio() <= ENRAGE_RATIO:
		_enrage()


## 비상 사태: 사이렌, 더 세게·빨리. 곧바로 교도관을 부른다.
func _enrage() -> void:
	enraged = true
	damage_mult = _base_damage_mult * ENRAGE_MULT
	_cooldowns.erase(WHISTLE_ID)
	Sfx.play(&"prison_siren", -4.0, 0.9)
	CombatFx.float_text(self, global_position + Vector3.UP * (eye_height + 0.8), "비상 사태!", Color(1.0, 0.2, 0.15), 1.6)
	GameEvents.notify("%s: \"비상 사태다! 아무도 못 나간다!\" — 공격력이 오르고 더 빨리 쫓는다" % data.display_name,
		GameEvents.NoticeKind.WARNING)
	enraged_now.emit()


func _nullify(info: DamageInfo) -> void:
	nullified_hits += 1
	var at := info.hit_position if info.hit_position != Vector3.ZERO else global_position + Vector3.UP * 2.0
	CombatFx.float_text(self, at, "무효", Color(0.78, 0.8, 0.84))
	if _void_notice <= 0.0:
		_void_notice = 5.0
		GameEvents.notify("무효 — 광장 밖에서 한 공격은 %s에게 닿지 않는다. 철문 안으로 들어가라" % data.display_name,
			GameEvents.NoticeKind.INFO)


# --- 상태 ---

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_void_notice = maxf(0.0, _void_notice - delta)
	if _chain_t > 0.0:
		_chain_t -= delta
		if _chain_t <= 0.0 and _chain:
			_chain.visible = false
	if state == State.DEAD:
		_hide_fx()
		return
	if is_lighting():
		_update_light(delta)
	elif is_light_warning():
		_show_light_warning()
	elif _disk and _disk.visible:
		_disk.visible = false
		_spot.light_energy = 0.0


func _process_idle(delta: float) -> void:
	_stop(delta)


func _process_return(delta: float) -> void:
	_stop(delta)
	_set_state(State.IDLE)


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_stop(delta)
		return
	if _try_start_attack():
		return
	var goal := _clamp_to_room(target.global_position, 2.0)
	var dist := flat_distance_to(target.global_position)
	if dist < 2.8:
		_stop(delta)
		_face_toward(target.global_position, delta)
	else:
		var sp := (data.run_speed if dist > 7.0 else data.walk_speed) * (ENRAGE_MOVE if enraged else 1.0)
		_move_toward(goal, sp, delta)


func _clamp_to_room(point: Vector3, margin: float) -> Vector3:
	if room_rect.size == Vector2.ZERO:
		return point
	var r := room_rect.grow(-margin)
	return Vector3(clampf(point.x, r.position.x, r.end.x), point.y, clampf(point.z, r.position.y, r.end.y))


# --- 공격 ---

func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or dormant:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		CHARGE_ID:
			return ang <= 20.0
		CUFF_ID:
			return ang <= 30.0
		WHISTLE_ID:
			return summons_alive() < MAX_SUMMONS
		&"chain_lash":
			return ang <= 50.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	var at := global_position + Vector3.UP * eye_height
	match a.id:
		CHARGE_ID:
			Sfx.play_at(&"goblin_warcry", at, 2.0, 0.6)
		CUFF_ID:
			Sfx.play_at(&"cell_clang", at, 0.0, 1.3)
		WHISTLE_ID:
			Sfx.play_at(&"goblin_whistle", at, 8.0, 0.9)
		LIGHT_ID:
			Sfx.play_at(&"anvil_strike", at, 0.0, 0.6)
			light_at = Vector3(global_position.x, 0.0, global_position.z) - global_basis.z * 4.0


func _on_attack_active(a: EnemyAttackData) -> void:
	match a.id:
		CUFF_ID:
			_throw_cuffs(a, false)
		WHISTLE_ID:
			_blow_whistle()
		LIGHT_ID:
			_caught = 0.0
			GameEvents.notify("탐조등이 광장을 비춘다 — 달려서 빛 밖으로 달아나거나 굴러서 빠져나가라!", GameEvents.NoticeKind.WARNING)


func _process_attack(delta: float) -> void:
	super._process_attack(delta)
	# 수갑 던지기 전조: 붉은 겨눔 줄
	if _aim_line:
		var aiming := _attack != null and _attack.id == CUFF_ID and _attack_phase == AttackPhase.WINDUP and target != null
		_aim_line.visible = aiming
		if aiming:
			var from := global_position + Vector3.UP * 1.6
			_place_line(_aim_line, from, from + _attack_dir * _attack.max_range)


## 수갑 던지기: 고정된 줄(_attack_dir) 위 CUFF_WIDTH m 안에 있으면 맞아 끌려온다. sure면 줄과 상관없이 맞힌다(탐조등에 붙잡힘).
func _throw_cuffs(a: EnemyAttackData, sure: bool) -> bool:
	var p := target if target else _find_player()
	if p == null or not p.alive:
		return false
	var from := global_position + Vector3.UP * 1.6
	var to := p.global_position - global_position
	to.y = 0.0
	var along := to.dot(_attack_dir)
	var side := (to - _attack_dir * along).length()
	var hit := sure or (along > 0.0 and along <= a.max_range + 1.0 and side <= CUFF_WIDTH)
	if hit and not CombatQuery.has_line_of_sight(get_world_3d(), from, p.get_chest_position()):
		hit = false
	_chain.visible = true
	_chain_t = 0.45
	_place_line(_chain, from, p.get_chest_position() if hit else from + _attack_dir * a.max_range)
	Sfx.play_at(&"spear_whoosh", from, 2.0, 0.6)
	if not hit:
		return false
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = false
	info.knockback = 0.0
	info.direction = -_attack_dir
	info.hit_position = global_position
	var res: Dictionary = p.receive_enemy_attack(info)
	if bool(res.get("evaded", false)):
		return false
	# 끌어당기기: 대표 앞 2.5m까지 끌려온다.
	var dist := to.length() - 2.5
	if dist > 0.5:
		var dir := -to.normalized()
		p.start_forced_motion(dir * PULL_SPEED, dist / PULL_SPEED, 0.0)
	pulls += 1
	Sfx.play_at(&"cell_clang", p.global_position + Vector3.UP, 4.0, 0.9)
	CombatFx.float_text(self, p.global_position + Vector3.UP * 2.0, "끌려간다!", Color(0.85, 0.85, 0.9))
	return true


## 호루라기: 광장 네 귀퉁이 쪽에 교도관 둘을 부른다.
func _blow_whistle() -> int:
	var n := 0
	var r := room_rect.grow(-4.0) if room_rect.size != Vector2.ZERO else Rect2(Vector2(global_position.x, global_position.z) - Vector2(8, 8), Vector2(16, 16))
	var spots: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]
	var p := _find_player()
	for i in 2:
		if summons_alive() >= MAX_SUMMONS:
			break
		var e := EnemyBody.create(SUMMONS[(i + summons.size()) % SUMMONS.size()])
		if e == null:
			continue
		get_parent().add_child(e)
		var at := spots[(summons.size() * 3 + i) % spots.size()]
		e.global_position = Vector3(at.x, global_position.y + 0.1, at.y)
		e.home_position = e.global_position
		e.reset_physics_interpolation()
		e._spawn_grace = maxf(e._spawn_grace, 1.2)
		e.summoned = true
		if p and p.alive:
			e.alert(p)
		summons.append(e)
		CombatFx.impact(e, e.global_position + Vector3.UP, Color(0.7, 0.75, 0.85), 0.6, 0.4)
		n += 1
	if n > 0:
		GameEvents.notify("호루라기 소리! 교도관 %d명이 광장으로 뛰어든다" % n, GameEvents.NoticeKind.WARNING)
	return n


## 탐조등: 빛 자리가 플레이어 쪽으로 천천히 쫓아간다. 빛 안에 CAUGHT_TIME초 머물면 붙잡혀 수갑이 날아온다.
func _update_light(delta: float) -> void:
	var p := target if target else _find_player()
	var want := light_at
	if p and p.alive:
		want = Vector3(p.global_position.x, 0.0, p.global_position.z)
	light_at = light_at.move_toward(want, LIGHT_SPEED * (ENRAGE_MOVE if enraged else 1.0) * delta)
	var lamp := global_position + Vector3(0, eye_height + 0.4, 0)
	var dir := (light_at - lamp).normalized()
	if dir.length_squared() > 0.5:
		_spot.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.BACK), lamp)
	_spot.light_energy = 14.0
	_disk.visible = true
	_disk.global_position = light_at + Vector3.UP * 0.05
	if p == null or not p.alive:
		return
	var inside := Vector2(p.global_position.x - light_at.x, p.global_position.z - light_at.z).length() <= LIGHT_RADIUS
	if inside and not CombatQuery.has_line_of_sight(get_world_3d(), lamp, p.get_chest_position()):
		inside = false
	# 구르는 동안(구르기 무적)은 붙잡히는 시간이 쌓이지 않는다(기둥이 없으니 구르기로 빠져나갈 수 있게).
	if inside and p.is_invulnerable():
		return
	if inside:
		_caught += delta
		if _caught >= CAUGHT_TIME:
			_caught = -99.0
			light_catches += 1
			for a in data.attacks:
				if a.id == LIGHT_ID:
					_throw_cuffs(a, true)
			GameEvents.notify("탐조등에 붙잡혔다! 수갑이 날아왔다", GameEvents.NoticeKind.WARNING)
	else:
		_caught = maxf(0.0, _caught - delta * 0.5) if _caught >= 0.0 else _caught


# --- 동작 ---

func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null or _attack == null or state != State.ATTACK:
		return
	match _attack.id:
		CUFF_ID:
			var t := 1.0 if _attack_phase != AttackPhase.WINDUP else clampf(1.0 - _attack_timer / maxf(_attack.windup, 0.01), 0.0, 1.0)
			_rig.rot(&"arm_upper_r", Vector3(-2.2 * t, 0, 0.3 * t))
		WHISTLE_ID:
			_rig.rot(&"arm_upper_l", Vector3(-1.4, 0, 0))
			_rig.rot(&"arm_lower_l", Vector3(-1.6, 0, 0))
			_rig.rot(&"head", Vector3(0.2, 0, 0))
		CHARGE_ID:
			_rig.rot(&"spine", Vector3(-0.3, 0, 0))


func _process_dead(delta: float) -> void:
	_dead_time += delta
	if _visual:
		_visual.rotation.x = lerpf(0.0, -1.3, smoothstep(0.0, 1.2, _dead_time))
		_visual.position.y = -maxf(_dead_time - 8.0, 0.0) * 0.4
	if _dead_time > 14.0:
		queue_free()
