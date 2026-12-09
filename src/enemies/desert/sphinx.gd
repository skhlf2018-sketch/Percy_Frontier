class_name Sphinx
extends Enemy
## 스핑크스(세디아 보스, 기획서 §16): 사자 몸에 줄무늬 머릿수건, 금빛 날개, 이마의 보석. 대피라미드 안 「스핑크스의 방」.
## 소환과 결계(사장님 결정): 깨어나 포효하자마자 미라 3마리와 사막 고블린 5마리를 불러낸다.
##  - 소환수가 하나라도 남아 있으면 금빛 결계 안에서 제자리에 엎드려 지켜본다(맞지 않고 공격하지도 않는다).
##  - 소환수를 다 쓰러뜨리면 결계가 깨지며 3초 동안 휘청이고(이마의 보석이 드러난다) 12초 동안 공격할 수 있다.
##    그동안은 아래의 단계별 패턴으로 맞서 싸운다. 시간이 다 되면 다시 포효하고 소환을 되풀이한다.
##  - 단계 문턱(HP 65%·30%)에서는 체력이 멈추고 그 틈이 끝난다: 곧바로 결계를 두르고 포효하며 다시 소환한다
##    (등급이 높은 무기로 한 틈에 끝내지 못하게, 동물의 왕-국과 같은 규칙).
##  - 소환수는 약하게 부른다(HP 60%, 주는 피해 70%). 처치하면 경험치만 준다.
## 스킬 「퀴즈타임」: 싸우는 동안 30초마다(퀴즈 시간은 세지 않는다) 수학 문제를 낸다(MathQuiz.Level.BOSS).
##  - 결계 안에 있는 동안은 내지 않고 기다렸다가, 결계가 깨지면 낸다(소환수에 둘러싸여 답하지 않게).
##  - 보기 셋 중 하나를 고른다: 숫자 키 1·2·3 또는 화면의 보기 버튼(마우스 클릭·터치). 제한 시간 10초(실제 시간).
##  - 퀴즈 동안의 공정성: 스핑크스는 공격을 멈추고 앉아서 기다리며 맞지도 않는다. 게임은 0.3배속으로 느려지고
##    (날아오던 것도 느려진다), 플레이어는 움직이고 피할 수 있지만 무기·스킬은 쓰지 않는다.
##  - 맞히면: 스핑크스가 크게 흔들려 6초 동안 정신을 잃고 이마의 보석(약점, 배율 2.8)이 드러난다. 공명 +30.
##    공격할 수 있는 시간도 8초 늘어난다.
##  - 틀리거나 시간이 다 되면: 「수수께끼의 벌」 모래 번개(피할 수 없는 피해: 돌진 「덮치기」의 2배 = 200)와 3초 둔화.
##  - 문제는 단계마다 늘어난다: 1단계 두 자리 덧셈·뺄셈 → 2단계 구구단 곱셈 → 3단계 나눗셈.
## 퀴즈 말고도 세 단계 패턴이 있다:
##  - 1단계: 앞발 할퀴기(정면·막기로 잘 막힘), 덮치기(강한 공격, 오벨리스크에 부딪히면 기절), 꼬리 채찍(옆·뒤에 있을 때만)
##  - 2단계(HP 65% 미만): 포효 뒤 날갯바람(밀쳐 내기)과 모래 구슬 세 발이 더해진다.
##  - 3단계(HP 30% 미만): 포효 뒤 이마의 보석에서 햇빛 광선(붉은 조준선 전조)이 더해지고 모든 전조가 짧아진다.
## 싸움터(방) 밖으로 나간 상대는 쫓지 않는다(밖에서 쏘기만 하면 날개로 몸을 감싸 상처를 아물린다).
## 방 밖에서 한 공격은 무효(사장님 결정): 방 밖에 선 플레이어의 공격은 잠들어 있든 싸우는 중이든
## 피해 0이고 깨우지도 않는다. 맞은 자리에 "무효"가 뜬다. 문이 열려 있으면 room_rect(싸움이 시작되는 선 안쪽) 밖,
## 문이 잠긴 뒤에는 잠긴 문 바깥이 "방 밖"이다(벽에 바짝 붙어 쏴도 들어간다, BossRoom).

signal phase_changed(phase: int)
signal awakened
## 퀴즈를 냈다 / 퀴즈가 끝났다(테스트·연출용)
signal quiz_started(session: QuizSession)
signal quiz_finished(session: QuizSession)
## 소환수를 불러냈다 / 결계가 깨졌다
signal minions_summoned(minions: Array)
signal guard_broken

const PHASE2_RATIO := 0.65
const PHASE3_RATIO := 0.30
const PHASE3_WINDUP_MULT := 0.85
const QUIZ_INTERVAL := 30.0
const QUIZ_LIMIT := 10.0
const DAZE_TIME := 6.0
const QUIZ_RESONANCE := 30.0
## 틀렸을 때의 벌은 일반 공격(앞발 할퀴기) 피해의 이 배수다(사장님 결정: 2배).
const PENALTY_NORMAL_MULT := 2.0
const NORMAL_ATTACK := &"claw_swipe"
## 벌 피해의 기준이 되는 공격(돌진)과, 돌진에 맞았을 때의 기절 시간(초)
const PENALTY_ATTACK := &"pounce"
const POUNCE_STUN := 1.0
const PENALTY_SNARE := 3.0
const TAIL_SAFE_FRONT_DEG := 50.0
const GUST_ANGLE_DEG := 70.0
const ORB_COUNT := 3
const ORB_SPREAD_DEG := 14.0
const HIDE_REGEN := 0.02
const HIDE_DELAY := 2.5
## 소환(사장님 결정: 미라 3마리와 사막 고블린 5마리)
const SUMMON_MUMMY := &"bandage_mummy"
const SUMMON_GOBLIN := &"desert_goblin"
const SUMMON_MUMMIES := 3
const SUMMON_GOBLINS := 5
const SUMMON_HP_MULT := 0.6
const SUMMON_DAMAGE_MULT := 0.7
## 결계가 깨진 뒤 공격할 수 있는 시간, 깨질 때 휘청이는 시간, 퀴즈를 맞히면 늘어나는 시간
const VULNERABLE_TIME := 12.0
const OPEN_STAGGER := 3.0
const QUIZ_WINDOW_BONUS := 8.0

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
## 결계 안(소환수가 남아 있다): 맞지 않고 공격하지 않는다.
var guarded: bool = false
## 지금 살아 있는 소환수와 불러낸 횟수
var minions: Array[Enemy] = []
var waves: int = 0
## 소환수가 나오는 자리(싸움터가 정한다. 비어 있으면 둘레에 반원으로)
var mummy_points: Array[Vector3] = []
var goblin_points: Array[Vector3] = []
## 사각형 싸움터(방). 크기가 0이면 원형(arena_radius, fight_radius)을 쓴다.
var arena_rect := Rect2()
## 공격이 들어가는 자리(x, z): 싸움이 시작되는 선 안쪽. 문이 열려 있는 동안은 이 밖에 선 플레이어의 공격은 무효.
## 크기가 0이면 어디서든 들어간다(BossRoom).
var room_rect := Rect2()
## 문이 잠긴 동안(room_sealed) 더 방 안으로 치는 자리: 벽에 바짝 붙은 자리까지 방 전체(싸움터가 정한다).
var sealed_rects: Array[Rect2] = []
var room_sealed: bool = false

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
var _barrier_mat: ShaderMaterial = null
var _dead_time: float = 0.0
var _window_left: float = 0.0
var _pending_summon: bool = false
var _block_notice: float = 0.0
var _void_notice: float = 0.0
## 무효 처리한 공격 수(테스트용)
var nullified_hits: int = 0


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


## 사각형 방을 싸움터로 쓴다(대피라미드의 스핑크스의 방). r은 스핑크스가 다닐 수 있는 바닥.
func set_arena_rect(r: Rect2) -> void:
	_arena_set = true
	arena_rect = r
	arena_center = Vector3(r.get_center().x, arena_center.y, r.get_center().y)
	arena_radius = minf(r.size.x, r.size.y) * 0.5
	fight_radius = r.size.length() * 0.5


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
	# 가장자리만 금빛으로 빛나는 막(가운데는 비쳐 스핑크스가 보인다)
	var bm := ShaderMaterial.new()
	bm.shader = _barrier_shader()
	_barrier.material_override = bm
	_barrier_mat = bm
	_barrier.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_barrier.position = Vector3(0, 2.0, -0.4)
	_barrier.visible = false
	add_child(_barrier)


static var _barrier_shader_cache: Shader = null


## 결계 셰이더: 바라보는 방향과 비스듬한 가장자리일수록 밝고, 가로 빛 띠가 천천히 흐른다.
static func _barrier_shader() -> Shader:
	if _barrier_shader_cache:
		return _barrier_shader_cache
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.3, 1.0);
uniform float strength = 1.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	float band = 0.5 + 0.5 * sin(UV.y * 48.0 - TIME * 2.5);
	ALBEDO = tint.rgb;
	ALPHA = clamp((0.006 + rim * 0.6 + band * rim * 0.25) * strength, 0.0, 1.0);
}
"""
	_barrier_shader_cache = sh
	return sh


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


## 결계가 깨진 뒤 남은 공격 시간(초). 결계 안이면 0.
func window_left() -> float:
	return 0.0 if guarded else maxf(_window_left, 0.0)


## 살아 있는 소환수 수
func minions_alive() -> int:
	var n := 0
	for m in minions:
		if is_instance_valid(m) and m.is_alive():
			n += 1
	return n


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
	_pending_summon = true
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
	despawn_minions()
	guarded = false
	waves = 0
	_window_left = 0.0
	_pending_summon = false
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
	_block_notice = maxf(0.0, _block_notice - delta)
	_void_notice = maxf(0.0, _void_notice - delta)
	_tick_summons(delta)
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
		_barrier.visible = is_quizzing() or guarded
		if _barrier_mat:
			_barrier_mat.set_shader_parameter(&"strength", 1.0 + 0.25 * sin(_clock * 5.0) if guarded else 0.7)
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
		GameEvents.notify("%s이(가) 날개로 몸을 감싸 상처를 아물린다 — 방 안으로 들어가라" % data.display_name,
			GameEvents.NoticeKind.INFO)
		return
	if _pending_roar:
		_pending_roar = false
		_force_attack(&"roar")
		return
	# 결계 안: 제자리를 지키며 퀴즈는 내지 않는다. 가까이 온 상대에게는 일반 공격(앞발 할퀴기)을 한다.
	if guarded:
		if _try_start_attack():
			return
		if _flat_distance(home_position) > 1.5:
			_move_toward(home_position, data.walk_speed, delta)
		else:
			_stop(delta)
			_face_toward(target.global_position, delta)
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
	if arena_rect.size != Vector2.ZERO:
		return not arena_rect.grow(4.0).has_point(Vector2(point.x, point.z))
	return Vector2(point.x - arena_center.x, point.z - arena_center.z).length() > fight_radius


func _clamp_to_floor(point: Vector3, margin: float) -> Vector3:
	if arena_rect.size != Vector2.ZERO:
		var r := arena_rect.grow(-margin)
		return Vector3(clampf(point.x, r.position.x, r.end.x), point.y, clampf(point.z, r.position.y, r.end.y))
	var off := Vector2(point.x - arena_center.x, point.z - arena_center.z)
	var r := maxf(arena_radius - margin, 1.0)
	if off.length() > r:
		off = off.normalized() * r
	return Vector3(arena_center.x + off.x, point.y, arena_center.z + off.y)


# --- 단계 ---

## 단계 문턱(동물의 왕-국과 같은 규칙): 한 번에 다음 단계 문턱 아래로는 내려가지 않고, 단계가 바뀌면 공격할 틈이 끝나
## 곧바로 금빛 결계를 두른 뒤 포효하며 다시 소환한다. 등급이 높은 무기(유니크 ×6 등)로 한 틈에 몰아 깎아 끝내지 못하게
## 한 틈에 한 단계만 깎인다(적어도 세 번은 소환수를 쓰러뜨려야 한다).
func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	# 결계 안에서는 어떤 피해(화상·폭발 포함)도 받지 않는다. 방 밖에서 한 공격도 마찬가지다.
	if guarded or attack_from_outside(info):
		return
	var floor_hp := phase_floor_hp()
	if hp > floor_hp:
		amount = minf(amount, hp - floor_hp)
	super._apply_damage(amount, info, zone)
	if state == State.DEAD:
		return
	var r := health_ratio()
	var want := 3 if r < PHASE3_RATIO else (2 if r < PHASE2_RATIO else 1)
	if want > phase:
		phase = want
		_pending_roar = true
		phase_changed.emit(phase)
		_close_window()


## 지금 단계에서 내려갈 수 있는 가장 낮은 체력(다음 단계 문턱 바로 아래). 3단계는 0.
func phase_floor_hp() -> float:
	if phase >= 3:
		return 0.0
	return data.max_hp * (PHASE2_RATIO if phase == 1 else PHASE3_RATIO) - 0.01


## 단계가 바뀌었다: 공격할 틈을 끝내고 곧바로 결계를 두른다. 다음 포효(단계가 바뀔 때의 포효)에 소환수를 다시 부른다.
## 깨어나기 전(잠든 채)이나 이미 결계 안이면 아무것도 하지 않는다.
func _close_window() -> void:
	if dormant or guarded:
		return
	guarded = true
	_window_left = 0.0
	_pending_summon = true
	_pending_roar = true
	# 하던 공격(퀴즈를 내려던 참이면 그것도)은 멈추고 곧 포효한다. 퀴즈는 결계가 다시 깨진 뒤에 낸다.
	if _attack and _attack.id != &"roar":
		_end_attack(false)


## 결계를 둘렀고 소환수를 곧 다시 부른다(단계가 바뀐 뒤 포효하기 전)
func resummon_pending() -> bool:
	return guarded and _pending_summon


## 방 밖에 선 플레이어가 한 공격인지(무효). 문이 잠긴 뒤에는 잠긴 문 안쪽 어디서든 들어간다(BossRoom).
func attack_from_outside(info: DamageInfo) -> bool:
	return BossRoom.attack_from_outside(info, room_rect, sealed_rects, room_sealed)


## 무효: 피해 없이 맞은 자리에 "무효"를 띄우고(잠들어 있으면 깨우지도 않는다) 가끔 까닭을 알린다.
func _nullify(info: DamageInfo) -> void:
	nullified_hits += 1
	var at := info.hit_position if info.hit_position != Vector3.ZERO else global_position + Vector3.UP * 2.5
	CombatFx.float_text(self, at, "무효", Color(0.78, 0.8, 0.84))
	CombatFx.impact(self, at, Color(0.7, 0.72, 0.76), 0.12, 0.12)
	if _void_notice <= 0.0:
		_void_notice = 5.0
		GameEvents.notify("무효 — 방 밖에서 한 공격은 스핑크스에게 닿지 않는다. 방 안으로 들어가 싸워라",
			GameEvents.NoticeKind.INFO)


func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if attack_from_outside(info):
		_nullify(info)
		return null
	if dormant:
		if info.is_from_player() and info.attacker is Player:
			awaken(info.attacker)
		return null
	# 퀴즈 동안은 금빛 결계 안에 있다(맞지 않는다).
	if is_quizzing():
		return null
	# 소환수가 남아 있으면 결계가 막는다(막힌 자리에 금빛이 튄다).
	if guarded:
		_blocked(info)
		return null
	return super.receive_hit(info, hurtbox)


func _blocked(info: DamageInfo) -> void:
	var at := info.hit_position if info.hit_position != Vector3.ZERO else global_position + Vector3.UP * 2.5
	CombatFx.impact(self, at, Color(1.0, 0.82, 0.35), 0.35, 0.18)
	Sfx.play_at(&"hit_armor", at, -2.0, 1.3)
	if _block_notice <= 0.0 and info.is_from_player() and not resummon_pending():
		_block_notice = 6.0
		GameEvents.notify("금빛 결계가 막는다 — 소환된 미라와 사막 고블린을 먼저 쓰러뜨려라 (남은 %d)" % minions_alive(),
			GameEvents.NoticeKind.INFO)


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
			if not guarded:
				_window_left += QUIZ_WINDOW_BONUS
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
	var amount := penalty_damage() * float(Settings.difficulty_params().damage_taken)
	p.stats.take_damage(amount)
	p.status.apply_snare(PENALTY_SNARE, 0.5)
	p.camera_rig.add_trauma(0.4)
	GameEvents.player_damaged.emit(amount, global_position, false)
	GameEvents.notify("틀렸다! 수수께끼의 벌 — 모래 번개가 내리친다", GameEvents.NoticeKind.WARNING)


## 수수께끼의 벌 피해: 돌진(덮치기)의 2배(사장님 결정: 돌진 100, 퀴즈를 틀리면 200)
func penalty_damage() -> float:
	for a in data.attacks:
		if a.id == PENALTY_ATTACK:
			return a.damage * PENALTY_NORMAL_MULT
	return 200.0


func _cancel_quiz() -> void:
	if quiz:
		var q := quiz
		quiz = null
		q.cancel()


# --- 공격 ---

func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	if guarded and a.id != NORMAL_ATTACK:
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
			if _pending_summon:
				_pending_summon = false
				summon_wave()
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


## 날갯바람: 앞쪽 넓은 범위의 상대를 멀리 밀쳐 낸다(막을 수 없음, 회피로 피한다).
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
	if a.id == PENALTY_ATTACK:
		# 돌진(덮치기)에 맞으면 1초 기절한다(사장님 결정). 굴러서 피했거나 막아 피해가 없으면 기절하지 않는다.
		var before := target.stats.hp if target else 0.0
		var hit := super._try_hit_target(a)
		if hit and target and target.alive and target.stats.hp < before:
			target.status.apply_snare(POUNCE_STUN, 0.0)
			GameEvents.notify("스핑크스의 돌진에 맞아 기절했다!", GameEvents.NoticeKind.WARNING)
		return hit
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
	guarded = false
	despawn_minions()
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


# --- 소환과 결계 ---

## 미라와 사막 고블린을 불러내고 결계를 두른다.
func summon_wave() -> void:
	if state == State.DEAD:
		return
	guarded = true
	waves += 1
	_window_left = 0.0
	if _attack and _attack.id != &"roar":
		_end_attack(false)
	var alive: Array[Enemy] = []
	for m in minions:
		if is_instance_valid(m) and m.is_alive():
			alive.append(m)
	minions = alive
	var mp: Array[Vector3] = mummy_points if not mummy_points.is_empty() else _ring_points(SUMMON_MUMMIES, 9.0, 0.0)
	var gp: Array[Vector3] = goblin_points if not goblin_points.is_empty() else _ring_points(SUMMON_GOBLINS, 7.0, 0.35)
	for i in SUMMON_MUMMIES:
		_spawn_minion(SUMMON_MUMMY, mp[i % mp.size()] + _spread(i))
	for i in SUMMON_GOBLINS:
		_spawn_minion(SUMMON_GOBLIN, gp[i % gp.size()] + _spread(i + 3))
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * 3.0, 2.0, 1.5)
	Sfx.play_at(&"mud_burst", global_position, 2.0, 0.7)
	GameEvents.notify("%s이(가) 미라와 사막 고블린을 불러냈다 — 모두 쓰러뜨려야 금빛 결계가 깨진다" % data.display_name,
		GameEvents.NoticeKind.WARNING)
	minions_summoned.emit(minions.duplicate())


## 소환수가 다 쓰러지면 결계가 깨지고, 공격할 수 있는 시간이 지나면 다시 부른다.
func _tick_summons(delta: float) -> void:
	if dormant or state == State.DEAD:
		return
	if guarded:
		# 단계가 바뀌어 결계를 두르고 아직 부르기 전(포효 전)이면 기다린다.
		if minions_alive() == 0 and not _pending_summon:
			_break_guard()
		return
	if _window_left > 0.0 and not is_quizzing() and target != null:
		_window_left -= delta
		if _window_left <= 0.0 and not _pending_summon:
			_window_left = 0.0
			_pending_roar = true
			_pending_summon = true


func _break_guard() -> void:
	guarded = false
	minions.clear()
	_window_left = VULNERABLE_TIME
	if _attack:
		_end_attack(false)
	_state_timer = OPEN_STAGGER
	_set_state(State.STUNNED)
	Sfx.play_at(&"armor_break", global_position + Vector3.UP * 3.0, 4.0, 0.7)
	CombatFx.explosion(self, global_position + Vector3.UP * 2.0, 3.4, Color(1.0, 0.8, 0.35, 0.5))
	var p := _find_player()
	if p:
		p.camera_rig.add_trauma(0.2)
	GameEvents.notify("금빛 결계가 깨졌다! %d초 동안 %s을(를) 공격할 수 있다" % [int(VULNERABLE_TIME), data.display_name],
		GameEvents.NoticeKind.INFO)
	guard_broken.emit()


func _spawn_minion(id: StringName, at: Vector3) -> Enemy:
	var parent := get_parent() as Node3D
	if parent == null:
		return null
	var e := EnemyBody.create(id)
	if e == null:
		return null
	e.summoned = true
	e.damage_mult = SUMMON_DAMAGE_MULT
	e.position = parent.to_local(at)
	e.rotation.y = rotation.y
	parent.add_child(e)
	e.reset_physics_interpolation()
	e.hp = e.data.max_hp * SUMMON_HP_MULT
	if target and target.alive:
		e.alert(target)
	CombatFx.explosion(self, at + Vector3.UP * 0.6, 1.3, Color(0.92, 0.8, 0.52, 0.7))
	minions.append(e)
	return e


## 소환 자리가 없을 때: 스핑크스 앞쪽 반원
func _ring_points(n: int, radius: float, phase_off: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	for i in n:
		var a := lerpf(-1.2, 1.2, (float(i) + 0.5) / float(n)) + phase_off
		out.append(global_position + fwd.rotated(Vector3.UP, a) * radius)
	return out


static func _spread(i: int) -> Vector3:
	return Vector3(sin(float(i) * 2.3), 0.0, cos(float(i) * 2.3)) * 0.8


## 소환수를 모두 없앤다(싸움이 처음으로 돌아갈 때, 스핑크스가 쓰러질 때).
func despawn_minions(fx: bool = true) -> void:
	for m in minions:
		if is_instance_valid(m) and not m.is_queued_for_deletion():
			if fx and m.is_inside_tree():
				CombatFx.explosion(m, m.global_position + Vector3.UP * 0.6, 1.0, Color(0.92, 0.8, 0.52, 0.5))
			m.queue_free()
	minions.clear()


func _exit_tree() -> void:
	despawn_minions(false)
