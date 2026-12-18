class_name Player
extends CharacterBody3D
## 1인칭 플레이어(기획서 §7 조작, §8.2 자원, §19.1 사망).
## 이동·시야·회피·앉기·난간 넘기, 자원과 상태이상, 치유 스킬의 시전 동작, 적 공격 수신, 사망과 부활을 맡는다.
## 무기는 WeaponManager, 몬스터 스킬은 SkillCaster가 담당한다.

signal interaction_changed(target: Interactable)
signal died
signal respawned
## 공격이 닿기 직전에 회피했다(간발의 회피). 반격 기회가 열린다.
signal perfect_evaded(enemy: Node)
## 공중에서 땅에 내려섰다(낙하 속도 m/s)
signal landed(fall_speed: float)
## 몬스터가 이 플레이어에게 퀴즈를 냈다 / 퀴즈가 끝났다(답함·시간 초과·취소)
signal quiz_posed(session: QuizSession)
signal quiz_closed(session: QuizSession)
## 벽 속·땅 밑에 끼어 가까운 빈자리로 꺼내졌다(어디서 → 어디로)
signal unstuck(from: Vector3, to: Vector3)

const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.1
const STAND_EYE := 1.62
const CROUCH_EYE := 0.98
const RADIUS := 0.35

const WALK_SPEED := 5.2
const SPRINT_SPEED := 8.2
const CROUCH_SPEED := 2.6
const GROUND_ACCEL := 48.0
const AIR_ACCEL := 10.0
const GRAVITY := 19.0
const JUMP_VELOCITY := 6.3
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.12
const SPRINT_DRAIN := 11.0

const DODGE_DISTANCE := 5.5
const DODGE_TIME := 0.24
const DODGE_IFRAMES := 0.22
const DODGE_COST := 22.0
const DODGE_COOLDOWN := 0.35

## 원작식 기동(샹그릴라 프론티어처럼 빠르게 파고드는 전투를 위한 이동 기술)
## 공중 도약: 공중에서 한 번 더 뛴다.
const AIR_STEPS := 1
const AIR_STEP_VELOCITY := 6.2
const AIR_STEP_COST := 14.0
## 벽 차기: 공중에서 벽·나무·바위에 닿은 채 점프하면 반대쪽으로 튀어 오른다.
const WALL_KICK_UP := 6.4
const WALL_KICK_PUSH := 6.8
const WALL_KICK_COST := 10.0
const WALL_CONTACT_GRACE := 0.18
## 미끄러지기: 달리다가 앉기
const SLIDE_SPEED := 11.0
const SLIDE_TIME := 0.62
const SLIDE_COST := 10.0
## 간발의 회피: 회피를 시작한 직후 이 시간 안에 공격이 닿으면 발동한다.
const PERFECT_DODGE_WINDOW := 0.15
const PERFECT_SLOW_SCALE := 0.3
const PERFECT_SLOW_TIME := 0.45
const PERFECT_RESONANCE := 18.0
## 간발의 회피 뒤 반격 기회(근접 피해와 경직이 커진다)
const COUNTER_WINDOW := 1.5

const MANTLE_MIN_HEIGHT := 0.45
const MANTLE_MAX_HEIGHT := 1.4
const MANTLE_TIME := 0.32

const INTERACT_RANGE := 3.0
const MAX_PITCH := deg_to_rad(86.0)
## 원거리 적의 동시 공격 수(근접 동시 공격 수는 난이도를 따른다)
const MAX_RANGED_ATTACKERS := 2
## 이 시간 동안 교전 신호가 없으면 전투가 끝난 것으로 본다
const COMBAT_LINGER := 5.0
## 퀴즈가 떠 있는 동안의 게임 속도(생각할 시간: 다른 몬스터와 날아오는 것도 느려진다)
const QUIZ_TIME_SCALE := 0.3

## 벽 끼임 막기(사장님이 찾은 버그: 피라미드·나무에 붙어 도약하면 몸이 벽 속에 끼고, 적의 공격이 벽에 막혀 무적이 되던 것).
## 원인: 적은 플레이어와 부딪치지 않고 플레이어만 적과 부딪친다. 적 몸통이 등에 붙거나 겹친 채 벽 쪽으로 도약·회피하면
## 물리 엔진(Jolt)이 적과 벽 사이에 낀 몸을 벽 속으로 밀어 넣고(0.3~0.5m), 멈춘 뒤에는 꺼내 주지 않았다.
## 몸을 이만큼(m) 줄여도 벽·땅과 겹치면 "벽 속에 들어갔다"고 본다. 그보다 얕은 닿음은 물리 엔진이 스스로 푼다.
const EMBED_TOLERANCE := 0.1
## 벽 속(또는 땅 밑)에 이만큼 연달아 있으면 가까운 빈자리로 꺼낸다(물리 프레임).
const STUCK_FRAMES := 3
## 움직임이 이만큼 연달아 되돌려지면(벽 속으로만 밀린다) 가까운 빈자리로 꺼낸다(물리 프레임).
const REVERT_FRAMES := 20
## 적 몸통과 이만큼(m) 넘게 겹치면 그 적과는 부딪치지 않는다(겹친 적이 플레이어를 벽 속으로 밀어 넣지 못하게).
const ENEMY_OVERLAP_IGNORE := 0.03
## 마지막으로 안전하게 서 있던 자리가 이보다 가까우면 그리로 꺼낸다. 멀면 둘레의 빈자리를 찾는다(m).
const SAFE_RETURN_RANGE := 8.0
## 한 물리 프레임에 이보다 멀리 옮겨졌으면 순간 이동(부활·지역 이동·불러오기)으로 본다(m).
const TELEPORT_DISTANCE := 3.0
## 머리 위 이 거리 안에 땅(높이 지도)의 아랫면이 보이면 땅 밑에 빠진 것이다(m).
const UNDERGROUND_PROBE := 8.0
## 떨어지는 중 발밑 이 거리 안에 아무것도 없는 프레임이 이만큼 이어지면(세계 밖·땅 밑으로 빠졌다) 안전한 자리로 되돌린다.
const VOID_PROBE := 400.0
const VOID_FRAMES := 20

@onready var head: Node3D = $Head
@onready var camera_rig: CameraRig = $Head/CameraRig
@onready var camera: Camera3D = $Head/CameraRig/Camera3D
@onready var weapons: WeaponManager = $Head/CameraRig/Camera3D/WeaponManager
@onready var skills: SkillCaster = $SkillCaster
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
## 1인칭 몸(아래를 보면 보이는 가슴·다리·발, 땅에 지는 그림자). 보이는 것만 맡는다.
var fp_body: FirstPersonBody

var stats := PlayerStats.new()
var status := StatusEffects.new()
var ammo := AmmoInventory.new()
## 8지역 보스 「오류」가 훔쳐 간 버튼(총 쏘기·정조준·가방 열기만, StolenButtons). 게임이 돌아가는 동안만 시간이 줄어든다.
var stolen_buttons := StolenButtons.new()
var _stolen_notice: float = 0.0

var yaw: float = 0.0
var pitch: float = 0.0
var alive: bool = true
## 메뉴가 열려 있거나 연출 중이면 false
var input_enabled: bool = true
## 이야기 연출(식시티 유령 연출 등) 동안 조작을 막고 다치지 않게 한다(GochuGhostFall).
var story_lock: bool = false
## 체력이 0이 될 피해를 받기 직전에 부른다(attacker: 때린 적, 지속 피해면 null). true를 돌려주면 그 피해를 받지 않는다(죽지 않는다).
## 세비(7지역)에서 교도관에게 쓰러질 뻔하면 죽지 않고 붙잡혀 감방으로 끌려가는 데 쓴다(PrisonWorld).
var death_rescue: Callable = Callable()
var crouching: bool = false
var sprinting: bool = false
var interaction_target: Interactable = null

var _eye_height: float = STAND_EYE
var _crouch_toggled: bool = false
var _sprint_toggled: bool = false
var _jump_buffer: float = 0.0
var _coyote: float = 0.0
var _was_on_floor: bool = true
var _fall_speed: float = 0.0
var _stride: float = 0.0

var _forced_velocity := Vector3.ZERO
var _forced_time: float = 0.0
var _iframes: float = 0.0
var _dodge_cooldown: float = 0.0
var _knockback_immune: float = 0.0
var _move_lock: float = 0.0
## 사격·조준 직후 달리기를 잠시 막는 시간
var _sprint_lock: float = 0.0

var _air_steps_left: int = AIR_STEPS
var _wall_normal := Vector3.ZERO
var _wall_contact: float = 0.0
var _wall_kick_cooldown: float = 0.0
var sliding: bool = false
var _slide_left: float = 0.0
var _slide_dir := Vector3.ZERO
var _dodge_started: float = -100.0
## 지금까지 구르기를 시작한 횟수(8지역 보스 「오류」의 훔치기 전조가 시작된 뒤 굴렀는지 센다)
var dodge_count: int = 0
var _counter_until: float = -100.0

var _mantling: bool = false
var _mantle_from := Vector3.ZERO
var _mantle_to := Vector3.ZERO
var _mantle_t: float = 0.0

## 성장(능력치)에 따른 이동 속도·회피 거리 배율
var _speed_mult: float = 1.0
var _dodge_mult: float = 1.0

var _recoil_pool := Vector2.ZERO
var _recoil_recovery: float = 7.0

var _heals: Array[Dictionary] = []
var _heal_busy: float = 0.0
var _last_combat: float = -100.0
var _clock: float = 0.0
var _tokens: Dictionary = {
	EnemyAttackData.TokenGroup.MELEE: [],
	EnemyAttackData.TokenGroup.RANGED: [],
}
var _capsule: CapsuleShape3D
## 지금 답하고 있는 퀴즈(없으면 null)
var quiz: QuizSession = null
## 스킬 「가시 갑옷」: 남은 시간과 그 스킬(근접으로 때린 적에게 되돌린다)
var thorns_left: float = 0.0
var thorns_skill: SkillData = null
## 스킬 「모래 숨기」: 땅속에 숨어 있는 남은 시간(무적, 적의 눈에 보이지 않음)
var _burrow_left: float = 0.0
## 스킬 「패리」: 받아치기 자세가 끝나는 시각(_clock 기준). 이때까지 들어온 보스가 아닌 적의 공격을 받아친다.
var _parry_until: float = -100.0
## 치유 스킬 「부활」의 버팀: 이 시각(_clock 기준)까지 쓰러질 피해를 한 번 HP 1로 버틴다.
var _last_stand_until: float = -100.0

## 벽 끼임 막기: 마지막으로 벽 밖·땅 위에 안전하게 서 있던 자리(없으면 INF), 지난 물리 프레임이 끝난 자리
var _safe_position := Vector3.INF
var _last_end_position := Vector3.INF
var _stuck_frames: int = 0
var _revert_frames: int = 0
var _void_frames: int = 0
## 몸이 겹쳐 있어 부딪치지 않게 해 둔 적 몸통(겹침이 풀리면 다시 부딪친다)
var _ghost_bodies: Dictionary = {}
var _embed_shape := CapsuleShape3D.new()
var _ghost_shape := CapsuleShape3D.new()


func _ready() -> void:
	add_to_group(&"player")
	collision_layer = CombatLayers.PLAYER
	collision_mask = CombatLayers.WORLD | CombatLayers.ENEMY
	head.top_level = true
	head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_capsule = collision_shape.shape.duplicate()
	collision_shape.shape = _capsule
	_set_collision_height(STAND_HEIGHT)
	camera.make_current()
	stats.died.connect(_on_died)
	# 상태이상은 플레이어 규칙(사장님 결정: 걸려 있는 동안 꾸준히 피해, 저절로 풀림, 그 피해로 쓰러질 수 있다)
	status.player_rules = true
	status.max_hp = stats.max_hp
	status.dot_ticked.connect(_on_status_dot)
	weapons.setup(self)
	skills.setup(self)
	fp_body = FirstPersonBody.new()
	add_child(fp_body)
	fp_body.setup(self)
	yaw = global_rotation.y
	_update_head()
	GameState.progress.stats_changed.connect(_apply_progress)
	_apply_progress()


## 레벨·능력치를 자원 최대치와 이동에 반영한다. 최대치가 늘면 늘어난 만큼 현재 값도 채운다.
func _apply_progress() -> void:
	var pr := GameState.progress
	var hp_gain := pr.max_hp() - stats.max_hp
	var stamina_gain := pr.max_stamina() - stats.max_stamina
	stats.max_hp = pr.max_hp()
	stats.max_stamina = pr.max_stamina()
	stats.max_resonance = pr.max_resonance()
	status.max_hp = stats.max_hp
	if alive:
		stats.hp = clampf(stats.hp + maxf(hp_gain, 0.0), 0.0, stats.max_hp)
		stats.stamina = clampf(stats.stamina + maxf(stamina_gain, 0.0), 0.0, stats.max_stamina)
	stats.resonance = minf(stats.resonance, stats.max_resonance)
	stats.stamina_regen_rate = PlayerStats.BASE_STAMINA_REGEN * pr.stamina_regen_mult()
	_speed_mult = pr.move_speed_mult()
	_dodge_mult = pr.dodge_distance_mult()
	stats.changed.emit()


# --- 입력 ---

## 퀴즈가 떠 있으면 1·2·3(무기 교체 키와 숫자 키)은 무기 교체 대신 보기를 고른다.
## _input은 화면 버튼과 _unhandled_input보다 먼저 오므로 무기 관리자는 이 키를 받지 못한다.
func _input(event: InputEvent) -> void:
	if not is_answering_quiz() or not alive:
		return
	var index := quiz_choice_for(event)
	if index >= 0:
		get_viewport().set_input_as_handled()
		answer_quiz(index)


## 입력이 퀴즈 보기 몇 번을 고르는지(아니면 -1): 무기 교체 키(기본 1·2·3)와 숫자 키 1·2·3·숫자판 1·2·3
static func quiz_choice_for(event: InputEvent) -> int:
	if event == null or not event.is_pressed() or event.is_echo():
		return -1
	for i in 3:
		if event.is_action_pressed(StringName("weapon_%d" % (i + 1))):
			return i
	if event is InputEventKey:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_NONE:
			k = (event as InputEventKey).keycode
		for i in 3:
			if k == KEY_1 + i or k == KEY_KP_1 + i:
				return i
	return -1


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or not alive:
		return
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_look(event.screen_relative)
		return
	if event.is_action_pressed(&"jump"):
		_jump_buffer = JUMP_BUFFER
	elif event.is_action_pressed(&"dodge"):
		try_dodge()
	elif event.is_action_pressed(&"crouch"):
		if sprinting and try_slide():
			if Settings.get_value(&"crouch_toggle"):
				_crouch_toggled = true
		elif Settings.get_value(&"crouch_toggle"):
			_crouch_toggled = not _crouch_toggled
	elif event.is_action_pressed(&"sprint"):
		if Settings.get_value(&"sprint_toggle"):
			_sprint_toggled = not _sprint_toggled
			if _sprint_toggled:
				_crouch_toggled = false
	elif event.is_action_pressed(&"interact"):
		try_interact()
	elif event.is_action_pressed(&"consumable_1"):
		# 키 8: 치유 스킬(사장님 결정: 예전 「봉합」 칸). 키 9(예전 「정화」)는 비워 둔다.
		skills.cast_heal()


func _look(relative: Vector2) -> void:
	var s := Settings.look_rad_per_pixel(weapons.is_aiming())
	var invert := -1.0 if Settings.get_value(&"invert_y") else 1.0
	yaw = wrapf(yaw - relative.x * s, -PI, PI)
	pitch = clampf(pitch - relative.y * s * invert, -MAX_PITCH, MAX_PITCH)
	weapons.add_sway(relative)


## 반동(도). 일부는 시간이 지나며 원래 조준점으로 돌아온다.
func add_recoil(pitch_deg: float, yaw_deg: float, return_ratio: float, recovery: float) -> void:
	var p := deg_to_rad(pitch_deg)
	var y := deg_to_rad(yaw_deg)
	pitch = clampf(pitch + p, -MAX_PITCH, MAX_PITCH)
	yaw += y
	_recoil_pool += Vector2(p, y) * return_ratio
	_recoil_recovery = recovery


# --- 상태 조회 ---

func can_act() -> bool:
	return alive and input_enabled and not _mantling and not status.is_frozen()


func is_invulnerable() -> bool:
	return _iframes > 0.0 or story_lock


## 치유 스킬 시전 동작 중(그동안 사격·회피·점프를 못 하고 느리게 걷는다)
func is_busy_healing() -> bool:
	return _heal_busy > 0.0


# --- 퀴즈(습힝킁승·스핑크스) ---

## 퀴즈를 받는다. 이미 다른 퀴즈에 답하는 중이거나 쓰러져 있으면 받지 않는다(false).
## 퀴즈가 떠 있는 동안: 게임이 느려지고, 무기·스킬은 쓰지 않으며(1·2·3은 답), 움직임과 회피는 그대로다.
func pose_quiz(session: QuizSession) -> bool:
	if session == null or not session.is_open() or not alive or is_answering_quiz():
		return false
	quiz = session
	session.resolved.connect(_on_quiz_resolved, CONNECT_ONE_SHOT)
	weapons.release_trigger()
	weapons.set_aim_held(false)
	TimeFx.hold(&"quiz", QUIZ_TIME_SCALE)
	quiz_posed.emit(session)
	return true


## 보기를 고른다(0..2). 퀴즈가 없으면 false.
func answer_quiz(index: int) -> bool:
	if not is_answering_quiz():
		return false
	return quiz.answer(index)


func is_answering_quiz() -> bool:
	return quiz != null and quiz.is_open()


## 상도 벌도 없이 퀴즈를 닫는다(쓰러짐, 부활, 지역 이동).
func cancel_quiz() -> void:
	if quiz:
		quiz.cancel()


func _on_quiz_resolved(session: QuizSession) -> void:
	TimeFx.release(&"quiz")
	if quiz == session:
		quiz = null
	quiz_closed.emit(session)


## 스킬 「모래 숨기」: duration 동안 땅속에 숨는다(무적, 적의 눈에 보이지 않음, 조금 빠르다).
func start_burrow(duration: float) -> void:
	_burrow_left = maxf(_burrow_left, duration)
	_iframes = maxf(_iframes, duration)


func is_burrowed() -> bool:
	return _burrow_left > 0.0


## 적의 눈에 보이지 않는지(땅속에 숨어 있다)
func is_concealed() -> bool:
	return is_burrowed()


## 이 플레이어(캐릭터)가 그 보스를 쓰러뜨린 기록이 있는지. 보스 포탈이 보이고 탈 수 있는지를 여기서 묻는다.
## 지금은 싱글플레이라 이 캐릭터의 저장 기록(GameState)을 본다. 멀티플레이가 되면 플레이어마다의 기록을 보면 된다.
func has_defeated_boss(boss_id: StringName) -> bool:
	return GameState.boss_defeated(boss_id)


## 드롭·처치 기록의 주인 id. 지금은 싱글플레이라 캐릭터 하나뿐이다(멀티플레이가 되면 접속한 플레이어마다 다른 id).
func loot_owner_id() -> StringName:
	return &"local"


## 지금 눈높이(발밑 기준, 웅크리면 낮아진다). 1인칭 몸이 목 자리를 맞추는 데 쓴다.
func eye_height() -> float:
	return _eye_height


## 난간을 넘는 중인지
func is_mantling() -> bool:
	return _mantling


func move_ratio() -> float:
	return clampf(Vector2(velocity.x, velocity.z).length() / SPRINT_SPEED, 0.0, 1.0)


func look_basis() -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)


## 사격·근접 판정의 기준. 렌더링용 카메라(보간)와 달리 현재 물리 위치를 쓴다.
func get_aim_transform() -> Transform3D:
	return Transform3D(look_basis(), global_position + Vector3.UP * _eye_height)


func get_eye_position() -> Vector3:
	return global_position + Vector3.UP * _eye_height


func get_chest_position() -> Vector3:
	return global_position + Vector3.UP * (_eye_height * 0.72)


func is_in_combat() -> bool:
	return _clock - _last_combat < COMBAT_LINGER


func mark_combat() -> void:
	_last_combat = _clock


# --- 물리 프레임 ---

func _physics_process(delta: float) -> void:
	_clock += delta
	_tick_stolen_buttons(delta)
	if not alive:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	stats.tick(delta)
	_tick_timers(delta)
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var dot := status.tick(delta, horizontal_speed > 0.5 and is_on_floor())
	if dot > 0.0:
		_take_raw_damage(dot)
	_tick_heals(delta)
	if not alive:
		return
	if _mantling:
		_process_mantle(delta)
		_last_end_position = global_position
		return
	_guard_before_move()
	_update_crouch(delta)
	var input_dir := Vector2.ZERO
	if can_act():
		input_dir = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	_update_sprint(input_dir, delta)
	_apply_movement(input_dir, delta)
	_apply_jump()
	var pre_velocity_y := velocity.y
	var pre_move := global_position
	move_and_slide()
	_guard_after_move(pre_move)
	_after_move(pre_velocity_y, delta)
	_update_interaction()
	_update_recoil_return(delta)
	_prune_tokens()


func _tick_timers(delta: float) -> void:
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
	_wall_contact = maxf(0.0, _wall_contact - delta)
	_wall_kick_cooldown = maxf(0.0, _wall_kick_cooldown - delta)
	_iframes = maxf(0.0, _iframes - delta)
	_dodge_cooldown = maxf(0.0, _dodge_cooldown - delta)
	_knockback_immune = maxf(0.0, _knockback_immune - delta)
	_move_lock = maxf(0.0, _move_lock - delta)
	_sprint_lock = maxf(0.0, _sprint_lock - delta)
	_heal_busy = maxf(0.0, _heal_busy - delta)
	thorns_left = maxf(0.0, thorns_left - delta)
	_burrow_left = maxf(0.0, _burrow_left - delta)
	if is_on_floor():
		_coyote = COYOTE_TIME
		_air_steps_left = AIR_STEPS
	else:
		_coyote = maxf(0.0, _coyote - delta)


func _update_crouch(delta: float) -> void:
	var want: bool
	if Settings.get_value(&"crouch_toggle"):
		want = _crouch_toggled
	else:
		want = can_act() and Input.is_action_pressed(&"crouch")
	if sprinting:
		want = false
	if sliding:
		want = true
	if want and not crouching:
		crouching = true
		_set_collision_height(CROUCH_HEIGHT)
	elif not want and crouching and _can_stand():
		crouching = false
		_crouch_toggled = false
		_set_collision_height(STAND_HEIGHT)
	var target_eye := CROUCH_EYE if crouching else STAND_EYE
	_eye_height = lerpf(_eye_height, target_eye, 1.0 - exp(-14.0 * delta))


func _set_collision_height(h: float) -> void:
	_capsule.radius = RADIUS
	_capsule.height = h
	collision_shape.position = Vector3(0, h * 0.5, 0)


func _can_stand() -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS - 0.03
	shape.height = STAND_HEIGHT - 0.08
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), global_position + Vector3.UP * (STAND_HEIGHT * 0.5 + 0.05))
	q.collision_mask = CombatLayers.WORLD
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _update_sprint(input_dir: Vector2, delta: float) -> void:
	var want: bool
	if Settings.get_value(&"sprint_toggle"):
		want = _sprint_toggled
		if input_dir.length() < 0.1:
			_sprint_toggled = false
	else:
		want = Input.is_action_pressed(&"sprint")
	var allowed := can_act() and input_dir.y < -0.3 and not stats.exhausted and _sprint_lock <= 0.0 \
		and not weapons.blocks_sprint() and not is_busy_healing()
	if want and allowed and crouching and not _can_stand():
		allowed = false
	sprinting = want and allowed
	if sprinting:
		stats.drain_stamina(SPRINT_DRAIN * delta)
		if stats.exhausted:
			sprinting = false
			_sprint_toggled = false


## 사격·조준·회피 등으로 달리기를 멈춘다. 잠시 동안은 달리기 키를 누르고 있어도 다시 달리지 않는다.
func cancel_sprint(lock_time: float = 0.35) -> void:
	sprinting = false
	_sprint_toggled = false
	_sprint_lock = maxf(_sprint_lock, lock_time)


func _target_speed() -> float:
	var speed := WALK_SPEED
	if sprinting:
		speed = SPRINT_SPEED
	elif crouching:
		speed = CROUCH_SPEED
	speed *= weapons.move_speed_multiplier() * _speed_mult
	if is_busy_healing():
		speed *= 0.6
	if is_burrowed():
		speed *= 1.3
	return speed * status.move_multiplier()


func _apply_movement(input_dir: Vector2, delta: float) -> void:
	if sliding:
		_process_slide(input_dir, delta)
		return
	if _forced_time > 0.0:
		_forced_time -= delta
		velocity.x = _forced_velocity.x
		velocity.z = _forced_velocity.z
		if _forced_velocity.y != 0.0:
			velocity.y = _forced_velocity.y
		if not is_on_floor():
			velocity.y -= GRAVITY * delta * 0.5
		return
	var wish := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0.0, input_dir.y)
	var target := wish * _target_speed()
	var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
	if _move_lock > 0.0:
		target = Vector3.ZERO
		accel = 6.0
	var hv := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, accel * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	if not is_on_floor():
		velocity.y -= GRAVITY * delta


func _apply_jump() -> void:
	if _jump_buffer <= 0.0 or not can_act():
		return
	if try_mantle():
		_jump_buffer = 0.0
		return
	if _coyote > 0.0 and not is_busy_healing():
		# 미끄러지다 뛰면 속도를 그대로 싣는다.
		if sliding:
			var slide_speed := _slide_speed()
			velocity.x = _slide_dir.x * slide_speed
			velocity.z = _slide_dir.z * slide_speed
			_end_slide()
		velocity.y = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0
		_air_steps_left = AIR_STEPS
		if crouching and _can_stand():
			crouching = false
			_crouch_toggled = false
			_set_collision_height(STAND_HEIGHT)
		return
	if is_on_floor() or is_busy_healing() or _forced_time > 0.0:
		return
	if _try_wall_kick() or _try_air_step():
		_jump_buffer = 0.0


## 공중 도약: 공중에서 한 번 더 뛴다. 입력한 방향으로 몸을 튼다.
func _try_air_step() -> bool:
	if _air_steps_left <= 0 or not stats.use_stamina(AIR_STEP_COST):
		return false
	_air_steps_left -= 1
	velocity.y = AIR_STEP_VELOCITY
	var input_dir := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var wish := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0.0, input_dir.y)
	if wish.length_squared() > 0.01:
		var hv := Vector3(velocity.x, 0.0, velocity.z)
		var speed := maxf(hv.length(), WALK_SPEED * 1.15 * _speed_mult)
		hv = hv.lerp(wish.normalized() * speed, 0.75)
		velocity.x = hv.x
		velocity.z = hv.z
	Sfx.play(&"air_step", -4.0)
	CombatFx.ring(self, global_position + Vector3.UP * 0.05, 0.7, Color(0.5, 0.9, 1.0), 0.3)
	Hearing.emit(get_tree(), global_position, 5.0, self, Hearing.Kind.FOOTSTEP)
	return true


## 벽 차기: 공중에서 막 닿은 벽을 박차고 튀어 오른다. 공중 도약 기회도 되돌려 받는다.
func _try_wall_kick() -> bool:
	if _wall_contact <= 0.0 or _wall_kick_cooldown > 0.0 or not stats.use_stamina(WALL_KICK_COST):
		return false
	var n := Vector3(_wall_normal.x, 0.0, _wall_normal.z).normalized()
	if n.length_squared() < 0.01:
		return false
	velocity = n * WALL_KICK_PUSH + Vector3.UP * WALL_KICK_UP
	_wall_contact = 0.0
	_wall_kick_cooldown = 0.25
	_air_steps_left = AIR_STEPS
	Sfx.play(&"wall_kick", -3.0)
	camera_rig.add_trauma(0.08)
	return true


# --- 미끄러지기 ---

## 달리다가 앉으면 미끄러진다. 미끄러지는 중에도 쏘고 벨 수 있다.
func try_slide() -> bool:
	if sliding or not is_on_floor() or not can_act() or is_busy_healing() or _forced_time > 0.0:
		return false
	if not stats.use_stamina(SLIDE_COST):
		return false
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	_slide_dir = hv.normalized() if hv.length() > 1.0 else -(Basis(Vector3.UP, yaw) * Vector3.BACK)
	sliding = true
	_slide_left = SLIDE_TIME
	cancel_sprint(0.2)
	crouching = true
	_set_collision_height(CROUCH_HEIGHT)
	Sfx.play(&"slide", -4.0)
	Hearing.emit(get_tree(), global_position, 7.0, self, Hearing.Kind.FOOTSTEP)
	return true


func _slide_speed() -> float:
	var t := 1.0 - _slide_left / SLIDE_TIME
	return lerpf(SLIDE_SPEED * _speed_mult, CROUCH_SPEED, t * t)


func _process_slide(input_dir: Vector2, delta: float) -> void:
	_slide_left -= delta
	# 입력으로 조금 틀 수 있다.
	if input_dir.x != 0.0:
		_slide_dir = _slide_dir.rotated(Vector3.UP, -input_dir.x * 1.4 * delta)
	var speed := _slide_speed()
	velocity.x = _slide_dir.x * speed
	velocity.z = _slide_dir.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	if _slide_left <= 0.0 or is_on_wall():
		_end_slide()


func _end_slide() -> void:
	sliding = false
	_slide_left = 0.0


func is_sliding() -> bool:
	return sliding


func _after_move(pre_velocity_y: float, delta: float) -> void:
	var on_floor := is_on_floor()
	if not on_floor and is_on_wall():
		_wall_normal = get_wall_normal()
		_wall_contact = WALL_CONTACT_GRACE
	if not on_floor:
		_fall_speed = maxf(_fall_speed, -pre_velocity_y)
	elif not _was_on_floor:
		landed.emit(_fall_speed)
		if _fall_speed > 4.0:
			camera_rig.land(_fall_speed)
			Sfx.play(&"land", -6.0)
			Hearing.emit(get_tree(), global_position, clampf(_fall_speed, 4.0, 12.0), self, Hearing.Kind.FOOTSTEP)
		_fall_speed = 0.0
	_was_on_floor = on_floor
	var hspeed := Vector2(velocity.x, velocity.z).length()
	camera_rig.bob_active = on_floor and _forced_time <= 0.0
	camera_rig.bob_speed = clampf(hspeed / SPRINT_SPEED, 0.0, 1.0)
	if on_floor and hspeed > 0.5:
		_stride += hspeed * delta
		var stride_len := 2.2 if sprinting else 1.7
		if _stride >= stride_len:
			_stride = 0.0
			if not crouching:
				Sfx.play(&"footstep", -12.0 if not sprinting else -8.0)
				var radius := 11.0 if sprinting else 4.0
				Hearing.emit(get_tree(), global_position, radius, self, Hearing.Kind.FOOTSTEP)


func _update_recoil_return(delta: float) -> void:
	if _recoil_pool.length_squared() < 1e-8:
		return
	var give := _recoil_pool * (1.0 - exp(-_recoil_recovery * delta))
	pitch = clampf(pitch - give.x, -MAX_PITCH, MAX_PITCH)
	yaw -= give.y
	_recoil_pool -= give


# --- 회피·강제 이동 ---

func try_dodge() -> bool:
	if not can_act() or _dodge_cooldown > 0.0 or _forced_time > 0.0 or is_busy_healing():
		return false
	if not stats.use_stamina(DODGE_COST):
		return false
	var input_dir := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var dir := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0.0, input_dir.y)
	if dir.length_squared() < 0.01:
		dir = Basis(Vector3.UP, yaw) * Vector3.BACK
	dir = dir.normalized()
	if sliding:
		_end_slide()
	start_forced_motion(dir * (DODGE_DISTANCE * _dodge_mult / DODGE_TIME), DODGE_TIME, DODGE_IFRAMES)
	_dodge_started = _clock
	dodge_count += 1
	_dodge_cooldown = DODGE_COOLDOWN + DODGE_TIME
	cancel_sprint()
	apply_action_bleed()
	Sfx.play(&"dodge", -4.0)
	return true


## 회피·도약 스킬처럼 정해진 속도로 움직인다. 무적 시간을 함께 줄 수 있다.
## 무적은 iframes 뒤에 반드시 끝난다(_tick_timers가 매 프레임 줄인다). 강제 이동도 time 뒤에 끝난다:
## 미끄러지는 중이면 미끄러짐을 끝내고 시작한다(예전에는 미끄러짐이 끝날 때까지 멈춰 있다가 무적이 끝난 뒤 다시 움직였다).
func start_forced_motion(vel: Vector3, time: float, iframes: float) -> void:
	if sliding:
		_end_slide()
	_forced_velocity = vel
	_forced_time = time
	_iframes = maxf(_iframes, iframes)


func is_in_forced_motion() -> bool:
	return _forced_time > 0.0


func apply_knockback(vel: Vector3) -> void:
	if _knockback_immune > 0.0 or vel.length_squared() < 0.01:
		return
	velocity += Vector3(vel.x, maxf(vel.y, 0.0), vel.z)
	_move_lock = 0.2


func set_knockback_immunity(time: float) -> void:
	_knockback_immune = maxf(_knockback_immune, time)


# --- 난간 넘기(기획서 §7: Space 점프·낮은 장애물 넘기) ---

func try_mantle() -> bool:
	var space := get_world_3d().direct_space_state
	var fwd := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var chest := global_position + Vector3.UP * 0.75
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		chest, chest + fwd * 0.75, CombatLayers.WORLD, [get_rid()]))
	if wall.is_empty():
		return false
	var probe_top := Vector3(wall.position.x, global_position.y + MANTLE_MAX_HEIGHT + 0.25, wall.position.z) + fwd * 0.3
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		probe_top, probe_top + Vector3.DOWN * (MANTLE_MAX_HEIGHT + 0.25 - MANTLE_MIN_HEIGHT + 0.05),
		CombatLayers.WORLD, [get_rid()]))
	if down.is_empty() or down.normal.dot(Vector3.UP) < 0.7:
		return false
	var ledge_height: float = down.position.y - global_position.y
	if ledge_height < MANTLE_MIN_HEIGHT or ledge_height > MANTLE_MAX_HEIGHT:
		return false
	var target: Vector3 = down.position + Vector3.UP * 0.02
	if not _has_room_at(target):
		return false
	# 넘기는 길(먼저 위로, 이어서 앞으로)은 충돌 검사 없이 옮기므로, 올라선 높이의 제자리에도 몸이 들어갈 틈이 있어야 한다
	# (머리 위가 막혔으면 넘지 않는다: 막힌 곳을 뚫고 올라가지 않게).
	if not _has_room_at(Vector3(global_position.x, target.y, global_position.z)):
		return false
	_mantling = true
	# 도약·회피 도중 넘기면 강제 이동은 여기서 끝난다(넘기는 동안 멈춰 있다가 나중에 다시 움직이지 않게).
	_forced_time = 0.0
	_mantle_from = global_position
	_mantle_to = target
	_mantle_t = 0.0
	velocity = Vector3.ZERO
	cancel_sprint()
	Sfx.play(&"land", -8.0)
	return true


func _has_room_at(feet: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS - 0.03
	shape.height = CROUCH_HEIGHT
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), feet + Vector3.UP * (CROUCH_HEIGHT * 0.5 + 0.05))
	q.collision_mask = CombatLayers.WORLD
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _process_mantle(delta: float) -> void:
	_mantle_t = minf(1.0, _mantle_t + delta / MANTLE_TIME)
	# 먼저 위로, 이어서 앞으로 이동하는 곡선
	var up_t := smoothstep(0.0, 0.6, _mantle_t)
	var fwd_t := smoothstep(0.35, 1.0, _mantle_t)
	var p := _mantle_from
	p.y = lerpf(_mantle_from.y, _mantle_to.y, up_t)
	p.x = lerpf(_mantle_from.x, _mantle_to.x, fwd_t)
	p.z = lerpf(_mantle_from.z, _mantle_to.z, fwd_t)
	global_position = p
	if _mantle_t >= 1.0:
		_mantling = false
		velocity = Vector3.ZERO
		_was_on_floor = true
		if not _can_stand():
			crouching = true
			_set_collision_height(CROUCH_HEIGHT)


# --- 벽 끼임 막기(설명은 EMBED_TOLERANCE) ---
# (1) 겹친 적 몸통과는 부딪치지 않는다: 적이 몸을 벽 속으로 밀어 넣지 못한다.
# (2) 움직인 결과가 벽 속이거나 몸 중심이 벽·땅 면을 뚫고 지나갔으면 그 움직임을 되돌린다.
# (3) 그래도 벽 속·땅 밑에 끼어 있으면(밖에서 옮겨졌다 등) 마지막 안전한 자리나 가까운 빈자리로 꺼낸다.

## 물리 프레임마다 움직이기 전에: 순간 이동을 알아채고, 겹친 적과의 충돌을 끄고, 끼어 있으면 꺼낸다.
func _guard_before_move() -> void:
	var here := global_position
	if _last_end_position == Vector3.INF or here.distance_to(_last_end_position) > TELEPORT_DISTANCE:
		_safe_position = Vector3.INF
		_stuck_frames = 0
		_revert_frames = 0
		_void_frames = 0
	_update_ghost_bodies()
	var stuck := is_embedded_in_world() or is_under_terrain()
	if stuck:
		_stuck_frames += 1
		if _stuck_frames >= STUCK_FRAMES:
			escape_from_wall()
		return
	_stuck_frames = 0
	# 안전한 자리: 바닥에 서 있고 몸 한가운데 바로 밑에도 바닥이 있다(난간 모서리에 걸친 자리는 빼서 되돌려도 다시 떨어지지 않게).
	if is_on_floor() and _has_ground_below(here, 0.6):
		_safe_position = here
	# 세계 밖·땅 밑으로 떨어지고 있다(발밑에 아무것도 없다).
	if not is_on_floor() and velocity.y < -12.0 and not _has_ground_below(here, VOID_PROBE):
		_void_frames += 1
		if _void_frames >= VOID_FRAMES:
			escape_from_wall()
	else:
		_void_frames = 0


## 움직인 뒤에: 벽 속으로 들어갔거나 몸 중심이 벽·땅 면을 뚫고 지나갔으면 이번 움직임을 되돌린다.
func _guard_after_move(pre_move: Vector3) -> void:
	var moved := global_position - pre_move
	if moved.length_squared() < 1e-8 or moved.length() > TELEPORT_DISTANCE:
		_revert_frames = 0
		_last_end_position = global_position
		return
	var bad := _crosses_surface(pre_move, global_position)
	if not bad and is_embedded_in_world() and not _embedded_at(pre_move):
		bad = true
	if bad:
		global_position = pre_move
		velocity = Vector3.ZERO
		_forced_time = 0.0
		_revert_frames += 1
		if _revert_frames >= REVERT_FRAMES:
			escape_from_wall()
	else:
		_revert_frames = 0
	_last_end_position = global_position


## 몸이 벽·땅(WORLD) 속으로 EMBED_TOLERANCE보다 깊이 들어가 있는지
func is_embedded_in_world() -> bool:
	return _embedded_at(global_position)


func _embedded_at(feet: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var h := _capsule.height
	# 줄인 몸은 원래 몸과 반구 중심이 같다: 어디에 닿아도 "EMBED_TOLERANCE보다 깊이 들어갔는가"를 잰다.
	_embed_shape.radius = RADIUS - EMBED_TOLERANCE
	_embed_shape.height = h - EMBED_TOLERANCE * 2.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _embed_shape
	q.transform = Transform3D(Basis(), feet + Vector3.UP * (h * 0.5))
	q.collision_mask = CombatLayers.WORLD
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## 땅(높이 지도) 밑에 빠져 있는지: 머리 위에서 땅의 아랫면이 보인다. 땅은 한 겹이라 그 밑에 설 자리는 없다.
func is_under_terrain() -> bool:
	return _under_terrain_at(global_position, _capsule.height)


func _under_terrain_at(feet: Vector3, height: float) -> bool:
	if not is_inside_tree():
		return false
	var top := feet + Vector3.UP * (height - RADIUS)
	var q := PhysicsRayQueryParameters3D.create(top, top + Vector3.UP * UNDERGROUND_PROBE, CombatLayers.WORLD, [get_rid()])
	q.hit_back_faces = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var body_rid: RID = hit.rid
	var shape_index: int = hit.shape
	if shape_index < 0 or shape_index >= PhysicsServer3D.body_get_shape_count(body_rid):
		return false
	var shape_rid := PhysicsServer3D.body_get_shape(body_rid, shape_index)
	return PhysicsServer3D.shape_get_type(shape_rid) == PhysicsServer3D.SHAPE_HEIGHTMAP


## 아래쪽 반구 중심이 a에서 b로 가는 사이에 벽·땅 면을 뚫고 지나갔는지(정상이면 몸 중심선은 늘 면에서 반지름만큼 떨어져 있다)
func _crosses_surface(a: Vector3, b: Vector3) -> bool:
	var lift := Vector3.UP * RADIUS
	var q := PhysicsRayQueryParameters3D.create(a + lift, b + lift, CombatLayers.WORLD, [get_rid()])
	q.hit_back_faces = true
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _has_ground_below(from: Vector3, depth: float) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.5, from + Vector3.DOWN * depth, CombatLayers.WORLD, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## 몸과 ENEMY_OVERLAP_IGNORE 넘게 겹친 적 몸통과는 부딪치지 않게 하고, 겹침이 풀린 몸통과는 다시 부딪치게 한다.
## (적은 플레이어와 부딪치지 않으므로 걸어 들어와 겹칠 수 있다. 겹친 채로 부딪치면 물리 엔진이 플레이어를 벽 쪽으로 밀어낸다.)
func _update_ghost_bodies() -> void:
	var now: Dictionary = {}
	if is_inside_tree():
		_ghost_shape.radius = RADIUS - ENEMY_OVERLAP_IGNORE
		_ghost_shape.height = _capsule.height - ENEMY_OVERLAP_IGNORE * 2.0
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = _ghost_shape
		q.transform = collision_shape.global_transform
		q.collision_mask = CombatLayers.ENEMY
		q.exclude = [get_rid()]
		for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 16):
			var body := hit.collider as PhysicsBody3D
			if body == null:
				continue
			now[body] = true
			if not _ghost_bodies.has(body):
				add_collision_exception_with(body)
	for b: Variant in _ghost_bodies.keys():
		if now.has(b):
			continue
		if is_instance_valid(b):
			remove_collision_exception_with(b as PhysicsBody3D)
	_ghost_bodies = now


## 벽 속·땅 밑에 끼었을 때 가까운 빈자리로 꺼낸다. 꺼냈으면 true.
## 순서: 마지막으로 안전하게 서 있던 자리(가까우면) → 둘레를 넓혀 가며 찾은 가장 가까운 빈자리 → 그 자리의 가장 높은 바닥.
func escape_from_wall() -> bool:
	var from := global_position
	var spot := _find_free_spot(from)
	_stuck_frames = 0
	_revert_frames = 0
	_void_frames = 0
	if spot == Vector3.INF:
		# 못 찾았으면 잠시 뒤 다시 찾는다(찾기는 무거우니 매 프레임 하지 않는다).
		_stuck_frames = -30
		_void_frames = -30
		return false
	global_position = spot
	velocity = Vector3.ZERO
	_forced_time = 0.0
	_end_slide()
	_mantling = false
	_safe_position = spot
	_last_end_position = spot
	reset_physics_interpolation()
	unstuck.emit(from, spot)
	return true


func _find_free_spot(from: Vector3) -> Vector3:
	if _safe_position != Vector3.INF and from.distance_to(_safe_position) <= SAFE_RETURN_RANGE \
			and _spot_is_free(_safe_position):
		return _safe_position
	# 반지름을 잘게 늘려 가장 가까운 빈자리를 고른다(문틀에서 철창에 끼면 몸이 더 들어가 있던 쪽으로 나온다).
	for r: float in [0.25, 0.4, 0.55, 0.7, 0.9, 1.15, 1.45, 1.8, 2.3, 3.0, 4.0, 5.5]:
		for lift: float in [0.0, 1.3, 2.6]:
			for k in 16:
				var a := TAU * float(k) / 16.0
				var p := from + Vector3(cos(a) * r, lift + 0.5, sin(a) * r)
				var g := _floor_under(p, 6.5)
				if g != Vector3.INF and _spot_is_free(g):
					return g
	var top := _floor_under(from + Vector3.UP * 60.0, 140.0)
	if top != Vector3.INF and _spot_is_free(top):
		return top
	# 아주 깊이 빠졌으면 하늘 높이에서 내려다본다.
	top = _floor_under(Vector3(from.x, 600.0, from.z), 1200.0)
	if top != Vector3.INF and _spot_is_free(top):
		return top
	if _safe_position != Vector3.INF and _spot_is_free(_safe_position):
		return _safe_position
	return Vector3.INF


## point 아래(depth 안)의 디딜 수 있는 바닥에 선 발 위치(없으면 INF)
func _floor_under(point: Vector3, depth: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * depth, CombatLayers.WORLD, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return Vector3.INF
	var n: Vector3 = hit.normal
	if n.y < 0.6:
		return Vector3.INF
	var at: Vector3 = hit.position
	return at + Vector3.UP * 0.03


## 발을 feet에 두고 선 몸이 벽·땅과 겹치지 않고 땅 밑도 아닌지
func _spot_is_free(feet: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS - 0.02
	shape.height = STAND_HEIGHT - 0.04
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), feet + Vector3.UP * (STAND_HEIGHT * 0.5 + 0.02))
	q.collision_mask = CombatLayers.WORLD
	q.exclude = [get_rid()]
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return false
	return not _under_terrain_at(feet, STAND_HEIGHT)


# --- 상호작용 ---

func _update_interaction() -> void:
	var target: Interactable = null
	if can_act():
		var aim := get_aim_transform()
		var q := PhysicsRayQueryParameters3D.create(aim.origin, aim.origin - aim.basis.z * INTERACT_RANGE,
			CombatLayers.WORLD | CombatLayers.INTERACTABLE, [get_rid()])
		q.collide_with_areas = true
		# 상호작용 영역 안에 서 있어도 인식하도록
		q.hit_from_inside = true
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and hit.collider is Interactable:
			target = hit.collider
	if target != interaction_target:
		interaction_target = target
		interaction_changed.emit(target)


func try_interact() -> void:
	if interaction_target == null or not is_instance_valid(interaction_target) or not can_act():
		return
	var reason := interaction_target.get_block_reason(self)
	if reason != "":
		GameEvents.notify(reason, GameEvents.NoticeKind.WARNING)
		return
	interaction_target.interact(self)


# --- 치유 스킬(사장님 결정: 「봉합」을 없애고 넣음) ---

## 치유 스킬의 시전 동작을 시작한다(SkillCaster가 부른다). 그동안 사격할 수 없고 느리게 걷는다.
func begin_heal_cast(time: float) -> void:
	if time <= 0.0:
		return
	_heal_busy = time
	weapons.on_consumable_used(time)
	Sfx.play(&"consume")


## 최대 HP의 ratio만큼 바로 회복한다(화상 중에는 덜 회복한다). 실제 회복량.
func heal_ratio(ratio: float) -> float:
	if ratio <= 0.0:
		return 0.0
	return stats.heal(stats.max_hp * ratio * status.heal_multiplier())


## 치유 스킬 「부활」: time초 동안 쓰러질 피해를 한 번 HP 1로 버틴다.
func start_last_stand(time: float) -> void:
	_last_stand_until = _clock + maxf(time, 0.0)


func has_last_stand() -> bool:
	return alive and _clock <= _last_stand_until


## 버팀이 남아 있으면 쓰러질 피해를 HP 1이 남게 줄이고 버팀을 쓴다(보호막까지 센다).
func _apply_last_stand(amount: float) -> float:
	if not has_last_stand() or amount < stats.hp + stats.shield:
		return amount
	_last_stand_until = -100.0
	Sfx.play(&"perfect_evade", -4.0)
	GameEvents.notify("부활 — 쓰러지지 않고 버텼다!", GameEvents.NoticeKind.INFO)
	return maxf(stats.hp + stats.shield - 1.0, 0.0)


func _tick_heals(delta: float) -> void:
	if _heals.is_empty():
		return
	var total := 0.0
	for h in _heals:
		var dt := minf(delta, h.left)
		total += h.rate * dt
		h.left -= dt
	_heals = _heals.filter(func(h: Dictionary) -> bool: return h.left > 0.0)
	stats.heal(total * status.heal_multiplier())


func is_healing() -> bool:
	return not _heals.is_empty()


## 시간에 걸쳐 HP를 회복한다(화상 중에는 효율이 준다). 스킬 「이끼 재생」, 치유 스킬 「재생」.
func start_regen(amount: float, duration: float) -> void:
	if amount <= 0.0:
		return
	_heals.append({"rate": amount / maxf(duration, 0.01), "left": maxf(duration, 0.01)})


# --- 피격 ---

## 적의 공격을 받는다. 결과: { "evaded", "parried", "blocked", "damage" }
## 순서: 회피 무적 → 스킬 「패리」 자세(보스가 아닌 적의 공격이면 피해 0, 20% 되돌림) → 근접 무기 막기(피해 감소).
func receive_enemy_attack(info: DamageInfo) -> Dictionary:
	var result := {"evaded": false, "parried": false, "blocked": false, "damage": 0.0}
	if not alive:
		return result
	mark_combat()
	var attacker := info.attacker
	var source_pos := info.hit_position
	if attacker is Node3D and is_instance_valid(attacker):
		source_pos = attacker.global_position
	if is_invulnerable():
		result.evaded = true
		_record_on_attacker(attacker, Bestiary.Event.EVADE)
		if _clock - _dodge_started <= PERFECT_DODGE_WINDOW:
			result.perfect = true
			_on_perfect_evade(attacker)
		else:
			GameEvents.attack_evaded.emit(attacker)
		return result
	if _try_parry(info):
		result.parried = true
		return result
	var guard := weapons.try_block(info, source_pos)
	if thorns_left > 0.0 and thorns_skill and info.kind == DamageInfo.Kind.ENEMY_MELEE and attacker is Enemy:
		skills.thorns_reflect(attacker as Enemy, thorns_skill)
	var amount := info.amount * float(Settings.difficulty_params().damage_taken)
	var buildup := info.status_buildup
	if guard.get("blocked", false):
		result.blocked = true
		var blocked_amount: float = amount * float(guard.reduction)
		amount -= blocked_amount
		stats.drain_stamina(blocked_amount * float(guard.stamina_per_damage))
		if stats.stamina <= 0.0:
			weapons.guard_break()
		Sfx.play(&"block")
		var halved := {}
		for t in buildup:
			halved[t] = buildup[t] * 0.5
		buildup = halved
	if _rescued_from(amount, attacker):
		return result
	amount = _apply_last_stand(amount)
	var lost := stats.take_damage(amount)
	result.damage = lost
	for t in status.apply_buildup(buildup):
		_on_player_status_triggered(t)
	# 밀림. 음수면 공격한 쪽으로 끌려간다(미믹·두꺼비의 혀, 미라의 붕대). 예전에는 음수를 버려 끌려가지 않았다.
	if info.knockback != 0.0 and not result.blocked:
		var push := info.direction
		push.y = 0.0
		apply_knockback(push.normalized() * info.knockback + Vector3.UP * absf(info.knockback) * 0.15)
	if not result.blocked:
		Sfx.play(&"player_hurt", -2.0)
	var right := look_basis().x
	var to_source := (source_pos - global_position).normalized()
	camera_rig.flinch(clampf(amount / 15.0, 0.3, 1.5), right.dot(to_source))
	camera_rig.add_trauma(clampf(amount / 40.0, 0.1, 0.5))
	GameEvents.player_damaged.emit(lost, source_pos, result.blocked)
	return result


## 폭발·내려찍기 같은 범위 피해. 막을 수 없고, 회피 무적으로 피하거나 스킬 「패리」로 받아친다(보스의 것은 못 받아친다).
func receive_area_damage(info: DamageInfo) -> void:
	if not alive:
		return
	mark_combat()
	if is_invulnerable():
		if info.attacker:
			_record_on_attacker(info.attacker, Bestiary.Event.EVADE)
		GameEvents.attack_evaded.emit(info.attacker)
		return
	if _try_parry(info):
		return
	var amount := info.amount * float(Settings.difficulty_params().damage_taken)
	if _rescued_from(amount, info.attacker):
		return
	amount = _apply_last_stand(amount)
	var lost := stats.take_damage(amount)
	for t in status.apply_buildup(info.status_buildup):
		_on_player_status_triggered(t)
	if info.knockback != 0.0:
		apply_knockback(info.direction.normalized() * info.knockback)
	Sfx.play(&"player_hurt", -2.0)
	camera_rig.add_trauma(clampf(amount / 35.0, 0.15, 0.6))
	GameEvents.player_damaged.emit(lost, info.hit_position, false)


## 지속 피해·출혈 행동 피해·감전 같은 막을 수 없는 피해. 실제로 줄어든 HP.
## 상태이상 지속 피해로도 쓰러질 수 있다(사장님 결정: HP 1에서 멈추지 않는다). 세비에서는 death_rescue가 감방으로 데려간다.
func _take_raw_damage(amount: float) -> float:
	# 이야기 연출 중(story_lock)에는 불·독·출혈 같은 지속 피해로도 다치지 않는다(식시티 유령 연출 중에 불타 죽던 것을 막는다).
	if amount <= 0.0 or story_lock:
		return 0.0
	if _rescued_from(amount, null):
		return 0.0
	amount = _apply_last_stand(amount)
	return stats.take_damage(amount)


## 상태이상 지속 피해가 한 번 들어왔다: HUD가 작게 표시한다(실제 피해는 _physics_process가 받는다).
func _on_status_dot(type: int, amount: float) -> void:
	if story_lock or not alive:
		return
	GameEvents.status_damage.emit(type, amount)


## 이 피해로 쓰러질 참이면 death_rescue에게 묻는다(살렸으면 true: 피해를 받지 않는다).
func _rescued_from(amount: float, attacker: Node) -> bool:
	if not death_rescue.is_valid() or amount < stats.hp + stats.shield:
		return false
	return bool(death_rescue.call(attacker))


## 공격·회피·스킬 같은 행동을 할 때 출혈 추가 피해를 받는다(기획서 §8.6).
func apply_action_bleed() -> void:
	_take_raw_damage(status.on_action())


## 검사용: 상태이상을 바로 건다(축적 없이 발동, 알림·소리도 평소처럼). 이미 걸려 있으면 겹친다(출혈·독·화상).
func debug_apply_status(type: int) -> void:
	status.force_trigger(type)
	_on_player_status_triggered(type)


func _on_player_status_triggered(type: int) -> void:
	match type:
		StatusEffects.Type.BURN:
			Sfx.play(&"ignite", -4.0)
		StatusEffects.Type.CHILL:
			Sfx.play(&"freeze", -4.0)
		StatusEffects.Type.SHOCK:
			Sfx.play(&"shock", -4.0)
			_take_raw_damage(status.shock_burst_damage())
		StatusEffects.Type.BLEED:
			Sfx.play(&"bleed", -4.0)
		StatusEffects.Type.POISON:
			Sfx.play(&"spit_charge", -6.0, 1.4)
	var n := status.stack_count(type)
	if n > 1:
		GameEvents.notify("%s ×%d — 겹쳐서 더 아프다! (%d초 뒤 저절로 풀림)" % [StatusEffects.type_name(type), n, int(status.duration_of(type))],
			GameEvents.NoticeKind.WARNING)
	elif StatusEffects.PLAYER_DOT.has(type):
		GameEvents.notify("%s 상태가 되었습니다 — %d초 동안 계속 피해 (저절로 풀림)" % [StatusEffects.type_name(type), int(status.duration_of(type))],
			GameEvents.NoticeKind.WARNING)
	else:
		GameEvents.notify("%s 상태가 되었습니다." % StatusEffects.type_name(type), GameEvents.NoticeKind.WARNING)


func _record_on_attacker(attacker: Node, event: Bestiary.Event) -> void:
	if attacker != null and is_instance_valid(attacker) and "data" in attacker:
		var data: EnemyData = attacker.data
		if data:
			GameState.bestiary.record(data, event)


# --- 공격권(동시에 공격하는 적 수 제한, 기획서 §21.1) ---

func request_attack_token(enemy: Node, group: int) -> bool:
	if group == EnemyAttackData.TokenGroup.NONE:
		return true
	var list: Array = _tokens[group]
	if list.has(enemy):
		return true
	var cap := MAX_RANGED_ATTACKERS
	if group == EnemyAttackData.TokenGroup.MELEE:
		cap = int(Settings.difficulty_params().max_attackers)
	if list.size() >= cap:
		return false
	list.append(enemy)
	return true


func release_attack_token(enemy: Node) -> void:
	for group in _tokens:
		_tokens[group].erase(enemy)


func _prune_tokens() -> void:
	for group in _tokens:
		var list: Array = _tokens[group]
		for i in range(list.size() - 1, -1, -1):
			var e = list[i]
			if not is_instance_valid(e) or (e.has_method("is_alive") and not e.is_alive()):
				list.remove_at(i)


# --- 사망·부활·휴식(기획서 §19) ---

func _on_died() -> void:
	alive = false
	stolen_buttons.clear()
	cancel_quiz()
	_heals.clear()
	status.clear_all()
	weapons.on_owner_died()
	for group in _tokens:
		_tokens[group].clear()
	Sfx.play(&"death")
	died.emit()
	GameEvents.player_died.emit()


## 거점에서 부활한다. 레벨·장비·스킬·발견 기록은 유지한다. 진행 불능을 막기 위해 최소 비상 탄약은 보장한다
## (회복은 치유 스킬이라 따로 보장할 것이 없다).
func respawn_at(xform: Transform3D) -> void:
	cancel_quiz()
	_end_slide()
	_counter_until = -100.0
	_parry_until = -100.0
	_last_stand_until = -100.0
	_air_steps_left = AIR_STEPS
	global_transform = Transform3D(Basis(), xform.origin)
	yaw = xform.basis.get_euler().y
	pitch = 0.0
	velocity = Vector3.ZERO
	_forced_time = 0.0
	_iframes = 0.0
	_mantling = false
	_safe_position = Vector3.INF
	_last_end_position = xform.origin
	_stuck_frames = 0
	_revert_frames = 0
	_void_frames = 0
	_recoil_pool = Vector2.ZERO
	crouching = false
	_crouch_toggled = false
	_set_collision_height(STAND_HEIGHT)
	_eye_height = STAND_EYE
	reset_physics_interpolation()
	stats.restore_full()
	status.clear_all()
	thorns_left = 0.0
	_burrow_left = 0.0
	var supply := float(Settings.difficulty_params().supply_mult)
	ammo.ensure_emergency(supply)
	weapons.on_respawn()
	skills.reset_cooldowns()
	alive = true
	_update_head()
	Sfx.play(&"respawn")
	respawned.emit()
	GameEvents.player_respawned.emit()


## 거점 휴식: HP·스태미나 회복, 상태이상 해제(예전 그대로), 탄약 보급.
func rest() -> void:
	stats.restore_full()
	status.clear_all()
	_heals.clear()
	var supply := float(Settings.difficulty_params().supply_mult)
	ammo.refill_to_start(supply)
	weapons.on_rest()
	skills.reset_cooldowns()


# --- 렌더링 프레임 ---

func _process(delta: float) -> void:
	if is_answering_quiz():
		# 제한 시간은 게임 속도와 무관한 실제 시간으로 잰다.
		quiz.tick(delta / maxf(Engine.time_scale, 0.01))
	if not alive:
		# 쓰러지면 시점이 바닥 쪽으로 내려간다.
		_eye_height = lerpf(_eye_height, 0.45, 1.0 - exp(-4.0 * delta))
	_update_head()
	var target_fov := Settings.vertical_fov_from_horizontal(float(Settings.get_value(&"fov")))
	target_fov *= weapons.fov_multiplier()
	camera.fov = target_fov


## 보간된 몸 위치에 머리를 둔다. 시야 회전은 보간하지 않아 마우스 입력이 바로 반영된다.
func _update_head() -> void:
	var origin := get_global_transform_interpolated().origin
	head.global_transform = Transform3D(look_basis(), origin + Vector3.UP * _eye_height)


# --- 간발의 회피와 반격 ---

## 공격이 닿기 직전에 피했다: 잠깐 시간이 느려지고, 공명을 얻고, 반격 기회가 열린다.
func _on_perfect_evade(attacker: Node) -> void:
	stats.add_resonance(PERFECT_RESONANCE * GameState.progress.resonance_gain_mult())
	open_counter()
	Sfx.play(&"perfect_evade", -2.0)
	TimeFx.request(get_tree(), PERFECT_SLOW_SCALE, PERFECT_SLOW_TIME)
	perfect_evaded.emit(attacker)
	GameEvents.perfect_evaded.emit(attacker)


func open_counter() -> void:
	_counter_until = _clock + COUNTER_WINDOW


# --- 스킬 「패리」(사장님 결정) ---

## 받아치기 자세를 연다(SkillCaster가 부른다). window초 동안 보스가 아닌 적의 공격을 피해 없이 받아친다.
func start_parry(window: float) -> void:
	_parry_until = _clock + maxf(window, 0.0)


func is_parrying() -> bool:
	return alive and _clock <= _parry_until


## 패리 자세 중에 들어온 공격을 받아친다: 보스가 아닌 적의 공격이면 피해 0, 그 공격 피해의 20%를 공격한 적에게 돌려준다.
## 보스의 공격, 함정, 주인이 사라진 투사체는 받아치지 못한다(그대로 맞는다). 받아쳤으면 true.
func _try_parry(info: DamageInfo) -> bool:
	if not is_parrying() or not Enemy.parry_works_on(info.attacker):
		return false
	var attacker := info.attacker as Enemy
	_record_on_attacker(attacker, Bestiary.Event.PARRY)
	skills.parry_reflect(attacker, info.amount * SkillCaster.PARRY_REFLECT_RATIO)
	Sfx.play(&"parry")
	camera_rig.add_trauma(0.2)
	GameEvents.parry_succeeded.emit(attacker)
	return true


func has_counter() -> bool:
	return _clock <= _counter_until


## 반격 기회를 쓴다(근접 공격이 맞으면 부른다). 쓸 수 있었으면 true.
func consume_counter() -> bool:
	if not has_counter():
		return false
	_counter_until = -100.0
	return true


## 발밑 지면까지의 높이(낙하 베기 판정용)
func height_above_ground(max_check: float = 30.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.1,
		global_position + Vector3.DOWN * max_check, CombatLayers.WORLD, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return global_position.y - hit.position.y if not hit.is_empty() else max_check


func is_dodging() -> bool:
	return _clock - _dodge_started <= DODGE_TIME + 0.05


## 회피가 끝난 지 얼마나 됐는지(돌진 베기 입력 유예)
func time_since_dodge() -> float:
	return _clock - _dodge_started


# --- 훔쳐 간 버튼(8지역 보스 「오류」) ---

## 게임이 돌아가는 동안(멈춤 메뉴가 닫혀 있을 때만 물리 프레임이 돈다) 훔친 시간을 줄이고, 돌아온 버튼을 알린다.
func _tick_stolen_buttons(delta: float) -> void:
	_stolen_notice = maxf(0.0, _stolen_notice - delta)
	var back := stolen_buttons.tick(delta)
	if not back.is_empty():
		var names: Array[String] = []
		for b in back:
			names.append("「%s」" % StolenButtons.button_name(b))
		Sfx.play(&"bug_return", -3.0)
		GameEvents.notify("%s 버튼이 돌아왔다" % ", ".join(PackedStringArray(names)), GameEvents.NoticeKind.INFO)


## 훔쳐 간 버튼을 눌렀다: 안내를 띄운다(너무 자주 띄우지 않는다).
func on_stolen_press(button: StringName) -> void:
	if _stolen_notice > 0.0:
		return
	_stolen_notice = 1.5
	if button == StolenButtons.SHOOT:
		Sfx.play(&"dry_fire", -4.0)
	GameEvents.notify(stolen_buttons.blocked_text(button), GameEvents.NoticeKind.WARNING)
