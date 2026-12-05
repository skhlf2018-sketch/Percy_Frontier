class_name Sphinx
extends Enemy
## 스핑크스(세디아 보스, 기획서 §16): 사자 몸에 줄무늬 머릿수건, 금빛 날개, 이마의 보석.
## 스킬 「퀴즈타임」: 싸우는 동안 30초마다(퀴즈 시간은 세지 않는다) 수학 문제를 낸다(MathQuiz.Level.BOSS).
##  - 보기 셋 중 하나를 고른다: 숫자 키 1·2·3 또는 화면의 보기 버튼(마우스 클릭·터치). 제한 시간 10초(실제 시간).
##  - 퀴즈 동안의 공정성: 스핑크스는 공격을 멈추고 앉아서 기다리며 맞지도 않는다. 게임은 0.3배속으로 느려지고
##    (날아오던 것도 느려진다), 플레이어는 움직이고 피할 수 있지만 무기·스킬은 쓰지 않는다.
##  - 맞히면: 스핑크스가 크게 흔들려 6초 동안 정신을 잃고 이마의 보석(약점, 배율 2.8)이 드러난다. 공명 +30.
##  - 틀리거나 시간이 다 되면: 「수수께끼의 벌」 모래 번개(피할 수 없는 피해 26)와 3초 둔화.
##  - 문제는 단계마다 늘어난다: 1단계 두 자리 덧셈·뺄셈 → 2단계 구구단 곱셈 → 3단계 나눗셈.
## 퀴즈 말고도 세 단계 패턴이 있다:
##  - 1단계: 앞발 할퀴기(정면·패링 가능), 덮치기(패링 불가, 오벨리스크에 부딪히면 기절), 꼬리 채찍(옆·뒤에 있을 때만)
##  - 2단계(HP 65% 미만): 포효 뒤 날갯바람(밀쳐 내기)과 모래 구슬 세 발이 더해진다.
##  - 3단계(HP 30% 미만): 포효 뒤 이마의 보석에서 햇빛 광선(붉은 조준선 전조)이 더해지고 모든 전조가 짧아진다.
## 싸움터 밖으로 나간 상대는 쫓지 않는다(밖에서 쏘기만 하면 날개로 몸을 감싸 상처를 아물린다).

signal phase_changed(phase: int)
signal awakened
## 퀴즈를 냈다 / 퀴즈가 끝났다(테스트·연출용)
signal quiz_started(session: QuizSession)
signal quiz_finished(session: QuizSession)

const PHASE2_RATIO := 0.65
const PHASE3_RATIO := 0.30
const PHASE3_WINDUP_MULT := 0.85
const QUIZ_INTERVAL := 30.0
const QUIZ_LIMIT := 10.0
const DAZE_TIME := 6.0
const QUIZ_RESONANCE := 30.0
const PENALTY_DAMAGE := 26.0
const PENALTY_SNARE := 3.0
const TAIL_SAFE_FRONT_DEG := 50.0
const GUST_ANGLE_DEG := 70.0
const ORB_COUNT := 3
const ORB_SPREAD_DEG := 14.0
const HIDE_REGEN := 0.02
const HIDE_DELAY := 2.5

var phase: int = 1
## 석상처럼 엎드려 잠들어 있다(싸움터가 깨운다).
var dormant: bool = true
var arena_center := Vector3.ZERO
var arena_radius: float = 21.0
var fight_radius: float = 30.0
## 지금 낸 퀴즈(없으면 null)
var quiz: QuizSession = null
## 퀴즈를 낸 횟수·맞힌 횟수(이번 싸움)
var quizzes_asked: int = 0
var quizzes_solved: int = 0

var _gem: Hurtbox = null
var _gem_light: OmniLight3D = null
var _gem_glow: MeshInstance3D = null
var _glow_mat: StandardMaterial3D = null
var _quiz_clock: float = 0.0
var _pending_roar: bool = false
var _dazed: bool = false
var _sheltering: bool = false
var _outside_time: float = 0.0
var _arena_set: bool = false
var _wing_spread: float = 0.0
var _rng := RandomNumberGenerator.new()
var _barrier: MeshInstance3D = null
var _dead_time: float = 0.0


func _on_ready() -> void:
	_rng.randomize()
	for hb in find_children("GemHurtbox", "Hurtbox", true, false):
		_gem = hb
	if not _arena_set:
		arena_center = global_position


func set_arena(center: Vector3, floor_radius: float, fight_r: float) -> void:
	_arena_set = true
	arena_center = center
	arena_radius = floor_radius
	fight_radius = fight_r


func _on_body_built(rig_node: CreatureRig) -> void:
	# 몸통 충돌체는 가슴에 있으므로 앞으로 뻗은 머리에도 충돌체를 붙인다(오벨리스크에 머리가 박히도록).
	var cs := CollisionShape3D.new()
	cs.name = "HeadCollision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.7
	cap.height = 2.6
	cs.shape = cap
	cs.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 2.0, -1.6))
	add_child(cs)
	# 드러난 이마 보석의 빛
	_gem_glow = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.4
	_gem_glow.mesh = sm
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow_mat.albedo_color = Color(0.4, 0.85, 1.0, 0.0)
	_gem_glow.material_override = _glow_mat
	_gem_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gem_glow.visible = false
	rig_node.attach_socket(&"gem", _gem_glow)
	_gem_light = OmniLight3D.new()
	_gem_light.light_color = Color(0.45, 0.85, 1.0)
	_gem_light.omni_range = 5.0
	_gem_light.light_energy = 0.0
	_gem_light.shadow_enabled = false
	_gem_glow.add_child(_gem_light)
	# 퀴즈 동안 두르는 금빛 결계(맞지 않는다는 표시)
	_barrier = MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 3.4
	bs.height = 5.2
	_barrier.mesh = bs
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.albedo_color = Color(1.0, 0.78, 0.3, 0.12)
	_barrier.material_override = bm
	_barrier.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_barrier.position = Vector3(0, 2.0, -0.4)
	_barrier.visible = false
	add_child(_barrier)


# --- 공개 조회 ---

func shows_overhead_health() -> bool:
	return false


func marker_position() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"head") + Vector3.UP * 1.6
	return super.marker_position()


func is_quizzing() -> bool:
	return quiz != null and quiz.is_open()


func gem_exposed() -> bool:
	return _gem != null and _gem.is_enabled()


## 다음 퀴즈타임까지 남은 싸움 시간(초)
func quiz_time_left() -> float:
	return maxf(0.0, QUIZ_INTERVAL - _quiz_clock)


func telegraph_info() -> Dictionary:
	if _attack and (_attack.id == &"roar" or _attack.id == &"quiz_time"):
		return {}
	return super.telegraph_info()


## 싸움터가 깨운다: 석상 같던 몸을 일으켜 포효한다.
func awaken(p: Player) -> void:
	if not dormant or state == State.DEAD:
		return
	dormant = false
	_quiz_clock = 0.0
	_pending_roar = true
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * 3.0, 3.0, 1.25)
	awakened.emit()
	if p:
		alert(p)


## 싸움을 처음으로 되돌린다(상대가 떠났거나 쓰러졌을 때, 휴식했을 때).
func reset_fight() -> void:
	if state == State.DEAD:
		return
	_cancel_quiz()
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
	_dazed = false
	_sheltering = false
	_quiz_clock = 0.0
	quizzes_asked = 0
	quizzes_solved = 0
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
	_cancel_quiz()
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
	if not dormant and not is_quizzing() and state != State.IDLE:
		_quiz_clock += delta
	var exposed := (state == State.STUNNED or state == State.STAGGER) \
		or (state == State.ATTACK and _attack != null and _attack.id == &"roar")
	if _gem and _gem.is_enabled() != exposed:
		_gem.set_enabled(exposed)
	if _gem_glow:
		_gem_glow.visible = exposed
		if exposed:
			_glow_mat.albedo_color.a = 0.3 + 0.2 * sin(_clock * 9.0)
			_gem_light.light_energy = 2.0
	if _barrier:
		_barrier.visible = is_quizzing()
	if state != State.STUNNED:
		_dazed = false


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
		GameEvents.notify("%s이(가) 날개로 몸을 감싸 상처를 아물린다 — 뜰 안으로 들어가라" % data.display_name,
			GameEvents.NoticeKind.INFO)
		return
	if _pending_roar:
		_pending_roar = false
		_force_attack(&"roar")
		return
	# 퀴즈타임: 30초마다. 상대가 다른 퀴즈에 답하고 있으면 끝날 때까지 기다린다.
	if _quiz_clock >= QUIZ_INTERVAL and not target.is_answering_quiz():
		_force_attack(&"quiz_time")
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


# --- 단계 ---

func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	super._apply_damage(amount, info, zone)
	if state == State.DEAD:
		return
	var r := health_ratio()
	var want := 3 if r < PHASE3_RATIO else (2 if r < PHASE2_RATIO else 1)
	if want > phase:
		phase = want
		_pending_roar = true
		phase_changed.emit(phase)


func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if dormant:
		if info.is_from_player() and info.attacker is Player:
			awaken(info.attacker)
		return null
	# 퀴즈 동안은 금빛 결계 안에 있다(맞지 않는다).
	if is_quizzing():
		return null
	return super.receive_hit(info, hurtbox)


# --- 퀴즈타임 ---

func _start_quiz() -> void:
	if target == null or not target.alive:
		return
	var p := MathQuiz.make(MathQuiz.Level.BOSS, _rng, phase)
	var session := QuizSession.create(p, QUIZ_LIMIT, "퀴즈타임!", self)
	if not target.pose_quiz(session):
		return
	quiz = session
	quizzes_asked += 1
	session.resolved.connect(_on_quiz_resolved)
	Sfx.play_at(&"boss_sting", global_position + Vector3.UP * 3.0, 0.0, 1.2)
	quiz_started.emit(session)


func _on_quiz_resolved(session: QuizSession) -> void:
	if session != quiz:
		return
	quiz = null
	_quiz_clock = 0.0
	if state == State.DEAD:
		quiz_finished.emit(session)
		return
	if _attack and _attack.id == &"quiz_time":
		_end_attack(true)
	match session.outcome:
		QuizSession.Outcome.CORRECT:
			quizzes_solved += 1
			_daze()
		QuizSession.Outcome.WRONG, QuizSession.Outcome.TIMEOUT:
			_riddle_penalty()
	quiz_finished.emit(session)


## 정답: 크게 흔들려 정신을 잃고 이마의 보석이 드러난다.
func _daze() -> void:
	_dazed = true
	_state_timer = DAZE_TIME
	_set_state(State.STUNNED)
	poise = data.poise
	Sfx.play_at(&"wall_crash", global_position + Vector3.UP * 3.0, 3.0, 0.6)
	var p := _find_player()
	if p:
		p.stats.add_resonance(QUIZ_RESONANCE * GameState.progress.resonance_gain_mult())
		p.camera_rig.add_trauma(0.25)
	GameEvents.notify("정답! %s이(가) 크게 흔들린다 — 이마의 보석을 노려라" % data.display_name, GameEvents.NoticeKind.INFO)


## 오답·시간 초과: 「수수께끼의 벌」 모래 번개(피할 수 없는 피해)와 잠깐의 둔화
func _riddle_penalty() -> void:
	var p := _find_player()
	if p == null or not p.alive:
		return
	var at := p.global_position
	CombatFx.tracer(self, at + Vector3.UP * 14.0, at, Color(1.0, 0.85, 0.45), 0.12, 0.35)
	CombatFx.explosion(self, at + Vector3.UP * 0.4, 2.0, Color(1.0, 0.82, 0.45))
	Sfx.play_at(&"shock", at, 2.0, 0.8)
	var amount := PENALTY_DAMAGE * float(Settings.difficulty_params().damage_taken)
	p.stats.take_damage(amount)
	p.status.apply_snare(PENALTY_SNARE, 0.5)
	p.camera_rig.add_trauma(0.4)
	GameEvents.player_damaged.emit(amount, global_position, false)
	GameEvents.notify("틀렸다! 수수께끼의 벌 — 모래 번개가 내리친다", GameEvents.NoticeKind.WARNING)


func _cancel_quiz() -> void:
	if quiz:
		var q := quiz
		quiz = null
		q.cancel()


# --- 공격 ---

func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"roar", &"quiz_time":
			return false
		&"claw_swipe":
			return ang <= 50.0
		&"pounce":
			return ang <= 30.0
		&"tail_whip":
			return ang >= 70.0
		&"sand_orbs":
			return phase >= 2 and ang <= 60.0
		&"wing_gust":
			return phase >= 2 and ang <= GUST_ANGLE_DEG
		&"sun_beam":
			return phase >= 3 and ang <= 40.0
	return true


func _force_attack(id: StringName) -> void:
	for a in data.attacks:
		if a.id == id:
			_start_attack(a)
			return


func _start_attack(a: EnemyAttackData) -> void:
	super._start_attack(a)
	if phase >= 3 and a.id != &"roar" and a.id != &"quiz_time":
		_attack_timer *= PHASE3_WINDUP_MULT


func _on_attack_windup(a: EnemyAttackData) -> void:
	var at := global_position + Vector3.UP * eye_height
	match a.id:
		&"pounce":
			Sfx.play_at(&"charger_roar", at, 2.0, 0.7)
		&"quiz_time":
			Sfx.play_at(&"heal_chime", at, 4.0, 0.8)
			GameEvents.notify("%s: 「퀴즈 타임!」" % data.display_name, GameEvents.NoticeKind.WARNING)
		&"roar":
			Sfx.play_at(&"predator_growl", at, 2.0, 0.8)
		&"wing_gust":
			Sfx.play_at(&"frost_mist", at, 2.0, 0.7)
		&"sand_orbs":
			Sfx.play_at(&"spit_charge", at, 2.0, 0.7)


func _on_attack_active(a: EnemyAttackData) -> void:
	match a.id:
		&"roar":
			_roar()
		&"quiz_time":
			_start_quiz()
		&"wing_gust":
			_gust(a)


func _process_attack(delta: float) -> void:
	# 답을 기다리는 동안은 앉아서 바라본다(공격하지 않는다).
	if _attack and _attack.id == &"quiz_time" and _attack_phase == AttackPhase.ACTIVE and is_quizzing():
		_stop(delta)
		if target:
			_face_toward(target.global_position, delta)
		return
	super._process_attack(delta)


func _roar() -> void:
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * eye_height, 4.0, 1.2)
	var p := _find_player()
	if p and p.global_position.distance_to(global_position) < 40.0:
		p.camera_rig.add_trauma(0.3)
	Hearing.emit(get_tree(), global_position, 40.0, self, Hearing.Kind.IMPACT)
	match phase:
		2:
			GameEvents.notify("%s이(가) 날개를 편다 — 날갯바람과 모래 구슬" % data.display_name, GameEvents.NoticeKind.WARNING)
		3:
			GameEvents.notify("%s의 이마가 타오른다 — 붉은 조준선이 멎으면 햇빛 광선" % data.display_name, GameEvents.NoticeKind.WARNING)


## 날갯바람: 앞쪽 넓은 범위의 상대를 멀리 밀쳐 낸다(패링 불가, 회피로 피한다).
func _gust(a: EnemyAttackData) -> void:
	CombatFx.ring(self, global_position + Vector3.UP * 0.3, a.max_range, Color(0.95, 0.85, 0.6), 0.5)
	var p := _find_player()
	if p == null or not p.alive:
		return
	var to := p.global_position - global_position
	to.y = 0.0
	if to.length() > a.max_range + Player.RADIUS or facing_angle_to(p.global_position) > GUST_ANGLE_DEG:
		return
	var info := DamageInfo.create(a.damage, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = false
	info.knockback = a.knockback
	info.direction = to.normalized() if to.length_squared() > 0.001 else -global_basis.z
	info.hit_position = global_position
	p.receive_area_damage(info)


## 꼬리 채찍: 둘레를 쓸지만 머리 쪽 앞은 비워 둔다. 나머지 공격은 기본 판정.
func _try_hit_target(a: EnemyAttackData) -> bool:
	if a.id != &"tail_whip":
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
	info.direction = to.normalized() if to.length_squared() > 0.0001 else global_basis.z
	info.hit_position = global_position
	target.receive_enemy_attack(info)
	return true


func _fire_projectile(a: EnemyAttackData) -> void:
	_fire_projectile_fan(a, ORB_COUNT, ORB_SPREAD_DEG)


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"head") + Vector3.UP * 0.4
	return super._projectile_origin()


func _projectile_color() -> Color:
	return Color(0.95, 0.78, 0.45)


func _projectile_size() -> float:
	return 1.8


func _projectile_blast_sound() -> StringName:
	return &"mud_spit"


## 햇빛 광선은 이마의 보석에서 나간다.
func muzzle_position() -> Vector3:
	if _gem_glow and is_instance_valid(_gem_glow):
		return _gem_glow.global_position
	return super.muzzle_position()


func _shot_sound() -> StringName:
	return &"shot_energy"


# --- 부딪혀 기절 ---

func _crash(stun_time: float) -> void:
	super._crash(stun_time)
	var p := _find_player()
	if p and p.global_position.distance_to(global_position) < 20.0:
		p.camera_rig.add_trauma(0.3)
	GameEvents.notify("%s이(가) 오벨리스크에 부딪혀 정신을 잃었다 — 이마의 보석을 노려라" % data.display_name,
		GameEvents.NoticeKind.INFO)


# --- 동작 ---

func _anim_action() -> StringName:
	if dormant:
		return &"hide"
	if state == State.ATTACK and _attack:
		match _attack.id:
			&"roar", &"quiz_time":
				return &"howl"
			&"wing_gust":
				return &"howl" if _attack_phase == AttackPhase.WINDUP else &"strike"
			&"sun_beam":
				return &"windup"
	if _sheltering:
		return &"crouch"
	return super._anim_action()


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	var want := 0.0
	if state == State.ATTACK and _attack and _attack.id in [&"roar", &"wing_gust", &"quiz_time"]:
		want = 1.0
	if _sheltering:
		want = -0.3
	_wing_spread = move_toward(_wing_spread, want, delta * 3.0)
	var flap := sin(_clock * 9.0) * 0.25 * (1.0 if state == State.ATTACK and _attack and _attack.id == &"wing_gust" else 0.0)
	_rig.rot(&"wing_l", Vector3(0, 0, -0.9 * _wing_spread - flap))
	_rig.rot(&"wing_r", Vector3(0, 0, 0.9 * _wing_spread + flap))


func _die(info: DamageInfo, zone: int) -> void:
	_cancel_quiz()
	super._die(info, zone)
	if _gem_glow:
		_gem_glow.visible = false
	if _barrier:
		_barrier.visible = false


func _process_dead(delta: float) -> void:
	_dead_time += delta
	if not is_on_floor() and _dead_time < 3.0:
		velocity.y -= GRAVITY * delta
		move_and_slide()
	if _visual:
		var tilt := lerpf(0.0, 1.2, smoothstep(0.0, 1.6, _dead_time))
		_visual.rotation.z = tilt
		_visual.position.y = -maxf(_dead_time - 12.0, 0.0) * 0.25
	if _dead_time > 20.0:
		queue_free()
