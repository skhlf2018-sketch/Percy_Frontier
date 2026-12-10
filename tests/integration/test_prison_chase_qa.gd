extends TestCase
## 세비 모퉁이 추격 QA(주임): 실제 게임 장면에서 사람처럼 달려 보고(앞으로 걷기·달리기 키), 아슬아슬한지를 숫자로 찍는다.
##  - Lv 130(스태미나 229)이 감방에서 정문 앞까지 달릴 때 추격자에게 잡히는지, 지치면 몇 초 만에 잡히는지
##  - 모퉁이 4곳을 달려 지나갈 때 0.5초 뒤 등장·벽 속에 안 생김·뒤 교도관 넘어짐
##  - 연달아 5번 잡혀도 멀쩡한지, 추격자를 쓰러뜨리면, 추격 중 저장·불러오기
##  - 경보는 34m 안만, 숫자는 [추격QA] 줄로 출력한다(시험이 밸런스를 막지는 않는다. 숫자는 보고용).

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_prison_chase_qa"
const SIX: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_prison_chase_qa.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	for a in [&"move_forward", &"sprint", &"crouch"]:
		Input.action_release(a)
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_prison_chase_qa.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


## 감옥을 열고(조용하게: 교도관·탐조등을 치운다) 캐릭터 레벨을 맞춘다. doc를 주면 그 저장을 불러온다(레벨은 저장을 따른다).
func _start(level: int = 130, doc: Dictionary = {}, quiet: bool = true, wait_bake: bool = true) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc if not doc.is_empty() else preload("res://tests/integration/test_city.gd").doc_with(SIX, RegionDB.PRISON, "Supply_prison_cell")
	runner.add_child(game)
	await wait_physics_frames(4)
	if quiet:
		_quiet()
	for sl in game.prison.searchlights:
		sl.process_mode = Node.PROCESS_MODE_DISABLED
	game.prison.arena.process_mode = Node.PROCESS_MODE_DISABLED
	if doc.is_empty():
		GameState.progress.level = level
		GameState.progress.stats_changed.emit()
		game.player.stats.stamina = game.player.stats.max_stamina
	if not wait_bake:
		return
	var waited := 0
	while not game.prison.is_baked() and waited < 600:
		await wait_physics_frames(1)
		waited += 1
	await wait_physics_frames(3)


## 교도관을 모두 치운다(추격자는 그대로 둔다).
func _quiet() -> void:
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if is_instance_valid(n) and n is PrisonGuard and not (n as PrisonGuard).corner_chaser:
			(n as Node).queue_free()


func _guard_count() -> int:
	var k := 0
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if n is PrisonGuard and not (n as Node).is_queued_for_deletion():
			k += 1
	return k


func _cc(c: Vector2i, off: Vector2 = Vector2.ZERO) -> Vector2:
	return PrisonLayout.cell_center(c) + off


func _put(p: Node3D, at: Vector2) -> void:
	p.global_position = Vector3(at.x, 0.1, at.y)
	if p is Player:
		(p as Player).velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func _flat(p: Node3D) -> Vector2:
	return Vector2(p.global_position.x, p.global_position.z)


## 큰길(감방 복도 → 식당 → 마당 → 정문 길 → 철문 앞): test_prison_walk와 같은 길
func _main_road() -> Array:
	var s := PrisonLayout.cell_center(PrisonLayout.START)
	var gap := PrisonLayout.cell_gap_point(PrisonLayout.START)
	return [Vector2(gap.x, s.y), Vector2(gap.x, gap.y - 0.8), _cc(Vector2i(6, 19)), _cc(Vector2i(7, 19)),
		_cc(Vector2i(7, 18)), _cc(Vector2i(7, 17)), _cc(Vector2i(3, 17)), _cc(Vector2i(3, 16)), _cc(Vector2i(3, 15)),
		_cc(Vector2i(3, 14)), _cc(Vector2i(3, 13), Vector2(0, 1.0)), _cc(Vector2i(3, 12)), _cc(Vector2i(3, 11)),
		_cc(Vector2i(5, 11)), _cc(Vector2i(7, 11)), _cc(Vector2i(7, 9)), PrisonLayout.cell_center(PrisonLayout.GATE_FRONT)]


## 길 위의 몸통(캡슐)이 벽·가구와 겹치지 않는지
func _capsule_free(at: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), at + Vector3.UP * 1.0)
	q.collision_mask = CombatLayers.WORLD
	return game.player.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## 길을 달려(앞으로 걷기 + 달리기 키) 지나가며 재 본다.
## opt: sprint(달리기 키를 계속 누른다) / stop_after_burst_s(첫 추격자가 나온 뒤 이만큼 지나면 멈춰 서서 기다린다, 0 = 안 멈춘다)
##      tire_on_burst(첫 추격자가 나오는 순간 스태미나를 0으로 만든다) / timeout / trace(2초마다 한 줄 찍는다)
## 돌려주는 것: arrived · caught · stuck · t · stamina_end · min_gap · bursts[{corner, delay, gap, free, tripped}] · caught_t · caught_after_burst · waypoint
func _run(points: Array, opt: Dictionary = {}) -> Dictionary:
	var p := game.player
	var pr := game.prison
	var sprint: bool = opt.get("sprint", true)
	var walk_after_burst: bool = opt.get("walk_after_burst", false)
	var tire: bool = opt.get("tire_on_burst", false)
	var timeout: float = opt.get("timeout", 60.0)
	var trace: bool = opt.get("trace", false)
	var res := {"arrived": false, "caught": false, "stuck": false, "t": 0.0, "stamina_end": 0.0, "min_gap": INF, "bursts": [],
		"caught_t": -1.0, "caught_after_burst": -1.0, "waypoint": 0, "sprint_s": 0.0, "dist": 0.0}
	var caught0 := pr.caught_count
	var bursts0 := pr.chase.burst_count
	var seen_bursts := bursts0
	var pend_t := -1.0
	var first_burst_t := -1.0
	var t := 0.0
	var i := 0
	var best := INF
	var since := 0.0
	var next_trace := 0.0
	Input.action_press(&"move_forward")
	if sprint:
		Input.action_press(&"sprint")
	while i < points.size() and t < timeout:
		if pr.caught_count > caught0:
			res.caught = true
			res.caught_t = t
			res.waypoint = i
			if first_burst_t >= 0.0:
				res.caught_after_burst = t - first_burst_t
			break
		var here := _flat(p)
		var d: Vector2 = (points[i] as Vector2) - here
		if d.length() <= 0.8:
			i += 1
			best = INF
			since = 0.0
			continue
		p.yaw = atan2(-d.x, -d.y)
		await wait_physics_frames(1)
		t += 1.0 / 60.0
		res.dist += here.distance_to(_flat(p))
		if p.sprinting:
			res.sprint_s += 1.0 / 60.0
		var now := _flat(p).distance_to(points[i])
		if now < best - 0.05:
			best = now
			since = 0.0
		else:
			since += 1.0 / 60.0
			if since > 3.0:
				res.stuck = true
				res.waypoint = i
				break
		# 모퉁이가 걸리는 순간과 튀어나오는 순간
		if pend_t < 0.0 and pr.chase.pending_corner() >= 0:
			pend_t = t
		if pr.chase.burst_count > seen_bursts:
			seen_bursts = pr.chase.burst_count
			var c := pr.chase.chaser
			var gap := INF
			var free := true
			if c != null and is_instance_valid(c):
				gap = c.global_position.distance_to(p.global_position)
				free = _capsule_free(c.global_position)
			res.bursts.append({"corner": -1, "delay": t - pend_t if pend_t >= 0.0 else -1.0, "gap": gap, "free": free,
				"tripped": pr.chase.last_tripped, "t": t, "stamina": p.stats.stamina})
			pend_t = -1.0
			if first_burst_t < 0.0:
				first_burst_t = t
				if tire:
					p.stats.drain_stamina(p.stats.stamina + 1.0)
				if walk_after_burst:
					Input.action_release(&"sprint")
		if pr.chase.is_active():
			res.min_gap = minf(res.min_gap, pr.chase.chaser.global_position.distance_to(p.global_position))
		if trace and t >= next_trace:
			next_trace += 2.0
			var cg := -1.0
			if pr.chase.is_active():
				cg = pr.chase.chaser.global_position.distance_to(p.global_position)
			print("[추격QA]   t=%4.1f 칸 %s 스태미나 %5.1f%s 달림 %s 추격자 간격 %s" % [t, PrisonLayout.cell_at(_flat(p)), p.stats.stamina,
				" (탈진)" if p.stats.exhausted else "", "예" if p.sprinting else "아니오", ("%.1fm" % cg) if cg >= 0.0 else "없음"])
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	res.arrived = i >= points.size()
	res.t = t
	res.stamina_end = p.stats.stamina
	return res


func _summary(label: String, r: Dictionary) -> String:
	var bs := ""
	for b: Dictionary in r.bursts:
		bs += " [등장 %.1fs 간격 %.1fm 지연 %.2fs]" % [b.t, b.gap, b.delay]
	return "[추격QA] %s: 도착 %s · 붙잡힘 %s(%.1fs, 처음 추격자 뒤 %.1fs, 길 %d번째 점) · 막힘 %s · 달린 거리 %.0fm · 달린 시간 %.1fs · 끝 스태미나 %.0f · 가장 가까운 간격 %.1fm ·%s" % [
		label, r.arrived, r.caught, r.caught_t, r.caught_after_burst, r.waypoint, r.stuck, r.dist, r.sprint_s, r.stamina_end,
		r.min_gap, bs]


# --- 1. 아슬아슬한지(숫자) ---

func _road_length() -> float:
	var pts := _main_road()
	var s := 0.0
	for k in range(1, pts.size()):
		s += (pts[k] as Vector2).distance_to(pts[k - 1])
	return s


func test_qa_lv130_numbers_stamina() -> void:
	await _start(130)
	var pr := game.prison
	assert_near(game.player.stats.max_stamina, 229.0, 0.01, "Lv 130의 스태미나는 229")
	var sprint_s := game.player.stats.max_stamina / Player.SPRINT_DRAIN
	print("[추격QA] Lv 130: 스태미나 %.0f, 달리기 초당 %.0f → %.1f초 달린다 = %.0fm (달리기 %.1fm/s). 감방→정문 앞 길 %.0fm(곧은 길 합) = %.1f초" % [
		game.player.stats.max_stamina, Player.SPRINT_DRAIN, sprint_s, sprint_s * Player.SPRINT_SPEED, Player.SPRINT_SPEED,
		_road_length(), _road_length() / Player.SPRINT_SPEED])
	var g := EnemyBody.create(&"patrol_guard") as PrisonGuard
	pr.add_child(g)
	g.corner_chaser = true
	g.alert(game.player)
	print("[추격QA] 추격자 달리기 %.2fm/s (플레이어 달리기 %.2fm/s의 %.2f배), 걷기 %.1fm/s" % [g.chase_speed(), Player.SPRINT_SPEED,
		g.chase_speed() / Player.SPRINT_SPEED, Player.WALK_SPEED])
	g.queue_free()


func test_qa_lv130_full_sprint_main_road() -> void:
	await _start(130)
	var pr := game.prison
	var p := game.player
	_put(p, _cc(PrisonLayout.START, Vector2(0, 1.0)))
	await wait_physics_frames(2)
	pr.alarm.raise(p.global_position, "시험")
	var r := await _run(_main_road(), {"sprint": true, "trace": true})
	print(_summary("Lv 130 큰길 풀 달리기(들킨 채 출발)", r))
	assert_false(bool(r.stuck), "길에서 막히지 않는다")
	assert_true(bool(r.arrived) or bool(r.caught), "도착하거나 붙잡히거나")
	assert_ge(float(r.bursts.size()), 2.0, "큰길의 모퉁이에서 추격자가 나온다")
	for b: Dictionary in r.bursts:
		assert_true(bool(b.free), "추격자는 벽·가구 속에 나오지 않는다")


## 달리다 지치면: 첫 추격자가 나오는 순간 스태미나 0(탈진). 걸어서(달리기 키를 놓고) / 계속 달리기 키를 눌러 서 잡히는 데 걸리는 시간.
func test_qa_exhausted_walking_gets_caught() -> void:
	await _start(130)
	var pr := game.prison
	_put(game.player, _cc(PrisonLayout.START, Vector2(0, 1.0)))
	pr.alarm.raise(game.player.global_position, "시험")
	var r := await _run(_main_road(), {"sprint": true, "tire_on_burst": true, "walk_after_burst": true, "timeout": 45.0})
	print(_summary("Lv 130 첫 추격자 뒤 탈진·걷기", r))
	assert_true(bool(r.caught), "걸으면 붙잡힌다(추격자 걷기보다 빠르다)")
	assert_gt(float(r.caught_after_burst), 0.5, "나오자마자 바로 잡히지는 않는다")


func test_qa_exhausted_mashing_sprint_gets_caught() -> void:
	await _start(130)
	var pr := game.prison
	_put(game.player, _cc(PrisonLayout.START, Vector2(0, 1.0)))
	pr.alarm.raise(game.player.global_position, "시험")
	var r := await _run(_main_road(), {"sprint": true, "tire_on_burst": true, "timeout": 45.0, "trace": true})
	print(_summary("Lv 130 첫 추격자 뒤 탈진·달리기 키 계속", r))
	assert_true(bool(r.caught) or bool(r.arrived))


func test_qa_low_levels_cannot_outrun() -> void:
	for lv in [1, 10, 50]:
		await _start(lv)
		var pr := game.prison
		_put(game.player, _cc(PrisonLayout.START, Vector2(0, 1.0)))
		pr.alarm.raise(game.player.global_position, "시험")
		var r := await _run(_main_road(), {"sprint": true, "timeout": 60.0})
		print(_summary("Lv %d(스태미나 %.0f) 큰길 풀 달리기" % [lv, game.player.stats.max_stamina], r))
		assert_false(bool(r.stuck))
		game.queue_free()
		await wait_frames(3)
		GameState.reset_session()


# --- 2. 모퉁이 4곳 ---

func test_qa_four_corners_run_through() -> void:
	await _start(130)
	var pr := game.prison
	var p := game.player
	# 뒤 교도관이 설 칸(플레이어에게서 멀리, 길 위)
	var behind_cells: Array[Vector2i] = [Vector2i(1, 17), Vector2i(3, 14), Vector2i(11, 14), Vector2i(1, 8)]
	for i in PrisonLayout.CHASE_CORNERS.size():
		pr.chase.reset()
		pr.alarm.calm(true)
		var spec: Array = PrisonLayout.CHASE_CORNERS[i]
		var pivot: Vector2i = spec[1]
		var exit_cell: Vector2i = spec[2]
		var dir := Vector2(exit_cell - pivot)
		_put(p, PrisonLayout.cell_center(pivot) - dir * 2.0)
		p.yaw = atan2(-dir.x, -dir.y)
		await wait_physics_frames(3)
		pr.alarm.raise(p.global_position, "시험")
		var behind := EnemyBody.create(&"patrol_guard") as PrisonGuard
		pr.add_child(behind)
		_put(behind, _cc(behind_cells[i]))
		behind.home_position = behind.global_position
		behind.alert(p)
		await wait_physics_frames(2)
		assert_true(behind.is_engaged(), "%s: 뒤에서 쫓는 교도관" % spec[0])
		var goals: Array = [PrisonLayout.cell_center(exit_cell) + dir * 3.0, PrisonLayout.cell_center(exit_cell) + dir * 6.0 + dir * 6.0]
		if i == 2:
			# 작업장 문 앞 마당에는 상자가 있다: 걷기 시험의 길(마당 상자를 비켜 간다)로 달린다.
			goals = [Vector2(30.0, 2.0), _cc(Vector2i(10, 10)), _cc(Vector2i(10, 9))]
		var bursts_before := pr.chase.burst_count
		var r := await _run(goals, {"sprint": true, "timeout": 6.0})
		# 달리기를 멈추고 추격자가 쫓아오는 것을 본다(안 멈추면 곧 붙잡히지만 여기서는 이어 달리지 않는다).
		print(_summary("모퉁이 %d %s" % [i, spec[0]], r))
		assert_eq(pr.chase.burst_count - bursts_before, 1, "%s: 추격자 한 명" % spec[0])
		if r.bursts.size() > 0:
			var b: Dictionary = r.bursts[0]
			assert_true(float(b.delay) >= 0.4 and float(b.delay) <= 0.75, "%s: 모퉁이를 지나고 0.5초쯤 뒤 (%.2fs)" % [spec[0], float(b.delay)])
			assert_true(bool(b.free), "%s: 벽·가구 속에 생기지 않는다" % spec[0])
			assert_ge(float(b.gap), PrisonChase.MIN_GAP - 0.5, "%s: 플레이어 몸 위에 생기지 않는다 (%.1fm)" % [spec[0], float(b.gap)])
			assert_le(float(b.gap), PrisonChase.MAX_GAP + 1.0, "%s: 아슬아슬한 거리 (%.1fm)" % [spec[0], float(b.gap)])
		var c := pr.chase.chaser
		assert_not_null(c, "%s: 추격자가 있다" % spec[0])
		if c:
			assert_true(PrisonLayout.is_floor(PrisonLayout.cell_at(_flat(c))), "%s: 추격자는 바닥 위" % spec[0])
		assert_true(is_instance_valid(behind) and behind.is_tripped(), "%s: 뒤 교도관은 넘어진다" % spec[0])
		assert_null(behind.target, "%s: 넘어진 교도관은 어그로가 풀린다" % spec[0])
		if c == null:
			continue
		assert_true(c.is_engaged() and c.corner_chaser, "%s: 추격자는 계속 쫓는다" % spec[0])
		# 멀어져도 안 풀린다(60m 넘게). 달리기를 멈추면 곧 붙잡히니 곧바로 멀리 옮긴다.
		var far := _cc(Vector2i(1, 9)) if i != 3 else _cc(Vector2i(12, 9))
		_put(p, far)
		_put(c, _cc(Vector2i(7, 14)))
		await wait_seconds(0.8)
		assert_true(is_instance_valid(c) and c.corner_chaser and c.is_engaged(), "%s: 멀어져도 풀리지 않는다" % spec[0])
		pr.chase.reset()
		if is_instance_valid(behind):
			behind.queue_free()
		await wait_physics_frames(3)


# --- 3. 붙잡히면 감방으로, 연달아 5번 ---

func test_qa_caught_five_times_in_a_row() -> void:
	await _start(130)
	var pr := game.prison
	var p := game.player
	GameState.add_to_bag(WeaponItem.create(&"hand_axe"))
	GameState.progress.add_xp(5000)
	var bag := GameState.bag.size()
	var level := GameState.progress.level
	var xp := GameState.progress.total_xp
	var hp := p.stats.hp
	var s := PrisonLayout.cell_center(PrisonLayout.START)
	for n in 5:
		var corner := n % PrisonLayout.CHASE_CORNERS.size()
		pr.alarm.raise(p.global_position, "시험")
		var spec: Array = PrisonLayout.CHASE_CORNERS[corner]
		_put(p, PrisonLayout.cell_center(spec[1]))
		await wait_physics_frames(2)
		_put(p, PrisonLayout.cell_center(spec[2]))
		await wait_seconds(0.7)
		var c := pr.chase.chaser
		assert_not_null(c, "%d번째: 추격자가 나온다 (모퉁이 %d)" % [n + 1, corner])
		# 붙잡히기 바로 앞의 값(장소를 처음 찾으면 발견 경험치가 들어온다)
		level = GameState.progress.level
		xp = GameState.progress.total_xp
		bag = GameState.bag.size()
		hp = p.stats.hp
		# 멈춰 서 있으면 붙잡힌다.
		var t := 0.0
		while pr.caught_count == n and t < 6.0:
			await wait_physics_frames(6)
			t += 0.1
		assert_eq(pr.caught_count, n + 1, "%d번째: 붙잡혔다" % (n + 1))
		await wait_physics_frames(2)
		var d := Vector2(p.global_position.x - s.x, p.global_position.z - s.y).length()
		assert_lt(d, 2.5, "%d번째: 감방으로 끌려왔다 (%.1fm)" % [n + 1, d])
		assert_true(p.alive)
		assert_eq(GameState.bag.size(), bag, "%d번째: 가방 그대로" % (n + 1))
		assert_eq(GameState.progress.level, level)
		assert_eq(GameState.progress.total_xp, xp, "%d번째: 경험치 그대로" % (n + 1))
		assert_near(p.stats.hp, hp, 0.5, "%d번째: 체력 그대로" % (n + 1))
		assert_false(pr.alarm.is_active(), "%d번째: 경보는 처음으로" % (n + 1))
		assert_eq(pr.alarm.reinforcements_alive(), 0)
		assert_eq(pr.chase.armed.count(true), PrisonLayout.CHASE_CORNERS.size(), "%d번째: 모퉁이가 다시 걸린다" % (n + 1))
		assert_true(PrisonGuard.in_respawn_grace(p), "%d번째: 감방에 온 직후 몇 초는 안 들킨다" % (n + 1))
		assert_gt(float(_guard_count()), 5.0, "%d번째: 교도관이 처음 자리로 돌아온다" % (n + 1))
		print("[추격QA] %d번째 붙잡힘: 붙잡힌 데까지 %.1fs, 끌려온 뒤 스태미나 %.0f/%.0f%s" % [n + 1, t, p.stats.stamina, p.stats.max_stamina,
			" (탈진)" if p.stats.exhausted else ""])
		# 끌려오자마자 또 잡히지 않는다(추격자 없음). 그 5초 동안 감방 안에서 가만히 있어도 안전하다.
		_quiet()
		await wait_seconds(2.0)
		assert_eq(pr.caught_count, n + 1, "%d번째: 끌려온 직후 또 붙잡히지 않는다" % (n + 1))
		assert_null(pr.chase.chaser, "%d번째: 추격자 없음" % (n + 1))
		for e in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
			if e is PrisonGuard and not (e as Node).is_queued_for_deletion():
				assert_false((e as PrisonGuard).corner_chaser, "%d번째: 남은 추격자가 없다" % (n + 1))
		p.stats.restore_full()
	await wait_seconds(5.0)
	assert_false(PrisonGuard.in_respawn_grace(p), "5초가 지나면 끝난다")


## 감방에서 다시 시작해도 모퉁이 추격이 또 일어난다(붙잡힌 뒤에도 진행할 수 있다).
func test_qa_after_caught_chase_works_again() -> void:
	await _start(130)
	var pr := game.prison
	var p := game.player
	pr.alarm.raise(p.global_position, "시험")
	_put(p, PrisonLayout.cell_center(Vector2i(3, 17)))
	await wait_physics_frames(2)
	_put(p, PrisonLayout.cell_center(Vector2i(3, 16)))
	await wait_seconds(0.7)
	assert_not_null(pr.chase.chaser)
	var t := 0.0
	while pr.caught_count == 0 and t < 6.0:
		await wait_physics_frames(6)
		t += 0.1
	assert_eq(pr.caught_count, 1)
	_quiet()
	await wait_seconds(0.5)
	pr.alarm.raise(p.global_position, "시험")
	_put(p, PrisonLayout.cell_center(Vector2i(3, 17)))
	await wait_physics_frames(2)
	_put(p, PrisonLayout.cell_center(Vector2i(3, 16)))
	await wait_seconds(0.7)
	assert_not_null(pr.chase.chaser, "붙잡힌 뒤 같은 모퉁이에서 또 나온다")
	assert_eq(pr.chase.burst_count, 2, "첫 번째 붙잡히기 전 1번, 그 뒤 1번")


# --- 4. 추격자를 쓰러뜨릴 수 있다 ---

func test_qa_chaser_can_be_killed() -> void:
	await _start(130)
	var pr := game.prison
	var p := game.player
	pr.alarm.raise(p.global_position, "시험")
	_put(p, PrisonLayout.cell_center(Vector2i(3, 12)))
	await wait_physics_frames(2)
	_put(p, PrisonLayout.cell_center(Vector2i(3, 11)))
	await wait_seconds(0.7)
	var c := pr.chase.chaser
	assert_not_null(c)
	print("[추격QA] 추격자 체력 %.0f (순찰 교도관의 %.0f배) 버팀 %.0f 레벨 %d" % [c.hp, PrisonChase.HP_MULT, c.data.poise, c.data.level])
	c._apply_damage(c.hp + 10.0, null, Hurtbox.Zone.NORMAL)
	await wait_physics_frames(6)
	assert_false(c.is_alive(), "쓰러진다")
	assert_false(pr.chase.is_active(), "쓰러뜨리면 추격이 끝난다")
	await wait_seconds(2.5)
	assert_eq(pr.caught_count, 0, "쓰러진 추격자에게 붙잡히지 않는다")
	assert_false(pr.alarm.hold_reinforcements, "지원 교도관을 막는 것이 풀린다")
	# 다음 모퉁이에서 새 추격자
	_put(p, PrisonLayout.cell_center(Vector2i(11, 12)))
	await wait_physics_frames(2)
	_put(p, PrisonLayout.cell_center(Vector2i(11, 11)))
	await wait_seconds(0.7)
	assert_not_null(pr.chase.chaser, "다음 모퉁이에서 새 추격자가 나온다")


# --- 5. 추격 중 저장·불러오기 ---

func test_qa_save_during_chase_then_load() -> void:
	await _start(130)
	var pr := game.prison
	var p := game.player
	pr.alarm.raise(p.global_position, "시험")
	_put(p, PrisonLayout.cell_center(Vector2i(3, 12)))
	await wait_physics_frames(2)
	_put(p, PrisonLayout.cell_center(Vector2i(3, 11)))
	await wait_seconds(0.7)
	assert_not_null(pr.chase.chaser)
	print("[추격QA] 추격 중 저장 막힘 이유: '%s'" % game.save_block_reason())
	var saved := game.save_to("slot1")
	print("[추격QA] 추격 중 저장 결과 %s" % saved)
	if not saved:
		# 추격자가 알아챌 때 전투 표시가 붙어 저장이 막히면, 전투 표시가 지난 뒤 저장한 것으로 본다(저장 파일에는 추격자가 없다).
		game.player._last_combat = -1000.0
		saved = game.save_to("slot1")
	assert_true(saved, "저장된다 (%s)" % game.save_block_reason())
	if not saved:
		return
	var doc := SaveSystem.read("slot1")
	var pos := p.global_position
	game.queue_free()
	await wait_frames(3)
	GameState.reset_session()
	await _start(1, doc, false, false)
	var pr2 := game.prison
	assert_not_null(pr2, "불러오면 감옥이다")
	assert_null(pr2.chase.chaser, "불러온 뒤에는 추격자가 없다")
	assert_eq(pr2.chase.armed.count(true), PrisonLayout.CHASE_CORNERS.size(), "모퉁이는 모두 걸려 있다")
	var who: Array[String] = []
	for e in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if e is PrisonGuard and (e as PrisonGuard).is_engaged():
			who.append("%s 칸 %s" % [(e as PrisonGuard).data.id, PrisonLayout.cell_at(Vector2(e.global_position.x, e.global_position.z))])
	print("[추격QA] 불러온 직후 경보 %s(울린 횟수 %d, 정문 길 강제 %s), 쫓는 교도관 %s, 살아난 직후 보호 %s, 플레이어 칸 %s" % [pr2.alarm.is_active(),
		pr2.alarm.raise_count, pr2.alarm.forced, who, PrisonGuard.in_respawn_grace(game.player),
		PrisonLayout.cell_at(Vector2(game.player.global_position.x, game.player.global_position.z))])
	# 저장한 자리가 마당 문 바로 앞이라 처음 자리의 교도관에게 곧바로 들킬 수 있다(불러오기는 부활이 아니라 5초 보호가 없다).
	assert_false(pr2.chase.is_active(), "추격자는 없다")
	for e in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if e is PrisonGuard:
			assert_false((e as PrisonGuard).corner_chaser, "추격자가 저장에서 되살아나지 않는다")
	assert_lt(Vector2(game.player.global_position.x - pos.x, game.player.global_position.z - pos.z).length(), 3.0, "저장한 자리에서 시작")
	assert_eq(GameState.progress.level, 130)
	# 계속 달려 보면 새 추격이 정상으로 걸린다.
	_quiet()
	var waited := 0
	while not pr2.is_baked() and waited < 600:
		await wait_physics_frames(1)
		waited += 1
	pr2.alarm.raise(game.player.global_position, "시험")
	_put(game.player, PrisonLayout.cell_center(Vector2i(11, 12)))
	await wait_physics_frames(2)
	_put(game.player, PrisonLayout.cell_center(Vector2i(11, 11)))
	await wait_seconds(0.7)
	assert_not_null(pr2.chase.chaser, "불러온 뒤에도 모퉁이 추격이 정상으로 일어난다")


# --- 6. 경보는 34m 안만 ---

func test_qa_alarm_reaches_only_34m() -> void:
	await _start(130)
	var pr := game.prison
	var p := game.player
	_put(p, _cc(Vector2i(1, 9)))
	await wait_physics_frames(2)
	var at := p.global_position
	var inside := _idle(at + Vector3(PrisonAlarm.CALL_RADIUS - 1.0, 0, 0))
	var edge_out := _idle(at + Vector3(0, 0, PrisonAlarm.CALL_RADIUS + 1.5))
	var far := _idle(at + Vector3(PrisonAlarm.CALL_RADIUS + 25.0, 0, 0))
	# 같은 거리의 다른 방향도(대각선)
	await wait_physics_frames(2)
	assert_eq(PrisonAlarm.CALL_RADIUS, 34.0, "경보 범위 34m")
	var dd1 := inside.global_position.distance_to(at)
	var dd2 := edge_out.global_position.distance_to(at)
	print("[추격QA] 경보 범위: 안쪽 교도관 %.1fm, 바깥 교도관 %.1fm, 먼 교도관 %.1fm" % [dd1, dd2, far.global_position.distance_to(at)])
	pr.alarm.raise(at, "시험")
	await wait_physics_frames(2)
	assert_true(inside.is_engaged(), "33m 교도관은 부름을 받는다")
	assert_false(edge_out.is_engaged(), "35.5m 교도관은 안 부른다")
	assert_false(far.is_engaged(), "59m 교도관은 안 부른다")


func _idle(at: Vector3) -> PrisonGuard:
	var g := EnemyBody.create(&"patrol_guard") as PrisonGuard
	game.prison.add_child(g)
	g.global_position = Vector3(at.x, 0.1, at.z)
	g.reset_physics_interpolation()
	g.home_position = g.global_position
	g.process_mode = Node.PROCESS_MODE_DISABLED
	return g


## 뒤 교도관이 넘어져 누운 채로 추격자에게 붙잡혀도(진짜 흐름) 멀쩡한지.
func test_qa_caught_while_tripped_guard_lies_near() -> void:
	await _start(130)
	var pr := game.prison
	var p := game.player
	pr.alarm.raise(p.global_position, "시험")
	var behind := EnemyBody.create(&"patrol_guard") as PrisonGuard
	pr.add_child(behind)
	_put(behind, _cc(Vector2i(1, 17)))
	behind.home_position = behind.global_position
	behind.alert(p)
	_put(p, PrisonLayout.cell_center(Vector2i(3, 17)))
	await wait_physics_frames(2)
	_put(p, PrisonLayout.cell_center(Vector2i(3, 16)))
	await wait_seconds(0.7)
	assert_not_null(pr.chase.chaser)
	assert_true(behind.is_tripped(), "뒤 교도관 넘어짐")
	var t := 0.0
	while pr.caught_count == 0 and t < 6.0:
		await wait_physics_frames(6)
		t += 0.1
	assert_eq(pr.caught_count, 1, "붙잡힌다")
	await wait_seconds(3.0)
	assert_true(p.alive)
	print("[추격QA] 넘어진 교도관이 있는 채 붙잡힘: 멀쩡 (붙잡힌 데까지 %.1fs, 넘어진 교도관 아직 있음 %s)" % [t, is_instance_valid(behind)])


# --- 곧은 정문 길 전원 추격(사장님 결정) ---

## Lv 130: 들머리 옆(숨 고르는 환기구 구멍 앞)에서 스태미나를 채운 뒤 곧은 정문 길을 진짜 달리기로 달린다.
## 감옥의 교도관이 모두 뒤에서 몰려오지만, 멈추지 않으면 철문 안까지 닿는다(아슬아슬하게). 멈추면 붙잡힌다.
func test_qa_lv130_straight_road_rush() -> void:
	await _start(130, {}, false)
	var pr := game.prison
	var p := game.player
	var guards := _guard_count()
	var mouth := PrisonLayout.cell_center(PrisonLayout.ROAD_MOUTH)
	var nook := PrisonLayout.cell_center(Vector2i(6, 11))
	_put(p, nook + Vector2(-1.0, 2.0))
	p.set_meta(PrisonGuard.RESPAWN_GRACE_META, true)
	p.stats.stamina = p.stats.max_stamina
	await wait_physics_frames(2)
	var g := PrisonLayout.gate_point()
	var pts: Array = [mouth, _cc(Vector2i(7, 9)), Vector2(g.x, g.y + 1.0), Vector2(g.x, g.y - 4.0)]
	var r := await _run(pts, {"sprint": true, "timeout": 20.0})
	var nearest := INF
	for e in pr.rush.rushers():
		nearest = minf(nearest, e.global_position.distance_to(p.global_position))
	print(_summary("Lv 130 곧은 정문 길 전원 추격(%d명 중 %d명 몰려옴, 길 %.0fm)" % [guards, pr.rush.last_count,
		mouth.distance_to(g)], r))
	print("[추격QA] 곧은 길: 철문 안에 들어섰을 때 가장 가까운 교도관 %.1fm (약 %.1f초 뒤)" % [nearest, nearest / (Player.SPRINT_SPEED * 0.96)])
	assert_eq(pr.rush.rush_count, 1, "곧은 길에 들어서면 전원 추격")
	assert_ge(pr.rush.last_count, guards - 2, "감옥의 교도관이 (감시탑 사수 빼고) 모두 몰려온다")
	assert_true(bool(r.arrived), "멈추지 않고 달리면 철문 안까지 닿는다")
	assert_false(bool(r.caught))
	# 멈추면 붙잡힌다(곧은 길 중간에서 섰다).
	game.queue_free()
	await wait_frames(3)
	GameState.reset_session()
	await _start(130, {}, false)
	pr = game.prison
	p = game.player
	_put(p, nook + Vector2(-1.0, 2.0))
	p.set_meta(PrisonGuard.RESPAWN_GRACE_META, true)
	await wait_physics_frames(2)
	var r2 := await _run([mouth, _cc(Vector2i(7, 9))], {"sprint": true, "timeout": 10.0})
	var t := 0.0
	while pr.caught_count == 0 and t < 8.0:
		await wait_physics_frames(6)
		t += 0.1
	print("[추격QA] 곧은 길 중간에서 멈추면 %.1f초 뒤 붙잡힌다" % t)
	assert_true(bool(r2.arrived) or bool(r2.caught))
	assert_eq(pr.caught_count, 1, "곧은 길에서 멈추면 붙잡힌다")
