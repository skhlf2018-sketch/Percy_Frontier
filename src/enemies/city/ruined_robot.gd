class_name RuinedRobot
extends Enemy
## 「파멸된 로봇」(4지역 포르스 시티 보스, 사장님 지정 이름): 기계성 왕좌의 방에 무릎 꿇고 무너진 거대 로봇.
## 사장님 결정: 이번 보스는 공격 패턴이 하나도 없다. 몬스터만 15마리(「오)?,<류]난 로#@봇」과 로봇 거미를 섞어서) 부른다.
## 15마리를 다 잡으면 정예 몬스터 1마리가 나오고, 그것까지 잡으면 소환은 끝나고 그때부터 보스와 싸운다(사장님 결정).
## 사장님이 정하지 않은 부분은 수석이 정했다(보고에 적음):
##  - 15마리는 한꺼번에가 아니라 다섯 마리씩 세 번 부른다(WAVES: 오류 로봇 3·거미 2 → 오류 로봇 2·거미 3 → 오류 로봇 3·거미 2,
##    합쳐 오류 로봇 8·거미 7). 앞의 무리를 다 쓰러뜨리면 3초 뒤 다음 무리를 부른다.
##  - 정예는 이 지역의 정예 「고철 거인」(ELITE_ID)이다. 15마리를 다 쓰러뜨리고 3초 뒤 방 가운데(elite_point)에 나온다.
##    Lv 80, 체력·피해는 줄이지 않는다(ELITE_HP_MULT·ELITE_DAMAGE_MULT). 소환수라 경험치만 준다.
##  - 부른 로봇·정예가 하나라도 남아 있거나 아직 부를 것이 남아 있으면 붉은 방벽이 모든 공격을 막는다(스핑크스·동물의 왕-국과 같다).
##  - 정예까지 쓰러뜨리면 방벽이 꺼지고 다시 켜지지 않는다(더 부르지 않는다). 가슴의 「멈춘 심장」(약점, 배율 2.8)이 드러나고,
##    쓰러질 때까지 그냥 맞는다(공격하지 않는다). 부른 로봇은 Lv 80(EnemyLevel), 체력 60%·피해 65%로 부르고 경험치만 준다
##    (레벨을 Lv 26에서 80으로 올리며 예전 세기(Lv 26 · 체력 70%·피해 75%)와 비슷하게 맞춘 배율).
##  - 방 밖에서 쏜 공격은 무효다(room_rect·sealed_rects, 스핑크스의 방 규칙과 같다, BossRoom). 문이 잠긴 뒤에는
##    벽에 바짝 붙어 쏴도 들어간다. 잠들어 있을 때 맞으면(방 안에서) 깨어난다.
## 싸움이 처음으로 돌아가면(플레이어가 쓰러지거나 방을 떠나면) 부른 로봇·정예가 사라지고 다시 잠든다.

signal awakened
## 무리를 불렀다(몇 번째 무리인지, 부른 로봇)
signal wave_summoned(wave: int, made: Array)
## 15마리를 다 쓰러뜨려 정예를 불렀다
signal elite_called(elite: Enemy)
## 정예까지 다 쓰러뜨려 방벽이 꺼졌다
signal barrier_broken

## 보스와 부른 로봇의 레벨(사장님 결정: 4지역 보스 Lv 80)
const FIXED_LEVEL := 80
## 무리마다 [오류 로봇 수, 로봇 거미 수]
const WAVES: Array[Vector2i] = [Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 2)]
const WAVE_GAP := 3.0
const FIRST_WAVE_DELAY := 1.2
const SUMMON_HP_MULT := 0.6
const SUMMON_DAMAGE_MULT := 0.65
## 15마리 다음에 나오는 정예(이 지역의 정예 종 「고철 거인」)와 그 체력·피해 배율
const ELITE_ID := &"scrap_golem"
const ELITE_HP_MULT := 1.0
const ELITE_DAMAGE_MULT := 1.0
const AURA_TINT := Color(1.0, 0.22, 0.16)

var dormant: bool = true
## 방벽(부른 로봇이 남아 있거나 아직 부를 것이 남았다)
var guarded: bool = false
## 부른 로봇(살아 있는 것만 센다)
var minions: Array[Enemy] = []
## 지금까지 부른 로봇 수(정예는 빼고)와 무리 수
var summoned_total: int = 0
var waves: int = 0
## 정예를 불렀는지, 부른 정예(쓰러지면 null이 아니어도 is_alive가 거짓)
var elite_summoned: bool = false
var elite: Enemy = null
## 부른 로봇이 나오는 자리(싸움터가 정한다. 비어 있으면 둘레에 반원으로)
var spawn_points: Array[Vector3] = []
## 정예가 나오는 자리(싸움터가 정한다. INF면 보스 앞 10m)
var elite_point := Vector3.INF
## 공격이 들어가는 자리(x, z): 싸움이 시작되는 선 안쪽. 문이 열려 있는 동안은 이 밖에 선 플레이어의 공격은 무효.
## 크기가 0이면 어디서든 들어간다(BossRoom).
var room_rect := Rect2()
## 문이 잠긴 동안(room_sealed) 더 방 안으로 치는 자리: 벽에 바짝 붙은 자리까지 방 전체(싸움터가 정한다).
var sealed_rects: Array[Rect2] = []
var room_sealed: bool = false
## 무효 처리한 공격 수(테스트용)
var nullified_hits: int = 0

var _heart: Hurtbox = null
var _aura: MeshInstance3D = null
var _aura_mat: ShaderMaterial = null
var _wave_timer: float = -1.0
var _spark_timer: float = 0.0
var _block_notice: float = 0.0
var _void_notice: float = 0.0
var _dead_time: float = 0.0


func _on_ready() -> void:
	for hb in find_children("HeartHurtbox", "Hurtbox", true, false):
		_heart = hb


func _on_body_built(rig_node: CreatureRig) -> void:
	_aura = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 4.6
	sm.height = 8.0
	_aura.mesh = sm
	_aura_mat = ShaderMaterial.new()
	_aura_mat.shader = Sphinx._barrier_shader()
	_aura_mat.set_shader_parameter(&"tint", AURA_TINT)
	_aura.material_override = _aura_mat
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura.position = Vector3(0, 3.4, 0)
	_aura.visible = false
	add_child(_aura)
	var glow := OmniLight3D.new()
	glow.name = "HeartLight"
	glow.light_color = Color(1.0, 0.2, 0.12)
	glow.light_energy = 1.6
	glow.omni_range = 7.0
	glow.shadow_enabled = false
	rig_node.attach_socket(&"heart", glow)


# --- 공개 조회 ---

func shows_overhead_health() -> bool:
	return false


func marker_position() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"head") + Vector3.UP * 1.6
	return super.marker_position()


func telegraph_info() -> Dictionary:
	return {}


func heart_exposed() -> bool:
	return _heart != null and _heart.is_enabled()


func minions_alive() -> int:
	var n := 0
	for m in minions:
		if is_instance_valid(m) and m.is_alive():
			n += 1
	return n


func alive_minions() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for m in minions:
		if is_instance_valid(m) and m.is_alive():
			out.append(m)
	return out


## 아직 쓰러뜨려야 할 수(살아 있는 로봇·정예 + 아직 부르지 않은 로봇 + 아직 부르지 않은 정예)
func robots_left() -> int:
	return minions_alive() + maxi(total_to_summon() - summoned_total, 0) + (0 if elite_summoned else 1)


## 정예가 살아 있는지(정예 차례: 15마리를 다 쓰러뜨렸고 정예만 남았다)
func elite_alive() -> bool:
	return elite != null and is_instance_valid(elite) and elite.is_alive()


## 방벽을 지키는 차례: 0 = 로봇 15마리, 1 = 정예(15마리를 다 쓰러뜨린 뒤), 2 = 끝(방벽이 꺼졌다)
func guard_stage() -> int:
	if not guarded:
		return 2
	if elite_summoned or (summoned_total >= total_to_summon() and minions_alive() == 0):
		return 1
	return 0


## 방벽이 있는 동안의 안내 한 줄(보스 체력바 아래·방벽에 막힐 때)
func guard_hint() -> String:
	if guard_stage() == 1:
		return "붉은 방벽 — 마지막 정예 「%s」을(를) 쓰러뜨려라" % _elite_name()
	return "붉은 방벽 — 로봇 %d마리를 모두 쓰러뜨려라 (남은 %d) · 다음은 정예" % [total_to_summon(), maxi(robots_left() - 1, 0)]


## 부르는 로봇 수(정예는 빼고 15마리)
static func total_to_summon() -> int:
	var n := 0
	for w in WAVES:
		n += w.x + w.y
	return n


## 깨어난다: 방벽을 올리고 곧 첫 무리를 부른다.
func awaken(p: Player) -> void:
	if not dormant or state == State.DEAD:
		return
	dormant = false
	guarded = true
	_wave_timer = FIRST_WAVE_DELAY
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * 5.0, 2.0, 0.45)
	Sfx.play_at(&"overheat", global_position + Vector3.UP * 4.0, 4.0, 0.5)
	awakened.emit()
	if p:
		alert(p)


func reset_fight() -> void:
	if state == State.DEAD:
		return
	despawn_minions()
	hp = data.max_hp
	status.clear_all()
	for hb in _hurtboxes:
		hb.restore_armor()
	target = null
	awareness = 0.0
	guarded = false
	summoned_total = 0
	waves = 0
	elite_summoned = false
	elite = null
	_wave_timer = -1.0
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


func hear_noise(_position: Vector3, _radius: float, _source: Node, _kind: int) -> void:
	pass


func _lose_target() -> void:
	target = null
	_sees_target = false
	_set_state(State.IDLE)


func _investigate(_point: Vector3) -> void:
	pass


## 움직이지도, 공격하지도 않는다(사장님 결정).
func _process_chase(delta: float) -> void:
	_stop(delta)


func _process_return(delta: float) -> void:
	_stop(delta)
	_set_state(State.IDLE)


func _try_start_attack() -> bool:
	return false


# --- 피해 ---

## 방 밖에 선 플레이어가 한 공격인지(무효). 문이 잠긴 뒤에는 잠긴 문 안쪽 어디서든 들어간다(BossRoom).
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
	if guarded:
		_blocked(info)
		return null
	return super.receive_hit(info, hurtbox)


func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	if dormant or guarded or attack_from_outside(info):
		return
	super._apply_damage(amount, info, zone)


func _nullify(info: DamageInfo) -> void:
	nullified_hits += 1
	var at := info.hit_position if info.hit_position != Vector3.ZERO else global_position + Vector3.UP * 4.0
	CombatFx.float_text(self, at, "무효", Color(0.78, 0.8, 0.84))
	if _void_notice <= 0.0:
		_void_notice = 5.0
		GameEvents.notify("무효 — 방 밖에서 한 공격은 파멸된 로봇에게 닿지 않는다. 왕좌의 방 안으로 들어가라",
			GameEvents.NoticeKind.INFO)


func _blocked(info: DamageInfo) -> void:
	var at := info.hit_position if info.hit_position != Vector3.ZERO else global_position + Vector3.UP * 4.0
	CombatFx.impact(self, at, Color(1.0, 0.3, 0.2), 0.4, 0.18)
	Sfx.play_at(&"hit_armor", at, -2.0, 0.8)
	if _block_notice <= 0.0 and info.is_from_player():
		_block_notice = 6.0
		GameEvents.notify("붉은 방벽이 막는다 — %s" % guard_hint().trim_prefix("붉은 방벽 — "), GameEvents.NoticeKind.INFO)


# --- 소환과 방벽 ---

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	_block_notice = maxf(0.0, _block_notice - delta)
	_void_notice = maxf(0.0, _void_notice - delta)
	_tick_summons(delta)
	var exposed := not dormant and not guarded
	if _heart and _heart.is_enabled() != exposed:
		_heart.set_enabled(exposed)
	if _aura:
		_aura.visible = guarded and not dormant
		if guarded:
			_aura_mat.set_shader_parameter(&"strength", 1.0 + 0.3 * sin(_clock * 6.0))
	# 부서진 몸에서 불꽃이 튄다.
	_spark_timer -= delta
	if _spark_timer <= 0.0 and _rig and is_inside_tree():
		_spark_timer = randf_range(0.4, 1.6) if not dormant else randf_range(1.5, 4.0)
		var at := _rig.bone_global_position(&"stump") if randf() < 0.6 else _rig.bone_global_position(&"chest") + Vector3(randf_range(-1, 1), 0.5, -0.8)
		CombatFx.impact(self, at, Color(1.0, 0.8, 0.4), 0.18, 0.12)
		if not dormant:
			Sfx.play_at(&"shock", at, -10.0, randf_range(0.8, 1.4))


## 부른 것이 다 쓰러지면 다음을 부른다: 로봇 무리 셋(15마리) → 정예 하나 → 방벽이 꺼진다(그 뒤로는 부르지 않는다).
func _tick_summons(delta: float) -> void:
	if dormant or not guarded:
		return
	if minions_alive() > 0:
		return
	if elite_summoned:
		break_barrier()
		return
	var elite_next := summoned_total >= total_to_summon()
	if _wave_timer < 0.0:
		_wave_timer = WAVE_GAP
		if elite_next:
			GameEvents.notify("%s: 「경보 — 정예 수리 로봇 호출」 — 로봇 15마리를 모두 쓰러뜨렸다. 정예 「%s」이(가) 온다" % [
				data.display_name, _elite_name()], GameEvents.NoticeKind.WARNING)
		elif waves > 0:
			GameEvents.notify("%s이(가) 다음 로봇을 부른다 — 남은 로봇 %d · 그다음 정예" % [data.display_name,
				maxi(robots_left() - 1, 0)], GameEvents.NoticeKind.WARNING)
	_wave_timer -= delta
	if _wave_timer <= 0.0:
		_wave_timer = -1.0
		if elite_next:
			summon_elite()
		else:
			summon_next_wave()


## 다음 무리를 부른다(오류 로봇과 로봇 거미를 섞어서). 테스트·연출에서 바로 부를 수도 있다.
## 잠든 동안이나 방벽이 꺼진 뒤에는 부르지 않는다.
func summon_next_wave() -> Array[Enemy]:
	var made: Array[Enemy] = []
	if state == State.DEAD or dormant or not guarded or waves >= WAVES.size():
		return made
	minions = alive_minions()
	var w: Vector2i = WAVES[waves]
	waves += 1
	var ids: Array[StringName] = []
	# 오류 로봇과 거미를 번갈아 세운다(섞여 나온다).
	var g := w.x
	var s := w.y
	while g > 0 or s > 0:
		if g > 0:
			ids.append(CitySpecies.GLITCH)
			g -= 1
		if s > 0:
			ids.append(CitySpecies.SPIDER)
			s -= 1
	for i in ids.size():
		var e := _spawn_minion(ids[i], _spawn_point(summoned_total + i, i, ids.size()))
		if e:
			made.append(e)
	summoned_total += ids.size()
	Sfx.play_at(&"overheat", global_position + Vector3.UP * 4.0, 4.0, 0.7)
	GameEvents.notify("%s: 「삐—— 수리 로봇 호출」 — 로봇 %d마리가 나왔다 (%d/%d번째 무리)" % [data.display_name, ids.size(), waves,
		WAVES.size()], GameEvents.NoticeKind.WARNING)
	wave_summoned.emit(waves, made.duplicate())
	return made


## 정예 하나를 부른다(15마리를 다 쓰러뜨린 뒤 한 번만). 테스트·연출에서 바로 부를 수도 있다.
## 잠든 동안이나 방벽이 꺼진 뒤에는 부르지 않는다.
func summon_elite() -> Enemy:
	if state == State.DEAD or dormant or not guarded or elite_summoned:
		return null
	minions = alive_minions()
	elite_summoned = true
	var at := elite_point
	if at == Vector3.INF:
		var fwd := -global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
		at = global_position + fwd * 10.0
	elite = _spawn_minion(ELITE_ID, at, true, ELITE_HP_MULT, ELITE_DAMAGE_MULT)
	Sfx.play_at(&"overheat", global_position + Vector3.UP * 4.0, 6.0, 0.5)
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * 5.0, 0.0, 0.7)
	if elite:
		CombatFx.explosion(self, elite.global_position + Vector3.UP * 1.6, 2.6, Color(1.0, 0.3, 0.2, 0.6))
		GameEvents.notify("%s: 「정예 출동」 — 정예 「%s」이(가) 나왔다. 쓰러뜨리면 방벽이 꺼진다" % [data.display_name,
			elite.data.display_name], GameEvents.NoticeKind.WARNING)
		elite_called.emit(elite)
	return elite


func _elite_name() -> String:
	var d := GameDB.enemy(ELITE_ID)
	return d.display_name if d else "정예"


func _spawn_point(k: int, i: int, n: int) -> Vector3:
	if not spawn_points.is_empty():
		return spawn_points[k % spawn_points.size()]
	var a := lerpf(-1.2, 1.2, (float(i) + 0.5) / float(maxi(n, 1)))
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	return global_position + fwd.rotated(Vector3.UP, a) * 9.0


## 한 마리를 부른다: Lv 80에 맞추고 배율을 곱한다(로봇: 체력 60%, 피해 65%). elite면 정예로 올린다(정예 종은 그대로).
## 소환수 표시(경험치만 준다).
func _spawn_minion(id: StringName, at: Vector3, as_elite: bool = false, hp_mult: float = SUMMON_HP_MULT,
		dmg_mult: float = SUMMON_DAMAGE_MULT) -> Enemy:
	var parent := get_parent() as Node3D
	if parent == null:
		return null
	var e := EnemyBody.create(id)
	if e == null:
		return null
	e.summoned = true
	EnemyLevel.apply(e, FIXED_LEVEL, as_elite, hp_mult, dmg_mult)
	var ground := at
	if is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4.0, at + Vector3.DOWN * 8.0, CombatLayers.WORLD)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			ground = hit.position
	e.position = parent.to_local(ground + Vector3.UP * 0.1)
	var to_me := global_position - ground
	e.rotation.y = atan2(-to_me.x, -to_me.z)
	parent.add_child(e)
	e.reset_physics_interpolation()
	if target and target.alive:
		e.alert(target)
	CombatFx.explosion(self, ground + Vector3.UP * 0.8, 1.2, Color(1.0, 0.35, 0.2, 0.55))
	CombatFx.tracer(self, global_position + Vector3.UP * 3.7, ground + Vector3.UP * 0.8, Color(1.0, 0.3, 0.2), 0.05, 0.35)
	minions.append(e)
	return e


## 15마리와 정예를 다 쓰러뜨렸다: 방벽이 꺼지고 멈춘 심장이 드러난다(다시 켜지지 않고, 더 부르지 않는다).
func break_barrier() -> void:
	if not guarded:
		return
	guarded = false
	minions.clear()
	Sfx.play_at(&"armor_break", global_position + Vector3.UP * 4.0, 4.0, 0.6)
	CombatFx.explosion(self, global_position + Vector3.UP * 3.6, 4.0, Color(1.0, 0.35, 0.25, 0.5))
	var p := _find_player()
	if p:
		p.camera_rig.add_trauma(0.25)
	GameEvents.notify("방벽이 꺼졌다! %s의 가슴에 「멈춘 심장」이 드러났다 — 이제 공격이 들어간다" % data.display_name,
		GameEvents.NoticeKind.INFO)
	barrier_broken.emit()


## 부른 것을 모두 없앤다(싸움이 처음으로 돌아갈 때, 보스가 쓰러질 때).
func despawn_minions(fx: bool = true) -> void:
	for m in minions:
		if is_instance_valid(m) and not m.is_queued_for_deletion():
			if fx and m.is_inside_tree():
				CombatFx.explosion(m, m.global_position + Vector3.UP * 0.6, 0.9, Color(1.0, 0.4, 0.3, 0.5))
			m.queue_free()
	minions.clear()


func _exit_tree() -> void:
	despawn_minions(false)


# --- 동작 ---

func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	# 잠든 동안은 고개를 떨구고, 깨어나면 고개를 들어 덜덜 떤다(공격은 하지 않는다).
	var awake := 0.0 if dormant else 1.0
	var shake := sin(_clock * 37.0) * 0.015 * awake
	_rig.rot(&"head", Vector3(0.25 * (1.0 - awake) - 0.1 * awake + shake, sin(_clock * 0.7) * 0.15 * awake, shake))
	_rig.rot(&"chest", Vector3(shake * 0.5, 0, sin(_clock * 13.0) * 0.006 * awake))
	_rig.rot(&"arm_upper_r", Vector3(sin(_clock * 2.0) * 0.02 * awake, 0, 0))


func _die(info: DamageInfo, zone: int) -> void:
	guarded = false
	despawn_minions()
	super._die(info, zone)
	if _aura:
		_aura.visible = false
	Sfx.play_at(&"explosion", global_position + Vector3.UP * 3.0, 6.0, 0.5)
	CombatFx.explosion(self, global_position + Vector3.UP * 3.6, 5.0, Color(1.0, 0.45, 0.25, 0.6))


## 쓰러지면 앞으로 무너져 내리고 한참 뒤 사라진다.
func _process_dead(delta: float) -> void:
	_dead_time += delta
	if _visual:
		_visual.rotation.x = lerpf(0.0, -0.35, smoothstep(0.0, 2.0, _dead_time))
		_visual.position.y = -maxf(_dead_time - 14.0, 0.0) * 0.3
	if _dead_time > 22.0:
		queue_free()
