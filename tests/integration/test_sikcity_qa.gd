extends TestCase
## 식시티 새 보스 흐름 QA(주임): 실제 흐름 그대로(고~추장 처치 → 줍기 → 유령 → 떨어짐)에서 이어서
## 미로를 실제로 걸어 통과하고, 아래에서 죽으면 떨어진 자리에서 살아나고, 알림·지도 이름이 아래 지역 것으로 나오고,
## 연출 도중 게임이 꺼졌다 켜져도 이야기가 막히지 않는지 본다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_sik_qa"
const FIVE: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko"]

var game: Game
var _prev_dir := ""
var _banners: Array[String] = []
var _notices: Array[String] = []


func before_each() -> void:
	Settings.load_settings("user://test_sik_qa.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()
	_banners.clear()
	_notices.clear()
	if not GameEvents.announcement.is_connected(_on_banner):
		GameEvents.announcement.connect(_on_banner)
	if not GameEvents.notice.is_connected(_on_notice):
		GameEvents.notice.connect(_on_notice)


func after_each() -> void:
	await _settle_bakes()
	if GameEvents.announcement.is_connected(_on_banner):
		GameEvents.announcement.disconnect(_on_banner)
	if GameEvents.notice.is_connected(_on_notice):
		GameEvents.notice.disconnect(_on_notice)
	Input.action_release(&"move_forward")
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_sik_qa.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _on_banner(title: String, subtitle: String, _kind: int) -> void:
	_banners.append("%s | %s" % [title, subtitle])


func _on_notice(text: String, _kind: int) -> void:
	_notices.append(text)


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


func _start(region: StringName, checkpoint: String, flags: Array = [], doc_in: Dictionary = {}) -> void:
	var doc := doc_in
	if doc.is_empty():
		doc = preload("res://tests/integration/test_city.gd").doc_with(FIVE.duplicate(), region, checkpoint)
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


func _hit(b: GochujangBoss, amount: float) -> void:
	b._apply_damage(amount, DamageInfo.create(amount, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)


## 제단에서 고~추장을 잡고 고추장 무기가 바닥에 나온 상태까지
func _chief_dead_with_lure() -> GochujangArena:
	var arena := game.sikcity.arena
	var spot := arena.center + Vector3(0, 0.3, 20.0)
	_place(game.player, spot)
	await _hold_until(func() -> bool: return arena.fighting, 120, spot)
	var chief := arena.chief
	chief.feast_started = true
	_hit(chief, chief.data.max_hp * 2.0)
	await wait_physics_frames(2)
	return arena


func _banner_text() -> String:
	return "\n".join(_banners)


# --- 1. 실제 흐름: 떨어진 뒤의 알림·이름 ---

func test_real_fall_banners_and_names_below() -> void:
	await _start(RegionDB.SIKCITY, "Supply_altar_front")
	var arena := await _chief_dead_with_lure()
	assert_not_null(arena.lure)
	_banners.clear()
	_notices.clear()
	arena.lure.interact(game.player)
	assert_true(game.is_story_playing())
	var t0 := Time.get_ticks_msec()
	var ok := await _hold_until(func() -> bool: return game.sikdeep != null, 400)
	assert_true(ok, "떨어졌다")
	ok = await _hold_until(func() -> bool: return not game.is_story_playing(), 200)
	assert_true(ok, "연출이 끝났다")
	print("[QA] 연출 길이(게임 시간 아님, 실제 ms): ", Time.get_ticks_msec() - t0)
	await wait_physics_frames(60)
	print("[QA] 배너 목록:\n", _banner_text())
	print("[QA] 알림 목록:\n", "\n".join(_notices))
	assert_false(_banner_text().contains("움집 마을"), "아래 지역에서 움집 마을 발견 알림이 뜨지 않는다")
	assert_true(_banner_text().contains("새 지역 · 식#@싯2347..?티"), "새 지역 알림")
	assert_true(_banner_text().contains("떨어진 자리 | 식#@싯2347..?티") or _banner_text().contains("지역 발견 · 떨어진 자리"),
		"장소 알림에 아래 지역 이름")
	for b in _banners:
		if b.begins_with("지역 발견 · ") and not b.begins_with("지역 발견 · 고인돌 제단"):
			assert_true(b.ends_with("| 식#@싯2347..?티"), "아래 지역의 장소 알림 아랫줄은 아래 지역 이름: %s" % b)
	# 나침반·지도 제목 글자
	var w := game.region
	assert_eq(w.region_name(), "식#@싯2347..?티")
	assert_eq(w.area_name(w.current_area()), "떨어진 자리")
	var summary := game.save_summary()
	assert_eq(summary.area, "식#@싯2347..?티 · 떨어진 자리", "저장 칸 이름")


# --- 2. 미로를 실제로 걸어서 통과 ---

func _bfs_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c == to:
			break
		for n in SikDeepLayout.neighbors(c):
			if not prev.has(n):
				prev[n] = c
				queue.append(n)
	var out: Array[Vector2i] = []
	if not prev.has(to):
		return out
	var cur := to
	while cur != from:
		out.push_front(cur)
		cur = prev[cur]
	out.push_front(from)
	return out


## way 지점마다 걸어서 간다. 막히면(2초에 0.5m도 못 가면) 거기서 멈추고 자리를 돌려준다. 성공하면 빈 값.
func _walk_to(points: Array[Vector3], per_point_seconds: float = 12.0) -> String:
	var p := game.player
	for wp in points:
		var elapsed := 0.0
		var last := p.global_position
		var last_t := 0.0
		while true:
			var d := Vector2(wp.x - p.global_position.x, wp.z - p.global_position.z)
			if d.length() < 1.6:
				break
			p.yaw = atan2(-d.x, -d.y)
			p.stats.stamina = p.stats.max_stamina
			p.stats.hp = p.stats.max_hp
			Input.action_press(&"move_forward")
			await wait_physics_frames(1)
			elapsed += 1.0 / 60.0
			if elapsed - last_t >= 2.0:
				if Vector2(p.global_position.x - last.x, p.global_position.z - last.z).length() < 0.5:
					Input.action_release(&"move_forward")
					return "막힘: 목표 %s, 지금 %s" % [str(wp), str(p.global_position)]
				last = p.global_position
				last_t = elapsed
			if elapsed > per_point_seconds:
				Input.action_release(&"move_forward")
				return "시간 초과: 목표 %s, 지금 %s" % [str(wp), str(p.global_position)]
	Input.action_release(&"move_forward")
	return ""


func _quiet_dinos(deep: SikDeepWorld) -> void:
	deep.set_process(false)
	for g in deep.groups:
		g.despawn_all()
		g.set_process(false)


func test_walk_the_maze_from_landing_to_den_gate() -> void:
	await _start(RegionDB.SIK_DEEP, "Supply_deep_landing", ["gochu_ghost_seen"])
	var deep := game.sikdeep
	_quiet_dinos(deep)
	for i in 300:
		await wait_physics_frames(1)
		if deep.is_baked():
			break
	var path := _bfs_path(SikDeepLayout.START, SikDeepLayout.GATE)
	assert_gt(path.size(), 10, "길이 있다")
	var pts: Array[Vector3] = []
	for c in path:
		var cp := SikDeepLayout.cell_center(c)
		pts.append(Vector3(cp.x, 0.3, cp.y))
	# 둥지 문 앞(마지막 칸 직전)까지만 걷는다: 들어서면 싸움이 시작되므로 DEN_FRONT에서 멈춘다.
	pts.resize(pts.size() - 1)
	var t0 := GameState.play_time
	var res := await _walk_to(pts)
	print("[QA] 미로 걷기 결과: '", res, "' 걸린 게임시간 ", snappedf(GameState.play_time - t0, 0.1), "초, 칸 수 ", path.size())
	assert_eq(res, "", "미로를 끝까지 걷는다 %s" % res)
	var df := SikDeepLayout.cell_center(SikDeepLayout.DEN_FRONT)
	assert_lt(Vector2(game.player.global_position.x, game.player.global_position.z).distance_to(df), 3.0, "둥지 앞")
	# 둥지 문(5m 폭)을 지나 안으로 걸어 들어간다.
	var g := SikDeepLayout.gate_point()
	var inside := SikDeepLayout.arena_rect().get_center()
	var door: Array[Vector3] = [Vector3(g.x, 0.3, g.y + 2.0), Vector3(g.x, 0.3, g.y - 3.0), Vector3(inside.x, 0.3, inside.y + 6.0)]
	# 초~고추장의 한 방이 230~300이라(사장님 결정) 시험 캐릭터가 한 방에 쓰러지지 않게 체력을 넉넉히 둔다.
	game.player.stats.max_hp = 5000.0
	res = await _walk_to(door)
	print("[QA] 둥지 문 통과 결과: '", res, "'")
	assert_eq(res, "", "둥지 문을 걸어 지난다 %s" % res)
	await _hold(30)
	assert_true(deep.arena.fighting, "들어서면 싸움이 시작된다")
	assert_true(deep.arena.is_gate_locked(), "문이 잠긴다")


func test_walk_every_branch_cell_reachable_by_walking() -> void:
	# 막다른 길까지 포함해 골짜기 바닥 칸마다 실제로 걸어 닿는다(끼는 곳 찾기).
	await _start(RegionDB.SIK_DEEP, "Supply_deep_landing", ["gochu_ghost_seen"])
	var deep := game.sikdeep
	_quiet_dinos(deep)
	var stuck: Array[String] = []
	var visited := 0
	for r in SikDeepLayout.ROWS:
		for c in SikDeepLayout.COLS:
			var cc := Vector2i(c, r)
			var k := SikDeepLayout.kind_at(cc)
			if k != ".":
				continue
			# 막다른 길(이웃이 하나)만 걷는다: 그 길에 이르는 모든 칸을 지나므로 갈래마다 한 번씩 걷는 셈이다.
			if SikDeepLayout.neighbors(cc).size() != 1:
				continue
			var path := _bfs_path(SikDeepLayout.START, cc)
			if path.is_empty():
				stuck.append("닿지 않음 %s" % cc)
				continue
			# 떨어진 자리로 되돌려 놓고 그 칸까지 걷는다(가까운 칸은 빨리 끝난다).
			var s := SikDeepLayout.cell_center(SikDeepLayout.START)
			_place(game.player, Vector3(s.x, 0.15, s.y))
			await wait_physics_frames(2)
			var pts: Array[Vector3] = []
			for pc in path:
				var cp := SikDeepLayout.cell_center(pc)
				pts.append(Vector3(cp.x, 0.3, cp.y))
			var res := await _walk_to(pts, 10.0)
			if res != "":
				stuck.append("%s: %s" % [str(cc), res])
			visited += 1
	print("[QA] 걸어 본 골짜기 칸: ", visited, " 막힌 곳: ", stuck)
	assert_eq(stuck.size(), 0, "막힌 곳 없음: %s" % str(stuck))


# --- 3. 아래에서 죽기·보급(덩굴 출구는 없다) ---

func test_die_below_repeatedly_respawn_and_resupply_after_real_fall() -> void:
	await _start(RegionDB.SIKCITY, "Supply_altar_front")
	var arena := await _chief_dead_with_lure()
	arena.lure.interact(game.player)
	var ok := await _hold_until(func() -> bool: return game.sikdeep != null, 400)
	assert_true(ok)
	ok = await _hold_until(func() -> bool: return not game.is_story_playing(), 200)
	assert_true(ok)
	var deep := game.sikdeep
	assert_eq(game.checkpoint_point, deep.landing_supply, "부활 지점은 떨어진 자리")
	_quiet_dinos(deep)
	# 멀리 가서 죽는다 → 떨어진 자리에서 살아난다(식시티로 가지 않는다)
	var far := SikDeepLayout.cell_center(Vector2i(9, 7))
	_place(game.player, Vector3(far.x, 0.3, far.y))
	await wait_physics_frames(2)
	game.player.stats.take_damage(999999.0)
	await wait_seconds(Game.RESPAWN_DELAY + 0.8)
	assert_true(game.player.alive)
	assert_eq(game.region.region_id(), RegionDB.SIK_DEEP)
	var land := deep.landing_supply.global_position
	assert_lt(game.player.global_position.distance_to(land), 6.0, "떨어진 자리에서 부활")
	# 덩굴 출구는 없다(사장님 결정): 아래에서 계속 죽어도 떨어진 자리에서 살아나고, 거기서 쉬면 탄약·HP가 채워진다.
	assert_null(deep.find_child("VineExit", true, false), "덩굴 출구는 없다")
	for round in 3:
		_place(game.player, Vector3(far.x, 0.3, far.y))
		await wait_physics_frames(2)
		game.player.stats.take_damage(999999.0)
		await wait_seconds(Game.RESPAWN_DELAY + 0.8)
		assert_true(game.player.alive, "%d번째 죽음 뒤에도 살아난다" % (round + 1))
		assert_eq(game.region.region_id(), RegionDB.SIK_DEEP)
		assert_lt(game.player.global_position.distance_to(land), 6.0, "%d번째도 떨어진 자리에서 부활" % (round + 1))
	# 거점에서 쉬면 탄약이 채워진다(아래에서 탄약이 바닥나도 막히지 않는다).
	var primary := game.player.weapons.primary
	game.player.ammo.counts[primary.ammo_type] = 0
	game.player._last_combat = -1000.0
	game.rest_at(game.player, deep.landing_supply)
	assert_gt(int(game.player.ammo.counts[primary.ammo_type]), 0, "쉬면 탄약이 채워진다")
	assert_eq(game.player.stats.hp, game.player.stats.max_hp)
	# 오르내림이 없어도 알림은 한 번뿐이다(발견은 한 번)
	var count := 0
	for b in _banners:
		if b.contains("새 지역 · 식#@싯2347..?티"):
			count += 1
	assert_eq(count, 1, "새 지역 알림은 한 번만")


# --- 4. 연출 도중 게임이 꺼졌다 켜져도 막히지 않는다 ---

func test_quit_during_fall_then_reload_is_not_stuck() -> void:
	await _start(RegionDB.SIKCITY, "Supply_altar_front")
	var arena := await _chief_dead_with_lure()
	# 고~추장을 잡은 직후 자동 저장이 한 번 있었다고 본다(바닥에 무기가 있는 상태).
	game.player._last_combat = -1000.0  # 전투가 끝난 뒤 자동 저장이 된 것으로 본다
	assert_true(game.save_to(SaveSystem.AUTO), "무기를 줍기 전에는 저장된다")
	arena.lure.interact(game.player)
	assert_true(game.is_story_playing())
	assert_false(game.save_to(SaveSystem.AUTO), "연출 중에는 저장이 막힌다(덮어쓰지 않는다)")
	assert_false(game.save_to("slot1"))
	# 연출 한가운데(떨어지는 중)에서 꺼진다.
	await _hold_until(func() -> bool: return game.ghost_fall != null and game.ghost_fall.t > 1.5, 200)
	await _settle_bakes()
	game.queue_free()
	await wait_frames(3)
	GameState.reset_session()
	var doc := SaveSystem.read(SaveSystem.AUTO)
	assert_false(doc.is_empty(), "마지막 자동 저장이 있다")
	await _start(RegionDB.SIKCITY, "", [], doc)
	var a2 := game.sikcity.arena
	assert_not_null(a2, "제단 장면")
	assert_null(a2.chief, "고~추장은 다시 나오지 않는다")
	assert_not_null(a2.lure, "무기가 제단 앞에 그대로")
	assert_false(GochuGhostFall.seen())
	# 다시 줍는다 → 연출이 다시 된다 → 아래로 떨어진다(진행이 막히지 않는다)
	a2.lure.interact(game.player)
	assert_true(game.is_story_playing())
	var ok := await _hold_until(func() -> bool: return game.sikdeep != null, 400)
	assert_true(ok, "다시 떨어졌다")
	ok = await _hold_until(func() -> bool: return not game.is_story_playing(), 200)
	assert_true(ok)
	assert_true(GochuGhostFall.seen())
	assert_false(GameState.owns_named(SikDrops.lure_name()))


func test_quit_after_fall_reload_below_and_save_menu_summary() -> void:
	await _start(RegionDB.SIKCITY, "Supply_altar_front")
	var arena := await _chief_dead_with_lure()
	arena.lure.interact(game.player)
	var ok := await _hold_until(func() -> bool: return game.sikdeep != null, 400)
	assert_true(ok)
	ok = await _hold_until(func() -> bool: return not game.is_story_playing(), 200)
	assert_true(ok)
	await wait_physics_frames(5)
	print("[QA] 떨어진 직후 저장 막힘 이유: '", game.save_block_reason(), "'")
	game.player._last_combat = -1000.0
	assert_true(game.save_to("slot1"), "아래에서 저장된다 (%s)" % game.save_block_reason())
	var doc := SaveSystem.read("slot1")
	assert_eq(String(doc.game.region), "sikcity_deep")
	await _settle_bakes()
	game.queue_free()
	await wait_frames(3)
	GameState.reset_session()
	await _start(RegionDB.SIK_DEEP, "", [], doc)
	assert_eq(game.region.region_id(), RegionDB.SIK_DEEP, "아래에서 다시 시작")
	assert_true(GochuGhostFall.seen())
	assert_eq(game.checkpoint_point, game.sikdeep.landing_supply)
	assert_false(GameState.owns_named(SikDrops.lure_name()))


# --- 6. 고인돌 제단은 Lv 120부터(사장님 결정) ---

func test_altar_door_note_and_no_entry_at_level_119() -> void:
	await _start(RegionDB.SIKCITY, "Supply_altar_front")
	GameState.progress.level = GochujangArena.MIN_LEVEL - 1
	var arena := game.sikcity.arena
	_notices.clear()
	# 문 앞(밖)에 선다.
	var gate_front := arena.gate_center + Vector3(0, 0.3, 4.0)
	_place(game.player, gate_front)
	await _hold(90, gate_front)
	print("[QA] Lv 119 문 앞 알림: ", _notices)
	var found := false
	for n in _notices:
		if n.contains("고인돌 제단은 잠겨 있다") and n.contains("Lv 120"):
			found = true
	assert_true(found, "문 앞에서 알림이 뜬다")
	assert_true(arena.level_locked())
	assert_true(arena.is_gate_locked(), "문이 닫혀 있다")
	# 들어가 보려 해도 못 들어간다: 문 쪽으로 걸어 본다.
	var start := game.player.global_position
	Input.action_press(&"move_forward")
	var inside := false
	for i in 240:
		var d := arena.center - game.player.global_position
		game.player.yaw = atan2(-d.x, -d.z)
		game.player.stats.hp = game.player.stats.max_hp
		await wait_physics_frames(1)
		if arena.player_inside(game.player):
			inside = true
			break
	Input.action_release(&"move_forward")
	assert_false(inside, "Lv 119는 제단 안으로 들어갈 수 없다")
	assert_false(arena.fighting)
	assert_true(arena.active_boss().dormant, "고~추장은 깨어나지 않는다")
	# 레벨이 되면 문이 열리고 들어가면 싸움이 시작된다.
	GameState.progress.level = GochujangArena.MIN_LEVEL
	await _hold(10)
	assert_false(arena.is_gate_locked(), "Lv 120이 되면 문이 열린다")
	var spot := arena.center + Vector3(0, 0.3, 20.0)
	_place(game.player, spot)
	var ok := await _hold_until(func() -> bool: return arena.fighting, 120, spot)
	assert_true(ok, "Lv 120이면 싸움이 시작된다")
	print("[QA] 문에서 시작 거리: ", snappedf(start.distance_to(arena.gate_center), 0.1))
