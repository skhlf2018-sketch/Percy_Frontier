class_name TutorialGuide
extends Node
## 조작 튜토리얼(사장님 결정: "구르는 거랑 그런 거 처음 시작할 때 튜토리얼 넣으면 될 것 같다").
## 새 캐릭터로 처음 시작하면 도입부 뒤에 한 번 나온다. 시킨 동작을 실제로 해야 다음으로 넘어간다.
## 진행 규칙은 TutorialFlow(화면 없는 로직)에 있고, 이 노드는 게임에서 일어난 일을 사건으로 바꿔 넣고
## 연습 허수아비(PracticeDummy)·연습용 은화를 놓고 화면(TutorialPanel)을 그린다.
## 튜토리얼 동안: HP가 바닥나지 않게 받쳐 주고, 구르기 단계에서는 스태미나를, 패리 단계에서는 공명을 채워 준다.
## 건너뛰기: 건너뛰기 키(기본 Enter)를 길게 누르거나 일시정지 메뉴 → 「튜토리얼 건너뛰기」.

signal ended(skipped: bool)

const DUMMY_SCENE := preload("res://src/enemies/practice_dummy.tscn")
## 통과하고 다음 단계를 보이기까지(초)
const CHEER_TIME := 1.1
## 마무리 한 줄을 보이는 시간(초)
const FINISH_SHOW := 7.0
## HP가 이 비율 밑으로 내려가지 않게 받친다.
const HP_FLOOR := 0.35
## 허수아비를 세우는 거리(m)
const DUMMY_DISTANCE := 6.0
## 허수아비에서 이만큼 멀어지면 앞에 다시 세운다.
const DUMMY_RELOCATE := 40.0
## 연습용 은화를 놓는 거리(m). 줍는 거리(Pickup.MAGNET_RADIUS)보다 멀어야 걸어가서 줍는다.
const LOOT_DISTANCE := 7.0
const LOOT_SILVER := 5
const CHEERS: Array[String] = ["좋아요!", "잘했어요!", "멋져요!", "바로 그거예요!"]

var flow := TutorialFlow.new()
var game: Game
var player: Player
var dummy: PracticeDummy
var panel: TutorialPanel

var _layer: CanvasLayer
var _cheer_left: float = 0.0
var _finish_left: float = -1.0
var _prepared: int = -1
var _prev_pos := Vector3.INF
var _prev_yaw: float = 0.0
var _prev_pitch: float = 0.0
var _was_on_floor: bool = true
var _was_dodging: bool = false
var _silver_before: int = 0
var _loot: Pickup = null
## 진짜 적(연습 허수아비 말고)이 플레이어와 싸우는 중인지. 그동안은 HP를 받쳐 주지 않는다(보스 앞에서 다시 하기로 버티는 일이 없게).
var _real_fight: bool = false
var _fight_check: float = 0.0


## 튜토리얼을 시작한다(Game이 부른다). start_index: 저장에서 이어 할 단계.
func begin(g: Game, start_index: int = 0) -> void:
	game = g
	player = g.player
	flow.start(start_index)
	flow.step_passed.connect(_on_step_passed)
	flow.finished.connect(_on_finished)
	_layer = CanvasLayer.new()
	_layer.layer = 6
	add_child(_layer)
	panel = TutorialPanel.new()
	_layer.add_child(panel)
	GameEvents.hit_confirmed.connect(_on_hit)
	GameEvents.player_damaged.connect(_on_player_damaged)
	GameEvents.parry_succeeded.connect(_on_parried)
	player.weapons.reload_started.connect(_on_reload_started)
	player.skills.skill_cast.connect(_on_skill_cast)
	if g.menus:
		g.menus.status_window.visibility_changed.connect(_on_status_window)
	_reset_trackers()
	_prepare_step()
	_refresh_panel()


func is_running() -> bool:
	return flow.is_active()


## 건너뛴다(일시정지 메뉴 등에서).
func skip() -> void:
	flow.skip()


func _exit_tree() -> void:
	_remove_dummy()
	_remove_loot()


# --- 사건 받기 ---

func _feed(event: StringName, amount: float = 1.0) -> void:
	if _cheer_left > 0.0 or not flow.is_active():
		return
	flow.feed(event, amount)


func _on_hit(result: HitResult) -> void:
	if result == null or dummy == null or not is_instance_valid(dummy) or result.target != dummy:
		return
	match result.kind:
		DamageInfo.Kind.GUN:
			_feed(&"gun_hit")
			if player.weapons.is_aiming():
				_feed(&"aim_hit")
		DamageInfo.Kind.MELEE:
			_feed(&"melee_hit")


## 빨간 ▲ 공격을 구르기로 피했다(무적으로 흘렸든 굴러서 벗어났든, PracticeDummy가 판정한다).
func _on_dummy_dodged() -> void:
	_feed(&"evade")


func _on_player_damaged(_amount: float, _source: Vector3, blocked: bool) -> void:
	if blocked:
		_feed(&"block")


func _on_parried(_enemy: Node) -> void:
	_feed(&"parry")


func _on_reload_started(_duration: float) -> void:
	_feed(&"reload")


## 치유 스킬(키 8)을 쓰면 회복 단계가 넘어간다(예전에는 회복약 「봉합」).
func _on_skill_cast(_slot: int, skill: SkillData) -> void:
	if skill and skill.kind == SkillData.Kind.HEAL:
		_feed(&"heal")


func _on_status_window() -> void:
	if game and game.menus and game.menus.status_window.visible:
		_feed(&"device")


func _reset_trackers() -> void:
	_prev_pos = player.global_position
	_prev_yaw = player.yaw
	_prev_pitch = player.pitch
	_was_on_floor = player.is_on_floor()
	_was_dodging = player.is_dodging()
	_silver_before = GameState.silver


## 움직임·시선·점프·구르기·줍기는 매 물리 프레임 상태를 보고 사건으로 바꾼다(치유 스킬은 _on_skill_cast).
func _physics_process(_delta: float) -> void:
	if player == null or not is_instance_valid(player) or not flow.is_active():
		return
	var pos := player.global_position
	var step := Vector2(pos.x - _prev_pos.x, pos.z - _prev_pos.z).length()
	_prev_pos = pos
	# 순간 이동(공명 이동·부활)은 걸음으로 세지 않는다.
	if step < 1.0 and player.alive:
		if player.sprinting:
			_feed(&"sprint", step)
		_feed(&"move", step)
	var turn := absf(angle_difference(_prev_yaw, player.yaw)) + absf(player.pitch - _prev_pitch)
	_prev_yaw = player.yaw
	_prev_pitch = player.pitch
	if turn < 1.0:
		_feed(&"look", turn)
	var on_floor := player.is_on_floor()
	if _was_on_floor and not on_floor and player.velocity.y > 2.0:
		_feed(&"jump")
	_was_on_floor = on_floor
	var dodging := player.is_dodging()
	if dodging and not _was_dodging:
		_feed(&"dodge")
	_was_dodging = dodging
	var silver := GameState.silver
	if silver > _silver_before and flow.current_id() == &"loot":
		_feed(&"pickup")
	_silver_before = silver
	_support()


## 튜토리얼 동안 받쳐 주기: HP 바닥, 구르기 단계의 스태미나, 패리 단계의 공명, 허수아비 자리
func _support() -> void:
	var st := player.stats
	_fight_check -= get_physics_process_delta_time()
	if _fight_check <= 0.0:
		_fight_check = 0.5
		_real_fight = _real_enemy_engaged()
	if player.alive and not _real_fight and st.hp < st.max_hp * HP_FLOOR:
		st.heal(st.max_hp * HP_FLOOR - st.hp)
	var id := flow.current_id()
	if id in [&"dodge", &"evade"] and st.stamina < Player.DODGE_COST * 1.5:
		st.stamina = minf(st.max_stamina, Player.DODGE_COST * 1.5)
		st.changed.emit()
	if id == &"parry" and st.resonance < st.max_resonance:
		st.add_resonance(st.max_resonance - st.resonance)
	if flow.current_dummy() != &"":
		if dummy == null or not is_instance_valid(dummy):
			_spawn_dummy()
		elif dummy.global_position.distance_to(player.global_position) > DUMMY_RELOCATE:
			_place_dummy()
	if id == &"loot" and (_loot == null or not is_instance_valid(_loot)) and GameState.silver <= _silver_before:
		_spawn_loot()


## 연습 허수아비가 아닌 적이 플레이어를 노리고 싸우는 중인지
func _real_enemy_engaged() -> bool:
	for node in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var e := node as Enemy
		if e and e != dummy and e.is_alive() and e.target == player and e.is_engaged():
			return true
	return false


func _process(delta: float) -> void:
	if panel == null:
		return
	# 퀴즈 창(세디아의 습힝킁승·스핑크스)이 떠 있는 동안은 가운데가 겹치지 않게 튜토리얼 창과 표시를 숨긴다.
	panel.visible = not (game != null and game.hud != null and game.hud.quiz_panel != null and game.hud.quiz_panel.visible)
	if _finish_left >= 0.0:
		_finish_left -= delta
		if _finish_left < 0.0:
			queue_free()
		return
	if flow.hold_skip(Input.is_action_pressed(&"tutorial_skip"), delta):
		return
	if _cheer_left > 0.0:
		_cheer_left -= delta
		if _cheer_left <= 0.0:
			_prepare_step()
	_refresh_panel()


# --- 단계 ---

func _on_step_passed(index: int) -> void:
	GameState.tutorial_step = flow.index if flow.is_active() else index
	Sfx.play_ui(&"discover", -6.0)
	panel.cheer(CHEERS[index % CHEERS.size()])
	_cheer_left = CHEER_TIME


func _on_finished(skipped: bool) -> void:
	GameState.tutorial = flow.saved_state()
	GameState.tutorial_step = 0
	_remove_dummy()
	_remove_loot()
	if skipped:
		GameEvents.notify("튜토리얼을 건너뛰었어요. 다시 하려면 일시정지 메뉴 → 튜토리얼 다시 하기.", GameEvents.NoticeKind.INFO)
		ended.emit(true)
		queue_free()
		return
	panel.show_finish(TutorialFlow.FINISH_TEXT)
	_finish_left = FINISH_SHOW
	ended.emit(false)


## 새 단계에 들어갈 때 준비한다(허수아비 모양, 무기, 탄창, 치유 스킬, 은화).
func _prepare_step() -> void:
	if not flow.is_active() or _prepared == flow.index:
		return
	_prepared = flow.index
	_reset_trackers()
	var want := flow.current_dummy()
	if want != &"":
		if dummy == null or not is_instance_valid(dummy):
			_spawn_dummy()
		dummy.set_mode(_dummy_mode(want))
	elif _dummy_needed_later():
		if dummy and is_instance_valid(dummy):
			dummy.set_mode(PracticeDummy.Mode.IDLE)
	else:
		# 더 쓰지 않으면 치운다(은화 줍기 길을 막지 않게).
		_remove_dummy()
	match flow.current_id():
		&"shoot":
			if player.weapons.is_melee_equipped():
				player.weapons.select_slot(WeaponManager.Slot.PRIMARY)
		&"reload":
			_prepare_reload()
		&"parry":
			_ensure_parry_slot()
		&"heal":
			_prepare_heal()
		&"loot":
			_spawn_loot()


## 지금 단계 뒤에 허수아비가 필요한 단계가 남았는지
func _dummy_needed_later() -> bool:
	for i in range(flow.index, TutorialFlow.step_count()):
		if TutorialFlow.STEPS[i].get("dummy", &"") != &"":
			return true
	return false


static func _dummy_mode(want: StringName) -> int:
	match want:
		&"heavy":
			return PracticeDummy.Mode.HEAVY
		&"light":
			return PracticeDummy.Mode.LIGHT
	return PracticeDummy.Mode.IDLE


## 재장전 단계: 총을 들게 하고, 탄창이 가득 차 있으면 반쯤 비워(뺀 탄은 예비 탄으로) 재장전할 수 있게 한다.
func _prepare_reload() -> void:
	var w := player.weapons
	if w.is_melee_equipped():
		w.select_slot(WeaponManager.Slot.PRIMARY)
	var gun := w.current_gun()
	if gun == null:
		return
	if gun.data.uses_heat:
		w.select_slot(WeaponManager.Slot.SECONDARY)
		gun = w.current_gun()
		if gun == null or gun.data.uses_heat:
			return
	var type := gun.data.ammo_type
	if gun.mag >= gun.capacity:
		var removed := gun.capacity >> 1
		gun.mag -= removed
		player.ammo.counts[type] = player.ammo.get_count(type) + removed
	if player.ammo.get_count(type) <= 0:
		player.ammo.counts[type] = gun.capacity
	w.ammo_changed.emit()


## 패리가 스킬 칸에 없으면(예전 캐릭터가 뺀 경우) 빈 칸에 넣는다.
func _ensure_parry_slot() -> void:
	if GameState.skill_slots.has(GameState.PARRY_SKILL):
		return
	var free := GameState.skill_slots.find(&"")
	if free >= 0:
		GameState.assign_skill(GameState.PARRY_SKILL, free)


## 치유 스킬 단계: 재사용 대기를 풀고 공명을 채워 두고, HP가 거의 차 있으면 조금 깎아 둔다(가득 차면 쓸 수 없다).
func _prepare_heal() -> void:
	player.skills.cooldowns.erase(GameState.HEAL_SKILL)
	var st := player.stats
	st.add_resonance(st.max_resonance - st.resonance)
	if st.hp > st.max_hp * 0.7:
		st.hp = st.max_hp * 0.55
		st.changed.emit()


# --- 연습 허수아비·은화 ---

func _spawn_dummy() -> void:
	_remove_dummy()
	dummy = DUMMY_SCENE.instantiate()
	dummy.player = player
	dummy.mode = _dummy_mode(flow.current_dummy())
	dummy.attack_dodged.connect(_on_dummy_dodged)
	game.add_child(dummy)
	_place_dummy()


## 플레이어 앞(막힌 데가 있으면 옆으로 돌려 가며 찾은 빈 곳)의 땅에 세우고 플레이어를 보게 한다.
func _place_dummy() -> void:
	var at := _open_spot(DUMMY_DISTANCE)
	dummy.global_position = at
	dummy.home_position = at
	var to := player.global_position - at
	to.y = 0.0
	if to.length_squared() > 0.01:
		dummy.rotation.y = atan2(-to.x, -to.z)
		dummy.home_yaw = dummy.rotation.y
	dummy.reset_physics_interpolation()


## 플레이어가 보는 쪽으로 dist만큼 떨어진, 가는 길이 막히지 않은 땅 위의 자리
func _open_spot(dist: float) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var best := player.global_position
	for i in 8:
		var ang := player.yaw + (PI * 0.25) * float((i + 1) >> 1) * (1.0 if i % 2 == 0 else -1.0)
		var dir := Basis(Vector3.UP, ang) * Vector3.FORWARD
		var spot := player.global_position + dir * dist
		var ground := Pickup.ground_below(player, spot + Vector3.UP * 2.0, 20.0)
		# 눈높이와 무릎 높이 둘 다 막히지 않아야 걸어갈 수 있다(낮은 바위·통나무). 비탈을 따라 그 자리의 땅 위로 쏜다.
		var blocked := false
		var feet := player.global_position
		for h: float in [player.get_eye_position().y - feet.y, 0.5]:
			var q := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * h, ground + Vector3.UP * h,
				CombatLayers.WORLD | CombatLayers.ENEMY, [player.get_rid()])
			blocked = blocked or not space.intersect_ray(q).is_empty()
		if blocked:
			continue
		if absf(ground.y - player.global_position.y) < 2.5:
			return ground
		if i == 0:
			best = ground
	return best if best != player.global_position else player.global_position + (Basis(Vector3.UP, player.yaw) * Vector3.FORWARD) * dist


func _remove_dummy() -> void:
	if dummy and is_instance_valid(dummy):
		# 지우기는 프레임 끝에 일어나니, 같은 프레임의 자리 찾기 광선에 걸리지 않게 충돌을 먼저 끈다.
		dummy.collision_layer = 0
		dummy.queue_free()
	dummy = null


func _spawn_loot() -> void:
	_remove_loot()
	var spot := _open_spot(LOOT_DISTANCE)
	_silver_before = GameState.silver
	_loot = Pickup.spawn_silver(game, spot + Vector3.UP * 0.5, LOOT_SILVER)


func _remove_loot() -> void:
	if _loot and is_instance_valid(_loot):
		_loot.queue_free()
	_loot = null


# --- 화면 ---

func _refresh_panel() -> void:
	if panel == null or not flow.is_active():
		return
	if _cheer_left > 0.0:
		return
	var s := flow.current()
	var keys: Array[String] = []
	for k in s.get("keys", []):
		keys.append(_key_text(k))
	var skip_key := Settings.binding_text(&"tutorial_skip")
	panel.show_step(flow.progress_text(), _fill(String(s.get("text", ""))), keys, flow.step_ratio(), flow.count_text(),
		"건너뛰기: %s 길게 누르기" % skip_key, flow.skip_ratio())
	# 허수아비가 멀면 머리 위에 ▼ 표시(가까우면 이름표가 있으니 숨긴다). 은화 줍기 때는 은화 위에.
	var cam := player.camera
	if flow.current_id() == &"loot" and _loot and is_instance_valid(_loot):
		panel.set_marker(cam, _loot.global_position + Vector3.UP * 0.6, "▼ 은화")
	elif dummy != null and is_instance_valid(dummy) and flow.current_dummy() != &"" \
			and dummy.global_position.distance_to(player.global_position) > PracticeDummy.ATTACK_RANGE + 1.0:
		var label := "▼ 연습 허수아비" if flow.current_dummy() == &"idle" else "▼ 연습 허수아비 · 가까이 가요"
		panel.set_marker(cam, dummy.marker_position() + Vector3.UP * 0.25, label)
	else:
		panel.set_marker(null, Vector3.ZERO, "")


## 키 칸 글: 입력 동작이면 지금 키 설정의 이름, 「{parry}」는 패리가 든 스킬 칸의 키, 나머지는 그대로
func _key_text(k: Variant) -> String:
	if k is StringName:
		return Settings.binding_text(k)
	var s := String(k)
	if s == "{parry}":
		var slot := GameState.skill_slots.find(GameState.PARRY_SKILL)
		if slot < 0:
			return "공명 장치 → 스킬에서 패리를 넣어요"
		return "%s (스킬 %d)" % [Settings.binding_text(StringName("skill_%d" % (slot + 1))), slot + 1]
	return s


func _fill(text: String) -> String:
	var heal := GameState.evolved_skill(GameState.HEAL_SKILL)
	var heal_name := heal.display_name if heal else "재생"
	return text.replace("{heal}", heal_name)
