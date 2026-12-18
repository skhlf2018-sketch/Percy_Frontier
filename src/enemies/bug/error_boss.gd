class_name ErrorBoss
extends Enemy
## 8지역 보스 「오류」(이름은 임시 — tools/gen_enemy_data_bug.py의 BOSS_NAME 한 곳), Lv 230(본부장 임시값)·체력 1,400,000·공격력 600~900
## (사장님 결정: 이 지역은 체력 2배, 보스 공격력 1.5배 — 본부장 임시값 700,000·400~600에 곱했다).
## 북쪽 「오류의 방」(ErrorArena)에서 기다린다. 사장님 결정: 체력바가 거짓말을 하고, 플레이어의 버튼을 훔쳐 간다.
##  - 거짓 체력바(LyingBar): 보이는 수치만 틀리고 실제 체력(hp)은 정직하게 깎인다. 단서: 거짓말이 바뀔 때마다 2초 동안 정직한
##    순간(이름이 깨지지 않는다), 진짜 체력으로 넘어가는 단계(50%), 몸 둘레의 깨진 조각 수(조각 하나 = 체력 1/12).
##  - 버튼 훔치기(button_steal): 전조(1.1초) 동안 손을 뻗고(「버튼을 노린다!」 — 화면: 「구르면 지킨다」), 전조가 시작된 뒤
##    한 번이라도 구르기를 시작했으면(또는 끝나는 순간 무적이면) 지킨다. 전조 전에 미리 굴러 둔 것은 치지 않는다(Player.dodge_count).
##    못 지키면 총 쏘기·정조준·가방 열기 가운데 아직 안 훔친 것 하나를 STEAL_SECONDS초 훔친다(StolenButtons, 덜 중요한 것만 —
##    움직이기·구르기·점프·ESC·근접 공격은 절대 못 훔친다). 싸움이 끝나거나 처음으로 돌아가거나 쓰러지면 모두 돌려준다.
##  - 좌표 오류(coord_warp): 전조 동안 플레이어가 선 자리에 회색 네모(반지름 WARP_RADIUS)를 그리고, 끝나면 그 자리로 순간이동해
##    내려찍는다(네모 밖이면 안 맞는다). 깜빡임 없이 조각으로 흩어졌다 모인다.
##  - 깨진 손톱(막을 수 있는 할퀴기 — 보스라 패리는 안 통한다), 널 돌진(막을 수 없다, 벽에 부딪혀도 기절하지 않는다),
##    오류 상자 던지기(세 개를 부채꼴로, 막을 수 없다).
##  - 체력 절반(진짜): 「오류가 번진다」— 공격력 ×ENRAGE_MULT, 훔치는 시간이 길어진다(STEAL_SECONDS_ENRAGED).
## 보스 규칙상 패리는 통하지 않는다. 방 밖에서 한 공격은 무효(BossRoom).

signal awakened
signal enraged_now
signal button_stolen(button: StringName)

const ENRAGE_RATIO := 0.5
const ENRAGE_MULT := 1.2
const STEAL_ID := &"button_steal"
const WARP_ID := &"coord_warp"
const CUBES_ID := &"error_cubes"
const CHARGE_ID := &"null_charge"
const STEAL_SECONDS := 9.0
const STEAL_SECONDS_ENRAGED := 12.0
const WARP_RADIUS := 3.5
## 몸 둘레 조각이 도는 반지름·높이: 머리 위에 깨진 고리처럼 떠서 몸을 가리지 않고 세기 쉽다(선임)
const SHARD_RADIUS := 1.9
const SHARD_HEIGHT := 4.15

var dormant: bool = true
var enraged: bool = false
var room_rect := Rect2()
var sealed_rects: Array[Rect2] = []
var room_sealed: bool = false
var nullified_hits: int = 0
## 싸움이 시작된 뒤 흐른 시간(거짓 체력바의 시계)
var fight_time: float = 0.0
## 좌표 오류로 내려찍을 자리(전조 동안)
var warp_at := Vector3.ZERO
## 시험용 셈: 훔친 횟수·굴러서 피한 횟수·좌표 오류로 맞힌 횟수
var steals: int = 0
var steal_dodged: int = 0
var warp_hits: int = 0

var _base_damage_mult: float = 1.0
var _void_notice: float = 0.0
var _dead_time: float = 0.0
var _shards: Array[MeshInstance3D] = []
## 잃은 조각 자리(희미한 빈 틀 — 몇 개가 빠졌는지 세기 쉽게)
var _slots: Array[MeshInstance3D] = []
var _shard_root: Node3D
var _warp_mark: MeshInstance3D
## 몸 둘레를 천천히 도는 깨진 글자 띠
var _glyph_band: Node3D
## 거짓 체력바 소리: 지난 프레임에 정직했는지
var _was_truthful: bool = true
## 훔치기 전조가 시작될 때 상대가 굴렀던 횟수(Player.dodge_count). 그 뒤로 늘었으면 전조 중에 구른 것이다(-1: 전조 아님).
var _reach_dodges: int = -1
var _reach_player: Player = null


func _on_ready() -> void:
	_base_damage_mult = damage_mult
	_shard_root = Node3D.new()
	_shard_root.name = "Shards"
	add_child(_shard_root)
	# 조각(진짜 체력)은 크고 은은하게 빛나는 체크무늬 상자, 잃은 자리는 희미한 빈 틀로 남는다(깜빡이지 않는다).
	var shard_mesh := BoxMesh.new()
	shard_mesh.size = Vector3.ONE * 0.42
	var slot_mesh := BoxMesh.new()
	slot_mesh.size = Vector3.ONE * 0.26
	for i in LyingBar.SHARDS:
		var m := MeshInstance3D.new()
		m.mesh = shard_mesh
		m.material_override = BugModels.shard_material()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shard_root.add_child(m)
		_shards.append(m)
		var slot := MeshInstance3D.new()
		slot.mesh = slot_mesh
		slot.material_override = BugModels.slot_material()
		slot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot.visible = false
		_shard_root.add_child(slot)
		_slots.append(slot)
	_glyph_band = BugModels.glyph_band(1.45, 1.55)
	add_child(_glyph_band)
	_warp_mark = MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(WARP_RADIUS * 2.0, 0.04, WARP_RADIUS * 2.0)
	_warp_mark.mesh = plane
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(0.78, 0.78, 0.82, 0.4)
	wm.albedo_texture = BugModels.warp_mark_texture()
	wm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_warp_mark.material_override = wm
	_warp_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_warp_mark.top_level = true
	_warp_mark.visible = false
	add_child(_warp_mark)
	_update_shards(0.0)


# --- 공개 조회 ---

func shows_overhead_health() -> bool:
	return false


func marker_position() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"head") + Vector3.UP * 1.0
	return super.marker_position()


## 체력바에 보이는(거짓말하는) 비율
func shown_ratio() -> float:
	return LyingBar.shown_ratio(health_ratio(), fight_time)


## 체력바에 보이는 이름(거짓말하는 동안 깨진다)
func shown_name() -> String:
	return LyingBar.shown_name(data.display_name, fight_time)


func is_truthful() -> bool:
	return LyingBar.is_truthful(fight_time)


## 몸 둘레에 남은 깨진 조각 수(진짜 체력)
func shards_shown() -> int:
	var n := 0
	for s in _shards:
		if s.visible:
			n += 1
	return n


func is_warp_warning() -> bool:
	return state == State.ATTACK and _attack != null and _attack.id == WARP_ID and _attack_phase == AttackPhase.WINDUP


func is_reaching() -> bool:
	return state == State.ATTACK and _attack != null and _attack.id == STEAL_ID and _attack_phase == AttackPhase.WINDUP


## 버튼 훔치기 전조가 얼마나 찼는지(0..1, 전조가 아니면 -1) — 화면의 「구르면 지킨다」 막대
func reach_progress() -> float:
	if not is_reaching():
		return -1.0
	return clampf(1.0 - _attack_timer / maxf(_attack.windup, 0.01), 0.0, 1.0)


## 이번 훔치기 전조가 시작된 뒤 p가 구르기를 시작했는지(그러면 이 훔치기는 지킨다). 훔치기 공격 중이 아니면 false.
func rolled_since_reach(p: Player) -> bool:
	if p == null or _reach_dodges < 0 or p != _reach_player:
		return false
	if state != State.ATTACK or _attack == null or _attack.id != STEAL_ID:
		return false
	return p.dodge_count > _reach_dodges


# --- 깨어나기·처음으로 ---

func awaken(p: Player) -> void:
	if not dormant or state == State.DEAD:
		return
	dormant = false
	fight_time = 0.0
	awakened.emit()
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * eye_height, 4.0, 1.5)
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
	release_buttons(false)
	target = null
	awareness = 0.0
	enraged = false
	damage_mult = _base_damage_mult
	fight_time = 0.0
	dormant = true
	velocity = Vector3.ZERO
	global_position = home_position
	rotation.y = home_yaw
	reset_physics_interpolation()
	if _warp_mark:
		_warp_mark.visible = false
	_update_shards(0.0)
	_set_state(State.IDLE)


## 훔쳐 간 버튼을 모두 돌려준다(싸움이 끝나거나 처음으로 돌아갈 때). 돌려준 수.
func release_buttons(notify: bool = true) -> int:
	var p := target if target and is_instance_valid(target) else _find_player()
	if p == null:
		return 0
	var back := p.stolen_buttons.clear()
	if notify and not back.is_empty():
		Sfx.play(&"bug_return", -3.0)
		GameEvents.notify("훔쳐 간 버튼을 모두 되찾았다", GameEvents.NoticeKind.INFO)
	return back.size()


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


# --- 피해(실제 체력은 정직하게 깎인다) ---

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


func _enrage() -> void:
	enraged = true
	damage_mult = _base_damage_mult * ENRAGE_MULT
	_cooldowns.erase(STEAL_ID)
	CombatFx.float_text(self, global_position + Vector3.UP * (eye_height + 0.8), "오류가 번진다!", BugModels.MAGENTA, 1.6)
	GameEvents.notify("%s의 오류가 번진다 — 진짜 체력이 절반 아래로 내려갔다(이 알림은 거짓말하지 않는다). 공격이 세지고 버튼을 더 오래 훔친다" %
		data.display_name, GameEvents.NoticeKind.WARNING)
	enraged_now.emit()


func _nullify(info: DamageInfo) -> void:
	nullified_hits += 1
	var at := info.hit_position if info.hit_position != Vector3.ZERO else global_position + Vector3.UP * 2.0
	CombatFx.float_text(self, at, "무효", Color(0.78, 0.8, 0.84))
	if _void_notice <= 0.0:
		_void_notice = 5.0
		GameEvents.notify("무효 — 방 밖에서 한 공격은 %s에게 닿지 않는다. 방 안으로 들어가라" % data.display_name,
			GameEvents.NoticeKind.INFO)


func _die(info: DamageInfo, zone: int) -> void:
	release_buttons(true)
	if _warp_mark:
		_warp_mark.visible = false
	super._die(info, zone)
	_update_shards(0.0)


# --- 상태 ---

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_void_notice = maxf(0.0, _void_notice - delta)
	if state == State.DEAD:
		return
	if not dormant:
		fight_time += delta
		var truthful := is_truthful()
		if truthful != _was_truthful:
			Sfx.play(&"bug_bar_truth" if truthful else &"bug_bar_lie", -9.0)
		_was_truthful = truthful
	else:
		_was_truthful = true
	_update_shards(delta)
	if _warp_mark:
		_warp_mark.visible = is_warp_warning()
		if _warp_mark.visible:
			_warp_mark.global_position = warp_at + Vector3.UP * 0.04


## 몸 둘레 조각: 진짜 체력만큼만 보이고(LyingBar.shards_left) 천천히 돈다(깜빡이지 않는다).
func _update_shards(_delta: float) -> void:
	if _shard_root == null:
		return
	var left := LyingBar.shards_left(health_ratio()) if state != State.DEAD else 0
	for i in _shards.size():
		var s := _shards[i]
		s.visible = i < left
		var a := TAU * float(i) / float(_shards.size()) + _clock * 0.5
		s.position = Vector3(cos(a) * SHARD_RADIUS, SHARD_HEIGHT + 0.12 * sin(a * 2.0 + _clock), sin(a) * SHARD_RADIUS)
		s.rotation = Vector3(_clock * 0.7 + i, _clock * 0.5, 0)
		if i < _slots.size():
			_slots[i].visible = not s.visible and state != State.DEAD
			_slots[i].position = s.position
			_slots[i].rotation = s.rotation
	if _glyph_band:
		_glyph_band.visible = state != State.DEAD
		_glyph_band.rotation.y = -_clock * 0.35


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
	if dist < 3.0:
		_stop(delta)
		_face_toward(target.global_position, delta)
	else:
		_move_toward(goal, data.run_speed if dist > 7.0 else data.walk_speed, delta)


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
		CUBES_ID:
			return ang <= 35.0
		STEAL_ID:
			return not target.stolen_buttons.free_buttons().is_empty()
		&"error_claw":
			return ang <= 50.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	var at := global_position + Vector3.UP * eye_height
	match a.id:
		STEAL_ID:
			# 전조가 시작된 지금의 구르기 횟수를 적어 둔다(이 뒤로 구르면 지킨다. 미리 굴러 둔 것은 치지 않는다).
			_reach_player = target if target else _find_player()
			_reach_dodges = _reach_player.dodge_count if _reach_player else -1
			Sfx.play_at(&"bug_reach", at, 2.0)
			CombatFx.float_text(self, at + Vector3.UP * 0.6, "버튼을 노린다! — 굴러라", Color(1.0, 0.85, 0.3), 1.2)
		WARP_ID:
			warp_at = Vector3(target.global_position.x, global_position.y, target.global_position.z) if target else global_position
			warp_at = _clamp_to_room(warp_at, 1.5)
			Sfx.play_at(&"anvil_strike", at, -2.0, 1.4)
		CHARGE_ID:
			Sfx.play_at(&"charger_roar", at, 2.0, 0.7)


func _on_attack_active(a: EnemyAttackData) -> void:
	match a.id:
		STEAL_ID:
			try_steal(target if target else _find_player())
			_reach_dodges = -1
			_reach_player = null
		WARP_ID:
			warp_slam(a)
		CUBES_ID:
			# 가운데 한 발은 Enemy가 쏜다. 양옆으로 하나씩 더(부채꼴 셋).
			_fire_projectile_fan(a, 2, 26.0)


## 버튼을 훔친다: 전조가 시작된 뒤 구르기를 시작했거나(rolled_since_reach) 지금 무적이면 지킨다.
## 훔친 버튼(없으면 &"")을 돌려준다. button을 주면 그것을 노린다(시험용).
func try_steal(p: Player, button: StringName = &"") -> StringName:
	if p == null or not p.alive:
		return &""
	if p.is_invulnerable() or rolled_since_reach(p):
		steal_dodged += 1
		CombatFx.float_text(self, p.global_position + Vector3.UP * 2.0, "버튼을 지켰다!", Color(0.7, 1.0, 0.7))
		return &""
	var free := p.stolen_buttons.free_buttons()
	if button == &"":
		if free.is_empty():
			return &""
		button = free[randi() % free.size()]
	elif not StolenButtons.can_steal(button):
		return &""
	var secs := STEAL_SECONDS_ENRAGED if enraged else STEAL_SECONDS
	if not p.stolen_buttons.steal(button, secs):
		return &""
	steals += 1
	Sfx.play(&"bug_steal", -2.0)
	CombatFx.float_text(self, p.global_position + Vector3.UP * 2.0, "「%s」 도둑맞음!" % StolenButtons.button_name(button),
		BugModels.MAGENTA)
	GameEvents.notify("「%s」 버튼을 도둑맞았다(%d초) — 근접 공격·구르기는 된다" % [StolenButtons.button_name(button), int(secs)],
		GameEvents.NoticeKind.WARNING)
	button_stolen.emit(button)
	return button


## 좌표 오류: 표시한 자리로 순간이동해 내려찍는다. 네모(WARP_RADIUS) 안이면 맞는다. 맞혔으면 true.
func warp_slam(a: EnemyAttackData) -> bool:
	CombatFx.impact(self, global_position + Vector3.UP * 1.5, Color(0.6, 0.6, 0.65), 1.0, 0.5)
	Sfx.play_at(&"bug_warp", global_position + Vector3.UP * 1.5, 2.0)
	global_position = Vector3(warp_at.x, global_position.y, warp_at.z)
	reset_physics_interpolation()
	CombatFx.impact(self, global_position + Vector3.UP * 0.5, Color(0.6, 0.6, 0.65), 1.4, 0.6)
	Sfx.play_at(&"wall_crash", global_position + Vector3.UP, 4.0, 0.8)
	var p := target if target else _find_player()
	if p == null or not p.alive:
		return false
	var d := Vector2(p.global_position.x - warp_at.x, p.global_position.z - warp_at.z)
	if absf(d.x) > WARP_RADIUS or absf(d.y) > WARP_RADIUS:
		return false
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = false
	info.knockback = 8.0
	info.direction = Vector3(d.x, 0.0, d.y).normalized() if d.length() > 0.1 else -global_basis.z
	info.hit_position = global_position
	var res: Dictionary = p.receive_enemy_attack(info)
	if bool(res.get("evaded", false)):
		return false
	warp_hits += 1
	return true


func _projectile_color() -> Color:
	return BugModels.MAGENTA


func _projectile_size() -> float:
	return 0.9


# --- 동작 ---

func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null or _attack == null or state != State.ATTACK:
		return
	match _attack.id:
		STEAL_ID:
			var t := 1.0 if _attack_phase != AttackPhase.WINDUP else clampf(1.0 - _attack_timer / maxf(_attack.windup, 0.01), 0.0, 1.0)
			_rig.rot(&"arm_upper_r", Vector3(-1.5 * t, 0, 0))
			_rig.rot(&"arm_upper_l", Vector3(-1.5 * t, 0, 0))
		WARP_ID:
			if _attack_phase == AttackPhase.WINDUP:
				_rig.move(&"root", Vector3(0, -0.3, 0))
		CHARGE_ID:
			_rig.rot(&"spine", Vector3(-0.3, 0, 0))


func _process_dead(delta: float) -> void:
	_dead_time += delta
	if _visual:
		_visual.rotation.x = lerpf(0.0, -1.3, smoothstep(0.0, 1.2, _dead_time))
		_visual.position.y = -maxf(_dead_time - 8.0, 0.0) * 0.4
	if _dead_time > 14.0:
		queue_free()
