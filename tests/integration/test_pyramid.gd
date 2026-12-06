extends TestCase
## 대피라미드(세디아 실내 구역)와 스핑크스(사장님 결정):
## - 사막의 피라미드 입구 문으로 드나든다. 안은 미로이고, 입구에서 스핑크스의 방까지 늘 길이 있다.
## - 지도·부활(입구 거점)·저장이 안에서도 동작한다.
## - 나침반 해골: 스핑크스를 아직 안 잡았으면 사막에서 피라미드를 가리키고, 피라미드 안에서는 보이지 않으며,
##   나가면 다시 보이고, 잡았으면 보이지 않는다.
## - 보물상자 방: 미믹과 조우하면 들어온 문이 철창으로 잠기고, 미믹을 쓰러뜨려야 열린다.
## - 스핑크스: 깨어나자마자 미라 3마리와 사막 고블린 5마리를 부르고, 소환수가 남아 있으면 피해를 받지 않는다.
##   다 쓰러뜨리면 12초 동안 공격할 수 있고, 그 뒤 다시 부른다. 퀴즈는 결계가 깨진 뒤에 낸다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_pyramid"

var game: Game
var world: TestWorld
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_pyramid.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	world = null
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_pyramid.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _defeated_doc() -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "모래"
	GameState.record_boss(&"mire_maw", "seen")
	GameState.record_boss(&"mire_maw", "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(RegionDB.SEDIA),
		"state": GameState.to_dict(), "player": {}, "checkpoint": "Supply_sedia_gate", "time": 10.0}}
	GameState.reset_session()
	return doc


func _start(doc := {}) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(6)


func _place(p: Player, at: Vector3, look_at := Vector3.INF) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	if look_at != Vector3.INF:
		var d := look_at - at
		p.yaw = atan2(-d.x, -d.z)
	p.pitch = 0.0
	p.reset_physics_interpolation()


func _boss_marker_count() -> int:
	var n := 0
	for m: Dictionary in game.hud._compass.markers:
		if m.get("kind", &"") == &"boss":
			n += 1
	return n


func _hold(p: Player, frames: int) -> void:
	for i in frames:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp


# --- 미로 ---

func test_maze_always_has_path_from_entrance_to_sphinx() -> void:
	var lay := PyramidLayout.new()
	var chamber_cell := PyramidLayout.CHAMBER.position + PyramidLayout.CHAMBER.size / 2
	var path := lay.path(PyramidLayout.EXIT_CELL, chamber_cell)
	assert_gt(path.size(), 10, "입구에서 스핑크스의 방까지 길이 있다(칸 %d개)" % path.size())
	assert_eq(lay.kind(path[0]), PyramidLayout.Kind.HALL)
	assert_eq(lay.kind(path[path.size() - 1]), PyramidLayout.Kind.CHAMBER)
	# 미로의 모든 칸(방 포함)이 입구와 이어져 있다(갇힌 칸이 없다).
	for z in PyramidLayout.ROWS:
		for x in PyramidLayout.COLS:
			var c := Vector2i(x, z)
			if lay.kind(c) != PyramidLayout.Kind.SOLID:
				assert_false(lay.path(PyramidLayout.EXIT_CELL, c).is_empty(), "칸 %s에 갈 수 있다" % c)
	# 보물상자 방은 문이 하나뿐이다(조우하면 그 문이 잠긴다).
	for ri in PyramidLayout.ROOMS.size():
		var r := PyramidLayout.ROOMS[ri]
		var doors := 0
		for z in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				for n in lay.neighbors(Vector2i(x, z)):
					if lay.room_index(n) != ri:
						doors += 1
		assert_eq(doors, 1, "보물상자 방 %d의 문은 하나" % ri)
	# 몬스터 무리는 미로 칸에 선다.
	for spec: Array in PyramidLayout.ENCOUNTERS:
		assert_eq(lay.kind(Vector2i(int(spec[0]), int(spec[1]))), PyramidLayout.Kind.MAZE, "무리 자리 %s" % str(spec))
	# 늘 같은 미로(고정 씨앗)
	var again := PyramidLayout.new()
	assert_eq(again.path(PyramidLayout.EXIT_CELL, chamber_cell), path, "같은 미로")


# --- 드나들기·나침반·저장·부활 ---

func test_enter_pyramid_and_compass_skull_hides_inside() -> void:
	await _start(_defeated_doc())
	await wait_physics_frames(10)
	var d := game.desert
	assert_not_null(d, "세디아에서 시작")
	var py := d.pyramid
	assert_not_null(py, "스핑크스의 뜰에 대피라미드가 선다")
	assert_not_null(py.door, "피라미드 입구 문")
	assert_lt(Vector2(py.center.x, py.center.z).distance_to(DesertLayout.SPHINX_CENTER), 0.5, "피라미드는 SPHINX_CENTER에")
	assert_gt(py.height, 20.0, "큰 피라미드")
	# 사막: 해골이 피라미드를 가리킨다.
	_place(game.player, d.terrain.point_at(DesertLayout.SPHINX_REST) + Vector3.UP * 0.2)
	await wait_frames(4)
	assert_eq(d.boss_marker(), py.marker_point(), "나침반 해골은 피라미드(스핑크스가 있는 곳)")
	assert_eq(_boss_marker_count(), 1, "사막에서는 해골 표식이 보인다")
	# 입구 앞에서 E: 피라미드 안으로
	var t := py.door.exit_transform()
	_place(game.player, t.origin + Vector3.UP * 0.1, py.door.global_position + Vector3.UP * 1.5)
	await wait_physics_frames(6)
	assert_eq(game.player.interaction_target, py.door, "입구 앞에서 E 안내가 뜬다")
	game.player.try_interact()
	await wait_physics_frames(8)
	assert_not_null(game.pyramid, "피라미드 안으로 들어왔다")
	assert_null(game.desert)
	assert_eq(GameState.current_region, RegionDB.PYRAMID)
	assert_eq(game.checkpoint_point, game.pyramid.gate_supply, "입구 거점이 부활 지점")
	await wait_frames(4)
	assert_eq(game.pyramid.boss_marker(), Vector2.INF)
	assert_eq(_boss_marker_count(), 0, "피라미드 안에서는 해골이 사라진다")
	assert_true(game.hud._area_label.text.begins_with("대피라미드"), "지역 이름: %s" % game.hud._area_label.text)
	# 나가면 다시 생긴다.
	var exit := game.pyramid.exit_door
	assert_true(game.use_portal(game.player, exit), "출구 문")
	await wait_physics_frames(8)
	assert_not_null(game.desert, "사막으로 나왔다")
	var front := game.desert.pyramid.arrival_transform().origin
	assert_lt(game.player.global_position.distance_to(front), 1.5, "피라미드 입구 앞에 선다")
	assert_eq(String(game.checkpoint_point.name), "Supply_sphinx", "피라미드 앞 거점이 부활 지점")
	await wait_frames(4)
	assert_eq(_boss_marker_count(), 1, "나오면 해골이 다시 보인다")
	# 스핑크스를 잡았으면 안 나온다.
	GameState.record_boss(&"sphinx", "defeated")
	await wait_frames(4)
	assert_eq(_boss_marker_count(), 0, "잡았으면 해골이 없다")


func test_map_save_and_respawn_inside_pyramid() -> void:
	await _start(_defeated_doc())
	game.change_region(RegionDB.PYRAMID)
	await wait_physics_frames(10)
	var py := game.pyramid
	assert_not_null(py)
	assert_not_null(py.map_texture(), "미로 지도 그림")
	assert_eq(py.areas().size(), PyramidLayout.AREAS.size())
	var ante := py.supply_point_by_name("Supply_sphinx_door")
	assert_not_null(ante, "스핑크스의 방 앞 거점")
	var spot := PyramidLayout.cell_center(Vector2i(5, 13))
	_place(game.player, Vector3(spot.x, 0.2, spot.y))
	await wait_physics_frames(20)
	assert_true(GameState.is_map_revealed(spot), "다닌 곳이 지도에 드러난다")
	assert_eq(py.current_area(), &"pyramid_maze")
	assert_true(GameState.discovered_areas.has(&"pyramid_maze"), "장소 발견")
	assert_true(game.save_to("1"), "피라미드 안에서 저장")
	var doc := SaveSystem.read("1")
	assert_eq(String(doc.game.region), String(RegionDB.PYRAMID), "어느 지역인지 저장된다")
	var saved := game.player.global_position
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc)
	await wait_physics_frames(6)
	assert_not_null(game.pyramid, "불러오면 피라미드 안")
	assert_lt(game.player.global_position.distance_to(saved), 0.6, "저장한 곳")
	assert_true(GameState.is_map_revealed(spot), "지도가 남는다")
	# 쓰러지면 입구 거점에서 부활
	game.player.stats.take_damage(99999.0)
	await wait_seconds(Game.RESPAWN_DELAY + 0.5)
	assert_true(game.player.alive)
	var want := game.pyramid.gate_supply.respawn_transform().origin
	assert_lt(game.player.global_position.distance_to(want), 1.5, "입구 거점에서 다시 시작")


# --- 보물상자 방과 미믹 ---

func test_mimic_room_locks_gate_until_mimic_dies() -> void:
	await _start(_defeated_doc())
	game.change_region(RegionDB.PYRAMID)
	await wait_physics_frames(10)
	var py := game.pyramid
	var room := py.rooms[0]
	assert_not_null(room)
	for i in 10:
		await wait_physics_frames(1)
		if room.mimic:
			break
	var mimic := room.mimic as ChestMimic
	assert_not_null(mimic, "보물상자(미믹)가 놓여 있다")
	assert_true(mimic.disguised, "처음에는 상자인 척한다")
	assert_false(room.is_locked)
	assert_eq(room._gate_body.collision_layer, 0, "문은 열려 있다")
	# 방 안 문 쪽에서 상자로 다가간다(조우).
	var inside := room.door_center - room.door_normal * 3.0
	_place(game.player, inside + Vector3.UP * 0.2, mimic.global_position)
	await _hold(game.player, 10)
	assert_true(mimic.disguised, "멀리서는 그대로 상자")
	var near := mimic.global_position + (inside - mimic.global_position).normalized() * 2.4
	_place(game.player, Vector3(near.x, 0.2, near.z), mimic.global_position)
	await _hold(game.player, 12)
	assert_false(mimic.disguised, "다가가면 이빨과 혀를 내민다")
	assert_true(mimic.is_engaged(), "쫓아온다")
	assert_true(room.is_locked, "들어온 문이 철창으로 잠긴다")
	assert_eq(room._gate_body.collision_layer, CombatLayers.WORLD, "철창에 막힌다")
	assert_true(mimic._tongue.is_enabled(), "혀(약점)가 드러난다")
	# 쓰러뜨리면 열린다(보상: 은화·재료).
	var silver := GameState.silver
	mimic.receive_hit(DamageInfo.create(mimic.hp * 3.0, DamageInfo.Kind.GUN, game.player), null)
	await _hold(game.player, 6)
	assert_false(mimic.is_alive())
	assert_false(room.is_locked, "미믹을 쓰러뜨리면 철창이 열린다")
	assert_eq(room._gate_body.collision_layer, 0)
	var pickups := 0
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		if (n as Node3D).global_position.distance_to(mimic.global_position) < 4.0:
			pickups += 1
	assert_gt(pickups, 1, "은화와 재료를 쏟아 낸다")
	assert_ge(GameState.silver, silver)


func test_mimic_woken_from_outside_does_not_lock() -> void:
	await _start(_defeated_doc())
	game.change_region(RegionDB.PYRAMID)
	await wait_physics_frames(10)
	var room := game.pyramid.rooms[1]
	for i in 10:
		await wait_physics_frames(1)
		if room.mimic:
			break
	var mimic := room.mimic as ChestMimic
	var outside := room.door_center + room.door_normal * 3.0
	_place(game.player, outside + Vector3.UP * 0.2, mimic.global_position)
	await _hold(game.player, 4)
	mimic.receive_hit(DamageInfo.create(5.0, DamageInfo.Kind.GUN, game.player), null)
	await _hold(game.player, 6)
	assert_false(mimic.disguised, "맞으면 깨어난다")
	assert_false(room.is_locked, "밖에 있으면 문을 잠그지 않는다")


# --- 스핑크스: 소환·결계·공격 시간 ---

func _sphinx_world() -> Array:
	world = TestWorld.create(runner, 120.0)
	var p := world.spawn_player(Vector3(0, 0, 10))
	var sx := world.spawn_species(&"sphinx", Vector3(0, 0, -8), 0.0) as Sphinx
	world.bake()
	await wait_physics_frames(3)
	# 시험 세계 전체를 싸움터로(밀쳐 내기에 밀려 나가도 방 안으로 본다)
	sx.set_arena_rect(Rect2(-50, -50, 100, 100))
	return [p, sx]


func _wait_guarded(p: Player, sx: Sphinx) -> void:
	for i in 300:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if sx.guarded:
			break


func _kill_minions(sx: Sphinx, p: Player) -> void:
	for m in sx.minions:
		if is_instance_valid(m) and m.is_alive():
			m._apply_damage(m.hp + 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)


func test_sphinx_summons_mummies_and_desert_goblins_and_is_guarded() -> void:
	var pair: Array = await _sphinx_world()
	var p: Player = pair[0]
	var sx: Sphinx = pair[1]
	sx.awaken(p)
	await _wait_guarded(p, sx)
	assert_true(sx.guarded, "깨어나자마자 결계")
	var mummies := 0
	var goblins := 0
	for m in sx.minions:
		if m.data.id == &"bandage_mummy":
			mummies += 1
		elif m.data.id == &"desert_goblin":
			goblins += 1
		assert_true(m.summoned, "소환수 표시")
		assert_true(m.is_engaged(), "곧바로 덤빈다")
	assert_eq(mummies, 3, "미라 3마리")
	assert_eq(goblins, 5, "사막 고블린 5마리")
	assert_true(sx._barrier.visible, "금빛 결계가 보인다(무적 표시)")
	assert_eq(sx.window_left(), 0.0, "결계 안에서는 공격 시간 없음")
	# 소환수가 남아 있으면 피해를 받지 않는다(총·범위 피해 모두).
	var hp := sx.hp
	assert_null(sx.receive_hit(DamageInfo.create(200.0, DamageInfo.Kind.GUN, p), null), "결계가 막는다")
	sx._apply_damage(200.0, null, Hurtbox.Zone.NORMAL)
	assert_eq(sx.hp, hp, "피해 없음")
	# 하나만 남아도 그대로
	for i in sx.minions.size() - 1:
		sx.minions[i]._apply_damage(9999.0, null, Hurtbox.Zone.NORMAL)
	await _hold(p, 3)
	assert_true(sx.guarded, "하나라도 남으면 결계가 유지된다")
	assert_null(sx.receive_hit(DamageInfo.create(200.0, DamageInfo.Kind.GUN, p), null))
	# 다 쓰러뜨리면 결계가 깨지고 공격할 수 있다.
	_kill_minions(sx, p)
	await _hold(p, 3)
	assert_false(sx.guarded, "소환수를 다 쓰러뜨리면 결계가 깨진다")
	assert_eq(sx.state, Enemy.State.STUNNED, "깨지며 휘청인다")
	assert_near(sx.window_left(), Sphinx.VULNERABLE_TIME, 0.2, "12초 동안 공격할 수 있다")
	var r := sx.receive_hit(DamageInfo.create(100.0, DamageInfo.Kind.GUN, p), null)
	assert_not_null(r, "이제 맞는다")
	assert_lt(sx.hp, hp, "피해가 들어간다")


func test_sphinx_resummons_after_window() -> void:
	var pair: Array = await _sphinx_world()
	var p: Player = pair[0]
	var sx: Sphinx = pair[1]
	sx.awaken(p)
	await _wait_guarded(p, sx)
	assert_eq(sx.waves, 1)
	_kill_minions(sx, p)
	await _hold(p, 3)
	assert_false(sx.guarded)
	# 공격 시간이 다 되면 포효하고 다시 부른다(퀴즈는 미뤄 둔다).
	sx._quiz_clock = 0.0
	for i in int((Sphinx.VULNERABLE_TIME + 6.0) * 60.0):
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if p.is_answering_quiz():
			p.answer_quiz(p.quiz.problem.answer_index)
		if sx.waves >= 2:
			break
	assert_eq(sx.waves, 2, "다시 소환한다")
	assert_true(sx.guarded, "다시 결계")
	assert_eq(sx.minions_alive(), Sphinx.SUMMON_MUMMIES + Sphinx.SUMMON_GOBLINS)


func test_sphinx_quiz_waits_for_open_guard_and_extends_window() -> void:
	var pair: Array = await _sphinx_world()
	var p: Player = pair[0]
	var sx: Sphinx = pair[1]
	sx.awaken(p)
	await _wait_guarded(p, sx)
	sx._quiz_clock = Sphinx.QUIZ_INTERVAL + 1.0
	await _hold(p, 120)
	assert_false(p.is_answering_quiz(), "결계 안에서는 퀴즈를 내지 않는다(소환수에 둘러싸여 답하지 않게)")
	_kill_minions(sx, p)
	for i in 400:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if p.is_answering_quiz():
			break
	assert_true(p.is_answering_quiz(), "결계가 깨지면 퀴즈타임")
	var before := sx.window_left()
	p.answer_quiz(p.quiz.problem.answer_index)
	await _hold(p, 2)
	assert_gt(sx.window_left(), before + Sphinx.QUIZ_WINDOW_BONUS - 0.5, "맞히면 공격할 수 있는 시간이 늘어난다")
	assert_eq(sx.state, Enemy.State.STUNNED, "크게 흔들린다")
	assert_true(sx.gem_exposed(), "이마의 보석이 드러난다")


func test_summoned_minions_drop_no_loot_and_vanish_on_reset() -> void:
	var pair: Array = await _sphinx_world()
	var p: Player = pair[0]
	var sx: Sphinx = pair[1]
	sx.awaken(p)
	await _wait_guarded(p, sx)
	var m: Enemy = sx.minions[0]
	assert_lt(m.hp, m.data.max_hp, "약하게 부른다(HP)")
	assert_lt(m.damage_mult, 1.0, "약하게 부른다(피해)")
	var before := runner.get_tree().get_nodes_in_group(&"pickups").size()
	m._apply_damage(m.hp + 1.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
	await wait_frames(2)
	assert_le(runner.get_tree().get_nodes_in_group(&"pickups").size() - before, 1, "소환수는 재료·은화를 떨어뜨리지 않는다")
	sx.reset_fight()
	await wait_frames(2)
	assert_eq(sx.minions_alive(), 0, "싸움이 처음으로 돌아가면 소환수도 사라진다")
	assert_false(sx.guarded)
	assert_true(sx.dormant)


## 스핑크스의 방(실제 피라미드): 방에 들어서면 깨어나 소환하고, 보스 체력바가 결계를 알린다.
func test_chamber_fight_flow_in_pyramid() -> void:
	await _start(_defeated_doc())
	game.change_region(RegionDB.PYRAMID)
	await wait_physics_frames(10)
	var arena := game.pyramid.arena
	assert_true(arena.is_boss_alive())
	assert_true(arena.boss.dormant)
	var c := arena.rect.get_center()
	_place(game.player, Vector3(c.x, 0.2, arena.rect.end.y - 6.0), arena.boss.global_position)
	for i in 300:
		await wait_physics_frames(1)
		game.player.stats.hp = game.player.stats.max_hp
		if arena.boss.guarded:
			break
	assert_true(arena.fighting, "방에 들어서면 깨어난다")
	assert_true(arena.boss.guarded, "소환하고 결계")
	await wait_frames(2)
	assert_true(game.hud._boss_bar.visible, "보스 체력바")
	assert_true(String(arena.boss_bar_state().hint).begins_with("금빛 결계"), "결계 안내: %s" % arena.boss_bar_state().hint)
	# 소환수는 방 안에 나온다.
	for m in arena.boss.minions:
		assert_true(arena.contains(m.global_position, -1.0), "소환수는 방 안에 나온다")
	# 방을 떠나면 처음으로(소환수도 사라진다).
	var out := PyramidLayout.cell_center(Vector2i(5, 9))
	_place(game.player, Vector3(out.x, 0.2, out.y))
	await wait_seconds(SphinxArena.LEAVE_TIME + 1.0)
	assert_false(arena.fighting, "떠나면 처음으로")
	assert_true(arena.boss.dormant)
	assert_eq(arena.boss.minions_alive(), 0)
