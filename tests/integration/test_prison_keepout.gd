extends TestCase
## 세비(감옥) 사장님 말: "경비원들 쫒아올때 일단 보스방 들어오지말고 … 경비원들 감옥안까지 못들어오게하고"
## "보스방까지 일자로 쭉달리는 구간 … 모든 경비원들이 그 일자로 로 와서 쫒아와 … 보스방들어가면 일단 보스 없고 … 철문이 조금씩
## 닫히는게 보여 … 경비원들 문중간쯤 왔을때 철문이 쾅 하고 닫혀 경비원들 다 죽고 아이템은 안나와 … 경비원들 한테 잡히면 죽지 않고
## 처음에 시작했던데 부터 다시 시작해. 보스 잡으면 키람키를 얻을 수 있어".
##  - 곧은 정문 길에 들어서면 모든 교도관이 뒤에서 몰려온다(PrisonRush).
##  - 정문 앞 광장: 처음엔 대표가 없고 철문이 천천히 내려온다. 교도관이 문 중간에 오면 쾅 — 교도관은 깔려 쓰러진다(전리품·경험치 없음).
##    교도관은 광장 안에 한 번도 들어오지 못한다. 그 뒤 대표가 나타난다.
##  - 교도관은 감방(창살 방) 안으로 들어오지 못한다. 감방 안은 안전하다(보지도 때리지도 못하고, 한참 뒤 놓치고 돌아간다).
##  - 교도관에게 쓰러질 뻔하면 죽지 않고 감방으로 끌려간다. 힌트는 처음 한 번씩, 붙잡힐수록 자세해진다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_prison_keepout"
const SIX: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_prison_keepout.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_prison_keepout.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start() -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = preload("res://tests/integration/test_city.gd").doc_with(SIX, RegionDB.PRISON, "Supply_prison_cell")
	runner.add_child(game)
	await wait_physics_frames(4)
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if is_instance_valid(n) and n is PrisonGuard:
			(n as Node).queue_free()
	for sl in game.prison.searchlights:
		sl.process_mode = Node.PROCESS_MODE_DISABLED
	var t := 0.0
	while not game.prison.is_baked() and t < 10.0:
		await wait_physics_frames(6)
		t += 0.1
	await wait_frames(2)


func _put(p: Node3D, at: Vector2) -> void:
	p.global_position = Vector3(at.x, 0.1, at.y)
	if p is Player:
		(p as Player).velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func _flat(n: Node3D) -> Vector2:
	return Vector2(n.global_position.x, n.global_position.z)


func _pursuer(id: StringName, at: Vector2) -> PrisonGuard:
	var g := EnemyBody.create(id) as PrisonGuard
	game.prison.add_child(g)
	_put(g, at)
	g.home_position = g.global_position
	g._spawn_grace = 0.0
	g.alert(game.player)
	return g


## 플레이어를 한 걸음씩(초속 speed m) 옮긴다. 물리 프레임마다 교도관이 보이는 칸을 본다(시험이 끝나면 찾은 것을 돌려준다).
func _walk(points: Array, speed: float, watch: Callable) -> Array:
	var found: Array = []
	var p := game.player
	for goal: Vector2 in points:
		var frames := 0
		while _flat(p).distance_to(goal) > 0.3 and frames < 900:
			frames += 1
			var step := minf(speed / 60.0, _flat(p).distance_to(goal))
			var to := _flat(p) + (goal - _flat(p)).normalized() * step
			p.global_position = Vector3(to.x, p.global_position.y, to.y)
			p.yaw = atan2(-(goal.x - to.x), -(goal.y - to.y))
			await wait_physics_frames(1)
			found.append_array(watch.call())
	return found


## 광장 안(바닥 사각형)에 있는, 대표가 부르지 않은 교도관
func _guards_in_arena() -> Array:
	var out: Array = []
	for e in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var g := e as PrisonGuard
		if g == null or not g.is_alive() or g.summoned or g.is_queued_for_deletion():
			continue
		if PrisonLayout.arena_rect().has_point(_flat(g)):
			out.append("%s%s 칸 %s" % [g.data.id, " 추격자" if g.corner_chaser else "", PrisonLayout.cell_at(_flat(g))])
	return out


## 곧은 정문 길에 들어서면 모든 교도관이 뒤에서 몰려오고, 광장에 들어가면 대표 없이 철문이 천천히 내려오다가
## 교도관이 문 중간에 오면 쾅 — 교도관은 깔려 쓰러지고(전리품·경험치 없음) 광장 안에는 한 번도 들어오지 않는다. 그 뒤 대표가 나타난다.
func test_road_rush_gate_slam_then_boss() -> void:
	await _start()
	var pr := game.prison
	var p := game.player
	var arena := pr.arena
	assert_null(arena.active_boss(), "처음엔 광장에 대표가 없다")
	# 감옥 곳곳의 교도관(식당·작업장·감방 복도·마당)
	var far: Array[PrisonGuard] = []
	for c: Vector2i in [Vector2i(3, 14), Vector2i(11, 14), Vector2i(2, 17), Vector2i(12, 9)]:
		var g := EnemyBody.create(&"patrol_guard") as PrisonGuard
		pr.add_child(g)
		_put(g, PrisonLayout.cell_center(c))
		g.home_position = g.global_position
		far.append(g)
	var mouth := PrisonLayout.cell_center(PrisonLayout.ROAD_MOUTH)
	_put(p, mouth + Vector2(-PrisonLayout.CELL, 0))
	p.yaw = -PI * 0.5
	# 장소 발견 경험치가 섞이지 않게 장소는 미리 찾아 둔다.
	for area: StringName in PrisonLayout.AREAS:
		if not GameState.discovered_areas.has(area):
			GameState.discovered_areas.append(area)
	await wait_physics_frames(4)
	var at_rush := {}
	pr.rush.rushed.connect(func(_n: int) -> void:
		at_rush["player"] = _flat(p)
		for g in far:
			at_rush[g] = _flat(g))
	var xp := GameState.progress.total_xp
	var silver := GameState.silver
	var pickups := tree().get_nodes_in_group(&"pickups").size()
	var seen := await _walk([mouth], 7.0, _guards_in_arena)
	await wait_physics_frames(3)
	assert_eq(pr.rush.rush_count, 1, "곧은 길에 들어서면 전원 추격")
	assert_eq(pr.rush.last_count, far.size(), "감옥의 모든 교도관이 몰려온다")
	for g in far:
		assert_true(g.rushing and g.is_engaged(), "%s: 쫓는다" % g.name)
		var spot: Vector2 = at_rush.get(g, Vector2.INF)
		# 앞을 막아서지 않는다: 곧은 길 위가 아니라 들머리 둘레 마당(담 너머)에서 합류한다.
		assert_eq(PrisonLayout.kind_at(PrisonLayout.cell_at(spot)), "Y", "%s: 마당에서 합류(길 위 앞에 생기지 않는다)" % g.name)
		assert_ge(spot.distance_to(at_rush.get("player", Vector2.ZERO)), PrisonRush.BEHIND_MIN - 0.1, "코앞에 생기지 않는다")
	# 곧장 광장까지 달린다.
	var g2 := PrisonLayout.gate_point()
	var inside := PrisonLayout.arena_rect().get_center() + Vector2(0, 4.0)
	var watch := {"creep": 0.0, "phase1_t": 0.0}
	var look := func() -> Array:
		watch.creep = maxf(float(watch.creep), arena.gate.closed_amount() if arena.phase == 1 else 0.0)
		if arena.phase == 1:
			watch.phase1_t = float(watch.phase1_t) + 1.0 / 60.0
			assert_false(arena.is_gate_locked(), "천천히 내려오는 동안은 잠기지 않는다(막지 않는다)")
		return _guards_in_arena()
	seen.append_array(await _walk([Vector2(g2.x, g2.y + 2.0), Vector2(g2.x, g2.y - 4.0), inside], 9.5, look))
	assert_eq(pr.caught_count, 0, "달리면 붙잡히지 않는다")
	assert_true(arena.phase == 1 or arena.phase == 2, "광장에 들어가면 철문이 내려온다 (단계 %d)" % arena.phase)
	assert_null(arena.active_boss(), "아직 대표가 없다")
	while arena.phase == 1 and float(watch.phase1_t) < WardenArena.CLOSE_TIME + 2.0:
		await wait_physics_frames(1)
		seen.append_array(look.call())
	var t := float(watch.phase1_t)
	var creep_max := float(watch.creep)
	assert_eq(arena.phase, 2, "쾅")
	assert_gt(creep_max, 0.15, "철문이 조금씩 내려오는 것이 보인다 (%.2f)" % creep_max)
	assert_lt(t, WardenArena.CLOSE_TIME - 0.1, "교도관이 문 중간에 와서 쾅 (%.1f초)" % t)
	print("[광장] 들어와서 쾅까지 %.1f초, 철문이 내려온 정도 %.2f, 깔린 교도관 %d" % [t, creep_max, arena.crushed_count])
	assert_true(arena.is_gate_locked(), "철문이 잠겼다")
	assert_eq(arena.crushed_count, far.size(), "쫓아온 교도관은 모두 깔렸다")
	for g in far:
		assert_true(not is_instance_valid(g) or not g.is_alive(), "%s: 쓰러졌다" % g.name)
	await wait_physics_frames(10)
	assert_eq(GameState.progress.total_xp, xp, "경험치 없음")
	assert_eq(GameState.silver, silver, "은화 없음")
	assert_eq(tree().get_nodes_in_group(&"pickups").size(), pickups, "전리품 없음")
	assert_true(seen.is_empty(), "교도관은 광장 안에 한 번도 들어오지 않았다 (%s)" % [seen.slice(0, 3)])
	t = 0.0
	while arena.active_boss() == null and t < 3.0:
		await wait_physics_frames(6)
		t += 0.1
	assert_not_null(arena.active_boss(), "그 뒤 대표가 나타난다")
	await wait_physics_frames(4)
	assert_true(arena.fighting, "싸움이 시작된다")
	assert_eq(pr.caught_count, 0)


## 대표를 쓰러뜨린 뒤(철문이 열려 있다)에도 쫓던 교도관은 광장에 들어오지 않는다(문턱에서 멈추고 돌아간다).
## 예전에는 이 경우 교도관이 열린 철문으로 따라 들어왔다(싸움 중에는 들어오자마자 치워졌다).
func test_open_arena_after_win_still_keeps_guards_out() -> void:
	await _start()
	GameState.record_boss(WardenArena.BOSS_ID, "defeated")
	var pr := game.prison
	var p := game.player
	var front := PrisonLayout.cell_center(PrisonLayout.GATE_FRONT)
	_put(p, front)
	await wait_physics_frames(3)
	_pursuer(&"patrol_guard", front + Vector2(0, PrisonLayout.CELL * 0.4))
	var g := PrisonLayout.gate_point()
	var seen := await _walk([Vector2(g.x, g.y - 3.0), PrisonLayout.arena_rect().get_center()], 6.0, _guards_in_arena)
	var t := 0.0
	while t < 6.0:
		await wait_physics_frames(6)
		t += 0.1
		seen.append_array(_guards_in_arena())
	assert_true(seen.is_empty(), "철문이 열려 있어도 들어오지 않는다 (%s)" % [seen.slice(0, 3)])
	assert_eq(pr.arena.phase, 0, "대표를 쓰러뜨린 뒤에는 철문 연출이 없다")
	assert_eq(pr.caught_count, 0, "광장 안에서는 붙잡히지 않는다")


## 감방 안의 교도관(대표가 부르지 않은 것)
func _guards_in_cells() -> Array:
	var out: Array = []
	for e in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var g := e as PrisonGuard
		if g == null or not g.is_alive() or g.is_queued_for_deletion():
			continue
		if PrisonLayout.is_cell_room(PrisonLayout.cell_at(_flat(g))):
			out.append("%s%s 칸 %s" % [g.data.id, " 추격자" if g.corner_chaser else "", PrisonLayout.cell_at(_flat(g))])
	return out


## 쫓기다가 빈 감방으로 뛰어든다: 교도관은 문턱에서 멈춘다. 안에서는 보지도 때리지도 못하고, 한참 뒤 놓치고 돌아간다.
## 「깨어난 감방」도 같다.
func test_guards_cannot_enter_cells() -> void:
	await _start()
	var pr := game.prison
	var p := game.player
	for cell: Vector2i in [Vector2i(3, 18), PrisonLayout.START]:
		pr.chase.reset()
		pr.alarm.calm(true)
		var hp := p.stats.hp
		# 감방 문 앞 복도(빈 감방은 북쪽, 깨어난 감방은 북쪽 복도에 창살이 있다)
		var door := PrisonLayout.cell_center(cell + Vector2i(0, -1))
		var gap := PrisonLayout.cell_gap_point(cell)
		_put(p, door + Vector2(0, -2.0))
		await wait_physics_frames(3)
		pr.alarm.raise(p.global_position, "시험")
		var a := _pursuer(&"patrol_guard", door + Vector2(-PrisonLayout.CELL * 0.4, -1.0))
		var b := _pursuer(&"shock_guard", door + Vector2(PrisonLayout.CELL * 0.4, -1.5))
		var chaser := pr.chase.spawn_behind()
		await wait_physics_frames(2)
		var seen := await _walk([Vector2(gap.x, door.y), gap, PrisonLayout.cell_center(cell) + Vector2(0, 1.0)], 6.5, _guards_in_cells)
		var caught := pr.caught_count
		var t := 0.0
		while t < 9.0:
			await wait_physics_frames(6)
			t += 0.1
			seen.append_array(_guards_in_cells())
		if not seen.is_empty():
			print("[감방 %s] 들어온 교도관: %s" % [cell, seen.slice(0, 6)])
		assert_true(seen.is_empty(), "감방 %s: 교도관이 안으로 들어오지 않는다 (%d번 봄)" % [cell, seen.size()])
		assert_eq(pr.caught_count, caught, "감방 %s: 안에서는 붙잡히지 않는다" % cell)
		assert_near(p.stats.hp, hp, 0.5, "감방 %s: 안에서는 맞지 않는다" % cell)
		for o: Variant in [a, b, chaser]:
			if not is_instance_valid(o):
				continue
			var g := o as PrisonGuard
			if g.is_alive():
				assert_false(g.is_engaged() and g.target == p, "감방 %s: %s는 한참 뒤 놓치고 돌아간다" % [cell, g.data.id])
			g.queue_free()
		await wait_physics_frames(3)


## 교도관에게 쓰러질 뻔하면 죽지 않고 깨어난 감방으로 끌려간다(가방·경험치 그대로, 체력은 가득). 광장 안 대표와의 싸움은 예외.
func test_lethal_hit_by_guard_sends_to_cell() -> void:
	await _start()
	var pr := game.prison
	var p := game.player
	GameState.add_to_bag(WeaponItem.create(&"hand_axe"))
	var bag := GameState.bag.size()
	_put(p, PrisonLayout.cell_center(Vector2i(3, 14)))
	await wait_seconds(0.6)
	# 장소를 처음 찾으면 발견 경험치가 들어오므로 그 뒤의 값으로 잰다.
	var xp := GameState.progress.total_xp
	var g := _pursuer(&"shock_guard", PrisonLayout.cell_center(Vector2i(3, 14)) + Vector2(0, -2.0))
	p.stats.hp = 5.0
	var info := DamageInfo.new()
	info.amount = 400.0
	info.attacker = g
	info.kind = DamageInfo.Kind.ENEMY_MELEE
	info.hit_position = p.global_position
	p.receive_enemy_attack(info)
	await wait_physics_frames(4)
	assert_true(p.alive, "죽지 않는다")
	assert_eq(pr.knocked_down_count, 1, "붙잡혀 끌려왔다")
	var s := PrisonLayout.cell_center(PrisonLayout.START)
	assert_lt(Vector2(p.global_position.x - s.x, p.global_position.z - s.y).length(), 3.0, "깨어난 감방에서 다시 시작")
	assert_near(p.stats.hp, p.stats.max_hp, 0.5, "체력은 가득")
	assert_eq(GameState.bag.size(), bag, "가방 그대로")
	assert_eq(GameState.progress.total_xp, xp, "경험치 그대로")
	# 지속 피해(감전·출혈)로 쓰러질 뻔해도 같다.
	_put(p, PrisonLayout.cell_center(Vector2i(10, 14)))
	await wait_physics_frames(3)
	p.stats.hp = 1.0
	p._take_raw_damage(50.0)
	await wait_physics_frames(4)
	assert_true(p.alive)
	assert_eq(pr.knocked_down_count, 2, "지속 피해로도 감방으로")
	# 광장 안(대표와의 싸움)에서는 평소처럼 쓰러진다.
	_put(p, PrisonLayout.arena_rect().get_center())
	await wait_physics_frames(3)
	p.stats.hp = 1.0
	p._take_raw_damage(50.0)
	await wait_physics_frames(2)
	assert_false(p.alive, "광장 안에서는 쓰러진다")


## 힌트: 처음 한 번씩(저장에 남는다), 붙잡힐수록 자세해진다(방향 → 숨을 곳 → 구체적인 길). 길 안내 표지판이 있다.
func test_hints_once_and_by_caught_tier() -> void:
	await _start()
	var pr := game.prison
	var h := pr.hints
	var signs := 0
	for n in h.get_children():
		if n is Label3D:
			signs += 1
	assert_eq(signs, PrisonHints.SIGNS.size(), "길 안내 표지판")
	for i in PrisonHints.SIGNS.size():
		var pl := PrisonHints.sign_place(i)
		var at: Vector3 = pl.at
		var facing: Vector2 = pl.facing
		assert_true(PrisonLayout.is_floor(PrisonLayout.cell_at(Vector2(at.x, at.z) + facing * 0.5)), "표지판 %d 앞은 바닥" % i)
	# 빈 감방에 처음 들어가면 한 번
	_put(game.player, PrisonLayout.cell_center(Vector2i(3, 18)))
	await wait_seconds(0.5)
	assert_true(PrisonHints.seen(&"cell_safe"), "빈 감방 힌트")
	var n0 := h.shown.count(&"cell_safe")
	_put(game.player, PrisonLayout.cell_center(Vector2i(3, 17)))
	await wait_seconds(0.4)
	_put(game.player, PrisonLayout.cell_center(Vector2i(3, 18)))
	await wait_seconds(0.4)
	assert_eq(h.shown.count(&"cell_safe"), n0, "두 번 뜨지 않는다")
	# 붙잡힐수록 자세해진다.
	var texts: Array[String] = []
	h.hint_shown.connect(func(id: StringName, text: String) -> void:
		if String(id).begins_with("caught_"):
			texts.append(text))
	for i in 5:
		pr.on_player_caught(null)
		await wait_physics_frames(2)
	assert_eq(texts.size(), 5, "붙잡힐 때마다 힌트")
	if texts.size() == 5:
		assert_eq(texts[0], String(PrisonHints.CAUGHT_TIERS[0]), "1번째: 방향")
		assert_eq(texts[1], String(PrisonHints.CAUGHT_TIERS[1]), "2번째: 숨을 곳")
		assert_eq(texts[3], String(PrisonHints.CAUGHT_TIERS[3]), "4번째: 구체적인 길")
		assert_eq(texts[4], String(PrisonHints.CAUGHT_TIERS[3]), "그 뒤도 가장 자세한 길")
	assert_eq(PrisonHints.caught_tier(), PrisonHints.MAX_TIER, "단계는 저장(이야기 기록)에 남는다")
	var doc := GameState.to_dict()
	var flags: Array = doc.get("story", [])
	assert_true(flags.has("prison_hint_cell_safe") and flags.has("prison_caught_4"), "본 힌트와 단계가 저장에 들어간다")


## 교도관 대표 첫 처치 보상(바닥)은 「키람키」: 열쇠 카람빗, 갈고리 단검과 같은 카람빗 공격(돌리며 찌르기·어퍼컷·주먹 콤보).
func test_kiramki_reward() -> void:
	var item := PrisonDrops.boss_first_kill(WardenArena.BOSS_ID)
	assert_not_null(item)
	if item == null:
		return
	assert_eq(item.display_name(), "키람키")
	assert_true(item.rarity >= ItemRarity.Tier.LEGENDARY and item.rarity <= ItemRarity.Tier.UNIQUE, "전설~유니크")
	var md := GameDB.melee(&"kiramki")
	assert_not_null(md, "키람키 기본 무기")
	assert_true(md.karambit_combo, "카람빗 공격 동작을 같이 쓴다")
	assert_eq(md.viewmodel_style, &"kiramki")
	var vm := ViewmodelFactory.build_melee(md, ItemRarity.Tier.UNIQUE)
	assert_true(vm.has("spin"), "카람빗처럼 고리를 축으로 돌리는 마디가 있다")
	var world := ViewmodelFactory.build_world(&"kiramki", ItemRarity.Tier.UNIQUE)
	assert_not_null(world, "바닥에 떨어진 모양")
	if world:
		world.free()
	var root: Node = vm.get("root", null)
	if root:
		root.free()


## 맵을 넓히기 전(6m 칸) 세비 안에서 한 저장: 같은 칸 자리로 옮겨 불러온다. 그 자리가 이제 벽이면 가장 가까운 거점에서 시작한다.
func test_old_save_inside_prison_moves_to_same_cell() -> void:
	for spec: Array in [[Vector2i(3, 14), true], [Vector2i(4, 6), false]]:
		var cell: Vector2i = spec[0]
		var doc := preload("res://tests/integration/test_city.gd").doc_with(SIX, RegionDB.PRISON, "Supply_prison_hideout")
		doc["slot"] = "1"
		doc.game["layout"] = RegionDB.LAYOUT_VERSION
		var old := Vector2((cell.x - 7) * 6.0, (cell.y - 10.5) * 6.0)
		doc.game["player"] = {"pos": [old.x, 0.0, old.y], "yaw": 0.0}
		game = GAME.instantiate()
		game.mode = Game.Mode.FIELD
		game.load_doc = doc
		runner.add_child(game)
		await wait_physics_frames(4)
		var at := _flat(game.player)
		if bool(spec[1]):
			assert_eq(PrisonLayout.cell_at(at), cell, "넓히기 전 저장: 같은 칸에서 시작")
		else:
			assert_true(PrisonLayout.is_floor(PrisonLayout.cell_at(at)), "예전 자리가 이제 벽이면 거점에서 시작 (%s)" % PrisonLayout.cell_at(at))
			assert_ne(PrisonLayout.kind_at(PrisonLayout.cell_at(at)), "R")
		assert_true(GameState.story_flag(PrisonWorld.MAP_WIDE_FLAG), "넓힌 맵을 봤다는 기록")
		game.queue_free()
		await wait_frames(3)
		GameState.reset_session()
