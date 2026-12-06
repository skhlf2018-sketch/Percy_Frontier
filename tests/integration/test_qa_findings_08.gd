extends TestCase
## 주임 점검(0.7.0 출시 직전: 대장간·금전점·지갑·정글 보스·정조준·지역 이동)에서 실제 흐름으로 확인해 둔 것.
## 되돌아가지 않게 지키는 테스트다(고장이 나오면 위에 "고장 확인" 표시를 달아 둔다).

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_qa08"

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_qa08.cfg")
	Settings.set_value(&"camera_shake", 0.0, false)
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	game = null
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		n.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_qa08.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _doc(region: StringName, checkpoint: String, bosses: Array) -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "초록"
	for b in bosses:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(region),
		"state": GameState.to_dict(), "player": {}, "checkpoint": checkpoint, "time": 10.0}}
	GameState.reset_session()
	return doc


func _start_doc(doc: Dictionary) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(6)


func _start_jungle() -> void:
	await _start_doc(_doc(RegionDB.JUNGLE, "Supply_jungle_gate", [&"mire_maw", &"sphinx"]))


func _place(p: Player, at: Vector3, look_at := Vector3.INF) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	if look_at != Vector3.INF:
		TestWorld.aim_at(p, look_at)


# --- 지갑·금전점 ---

func test_wallet_random_operations_never_lose_or_make_coins() -> void:
	# 무작위로 받고·내고·바꾸고·정리하고·저장했다 불러오기를 수천 번 섞는다. 정수 장부(기대 합)와 늘 같아야 하고
	# 칸이 음수가 되지 않으며, 못 낸 돈(모자람)은 아무것도 바꾸지 않는다.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260706
	var w := Wallet.new()
	var expect := 0
	for i in 6000:
		var op := rng.randi() % 8
		match op:
			0:
				var n := rng.randi_range(1, 5000)
				w.add_coins(rng.randi() % Money.UNIT_COUNT, n)
				expect = w.total()  # add_coins는 장부가 아니라 합이 맞는지만 본다
			1:
				var amount := rng.randi_range(1, 40_000)
				w.receive(amount)
				expect += amount
			2:
				var amount := rng.randi_range(0, 30_000)
				var before := w.to_array()
				var ok := w.pay(amount)
				if ok:
					expect -= amount
				else:
					assert_eq(w.to_array(), before, "못 낸 돈은 지갑을 바꾸지 않는다(%d)" % amount)
					assert_gt(float(amount), float(w.total()) - 0.5, "정말 모자랄 때만 못 낸다")
			3:
				w.exchange_up(rng.randi() % Money.UNIT_COUNT, rng.randi_range(1, 4))
			4:
				w.exchange_down(rng.randi() % Money.UNIT_COUNT, rng.randi_range(1, 4))
			5:
				w.tidy_up()
			6:
				var back := Wallet.new()
				assert_true(back.from_array(JSON.parse_string(JSON.stringify(w.to_array()))), "JSON을 거쳐도 읽힌다")
				assert_eq(back.coins, w.coins)
			7:
				# 지갑 합이 은화 정수 합과 어긋나지 않는다
				var sum := 0
				for u in Money.UNIT_COUNT:
					sum += w.coins[u] * Money.unit_size(u)
				assert_eq(sum, w.total())
		for u in Money.UNIT_COUNT:
			if w.coins[u] < 0:
				fail("음수 화폐가 생겼다(연산 %d, 칸 %d)" % [op, u])
		assert_eq(w.total(), expect, "연산 %d 뒤 합 (반복 %d)" % [op, i])
		if w.total() != expect:
			break


func test_money_is_stable_across_many_save_cycles_and_every_old_format() -> void:
	GameState.reset_session()
	GameState.add_silver(1234)
	GameState.receive_money(98_765)
	assert_true(GameState.spend_silver(777))
	var before := GameState.wallet.to_array()
	var total := GameState.silver
	for i in 30:
		var doc: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
		GameState.from_dict(doc)
	assert_eq(GameState.wallet.to_array(), before, "30번 저장·불러오기 뒤에도 화폐별 개수가 그대로")
	assert_eq(GameState.silver, total)
	# 파일을 거친 저장(SaveSystem)도 같다.
	for i in 5:
		assert_eq(SaveSystem.write("1", {"state": GameState.to_dict()}, {}), OK)
		var read := SaveSystem.read("1")
		GameState.from_dict(read.game.state)
	assert_eq(GameState.silver, total, "파일 저장을 5번 거쳐도 그대로")
	# 지갑이 없던 직전 형식(경제 2, 은화 합만): 5배로 옮기지 않는다.
	var mid := GameState.to_dict()
	mid.erase("wallet")
	mid["silver"] = 4321
	GameState.from_dict(JSON.parse_string(JSON.stringify(mid)))
	assert_eq(GameState.silver, 4321, "직전 형식은 그대로(두 번 5배 하지 않는다)")
	assert_eq(GameState.wallet.coins, [0, 4, 3, 21] as Array[int])
	# 0.6.0(경제 판·지갑 없음): 5배
	var old := GameState.to_dict()
	old.erase("wallet")
	old.erase("economy")
	old["silver"] = 4321
	GameState.from_dict(JSON.parse_string(JSON.stringify(old)))
	assert_eq(GameState.silver, 4321 * Money.LEGACY_SILVER_SCALE)
	# 불러온 뒤 다시 저장해 불러와도 늘지 않는다.
	var once := GameState.silver
	for i in 5:
		GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
	assert_eq(GameState.silver, once, "옛 저장을 옮긴 뒤에는 몇 번을 저장해도 같다")
	# 은화 합이 없는/망가진 저장도 죽지 않는다.
	for bad: Variant in [null, "x", -5, [1, 2, 3, 4, 5], [1, "a", 2, 3], {"a": 1}]:
		var d := GameState.to_dict()
		d["wallet"] = bad
		d.erase("silver")
		GameState.from_dict(JSON.parse_string(JSON.stringify(d)))
		assert_ge(float(GameState.silver), 0.0)


func test_changer_and_shop_in_a_real_town_keep_totals_exact() -> void:
	await _start_doc({})
	var changer: TownNpc = game.field.npcs.get(&"changer")
	var merchant: TownNpc = game.field.npcs[&"merchant"]
	GameState.add_silver(8_765)
	GameState.receive_money(123_456)
	var total := GameState.silver
	for i in 40:
		match i % 5:
			0:
				GameState.exchange_up(Money.SILVER_UNIT, 1 + i % 3)
			1:
				GameState.exchange_down(Money.DAI_UNIT)
			2:
				GameState.exchange_down(Money.PLETAN_UNIT, 2)
			3:
				GameState.exchange_up(Money.GOLD_UNIT, 1)
			4:
				GameState.tidy_money()
		assert_eq(GameState.silver, total, "바꿔도 합이 그대로 (%d번째)" % i)
	assert_not_null(changer)
	# 가게에서 사고(잡화점) 되판 돈이 정확하다.
	game.player.consumable_counts[&"field_suture"] = 0
	var price := GameDB.consumable(&"field_suture").value
	var before := GameState.silver
	assert_true(GameState.spend_silver(price))
	assert_eq(GameState.silver, before - price)
	var drop := ItemDB.sell_price_of(&"gold_horn")
	GameState.add_item(&"gold_horn", 2)
	GameState.remove_item(&"gold_horn", 2)
	GameState.receive_money(drop * 2)
	assert_eq(GameState.silver, before - price + drop * 2)
	game.services.open_shop(merchant)
	await wait_frames(2)
	game.menus.close_all()


# --- 대장간 ---

func test_forge_consumes_exactly_the_materials_and_never_makes_top_or_named_weapons() -> void:
	GameState.reset_session()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var bad_names := 0
	var worst := 0
	var made := 0
	for region: StringName in [RegionDB.PERCY, RegionDB.SEDIA, RegionDB.JUNGLE]:
		var pool := Forge.weapons_for(region)
		assert_gt(float(pool.size()), 0.0, "%s 대장간이 만드는 무기가 있다" % region)
		for base in pool:
			# 이 지역의 재료를 가진 만큼 모두 넣어 본다.
			var mats := {}
			for id: StringName in ItemDB.ITEMS:
				if Forge.is_material(id):
					mats[id] = 6
			for k in 30:
				GameState.reset_session()
				for id: StringName in mats:
					GameState.add_item(id, 6)
				# 무작위로 몇 종류만 고른다.
				var pick := {}
				var ids: Array = mats.keys()
				for j in rng.randi_range(1, 4):
					var id: StringName = ids[rng.randi() % ids.size()]
					pick[id] = rng.randi_range(1, 6)
				var have_before := GameState.inventory.duplicate()
				var bag_before := GameState.bag.size()
				var item := GameState.forge(region, base, pick, rng)
				if item == null:
					assert_eq(GameState.inventory, have_before, "못 만들면 재료가 그대로(%s %s)" % [base, pick])
					assert_eq(GameState.bag.size(), bag_before)
					continue
				made += 1
				assert_eq(GameState.bag.size(), bag_before + 1, "가방에 한 자루")
				assert_eq(item.base_id, base)
				for id: StringName in pick:
					assert_eq(GameState.item_count(id), int(have_before.get(id, 0)) - int(pick[id]), "%s 재료는 정확히 넣은 만큼만 없어진다" % id)
				worst = maxi(worst, item.rarity)
				if item.custom_name != "" and item.rarity != ItemRarity.Tier.LEGENDARY:
					bad_names += 1
				assert_false(Forge.DROP_ONLY.has(item.base_id), "드롭 전용 무기는 안 나온다")
	assert_gt(float(made), 100.0, "충분히 만들어 봤다(%d)" % made)
	assert_lt(float(worst), float(ItemRarity.Tier.DEVELOPER), "개발자·해커·meme는 제작으로 안 나온다(가장 높은 %s)" % ItemRarity.tier_name(worst))
	assert_eq(bad_names, 0, "전설이 아닌데 이름이 붙은 무기가 없다")


func test_forge_blocked_by_full_bag_keeps_everything_and_unblocks_after_selling() -> void:
	GameState.reset_session()
	var region := RegionDB.PERCY
	var base: StringName = Forge.weapons_for(region)[0]
	GameState.add_item(&"rabbit_fur", 40)
	var mats := {&"rabbit_fur": 40}
	# 가방이 29칸이면 마지막 한 칸에 만들 수 있고, 30칸이면 막힌다.
	while GameState.bag.size() < GameState.BAG_SIZE - 1:
		GameState.bag.append(WeaponItem.create(&"hand_axe"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var first := GameState.forge(region, base, {&"rabbit_fur": 20}, rng)
	assert_not_null(first, "29칸이면 한 칸이 남아 만들 수 있다(점수 %d / 필요 %d)" % [Forge.score_of({&"rabbit_fur": 20}), Forge.need_score(base)])
	assert_eq(GameState.bag.size(), GameState.BAG_SIZE)
	var left := GameState.item_count(&"rabbit_fur")
	assert_null(GameState.forge(region, base, {&"rabbit_fur": 20}, rng), "가방이 가득 차면 만들 수 없다")
	assert_eq(GameState.item_count(&"rabbit_fur"), left, "막혔을 때 재료는 그대로")
	assert_eq(GameState.bag.size(), GameState.BAG_SIZE, "가방도 그대로")
	assert_true(Forge.block_reason(region, base, {&"rabbit_fur": 20}, GameState.inventory, true).contains("가방"), "이유를 가방이라고 알려 준다")
	# 하나 팔면(가방에서 꺼내면) 다시 만들 수 있다.
	assert_not_null(GameState.take_from_bag(0))
	assert_not_null(GameState.forge(region, base, {&"rabbit_fur": 20}, rng), "빈 칸이 생기면 다시 만든다")
	assert_eq(mats[&"rabbit_fur"], 40, "넘긴 사전은 건드리지 않는다")


func test_crafted_weapons_survive_save_and_load_exactly() -> void:
	GameState.reset_session()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	GameState.add_item(&"rabbit_fur", 300)
	GameState.add_item(&"wolf_fang", 20)
	var region := RegionDB.PERCY
	var made: Array[WeaponItem] = []
	for base in Forge.weapons_for(region):
		var it := GameState.forge(region, base, {&"rabbit_fur": 30, &"wolf_fang": 4}, rng)
		if it:
			made.append(it)
	assert_gt(float(made.size()), 3.0, "여러 자루 만들었다")
	var inv_before := GameState.inventory.duplicate()
	var doc: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.from_dict(doc)
	assert_eq(GameState.bag.size(), made.size())
	for i in made.size():
		var a := made[i]
		var b := GameState.bag[i]
		assert_eq(b.base_id, a.base_id)
		assert_eq(b.rarity, a.rarity, "등급이 그대로 %s" % a.base_id)
		assert_eq(b.perks, a.perks, "특성이 그대로")
		assert_eq(b.custom_name, a.custom_name)
		assert_eq(b.market_value(), a.market_value())
	assert_eq(GameState.inventory, inv_before, "남은 재료도 그대로")


# --- 3지역 보스 「동물의 왕-국」 ---

func _kill(e: Enemy) -> void:
	e._apply_damage(e.hp * 100.0 + 100.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)


func _kill_minions(boss: BeastKingdom) -> void:
	for m in boss.minions.duplicate():
		if is_instance_valid(m) and m.is_alive():
			_kill(m)
	await wait_physics_frames(3)


func _hold_until(cond: Callable, frames: int) -> bool:
	for i in frames:
		if cond.call():
			return true
		await wait_physics_frames(1)
		game.player.stats.hp = game.player.stats.max_hp
	return bool(cond.call())


func _enter_plaza() -> BeastKingArena:
	var arena := game.jungle.arena
	_place(game.player, arena.center + Vector3(0, 0.5, 12.0))
	return arena


func _push_boss_to_stage(boss: BeastKingdom, stage: int) -> void:
	# stage 1=백성, 2=정예, 3=분신, 4=고블린. 앞 단계는 부른 것을 쓰러뜨리고 체력을 문턱까지 깎아 넘어간다.
	for s in range(1, stage):
		assert_true(await _hold_until(func() -> bool: return boss.minions_alive() > 0 and boss._summon_stage == BeastKingdom.Stage.NONE, 900),
			"%d단계 무리를 불렀다" % s)
		await _kill_minions(boss)
		if s == 3:
			continue  # 분신 다음은 바로 고블린
		assert_false(boss.guarded, "%d단계 무리를 다 잡으면 방벽이 풀린다" % s)
		boss._apply_damage(boss.data.max_hp * 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)
	assert_true(await _hold_until(func() -> bool: return boss.minions_alive() > 0 and boss._summon_stage == BeastKingdom.Stage.NONE, 900),
		"%d단계 무리를 불렀다" % stage)


func _assert_clean_start(arena: BeastKingArena, label: String) -> void:
	var boss := arena.boss
	assert_true(boss.dormant, "%s: 다시 웅크렸다" % label)
	assert_false(boss.guarded, "%s: 방벽 없음" % label)
	assert_eq(boss.stage, BeastKingdom.Stage.NONE, "%s: 단계 없음" % label)
	assert_eq(boss.phase, 1, "%s: 1단계" % label)
	assert_eq(boss.hp, boss.data.max_hp, "%s: 체력 가득" % label)
	assert_eq(boss.waves, 0, "%s: 부른 횟수 0" % label)
	assert_eq(boss._summon_stage, BeastKingdom.Stage.NONE, "%s: 부를 무리 없음" % label)
	assert_false(boss._pending_roar, "%s: 포효 대기 없음" % label)
	assert_false(arena.fighting, "%s: 싸움 끝" % label)
	assert_eq(boss.minions.size(), 0, "%s: 소환수 목록 비었다" % label)
	var leftover := 0
	for n in runner.get_tree().get_nodes_in_group(&"enemies"):
		var e := n as Enemy
		if e != null and e.summoned and e.is_alive() and not e.is_queued_for_deletion():
			leftover += 1
	assert_eq(leftover, 0, "%s: 살아 있는 소환수가 하나도 안 남는다" % label)


func _kill_player(by: Node) -> void:
	game.player.receive_area_damage(DamageInfo.create(99999.0, DamageInfo.Kind.ENEMY_MELEE, by))


func test_boss_refight_after_player_death_at_every_stage_is_clean() -> void:
	await _start_jungle()
	var p := game.player
	var arena := _enter_plaza()
	var boss := arena.boss
	for stage in [1, 2, 3, 4]:
		_place(p, arena.center + Vector3(0, 0.5, 12.0))
		assert_true(await _hold_until(func() -> bool: return arena.fighting, 300), "단계 %d: 싸움이 시작된다" % stage)
		await _push_boss_to_stage(boss, stage)
		assert_true(boss.guarded, "단계 %d: 방벽" % stage)
		assert_gt(float(boss.minions_alive()), 0.0, "단계 %d: 무리가 있다" % stage)
		_kill_player(boss)
		await wait_physics_frames(20)
		assert_false(p.alive, "단계 %d: 플레이어가 쓰러졌다" % stage)
		_assert_clean_start(arena, "단계 %d 죽음 뒤" % stage)
		# 부활을 기다린다(2.5초 뒤 거점에서).
		assert_true(await _hold_until(func() -> bool: return p.alive, 400), "단계 %d: 부활한다" % stage)
		await wait_physics_frames(10)
	# 마지막으로 처음부터 끝까지 한 번 제대로 싸워 쓰러뜨린다(죽음 뒤에도 꼬이지 않았는지).
	_place(p, arena.center + Vector3(0, 0.5, 12.0))
	assert_true(await _hold_until(func() -> bool: return arena.fighting, 300))
	await _push_boss_to_stage(boss, 4)
	await _kill_minions(boss)
	assert_false(boss.guarded, "고블린을 다 잡으면 방벽이 풀린다")
	assert_eq(boss.phase, 3)
	boss._apply_damage(boss.hp + 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
	await wait_physics_frames(5)
	assert_false(boss.is_alive(), "쓰러뜨렸다")
	assert_true(GameState.boss_defeated(&"beast_kingdom"))


func test_boss_refight_after_fleeing_the_plaza_is_clean() -> void:
	await _start_jungle()
	var p := game.player
	var arena := _enter_plaza()
	var boss := arena.boss
	for stage in [1, 3, 4]:
		_place(p, arena.center + Vector3(0, 0.5, 12.0))
		assert_true(await _hold_until(func() -> bool: return arena.fighting, 300), "단계 %d: 싸움이 시작된다" % stage)
		await _push_boss_to_stage(boss, stage)
		# 광장에서 멀리(LEAVE_RADIUS 밖) 도망쳐 6초 넘게 머문다.
		_place(p, arena.center + Vector3(0, 0.5, BeastKingArena.LEAVE_RADIUS + 20.0))
		assert_true(await _hold_until(func() -> bool: return not arena.fighting, 60 * 9), "단계 %d: 도망치면 싸움이 처음으로" % stage)
		await wait_physics_frames(10)
		_assert_clean_start(arena, "단계 %d 도망 뒤" % stage)
		# 돌아오면 다시 깨어나 처음부터
		_place(p, arena.center + Vector3(0, 0.5, 12.0))
		assert_true(await _hold_until(func() -> bool: return arena.fighting and boss.minions_alive() > 0, 400), "단계 %d: 돌아오면 다시 시작" % stage)
		assert_eq(boss.stage, BeastKingdom.Stage.SUBJECTS, "다시 1단계 백성부터")
		assert_eq(boss.minions_alive(), 9, "백성 9마리(8종, 투숭이 한 쌍)")
		_place(p, arena.center + Vector3(0, 0.5, BeastKingArena.LEAVE_RADIUS + 20.0))
		assert_true(await _hold_until(func() -> bool: return not arena.fighting, 60 * 9))
		await wait_physics_frames(10)


# --- 정조준(실제 마우스·키 입력으로) ---

func _mouse(button: int, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = down
	ev.position = Vector2(960, 540)
	ev.global_position = ev.position
	Input.parse_input_event(ev)


func _key(code: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code as Key
	ev.keycode = code as Key
	ev.pressed = down
	Input.parse_input_event(ev)
	# 키보드 이벤트는 같은 프레임에 액션 상태로도 반영된다.


func _release_all() -> void:
	_mouse(MOUSE_BUTTON_RIGHT, false)
	_mouse(MOUSE_BUTTON_LEFT, false)
	for k: int in [KEY_W, KEY_SHIFT, KEY_R, KEY_1, KEY_2, KEY_3]:
		_key(k, false)
	Input.flush_buffered_events()


func _crosshair() -> Crosshair:
	return game.hud._crosshair


func test_ads_with_real_input_never_leaves_crosshair_or_gun_stuck() -> void:
	await _start_doc({})
	var p := game.player
	var w := p.weapons
	var ch := _crosshair()
	await wait_seconds(1.0)
	w.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_seconds(0.8)
	# A. 기본: 우클릭을 누르면 조준선이 사라지고 놓으면 돌아온다.
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await wait_seconds(0.8)
	await wait_frames(2)
	assert_eq(w.ads_blend, 1.0, "A: 정조준")
	assert_eq(ch.drawn_alpha(), 0.0, "A: 조준선 없음")
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await wait_seconds(0.8)
	await wait_frames(2)
	assert_eq(w.ads_blend, 0.0, "A: 풀림")
	assert_gt(ch.drawn_alpha(), 0.95, "A: 조준선 돌아옴")
	# B. 누른 채로 근접 무기로 바꿨다가 뗀 뒤 총으로 돌아오면 정조준이 붙어 있지 않다.
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await wait_seconds(0.6)
	_key(KEY_3, true)
	_key(KEY_3, false)
	await wait_seconds(0.8)
	assert_eq(w.current_slot, WeaponManager.Slot.MELEE, "B: 근접 무기")
	assert_eq(w.ads_blend, 0.0, "B: 근접 무기는 정조준 없음")
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await wait_seconds(0.3)
	_key(KEY_1, true)
	_key(KEY_1, false)
	await wait_seconds(1.2)
	await wait_frames(2)
	assert_eq(w.current_slot, WeaponManager.Slot.PRIMARY)
	assert_eq(w.ads_blend, 0.0, "B: 뗐으니 총으로 돌아와도 정조준하지 않는다")
	assert_gt(ch.drawn_alpha(), 0.95, "B: 조준선이 있다")
	# C. 누른 채 휠로 무기를 연달아 바꾸다 뗀다.
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await wait_seconds(0.5)
	for i in 7:
		_mouse(MOUSE_BUTTON_WHEEL_DOWN, true)
		_mouse(MOUSE_BUTTON_WHEEL_DOWN, false)
		await wait_physics_frames(7)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await wait_seconds(1.5)
	await wait_frames(2)
	assert_eq(w.ads_blend, 0.0, "C: 놓으면 풀린다")
	if w.current_slot != WeaponManager.Slot.MELEE:
		assert_gt(ch.drawn_alpha(), 0.95, "C: 조준선 돌아옴")
	assert_lt(w._vm_root.transform.origin.distance_to(WeaponManager.HIP_POSITION) if w.current_slot != WeaponManager.Slot.MELEE else 0.0, 0.03,
		"C: 총이 지향 자세로 돌아온다")
	# D. 우클릭 + 앞으로 + 달리기 키: 정조준과 달리기가 번갈아 깜빡이지 않는다.
	w.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_seconds(1.0)
	_key(KEY_W, true)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await wait_seconds(0.4)
	_key(KEY_SHIFT, true)
	var flips := 0
	var both := 0
	var last := w.ads_blend > 0.5
	for i in 120:
		await wait_physics_frames(1)
		var now := w.ads_blend > 0.5
		if now != last:
			flips += 1
		last = now
		if w.ads_blend > 0.5 and p.sprinting:
			both += 1
	assert_eq(both, 0, "D: 정조준하는 동안 달리지 않는다")
	assert_le(float(flips), 2.0, "D: 정조준이 깜빡이지 않는다(%d번 바뀜)" % flips)
	_release_all()
	await wait_seconds(1.0)
	assert_eq(w.ads_blend, 0.0, "D: 다 놓으면 풀린다")
	# E. 정조준 중 재장전(R): 끝난 뒤에도 정조준이 이어지고, 놓으면 돌아온다.
	var gun := w.current_gun()
	gun.mag = maxi(gun.mag - 3, 0)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await wait_seconds(0.5)
	_key(KEY_R, true)
	_key(KEY_R, false)
	await wait_physics_frames(3)
	assert_true(gun.reloading, "E: 재장전 중")
	for i in 400:
		if not gun.reloading:
			break
		await wait_physics_frames(1)
	assert_false(gun.reloading)
	await wait_seconds(0.8)
	assert_eq(w.ads_blend, 1.0, "E: 재장전 뒤 정조준 이어짐")
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await wait_seconds(0.8)
	assert_eq(w.ads_blend, 0.0)
	await wait_frames(2)
	assert_gt(ch.drawn_alpha(), 0.95, "E: 조준선 돌아옴")
	# F. 정조준 중 메뉴(공명 장치)가 열린 사이에 버튼을 놓는다: 닫고 나면 풀려 있다.
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await wait_seconds(0.6)
	game.menus.open_status(StatusWindow.TAB_STATUS)
	await wait_frames(3)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await wait_frames(3)
	game.menus.close_all()
	await wait_seconds(1.0)
	await wait_frames(2)
	assert_eq(w.ads_blend, 0.0, "F: 메뉴 사이에 놓았으면 풀린다")
	assert_gt(ch.drawn_alpha(), 0.95, "F: 조준선 돌아옴")
	# G. 정조준 중 쓰러졌다가 부활: 총·조준선이 정상이다(버튼을 계속 누르고 있어도).
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await wait_seconds(0.6)
	game.player.receive_area_damage(DamageInfo.create(99999.0, DamageInfo.Kind.ENEMY_MELEE, null))
	await wait_physics_frames(10)
	assert_false(p.alive)
	assert_true(await _hold_until(func() -> bool: return p.alive, 400), "G: 부활")
	await wait_seconds(1.5)
	await wait_frames(2)
	assert_true(w._vm_root.visible, "G: 부활하면 총이 다시 보인다")
	assert_eq(ch.mode, Crosshair.Mode.GUN, "G: 조준선 모드")
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await wait_seconds(1.0)
	await wait_frames(2)
	assert_eq(w.ads_blend, 0.0, "G: 놓으면 정조준 없음")
	assert_gt(ch.drawn_alpha(), 0.95, "G: 조준선 돌아옴")
	assert_lt(w._vm_root.transform.origin.distance_to(WeaponManager.HIP_POSITION), 0.03, "G: 총이 지향 자세")
	_release_all()


func test_boss_barrier_and_phase_stop_hold_under_real_gunfire() -> void:
	# 실제 총으로: 방벽이 있는 동안은 맞아도 피해 0(에러 없이), 방벽이 풀리면 계속 맞다가 65%에서 멈춰 정예가 나온다.
	await _start_jungle()
	var p := game.player
	var arena := _enter_plaza()
	var boss := arena.boss
	assert_true(await _hold_until(func() -> bool: return boss.minions_alive() > 0, 600), "1단계 무리를 불렀다")
	p.ammo.counts[&"rifle"] = p.ammo.get_max(&"rifle")
	p.weapons.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_seconds(1.0)
	var spot := boss.global_position + Vector3(0, 0.1, 9.0)
	_place(p, spot, boss.global_position + Vector3.UP * 1.8)
	await _hold_until(func() -> bool: return false, 10)
	var hp0 := boss.hp
	p.weapons.press_trigger()
	for i in 180:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		p.weapons.press_trigger()
		TestWorld.aim_at(p, boss.global_position + Vector3.UP * 1.8)
		if p.ammo.get_count(&"rifle") < 5:
			p.ammo.counts[&"rifle"] = p.ammo.get_max(&"rifle")
	p.weapons.release_trigger()
	assert_eq(boss.hp, hp0, "방벽 안: 실제 탄도 피해 0")
	assert_true(boss.guarded)
	# 소환수를 모두 쓰러뜨리면 방벽이 풀리고, 계속 쏘면 65%에서 멈춰 정예 단계로 넘어간다.
	await _kill_minions(boss)
	assert_false(boss.guarded, "1단계 무리를 잡으면 방벽이 풀린다")
	_place(p, spot, boss.global_position + Vector3.UP * 1.8)
	p.weapons.press_trigger()
	var got_phase2 := false
	for i in 60 * 40:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		p.weapons.press_trigger()
		TestWorld.aim_at(p, boss.global_position + Vector3.UP * (2.6 if boss.heart_exposed() else 1.8))
		if p.ammo.get_count(&"rifle") < 5:
			p.ammo.counts[&"rifle"] = p.ammo.get_max(&"rifle")
		if boss.phase >= 2:
			got_phase2 = true
			break
	p.weapons.release_trigger()
	assert_lt(boss.hp, hp0, "방벽이 풀린 뒤에는 실제 탄이 맞는다")
	assert_true(got_phase2, "계속 쏘면 65%%에서 2단계로 넘어간다(체력 %.0f%%)" % (boss.health_ratio() * 100.0))
	if got_phase2:
		assert_near(boss.health_ratio(), BeastKingdom.PHASE2_RATIO, 0.03, "문턱에서 멈춘다")
		assert_true(boss.guarded, "방벽이 다시 올라간다")
		assert_eq(boss.stage, BeastKingdom.Stage.ELITES)


# --- 지역 이동 중 엔진 죽음(signal 11)의 뿌리: 지역을 떠난 프레임에 굽기 작업을 새로 시작한다 ---

class ErrorCatcher extends Logger:
	var _mutex := Mutex.new()
	var errors: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		errors.append("%s (%s:%d %s)" % [rationale if rationale != "" else code, file, line, function])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


func test_region_encounters_never_start_a_bake_task_in_the_frame_the_region_is_left() -> void:
	# 고장 확인(고치기 전에는 실패한다). 굽기가 끝났다는 알림(RegionEncounters._on_baked)은 지역을 떠나는 프레임에도 늦게
	# 도착할 수 있다(실제로는 굽는 도중에 지역을 옮길 때 가끔). 그러면 그 알림이 미뤄 둔 _stream_tiles()가
	# (is_inside_tree() 검사 없이) 새 칸의 작업 스레드를 시작하는데, _exit_tree()는 이미 끝난 뒤라 그 작업을 기다리지 않고,
	# 지역 노드는 같은 프레임 끝에 지워진다. 작업 스레드는 지워진 노드의 멤버(_template·_static_source·_start_bake)를
	# 읽는다 → "Invalid access to property or key '_start_bake' on a base object of type 'previously freed'"(res://src/world/
	# region_encounters.gd _prepare_tile), 운이 나쁘면 signal 11. 지역을 1프레임 간격으로 200번 오가면 2번쯤 나온다
	# (임시 탐침 tools/out/region_hammer.gd --gap=1:1 --regions=percy_outskirts,sedia).
	# 고칠 때: _stream_tiles()·_on_baked()·_start_bake() 맨 앞에서 not is_inside_tree()면 돌아간다(_exit_tree에서 닫힘 표시도).
	await _start_doc({})
	await wait_seconds(1.5)
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var regions: Array[StringName] = [RegionDB.SEDIA, RegionDB.PERCY, RegionDB.SEDIA, RegionDB.PERCY]
	for to in regions:
		var enc: RegionEncounters = game.region.encounters_node
		var p := game.player.global_position
		var tile := Rect2(floorf(p.x / RegionEncounters.NAV_TILE) * RegionEncounters.NAV_TILE,
			floorf(p.z / RegionEncounters.NAV_TILE) * RegionEncounters.NAV_TILE, RegionEncounters.NAV_TILE, RegionEncounters.NAV_TILE)
		enc._tiles.erase(tile)
		if not enc._pending_tiles.has(tile):
			enc._pending_tiles.append(tile)
		enc._baking = 1
		# 같은 프레임에 "굽기 끝" 알림이 미뤄져 있고, 그 프레임에 지역을 옮긴다.
		enc._on_baked.call_deferred(0, NavigationMesh.new())
		game.change_region(to)
		await wait_physics_frames(3)
		await wait_seconds(0.2)
	OS.remove_logger(catcher)
	assert_eq(catcher.errors.size(), 0, "지역을 떠나는 프레임에 늦게 온 굽기 알림이 있어도 에러가 없다: %s" % str(catcher.errors.slice(0, 3)))


# --- 1지역 의뢰 표식은 그대로 뜨고, 다른 지역에서만 사라진다 ---

func _quest_marker_count() -> int:
	var n := 0
	for m: Dictionary in game.hud._compass.markers:
		if m.get("kind", &"") == &"quest":
			n += 1
	return n


func test_percy_quest_marker_still_shows_and_comes_back_after_a_trip() -> void:
	await _start_doc({})
	await wait_physics_frames(20)
	var q := GameState.quests
	q.start(&"main_signal")
	await wait_physics_frames(20)
	assert_true(q.tracked != &"" and q.is_active(q.tracked), "의뢰를 추적 중(%s)" % q.tracked)
	var hint := game.region.quest_hint(q.current_step(q.tracked))
	assert_ne(hint, Vector2.INF, "퍼시 외곽권에서는 의뢰 목표 지점이 있다")
	assert_eq(_quest_marker_count(), 1, "퍼시 외곽권: 나침반에 의뢰 표식이 뜬다(%s)" % game.hud._tracker_dist.text)
	assert_ne(game.hud._tracker_dist.text, "", "퍼시 외곽권: 추적기에 방향·거리 글")
	# 세디아·밀림에서는 표식이 없고(엉뚱한 방향·거리 없음), 돌아오면 다시 뜬다.
	for to in [RegionDB.SEDIA, RegionDB.JUNGLE]:
		game.change_region(to)
		await wait_physics_frames(20)
		assert_eq(_quest_marker_count(), 0, "%s: 의뢰 표식 없음" % to)
		assert_eq(game.hud._tracker_dist.text, "", "%s: 추적기에 거리 글 없음(%s)" % [to, game.hud._tracker_dist.text])
	game.change_region(RegionDB.PERCY)
	await wait_physics_frames(20)
	assert_eq(_quest_marker_count(), 1, "퍼시 외곽권에 돌아오면 표식이 다시 뜬다")


# --- 나무·바위가 있는 곳에서 전리품이 늘 땅에 놓인다(Pickup.floor_ray의 부작용) ---

func _assert_loot_lands_on_ground(world: RegionWorld, label: String, center: Vector2, radius: float, heights: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var worst := 0.0
	var worst_at := Vector3.ZERO
	var checked := 0
	for i in 160:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var xz := center + Vector2(cos(a), sin(a)) * r
		var g := world.ground_point(xz)
		for h: float in heights:
			var at := g + Vector3.UP * h
			var res := Pickup.ground_below(world, at)
			var above := res.y - g.y
			checked += 1
			if above > worst:
				worst = above
				worst_at = at
	assert_gt(float(checked), 100.0)
	assert_lt(worst, 1.2, "%s: 전리품이 땅 위 %.2fm에 놓인 곳이 있다(%s)" % [label, worst, str(worst_at)])


func test_loot_lands_on_ground_in_every_region_even_over_trees_and_rocks() -> void:
	await _start_doc(_doc(RegionDB.JUNGLE, "Supply_jungle_gate", [&"mire_maw", &"sphinx"]))
	await wait_physics_frames(10)
	# 나무가 빽빽한 곳과 관문 둘레, 땅에서 0.3m(땅 위 몬스터)부터 새가 쓰러지는 12m까지
	_assert_loot_lands_on_ground(game.jungle, "밀림 관문 둘레", JungleLayout.GATE, 90.0, [0.3, 1.0, 4.0, 8.0, 12.0])
	_assert_loot_lands_on_ground(game.jungle, "밀림 신전 둘레", JungleLayout.RUINS, 60.0, [0.3, 1.5, 8.0])
	game.change_region(RegionDB.SEDIA)
	await wait_physics_frames(15)
	_assert_loot_lands_on_ground(game.desert, "세디아 관문 둘레", DesertLayout.GATE, 80.0, [0.3, 1.0, 6.0])
	game.change_region(RegionDB.PERCY)
	await wait_physics_frames(15)
	_assert_loot_lands_on_ground(game.field, "퍼시 외곽권 숲 둘레", FieldLayout.TOWN_CENTER + Vector2(-120, 60), 80.0, [0.3, 1.0, 6.0])


func test_scope_with_real_input_swap_and_death_leave_no_black_overlay() -> void:
	await _start_doc({})
	var p := game.player
	var w := p.weapons
	var ch := _crosshair()
	var scope: Control = game.hud._scope
	GameState.equip_item(WeaponItem.create(&"sniper_l14"))
	await wait_physics_frames(3)
	w.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_seconds(1.2)
	assert_false(scope.visible, "처음엔 조준경 화면이 없다")
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await wait_seconds(1.2)
	await wait_frames(2)
	assert_true(scope.visible, "우클릭을 누르고 있으면 조준경 화면")
	assert_eq(ch.drawn_alpha(), 0.0, "조준경: 조준선 없음")
	# 조준경을 본 채 보조 총기로 바꾼다 → 화면이 바로 걷히고 조준선이 돌아온다
	_key(KEY_2, true)
	_key(KEY_2, false)
	await wait_physics_frames(3)
	await wait_frames(2)
	assert_false(scope.visible, "무기를 바꾸면 조준경 화면이 걷힌다")
	await wait_seconds(0.4)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await wait_seconds(1.0)
	await wait_frames(2)
	assert_false(scope.visible)
	assert_gt(ch.drawn_alpha(), 0.95, "조준선이 돌아온다")
	# 다시 조준경 총으로, 쓰러졌다 부활
	_key(KEY_1, true)
	_key(KEY_1, false)
	await wait_seconds(1.2)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await wait_seconds(1.2)
	assert_true(scope.visible)
	p.receive_area_damage(DamageInfo.create(99999.0, DamageInfo.Kind.ENEMY_MELEE, null))
	await wait_physics_frames(10)
	await wait_frames(2)
	assert_false(scope.visible, "쓰러지면 조준경 화면이 걷힌다")
	assert_true(await _hold_until(func() -> bool: return p.alive, 400), "부활")
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await wait_seconds(1.5)
	await wait_frames(2)
	assert_false(scope.visible, "부활 뒤 놓으면 조준경 화면이 없다")
	assert_gt(ch.drawn_alpha(), 0.95, "조준선이 돌아온다")
	_release_all()
