extends TestCase
## 식시티 QA 3(주임): 고추장 무기를 주운 뒤 유령이 가져가기 전에(약 2.3초) 가방을 열어 손에 들거나 창고에 맡겨도
## 무기 칸이 비지 않고 오류 없이 끝나는지.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_sik_qa3"
const FIVE: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_sik_qa3.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_sik_qa3.cfg"))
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


func _start() -> void:
	var doc := preload("res://tests/integration/test_city.gd").doc_with(FIVE.duplicate(), RegionDB.SIKCITY, "Supply_altar_front")
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	# 고인돌 제단은 Lv 120부터 열린다(사장님 결정).
	GameState.progress.level = maxi(GameState.progress.level, GochujangArena.MIN_LEVEL)
	await wait_physics_frames(6)


func _hold_until(cond: Callable, frames: int, keep_at := Vector3.INF) -> bool:
	for i in frames:
		if cond.call():
			return true
		await wait_physics_frames(1)
		if game.player.alive:
			game.player.stats.hp = game.player.stats.max_hp
		if keep_at != Vector3.INF and game.player.global_position.distance_to(keep_at) > 3.0:
			game.player.global_position = keep_at
			game.player.velocity = Vector3.ZERO
	return bool(cond.call())


func _pick_up_lure() -> void:
	var arena := game.sikcity.arena
	var spot := arena.center + Vector3(0, 0.3, 20.0)
	game.player.global_position = spot
	await _hold_until(func() -> bool: return arena.fighting, 120, spot)
	var chief := arena.chief
	chief.feast_started = true
	chief._apply_damage(chief.data.max_hp * 2.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)
	await wait_physics_frames(2)
	arena.lure.interact(game.player)
	assert_true(game.is_story_playing())


func _finish_story() -> void:
	var ok := await _hold_until(func() -> bool: return game.sikdeep != null, 600)
	assert_true(ok, "아래로 떨어진다")
	ok = await _hold_until(func() -> bool: return not game.is_story_playing(), 300)
	assert_true(ok, "연출이 끝난다")


func _check_loadout_ok(why: String) -> void:
	for slot in [WeaponItem.Slot.PRIMARY, WeaponItem.Slot.SECONDARY, WeaponItem.Slot.MELEE]:
		assert_not_null(GameState.equipped_item(slot), "%s: 무기 칸 %d이 비지 않는다" % [why, slot])
	var w := game.player.weapons
	assert_not_null(w.primary_item, "%s: 플레이어 주무기" % why)
	assert_not_null(w.secondary_item, "%s: 플레이어 보조 총기" % why)
	assert_not_null(w.melee_item, "%s: 플레이어 근접 무기" % why)
	assert_false(GameState.owns_named(SikDrops.lure_name()), "%s: 고추장 무기는 어디에도 없다" % why)


## 줍고 곧바로(유령이 오기 전에) 가방에서 손에 든다.
func test_equipping_the_lure_before_the_ghost_takes_it() -> void:
	await _start()
	await _pick_up_lure()
	var lure: WeaponItem = null
	for it in GameState.bag:
		if GochuGhostFall.is_lure(it):
			lure = it
	assert_not_null(lure, "가방에 들어와 있다")
	var before := GameState.equipped_item(lure.slot())
	assert_true(GameState.equip_from_bag(GameState.bag.find(lure)), "가방에서 손에 든다")
	assert_eq(GameState.equipped_item(lure.slot()), lure, "손에 들었다")
	await _finish_story()
	_check_loadout_ok("손에 든 채")
	assert_eq(GameState.equipped_item(lure.slot()), before, "유령이 가져가면 그 칸은 원래 들던 무기로 돌아온다")
	assert_false(GameState.bag.has(before), "되돌린 무기는 가방에 남지 않는다(한 자루뿐)")
	assert_eq(game.player.weapons.primary_item if lure.slot() == WeaponItem.Slot.PRIMARY else before, before)


## 줍고 곧바로 가방의 고추장 무기를 바닥에 버린다(버리기).
func test_dropping_the_lure_before_the_ghost_takes_it() -> void:
	await _start()
	await _pick_up_lure()
	var idx := -1
	for i in GameState.bag.size():
		if GochuGhostFall.is_lure(GameState.bag[i]):
			idx = i
	assert_gt(idx, -1)
	var it := GameState.take_from_bag(idx)
	assert_not_null(it)
	await _finish_story()
	_check_loadout_ok("버린 뒤")


## 고~추장의 고추장에 불이 붙은 채(체력이 거의 없다) 무기를 주워도 연출 중에 불에 타 죽지 않는다(연출 중에는 다치지 않는다).
func test_burning_player_does_not_die_during_the_fall() -> void:
	await _start()
	await _pick_up_lure()
	game.player.stats.hp = 5.0
	game.player.status.add_buildup(StatusEffects.Type.BURN, 500.0)
	assert_true(game.player.status.is_active(StatusEffects.Type.BURN), "불이 붙었다")
	var died := false
	for i in 60 * 6:
		await wait_physics_frames(1)
		if not game.player.alive:
			died = true
			break
		if game.sikdeep != null and not game.is_story_playing():
			break
		# 연출 중에는 체력을 되채우지 않는다(불에 닿은 그대로).
	print("[QA3] 불붙은 채 연출: 죽음 ", died, " HP ", game.player.stats.hp, " 지역 ", game.region.region_id())
	assert_false(died, "연출 중에는 불·독 같은 지속 피해로도 죽지 않는다")
	await _finish_story()
	assert_true(game.player.alive)


## 둥지 앞 거점에서 쉬고 둥지에서 쓰러지면 둥지 앞에서 다시 시작한다(둥지 안이 아니다). 초~고추장은 처음으로 돌아가고 문이 열린다.
func test_rest_at_den_front_then_die_in_den_respawns_outside() -> void:
	var doc := preload("res://tests/integration/test_city.gd").doc_with(FIVE.duplicate(), RegionDB.SIK_DEEP, "Supply_deep_landing")
	(doc.game.state as Dictionary)["story"] = ["gochu_ghost_seen"]
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	# 고인돌 제단은 Lv 120부터 열린다(사장님 결정).
	GameState.progress.level = maxi(GameState.progress.level, GochujangArena.MIN_LEVEL)
	await wait_physics_frames(6)
	var deep := game.sikdeep
	assert_eq(game.checkpoint_point, deep.landing_supply)
	# 둥지 앞 거점으로 걸어와 쉰다(여기서는 자리를 옮긴다)
	game.player.global_position = deep.den_supply.global_position + Vector3(0, 0.3, 2.0)
	game.player.velocity = Vector3.ZERO
	await wait_physics_frames(6)
	game.rest_at(game.player, deep.den_supply)
	assert_eq(game.checkpoint_point, deep.den_supply, "둥지 앞이 부활 지점")
	# 둥지에 들어가 싸움을 시작한다
	var arena := deep.arena
	var spot := arena.center + Vector3(0, 0.3, 12.0)
	game.player.global_position = spot
	await _hold_until(func() -> bool: return arena.fighting, 120, spot)
	assert_true(arena.fighting)
	assert_true(arena.is_gate_locked())
	game.player.stats.take_damage(99999.0)
	await wait_seconds(Game.RESPAWN_DELAY + 0.8)
	assert_true(game.player.alive, "다시 살아났다")
	assert_false(arena.fighting)
	assert_false(arena.is_gate_locked(), "문이 열렸다")
	assert_lt(game.player.global_position.distance_to(deep.den_supply.global_position), 6.0, "둥지 앞에서 다시 시작")
	assert_false(arena.contains(game.player.global_position), "둥지 안이 아니다")
	assert_near(arena.boss.health_ratio(), 1.0, 0.0001, "초~고추장 체력 가득")
	assert_eq(game.region.region_id(), RegionDB.SIK_DEEP)
