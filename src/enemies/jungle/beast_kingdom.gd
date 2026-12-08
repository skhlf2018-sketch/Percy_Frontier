class_name BeastKingdom
extends Enemy
## 「동물의 왕-국」(3지역 써디 정글 보스, 사장님 지정 이름): 밀림의 모든 생물이 하나로 합쳐진 짐승의 왕.
## 사자 몸과 갈기, 철갑충의 뿔, 표범 무늬 앞발, 오른 어깨의 왕부리새 머리, 등의 큰 날개, 엉덩이의 거북 등딱지, 뱀 꼬리,
## 가슴의 「왕국의 심장」(개구리 울음주머니 같은 청록 주머니, 약점). 짐승왕의 광장 왕좌 앞에 웅크려 잠들어 있다.
##
## 핵심 질문(기획서 §16.2): 소환물 처리. 사장님 결정(레벨 고정 — 처음 Lv 20, 지금 Lv 50 —, 방벽은 스핑크스와 같게, 단계마다 다른 무리):
##  - 왕과 왕이 부르는 모든 것은 Lv 50이다(EnemyLevel로 맞춘다). 부른 것은 경험치만 주고(재료·은화·무기 없음),
##    싸움이 처음으로 돌아가면 사라진다.
##  - 「백성의 방패」(방벽, 스핑크스의 결계와 같다): 부른 것이 하나라도 남아 있으면 초록 막을 두르고 어떤 피해(화상·폭발 포함)도
##    받지 않는다(막힌 자리에 초록 불꽃이 튄다). 그동안 왕은 왕좌 앞을 지키며 곁에 온 상대에게 일반 공격(사자 발톱)만 한다.
##    단계가 바뀌는 순간 방벽이 올라가므로 한 번에 큰 피해로 단계를 건너뛸 수 없다(체력은 다음 단계 문턱에서 멈춘다).
##  - 1단계(깨어날 때) 「왕국의 부름」: 밀림의 생물을 종류마다 한 마리씩(JungleSpecies.SUBJECTS 8종, 정글투숭이는 한 쌍
##    → 9마리). Lv 50에 맞춘 뒤 약하게(체력 60%, 피해 70%) 부른다.
##  - 2단계(HP 65% 미만) 「정예 근위대」: 정예 다섯(ELITE_SQUAD: 밤그늘 표범·뿔장수 철갑충·정글투숭이 한 쌍·왕부리새).
##    Lv 50 정예(EnemyLevel 정예: 체력 ×1.6, 피해 ×1.2)로, 체력은 그대로·피해만 조금 줄여(85%) 부른다.
##  - 3단계(HP 30% 미만, 좀 어렵게): 「왕의 분신」 셋(BeastKingClone: 본체를 닮은 작은 분신, 체력 650, 늘 드러난 심장).
##    분신이 다 쓰러지면 왕이 「정글 고블린」 열을 부른다(체력 80%, 피해 75%). 고블린까지 다 쓰러뜨려야 본체를 칠 수 있다.
##  - 방벽이 풀리면(분신 단계는 빼고) 「왕국이 흔들린다」: 4초 동안 휘청이고 14초 동안 가슴의 「왕국의 심장」(배율 2.8)이
##    드러난다. 그 뒤로는 다음 단계 문턱까지 맞서 싸운다(같은 단계 안에서 다시 부르지는 않는다).
## 부위마다 다른 공격(방벽이 없을 때):
##  - 1단계: 사자 발톱(정면, 막을 수 있다), 철갑충 뿔 돌진(막을 수 없다, 광장의 짐승 석상에 부딪히면 3.6초 기절),
##    뱀 꼬리 독(옆·뒤에 있을 때만, 독 누적, 머리 쪽 앞은 비어 있다)
##  - 2단계: 날개 돌풍(앞쪽을 멀리 밀쳐 냄)과 왕부리 씨앗 세례(다섯 발 부채꼴)
##  - 3단계: 등딱지 지진(둘레 14m를 흔든다: 땅에 서 있으면 맞는다 — 뛰거나 회피로 피한다), 전조 15% 짧아짐
## 싸움터(광장) 밖에서 쏘기만 하면 날개로 몸을 감싸 상처를 아문다(방벽 안에서는 아물지 않는다).
## 기절·포효·왕국이 흔들릴 때 심장이 드러난다
## (방벽 안에서는 드러나지 않는다). 광장이 야외라 스핑크스의 "방 밖 공격 무효" 규칙은 두지 않는다.

signal phase_changed(phase: int)
signal awakened
## 무리를 불러냈다 / 그 단계의 무리가 다 쓰러졌다 / 방벽이 풀려 왕국이 흔들렸다
signal minions_summoned(stage: int, minions: Array)
signal stage_cleared(stage: int)
signal kingdom_shaken

## 방벽을 세운 까닭(무엇을 다 쓰러뜨려야 하는가)
enum Stage { NONE, SUBJECTS, ELITES, CLONES, GOBLINS }

const PHASE2_RATIO := 0.65
const PHASE3_RATIO := 0.30
const PHASE3_WINDUP_MULT := 0.85
## 왕과 왕이 부르는 모든 것의 레벨(사장님 결정: 3지역 보스 Lv 50)
const FIXED_LEVEL := 50
## 방벽 안에서 쓰는 일반 공격
const NORMAL_ATTACK := &"lion_claw"
const SHAKEN_TIME := 4.0
const HEART_WINDOW := 14.0
## 1단계 백성: 약하게 부른다
const SUMMON_HP_MULT := 0.6
const SUMMON_DAMAGE_MULT := 0.7
## 2단계 정예 근위대(정글투숭이는 늘 한 쌍)
const ELITE_SQUAD: Array[StringName] = [&"shadow_jaguar", &"rhino_beetle", &"jungle_monkey", &"jungle_monkey", &"great_beak"]
const ELITE_DAMAGE_MULT := 0.85
## 3단계 분신과 정글 고블린
const CLONE_COUNT := 3
const GOBLIN_COUNT := 10
const GOBLIN_HP_MULT := 0.8
const GOBLIN_DAMAGE_MULT := 0.75
const TAIL_SAFE_FRONT_DEG := 50.0
const GALE_ANGLE_DEG := 70.0
const SEED_COUNT := 5
const SEED_SPREAD_DEG := 12.0
const HIDE_REGEN := 0.02
const HIDE_DELAY := 2.5
## 소환수가 나오는 둘레(광장 가운데에서): 백성·정예, 정글 고블린(넓게 둘러싼다), 분신(왕 곁)
const SUMMON_RING := 13.0
const GOBLIN_RING := 15.0
const CLONE_RING := 6.5
const AURA_TINT := Color(0.35, 1.0, 0.45)
## 단계별로 다 쓰러뜨려야 할 것(알림·체력바 안내)
const STAGE_TARGETS := {
	Stage.SUBJECTS: "불려 온 밀림의 생물",
	Stage.ELITES: "정예 근위대",
	Stage.CLONES: "왕의 분신",
	Stage.GOBLINS: "정글 고블린",
}

var phase: int = 1
var dormant: bool = true
var arena_center := Vector3.ZERO
var arena_radius: float = 22.0
var fight_radius: float = 30.0
## 지금 불러낸 것(살아 있는 것만 센다)과 부른 횟수
var minions: Array[Enemy] = []
var waves: int = 0
## 방벽(부른 것이 남아 있거나 곧 부른다): 맞지 않는다.
var guarded: bool = false
## 지금 방벽을 세운 까닭(Stage)
var stage: int = Stage.NONE

var _heart: Hurtbox = null
var _heart_glow: MeshInstance3D = null
var _heart_light: OmniLight3D = null
var _glow_mat: StandardMaterial3D = null
var _aura: MeshInstance3D = null
var _aura_mat: ShaderMaterial = null
var _heart_left: float = 0.0
var _pending_roar: bool = false
## 다음 포효에 부를 무리(없으면 NONE)
var _summon_stage: int = Stage.NONE
var _sheltering: bool = false
var _outside_time: float = 0.0
var _arena_set: bool = false
var _wing_spread: float = 0.0
var _dead_time: float = 0.0
var _block_notice: float = 0.0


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
	# 백성의 방패(방벽): 초록빛으로 일렁이는 막(가장자리만 빛난다, 스핑크스의 결계와 같은 셰이더에 초록빛)
	_aura = MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 3.6
	bs.height = 5.4
	_aura.mesh = bs
	_aura_mat = ShaderMaterial.new()
	_aura_mat.shader = Sphinx._barrier_shader()
	_aura_mat.set_shader_parameter(&"tint", AURA_TINT)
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


## 살아 있는 소환수의 종 id 목록
func minion_species() -> Array[StringName]:
	var out: Array[StringName] = []
	for m in minions:
		if is_instance_valid(m) and m.is_alive():
			out.append(m.data.id)
	return out


## 살아 있는 소환수
func alive_minions() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for m in minions:
		if is_instance_valid(m) and m.is_alive():
			out.append(m)
	return out


## 지금 방벽을 풀려면 쓰러뜨려야 할 것의 이름(방벽이 없으면 "")
func stage_target_name() -> String:
	return String(STAGE_TARGETS.get(stage, "")) if guarded else ""


func telegraph_info() -> Dictionary:
	if _attack and _attack.id == &"roar":
		return {}
	return super.telegraph_info()


func awaken(p: Player) -> void:
	if not dormant or state == State.DEAD:
		return
	dormant = false
	_raise_guard(Stage.SUBJECTS)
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
	_summon_stage = Stage.NONE
	_sheltering = false
	_heart_left = 0.0
	despawn_minions()
	guarded = false
	stage = Stage.NONE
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
	_block_notice = maxf(0.0, _block_notice - delta)
	_heart_left = maxf(0.0, _heart_left - delta)
	var exposed := not guarded and (_heart_left > 0.0 or state == State.STUNNED or state == State.STAGGER \
		or (state == State.ATTACK and _attack != null and _attack.id == &"roar"))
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
			_aura_mat.set_shader_parameter(&"strength", 1.0 + 0.25 * sin(_clock * 5.0))


func _process_idle(delta: float) -> void:
	_stop(delta)


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_stop(delta)
		return
	# 방벽 안에서는 날개로 감싸 상처를 아물지 않는다(광장은 야외라 부른 것과 싸우다 광장 밖으로 밀려나기 쉽다:
	# 그때 왕이 낫으면 앞 단계에서 깎은 체력이 헛수고가 된다).
	var outside := _outside_fight(target.global_position) and not guarded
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
	# 방벽 안: 왕좌 앞(처음 자리)을 지키며 곁에 온 상대에게 일반 공격(사자 발톱)만 한다(스핑크스와 같다).
	if guarded:
		if _try_start_attack():
			return
		if _flat_distance(home_position) > 1.5:
			_move_toward(home_position, data.walk_speed, delta)
		else:
			_stop(delta)
			_face_toward(target.global_position, delta)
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
	# 방벽: 부른 것이 남아 있으면 맞지 않는다(막힌 자리에 초록 불꽃이 튄다).
	if guarded:
		_blocked(info)
		return null
	return super.receive_hit(info, hurtbox)


func _blocked(info: DamageInfo) -> void:
	var at := info.hit_position if info.hit_position != Vector3.ZERO else global_position + Vector3.UP * 2.5
	CombatFx.impact(self, at, Color(0.45, 1.0, 0.5), 0.35, 0.18)
	Sfx.play_at(&"hit_armor", at, -2.0, 1.2)
	if _block_notice <= 0.0 and info.is_from_player():
		_block_notice = 6.0
		GameEvents.notify("백성의 방패가 막는다 — %s을(를) 먼저 모두 쓰러뜨려라 (남은 %d)" % [stage_target_name(), minions_alive()],
			GameEvents.NoticeKind.INFO)


## 방벽 안에서는 어떤 피해(화상·폭발 포함)도 받지 않는다. 방벽이 없을 때도 한 번에 다음 단계 문턱 아래로는 내려가지 않는다
## (문턱에서 멈추고 단계가 바뀌며 방벽이 올라간다: 큰 한 방으로 정예·분신 단계를 건너뛰지 않게).
func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	if guarded or amount <= 0.0 or state == State.DEAD:
		return
	if phase < 3:
		var floor_hp := data.max_hp * (PHASE2_RATIO if phase == 1 else PHASE3_RATIO) - 0.01
		amount = minf(amount, maxf(hp - floor_hp, 0.0))
	super._apply_damage(amount, info, zone)
	if state == State.DEAD:
		return
	var r := health_ratio()
	var want := 3 if r < PHASE3_RATIO else (2 if r < PHASE2_RATIO else 1)
	if want > phase:
		phase = want
		phase_changed.emit(phase)
		_raise_guard(Stage.ELITES if phase == 2 else Stage.CLONES)


# --- 공격 ---

func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	if guarded and a.id != NORMAL_ATTACK:
		return false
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
			if _summon_stage != Stage.NONE:
				var st := _summon_stage
				_summon_stage = Stage.NONE
				summon_stage(st)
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


## 단계의 새 공격 안내(방벽이 풀려 맞서 싸우기 시작할 때)
func _announce_phase_attacks() -> void:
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
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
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
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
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
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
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
	stage = Stage.NONE
	_summon_stage = Stage.NONE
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


# --- 왕국의 부름(소환)과 백성의 방패(방벽) ---

## 방벽을 올리고 다음 포효에 next 무리를 부르게 한다(깨어날 때, 단계가 바뀔 때, 분신이 다 쓰러졌을 때).
func _raise_guard(next: int) -> void:
	guarded = true
	stage = next
	_summon_stage = next
	_pending_roar = true
	_heart_left = 0.0


## 단계의 무리를 부른다(포효할 때). 테스트·연출에서 바로 부를 수도 있다.
func summon_stage(st: int) -> Array[Enemy]:
	var made: Array[Enemy] = []
	if state == State.DEAD:
		return made
	minions = alive_minions()
	waves += 1
	stage = st
	guarded = true
	match st:
		Stage.SUBJECTS:
			made = _summon_subjects()
		Stage.ELITES:
			made = _summon_elites()
		Stage.CLONES:
			made = _summon_clones()
		Stage.GOBLINS:
			made = _summon_goblins()
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * 3.0, 2.0, 1.4)
	Sfx.play_at(&"rustle", global_position, 4.0, 0.6)
	minions_summoned.emit(st, made.duplicate())
	return made


## 1단계 「왕국의 부름」: 밀림의 생물을 종류마다 한 마리씩 부른다(정글투숭이는 한 쌍). 이미 살아 있는 종은 다시 부르지 않는다.
func summon_subjects() -> Array[Enemy]:
	return summon_stage(Stage.SUBJECTS)


func _summon_subjects() -> Array[Enemy]:
	var made: Array[Enemy] = []
	var have := minion_species()
	var ids := JungleSpecies.SUBJECTS
	for i in ids.size():
		var id: StringName = ids[i]
		if have.has(id):
			continue
		var at := _ring_point(i, ids.size(), SUMMON_RING)
		if id == &"jungle_monkey":
			made.append_array(_spawn_monkey_pair(at, i, ids.size(), false, SUMMON_HP_MULT, SUMMON_DAMAGE_MULT))
		else:
			var e := _spawn_minion(id, at, false, SUMMON_HP_MULT, SUMMON_DAMAGE_MULT)
			if e:
				made.append(e)
	GameEvents.notify("%s: 「왕국의 부름!」 — 밀림의 생물이 모두 모여든다 (부른 것이 남아 있으면 방벽이 모든 공격을 막는다)" %
		data.display_name, GameEvents.NoticeKind.WARNING)
	return made


## 2단계 「정예 근위대」: 정예 다섯(밤그늘 표범·뿔장수 철갑충·정글투숭이 한 쌍·왕부리새)
func _summon_elites() -> Array[Enemy]:
	var made: Array[Enemy] = []
	var n := ELITE_SQUAD.size()
	var i := 0
	while i < n:
		var id: StringName = ELITE_SQUAD[i]
		var at := _ring_point(i, n, SUMMON_RING)
		if id == &"jungle_monkey" and i + 1 < n and ELITE_SQUAD[i + 1] == &"jungle_monkey":
			made.append_array(_spawn_monkey_pair(at, i, n, true, 1.0, ELITE_DAMAGE_MULT))
			i += 2
			continue
		var e := _spawn_minion(id, at, true, 1.0, ELITE_DAMAGE_MULT)
		if e:
			made.append(e)
		i += 1
	GameEvents.notify("%s: 「정예 근위대!」 — 정예 다섯이 왕을 지킨다 (모두 쓰러뜨려야 방벽이 풀린다)" % data.display_name,
		GameEvents.NoticeKind.WARNING)
	return made


## 3단계 「왕의 분신」: 왕을 닮은 작은 분신 셋이 왕의 몸에서 갈라져 나온다(앞쪽 반원).
func _summon_clones() -> Array[Enemy]:
	var made: Array[Enemy] = []
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	for i in CLONE_COUNT:
		var a := lerpf(-1.0, 1.0, (float(i) + 0.5) / float(CLONE_COUNT))
		var at := _clamp_to_floor(global_position + fwd.rotated(Vector3.UP, a) * CLONE_RING, 3.0)
		var e := _spawn_minion(JungleSpecies.CLONE, at, false, 1.0, 1.0)
		if e:
			made.append(e)
			CombatFx.tracer(self, global_position + Vector3.UP * 2.2, at + Vector3.UP * 1.2, Color(0.4, 1.0, 0.5), 0.1, 0.4)
	CombatFx.explosion(self, global_position + Vector3.UP * 2.0, 3.6, Color(0.35, 1.0, 0.5, 0.55))
	GameEvents.notify("%s이(가) 몸을 셋으로 나눈다 — 왕의 분신을 모두 쓰러뜨려라 (분신이 남아 있으면 본체는 방벽 안에 있다)" %
		data.display_name, GameEvents.NoticeKind.WARNING)
	return made


## 3단계 분신 다음: 정글 고블린 열이 광장을 넓게 둘러싸고 나온다(안팎 두 겹).
func _summon_goblins() -> Array[Enemy]:
	var made: Array[Enemy] = []
	for i in GOBLIN_COUNT:
		var r := GOBLIN_RING if i % 2 == 0 else GOBLIN_RING - 4.0
		var e := _spawn_minion(JungleSpecies.GOBLIN, _ring_point(i, GOBLIN_COUNT, r), false, GOBLIN_HP_MULT, GOBLIN_DAMAGE_MULT)
		if e:
			made.append(e)
	GameEvents.notify("%s: 「정글 고블린, 나와라!」 — 고블린 %d마리를 모두 쓰러뜨려야 본체를 칠 수 있다" % [data.display_name,
		GOBLIN_COUNT], GameEvents.NoticeKind.WARNING)
	return made


## 광장 가운데를 둘러싼 n개 자리 중 i번째(왕이 보는 방향에서 시작)
func _ring_point(i: int, n: int, radius: float) -> Vector3:
	var a := TAU * (float(i) + 0.5) / float(maxi(n, 1)) + rotation.y
	return arena_center + Vector3(sin(a), 0.0, cos(a)) * radius


## 정글투숭이는 늘 한 쌍으로 나와 곧바로 짝을 짓는다.
func _spawn_monkey_pair(at: Vector3, i: int, n: int, elite: bool, hp_mult: float, dmg_mult: float) -> Array[Enemy]:
	var out: Array[Enemy] = []
	var a := TAU * (float(i) + 0.5) / float(maxi(n, 1)) + rotation.y
	var side := Vector3(cos(a), 0.0, -sin(a)) * 1.0
	var m1 := _spawn_minion(&"jungle_monkey", at - side, elite, hp_mult, dmg_mult)
	var m2 := _spawn_minion(&"jungle_monkey", at + side, elite, hp_mult, dmg_mult)
	if m1 is JungleMonkey and m2 is JungleMonkey:
		JungleMonkey.make_pair(m1 as JungleMonkey, m2 as JungleMonkey)
	for m: Enemy in [m1, m2]:
		if m:
			out.append(m)
	return out


## 한 마리를 부른다: Lv 50(정예면 정예로)에 맞추고 hp_mult·dmg_mult를 곱한다. 소환수 표시(경험치만 준다).
func _spawn_minion(id: StringName, at: Vector3, elite: bool = false, hp_mult: float = 1.0, dmg_mult: float = 1.0) -> Enemy:
	var parent := get_parent() as Node3D
	if parent == null:
		return null
	var e := EnemyBody.create(id)
	if e == null:
		return null
	e.summoned = true
	EnemyLevel.apply(e, FIXED_LEVEL, elite, hp_mult, dmg_mult)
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
	if target and target.alive:
		e.alert(target)
	CombatFx.explosion(self, ground + Vector3.UP * 0.6, 1.3, Color(0.45, 0.85, 0.35, 0.6))
	minions.append(e)
	return e


## 부른 것이 다 쓰러지면 그 단계가 끝난다. 부르기 전(포효를 기다리는 동안)에는 끝나지 않는다.
func _tick_summons() -> void:
	if dormant or state == State.DEAD or not guarded:
		return
	if _summon_stage != Stage.NONE:
		# 포효가 끊겼으면(싸움 초기화 등) 다시 포효해 부른다(방벽이 빈 채로 남지 않게).
		if not _pending_roar and not (_attack != null and _attack.id == &"roar"):
			_pending_roar = true
		return
	if minions_alive() == 0:
		_stage_cleared()


func _stage_cleared() -> void:
	var cleared := stage
	minions.clear()
	if cleared == Stage.CLONES:
		# 분신이 다 쓰러지면 방벽은 그대로 두고 곧바로 정글 고블린을 부른다.
		Sfx.play_at(&"armor_break", global_position + Vector3.UP * 3.0, 2.0, 0.9)
		GameEvents.notify("왕의 분신이 모두 쓰러졌다 — %s이(가) 정글 고블린을 부른다" % data.display_name,
			GameEvents.NoticeKind.INFO)
		_raise_guard(Stage.GOBLINS)
		stage_cleared.emit(cleared)
		return
	guarded = false
	stage = Stage.NONE
	stage_cleared.emit(cleared)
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
	GameEvents.notify("방벽이 깨졌다! 왕국이 흔들린다 — %s의 가슴에 「왕국의 심장」이 드러났다 (%d초)" % [data.display_name,
		int(HEART_WINDOW)], GameEvents.NoticeKind.INFO)
	_announce_phase_attacks()
	kingdom_shaken.emit()


## 부른 것을 모두 없앤다(싸움이 처음으로 돌아갈 때, 왕이 쓰러질 때).
func despawn_minions(fx: bool = true) -> void:
	for m in minions:
		if is_instance_valid(m) and not m.is_queued_for_deletion():
			if fx and m.is_inside_tree():
				CombatFx.explosion(m, m.global_position + Vector3.UP * 0.6, 1.0, Color(0.45, 0.85, 0.35, 0.5))
			m.queue_free()
	minions.clear()


func _exit_tree() -> void:
	despawn_minions(false)
