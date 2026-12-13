class_name GochujangBoss
extends Enemy
## 식시티(6지역)의 두 추장(고인돌 제단 싸움터, GochujangArena가 세운다). 사장님이 정한 이름·레벨·필살기 수치:
##  - 부하 보스 「추장추장 고~추장」(Lv 140, 진짜 보스 아님): 고추장 항아리를 든 부족 추장.
##    필살기: 항아리의 고추장을 먹고 얼굴이 빨개지며 공격력 +75% · 공격속도 +25% · 이동속도와 박치기 +30%.
##  - 진짜 보스 「고추장고추장 초~고추장」(Lv 150): 고~추장을 잡으면 나온다. 초고추장을 들고 있다.
##    필살기: 초고추장을 먹고 얼굴이 빨개지며 공격력 +125% · 공격속도 +50% · 이동속도와 박치기 +50%.
## 본부장이 정한 기본값(사장님께 알림):
##  - 필살기는 체력이 절반(FEAST_RATIO)쯤일 때 한 번. 필살기를 시작하기 전에는 큰 한 방으로도 절반 아래로 내려가지 않는다
##    (먹는 장면을 건너뛰지 못한다). 먹는 동안(전조 1.2초 + 먹기 0.4초 + 0.4초, 약 2초)은 공격하지 않는 빈틈이다.
##  - 먹은 뒤 얼굴이 새빨개지고(얼굴 덮개·붉은 빛·머리 위 김) 버프는 싸움이 끝날 때까지 간다.
##  - "이동속도와 박치기 +N%"는 이동속도 +N%와 박치기 피해 +N%로 넣었다. 박치기 피해 = 기본 × (1 + 공격력) × (1 + 박치기)로
##    곱이 겹친다(고~추장 ×2.275, 초~고추장 ×3.375 — 사장님이 정한 기본 박치기 150·230 → 약 341·776, 일반 공격 200·300 → 350·675).
##  - 공격속도 +N%: 공격의 전조·판정·회복 시간과 재사용 대기가 모두 1/(1+N)로 짧아진다(돌진 거리는 이동속도 버프로 맞춘다).
## 두 추장 모두 「박치기」(고개를 숙이고 머리로 들이받는 돌진, 막을 수 없다 — 옆으로 구르거나 비켜 피한다.
## 사장님 결정 2026-12: 보스는 부딪혀서 기절하지 않는다. 바위·벽에 막히면 멈추고 회복 동작으로 넘어간다)를 한다.
## 패리는 통하지 않는다(보스 등급). 싸움터 밖에서 한 공격은 무효다(BossRoom: 문이 잠긴 뒤에는 잠긴 창살 안쪽 어디서든 들어간다).
## 되살아나기(사장님 결정, 초~고추장만): 그 캐릭터가 처음 잡을 때(revive_armed, ChoArena가 켠다) 체력을 다 깎으면 죽지 않고 무릎을 꿇는다
## (reviving: 무적, 움직이지 않는다). ChoArena가 유령이 마법으로 되살리는 연출을 보여 준 뒤 revive(300,000)으로 다시 일으킨다.
## 되살아난 뒤에는 필살기를 먹은 상태 그대로 싸운다(본부장 기본값). 싸움이 처음으로 돌아가면 체력·되살아나기도 처음으로 돌아간다.

signal awakened
signal feasted
## 체력을 다 깎였지만 되살아나기를 기다린다(revive_armed일 때 한 번)
signal revive_requested

## 필살기 수치(사장님 결정): 공격력 · 공격속도 · 이동속도 · 박치기 피해(+비율)
const BUFFS := {
	&"gochu_chief": {"attack": 0.75, "attack_speed": 0.25, "move": 0.30, "headbutt": 0.30},
	&"cho_gochujang": {"attack": 1.25, "attack_speed": 0.50, "move": 0.50, "headbutt": 0.50},
}
const FEAST_RATIO := 0.5
const FEAST_ID := &"feast"
const HEADBUTT_ID := &"headbutt"
## 투사체 부채꼴: 공격 → [갈래, 벌어지는 각도]
const FANS := {&"paste_splash": [3, 11.0], &"sour_spray": [5, 9.0]}
const FACE_RED := Color(0.95, 0.06, 0.03)

var dormant: bool = true
## 필살기를 먹었는지(빨개졌는지) / 필살기를 시작했는지(먹는 중 포함)
var enraged: bool = false
var feast_started: bool = false
## 공격이 들어가는 자리(BossRoom): 싸움이 시작되는 선 안쪽, 문이 잠긴 뒤에는 sealed_rects도
var room_rect := Rect2()
var sealed_rects: Array[Rect2] = []
var room_sealed: bool = false
var nullified_hits: int = 0

## 처음 잡을 때 한 번 되살아나는지(ChoArena가 켠다) / 쓰러져 되살아나기를 기다리는 중인지 / 되살아났는지
var revive_armed: bool = false
var reviving: bool = false
var revived: bool = false

var _feast_pending: bool = false
var _orig_data: EnemyData = null
var _base_damage_mult: float = 1.0
var _face: MeshInstance3D = null
var _face_mat: StandardMaterial3D = null
var _face_light: OmniLight3D = null
var _steam: CPUParticles3D = null
var _red: float = 0.0
var _void_notice: float = 0.0
var _dead_time: float = 0.0


func _on_ready() -> void:
	_base_damage_mult = damage_mult


## 머리에 빨개지는 얼굴 덮개(처음엔 투명), 붉은 빛, 김을 단다.
func _on_body_built(rig_node: CreatureRig) -> void:
	var s := SikModels.CHO_SCALE if data and data.id == &"cho_gochujang" else SikModels.CHIEF_SCALE
	_face = MeshInstance3D.new()
	_face.name = "RedFace"
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 20
	sm.rings = 12
	_face.mesh = sm
	_face.scale = SikModels.FACE_RADII * s * 1.08
	_face_mat = StandardMaterial3D.new()
	_face_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_face_mat.albedo_color = Color(FACE_RED, 0.0)
	_face_mat.emission_enabled = true
	_face_mat.emission = Color(0.7, 0.03, 0.0)
	_face_mat.emission_energy_multiplier = 0.0
	_face_mat.roughness = 0.45
	_face.material_override = _face_mat
	_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_face.visible = false
	# 부착점이 자식의 변환을 덮어쓰므로, 크기는 한 단계 아래 노드에 준다.
	var pivot := Node3D.new()
	pivot.name = "RedFacePivot"
	pivot.add_child(_face)
	rig_node.attach_socket(&"face", pivot)
	_face_light = OmniLight3D.new()
	_face_light.name = "RedFaceLight"
	_face_light.light_color = Color(1.0, 0.2, 0.1)
	_face_light.light_energy = 0.0
	_face_light.omni_range = 0.9 * s
	_face_light.shadow_enabled = false
	rig_node.attach_socket(&"face", _face_light, Transform3D(Basis(), Vector3(0, 0, -0.35 * s)))
	_steam = CPUParticles3D.new()
	_steam.name = "Steam"
	_steam.emitting = false
	_steam.amount = 18
	_steam.lifetime = 1.1
	_steam.direction = Vector3.UP
	_steam.spread = 25.0
	_steam.gravity = Vector3(0, 1.5, 0)
	_steam.initial_velocity_min = 1.2 * s
	_steam.initial_velocity_max = 2.0 * s
	_steam.scale_amount_min = 0.12 * s
	_steam.scale_amount_max = 0.25 * s
	_steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_steam.emission_sphere_radius = 0.08 * s
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 8
	puff.rings = 4
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(1.0, 0.96, 0.94, 0.45)
	pm.vertex_color_use_as_albedo = true
	puff.material = pm
	_steam.mesh = puff
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.8))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	_steam.color_ramp = fade
	rig_node.attach_socket(&"crown", _steam)


# --- 수치 ---

func _buff(key: String) -> float:
	var d: Dictionary = BUFFS.get(data.id if data else &"", {})
	return float(d.get(key, 0.0))


## 공격력 배율(필살기 뒤 1 + 공격력)
func attack_mult() -> float:
	return 1.0 + _buff("attack") if enraged else 1.0


## 공격속도 배율(필살기 뒤 1 + 공격속도): 공격 시간과 재사용 대기가 이만큼 빨라진다.
func attack_speed_mult() -> float:
	return 1.0 + _buff("attack_speed") if enraged else 1.0


## 이동속도 배율(필살기 뒤 1 + 이동속도). 박치기 돌진 속도에도 곱한다.
func move_mult() -> float:
	return 1.0 + _buff("move") if enraged else 1.0


## 박치기 피해 배율(필살기 뒤 1 + 박치기). 공격력 배율과 곱이 겹친다.
func headbutt_mult() -> float:
	return 1.0 + _buff("headbutt") if enraged else 1.0


## 박치기 한 번의 피해(지금 버프로)
func headbutt_damage() -> float:
	for a in data.attacks:
		if a.id == HEADBUTT_ID:
			return a.damage * damage_mult * headbutt_mult()
	return 0.0


## 고추장을 먹는 중인지(빈틈)
func is_feasting() -> bool:
	return state == State.ATTACK and _attack != null and _attack.id == FEAST_ID


func feast_pending() -> bool:
	return _feast_pending


# --- 공개 조회 ---

func shows_overhead_health() -> bool:
	return false


func marker_position() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"head") + Vector3.UP * 0.9
	return super.marker_position()


func telegraph_info() -> Dictionary:
	if _attack and _attack.id == FEAST_ID:
		return {}
	return super.telegraph_info()


# --- 깨어나기·처음으로 ---

## 높은 곳(고인돌 위)에서 뛰어내려 온다: 몸은 처음부터 땅에 있고 모습만 위에서 떨어진다. 내려오는 동안은 공격하지 않는다.
func drop_in(from_height: float) -> void:
	_spawn_grace = maxf(_spawn_grace, 1.6)
	if _visual == null or not is_inside_tree():
		return
	_visual.position.y = from_height
	var tw := create_tween()
	tw.tween_property(_visual, "position:y", 0.0, 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		Sfx.play_at(&"wall_crash", global_position, 6.0, 0.5)
		CombatFx.ring(self, global_position + Vector3.UP * 0.2, 6.0, Color(0.85, 0.75, 0.55), 0.6)
		var p := _find_player()
		if p and p.global_position.distance_to(global_position) < 40.0:
			p.camera_rig.add_trauma(0.4))


func awaken(p: Player) -> void:
	if not dormant or state == State.DEAD:
		return
	dormant = false
	awakened.emit()
	if p:
		alert(p)


## 싸움을 처음으로 되돌린다: 체력·필살기·빨간 얼굴을 되돌리고 제자리에서 다시 기다린다.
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
	if _orig_data:
		data = _orig_data
		_orig_data = null
	hp = data.max_hp
	reviving = false
	revived = false
	if _visual:
		_visual.rotation.x = 0.0
	enraged = false
	feast_started = false
	_feast_pending = false
	damage_mult = _base_damage_mult
	_red = 0.0
	_apply_red(0.0)
	dormant = true
	velocity = Vector3.ZERO
	global_position = home_position
	rotation.y = home_yaw
	reset_physics_interpolation()
	_set_state(State.IDLE)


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
	if reviving:
		return null
	return super.receive_hit(info, hurtbox)


## 필살기를 시작하기 전에는 절반 아래로 내려가지 않는다(문턱에서 멈추고 고추장을 먹으러 간다).
func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	if dormant or reviving or amount <= 0.0 or state == State.DEAD or attack_from_outside(info):
		return
	if not feast_started:
		var floor_hp := data.max_hp * FEAST_RATIO - 0.01
		if hp > floor_hp:
			amount = minf(amount, hp - floor_hp)
		else:
			amount = 0.0
	if amount <= 0.0:
		if not feast_started:
			_feast_pending = true
		return
	if revive_armed and not revived and amount >= hp:
		_fall_for_revive()
		return
	super._apply_damage(amount, info, zone)
	if state != State.DEAD and not feast_started and health_ratio() <= FEAST_RATIO + 0.0001:
		_feast_pending = true


## 처음 잡을 때: 죽지 않고 무릎을 꿇는다(체력 0, 무적, 움직이지 않는다). 되살리기는 ChoArena가 한다.
func _fall_for_revive() -> void:
	hp = 0.0
	reviving = true
	if _attack:
		_end_attack(false)
	_cooldowns.clear()
	status.clear_all()
	velocity = Vector3.ZERO
	_state_timer = 999.0
	_set_state(State.STUNNED)
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * eye_height, 2.0, 0.6)
	revive_requested.emit()


## 유령의 마법으로 되살아난다: 체력 new_max_hp로 가득 차 다시 일어난다(체력바도 이 값 기준). 필살기를 먹은 상태 그대로다.
func revive(new_max_hp: float, grace: float = 0.0) -> void:
	if not reviving or state == State.DEAD:
		return
	reviving = false
	revived = true
	if _orig_data == null:
		_orig_data = data
	var d := data.duplicate() as EnemyData
	d.max_hp = new_max_hp
	data = d
	hp = new_max_hp
	poise = d.poise
	feast_started = true
	_feast_pending = false
	if not enraged:
		enraged = true
		damage_mult = _base_damage_mult * attack_mult()
	if _visual:
		_visual.rotation.x = 0.0
	_spawn_grace = maxf(_spawn_grace, grace)
	_state_timer = 0.0
	var p := _find_player()
	if p and p.alive:
		target = p
		last_known_position = p.global_position
	_set_state(State.CHASE)


func _nullify(info: DamageInfo) -> void:
	nullified_hits += 1
	var at := info.hit_position if info.hit_position != Vector3.ZERO else global_position + Vector3.UP * 2.0
	CombatFx.float_text(self, at, "무효", Color(0.78, 0.8, 0.84))
	if _void_notice <= 0.0:
		_void_notice = 5.0
		GameEvents.notify("무효 — 싸움터 밖에서 한 공격은 %s에게 닿지 않는다. 고인돌 제단 안으로 들어가라" % data.display_name,
			GameEvents.NoticeKind.INFO)


# --- 상태 ---

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	if reviving and _visual:
		# 쓰러져 앞으로 고꾸라진 채 되살아나기를 기다린다.
		_visual.rotation.x = move_toward(_visual.rotation.x, 0.5, delta * 1.5)
	_void_notice = maxf(0.0, _void_notice - delta)
	var want := 1.0 if enraged else 0.0
	if not is_equal_approx(_red, want):
		_red = move_toward(_red, want, delta * 1.5)
		_apply_red(_red)
	elif enraged and _face_light:
		_face_light.light_energy = 0.5 + 0.15 * sin(_clock * 6.0)


func _apply_red(t: float) -> void:
	if _face_mat:
		_face_mat.albedo_color = Color(FACE_RED, 0.62 * t)
		_face_mat.emission_energy_multiplier = 0.55 * t
	if _face:
		_face.visible = t > 0.001
	if _face_light:
		_face_light.light_energy = 0.55 * t
	if _steam:
		_steam.emitting = t > 0.5


## 얼굴이 빨개진 정도(0..1, 테스트·연출용)
func red_amount() -> float:
	return _red


func _process_idle(delta: float) -> void:
	_stop(delta)


func _process_return(delta: float) -> void:
	_stop(delta)
	_set_state(State.IDLE)


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_stop(delta)
		return
	if _feast_pending and not feast_started:
		_force_attack(FEAST_ID)
		return
	if _try_start_attack():
		return
	var goal := _clamp_to_room(target.global_position, 2.0)
	var dist := flat_distance_to(target.global_position)
	if dist < 2.6:
		_stop(delta)
		_face_toward(target.global_position, delta)
	else:
		_move_toward(goal, data.run_speed if dist > 8.0 else data.walk_speed, delta)


func _move_toward(point: Vector3, speed: float, delta: float) -> void:
	super._move_toward(point, speed * move_mult(), delta)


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
		FEAST_ID:
			return false
		HEADBUTT_ID:
			return ang <= 20.0
		&"jar_swing", &"bottle_smash":
			return ang <= 45.0
		&"paste_splash", &"sour_spray":
			return ang <= 30.0
	return true


func _force_attack(id: StringName) -> void:
	for a in data.attacks:
		if a.id == id:
			_start_attack(a)
			return


func _start_attack(a: EnemyAttackData) -> void:
	super._start_attack(a)
	if a.id == FEAST_ID:
		feast_started = true
		_feast_pending = false
		GameEvents.notify("%s이(가) %s — 지금이 빈틈이다!" % [data.display_name,
			"항아리의 고추장을 퍼먹는다" if data.id == &"gochu_chief" else "초고추장을 벌컥벌컥 들이켠다"], GameEvents.NoticeKind.WARNING)


## 공격속도: 공격의 시간(전조·판정·회복)이 attack_speed_mult만큼 빨리 흐른다. 박치기 돌진은 이동속도 버프만큼 빠르다.
func _process_attack(delta: float) -> void:
	super._process_attack(delta * attack_speed_mult())
	if _attack and _attack_phase == AttackPhase.ACTIVE and (_attack.kind == EnemyAttackData.Kind.CHARGE \
			or _attack.kind == EnemyAttackData.Kind.LUNGE):
		velocity.x *= move_mult()
		velocity.z *= move_mult()


func _end_attack(completed: bool) -> void:
	var id: StringName = _attack.id if _attack else &""
	super._end_attack(completed)
	if id != &"" and _cooldowns.has(id):
		_cooldowns[id] = float(_cooldowns[id]) / attack_speed_mult()


## 박치기: 공격력 버프에 박치기 버프가 더 곱해진다.
func _try_hit_target(a: EnemyAttackData) -> bool:
	if a.id != HEADBUTT_ID:
		return super._try_hit_target(a)
	var keep := damage_mult
	damage_mult = keep * headbutt_mult()
	var hit := super._try_hit_target(a)
	damage_mult = keep
	return hit


func _on_attack_windup(a: EnemyAttackData) -> void:
	var at := global_position + Vector3.UP * eye_height
	match a.id:
		HEADBUTT_ID:
			Sfx.play_at(&"charger_roar", at, 2.0, 0.7)
		FEAST_ID:
			Sfx.play_at(&"maw_roar", at, 0.0, 1.3)
		&"ground_stomp":
			Sfx.play_at(&"charger_roar", at, 2.0, 0.5)
		&"paste_splash", &"sour_spray":
			Sfx.play_at(&"spear_whoosh", at, 0.0, 0.7)


func _on_attack_active(a: EnemyAttackData) -> void:
	match a.id:
		FEAST_ID:
			_eat()
		&"ground_stomp":
			_stomp(a)


## 필살기: 고추장(초고추장)을 먹고 얼굴이 빨개진다. 공격력 버프는 damage_mult에 곱한다(투사체·발 구르기에도 든다).
func _eat() -> void:
	if enraged:
		return
	enraged = true
	damage_mult = _base_damage_mult * attack_mult()
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * eye_height, 4.0, 0.8)
	CombatFx.float_text(self, global_position + Vector3.UP * (eye_height + 0.8), "얼굴이 새빨개졌다!", FACE_RED, 1.6)
	var p := _find_player()
	if p and p.global_position.distance_to(global_position) < 40.0:
		p.camera_rig.add_trauma(0.25)
	GameEvents.notify("%s의 얼굴이 새빨개졌다! 공격력 +%d%% · 공격속도 +%d%% · 이동속도와 박치기 +%d%%" % [data.display_name,
		roundi(_buff("attack") * 100.0), roundi(_buff("attack_speed") * 100.0), roundi(_buff("move") * 100.0)],
		GameEvents.NoticeKind.WARNING)
	feasted.emit()


## 쿵 발 구르기: 둘레 사거리 안의 땅에 선 상대를 친다(뛰어올라 있으면 피한다).
func _stomp(a: EnemyAttackData) -> void:
	CombatFx.ring(self, global_position + Vector3.UP * 0.2, a.max_range, Color(1.0, 0.55, 0.3), 0.6)
	Sfx.play_at(&"wall_crash", global_position, 6.0, 0.5)
	var p := _find_player()
	if p == null or not p.alive:
		return
	if p.global_position.distance_to(global_position) < 25.0:
		p.camera_rig.add_trauma(0.35)
	var to := p.global_position - global_position
	to.y = 0.0
	if to.length() > a.max_range + Player.RADIUS or not p.is_on_floor():
		return
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = false
	info.knockback = a.knockback
	info.direction = to.normalized() if to.length_squared() > 0.001 else -global_basis.z
	info.hit_position = global_position
	p.receive_area_damage(info)


func _fire_projectile(a: EnemyAttackData) -> void:
	if FANS.has(a.id):
		var f: Array = FANS[a.id]
		_fire_projectile_fan(a, int(f[0]), float(f[1]))
		return
	super._fire_projectile(a)


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"hand_r") + Vector3.UP * 0.6
	return super._projectile_origin()


func _projectile_color() -> Color:
	return SikModels.GOCHUJANG if data.id == &"gochu_chief" else SikModels.CHO_RED


func _projectile_size() -> float:
	return 1.7


func _projectile_blast_sound() -> StringName:
	return &"sac_burst"


# --- 동작 ---

func _anim_action() -> StringName:
	if dormant or reviving:
		return &"crouch"
	return super._anim_action()


## 박치기 전조 동안 고개를 숙이고, 먹는 동안 항아리(병)를 입으로 든다.
func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null or _attack == null or state != State.ATTACK:
		return
	if _attack.id == HEADBUTT_ID:
		var bow := 1.0 if _attack_phase != AttackPhase.RECOVERY else 0.4
		_rig.rot(&"spine", Vector3(-0.35 * bow, 0, 0))
		_rig.rot(&"neck", Vector3(-0.5 * bow, 0, 0))
		_rig.rot(&"head", Vector3(-0.45 * bow, 0, 0))
	elif _attack.id == FEAST_ID:
		var t := 1.0 if _attack_phase != AttackPhase.WINDUP else clampf(1.0 - _attack_timer / maxf(_attack.windup, 0.01), 0.0, 1.0)
		_rig.rot(&"head", Vector3(0.45 * t, 0, 0))
		for sn: String in ["l", "r"]:
			_rig.rot(StringName("arm_upper_" + sn), Vector3(-1.3 * t, 0, 0))
			_rig.rot(StringName("arm_lower_" + sn), Vector3(-0.9 * t, 0, 0))


func _process_dead(delta: float) -> void:
	_dead_time += delta
	if _visual:
		_visual.rotation.x = lerpf(0.0, 1.2, smoothstep(0.0, 1.2, _dead_time))
		_visual.position.y = -maxf(_dead_time - 8.0, 0.0) * 0.4
	if _dead_time > 14.0:
		queue_free()
