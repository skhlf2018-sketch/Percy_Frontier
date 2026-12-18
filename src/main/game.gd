class_name Game
extends Node
## 게임 진행 루트: 시험장·플레이어·HUD·메뉴를 묶고 일시정지, 사망과 부활, 시설 메뉴를 처리한다.
## 이어진 세계의 지역(퍼시 외곽권·세디아)은 보스 포탈로 오간다. 지역을 옮기면 지역 장면만 바꾸고
## 플레이어·HUD·메뉴는 그대로 둔다(진행 상태는 GameState에 있다). 저장에는 어느 지역에 있었는지가 남는다.

signal region_changed(region_id: StringName)

enum Mode { FIELD, TRAINING }

const ARENA_SCENE := preload("res://src/world/combat_arena.tscn")
const PLAYER_SCENE := preload("res://src/player/player.tscn")
const TITLE_SCENE_PATH := "res://src/ui/menus/title_screen.tscn"
const GAME_SCENE_PATH := "res://src/main/game.tscn"
const RESPAWN_DELAY := 2.5

## 다음에 시작할 공간(타이틀이 장면을 바꾸기 전에 정한다)
static var next_mode: int = Mode.FIELD
## 다음 게임을 새 캐릭터로 시작할 때의 설정(캐릭터 생성 화면이 정한다)
static var next_new_game: Dictionary = {}
## 다음 게임에서 불러올 저장 문서(SaveSystem.read 결과)
static var next_load: Dictionary = {}

## 이 게임의 공간. 트리에 넣기 전에 정하지 않으면 next_mode를 따른다.
var mode: int = -1
## 현재 공간(필드 또는 훈련장)
var world: GameWorld
## 훈련장일 때만 있다.
var arena: CombatArena
## 지금 지역(훈련장이면 null)
var region: RegionWorld
## 1지역 퍼시 외곽권에 있을 때만 있다.
var field: FieldWorld
## 2지역 세디아에 있을 때만 있다.
var desert: DesertWorld
## 세디아의 실내 구역 대피라미드 안에 있을 때만 있다.
var pyramid: PyramidWorld
## 3지역 써디 정글에 있을 때만 있다.
var jungle: JungleWorld
## 4지역 포르스 시티에 있을 때만 있다.
var city: CityWorld
## 포르스 시티의 실내 구역 기계성 안에 있을 때만 있다.
var citadel: CitadelWorld
## 5지역 파레고에 있을 때만 있다.
var parego: ParegoWorld
var sikcity: SikWorld
## 식시티 밑의 공룡 지역(RegionDB.SIK_DEEP, 이름 「식#@싯2347..?티」)
var sikdeep: SikDeepWorld
## 7지역 세비(감옥)(RegionDB.PRISON)
var prison: PrisonWorld
## 8지역 「에#$이21^티*&!」(RegionDB.BUG, 이름은 임시)
var bugworld: BugWorld
## 식시티 유령 연출(고추장 무기가 가방에 들어오면 바닥이 꺼진다). 없으면 null
var ghost_fall: GochuGhostFall
var player: Player
var hud: Hud
var menus: MenuLayer
## 부활 위치(마지막으로 휴식한 거점)
var checkpoint := Transform3D()
## 부활 위치의 거점(저장용 이름을 얻는다)
var checkpoint_point: SupplyPoint
## 새 캐릭터 설정. 비어 있으면 next_new_game을 따른다.
var new_game_config: Dictionary = {}
## 불러올 저장 문서. 비어 있으면 next_load를 따른다.
var load_doc: Dictionary = {}
var intro: IntroSequence
## 조작 튜토리얼(새 캐릭터로 처음 시작할 때, 또는 일시정지 메뉴에서 다시 할 때)
var tutorial: TutorialGuide
## 퍼시 주민과 시설(필드일 때만)
var services: TownServices
## 공명 장치의 야간투시 화면(밤의 써디 정글·포르스 시티, 필드일 때만). 지역을 옮겨도 그대로 둔다.
var night_vision: NightVision

var _autosave_pending: float = -1.0

var _respawn_timer: float = -1.0
## 사망 순간에 교전 중이던 야외 무리(부활할 때 처음 상태로 되돌린다)
var _engaged_at_death: Array[EncounterGroup] = []


func _ready() -> void:
	if mode < 0:
		mode = next_mode
	if new_game_config.is_empty() and load_doc.is_empty():
		new_game_config = next_new_game
		load_doc = next_load
	next_new_game = {}
	next_load = {}
	# 세비 「쫓기던 중」 표시를 적을 칸: 이 게임이 불러온 칸부터(저장할 때마다 SaveSystem.write가 더한다)
	SaveSystem.used_slots.clear()
	SaveSystem.pursuit_active = false
	if String(load_doc.get("slot", "")) != "":
		SaveSystem.used_slots.append(String(load_doc.get("slot", "")))
	if not load_doc.is_empty():
		mode = Mode.FIELD
		GameState.from_dict(load_doc.get("game", {}).get("state", {}))
	elif not new_game_config.is_empty():
		mode = Mode.FIELD
		GameState.start_new_character(new_game_config)
	else:
		GameState.reset_session()
	if mode == Mode.TRAINING:
		arena = ARENA_SCENE.instantiate()
		world = arena
		add_child(world)
		_connect_world()
	else:
		var start_region := RegionDB.PERCY
		if not load_doc.is_empty():
			var rid := StringName(load_doc.get("game", {}).get("region", String(RegionDB.PERCY)))
			if RegionDB.has_region(rid):
				start_region = rid
		_build_region(start_region)
	player = PLAYER_SCENE.instantiate()
	var start := world.default_respawn()
	player.position = start.origin
	add_child(player)
	player.yaw = start.basis.get_euler().y
	player.reset_physics_interpolation()
	if mode == Mode.TRAINING:
		checkpoint_point = arena.supply_points[0] if not arena.supply_points.is_empty() else null
	elif field:
		checkpoint_point = field.supply_point_by_name("Supply_drop_site")
	else:
		checkpoint_point = region.arrival_point(RegionDB.PERCY)
	checkpoint = checkpoint_point.respawn_transform() if checkpoint_point else start
	hud = Hud.new()
	add_child(hud)
	hud.bind(player)
	menus = MenuLayer.new()
	add_child(menus)
	menus.title_requested.connect(_go_to_title)
	menus.resumed.connect(_on_menus_resumed)
	menus.save_menu.save_requested.connect(_on_manual_save)
	menus.save_menu.load_requested.connect(_on_load_slot)
	menus.pause_menu.tutorial_requested.connect(_on_tutorial_requested)
	player.died.connect(_on_player_died)
	player.quiz_posed.connect(_on_quiz_posed)
	player.quiz_closed.connect(_on_quiz_closed)
	_bind_region_ui()
	if region:
		night_vision = NightVision.new()
		add_child(night_vision)
		night_vision.switched.connect(_on_night_vision_switched)
		services = TownServices.new(self)
		GameEvents.enemy_killed.connect(_on_enemy_killed)
		GameState.quests.completed.connect(_on_quest_completed)
		GameState.weapon_bagged.connect(_on_weapon_bagged)
		GameState.discover_region(region.region_id())
	_capture_mouse()
	if not load_doc.is_empty():
		_apply_loaded(load_doc.get("game", {}))
		hud.notify("저장한 곳에서 이어서 시작합니다.", GameEvents.NoticeKind.INFO)
		# 세비: 불러온 직후 5초 보호. 쫓기던 중에 껐으면(표시가 있으면) 보호 없이 그대로 이어서 쫓긴다.
		# (저장 칸에서 불러온 경우만: 시험이 직접 만든 문서는 slot이 없다)
		if region is PrisonWorld and load_doc.has("slot"):
			(region as PrisonWorld).on_loaded(player, bool(load_doc.get("pursuit", false)))
		_start_main_quest()
		_maybe_start_tutorial()
	elif not new_game_config.is_empty():
		_start_intro()
	elif region:
		_start_main_quest()
	if night_vision:
		night_vision.snap(region)
	if mode == Mode.TRAINING:
		hud.notify("훈련장에 들어왔습니다. %s: 메뉴 · 조작 안내는 메뉴에서 볼 수 있습니다." % "Esc",
			GameEvents.NoticeKind.INFO)


# --- 지역(기획서 §12: 이어진 세계, 보스 포탈로 오간다) ---

## 지역 장면을 만들어 붙이고 신호를 잇는다.
func _build_region(id: StringName) -> void:
	field = null
	desert = null
	pyramid = null
	jungle = null
	city = null
	citadel = null
	parego = null
	sikcity = null
	sikdeep = null
	prison = null
	bugworld = null
	match id:
		RegionDB.SEDIA:
			desert = DesertWorld.new()
			desert.name = "Desert"
			region = desert
		RegionDB.PYRAMID:
			pyramid = PyramidWorld.new()
			pyramid.name = "Pyramid"
			region = pyramid
		RegionDB.JUNGLE:
			jungle = JungleWorld.new()
			jungle.name = "Jungle"
			region = jungle
		RegionDB.CITY:
			city = CityWorld.new()
			city.name = "City"
			region = city
		RegionDB.CITADEL:
			citadel = CitadelWorld.new()
			citadel.name = "Citadel"
			region = citadel
		RegionDB.PAREGO:
			parego = ParegoWorld.new()
			parego.name = "Parego"
			region = parego
		RegionDB.SIKCITY:
			sikcity = SikWorld.new()
			sikcity.name = "SikCity"
			region = sikcity
		RegionDB.SIK_DEEP:
			sikdeep = SikDeepWorld.new()
			sikdeep.name = "SikDeep"
			region = sikdeep
		RegionDB.PRISON:
			prison = PrisonWorld.new()
			prison.name = "Prison"
			region = prison
		RegionDB.BUG:
			bugworld = BugWorld.new()
			bugworld.name = "BugWorld"
			region = bugworld
		_:
			field = FieldWorld.new()
			field.name = "Field"
			region = field
	world = region
	GameState.enter_region(region.region_id())
	add_child(world)
	move_child(world, 0)
	_connect_world()
	region.area_entered.connect(_on_area_entered)


func _connect_world() -> void:
	world.rest_requested.connect(_on_rest_requested)
	world.rack_requested.connect(_open_weapon_rack)
	world.terminal_requested.connect(_open_test_terminal)
	world.facility_requested.connect(_on_facility_requested)


## HUD와 공명 장치 창이 지금 지역을 보게 한다.
func _bind_region_ui() -> void:
	if hud and region:
		hud.bind_region(region)
	if menus:
		menus.status_window.setup(player, region)


func _on_area_entered(area_id: StringName, area_name: String) -> void:
	var first := GameState.discover_area(area_id, area_name)
	GameState.quests.notify(&"area", area_id)
	if first:
		request_autosave()


## 포탈을 탄다: 이 플레이어가 탈 수 있는지 포탈에게 한 번 더 묻고(보이는 것과 같은 규칙) 지역을 옮긴다.
func use_portal(p: Player, portal: RegionPortal) -> bool:
	if portal == null or not portal.is_open_for(p) or not p.alive:
		return false
	change_region.call_deferred(portal.destination)
	return true


## 다른 지역으로 옮긴다. 시각·진행·장비는 이어지고, 도착한 곳의 거점이 부활 지점이 된다.
## 지역에 떨어져 있던 물건(바닥의 무기·투사체·효과)은 정리된다(저장해서 불러올 때와 같다).
func change_region(to: StringName) -> void:
	if region == null or not RegionDB.has_region(to) or to == region.region_id():
		return
	var from := region.region_id()
	var hour := region.day_night.hour if region.day_night else 9.0
	player.cancel_quiz()
	# 8지역 보스 「오류」가 훔쳐 간 버튼은 그 보스전에만 있다: 다른 지역으로 가면 모두 돌려준다(따라가지 않는다).
	player.stolen_buttons.clear()
	_respawn_timer = -1.0
	_engaged_at_death.clear()
	_autosave_pending = -1.0
	region.on_leave()
	var old := world
	_clear_transients()
	remove_child(old)
	old.queue_free()
	_build_region(to)
	_bind_region_ui()
	region.day_night.advance_to(hour)
	if night_vision:
		night_vision.snap(region)
	var t := region.arrival_transform(from)
	player.global_position = t.origin
	player.velocity = Vector3.ZERO
	player.yaw = t.basis.get_euler().y
	player.pitch = 0.0
	player.reset_physics_interpolation()
	var sp := region.arrival_point(from)
	if sp:
		checkpoint_point = sp
		checkpoint = sp.respawn_transform()
	else:
		checkpoint_point = null
		checkpoint = t
	region.track_player(player)
	region.fill_surroundings()
	Sfx.play_ui(&"discover")
	if not GameState.discover_region(to):
		hud.notify("%s에 도착했습니다." % RegionDB.region_name(to), GameEvents.NoticeKind.INFO)
	region_changed.emit(to)
	request_autosave()


## 지역에 남은 일시적인 것(떨어진 무기·재료, 투사체, 효과)을 치운다.
func _clear_transients() -> void:
	for c in get_children():
		if c == world or c == player or c == hud or c == menus or c == intro or c == tutorial or c == night_vision:
			continue
		if c is Node3D:
			c.queue_free()


# --- 퀴즈(습힝킁승·스핑크스): 보기를 마우스·터치로도 고를 수 있게 커서를 보인다 ---

func _on_quiz_posed(_session: QuizSession) -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_quiz_closed(_session: QuizSession) -> void:
	if menus and not menus.is_open():
		_capture_mouse()


# --- 도입부 ---

func _start_intro() -> void:
	intro = IntroSequence.new()
	intro.lines = IntroSequence.lines_for(GameState.progress.character_name, GameState.progress.origin_name())
	player.input_enabled = false
	intro.finished.connect(func() -> void:
		player.input_enabled = true
		intro = null
		_start_main_quest()
		_maybe_start_tutorial())
	add_child(intro)


# --- 조작 튜토리얼(사장님 결정: 처음 시작할 때 구르기 등을 배운다) ---

## 저장된 튜토리얼 상태가 「아직」이면 시작한다(새 캐릭터, 또는 튜토리얼 도중에 저장한 캐릭터).
## 튜토리얼이 생기기 전의 옛 저장에는 나오지 않는다(GameState.from_dict가 DONE으로 읽는다).
func _maybe_start_tutorial() -> void:
	if TutorialFlow.should_run(GameState.tutorial):
		start_tutorial(GameState.tutorial_step)


## 튜토리얼을 시작한다(지역에서만). from_step 단계부터.
func start_tutorial(from_step: int = 0) -> void:
	if region == null or is_tutorial_running():
		return
	GameState.tutorial = TutorialFlow.PENDING
	GameState.tutorial_step = from_step
	tutorial = TutorialGuide.new()
	tutorial.name = "Tutorial"
	add_child(tutorial)
	tutorial.ended.connect(_on_tutorial_ended)
	tutorial.begin(self, from_step)


func is_tutorial_running() -> bool:
	return tutorial != null and is_instance_valid(tutorial) and tutorial.is_running()


func skip_tutorial() -> void:
	if is_tutorial_running():
		tutorial.skip()


func _on_tutorial_ended(_skipped: bool) -> void:
	request_autosave()


## 일시정지 메뉴의 튜토리얼 버튼: 하는 중이면 건너뛰고, 아니면 처음부터 다시 한다.
func _on_tutorial_requested() -> void:
	menus.close_all()
	if is_tutorial_running():
		skip_tutorial()
	elif player.is_in_combat():
		hud.notify("전투 중에는 튜토리얼을 다시 할 수 없어요.", GameEvents.NoticeKind.WARNING)
	else:
		if tutorial and is_instance_valid(tutorial):
			tutorial.queue_free()
		tutorial = null
		start_tutorial(0)


## 메인 의뢰 「구조 신호」를 시작한다(새 게임은 도입부가 끝난 뒤, 불러온 게임은 아직 없을 때).
## 구조 신호를 끝낸 저장이면 다음 메인 의뢰 「늪의 구렁」을 잇는다.
func _start_main_quest() -> void:
	if region == null:
		return
	var q := GameState.quests
	if q.state_of(&"main_signal") == QuestLog.State.INACTIVE:
		q.start(&"main_signal")
	elif q.is_done(&"main_signal") and q.state_of(&"mire_maw_hunt") == QuestLog.State.INACTIVE:
		q.start(&"mire_maw_hunt")


func is_intro_playing() -> bool:
	return intro != null and is_instance_valid(intro)


func _exit_tree() -> void:
	# 슬로 모션 도중 장면을 떠나도 게임 속도가 원래대로 돌아오게 한다.
	TimeFx.reset()


func _capture_mouse() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and not menus.is_open() and not is_intro_playing():
		get_viewport().set_input_as_handled()
		open_pause()
		return
	if not menus.is_open() and player.alive and not is_intro_playing():
		for pair in [[&"status_window", StatusWindow.TAB_STATUS], [&"map", StatusWindow.TAB_MAP],
				[&"journal", StatusWindow.TAB_QUESTS]]:
			if event.is_action_pressed(pair[0]):
				get_viewport().set_input_as_handled()
				# 8지역 보스 「오류」가 가방 열기를 훔쳐 갔으면 공명 장치 창(가방이 들어 있는 창)이 열리지 않는다.
				if player.stolen_buttons.is_action_blocked(pair[0]):
					player.on_stolen_press(StolenButtons.BAG)
					return
				menus.open_status(pair[1])
				return
	# 창 밖을 눌렀다가 돌아오면 클릭으로 마우스를 다시 잡는다(이 클릭은 사격으로 쓰지 않는다).
	# 퀴즈 보기를 고르는 동안은 커서를 그대로 둔다.
	if event is InputEventMouseButton and event.pressed and not menus.is_open() and not player.is_answering_quiz() \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
		get_viewport().set_input_as_handled()
		_capture_mouse()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() and menus \
			and not menus.is_open() and DisplayServer.get_name() != "headless" and not is_intro_playing():
		open_pause()


func open_pause() -> void:
	# ESC(멈춤 메뉴)를 열면 훔쳐 간 버튼이 무조건 다시 된다(사장님 결정, 돌아간 뒤의 규칙은 StolenButtons.RESUME_KEEPS_STEAL).
	if player and is_instance_valid(player):
		var back := player.stolen_buttons.on_menu_opened()
		if not back.is_empty():
			Sfx.play_ui(&"bug_return", -4.0)
			GameEvents.notify("ESC — 훔쳐 간 버튼이 다시 된다%s" % ("(게임으로 돌아가면 남은 시간만큼 다시 막힌다)"
				if player.stolen_buttons.resume_keeps else ""), GameEvents.NoticeKind.INFO)
	var reason := save_block_reason()
	menus.pause_menu.set_save_state(region != null, reason == "", reason)
	menus.pause_menu.set_tutorial_state(region != null and not is_intro_playing(), is_tutorial_running())
	menus.open_pause()


## 메뉴가 모두 닫혀 게임으로 돌아왔다: 훔쳐 간 버튼이 바로 이 순간부터 다시 막힌다(사장님 결정 — 다음 물리 프레임까지 틈이 없게).
func _on_menus_resumed() -> void:
	if player and is_instance_valid(player):
		player.stolen_buttons.on_menu_closed()


## 저격 조준경 야간투시의 세기: 어두울 때(NightVisionRule.scope_wanted) 조준경을 들여다보는 정도.
func scope_night_vision_amount() -> float:
	if player == null or not is_instance_valid(player) or not player.alive or region == null or region.day_night == null:
		return 0.0
	if not NightVisionRule.scope_wanted(region.region_id(), region.day_night.hour):
		return 0.0
	return smoothstep(0.55, 1.0, player.weapons.scope_amount())


func _process(delta: float) -> void:
	world.track_player(player)
	if night_vision and region:
		night_vision.scope_amount = scope_night_vision_amount()
		night_vision.update(region, delta)
	if not get_tree().paused:
		GameState.play_time += delta
	if _autosave_pending >= 0.0:
		_autosave_pending -= delta
		if _autosave_pending < 0.0:
			if save_block_reason() == "":
				save_to(SaveSystem.AUTO)
			else:
				_autosave_pending = 3.0
	if _respawn_timer >= 0.0:
		_respawn_timer -= delta
		if _respawn_timer < 0.0:
			_respawn()


# --- 야간투시(사장님 결정: 밤의 정글·도시) ---

func _on_night_vision_switched(on: bool) -> void:
	if on:
		hud.notify("공명 장치: 어둠이 짙어 야간투시를 켭니다.", GameEvents.NoticeKind.INFO)
	else:
		hud.notify("공명 장치: 야간투시를 끕니다.", GameEvents.NoticeKind.INFO)


# --- 식시티 유령 연출(사장님 결정: 고추장 무기가 가방에 들어오면 바닥이 꺼진다) ---

## 무기가 가방에 들어왔다(GameState.weapon_bagged). 고추장 무기면: 초~고추장을 아직 쓰러뜨리지 않았으면 바닥이 꺼지는 연출,
## 이미 쓰러뜨렸으면 유령이 곧바로 가져간다(고추장 무기는 끝내 가질 수 없다).
func _on_weapon_bagged(item: WeaponItem) -> void:
	if not GochuGhostFall.is_lure(item) or region == null:
		return
	if GochuGhostFall.should_fall(item) and not is_story_playing() and player.alive:
		ghost_fall = GochuGhostFall.new()
		add_child(ghost_fall)
		ghost_fall.start(self, item)
		ghost_fall.finished.connect(func() -> void:
			ghost_fall = null
			request_autosave())
	elif not is_story_playing():
		GochuGhostFall.take_lure()
		GameEvents.notify("어디선가 유령이 나타나 「%s」을(를) 낚아채 사라졌다" % SikDrops.lure_name(), GameEvents.NoticeKind.WARNING)


func is_story_playing() -> bool:
	return ghost_fall != null and is_instance_valid(ghost_fall)


# --- 사망·부활(기획서 §19.1) ---

func _on_player_died() -> void:
	# 적은 플레이어가 쓰러지면 곧 대상을 잃으므로, 교전 무리는 사망 순간에 기억해 둔다.
	_engaged_at_death = world.engaged_encounters()
	_respawn_timer = RESPAWN_DELAY


func _respawn() -> void:
	var reset := 0
	if not _engaged_at_death.is_empty():
		reset = world.reset_engaged_encounters(_engaged_at_death)
	_engaged_at_death.clear()
	var had_tests := world.active_test_count() > 0
	world.clear_test_spawns()
	player.respawn_at(checkpoint)
	var parts: Array[String] = ["거점에서 다시 시작합니다."]
	if reset > 0:
		parts.append("교전하던 야외 무리가 처음 상태로 돌아갔습니다.")
	if had_tests:
		parts.append("시험 단말기로 부른 적을 정리했습니다.")
	hud.notify(" ".join(parts), GameEvents.NoticeKind.INFO)


# --- 시설 ---

## 거점과 상호작용: 필드에서는 휴식 메뉴(기다리기·공명 이동)를 열고, 훈련장에서는 바로 쉰다.
func _on_rest_requested(p: Player, point: SupplyPoint) -> void:
	if region:
		open_rest_menu(p, point)
	else:
		rest_at(p, point)


func _point_title(point: SupplyPoint) -> String:
	if point.name == "Supply_inn":
		return "여관 「첫 등불」"
	return point.label_text if point.label_text != "" else "보급 거점"


## 휴식 메뉴(기획서 §13.4: 안전 거점에서 기다리기). 여관 주인과 이야기할 때도 연다.
func open_rest_menu(p: Player, point: SupplyPoint) -> void:
	var reason := point.get_block_reason(p)
	if reason != "":
		hud.notify(reason, GameEvents.NoticeKind.WARNING)
		return
	var entries: Array = [{
		"text": "휴식한다",
		"detail": "HP·스태미나 회복, 탄약·소모품 보급. 이 거점이 부활 지점이 되고 자동 저장합니다. 야외 무리가 다시 나타납니다.",
		"action": func() -> void: rest_at(p, point),
	}]
	entries.append({"header": true, "text": "쉬면서 기다리기"})
	for w in TownServices.WAIT_TIMES:
		var hour: float = w[1]
		entries.append({
			"text": "%s까지 기다린다" % w[0],
			"detail": "시간에 따라 나타나는 몬스터가 다릅니다. 밤에는 숲이 더 위험해지고, 밤에만 나오는 희귀 몬스터도 있습니다.",
			"action": func() -> void: rest_at(p, point, hour),
		})
	var targets := travel_targets(point)
	if not targets.is_empty():
		entries.append({"header": true, "text": "공명 이동"})
		for sp: SupplyPoint in targets:
			var dest := sp
			entries.append({
				"text": "%s(으)로 이동" % _point_title(dest),
				"detail": "공명 장치가 비콘끼리 신호를 이어 가 본 거점으로 이동합니다. 도착한 거점에서 휴식합니다.",
				"action": func() -> void: travel_to(p, dest),
			})
	var clock := region.day_night.clock_text() if region else ""
	menus.open_choice(_point_title(point), "안전한 거점입니다. 지금 시각 %s." % clock, entries)


## 공명 이동으로 갈 수 있는 거점: 같은 지역에서 지도에 드러난(가 본) 다른 보급 비콘.
## 넓은 지역을 오가는 시간을 줄이려고 처음부터 쓸 수 있다. 비콘이 없는 퍼시 여관은 통신탑을 고친 뒤
## (메인 의뢰 「구조 신호」 완료) 통신탑이 신호를 이어 주어 출발·도착할 수 있다.
func travel_targets(from: SupplyPoint) -> Array[SupplyPoint]:
	var out: Array[SupplyPoint] = []
	if region == null or from == null:
		return out
	var tower := GameState.quests.is_done(&"main_signal")
	if not from.show_beacon and not tower:
		return out
	for sp in region.supply_points:
		if sp == from or (not sp.show_beacon and not tower):
			continue
		if GameState.is_map_revealed(Vector2(sp.global_position.x, sp.global_position.z)):
			out.append(sp)
	return out


func travel_to(p: Player, point: SupplyPoint) -> void:
	var t := point.respawn_transform()
	p.global_position = t.origin + Vector3.UP * 0.1
	p.velocity = Vector3.ZERO
	p.yaw = t.basis.get_euler().y
	p.reset_physics_interpolation()
	region.track_player(p)
	region.fill_surroundings()
	rest_at(p, point)


## 휴식: 회복·보급, 야외 무리 재배치, 부활 지점 갱신, 자동 저장. wait_hour를 주면 그 시각까지 기다린다.
func rest_at(p: Player, point: SupplyPoint, wait_hour: float = -1.0) -> void:
	p.rest()
	world.reset_all_encounters()
	checkpoint = point.respawn_transform()
	checkpoint_point = point
	var waited := ""
	if region and wait_hour >= 0.0:
		region.day_night.advance_to(wait_hour)
		waited = " %s까지 기다렸습니다." % region.day_night.clock_text()
	if region:
		save_to(SaveSystem.AUTO)
	Sfx.play_ui(&"respawn")
	hud.notify("휴식했습니다.%s HP·스태미나 회복, 탄약·소모품 보급. 이 거점에서 다시 시작하며, 야외 무리가 다시 나타났습니다." % waited,
		GameEvents.NoticeKind.INFO)


func _on_facility_requested(p: Player, node: Interactable) -> void:
	if node is RegionPortal:
		use_portal(p, node as RegionPortal)
	elif node is TownNpc and services:
		services.talk(node)


func _on_enemy_killed(enemy: Node) -> void:
	if enemy is Enemy and (enemy as Enemy).data:
		GameState.quests.notify(&"kill", (enemy as Enemy).data.id)


func _on_quest_completed(quest_id: StringName) -> void:
	if quest_id == &"main_signal" and field:
		field.town.fix_tower()
		GameEvents.announce("통신탑 복구", "퍼시 여관도 공명 이동 거점이 됩니다 · 비콘에서 여관으로, 여관에서 비콘으로",
			GameEvents.AnnounceKind.SYSTEM)
		GameState.quests.start(&"mire_maw_hunt")
	request_autosave()


func _open_weapon_rack(_p: Player) -> void:
	var entries: Array = [{"header": true, "text": "주무기"}]
	for w in GameDB.weapons_for_slot(WeaponData.Slot.PRIMARY):
		var equipped := GameState.primary_weapon == w.id
		var id := w.id
		entries.append({
			"text": "%s  ·  %s%s" % [w.display_name, w.class_label(), "  (장착 중)" if equipped else ""],
			"detail": "%s\n제조: %s · 등급: %s" % [w.description, w.manufacturer, ItemRarity.tier_name(w.rarity)],
			"enabled": not equipped,
			"action": func() -> void:
				GameState.set_primary_weapon(id)
				player.weapons.select_slot(WeaponManager.Slot.PRIMARY)
				hud.notify("주무기: %s" % GameDB.weapon(id).display_name, GameEvents.NoticeKind.INFO),
		})
	entries.append({"header": true, "text": "근접 무기"})
	for m in GameDB.all_melee():
		var equipped := GameState.melee_weapon == m.id
		var id := m.id
		entries.append({
			"text": "%s%s" % [m.display_name, "  (장착 중)" if equipped else ""],
			"detail": "%s\n제조: %s · 등급: %s" % [m.description, m.manufacturer, ItemRarity.tier_name(m.rarity)],
			"enabled": not equipped,
			"action": func() -> void:
				GameState.set_melee_weapon(id)
				hud.notify("근접 무기: %s" % GameDB.melee(id).display_name, GameEvents.NoticeKind.INFO),
		})
	menus.open_choice("무기 거치대", "주무기와 근접 무기를 바꿉니다. 보조 총기(%s)는 고정입니다. 총기별 탄창 상태는 유지됩니다." %
		player.weapons.secondary.display_name, entries)


func _open_test_terminal(_p: Player) -> void:
	var entries: Array = [{"header": true, "text": "중앙 광장에 적 부르기"}]
	for kind in CombatArena.TEST_WAVES:
		var k: StringName = kind
		entries.append({
			"text": CombatArena.TEST_WAVES[k],
			"detail": "중앙 광장(기지 북쪽)에 부릅니다. 생성 직후 잠시 동안은 공격하지 않습니다.",
			"action": func() -> void:
				var n := arena.spawn_test_wave(k)
				hud.notify("중앙 광장에 %d마리를 불렀습니다." % n, GameEvents.NoticeKind.INFO),
		})
	var active := arena.active_test_count()
	entries.append({"header": true, "text": "정리"})
	entries.append({
		"text": "부른 적 모두 정리 (%d마리)" % active,
		"detail": "시험 단말기로 부른 적만 없앱니다." if active > 0 else "지금 부른 적이 없습니다.",
		"enabled": active > 0,
		"action": func() -> void:
			arena.clear_test_spawns()
			hud.notify("부른 적을 정리했습니다.", GameEvents.NoticeKind.INFO),
	})
	entries.append({
		"text": "야외 무리 다시 배치",
		"detail": "풀숲·들판·능선의 무리를 처음 상태로 다시 배치합니다(휴식과 같은 효과, 회복 없음).",
		"action": func() -> void:
			arena.reset_all_encounters()
			hud.notify("야외 무리를 다시 배치했습니다.", GameEvents.NoticeKind.INFO),
	})
	var all_done := true
	for data in GameDB.analyzable_enemies():
		if not GameState.is_skill_unlocked(data.analysis_skill):
			all_done = false
	entries.append({"header": true, "text": "시험 전용"})
	entries.append({
		"text": "모든 몬스터 분석 완료",
		"detail": "모든 스킬이 해금되어 있습니다." if all_done else \
			"시험장 전용 기능입니다. 분석 대상 몬스터의 분석도를 100%로 만들고 스킬을 해금·장착합니다. 정식 게임에는 없습니다.",
		"enabled": not all_done,
		"action": func() -> void: GameState.complete_all_analysis(),
	})
	entries.append({
		"text": "장착 스킬·치유 스킬 진화 한 단계 올리기",
		"detail": "시험장 전용 기능입니다(GameState.debug_set_skill_stage). 슬롯 4~7의 스킬과 치유 스킬(키 8)의 진화 단계를 하나씩 올립니다(최대 3).",
		"keep_open": true,
		"action": func() -> void:
			var ids: Array[StringName] = [GameState.HEAL_SKILL]
			for sid in GameState.skill_slots:
				if sid != &"" and not ids.has(sid):
					ids.append(sid)
			for sid in ids:
				GameState.debug_set_skill_stage(sid, GameState.skill_stage(sid) + 1),
	})
	for t: int in [StatusEffects.Type.POISON, StatusEffects.Type.BLEED, StatusEffects.Type.BURN]:
		var type := t
		entries.append({
			"text": "%s 걸기" % StatusEffects.type_name(type),
			"detail": "시험장 전용 기능입니다(Player.debug_apply_status). 또 누르면 겹칩니다(최대 3겹). 시간이 지나면 저절로 풀립니다.",
			"keep_open": true,
			"action": func() -> void: player.debug_apply_status(type),
		})
	menus.open_choice("시험 단말기", "전투 시험장 전용 기능입니다.", entries)


func _go_to_title() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(TITLE_SCENE_PATH)


# --- 저장·불러오기(기획서 §20) ---

## 저장할 수 없으면 이유, 가능하면 빈 문자열
func save_block_reason() -> String:
	if region == null:
		return "훈련장에서는 저장하지 않습니다."
	if not player.alive:
		return "쓰러진 동안에는 저장할 수 없습니다."
	if player.is_in_combat():
		return "전투 중에는 저장할 수 없습니다."
	if is_intro_playing():
		return "도입부가 끝난 뒤 저장할 수 있습니다."
	if is_story_playing():
		return "연출이 끝난 뒤 저장할 수 있습니다."
	return ""


## 잠시 뒤 자동 저장한다(전투 중이면 끝날 때까지 미룬다).
func request_autosave() -> void:
	if region != null:
		_autosave_pending = 1.5


func save_summary() -> Dictionary:
	var area := ""
	if region:
		area = region.area_name(region.current_area())
		if area == "":
			area = region.region_name()
		elif region.region_id() != RegionDB.PERCY:
			area = "%s · %s" % [region.region_name(), area]
	return {
		"name": GameState.progress.character_name, "level": GameState.progress.level, "area": area,
		"clock": region.day_night.clock_text() if region else "", "play_time": int(GameState.play_time),
	}


func collect_save() -> Dictionary:
	var p := player
	var ammo := {}
	for t in p.ammo.counts:
		ammo[String(t)] = int(p.ammo.counts[t])
	var mags := {}
	for d: WeaponData in [p.weapons.primary, p.weapons.secondary]:
		if d:
			mags[String(d.id)] = p.weapons.gun_state_for(d.id).mag
	return {
		"mode": "field",
		"region": String(region.region_id()) if region else String(RegionDB.PERCY),
		"layout": RegionDB.LAYOUT_VERSION,
		"state": GameState.to_dict(),
		"player": {
			"pos": [p.global_position.x, p.global_position.y, p.global_position.z],
			"yaw": p.yaw, "hp": p.stats.hp, "stamina": p.stats.stamina,
			"ammo": ammo, "mags": mags,
		},
		"checkpoint": String(checkpoint_point.name) if checkpoint_point else "",
		"time": region.day_night.hour if region else 12.0,
	}


func save_to(slot: String) -> bool:
	_autosave_pending = -1.0
	if save_block_reason() != "":
		return false
	hud.show_saving()
	var err := SaveSystem.write(slot, collect_save(), save_summary())
	hud.show_saved(err == OK)
	return err == OK


func _apply_loaded(game_data: Dictionary) -> void:
	var pd: Dictionary = game_data.get("player", {})
	var pos: Array = pd.get("pos", [])
	var legacy := int(game_data.get("layout", 1)) < RegionDB.LAYOUT_VERSION
	if pos.size() == 3 and legacy:
		# 지도가 넓어지기 전의 저장: 그때 있던 곳(넓어진 배율로 옮긴 자리)에서 가장 가까운 거점에서 시작한다.
		var k := RegionDB.legacy_scale(region.region_id())
		var near := region.nearest_supply_point(Vector2(float(pos[0]), float(pos[2])) * k)
		var t := near.respawn_transform() if near else region.default_respawn()
		player.global_position = t.origin + Vector3.UP * 0.1
		player.yaw = t.basis.get_euler().y
		hud.notify("지역이 넓어져 예전에 있던 곳에서 가장 가까운 거점에서 시작합니다.", GameEvents.NoticeKind.INFO)
	elif pos.size() == 3:
		player.global_position = Vector3(float(pos[0]), float(pos[1]) + 0.1, float(pos[2]))
		player.yaw = float(pd.get("yaw", player.yaw))
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player.stats.hp = clampf(float(pd.get("hp", player.stats.max_hp)), 1.0, player.stats.max_hp)
	player.stats.stamina = clampf(float(pd.get("stamina", player.stats.max_stamina)), 0.0, player.stats.max_stamina)
	_refund_legacy_consumables(pd.get("consumables", {}))
	var ammo: Dictionary = pd.get("ammo", {})
	for t in ammo:
		var st := StringName(t)
		if AmmoInventory.TYPES.has(st):
			player.ammo.counts[st] = clampi(int(ammo[t]), 0, player.ammo.get_max(st))
	var mags: Dictionary = pd.get("mags", {})
	for id in mags:
		var gs := player.weapons.gun_state_for(StringName(id))
		if gs:
			gs.mag = clampi(int(mags[id]), 0, gs.capacity)
	var sp := region.supply_point_by_name(String(game_data.get("checkpoint", "")))
	if sp:
		checkpoint_point = sp
		checkpoint = sp.respawn_transform()
	region.day_night.advance_to(float(game_data.get("time", 9.0)))
	player.stats.changed.emit()
	player.weapons.ammo_changed.emit()


## 「봉합」·「정화」를 없애기 전의 저장(사장님 결정: 치유 스킬로 대신, 상태이상은 시간이 지나면 풀린다):
## 남아 있던 개수만큼 예전 시장가치(봉합 은화 175, 정화 은화 250)를 은화로 돌려준다. 돌려준 은화(없으면 0).
const LEGACY_CONSUMABLE_VALUE := {"field_suture": 175, "purge_ampoule": 250}


func _refund_legacy_consumables(cons: Variant) -> int:
	if not (cons is Dictionary):
		return 0
	var total := 0
	for id in cons:
		total += maxi(int(cons[id]), 0) * int(LEGACY_CONSUMABLE_VALUE.get(String(id), 0))
	if total > 0:
		GameState.receive_money(total)
		hud.notify("응급 봉합제·정화 앰플이 없어져 남은 것을 %s(으)로 바꿨습니다. 회복은 치유 스킬(키 8)로 합니다." % Money.text(total),
			GameEvents.NoticeKind.INFO)
	return total


func _on_manual_save(slot: String) -> void:
	if save_to(slot):
		menus.save_menu.show_message("%s에 저장했습니다." % SaveSystem.slot_label(slot))
	else:
		menus.save_menu.show_message(save_block_reason() if save_block_reason() != "" else "저장하지 못했습니다.")


func _on_load_slot(slot: String) -> void:
	var doc := SaveSystem.read(slot)
	if doc.is_empty():
		menus.save_menu.show_message("불러올 수 없는 저장 파일입니다.")
		return
	next_load = doc
	get_tree().paused = false
	get_tree().change_scene_to_file(GAME_SCENE_PATH)
