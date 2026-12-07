extends TestCase
## 2지역 세디아와 보스 포탈: 늪턱 구렁을 쓰러뜨린 캐릭터에게만 포탈이 보이고 탈 수 있다(예전에 쓰러뜨린 저장 포함).
## 포탈을 타면 세디아로 가고(돌아오는 포탈도 있다), 어느 지역에 있었는지 저장되며, 쓰러지면 그 지역 거점에서 부활한다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_sedia"

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_sedia.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_sedia.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(doc := {}) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)


## 늪턱 구렁을 쓰러뜨린 캐릭터의 저장 문서(예전 저장처럼 만든다)
func _defeated_doc() -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "모래"
	GameState.record_boss(&"mire_maw", "seen")
	GameState.record_boss(&"mire_maw", "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "state": GameState.to_dict(),
		"player": {}, "checkpoint": "Supply_maw", "time": 10.0}}
	GameState.reset_session()
	return doc


func _stand_before(p: Player, portal: RegionPortal) -> void:
	var t := portal.exit_transform()
	p.global_position = t.origin + Vector3.UP * 0.1
	# 포탈 쪽을 바라본다.
	p.yaw = atan2(-(portal.global_position.x - t.origin.x), -(portal.global_position.z - t.origin.z))
	p.pitch = 0.0
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func _travel_by_portal(portal: RegionPortal) -> void:
	_stand_before(game.player, portal)
	await wait_physics_frames(6)
	assert_eq(game.player.interaction_target, portal, "포탈 앞에서 E 안내가 뜬다")
	game.player.try_interact()
	await wait_physics_frames(6)


func test_portal_absent_and_unusable_for_character_without_kill() -> void:
	await _start()
	var arena := game.field.mire_arena
	assert_false(GameState.boss_defeated(&"mire_maw"))
	assert_null(arena.portal, "쓰러뜨린 적이 없으면 포탈이 생기지 않는다")
	# 포탈이 그 자리에 놓여 있어도(멀티플레이에서 다른 사람이 깬 경우처럼) 이 캐릭터에게는 없는 것과 같다.
	var portal := arena.place_portal()
	await wait_frames(3)
	assert_false(portal.is_open_for(game.player), "볼 수도 탈 수도 없다")
	assert_false(portal.is_shown(), "보이지 않는다")
	assert_false(portal.get_node_or_null(^"PortalVisual") != null and portal._visual.visible, "모양이 숨는다")
	assert_eq(portal.collision_layer, 0, "상호작용 판정이 없다")
	_stand_before(game.player, portal)
	game.player.global_position = portal.global_position + Vector3.UP * 0.2
	await wait_physics_frames(6)
	assert_ne(game.player.interaction_target, portal, "안에 서 있어도 안내가 뜨지 않는다")
	game.player.try_interact()
	portal.interact(game.player)
	assert_false(game.use_portal(game.player, portal), "억지로 타도 안 된다")
	await wait_physics_frames(4)
	assert_not_null(game.field, "퍼시 외곽권에 그대로 있다")
	assert_null(game.desert)


func test_portal_opens_when_boss_dies() -> void:
	await _start()
	var arena := game.field.mire_arena
	arena._on_boss_died(null)
	await wait_frames(3)
	assert_not_null(arena.portal, "쓰러뜨리면 구렁에 포탈이 생긴다")
	assert_true(arena.portal.is_shown(), "깬 캐릭터에게는 보인다")
	assert_eq(arena.portal.destination, RegionDB.SEDIA)
	var d := Vector2(arena.portal.global_position.x, arena.portal.global_position.z).distance_to(FieldLayout.MAW_CENTER)
	assert_lt(d, MireArena.FIGHT_RADIUS, "포탈은 구렁 안에 있다")


func test_defeated_save_sees_portal_and_travels_to_sedia_and_back() -> void:
	await _start(_defeated_doc())
	var portal := game.field.mire_arena.portal
	assert_not_null(portal, "예전에 깬 저장에도 포탈이 있다")
	await wait_frames(2)
	assert_true(portal.is_shown(), "보인다")
	var changed: Array[StringName] = []
	game.region_changed.connect(func(id: StringName) -> void: changed.append(id))
	await _travel_by_portal(portal)
	assert_eq(changed, [RegionDB.SEDIA] as Array[StringName], "세디아로 옮겼다")
	assert_not_null(game.desert, "사막 지역")
	assert_null(game.field)
	assert_eq(game.region.region_id(), RegionDB.SEDIA)
	assert_eq(GameState.current_region, RegionDB.SEDIA)
	assert_true(GameState.regions_visited.has(RegionDB.SEDIA), "새 지역 발견 기록")
	var gate := game.desert.gate_supply
	assert_eq(game.checkpoint_point, gate, "도착 거점이 부활 지점")
	assert_lt(game.player.global_position.distance_to(game.desert.return_portal.global_position), 6.0, "돌아가는 포탈 앞에 선다")
	await wait_physics_frames(40)
	assert_eq(game.desert.current_area(), &"sedia_gate", "관문에 도착")
	assert_true(GameState.discovered_areas.has(&"sedia_gate"), "지역 발견")
	assert_true(game.player.is_on_floor() or game.player.global_position.y > game.desert.terrain.height_at(
		game.player.global_position.x, game.player.global_position.z) - 0.5, "땅 위에 서 있다")
	# 돌아가기
	await _travel_by_portal(game.desert.return_portal)
	assert_not_null(game.field, "퍼시 외곽권으로 돌아왔다")
	assert_eq(GameState.current_region, RegionDB.PERCY)
	assert_lt(game.player.global_position.distance_to(game.field.mire_arena.portal.global_position), 6.0, "구렁의 포탈 앞")
	assert_eq(String(game.checkpoint_point.name), "Supply_maw", "구렁 앞 거점이 부활 지점")


func test_save_load_and_respawn_in_sedia() -> void:
	await _start(_defeated_doc())
	game.change_region(RegionDB.SEDIA)
	await wait_physics_frames(10)
	var d := game.desert
	assert_not_null(d)
	d.day_night.advance_to(20.5)
	var spot := d.terrain.point_at(DesertLayout.GATE + Vector2(6, -4))
	game.player.global_position = spot + Vector3.UP * 0.2
	game.player.reset_physics_interpolation()
	await wait_physics_frames(20)
	GameState.reveal_map(Vector2(spot.x, spot.z), 40.0)
	assert_true(game.save_to("1"), "세디아에서 저장")
	var doc := SaveSystem.read("1")
	assert_eq(String(doc.game.region), String(RegionDB.SEDIA), "어느 지역인지 저장된다")
	var saved_pos := game.player.global_position
	var percy_map := GameState.map_of(RegionDB.PERCY).count(1)
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc)
	await wait_physics_frames(10)
	assert_not_null(game.desert, "불러오면 세디아에서 시작한다")
	assert_null(game.field)
	assert_near(game.player.global_position.distance_to(saved_pos), 0.0, 0.6, "저장한 곳")
	assert_near(game.desert.day_night.hour, 20.5, 0.2, "시각")
	assert_eq(String(game.checkpoint_point.name), "Supply_sedia_gate")
	assert_true(GameState.is_map_revealed(Vector2(spot.x, spot.z)), "세디아 지도가 남는다")
	assert_eq(GameState.map_of(RegionDB.PERCY).count(1), percy_map, "지역마다 지도가 따로다")
	# 쓰러지면 세디아 거점에서 부활
	game.player.global_position = game.desert.terrain.point_at(DesertLayout.DUNE_SEA) + Vector3.UP * 0.2
	game.player.reset_physics_interpolation()
	await wait_physics_frames(4)
	game.player.stats.take_damage(99999.0)
	await wait_seconds(Game.RESPAWN_DELAY + 0.5)
	assert_true(game.player.alive, "부활했다")
	var want := game.desert.gate_supply.respawn_transform().origin
	assert_lt(game.player.global_position.distance_to(want), 1.5, "세디아 관문 거점에서 다시 시작")
	assert_not_null(game.desert, "지역은 그대로")


func test_sedia_has_outpost_arena_and_cactus_monsters() -> void:
	await _start(_defeated_doc())
	game.change_region(RegionDB.SEDIA)
	await wait_physics_frames(10)
	var d := game.desert
	assert_not_null(d.supply_point_by_name("Supply_sedia_gate"), "도착 거점")
	assert_not_null(d.supply_point_by_name("Supply_sphinx"), "대피라미드 앞 거점")
	assert_not_null(d.pyramid, "스핑크스의 뜰에 대피라미드가 선다(스핑크스는 그 안에 있다)")
	var sp := d.supply_point_by_name("Supply_sphinx")
	assert_gt(Vector2(sp.global_position.x, sp.global_position.z).distance_to(DesertLayout.SPHINX_CENTER), d.pyramid.half_base + 4.0,
		"거점은 피라미드 밖")
	assert_true(d.boss_bar_state().is_empty(), "사막 바깥에는 보스 싸움이 없다")
	assert_eq(d.area_at(DesertLayout.SPHINX_CENTER), &"sphinx_court")
	assert_eq(d.areas().size(), DesertLayout.AREAS.size())
	assert_not_null(d.map_texture(), "지도 그림")
	var cacti := 0
	for g in d.encounters_node.groups:
		for e in g.members:
			if e is CactusMimic:
				cacti += 1
				assert_true((e as CactusMimic).disguised, "선인장은 처음에 선인장인 척한다")
	assert_gt(cacti, 20, "사막의 선인장은 모두 몬스터")
	# 휴식 메뉴·공명 장치 지도가 세디아에서도 열린다.
	game.open_rest_menu(game.player, d.gate_supply)
	await wait_frames(2)
	assert_true(game.menus.is_open())
	game.menus.close_all()
	game.menus.open_status(StatusWindow.TAB_MAP)
	await wait_frames(3)
	assert_eq(game.menus.status_window._map_view.field, d, "지도가 세디아를 보인다")
	game.menus.close_all()
	await wait_frames(2)
	assert_true(game.hud._area_label.text.begins_with("세디아"), "지역 이름: %s" % game.hud._area_label.text)


func test_sphinx_fight_shows_boss_bar_and_quiz_panel() -> void:
	await _start(_defeated_doc())
	game.change_region(RegionDB.SEDIA)
	await wait_physics_frames(6)
	game.change_region(RegionDB.PYRAMID)
	await wait_physics_frames(10)
	var arena := game.pyramid.arena
	var p := game.player
	assert_true(arena.is_boss_alive(), "스핑크스가 방 안에 잠들어 있다")
	assert_true(arena.boss.dormant)
	var c := arena.rect.get_center()
	p.global_position = Vector3(c.x, 0.2, arena.rect.end.y - 6.0)
	p.reset_physics_interpolation()
	for i in 300:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if arena.boss.guarded:
			break
	assert_true(arena.fighting, "방에 들어서면 깨어난다")
	await wait_frames(2)
	assert_true(game.hud._boss_bar.visible, "보스 체력바")
	# 소환수를 다 쓰러뜨리면 결계가 깨지고 퀴즈타임이 온다(30초가 지났다고 친다).
	arena.boss._quiz_clock = Sphinx.QUIZ_INTERVAL
	for m in arena.boss.minions:
		m._apply_damage(m.hp + 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
	for i in 400:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if p.is_answering_quiz():
			break
	assert_true(p.is_answering_quiz(), "퀴즈타임")
	await wait_frames(2)
	assert_true(game.hud.quiz_panel.visible, "화면에 퀴즈 창")
	assert_true(String(arena.boss_bar_state().hint).begins_with("퀴즈타임"))
	var q := p.quiz
	assert_eq(game.hud.quiz_panel._buttons[0].text, "1. %d" % q.problem.choices[0], "보기는 「1. 답」")
	game.hud.quiz_panel._buttons[q.problem.answer_index].pressed.emit()
	await wait_frames(2)
	assert_eq(q.outcome, QuizSession.Outcome.CORRECT, "화면 버튼으로 답했다")
	assert_true(String(arena.boss_bar_state().hint).begins_with("이마의 보석"), "약점이 드러났다는 안내")
	# 쓰러뜨리면 첫 처치 보상(마지막 단계로 놓고 쓰러뜨린다: 앞 단계는 문턱에서 멈춘다)
	arena.boss.phase = 3
	arena.boss._apply_damage(arena.boss.hp + 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
	await wait_physics_frames(3)
	assert_true(GameState.boss_defeated(&"sphinx"), "스핑크스 처치 기록")
	assert_true(GameState.titles.has(&"riddle_solver"), "칭호")
	assert_eq(GameState.item_count(&"sphinx_core"), 1, "핵")
	var stored := false
	for it in GameState.warehouse:
		if it.custom_name == "모래왕의 발톱":
			stored = true
	assert_true(stored, "유니크 반달 단검이 창고로")
	assert_true(GameState.boss_loot_pending(&"sphinx"), "바닥에 「수수께끼의 눈」")
