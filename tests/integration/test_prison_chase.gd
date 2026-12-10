extends TestCase
## 세비(감옥)의 모퉁이 추격(사장님 결정): 쫓기는 동안 모퉁이를 지나면 0.5초 뒤 교도관 1명이 튀어나와 끝까지 쫓고,
## 뒤에서 쫓던 교도관은 넘어져 어그로가 풀린다. 추격자는 30걸음 넘게 떨어져도·숨어도 안 풀리고, 닿으면 감방으로 끌려간다
## (가방·경험치는 그대로). 보스방에 들어가면 사라지고, 환기구에 한참 있으면 놓친다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_prison_chase"
const SIX: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_prison_chase.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_prison_chase.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start() -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = preload("res://tests/integration/test_city.gd").doc_with(SIX, RegionDB.PRISON, "Supply_prison_cell")
	runner.add_child(game)
	await wait_physics_frames(4)
	# 조용한 감옥: 교도관·탐조등을 치운다(시험이 부르는 교도관만 남는다).
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if is_instance_valid(n) and n is PrisonGuard:
			(n as Node).queue_free()
	for sl in game.prison.searchlights:
		sl.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_frames(2)


func _put(p: Node3D, at: Vector2) -> void:
	p.global_position = Vector3(at.x, 0.1, at.y)
	if p is Player:
		(p as Player).velocity = Vector3.ZERO
	p.reset_physics_interpolation()


## 모퉁이 i를 지나간다(모퉁이 칸 → 들어서는 칸).
func _pass_corner(i: int) -> void:
	var spec: Array = PrisonLayout.CHASE_CORNERS[i]
	_put(game.player, PrisonLayout.cell_center(spec[1]))
	await wait_physics_frames(2)
	_put(game.player, PrisonLayout.cell_center(spec[2]))
	await wait_physics_frames(1)


## 플레이어를 쫓는 순찰 교도관 하나
func _pursuer(at: Vector2) -> PrisonGuard:
	var g := EnemyBody.create(&"patrol_guard") as PrisonGuard
	game.prison.add_child(g)
	_put(g, at)
	g.home_position = g.global_position
	g.alert(game.player)
	return g


func test_corners_are_placed_on_routes() -> void:
	assert_ge(PrisonLayout.CHASE_CORNERS.size(), 3, "모퉁이 추격 지점은 셋 이상(곧은 정문 길은 모퉁이 대신 전원 추격)")
	var on_road := false
	var reach := PrisonLayout.reachable_from(PrisonLayout.START)
	for i in PrisonLayout.CHASE_CORNERS.size():
		var spec: Array = PrisonLayout.CHASE_CORNERS[i]
		var pivot: Vector2i = spec[1]
		var exit: Vector2i = spec[2]
		assert_true(PrisonLayout.neighbors(pivot).has(exit), "%s: 모퉁이 칸과 들어서는 칸이 붙어 있다" % spec[0])
		assert_true(reach.has(exit), "%s: 감방에서 걸어서 닿는다" % spec[0])
		var at := PrisonLayout.chase_point(i)
		assert_true(PrisonLayout.is_floor(PrisonLayout.cell_at(Vector2(at.x, at.z))), "%s: 튀어나오는 자리는 바닥" % spec[0])
		assert_false(PrisonLayout.kind_at(PrisonLayout.cell_at(Vector2(at.x, at.z))) in ["V", "H"], "교도관이 설 수 있는 곳")
		on_road = on_road or PrisonLayout.kind_at(exit) == "R"
	assert_false(on_road, "곧은 정문 길에는 모퉁이가 없다(들어서면 전원 추격, PrisonRush)")


func test_burst_half_second_after_corner_and_trips_pursuers() -> void:
	await _start()
	var pr := game.prison
	game.player.story_lock = true
	var behind := _pursuer(PrisonLayout.cell_center(Vector2i(5, 17)))
	pr.alarm.raise(game.player.global_position, "시험")
	await wait_physics_frames(2)
	assert_true(behind.is_engaged(), "뒤에서 쫓는 교도관")
	await _pass_corner(0)
	assert_eq(pr.chase.pending_corner(), 0, "모퉁이를 지나면 추격이 걸린다")
	await wait_seconds(0.3)
	assert_null(pr.chase.chaser, "0.5초가 지나기 전에는 안 나온다")
	await wait_seconds(0.35)
	var c := pr.chase.chaser
	assert_not_null(c, "모퉁이를 지나고 0.5초 뒤 교도관이 튀어나온다")
	assert_true(c.corner_chaser and c.is_engaged() and c.target == game.player, "튀어나온 교도관은 곧바로 쫓는다")
	assert_eq(pr.chase.burst_count, 1, "한 명만")
	var gap := Vector2(c.global_position.x - game.player.global_position.x, c.global_position.z - game.player.global_position.z).length()
	assert_true(gap >= PrisonChase.MIN_GAP - 0.5 and gap <= PrisonChase.MAX_GAP + 0.5, "아슬아슬한 거리에서 나온다 (%.1fm)" % gap)
	assert_true(behind.is_tripped(), "뒤 교도관은 넘어진다")
	assert_null(behind.target, "넘어진 교도관은 어그로가 풀린다")
	assert_false(behind.is_engaged(), "넘어진 교도관은 쫓는 중이 아니다")
	assert_eq(pr.chase.last_tripped, 1)
	# 넘어진 동안은 불러도 다시 쫓지 않는다(경보 소리에도).
	pr.alarm.call_guards(behind.global_position)
	assert_null(behind.target, "넘어져 있는 동안은 다시 쫓지 않는다")
	# 다시 일어나면 쫓지 않고 돌아간다.
	behind.trip_left = 0.05
	await wait_physics_frames(20)
	assert_false(behind.is_engaged(), "일어나서도 쫓지 않는다")
	assert_ne(behind.state, Enemy.State.DEAD)
	# 추격자는 플레이어 달리기보다 아주 조금 느리다.
	assert_true(c.chase_speed() < Player.SPRINT_SPEED and c.chase_speed() > Player.SPRINT_SPEED * 0.9,
		"달리기(%.2f)보다 아주 조금 느리다 (%.2f)" % [Player.SPRINT_SPEED, c.chase_speed()])
	assert_true(c.chase_speed() > Player.WALK_SPEED, "걸으면 따라잡힌다")
	# 같은 모퉁이는 경보 한 번에 한 번
	await _pass_corner(0)
	await wait_seconds(0.7)
	assert_eq(pr.chase.burst_count, 1, "같은 모퉁이에서 또 나오지 않는다")


func test_no_burst_when_not_chased() -> void:
	await _start()
	var pr := game.prison
	assert_false(pr.alarm.is_active())
	await _pass_corner(0)
	await wait_seconds(0.7)
	assert_null(pr.chase.chaser, "쫓기지 않을 때(몰래 갈 때)는 모퉁이에서 안 나온다")


func test_next_corner_trips_previous_chaser() -> void:
	await _start()
	var pr := game.prison
	game.player.story_lock = true
	pr.alarm.raise(game.player.global_position, "시험")
	await _pass_corner(0)
	await wait_seconds(0.65)
	var first := pr.chase.chaser
	assert_not_null(first)
	await _pass_corner(1)
	await wait_seconds(0.65)
	var second := pr.chase.chaser
	assert_not_null(second)
	assert_ne(first, second, "다음 모퉁이에서 새 추격자가 나온다")
	assert_true(is_instance_valid(first) and first.is_tripped(), "앞의 추격자는 '뒤 교도관'이 되어 넘어진다")
	assert_false(first.corner_chaser)
	assert_true(pr.chase.spent.has(first))
	assert_true(second.corner_chaser)


func test_chaser_never_releases_by_distance_or_hiding() -> void:
	await _start()
	var pr := game.prison
	game.player.story_lock = true
	pr.alarm.raise(game.player.global_position, "시험")
	await _pass_corner(1)
	await wait_seconds(0.65)
	var c := pr.chase.chaser
	assert_not_null(c)
	# 30걸음(22.5m)보다 훨씬 멀리
	_put(c, PrisonLayout.cell_center(Vector2i(12, 9)))
	_put(game.player, PrisonLayout.cell_center(Vector2i(2, 9)))
	await wait_physics_frames(12)
	assert_false(c.releases_aggro_by_distance(), "추격자는 30걸음 규칙의 예외")
	assert_true(c.is_engaged() and c.target == game.player, "60m 떨어져도 쫓는다")
	# 사물함에 숨어도(숨는 것을 봤다) 포기하지 않는다.
	var lr := PrisonLayout.locker_rect(0)
	_put(game.player, lr.get_center())
	c._lost_sight_time = PrisonGuard.HIDE_GIVE_UP + 5.0
	await wait_physics_frames(12)
	assert_true(c.is_engaged() and c.corner_chaser, "사물함에 숨어도 포기하지 않는다")
	# 쫓는 동안 지원 교도관은 더 안 들어온다.
	assert_null(pr.alarm.reinforce(), "추격자가 있는 동안은 지원이 들어오지 않는다")


func test_caught_goes_back_to_cell_keeping_bag_and_xp() -> void:
	await _start()
	var pr := game.prison
	GameState.add_to_bag(WeaponItem.create(&"hand_axe"))
	GameState.progress.add_xp(5000)
	pr.alarm.raise(game.player.global_position, "시험")
	pr.alarm.reinforce()
	await _pass_corner(1)
	await wait_seconds(0.65)
	var c := pr.chase.chaser
	assert_not_null(c)
	# 붙잡히기 바로 앞의 가방·경험치·HP(장소 발견 경험치는 그 앞에 들어온다)
	var bag := GameState.bag.size()
	var level := GameState.progress.level
	var xp := GameState.progress.total_xp
	var hp := game.player.stats.hp
	# 멈춰 서 있으면 붙잡힌다.
	var t := 0.0
	while pr.caught_count == 0 and t < 4.0:
		await wait_physics_frames(6)
		t += 0.1
	assert_eq(pr.caught_count, 1, "추격자에게 닿으면 붙잡힌다")
	assert_true(game.player.alive, "죽음이 아니다")
	var s := PrisonLayout.cell_center(PrisonLayout.START)
	assert_lt(Vector2(game.player.global_position.x - s.x, game.player.global_position.z - s.y).length(), 2.5,
		"「깨어난 감방」으로 끌려간다")
	assert_eq(GameState.bag.size(), bag, "가방은 그대로")
	assert_eq(GameState.progress.level, level)
	assert_eq(GameState.progress.total_xp, xp, "경험치는 그대로")
	assert_near(game.player.stats.hp, hp, 0.5, "HP도 그대로(죽음 처리가 아니다)")
	assert_false(pr.alarm.is_active(), "경보는 처음으로")
	assert_eq(pr.alarm.reinforcements_alive(), 0, "지원 교도관은 사라진다")
	await wait_frames(2)
	assert_false(is_instance_valid(c), "추격자도 사라진다")
	assert_eq(pr.chase.armed.count(true), PrisonLayout.CHASE_CORNERS.size(), "모퉁이는 다시 걸린다")
	# 교도관 자리는 처음으로(순찰 교도관이 다시 서 있다).
	var guards := 0
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if n is PrisonGuard and not (n as Node).is_queued_for_deletion():
			guards += 1
	assert_gt(guards, 5, "교도관이 처음 자리로 돌아온다")


func test_rolling_slips_out_of_grab() -> void:
	await _start()
	var pr := game.prison
	pr.alarm.raise(game.player.global_position, "시험")
	await _pass_corner(1)
	await wait_seconds(0.65)
	var c := pr.chase.chaser
	assert_not_null(c)
	_put(c, Vector2(game.player.global_position.x + 0.8, game.player.global_position.z))
	game.player.start_forced_motion(Vector3.ZERO, 0.3, 0.3)
	c._spawn_grace = 0.0
	await wait_physics_frames(6)
	assert_eq(pr.caught_count, 0, "구르는 중(무적)에는 빠져나간다")


func test_chaser_vanishes_in_boss_room_and_gives_up_in_vent() -> void:
	await _start()
	var pr := game.prison
	game.player.story_lock = true
	pr.alarm.raise(game.player.global_position, "시험")
	await _pass_corner(0)
	await wait_seconds(0.65)
	var c := pr.chase.chaser
	assert_not_null(c)
	# 환기구에 한참 있으면 놓친다(교도관은 못 들어온다).
	_put(game.player, PrisonLayout.cell_center(Vector2i(9, 18)))
	_put(c, PrisonLayout.cell_center(Vector2i(7, 19)))
	await wait_seconds(PrisonGuard.VENT_GIVE_UP + 0.6)
	assert_true(not is_instance_valid(c) or not c.corner_chaser, "환기구에 한참 있으면 추격이 끊긴다(멀어지면 치운다)")
	assert_false(pr.chase.is_active())
	# 다시 쫓기다가 보스방에 들어가면 사라진다.
	pr.alarm.raise(game.player.global_position, "시험")
	await _pass_corner(1)
	await wait_seconds(0.65)
	var c2 := pr.chase.chaser
	assert_not_null(c2, "식당 → 마당 문에서도 나온다")
	_put(game.player, PrisonLayout.arena_rect().get_center())
	await wait_physics_frames(3)
	assert_null(pr.chase.chaser, "보스방에 들어가면 추격자는 사라진다")
	await wait_frames(2)
	assert_false(is_instance_valid(c2))


# --- 경보는 들킨 곳 둘레만, 살아난 직후 몇 초는 안 들킨다(사장님 결정) ---

func _idle_guard(at: Vector2, yaw: float = 0.0) -> PrisonGuard:
	var g := EnemyBody.create(&"patrol_guard") as PrisonGuard
	game.prison.add_child(g)
	_put(g, at)
	g.rotation.y = yaw
	g.home_position = g.global_position
	return g


func test_alarm_calls_only_guards_near_the_spot() -> void:
	await _start()
	var pr := game.prison
	_put(game.player, PrisonLayout.cell_center(Vector2i(1, 9)))
	# 들킨 곳에서 25m(부른다) / 84m(안 부른다, 불려 온 교도관이 또 울려도 번지지 않는다)
	var near := _idle_guard(PrisonLayout.cell_center(Vector2i(4, 9)))
	var far := _idle_guard(PrisonLayout.cell_center(Vector2i(11, 9)))
	await wait_physics_frames(2)
	pr.alarm.raise(game.player.global_position, "시험")
	await wait_physics_frames(2)
	assert_true(near.is_engaged(), "들킨 곳 둘레의 교도관은 몰려온다")
	assert_false(far.is_engaged(), "불려 온 교도관이 경보를 또 울려 멀리까지 번지지 않는다")
	# 지원 교도관이 들어와 알아채도 그 문 둘레를 또 부르지 않는다.
	var by_door := _idle_guard(PrisonLayout.cell_center(Vector2i(3, 13)))
	_put(game.player, PrisonLayout.cell_center(Vector2i(3, 9)))
	await wait_physics_frames(2)
	var r := pr.alarm.reinforce()
	assert_not_null(r)
	assert_false(by_door.is_engaged(), "지원 교도관이 알아채도 문 둘레 교도관을 또 부르지 않는다")


func test_respawn_grace_unseen_for_a_few_seconds() -> void:
	await _start()
	var pr := game.prison
	# 감방 복도: 서쪽을 보는 순찰 교도관(움직이지 않게 멈춰 둔다)과 그 앞 6m의 플레이어
	var g := _idle_guard(PrisonLayout.cell_center(Vector2i(5, 17)), PI * 0.5)
	g.process_mode = Node.PROCESS_MODE_DISABLED
	var front := PrisonLayout.cell_center(Vector2i(4, 17))
	_put(game.player, front)
	await wait_physics_frames(2)
	assert_true(g.can_see(game.player), "평소에는 손전등 앞에서 보인다")
	game.player.stats.take_damage(99999999.0)
	await wait_seconds(0.5)
	await wait_seconds(Game.RESPAWN_DELAY)
	assert_true(game.player.alive)
	await wait_physics_frames(2)
	assert_true(PrisonGuard.in_respawn_grace(game.player), "살아난 직후")
	_put(game.player, front)
	await wait_physics_frames(1)
	assert_false(g.can_see(game.player), "살아난 직후 몇 초는 손전등 앞에서도 안 들킨다")
	var sl := pr.searchlights[0]
	_put(game.player, Vector2(sl.beam_at.x, sl.beam_at.z))
	assert_false(sl.covers(game.player), "탐조등에도 안 걸린다")
	_put(game.player, front)
	await wait_seconds(PrisonWorld.RESPAWN_GRACE)
	assert_false(PrisonGuard.in_respawn_grace(game.player), "몇 초 뒤에는 끝난다")
	assert_true(g.can_see(game.player), "그 뒤로는 다시 들킨다")


# --- 저장을 불러온 직후(사장님 결정): 평소 5초 보호, 쫓기던 중(곧 들킴·경보·추격)에 껐으면 그대로 이어서 쫓긴다 ---

## 감방 복도에 서서 자동 저장 칸에 저장한다.
func _save_in_corridor() -> void:
	_put(game.player, PrisonLayout.cell_center(Vector2i(4, 17)))
	await wait_physics_frames(2)
	assert_true(game.save_to(SaveSystem.AUTO), "세비 복도에서 저장된다")


## 게임을 강제로 끄고(on_leave 없이 장면만 없앤다) 그 칸을 불러온다.
func _kill_and_load(slot: String = SaveSystem.AUTO) -> void:
	var doc := SaveSystem.read(slot)
	assert_false(doc.is_empty())
	# 길찾기 굽기(비동기)가 끝난 뒤에 끈다(굽는 도중에 장면을 없애면 엔진 오류가 남는다 — 이 시험과 상관없는 일).
	for i in 600:
		if game.prison.is_baked():
			break
		await wait_physics_frames(1)
	game.free()
	game = null
	GameState.reset_session()
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(2)


func test_load_gives_grace() -> void:
	await _start()
	await _save_in_corridor()
	assert_false(SaveSystem.has_pursuit(SaveSystem.AUTO))
	await _kill_and_load()
	assert_true(game.prison is PrisonWorld)
	assert_true(PrisonGuard.in_respawn_grace(game.player), "불러온 직후에는 5초 동안 안 들킨다")
	assert_false(game.prison.alarm.is_active())
	await wait_seconds(PrisonWorld.RESPAWN_GRACE + 0.3)
	assert_false(PrisonGuard.in_respawn_grace(game.player), "5초 뒤에는 끝난다")


func _assert_resumed() -> void:
	var pr := game.prison
	assert_false(PrisonGuard.in_respawn_grace(game.player), "쫓기던 중에 껐으면 보호가 없다")
	assert_true(pr.alarm.is_active(), "경보가 울린 채 시작한다")
	assert_true(SaveSystem.has_pursuit(SaveSystem.AUTO), "이어서 쫓기는 동안 표시는 남는다")
	assert_false(pr.chase.is_active(), "추격자는 0.5초 뒤에 나온다")
	await wait_seconds(PrisonChase.DELAY + 0.2)
	assert_true(pr.chase.is_active(), "플레이어 뒤에 추격자 1명이 나타난다")
	var c := pr.chase.chaser
	var pp := game.player.global_position
	var d := Vector2(c.global_position.x - pp.x, c.global_position.z - pp.z).length()
	assert_true(d >= PrisonChase.RESUME_MIN - 1.0 and d <= PrisonChase.RESUME_MAX + 0.5, "3~6m 뒤에 생긴다(%.1fm)" % d)
	assert_true(PrisonLayout.is_floor(PrisonLayout.cell_at(Vector2(c.global_position.x, c.global_position.z))), "벽 속이 아니다")


func test_quit_during_alarm_resumes_chase() -> void:
	await _start()
	await _save_in_corridor()
	game.prison.alarm.raise(game.player.global_position, "시험")
	await wait_physics_frames(2)
	assert_true(SaveSystem.has_pursuit(SaveSystem.AUTO), "경보가 울리면 저장 칸에 바로 표시를 적는다")
	await _kill_and_load()
	await _assert_resumed()


func test_quit_while_suspected_resumes_chase() -> void:
	await _start()
	await _save_in_corridor()
	var g := _idle_guard(PrisonLayout.cell_center(Vector2i(7, 17)))
	g.process_mode = Node.PROCESS_MODE_DISABLED
	g.awareness = 0.5
	assert_true(g.is_suspicious(), "교도관이 수상해한다(「?」)")
	await wait_physics_frames(2)
	assert_true(SaveSystem.has_pursuit(SaveSystem.AUTO), "곧 들킬 때도 표시를 적는다")
	await _kill_and_load()
	await _assert_resumed()


func test_quit_after_calm_gives_grace() -> void:
	await _start()
	await _save_in_corridor()
	game.prison.alarm.raise(game.player.global_position, "시험")
	await wait_physics_frames(2)
	assert_true(SaveSystem.has_pursuit(SaveSystem.AUTO))
	game.prison.alarm.calm(true)
	await wait_physics_frames(2)
	assert_false(SaveSystem.has_pursuit(SaveSystem.AUTO), "경보가 풀리면 표시를 지운다")
	var before := FileAccess.get_file_as_string(SaveSystem.path_for(SaveSystem.AUTO))
	await _kill_and_load()
	assert_true(PrisonGuard.in_respawn_grace(game.player), "풀린 뒤에 껐으면 보호가 있다")
	assert_false(game.prison.alarm.is_active())
	assert_eq(FileAccess.get_file_as_string(SaveSystem.path_for(SaveSystem.AUTO)), before, "저장 파일 내용은 건드리지 않는다")


func test_resumed_chase_caught_clears_mark() -> void:
	await _start()
	await _save_in_corridor()
	game.prison.alarm.raise(game.player.global_position, "시험")
	await wait_physics_frames(2)
	await _kill_and_load()
	await wait_seconds(PrisonChase.DELAY + 0.2)
	var pr := game.prison
	assert_true(pr.chase.is_active())
	pr.on_player_caught(pr.chase.chaser)
	await wait_physics_frames(2)
	assert_false(SaveSystem.has_pursuit(SaveSystem.AUTO), "붙잡혀 감방으로 끌려가면 표시가 지워진다")
	assert_true(PrisonGuard.in_respawn_grace(game.player), "감방에서는 5초 보호")
	# 다시 껐다 켜도 이어서 쫓기지 않는다(무한 반복 없음). 감방에서는 저장 없이 껐으니 마지막 저장(복도)에서 보호를 받고 시작한다.
	await _kill_and_load()
	assert_true(PrisonGuard.in_respawn_grace(game.player))
	assert_false(game.prison.alarm.is_active())
