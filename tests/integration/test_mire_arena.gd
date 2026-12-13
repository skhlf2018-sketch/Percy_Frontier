extends TestCase
## 필드의 보스 전장 늪턱 구렁: 가운데에 잠든 보스, 들어서면 깨어나 싸움이 시작되고(보스 체력바),
## 떠나거나 쓰러지면 처음으로 돌아간다. 쓰러뜨린 기록이 있으면 다시 나타나지 않는다.

const GAME := preload("res://src/main/game.tscn")

var game: Game


func before_each() -> void:
	Settings.load_settings("user://test_mire_arena.cfg")
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	runner.add_child(game)
	await wait_physics_frames(4)


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	await wait_frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_mire_arena.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _put_player(at: Vector2) -> void:
	var p := game.player
	p.global_position = game.field.terrain.point_at(at) + Vector3.UP * 0.2
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func test_arena_has_sleeping_boss_no_pillars_and_rest_point() -> void:
	var arena := game.field.mire_arena
	assert_not_null(arena)
	assert_true(arena.is_boss_alive(), "보스가 있다")
	assert_true(arena.boss.dormant, "진흙 속에 잠들어 있다")
	# 사장님 결정(2026-12): 보스방에 기둥이 없다(돌기둥 넷을 없앴다).
	assert_eq(arena.pillars.size(), 0, "싸움터에 돌기둥이 없다")
	assert_null(arena.find_child("PillarColliders", true, false), "돌기둥 충돌체도 없다")
	assert_null(arena.find_child("Pillar0", true, false), "돌기둥 모양도 없다")
	var floor_h := game.field.terrain.height_at(FieldLayout.MAW_CENTER.x, FieldLayout.MAW_CENTER.y)
	assert_lt(floor_h, FieldLayout.WATER_LEVEL, "구렁 바닥에 물이 고여 있다")
	var sp := game.field.supply_point_by_name("Supply_maw")
	assert_not_null(sp, "보스전 직전 거점")
	var d := Vector2(sp.global_position.x, sp.global_position.z).distance_to(FieldLayout.MAW_CENTER)
	assert_gt(d, MireArena.FIGHT_RADIUS, "거점은 싸움터 밖에 있다")
	assert_eq(game.field.area_at(FieldLayout.MAW_CENTER), &"maw_hollow")


func test_entering_starts_fight_and_leaving_resets() -> void:
	var arena := game.field.mire_arena
	var started := [false]
	arena.fight_started.connect(func() -> void: started[0] = true)
	_put_player(FieldLayout.MAW_CENTER + Vector2(10, -8))
	for i in 30:
		await wait_physics_frames(1)
	assert_true(started[0], "구렁 안으로 들어서면 싸움이 시작된다")
	assert_false(arena.boss.dormant)
	assert_true(arena.shows_boss_bar(), "보스 체력바")
	await wait_frames(2)
	assert_true(game.hud._boss_bar.visible, "HUD에 보스 체력바가 보인다")
	arena.boss._apply_damage(arena.boss.data.max_hp * 0.3, null, Hurtbox.Zone.NORMAL)
	_put_player(FieldLayout.MAW_CENTER + Vector2(70, -30))
	for i in int((MireArena.LEAVE_TIME + 1.5) * 60.0):
		await wait_physics_frames(1)
		if not arena.fighting:
			break
	assert_false(arena.fighting, "멀리 떠나면 싸움이 처음으로 돌아간다")
	assert_true(arena.boss.dormant)
	assert_eq(arena.boss.hp, arena.boss.data.max_hp, "체력이 모두 돌아온다")


func test_player_death_resets_fight() -> void:
	var arena := game.field.mire_arena
	_put_player(FieldLayout.MAW_CENTER + Vector2(10, -8))
	for i in 30:
		await wait_physics_frames(1)
	assert_true(arena.fighting)
	game.player.stats.take_damage(99999.0)
	for i in 20:
		await wait_physics_frames(1)
	assert_false(arena.fighting, "쓰러지면 싸움이 처음으로 돌아간다")
	assert_true(arena.boss.dormant)


func test_defeated_boss_does_not_return() -> void:
	# 보스를 쓰러뜨린 저장을 불러온다.
	GameState.record_boss(&"mire_maw", "defeated")
	var doc := {"game": {"state": GameState.to_dict()}}
	game.queue_free()
	await wait_frames(2)
	game = GAME.instantiate()
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)
	assert_false(game.field.mire_arena.is_boss_alive(), "쓰러뜨린 보스는 다시 나타나지 않는다")
	assert_not_null(game.field.supply_point_by_name("Supply_maw"), "거점은 남는다")


func _loot_pickups() -> Array[WeaponPickup]:
	var out: Array[WeaponPickup] = []
	for n in runner.get_tree().root.find_children("*", "WeaponPickup", true, false):
		var pk := n as WeaponPickup
		if pk and not pk.is_queued_for_deletion() and pk.boss_loot == &"mire_maw":
			out.append(pk)
	return out


## 시험 실행기에서는 바닥의 무기가 게임 밖(실행기 장면)에 붙으므로, 게임을 다시 띄우기 전에 치운다.
func _clear_pickups() -> void:
	for n in runner.get_tree().root.find_children("*", "WeaponPickup", true, false):
		n.free()


func test_first_kill_drops_maw_awl_and_it_waits_until_picked() -> void:
	var arena := game.field.mire_arena
	var boss := arena.boss
	assert_not_null(boss)
	arena._on_boss_died(boss)
	await wait_physics_frames(2)
	var loot := _loot_pickups()
	assert_eq(loot.size(), 1, "보스가 「늪턱의 송곳」을 떨어뜨린다")
	if loot.is_empty():
		return
	assert_eq(loot[0].item.display_name(), "늪턱의 송곳")
	assert_lt(Vector2(loot[0].global_position.x - boss.global_position.x, loot[0].global_position.z - boss.global_position.z).length(),
		2.0, "쓰러진 자리에 떨어진다")
	assert_true(GameState.boss_loot_pending(&"mire_maw"), "아직 줍지 않았다")
	# 줍지 않고 저장했다가 불러오면 구렁 가운데에 다시 놓여 있다.
	var doc := {"game": {"state": GameState.to_dict()}}
	game.queue_free()
	_clear_pickups()
	await wait_frames(2)
	game = GAME.instantiate()
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)
	loot = _loot_pickups()
	assert_eq(loot.size(), 1, "줍지 않은 보스 무기는 사라지지 않는다")
	if loot.is_empty():
		return
	assert_true(loot[0].get_prompt(game.player).contains("가방으로"), "주우면 가방으로")
	loot[0].interact(game.player)
	await wait_physics_frames(2)
	assert_eq(GameState.bag.size(), 1)
	assert_eq(GameState.bag[0].display_name(), "늪턱의 송곳", "가방에 들어간다")
	assert_false(GameState.boss_loot_pending(&"mire_maw"), "주우면 기록이 지워진다")
	# 주운 뒤 저장하면 다시 놓이지 않는다.
	doc = {"game": {"state": GameState.to_dict()}}
	game.queue_free()
	_clear_pickups()
	await wait_frames(2)
	game = GAME.instantiate()
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)
	assert_eq(_loot_pickups().size(), 0, "주운 보스 무기는 다시 놓이지 않는다")


func test_old_save_with_defeated_boss_gets_maw_awl_once() -> void:
	# 전리품 제작 시절 저장: 보스는 쓰러뜨렸지만 loot 기록이 없다.
	var state := GameState.to_dict()
	state["bosses"] = {"mire_maw": {"seen": true, "defeated": true, "attempts": 2}}
	GameState.from_dict(state)
	assert_true(GameState.boss_loot_pending(&"mire_maw"), "송곳을 아직 못 받은 예전 저장은 한 번 놓아 준다")
	GameState.equip_item(WeaponDrops.boss_first_kill(&"mire_maw"))
	state["equipped"] = GameState.to_dict()["equipped"]
	GameState.from_dict(state)
	assert_false(GameState.boss_loot_pending(&"mire_maw"), "이미 송곳을 가진 예전 저장은 놓지 않는다")
