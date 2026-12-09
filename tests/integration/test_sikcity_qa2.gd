extends TestCase
## 식시티 QA 2(주임): 연출 도중 메뉴를 열어도 끝까지 가는지, 아래 지역 지도 제목, 공룡이 미로를 따라 쫓아와도 벽 속에 끼거나 땅 밑으로 빠지지 않는지.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_sik_qa2"
const FIVE: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_sik_qa2.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	await _settle_bakes()
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_sik_qa2.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


## 게임을 치우기 전에 길찾기 굽기가 끝나길 기다린다(굽는 도중에 월드가 사라지면 엔진이 지난 호출 오류를 남긴다).
func _settle_bakes() -> void:
	if not is_instance_valid(game) or game.region == null:
		return
	for i in 600:
		var r: Node = game.region
		var done := true
		if r.has_method("is_baked"):
			done = bool(r.call("is_baked"))
		var enc: Variant = r.get("encounters_node")
		if done and enc != null and (enc as Object).has_method("is_baked"):
			done = bool((enc as Object).call("is_baked"))
		if done:
			break
		await wait_physics_frames(1)
	await wait_physics_frames(4)


func _start(region: StringName, checkpoint: String, flags: Array = []) -> void:
	var doc := preload("res://tests/integration/test_city.gd").doc_with(FIVE.duplicate(), region, checkpoint)
	var st: Dictionary = doc.game.state
	st["story"] = flags
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	# 고인돌 제단은 Lv 120부터 열린다(사장님 결정).
	GameState.progress.level = maxi(GameState.progress.level, GochujangArena.MIN_LEVEL)
	await wait_physics_frames(6)


func _place(p: Player, at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func _hold(frames: int, keep_at := Vector3.INF) -> void:
	for i in frames:
		await wait_physics_frames(1)
		if game.player.alive:
			game.player.stats.hp = game.player.stats.max_hp
		if keep_at != Vector3.INF and game.player.global_position.distance_to(keep_at) > 3.0:
			_place(game.player, keep_at)


func _hold_until(cond: Callable, frames: int, keep_at := Vector3.INF) -> bool:
	for i in frames:
		if cond.call():
			return true
		await _hold(1, keep_at)
	return bool(cond.call())


func _labels(root: Node) -> String:
	var out: Array[String] = []
	for l in root.find_children("*", "Label", true, false):
		out.append((l as Label).text)
	return "\n".join(out)


func test_menus_opened_during_the_fall_do_not_break_it() -> void:
	await _start(RegionDB.SIKCITY, "Supply_altar_front")
	var arena := game.sikcity.arena
	var spot := arena.center + Vector3(0, 0.3, 20.0)
	_place(game.player, spot)
	await _hold_until(func() -> bool: return arena.fighting, 120, spot)
	var chief := arena.chief
	chief.feast_started = true
	chief._apply_damage(chief.data.max_hp * 2.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)
	await wait_physics_frames(2)
	arena.lure.interact(game.player)
	assert_true(game.is_story_playing())
	await _hold_until(func() -> bool: return game.ghost_fall.t > 0.8, 120)
	# 떨어지는 중에 일시정지 메뉴와 상태창(가방)을 연다.
	game.open_pause()
	await wait_frames(10)
	var t_paused: float = game.ghost_fall.t
	await wait_frames(30)
	print("[QA2] 일시정지 열림: ", game.menus.is_open(), " 트리 정지: ", runner.get_tree().paused, " 연출 시간 ", t_paused, " → ", game.ghost_fall.t)
	game.menus.close_all()
	await wait_frames(3)
	game.menus.open_status(StatusWindow.TAB_GEAR)
	await wait_frames(20)
	print("[QA2] 상태창 열림 중 연출 시간: ", game.ghost_fall.t, " 가방에 고추장 무기: ", GameState.owns_named(SikDrops.lure_name()))
	game.menus.close_all()
	var ok := await _hold_until(func() -> bool: return game.sikdeep != null, 600)
	assert_true(ok, "메뉴를 열었다 닫아도 아래로 떨어진다")
	ok = await _hold_until(func() -> bool: return not game.is_story_playing(), 300)
	assert_true(ok, "연출이 끝난다")
	assert_true(game.player.input_enabled, "다시 움직인다")
	assert_false(game.player.story_lock)
	assert_false(GameState.owns_named(SikDrops.lure_name()), "유령이 가져갔다")
	assert_true(game.player.camera.current, "플레이어 카메라")
	assert_true(game.hud.visible, "HUD가 다시 보인다")
	assert_false(runner.get_tree().paused, "트리가 멈춰 있지 않다")


func test_deep_map_titles_use_the_deep_name() -> void:
	await _start(RegionDB.SIK_DEEP, "Supply_deep_landing", ["gochu_ghost_seen"])
	await wait_physics_frames(30)
	game.menus.open_status(StatusWindow.TAB_MAP)
	await wait_frames(4)
	var text := _labels(game.menus.status_window)
	print("[QA2] 지도 탭 글자:\n", text)
	assert_true(text.contains("식#@싯2347..?티"), "지도 제목에 아래 지역 이름")
	assert_false(text.contains("움집 마을"), "위 지역 장소가 섞이지 않는다")
	game.menus.close_all()
	var hud_text := _labels(game.hud)
	assert_true(hud_text.contains("식#@싯2347..?티"), "나침반 아래 글자: %s" % hud_text)


func test_dinos_chase_through_the_maze_without_clipping() -> void:
	await _start(RegionDB.SIK_DEEP, "Supply_deep_landing", ["gochu_ghost_seen"])
	var deep := game.sikdeep
	for i in 400:
		await wait_physics_frames(1)
		if deep.is_baked():
			break
	assert_true(deep.is_baked())
	deep.set_process(false)
	# 모든 공룡을 불러 모은다: 떨어진 자리의 플레이어를 향해 미로를 따라 쫓아온다.
	var dinos: Array[Enemy] = []
	for g in deep.groups:
		g.spawn_all()
		for e in g.members:
			dinos.append(e)
	await wait_physics_frames(4)
	var p := game.player
	for e in dinos:
		e.alert(p)
	var bad: Array[String] = []
	var closest := 1e9
	for f in 60 * 40:
		await _hold(1)
		if f % 30 == 0:
			for e in dinos:
				if not is_instance_valid(e) or not e.is_alive():
					continue
				var c := SikDeepLayout.cell_at(Vector2(e.global_position.x, e.global_position.z))
				if not SikDeepLayout.is_floor(c) or e.global_position.y < -1.0 or e.global_position.y > 6.0:
					bad.append("%s %s 칸 %s" % [e.data.display_name, str(e.global_position), str(c)])
	var near := 0
	for e in dinos:
		if is_instance_valid(e) and e.is_alive():
			var d := e.global_position.distance_to(p.global_position)
			closest = minf(closest, d)
			if d < 12.0:
				near += 1
	print("[QA2] 공룡 ", dinos.size(), "마리, 40초 뒤 12m 안 ", near, "마리, 가장 가까운 ", snappedf(closest, 0.1), "m, 벽 속/땅 밑: ", bad.size())
	assert_eq(bad.size(), 0, "벽 속·땅 밑으로 빠진 공룡: %s" % str(bad.slice(0, 5)))
	assert_gt(near, 0, "쫓아온 공룡이 있다")
	# 뒷정리: 다음 시험에 물리 충돌 정보가 남지 않게 공룡을 먼저 치운다.
	for g in deep.groups:
		g.despawn_all()
	await wait_physics_frames(10)
