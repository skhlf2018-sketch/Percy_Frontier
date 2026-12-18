class_name Enemy
extends CharacterBody3D
## 적 공통 동작(기획서 §8.7, §14.4, §14.5).
## - 시각과 청각을 구분해 감지한다. 소리는 위치만 알려 주며, 무리형만 경고 울음으로 위치를 공유한다.
## - 공격은 전조(windup) → 판정(active) → 회복(recovery). 전조는 모양·색·소리로 스킬 「패리」가 통하는지(보스가 아닌지)를 알린다.
## - 생성 직후와 벽 너머에서는 공격하지 않는다.
## - 경직 저항이 있어 무한 경직이 불가능하다.
## - 어그로 규칙(사장님 결정, 모든 종 같음): 한번 플레이어를 쫓기 시작하면 시간이 지나도, 보이지 않아도 포기하지 않고
##   죽을 때까지 쫓는다. 플레이어가 AGGRO_RELEASE_STEPS걸음(1걸음 STEP_LENGTH m, 22.5m)보다 멀리 떨어질 때만 풀린다.
##   풀리면 순간이동하지 않고 걸어서 제자리로 돌아간다. 보스는 이 규칙 대신 싸움터 규칙(떠나면 처음으로)을 따른다.
## 종별 행동은 하위 클래스가 가상 함수를 덮어써서 정한다.

signal died(enemy: Enemy)
signal state_changed(state: int)

enum State { IDLE, INVESTIGATE, ALERT, CHASE, ATTACK, STAGGER, STUNNED, RETURN, FLEE, DEAD }
enum AttackPhase { NONE, WINDUP, ACTIVE, RECOVERY }

const GRAVITY := 20.0
const SPAWN_GRACE := 1.5
const PERCEPTION_INTERVAL := 0.15
## 어그로가 풀리는 거리: AGGRO_RELEASE_STEPS걸음 × STEP_LENGTH m(= 22.5m). 모든 종이 같은 값을 쓴다.
const AGGRO_RELEASE_STEPS := 30
const STEP_LENGTH := 0.75
## 풀리는 거리보다 멀리서 알아챈 경우(넓은 시야·총소리·저격): 처음 거리 + 이만큼을 넘어 멀어지면 풀린다.
## 다가올수록 이 한도도 줄어 22.5m까지 내려온다(최초 감지 거리는 종마다 그대로 둔다).
const AGGRO_FAR_MARGIN := 3.0
const INVESTIGATE_WAIT := 3.0
const ALERT_DELAY := 0.4
const PACK_CALL_DELAY := 0.35
const STAGGER_RESIST_GROWTH := 1.5
const STAGGER_RESIST_MAX := 4.0
const STAGGER_RESIST_RESET := 8.0
const POISE_REGEN_DELAY := 2.0
const RETURN_HEAL_PER_SEC := 0.3
const NAV_REPATH_INTERVAL := 0.2
const CORPSE_TIME := 3.0
const OBSERVE_RANGE := 35.0
## 이 무게 이상이면 끌려오지 않는다(스킬 「혀 당기기」는 대신 시전자를 끌어당긴다).
const PULL_MAX_MASS := 150.0
const PULL_MAX_SPEED := 40.0
## 노출(음파 탐지)된 적의 윤곽 색(벽 너머로도 보인다)
const EXPOSED_COLOR := Color(0.35, 0.95, 1.0, 0.22)

## 전조 덧칠 색: 스킬 「패리」가 통하는 공격(보스가 아닌 적)은 노랑, 보스의 공격은 빨강
const TELEGRAPH_PARRY_COLOR := Color(1.0, 0.82, 0.2)
const TELEGRAPH_HEAVY_COLOR := Color(1.0, 0.18, 0.12)

@export var data: EnemyData
## 매복: 플레이어가 가까이 오거나 소리가 나기 전까지 숨어 있다.
@export var ambush: bool = false
## 눈 높이(시야 판정 기준)
@export var eye_height: float = 1.0
## 날아다니는 적(중력 대신 땅 위 높이를 유지한다)
var flying: bool = false
var fly_height: float = 2.6
var _ground_y: float = 0.0
var _ground_timer: float = 0.0

var hp: float = 0.0
var state: int = State.IDLE
var status := StatusEffects.new()
var target: Player = null
var home_position := Vector3.ZERO
var home_yaw: float = 0.0
var last_known_position := Vector3.ZERO
## 0..1. 1이 되면 플레이어를 발견한다.
var awareness: float = 0.0
var poise: float = 0.0
## 생성한 야외 무리(EncounterGroup). 없을 수 있다.
var encounter: Node = null
## 보스가 불러낸 소환수(스핑크스의 미라·사막 고블린): 처치해도 재료·은화·무기를 떨어뜨리지 않는다(경험치·도감은 그대로).
var summoned: bool = false
## 주는 피해 배율(소환수는 약하게 부른다)
var damage_mult: float = 1.0
## 이 적을 쓰러뜨린 플레이어(처치·드롭의 주인). 멀티플레이가 되면 드롭은 이 플레이어에게만 보이고 주워진다.
var killed_by: Node = null

var _state_time: float = 0.0
var _perception_timer: float = 0.0
var _lost_sight_time: float = 0.0
## 이번 어그로가 풀리는 거리(멀리서 알아챘으면 처음엔 더 크고, 다가올수록 aggro_release_distance까지 준다)
var _aggro_limit: float = INF
var _spawn_grace: float = SPAWN_GRACE
var _stagger_mult: float = 1.0
var _stagger_mult_timer: float = 0.0
var _poise_regen_delay: float = 0.0
var _state_timer: float = 0.0
var _investigate_point := Vector3.ZERO
var _cooldowns: Dictionary = {}
var _attack: EnemyAttackData = null
var _attack_phase: int = AttackPhase.NONE
var _attack_timer: float = 0.0
var _attack_hit_done: bool = false
var _attack_dir := Vector3.FORWARD
var _nav: NavigationAgent3D
var _repath_timer: float = 0.0
var _hurtboxes: Array[Hurtbox] = []
var _visual: Node3D
var _geometry: Array[GeometryInstance3D] = []
var _hit_flash: float = 0.0
## 맞는 반응(보이는 것만, HitFeel이 부른다): 움찔 밀림과 근접 명중 때 동작 멈칫
var _react_push := Vector3.ZERO
var _react_left: float = 0.0
var _react_applied := Vector3.ZERO
var _react_left_pos := Vector3.ZERO
var _anim_freeze: float = 0.0
var _last_damaged_time: float = -100.0
var _clock: float = 0.0
var _observed: bool = false
var _pack_call_pending: float = -1.0
var _knockback := Vector3.ZERO
var _corpse_timer: float = 0.0
var _last_hit_zone: int = Hurtbox.Zone.NORMAL
var _sees_target: bool = false
## 끌려오는 중(스킬 「혀 당기기」): 목표 지점과 남은 시간
var _pull_to := Vector3.ZERO
var _pull_time: float = 0.0
## 절차적 모델과 동작(EnemyBody가 갖춘다). 예전 장면 모델이면 null.
var _rig: CreatureRig = null
var _anim: CreatureAnimator = null
var _fur: MeshInstance3D = null
var _prev_yaw: float = 0.0
## 총격 전조: 조준점과 붉은 조준선
var _aim_point := Vector3.ZERO
var _aim_locked: bool = false
var _laser: MeshInstance3D = null
var _path_ok: bool = false
## 동작 LOD: 멀거나 화면 밖이면 몇 프레임에 한 번만 뼈를 움직인다.
var _anim_skip: int = 0
var _anim_accum: float = 0.0
var _on_screen: bool = true

static var _overlay_cache: Dictionary = {}


func _ready() -> void:
	# 몬스터·보스 배율(사장님 결정, EnemyPower)을 데이터에 한 번 곱한다(이미 곱했으면 그대로).
	EnemyPower.ensure_all()
	EnemyPower.ensure(data)
	add_to_group(Hearing.ENEMY_GROUP)
	collision_layer = CombatLayers.ENEMY
	collision_mask = CombatLayers.WORLD | CombatLayers.ENEMY
	hp = data.max_hp
	poise = data.poise
	status.resistance = data.status_resistance()
	status.boss_rules = data.boss_status_rules
	home_position = global_position
	home_yaw = global_rotation.y
	_prev_yaw = global_rotation.y
	_perception_timer = randf() * PERCEPTION_INTERVAL
	if data.model_id != &"" and _rig == null:
		EnemyBody.build(self)
	_visual = get_node_or_null(^"Visual")
	if _visual:
		_collect_geometry(_visual)
	for hb in find_children("*", "Hurtbox", true, false):
		_hurtboxes.append(hb)
		hb.armor_broken.connect(_on_hurtbox_armor_broken)
	_nav = NavigationAgent3D.new()
	_nav.path_desired_distance = 0.7
	_nav.target_desired_distance = 0.9
	_nav.avoidance_enabled = false
	add_child(_nav)
	_on_ready()


func _collect_geometry(node: Node) -> void:
	for child in node.get_children():
		if _rig and child == _rig.fur:
			# 털 껍질은 덧칠 재질 대신 개체별 셰이더 값으로 물든다.
			_fur = child
		elif child is GeometryInstance3D:
			_geometry.append(child)
		_collect_geometry(child)


## EnemyBody가 모델과 동작기를 넘겨준다.
func set_body(rig: CreatureRig, anim: CreatureAnimator) -> void:
	_rig = rig
	_anim = anim


func rig() -> CreatureRig:
	return _rig


func animator() -> CreatureAnimator:
	return _anim


## 하위 클래스 초기화 지점
func _on_ready() -> void:
	pass


# --- 공개 조회 ---

func is_alive() -> bool:
	return state != State.DEAD


func is_engaged() -> bool:
	return state in [State.ALERT, State.CHASE, State.ATTACK, State.STAGGER, State.STUNNED]


## 머리 위에 표시할 이름(레벨과 위협 등급 포함). 정체를 숨기는 적은 덮어쓴다.
func display_label() -> String:
	var label := "%s  Lv %d" % [data.display_name, data.level]
	if data.threat_tier != EnemyData.ThreatTier.NORMAL:
		label += " · " + data.tier_label()
	return label


func health_ratio() -> float:
	return clampf(hp / data.max_hp, 0.0, 1.0)


func recently_damaged(window: float = 4.0) -> bool:
	return _clock - _last_damaged_time < window


## HUD 표시 위치(머리 위)
func marker_position() -> Vector3:
	return global_position + Vector3.UP * (eye_height + 0.55)


## 머리 위 체력바를 보일지(보스는 화면 아래 보스 체력바를 쓴다)
func shows_overhead_health() -> bool:
	return true


## 머리 위 이름표(이름·레벨·등급)를 보일지. 이름을 숨기는 적(보물상자 미믹)은 덮어쓴다.
func shows_name_tag() -> bool:
	return true


## HUD에 적으로 아예 드러내지 않을지(이름표·체력바·전조·조준 이름·나침반·지도 모두).
## 상자인 척하는 미믹처럼 정체를 숨긴 동안 true. HUD는 이 함수 하나로 묻는다.
func hidden_from_hud() -> bool:
	return false


## 보스인지(위협 등급 BOSS). 보스 판정은 이 함수 하나로 묻는다.
## 보스가 부른 소환수, 「동물의 왕-국의 분신」(정예), 보스전에 나오는 정예 몬스터는 보스가 아니다.
func is_boss() -> bool:
	return data != null and data.threat_tier == EnemyData.ThreatTier.BOSS


## 스킬 「패리」가 이 적의 공격에 통하는지(사장님 결정: 보스에게는 안 통한다).
func parry_skill_works() -> bool:
	return not is_boss()


## 공격한 쪽(DamageInfo.attacker)에게 스킬 「패리」가 통하는지. 보스가 아닌 적이어야 한다.
## 적이 아닌 것(성의 화살 함정 등)과 주인이 사라진 투사체에는 통하지 않는다.
static func parry_works_on(attacker: Node) -> bool:
	if attacker == null or not is_instance_valid(attacker) or not (attacker is Enemy):
		return false
	return (attacker as Enemy).parry_skill_works()


## 공격 전조 정보. 전조 중이 아니면 빈 사전.
## parryable: 스킬 「패리」가 통하는 공격인지(노란 ◇·짧은 두 음). 보스의 공격은 늘 false(빨간 ▲·낮은 울음).
func telegraph_info() -> Dictionary:
	if _attack == null or _attack_phase != AttackPhase.WINDUP:
		return {}
	var total := _attack.windup * _telegraph_mult()
	return {
		"parryable": parry_skill_works(),
		"progress": clampf(1.0 - _attack_timer / maxf(total, 0.01), 0.0, 1.0),
		"name": _attack.display_name,
	}


func _telegraph_mult() -> float:
	return float(Settings.difficulty_params().telegraph_mult)


# --- 물리 프레임 ---

func _physics_process(delta: float) -> void:
	_clock += delta
	if state == State.DEAD:
		_process_dead(delta)
		return
	_state_time += delta
	_spawn_grace = maxf(0.0, _spawn_grace - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	for id in _cooldowns.keys():
		_cooldowns[id] -= delta
		if _cooldowns[id] <= 0.0:
			_cooldowns.erase(id)
	_tick_poise(delta)
	var moving := Vector2(velocity.x, velocity.z).length() > 0.4
	var dot := status.tick(delta, moving)
	if dot > 0.0:
		_apply_damage(dot, null, Hurtbox.Zone.NORMAL)
		if state == State.DEAD:
			return
	if _pack_call_pending >= 0.0:
		_pack_call_pending -= delta
		if _pack_call_pending < 0.0:
			_call_pack()
	_perception_timer -= delta
	if _perception_timer <= 0.0:
		_perception_timer = PERCEPTION_INTERVAL
		_perceive()
	if status.is_frozen():
		if _attack:
			_end_attack(false)
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		_process_state(delta)
	if _pull_time > 0.0:
		_process_pull(delta)
	if flying:
		_fly(delta)
	elif not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = maxf(velocity.y, -1.0)
	# 밀림은 이번 프레임의 이동에만 더하고 속도에 남기지 않는다. 예전에는 velocity에 그대로 더해 두어
	# 다음 프레임에 또 더해지며 쌓였다(맞은 사막 고블린이 초속 50m로 옆으로 미끄러져 수십 m 날아가던 버그).
	var steer := velocity
	var push := Vector3(_knockback.x, 0.0, _knockback.z)
	if push.length_squared() > 0.01:
		velocity += push
		_knockback = _knockback.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * delta))
	else:
		push = Vector3.ZERO
	move_and_slide()
	if push != Vector3.ZERO:
		_restore_steering(steer)
	_check_charge_crash()
	_after_move(delta)
	_update_overlay()
	_update_laser()


## 밀림을 뺀 원래 걸음 속도로 되돌린다(세로 속도는 이동 결과를 따른다). 벽에 닿았으면 벽을 파고드는 쪽은 깎는다.
func _restore_steering(steer: Vector3) -> void:
	var hv := Vector3(steer.x, 0.0, steer.z)
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		n.y = 0.0
		if n.length_squared() < 0.01:
			continue
		n = n.normalized()
		var into := hv.dot(n)
		if into < 0.0:
			hv -= n * into
	velocity.x = hv.x
	velocity.z = hv.z


## 지금 밀리는 속도(m/s, 테스트·연출용)
func knockback_speed() -> float:
	return Vector2(_knockback.x, _knockback.z).length()


func _after_move(_delta: float) -> void:
	pass


## 끌려올 수 있는 몸인지(살아 있고 가벼운 몸)
func can_be_pulled() -> bool:
	return state != State.DEAD and data.mass_kg < PULL_MAX_MASS


## 끌려온다(스킬 「혀 당기기」): duration 동안 point 쪽으로 곧게 끌려오고, 끌려오는 동안과 그 뒤 잠깐 경직된다.
## 무거운 몸이면 끌려오지 않고 false.
func pull_toward(point: Vector3, duration: float) -> bool:
	if not can_be_pulled():
		return false
	_pull_to = point
	_pull_time = maxf(duration, 0.05)
	stagger(_pull_time + 0.6, true)
	return true


func _process_pull(delta: float) -> void:
	var to := _pull_to - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.2:
		_pull_time = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var v := to / dist * minf(dist / maxf(_pull_time, delta), PULL_MAX_SPEED)
	velocity.x = v.x
	velocity.z = v.z
	_pull_time = maxf(0.0, _pull_time - delta)


## 나는 적: 땅 위 목표 높이로 오르내린다.
func _fly(delta: float) -> void:
	_ground_timer -= delta
	if _ground_timer <= 0.0:
		_ground_timer = 0.25
		var space := get_world_3d().direct_space_state
		unbury(space)
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 2.0, global_position + Vector3.DOWN * 30.0,
			CombatLayers.WORLD)
		var hit := space.intersect_ray(q)
		_ground_y = hit.position.y if not hit.is_empty() else global_position.y - fly_height
	var want := _fly_target_y()
	velocity.y = clampf((want - global_position.y) * 3.0, -7.0, 7.0)


## 지형(높이 지도)은 두께 없는 면이라, 몸이 그 밑으로 빠지면 위로 날아도 면 뒤쪽에 막혀 못 올라온다
## (모래 독수리가 땅에 끼어 날갯짓만 하던 버그). 위로 쏜 광선이 면의 뒤쪽에만 닿으면 땅속이므로 면 위로 꺼낸다.
## 천장처럼 앞면이 아래를 보는 면은 앞면으로 닿으므로 건드리지 않는다. 꺼냈으면 true.
func unbury(space: PhysicsDirectSpaceState3D) -> bool:
	var from := global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 8.0, CombatLayers.WORLD)
	q.hit_back_faces = true
	var back := space.intersect_ray(q)
	if back.is_empty():
		return false
	var back_y := (back.position as Vector3).y
	q.hit_back_faces = false
	var front := space.intersect_ray(q)
	if not front.is_empty() and (front.position as Vector3).y <= back_y + 0.01:
		return false
	global_position.y = back_y + 0.8
	velocity.y = maxf(velocity.y, 0.0)
	_ground_y = back_y
	reset_physics_interpolation()
	return true


func _fly_target_y() -> float:
	return _ground_y + fly_height


## EnemyBody가 모델을 입힌 뒤 부른다(종별 부품: 장갑판, 포자 주머니 등).
func _on_body_built(_rig_node: CreatureRig) -> void:
	pass


## 돌진(벽 충돌 기절이 있는 공격) 중 벽에 부딪히면 스스로 기절한다.
## 보스는 부딪혀도 기절하지 않는다(사장님 결정 2026-12): 돌진이 벽·바위에 막히면 그 자리에 멈추고
## 평소의 회복 동작으로 넘어간다(벽에 끼어 계속 밀지 않게). 데이터의 wall_stun이 남아 있어도 보스는 기절하지 않는다.
func _check_charge_crash() -> void:
	if state != State.ATTACK or _attack == null or _attack.kind != EnemyAttackData.Kind.CHARGE:
		return
	if _attack_phase != AttackPhase.ACTIVE:
		return
	var boss := is_boss()
	if _attack.wall_stun <= 0.0 and not boss:
		return
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var other := col.get_collider()
		if other is Enemy or other is Player:
			continue
		if col.get_normal().dot(_attack_dir) < -0.6 and _attack.move_speed >= 6.0:
			if boss:
				_bump_wall()
			else:
				_crash(_attack.wall_stun)
			return


## 보스의 돌진이 벽에 막혔다: 기절하지 않고 멈춰 회복 동작으로 넘어간다(맞히기 판정도 끝난다).
func _bump_wall() -> void:
	Sfx.play_at(&"wall_crash", global_position + Vector3.UP * eye_height, -4.0, 0.8)
	velocity.x = 0.0
	velocity.z = 0.0
	_attack_hit_done = true
	_attack_phase = AttackPhase.RECOVERY
	_attack_timer = _attack.recovery


func _crash(stun_time: float) -> void:
	Sfx.play_at(&"wall_crash", global_position + Vector3.UP * eye_height)
	CombatFx.impact(self, global_position - global_basis.z * 0.6 + Vector3.UP * eye_height * 0.7, Color(0.85, 0.8, 0.7), 0.4, 0.3)
	var p := _find_player()
	if p and p.global_position.distance_to(global_position) < 12.0:
		p.camera_rig.add_trauma(clampf(data.mass_kg / 1000.0, 0.08, 0.35))
	Hearing.emit(get_tree(), global_position, 16.0, self, Hearing.Kind.IMPACT)
	_end_attack(true)
	if stun_time > 0.0:
		_state_timer = stun_time
		_set_state(State.STUNNED)


func _process(delta: float) -> void:
	if _react_left > 0.0 or _react_applied != Vector3.ZERO:
		_update_hit_react(delta)
	if _anim == null or state == State.DEAD:
		return
	if _anim_freeze > 0.0:
		# 근접 명중의 멈칫(국소 히트스톱): 동작만 잠깐 멈춘다. 판정·이동은 그대로다.
		_anim_freeze -= delta
		return
	# 멀거나 화면 밖이면 뼈 갱신을 줄인다(쌓인 시간만큼 한 번에 움직인다).
	_anim_accum += delta
	_anim_skip -= 1
	if _anim_skip > 0:
		return
	var cam := get_viewport().get_camera_3d()
	var dist := cam.global_position.distance_to(global_position) if cam else 0.0
	var every := 1
	if not _on_screen:
		every = 8
	elif dist > 70.0:
		every = 4
	elif dist > 35.0:
		every = 2
	_anim_skip = every
	_animate(_anim_accum)
	_anim_accum = 0.0


## 맞는 반응(보이는 것만): 맞은 방향(dir, 세계)으로 몸이 홱 밀렸다가 돌아오고, freeze초 동안 동작이 멈칫한다.
## 약점이면 하얀 번쩍임을 조금 더 길게 한다. 판정·이동·경직·넉백 규칙은 바꾸지 않는다.
## 보스는 덩치가 커서 아주 조금만 움찔한다.
func hit_react(dir: Vector3, strength: float, freeze: float = 0.0, weak: bool = false) -> void:
	if state == State.DEAD or _visual == null:
		return
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.0001:
		flat = -global_basis.z
	var amount := clampf(strength, 0.0, 1.6) * (0.035 if is_boss() else 0.09)
	_react_push = flat.normalized() * amount + Vector3.DOWN * amount * 0.25
	_react_left = HIT_REACT_TIME
	_anim_freeze = maxf(_anim_freeze, freeze)
	if weak:
		_hit_flash = maxf(_hit_flash, 0.12)


const HIT_REACT_TIME := 0.16


func _update_hit_react(delta: float) -> void:
	if _visual == null or not is_instance_valid(_visual):
		_react_left = 0.0
		_react_applied = Vector3.ZERO
		return
	# 종별 스크립트가 _visual.position을 직접 정했으면 그 값을 바탕으로 삼는다(움찔이 쌓이지 않게).
	var base := _visual.position
	if base.is_equal_approx(_react_left_pos):
		base -= _react_applied
	_react_left = maxf(0.0, _react_left - delta)
	var offset := Vector3.ZERO
	if _react_left > 0.0 and state != State.DEAD:
		var k := _react_left / HIT_REACT_TIME
		var parent_basis := (_visual.get_parent() as Node3D).global_basis if _visual.get_parent() is Node3D else Basis()
		offset = parent_basis.inverse() * (_react_push * k * k)
	_visual.position = base + offset
	_react_applied = offset
	_react_left_pos = _visual.position


## 절차적 동작: 이동 속도, 대상을 향한 고개, 행동 자세를 넘긴다.
func _animate(delta: float) -> void:
	var hv := Vector2(velocity.x, velocity.z)
	_anim.speed = hv.length() * (1.0 if not status.is_frozen() else 0.0)
	var yaw := global_rotation.y
	_anim.turn_rate = angle_difference(_prev_yaw, yaw) / maxf(delta, 0.001)
	_prev_yaw = yaw
	var look_yaw := 0.0
	var look_pitch := 0.0
	if target and is_instance_valid(target) and state != State.RETURN:
		var local := to_local(target.get_eye_position())
		look_yaw = clampf(atan2(-local.x, -local.z), -1.1, 1.1)
		look_pitch = clampf(atan2(local.y - eye_height, Vector2(local.x, local.z).length()), -0.6, 0.6)
	_anim.look_yaw = lerp_angle(_anim.look_yaw, look_yaw, 1.0 - exp(-6.0 * delta))
	_anim.look_pitch = lerpf(_anim.look_pitch, look_pitch, 1.0 - exp(-6.0 * delta))
	_anim.action = _anim_action()
	_anim.action_weight = 1.0
	_anim.update(delta)


## 지금 상태에 맞는 동작 자세. 종별 스크립트가 덮어쓴다.
func _anim_action() -> StringName:
	match state:
		State.STAGGER:
			return &"stagger"
		State.STUNNED:
			return &"stun"
		State.ATTACK:
			if _attack == null:
				return &""
			match _attack_phase:
				AttackPhase.WINDUP:
					match _attack.kind:
						EnemyAttackData.Kind.PROJECTILE:
							return &"throw_windup"
						EnemyAttackData.Kind.SHOT:
							return &"aim"
						EnemyAttackData.Kind.SPECIAL:
							return &"cast"
					return &"windup"
				AttackPhase.ACTIVE, AttackPhase.RECOVERY:
					match _attack.kind:
						EnemyAttackData.Kind.LUNGE, EnemyAttackData.Kind.CHARGE:
							return &"lunge"
						EnemyAttackData.Kind.PROJECTILE:
							return &"throw"
						EnemyAttackData.Kind.SHOT:
							return &"aim"
						EnemyAttackData.Kind.SPECIAL:
							return &"cast"
					return &"strike"
	return &""


func _set_state(new_state: int) -> void:
	if state == new_state:
		return
	if state == State.ATTACK and new_state != State.ATTACK:
		_release_token()
	state = new_state
	_state_time = 0.0
	state_changed.emit(new_state)


func _process_state(delta: float) -> void:
	match state:
		State.IDLE:
			_process_idle(delta)
		State.INVESTIGATE:
			_process_investigate(delta)
		State.ALERT:
			_stop(delta)
			if target:
				_face_toward(target.global_position, delta)
			if _state_time >= ALERT_DELAY:
				_set_state(State.CHASE)
		State.CHASE:
			_process_chase(delta)
		State.ATTACK:
			_process_attack(delta)
		State.STAGGER, State.STUNNED:
			_stop(delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_set_state(State.CHASE if target else State.RETURN)
		State.RETURN:
			_process_return(delta)
		State.FLEE:
			_process_flee(delta)


# --- 상태별 처리(하위 클래스에서 덮어쓸 수 있다) ---

func _process_idle(delta: float) -> void:
	_stop(delta)


func _process_investigate(delta: float) -> void:
	if global_position.distance_to(_investigate_point) > 1.5 and _state_time < 12.0:
		_move_toward(_investigate_point, data.walk_speed, delta)
		return
	_stop(delta)
	_state_timer -= delta
	rotate_y(delta * 0.8)
	if _state_timer <= 0.0:
		_set_state(State.RETURN)


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if _try_start_attack():
		return
	_move_toward(last_known_position, data.run_speed, delta)
	if _sees_target:
		_face_toward(target.global_position, delta)


func _process_return(delta: float) -> void:
	hp = minf(data.max_hp, hp + data.max_hp * RETURN_HEAL_PER_SEC * delta)
	# 땅 위 거리로 잰다(날아다니는 적은 제자리 위 공중에 머문다).
	if Vector2(global_position.x - home_position.x, global_position.z - home_position.z).length() > 1.2:
		_move_toward(home_position, data.run_speed * 0.8, delta)
		return
	_stop(delta)
	hp = data.max_hp
	poise = data.poise
	status.clear_all()
	awareness = 0.0
	_set_state(State.IDLE)


## 잠깐 물러난다(크게 다친 늑대·토끼). 어그로 규칙에 따라 포기하지 않고 곧 다시 쫓는다.
func _process_flee(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not target.alive:
		_lose_target()
		return
	if _state_time > 3.5:
		_set_state(State.CHASE)
		return
	var away := global_position - target.global_position
	away.y = 0.0
	_move_toward(global_position + away.normalized() * 6.0, data.run_speed, delta)


# --- 감지 ---

func _find_player() -> Player:
	if target and is_instance_valid(target):
		return target
	var players := get_tree().get_nodes_in_group(&"player")
	return players[0] if players.size() > 0 else null


func can_see(p: Player) -> bool:
	if p == null or not p.alive or data.sight_range <= 0.0 or p.is_concealed():
		return false
	var eye := global_position + Vector3.UP * eye_height
	var point := p.get_chest_position()
	var to := point - eye
	var dist := to.length()
	var sight := data.sight_range * (0.6 if p.crouching else 1.0)
	if dist > sight:
		return false
	if dist > data.proximity_sense:
		var fwd := -global_basis.z
		fwd.y = 0.0
		var flat := Vector3(to.x, 0.0, to.z)
		if fwd.length_squared() > 0.0001 and flat.length_squared() > 0.0001:
			if rad_to_deg(fwd.angle_to(flat)) > data.sight_fov_deg * 0.5:
				return false
	return CombatQuery.has_line_of_sight(get_world_3d(), eye, point)


func _perceive() -> void:
	var p := _find_player()
	if p == null:
		return
	if not p.alive:
		if target:
			_lose_target()
		return
	_sees_target = can_see(p)
	_check_observed(p)
	match state:
		State.IDLE, State.INVESTIGATE, State.RETURN:
			if _sees_target:
				var dist := global_position.distance_to(p.global_position)
				var rate := lerpf(3.5, 0.7, clampf(dist / maxf(data.sight_range, 1.0), 0.0, 1.0))
				if p.crouching:
					rate *= 0.5
				awareness += rate * PERCEPTION_INTERVAL
				if awareness >= 1.0 or dist <= data.proximity_sense:
					alert(p)
			else:
				awareness = maxf(0.0, awareness - 0.25 * PERCEPTION_INTERVAL)
		State.ALERT, State.CHASE, State.ATTACK, State.STAGGER, State.STUNNED, State.FLEE:
			# 어그로가 끌린 동안은 보이지 않아도 쫓는다(시간이 지나 포기하지 않는다). 공격은 보일 때만 한다.
			last_known_position = p.global_position
			if _sees_target:
				_lost_sight_time = 0.0
				p.mark_combat()
			else:
				_lost_sight_time += PERCEPTION_INTERVAL
			if target == p and beyond_aggro_range(p):
				_lose_target()


## 어그로가 풀리는 기본 거리(m): 30걸음 × 0.75m = 22.5m
static func aggro_release_distance() -> float:
	return float(AGGRO_RELEASE_STEPS) * STEP_LENGTH


## 플레이어와의 땅 위 거리
func flat_distance_to(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


## 이 종이 거리 규칙으로 어그로를 푸는지(보스는 싸움터 규칙을 따른다)
func releases_aggro_by_distance() -> bool:
	return not is_boss()


## 플레이어가 어그로가 풀리는 거리보다 멀리 떨어졌는지(풀리는 한도는 다가올수록 22.5m까지 준다).
func beyond_aggro_range(p: Player) -> bool:
	if p == null or not releases_aggro_by_distance():
		return false
	var dist := flat_distance_to(p.global_position)
	_aggro_limit = maxf(aggro_release_distance(), minf(_aggro_limit, dist + AGGRO_FAR_MARGIN))
	return dist > _aggro_limit


## 지금 어그로가 풀리는 거리(테스트·표시용)
func aggro_limit() -> float:
	return _aggro_limit


## 플레이어가 이 적을 충분히 보았으면 도감에 관찰로 기록한다.
func _check_observed(p: Player) -> void:
	if _observed or not data.in_catalog:
		return
	var eye := p.get_eye_position()
	var center := global_position + Vector3.UP * eye_height * 0.6
	if eye.distance_to(center) > OBSERVE_RANGE:
		return
	var look := -p.look_basis().z
	if look.dot((center - eye).normalized()) < cos(deg_to_rad(35.0)):
		return
	if not CombatQuery.has_line_of_sight(get_world_3d(), eye, center):
		return
	_observed = true
	GameState.bestiary.record(data, Bestiary.Event.OBSERVE)


func hear_noise(position: Vector3, radius: float, _source: Node, kind: int) -> void:
	if state == State.DEAD or data.sight_range <= 0.0:
		return
	var dist := global_position.distance_to(position)
	var reach := radius * data.hearing_mult
	if dist > reach:
		return
	var eye := global_position + Vector3.UP * eye_height
	if dist > reach * 0.5 and not CombatQuery.has_line_of_sight(get_world_3d(), eye, position + Vector3.UP * 0.5):
		return
	match state:
		State.IDLE, State.RETURN, State.INVESTIGATE:
			if kind == Hearing.Kind.GUNSHOT or kind == Hearing.Kind.EXPLOSION:
				awareness = maxf(awareness, 0.5)
			_investigate(position)
		State.CHASE:
			if not _sees_target:
				last_known_position = position


func _investigate(point: Vector3) -> void:
	_investigate_point = point
	_state_timer = INVESTIGATE_WAIT
	_on_disturbed()
	_set_state(State.INVESTIGATE)


## 매복 등에서 깨어날 때(하위 클래스)
func _on_disturbed() -> void:
	pass


## 플레이어를 발견했다. 무리형은 잠시 뒤 경고 울음으로 주변 무리를 부른다.
func alert(p: Player) -> void:
	if state == State.DEAD or p == null:
		return
	var was_engaged := is_engaged() or state == State.FLEE
	target = p
	last_known_position = p.global_position
	awareness = 1.0
	_lost_sight_time = 0.0
	p.mark_combat()
	_on_disturbed()
	if not was_engaged:
		# 새 어그로: 멀리서 알아챘으면 그 거리 + 여유까지는 풀리지 않는다.
		_aggro_limit = maxf(aggro_release_distance(), flat_distance_to(p.global_position) + AGGRO_FAR_MARGIN)
		_set_state(State.ALERT)
		if data.pack_alert_radius > 0.0:
			_pack_call_pending = PACK_CALL_DELAY
		_on_alerted()
	if encounter and encounter.has_method("notify_engaged"):
		encounter.notify_engaged()


func _on_alerted() -> void:
	pass


func _call_pack() -> void:
	if target == null or state == State.DEAD:
		return
	Sfx.play_at(&"rabbit_squeal", global_position + Vector3.UP * 0.5)
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if e == self or not (e is Enemy) or not e.is_alive():
			continue
		if e.data.id != data.id:
			continue
		if e.global_position.distance_to(global_position) <= data.pack_alert_radius:
			e.alert(target)


func _lose_target() -> void:
	_release_token()
	if _attack:
		_end_attack(false)
	target = null
	_sees_target = false
	_aggro_limit = INF
	_set_state(State.RETURN)


# --- 이동 ---

func _move_toward(point: Vector3, speed: float, delta: float) -> void:
	var dir := _nav_direction(point, delta)
	var desired := dir * speed * status.move_multiplier()
	desired += _separation() * speed * 0.5
	var accel := 18.0 if is_on_floor() else 4.0
	var hv := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3(desired.x, 0.0, desired.z), accel * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	if dir.length_squared() > 0.001:
		_face_direction(dir, delta)


func _nav_direction(point: Vector3, delta: float) -> Vector3:
	_repath_timer -= delta
	if _repath_timer <= 0.0 or _nav.target_position.distance_to(point) > 2.0:
		_repath_timer = NAV_REPATH_INTERVAL
		_nav.target_position = point
	var next := point
	if NavigationServer3D.map_get_iteration_id(_nav.get_navigation_map()) > 0 and not _nav.is_navigation_finished():
		var candidate := _nav.get_next_path_position()
		# 이 자리의 내비게이션 구역이 아직 지도에 들어오지 않았으면(굽는 중) 길이 엉뚱한 구역에서 시작한다.
		# 그때는 목표로 곧장 간다. 길 전체를 꺼내 보는 일은 길을 새로 찾을 때만 한다.
		if _repath_timer == NAV_REPATH_INTERVAL:
			var path := _nav.get_current_navigation_path()
			_path_ok = not path.is_empty() and Vector2(path[0].x - global_position.x, path[0].z - global_position.z).length() < 3.0
		if _path_ok:
			next = candidate
	var dir := next - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0025:
		dir = point - global_position
		dir.y = 0.0
	return dir.normalized() if dir.length_squared() > 0.0001 else Vector3.ZERO


## 같은 무리끼리 겹치지 않도록 밀어낸다(야외 무리는 같은 무리 안에서만 본다).
func _separation() -> Vector3:
	var push := Vector3.ZERO
	var others: Array = encounter.members if encounter and "members" in encounter else get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP)
	for e in others:
		if e == self or not is_instance_valid(e) or not (e is Node3D):
			continue
		var d: Vector3 = global_position - e.global_position
		d.y = 0.0
		var dist := d.length()
		if dist > 0.01 and dist < 1.6:
			push += d / dist * (1.6 - dist) / 1.6
	return push


func _stop(delta: float) -> void:
	var hv := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, 30.0 * delta)
	velocity.x = hv.x
	velocity.z = hv.z


func _face_direction(dir: Vector3, delta: float) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.0001:
		return
	var desired := atan2(-flat.x, -flat.z)
	var max_step := deg_to_rad(data.turn_speed_deg) * delta * status.move_multiplier()
	rotation.y = rotate_toward(rotation.y, desired, max_step)


func _face_toward(point: Vector3, delta: float) -> void:
	_face_direction(point - global_position, delta)


func facing_angle_to(point: Vector3) -> float:
	var fwd := -global_basis.z
	fwd.y = 0.0
	var to := point - global_position
	to.y = 0.0
	if fwd.length_squared() < 0.0001 or to.length_squared() < 0.0001:
		return 0.0
	return rad_to_deg(fwd.angle_to(to))


# --- 공격 ---

## 사거리·쿨다운·시야·공격권을 확인해 공격을 시작한다.
func _try_start_attack() -> bool:
	if target == null or _spawn_grace > 0.0 or not _sees_target:
		return false
	var dist := global_position.distance_to(target.global_position)
	var options: Array[EnemyAttackData] = []
	var total := 0.0
	for a in data.attacks:
		if _cooldowns.has(a.id) or dist < a.min_range or dist > a.max_range:
			continue
		if not _attack_allowed(a):
			continue
		options.append(a)
		total += a.weight
	if options.is_empty():
		return false
	var pick := randf() * total
	var chosen: EnemyAttackData = options[0]
	for a in options:
		pick -= a.weight
		if pick <= 0.0:
			chosen = a
			break
	if not target.request_attack_token(self, chosen.token_group):
		return false
	_start_attack(chosen)
	return true


## 하위 클래스가 공격별 추가 조건(정면을 보고 있는지 등)을 건다.
func _attack_allowed(_attack_data: EnemyAttackData) -> bool:
	return true


func _start_attack(a: EnemyAttackData) -> void:
	_attack = a
	_attack_phase = AttackPhase.WINDUP
	_attack_timer = a.windup * _telegraph_mult()
	_attack_hit_done = false
	_attack_dir = _flat_dir_to(target.global_position)
	_aim_locked = false
	_aim_point = target.get_chest_position()
	_set_state(State.ATTACK)
	var sound := &"tele_parry" if parry_skill_works() else &"tele_heavy"
	Sfx.play_at(sound, global_position + Vector3.UP * eye_height, 2.0)
	var bleed := status.on_action()
	if bleed > 0.0:
		_apply_damage(bleed, null, Hurtbox.Zone.NORMAL)
	_on_attack_windup(a)


func _flat_dir_to(point: Vector3) -> Vector3:
	var d := point - global_position
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.0001 else -global_basis.z


func _on_attack_windup(_a: EnemyAttackData) -> void:
	pass


func _on_attack_active(_a: EnemyAttackData) -> void:
	pass


func _process_attack(delta: float) -> void:
	if _attack == null:
		_set_state(State.CHASE)
		return
	match _attack_phase:
		AttackPhase.WINDUP:
			_stop(delta)
			if target:
				# 돌진·뛰어들기 방향은 전조가 끝나는 순간 고정된다.
				if not _aim_locked:
					_attack_dir = _flat_dir_to(target.global_position)
				_face_direction(_attack_dir, delta)
				# 총격: 발사 직전까지 조준을 따라가다 고정한다(고정된 선에서 비키면 피한다).
				if _attack.kind == EnemyAttackData.Kind.SHOT and not _aim_locked:
					_aim_point = target.get_chest_position()
					if _attack_timer <= _attack.aim_lock * _telegraph_mult():
						_aim_locked = true
						_on_aim_locked(_attack)
			_attack_timer -= delta
			if _attack_timer <= 0.0:
				_attack_phase = AttackPhase.ACTIVE
				_attack_timer = _attack.active_time
				if _attack.kind != EnemyAttackData.Kind.PROJECTILE and _attack.kind != EnemyAttackData.Kind.SHOT:
					_attack_dir = -global_basis.z
				_attack_dir.y = 0.0
				_attack_dir = _attack_dir.normalized()
				_on_attack_active(_attack)
				# 공격이 시작되자마자 스스로 죽는 종(부푼 포자낭)은 여기서 공격이 비워진다.
				if _attack == null:
					return
				match _attack.kind:
					EnemyAttackData.Kind.STRIKE:
						_try_hit_target(_attack)
					EnemyAttackData.Kind.PROJECTILE:
						_fire_projectile(_attack)
					EnemyAttackData.Kind.SHOT:
						_fire_shot(_attack)
		AttackPhase.ACTIVE:
			match _attack.kind:
				EnemyAttackData.Kind.LUNGE, EnemyAttackData.Kind.CHARGE:
					velocity.x = _attack_dir.x * _attack.move_speed * status.move_multiplier()
					velocity.z = _attack_dir.z * _attack.move_speed * status.move_multiplier()
					if not _attack_hit_done:
						_try_hit_target(_attack)
				_:
					_stop(delta)
			_attack_timer -= delta
			if _attack_timer <= 0.0:
				_attack_phase = AttackPhase.RECOVERY
				_attack_timer = _attack.recovery
				# 뛰어들기는 착지하며 곧 멈춘다(판정이 끝난 뒤 미끄러져 플레이어를 지나치지 않게).
				if _attack.kind == EnemyAttackData.Kind.LUNGE:
					velocity.x *= 0.25
					velocity.z *= 0.25
		AttackPhase.RECOVERY:
			_stop(delta)
			_attack_timer -= delta
			if _attack_timer <= 0.0:
				_end_attack(true)


func _end_attack(completed: bool) -> void:
	if _attack and completed:
		_cooldowns[_attack.id] = _attack.cooldown * float(Settings.difficulty_params().attack_cooldown_mult)
	elif _attack:
		_cooldowns[_attack.id] = _attack.cooldown * 0.5
	_attack = null
	_attack_phase = AttackPhase.NONE
	_aim_locked = false
	_release_token()
	if state == State.ATTACK:
		_set_state(State.CHASE if target else State.RETURN)


func _release_token() -> void:
	if target and is_instance_valid(target):
		target.release_attack_token(self)


## 판정 범위 안에 있고 벽에 가리지 않았으면 플레이어를 맞힌다(기획서 §8.7: 벽 너머 공격 금지).
func _try_hit_target(a: EnemyAttackData) -> bool:
	if target == null or not target.alive or _attack_hit_done:
		return false
	var to := target.global_position - global_position
	to.y = 0.0
	if to.length() > a.reach + Player.RADIUS:
		return false
	if to.length_squared() > 0.0001 and rad_to_deg(_attack_dir.angle_to(to)) > a.hit_angle_deg * 0.5:
		return false
	var eye := global_position + Vector3.UP * eye_height
	if not CombatQuery.has_line_of_sight(get_world_3d(), eye, target.get_chest_position()):
		return false
	_attack_hit_done = true
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = a.parryable
	info.status_buildup = a.status_buildup()
	info.knockback = a.knockback
	info.direction = _attack_dir
	info.hit_position = global_position
	target.receive_enemy_attack(info)
	return true


## 곡사 투사체. 비행 시간 동안의 이동을 일부만 예측해 공정하게 피할 수 있게 한다.
func _fire_projectile(a: EnemyAttackData) -> void:
	if target == null:
		return
	var origin := _projectile_origin()
	var aim_point := target.global_position + Vector3.UP * 0.9
	var flight := origin.distance_to(aim_point) / maxf(a.projectile_speed, 1.0)
	aim_point += Vector3(target.velocity.x, 0.0, target.velocity.z) * flight * 0.5
	_launch_projectile(a, origin, aim_point)


## 같은 공격으로 투사체 여러 개를 부채꼴로 던진다(선인장 가시, 스핑크스의 모래 구슬). 가운데 한 발은 대상을 노린다.
func _fire_projectile_fan(a: EnemyAttackData, count: int, spread_deg: float) -> void:
	if target == null:
		return
	var origin := _projectile_origin()
	var aim_point := target.global_position + Vector3.UP * 0.9
	var flight := origin.distance_to(aim_point) / maxf(a.projectile_speed, 1.0)
	aim_point += Vector3(target.velocity.x, 0.0, target.velocity.z) * flight * 0.5
	var rel := aim_point - origin
	for i in count:
		var ang := deg_to_rad(spread_deg) * (float(i) - float(count - 1) * 0.5)
		_launch_projectile(a, origin, origin + rel.rotated(Vector3.UP, ang))


## 투사체가 나가는 자리(종별로 입·손 등)
func _projectile_origin() -> Vector3:
	return global_position + Vector3.UP * (eye_height + 0.3)


func _launch_projectile(a: EnemyAttackData, origin: Vector3, aim_point: Vector3) -> void:
	var vel := ballistic_velocity(origin, aim_point, a.projectile_speed, a.projectile_gravity)
	var color := _projectile_color()
	var p := Projectile.create(color, 0.16 * _projectile_size(), 1.0)
	p.collision_mask = CombatLayers.ENEMY_ATTACK_MASK
	p.collide_with_areas = false
	p.gravity = a.projectile_gravity
	p.life = 5.0
	# 발사한 적이 먼저 죽어도 폭발이 일어나도록 self를 잡지 않는 람다와 약한 참조를 쓴다.
	var attack := a
	var attacker_ref: WeakRef = weakref(self)
	var sound := _projectile_blast_sound()
	var mult := damage_mult
	p.on_hit = func(hit: Dictionary) -> void: Enemy.projectile_blast(p, attack, hit.position, attacker_ref, color, sound, mult)
	p.on_expire = func() -> void: Enemy.projectile_blast(p, attack, p.global_position, attacker_ref, color, sound, mult)
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_tree().root
	p.launch(parent, origin, vel)


## 투사체 색·크기·터지는 소리(종별로 바꾼다: 진흙 덩이 등)
func _projectile_color() -> Color:
	return Color(1.0, 0.5, 0.15)


func _projectile_size() -> float:
	return 1.0


func _projectile_blast_sound() -> StringName:
	return &"sac_burst"


## 투사체 폭발: 범위 안의 플레이어에게 막을 수 없는 피해(회피 무적으로 피할 수 있고, 보스의 탄이 아니면 스킬 「패리」로 받아칠 수 있다).
static func projectile_blast(ctx: Node3D, a: EnemyAttackData, position: Vector3, attacker_ref: WeakRef,
		color := Color(1.0, 0.5, 0.15), sound := &"sac_burst", dmg_mult: float = 1.0) -> void:
	CombatFx.explosion(ctx, position, a.projectile_blast_radius, color)
	Sfx.play_at(sound, position)
	if ctx == null or not ctx.is_inside_tree():
		return
	var players := ctx.get_tree().get_nodes_in_group(&"player")
	if players.is_empty():
		return
	var p: Player = players[0]
	if not p.alive:
		return
	var center := position + Vector3.UP * 0.3
	if p.get_chest_position().distance_to(center) > a.projectile_blast_radius + 0.4:
		return
	if not CombatQuery.has_line_of_sight(p.get_world_3d(), center, p.get_chest_position()):
		return
	var info := DamageInfo.create(a.damage * dmg_mult, DamageInfo.Kind.ENEMY_PROJECTILE, attacker_ref.get_ref())
	info.parryable = false
	info.status_buildup = a.status_buildup()
	info.knockback = a.knockback
	info.direction = (p.global_position - position).normalized()
	info.hit_position = position
	p.receive_area_damage(info)


## 총구 위치(총격·조준선의 시작점). 무기를 든 종은 손의 무기 끝을 쓴다.
func muzzle_position() -> Vector3:
	return global_position + Vector3.UP * eye_height - global_basis.z * 0.35


func _on_aim_locked(_a: EnemyAttackData) -> void:
	Sfx.play_at(&"tele_heavy", muzzle_position(), -4.0, 1.6)


## 총격: 고정된 조준선을 따라 즉시 맞힌다. 선이 플레이어 몸에서 0.5m 안을 지나면 명중.
func _fire_shot(a: EnemyAttackData) -> void:
	var from := muzzle_position()
	var dir := (_aim_point - from)
	dir = dir.normalized() if dir.length_squared() > 0.0001 else -global_basis.z
	var to := from + dir * a.max_range * 1.15
	var q := PhysicsRayQueryParameters3D.create(from, to, CombatLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = to if hit.is_empty() else hit.position
	CombatFx.tracer(self, from, end, Color(1.0, 0.72, 0.4), 0.025, 0.09)
	CombatFx.impact(self, from, Color(1.0, 0.8, 0.5), 0.12, 0.05)
	Sfx.play_at(_shot_sound(), from)
	Hearing.emit(get_tree(), from, 60.0, self, Hearing.Kind.GUNSHOT)
	if target == null or not target.alive:
		return
	var chest := target.get_chest_position()
	var closest := Geometry3D.get_closest_point_to_segment(chest, from, end)
	if closest.distance_to(chest) > 0.5:
		return
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_PROJECTILE, self)
	info.parryable = false
	info.knockback = a.knockback
	info.direction = dir
	info.hit_position = closest
	info.status_buildup = a.status_buildup()
	target.receive_enemy_attack(info)


func _shot_sound() -> StringName:
	return &"shot_rifle"


## 총격 전조의 붉은 조준선(전조 중에만 보인다)
func _update_laser() -> void:
	var show := state == State.ATTACK and _attack != null and _attack.kind == EnemyAttackData.Kind.SHOT \
		and _attack_phase == AttackPhase.WINDUP
	if not show:
		if _laser:
			_laser.visible = false
		return
	if _laser == null:
		_laser = MeshInstance3D.new()
		_laser.name = "AimLaser"
		_laser.top_level = true
		var bm := BoxMesh.new()
		bm.size = Vector3(0.018, 0.018, 1.0)
		_laser.mesh = bm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(1.0, 0.12, 0.08, 0.85)
		_laser.material_override = m
		_laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_laser)
	var from := muzzle_position()
	var dir := _aim_point - from
	if dir.length_squared() < 0.0001:
		_laser.visible = false
		return
	var length := minf(dir.length() + 1.5, _attack.max_range * 1.15)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * length, CombatLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		length = from.distance_to(hit.position)
	_laser.visible = true
	var mid := from + dir.normalized() * length * 0.5
	_laser.global_transform = Transform3D(Basis.looking_at(dir.normalized(), Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.BACK), mid)
	_laser.scale = Vector3(1.0 if not _aim_locked else 1.8, 1.0 if not _aim_locked else 1.8, length)


## 목표 지점에 닿는 발사 속도(낮은 궤도). 사거리를 넘으면 45도로 던진다.
static func ballistic_velocity(from: Vector3, to: Vector3, speed: float, gravity: float) -> Vector3:
	var delta := to - from
	var flat := Vector3(delta.x, 0.0, delta.z)
	var d := flat.length()
	if d < 0.01 or gravity <= 0.0:
		return delta.normalized() * speed
	var h := delta.y
	var v2 := speed * speed
	var disc := v2 * v2 - gravity * (gravity * d * d + 2.0 * h * v2)
	var angle := PI / 4.0
	if disc >= 0.0:
		angle = atan((v2 - sqrt(disc)) / (gravity * d))
	var dir := flat / d
	return dir * cos(angle) * speed + Vector3.UP * sin(angle) * speed


# --- 피격 ---

## 피해를 받는다. hurtbox가 null이면(범위 공격) 일반 부위로 처리한다.
func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if state == State.DEAD:
		return null
	var result := HitResult.new()
	result.target = self
	result.kind = info.kind
	result.position = info.hit_position
	result.resonance_mult = info.resonance_mult
	var zone: int = Hurtbox.Zone.NORMAL
	var mult := 1.0
	var armor_left := 0.0
	var armor_pass := 0.2
	if hurtbox and not info.ignore_zones:
		zone = hurtbox.effective_zone()
		mult = hurtbox.effective_multiplier()
		armor_pass = hurtbox.armor_pass_through
		if hurtbox.is_armor_intact():
			armor_left = hurtbox.armor_current
	var calc := DamageMath.resolve_zone(info.amount, zone, mult, armor_left, armor_pass,
		info.armor_damage_mult * status.armor_damage_multiplier(), 0.0 if info.ignore_defense else data.defense)
	var damage: float = calc.damage * status.damage_taken_multiplier(info)
	if info.bonus_vs_staggered > 0.0 and state in [State.STAGGER, State.STUNNED]:
		damage *= 1.0 + info.bonus_vs_staggered
	var stagger_amount := info.stagger * (1.5 if zone == Hurtbox.Zone.WEAK_POINT else 1.0)
	if hurtbox and calc.armor_damage > 0.0:
		result.hit_armor = true
		result.armor_damage = calc.armor_damage
		if hurtbox.apply_armor_damage(calc.armor_damage):
			result.armor_broken = true
			stagger_amount += data.poise * 2.0
	result.zone = zone
	result.damage = damage
	_last_hit_zone = zone
	_on_hit_zone(hurtbox, zone, info)
	for t in status.apply_buildup(info.status_buildup):
		result.triggered_statuses.append(t)
		_on_status_triggered(t)
	_last_damaged_time = _clock
	_hit_flash = 0.07
	if info.is_from_player() and info.attacker is Player:
		_on_damaged_by(info.attacker)
	_apply_damage(damage, info, zone)
	if state == State.DEAD:
		result.killed = true
		return result
	result.staggered = _apply_poise(stagger_amount)
	if info.knockback > 0.0 and data.mass_kg < 150.0:
		var push := info.direction
		push.y = 0.0
		_knockback += push.normalized() * info.knockback * clampf(60.0 / data.mass_kg, 0.2, 1.5)
	# 올려 치기(어퍼컷): 땅 위의 가벼운 적이 살짝 떠오른다. 무거울수록 덜 뜬다.
	if info.launch > 0.0 and data.mass_kg < 150.0 and not flying and is_on_floor():
		velocity.y = maxf(velocity.y, info.launch * clampf(60.0 / data.mass_kg, 0.35, 1.0))
	return result


## 하위 클래스: 특정 부위 명중 반응(포자 주머니 등)
func _on_hit_zone(_hurtbox: Hurtbox, _zone: int, _info: DamageInfo) -> void:
	pass


func _on_damaged_by(p: Player) -> void:
	if state == State.RETURN or state == State.IDLE or state == State.INVESTIGATE:
		alert(p)
	elif target == null:
		alert(p)
	last_known_position = p.global_position


func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	if amount <= 0.0 or state == State.DEAD:
		return
	hp -= amount
	if hp <= 0.0:
		hp = 0.0
		_die(info, zone)


func _tick_poise(delta: float) -> void:
	_stagger_mult_timer = maxf(0.0, _stagger_mult_timer - delta)
	if _stagger_mult_timer <= 0.0:
		_stagger_mult = 1.0
	_poise_regen_delay = maxf(0.0, _poise_regen_delay - delta)
	if _poise_regen_delay <= 0.0 and poise < data.poise:
		poise = minf(data.poise, poise + data.poise * 0.5 * delta)


func _apply_poise(amount: float) -> bool:
	if amount <= 0.0 or state in [State.STAGGER, State.STUNNED, State.DEAD]:
		return false
	poise -= amount / _stagger_mult
	_poise_regen_delay = POISE_REGEN_DELAY
	if poise <= 0.0:
		stagger(data.stagger_duration, false)
		return true
	return false


## 경직. 짧은 시간 안에 반복되면 경직 저항이 커진다(기획서 §8.4).
func stagger(duration: float, forced: bool) -> void:
	if state == State.DEAD:
		return
	if _attack:
		_end_attack(false)
	_state_timer = duration
	poise = data.poise
	if not forced:
		_stagger_mult = minf(STAGGER_RESIST_MAX, _stagger_mult * STAGGER_RESIST_GROWTH)
		_stagger_mult_timer = STAGGER_RESIST_RESET
	_set_state(State.STAGGER)


func _on_status_triggered(type: int) -> void:
	var at := global_position + Vector3.UP * eye_height
	match type:
		StatusEffects.Type.BURN:
			Sfx.play_at(&"ignite", at)
		StatusEffects.Type.CHILL:
			Sfx.play_at(&"freeze", at)
			if _attack:
				_end_attack(false)
		StatusEffects.Type.SHOCK:
			Sfx.play_at(&"shock", at)
			_apply_damage(StatusEffects.SHOCK_BURST, null, Hurtbox.Zone.NORMAL)
			if state != State.DEAD:
				if _attack:
					_end_attack(false)
				_state_timer = 0.6
				_set_state(State.STUNNED)
				_chain_shock()
		StatusEffects.Type.BLEED:
			Sfx.play_at(&"bleed", at)
		StatusEffects.Type.POISON:
			Sfx.play_at(&"spit_charge", at, -4.0, 1.4)


## 감전은 가까운 적에게 옮는다(기획서 §8.6).
func _chain_shock() -> void:
	var count := 0
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if e == self or not (e is Enemy) or not e.is_alive():
			continue
		if e.global_position.distance_to(global_position) > 5.0:
			continue
		e.status.add_buildup(StatusEffects.Type.SHOCK, 50.0)
		CombatFx.tracer(self, global_position + Vector3.UP * eye_height, e.global_position + Vector3.UP * e.eye_height,
			Color(0.5, 0.9, 1.0), 0.03, 0.12)
		count += 1
		if count >= 2:
			break


func _on_hurtbox_armor_broken(hb: Hurtbox) -> void:
	Sfx.play_at(&"armor_break", hb.global_position)
	CombatFx.impact(self, hb.global_position, Color(1.0, 0.9, 0.7), 0.35, 0.3)
	GameState.bestiary.record(data, Bestiary.Event.PART_BREAK)
	_on_armor_broken(hb)


func _on_armor_broken(_hb: Hurtbox) -> void:
	pass


# --- 사망 ---

func _die(info: DamageInfo, zone: int) -> void:
	if state == State.DEAD:
		return
	_release_token()
	_attack = null
	_attack_phase = AttackPhase.NONE
	_set_state(State.DEAD)
	collision_layer = 0
	collision_mask = CombatLayers.WORLD
	velocity = Vector3.ZERO
	for hb in _hurtboxes:
		hb.set_enabled(false)
	status.clear_all()
	# 죽은 뒤에는 덧칠을 다시 그리지 않으므로 전조·피격 빛을 지운다(공격 전조 중에 죽으면 시체가 노랗게 남았다).
	_hit_flash = 0.0
	_clear_overlay()
	_corpse_timer = CORPSE_TIME
	var by_player := info != null and info.is_from_player()
	killed_by = info.attacker if by_player and info.attacker is Player else target
	if by_player or (target != null):
		_reward(info, zone)
	Sfx.play_at(&"kill", global_position + Vector3.UP * eye_height, -2.0)
	died.emit(self)
	GameEvents.enemy_killed.emit(self)
	_on_died()


func _on_died() -> void:
	pass


## 처치 보상: 도감 기록, 처치 공명, 스킬 핵 판정, 탄약·재료·은화·무기 드롭(회복약은 없앴다).
func _reward(info: DamageInfo, zone: int) -> void:
	var p := _find_player()
	var weak_kill := info != null and zone == Hurtbox.Zone.WEAK_POINT \
		and (info.kind == DamageInfo.Kind.GUN or info.kind == DamageInfo.Kind.MELEE)
	GameState.bestiary.record(data, Bestiary.Event.WEAK_POINT_KILL if weak_kill else Bestiary.Event.KILL)
	var progress := GameState.progress
	GameState.bestiary.roll_core_drop(data, progress.core_chance_bonus())
	if p:
		p.stats.add_resonance(data.resonance_on_kill * progress.resonance_gain_mult())
	if data.xp_reward > 0:
		GameState.grant_xp(data.xp_reward if not summoned else maxi(1, data.xp_reward / 3), data.display_name)
	# 소환수는 경험치만 준다(보스 싸움에서 재료를 끝없이 얻지 않게).
	if summoned:
		if randf() < 0.25:
			Pickup.spawn_ammo(self, global_position + Vector3.UP * 0.4)
		return
	var drop_origin := global_position + Vector3.UP * 0.4
	var luck := progress.drop_chance_mult()
	# 떨어진 것의 주인: 쓰러뜨린 플레이어(멀티플레이가 되면 그 사람에게만 보이고 주워진다)
	var owner_id := Pickup.owner_id_of(killed_by)
	var drops: Array[Node] = []
	if randf() < data.ammo_drop_chance * luck:
		drops.append(Pickup.spawn_ammo(self, drop_origin))
	# 회복약(「응급 봉합제」)은 없앴다(사장님 결정: 치유 스킬로 대신). 그 자리는 비운다.
	# 재료와 은화(기획서 §11.1: 일반 몬스터는 탄약·몬스터 재료 중심)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for drop in ItemDB.roll_drops(data.id, luck, rng):
		drops.append(Pickup.spawn_material(self, drop_origin + Vector3(rng.randf_range(-0.4, 0.4), 0.1, rng.randf_range(-0.4, 0.4)),
			drop[0], drop[1]))
	drops.append(Pickup.spawn_silver(self, drop_origin + Vector3(-0.3, 0.1, 0.2), ItemDB.roll_silver(data.id, rng)))
	# 무기(기획서 §11.1): 몬스터가 떨어뜨린다(대장간 제작도 있다). 이름 있는 무기는 그 종을 처음 쓰러뜨리면 반드시 떨어진다.
	var entry := GameState.bestiary.get_entry(data.id)
	var first_kill := entry != null and entry.kills <= 1
	var weapons := WeaponDrops.roll(data.id, luck, first_kill, rng)
	# ROYAL·GOD: 끝 지역 몬스터를 잡았을 때만 아주아주 드물게(사장님 결정). 지금은 끝 지역이 없어 나오지 않는다.
	var end_drop := WeaponDrops.roll_end_region(data.id, rng)
	if end_drop:
		weapons.append(end_drop)
	for i in weapons.size():
		drops.append(_drop_weapon(weapons[i], global_position + global_basis.x * (-0.6 - 0.5 * i) + global_basis.z * 0.3))
	for d in drops:
		if d != null and "loot_owner" in d:
			d.set(&"loot_owner", owner_id)


## 무기를 바닥에 떨어뜨리고, 희귀 이상이거나 이름 있는 무기면 알린다.
func _drop_weapon(item: WeaponItem, at: Vector3) -> WeaponPickup:
	var p := WeaponPickup.drop(self, item, at)
	if p and (item.rarity >= ItemRarity.Tier.RARE or item.custom_name != ""):
		GameEvents.notify("%s이(가) %s [%s]을(를) 떨어뜨렸다" % [data.display_name, item.display_name(), item.rarity_name()],
			GameEvents.NoticeKind.PICKUP)
	return p


func _process_dead(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
		move_and_slide()
	if _visual:
		_visual.rotation.z = lerpf(_visual.rotation.z, PI * 0.5, 1.0 - exp(-6.0 * delta))
		if _corpse_timer < 1.0:
			_visual.scale = Vector3.ONE * maxf(_corpse_timer, 0.05)
	_corpse_timer -= delta
	if _corpse_timer <= 0.0:
		queue_free()


# --- 시각 피드백 ---

## 전조·피격·상태이상을 표면 위 덧칠 재질로 표시한다.
func _update_overlay() -> void:
	var color := Color(0, 0, 0, 0)
	var info := telegraph_info()
	if not info.is_empty():
		var c: Color = TELEGRAPH_PARRY_COLOR if info.parryable else TELEGRAPH_HEAVY_COLOR
		var pulse := 0.35 + 0.35 * sin(_clock * 12.5)  # 1초에 2번쯤(빠른 깜빡임은 눈에 해로울 수 있어 3번 아래로 둔다)
		color = Color(c, pulse + 0.2)
	elif _hit_flash > 0.0:
		color = Color(1, 1, 1, 0.55)
	elif status.is_frozen():
		color = Color(0.55, 0.85, 1.0, 0.55)
	elif status.is_active(StatusEffects.Type.BURN):
		color = Color(1.0, 0.45, 0.1, 0.25 + 0.15 * sin(_clock * 18.0))
	elif status.is_active(StatusEffects.Type.SHOCK):
		color = Color(0.5, 0.9, 1.0, 0.3 + 0.2 * sin(_clock * 40.0))
	elif status.is_chilled():
		color = Color(0.55, 0.85, 1.0, 0.25)
	elif status.is_active(StatusEffects.Type.POISON):
		color = Color(0.45, 0.95, 0.25, 0.18 + 0.1 * sin(_clock * 6.0))
	var through_walls := false
	if color.a <= 0.01 and status.is_exposed():
		color = EXPOSED_COLOR
		through_walls = true
	var mat: Material = null
	if color.a > 0.01:
		mat = _overlay_material(color, through_walls)
	for g in _geometry:
		if is_instance_valid(g):
			g.material_overlay = mat
	if _fur and is_instance_valid(_fur):
		_fur.set_instance_shader_parameter(&"overlay_tint", color if color.a > 0.01 else Color(0, 0, 0, 0))


func _clear_overlay() -> void:
	for g in _geometry:
		if is_instance_valid(g):
			g.material_overlay = null
	if _fur and is_instance_valid(_fur):
		_fur.set_instance_shader_parameter(&"overlay_tint", Color(0, 0, 0, 0))


static func _overlay_material(color: Color, through_walls: bool = false) -> StandardMaterial3D:
	var key := "%d_%d_%d_%d%s" % [int(color.r * 20), int(color.g * 20), int(color.b * 20), int(color.a * 20),
		"_x" if through_walls else ""]
	if _overlay_cache.has(key):
		return _overlay_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_BACK
	# 노출 윤곽은 벽·풀 너머로도 보이게 깊이 검사를 끈다.
	m.no_depth_test = through_walls
	_overlay_cache[key] = m
	return m
