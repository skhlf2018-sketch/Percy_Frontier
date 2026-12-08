extends TestCase
## 바닥에 떨어진 은화(사장님 결정): 양에 따라 모양이 다르고(SilverLoot), 땅에 놓여 있으며,
## 주우면 모양이 무엇이든 정확히 그 양이 모두 은화로 지갑에 들어온다(금화 등으로 바뀌지 않는다).
## 몬스터를 쓰러뜨리면 은화는 바로 들어오지 않고 바닥 전리품으로 떨어진다.

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_silver_pickup.cfg")
	world = TestWorld.create(runner, 80.0)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		n.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_silver_pickup.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _silver_coins() -> int:
	return GameState.wallet.count(Money.SILVER_UNIT)


## 플레이어에게서 떨어진 곳에 은화를 떨어뜨리고 땅에 놓일 때까지 기다린다.
func _drop(amount: int, at: Vector3) -> Pickup:
	var pk := Pickup.spawn_silver(world.root, at, amount)
	for i in 120:
		await wait_physics_frames(1)
		if pk.is_grounded():
			break
	return pk


func test_each_shape_lies_on_ground_and_pays_exact_silver() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(3)
	var notices: Array[String] = []
	var on_notice := func(text: String, _k: int) -> void: notices.append(text)
	GameEvents.notice.connect(on_notice)
	for amount: int in [1, 2, 10, 11, 20, 21, 100, 101, 1000, 1001, 4321]:
		var pk: Pickup = await _drop(amount, Vector3(12, 1.5, 0))
		assert_true(pk.is_grounded(), "은화 %d: 땅에 놓인다" % amount)
		assert_eq(pk.silver_shape(), SilverLoot.shape_for(amount), "은화 %d: %s" % [amount, SilverLoot.shape_name(pk.silver_shape())])
		# 떠서 돌지 않는다(땅에 놓여 있다).
		var y0 := pk._mesh.global_position.y
		await wait_physics_frames(20)
		assert_near(pk._mesh.global_position.y, y0, 0.001, "은화 %d: 떠서 움직이지 않는다" % amount)
		var model_bottom := pk._silver.model.global_position.y
		assert_lt(absf(model_bottom), 0.02, "은화 %d: 모양이 땅에 닿아 있다(%.3f)" % [amount, model_bottom])
		# 줍는다: 그 양이 정확히 은화로 들어온다.
		var before := _silver_coins()
		var gold_before := GameState.wallet.count(Money.GOLD_UNIT)
		var total_before := GameState.wallet.total()
		p.global_position = pk.global_position + Vector3(1.5, 0.0, 0.0)
		p.reset_physics_interpolation()
		for i in 120:
			await wait_physics_frames(1)
			if not is_instance_valid(pk):
				break
		assert_false(is_instance_valid(pk), "은화 %d: 주웠다" % amount)
		assert_eq(_silver_coins() - before, amount, "은화 %d: 정확히 그 양이 은화로 들어온다" % amount)
		assert_eq(GameState.wallet.count(Money.GOLD_UNIT), gold_before, "금화로 바뀌지 않는다")
		assert_eq(GameState.wallet.total() - total_before, amount)
		assert_true(notices.has(Pickup.silver_notice(amount)), "알림: %s" % Pickup.silver_notice(amount))
		p.global_position = Vector3.ZERO
		p.reset_physics_interpolation()
		await wait_physics_frames(2)
	GameEvents.notice.disconnect(on_notice)
	assert_eq(Pickup.silver_notice(1500), "은화 +1,500")


## 몬스터를 쓰러뜨리면 은화가 바닥에 떨어지고(곧바로 지갑에 들어오지 않는다), 그 양에 맞는 모양이다.
func test_monster_kill_drops_silver_on_the_ground() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var e := world.spawn_species(&"goblin_chief", Vector3(0, 0, -14), 0.0)
	await wait_physics_frames(3)
	var before := _silver_coins()
	e.receive_hit(DamageInfo.create(e.hp * 10.0, DamageInfo.Kind.GUN, p), null)
	await wait_physics_frames(2)
	assert_false(e.is_alive())
	assert_eq(_silver_coins(), before, "처치하는 순간에는 들어오지 않는다(바닥에 떨어진다)")
	var drop: Pickup = null
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		var pk := n as Pickup
		if pk and pk.kind == Pickup.Kind.SILVER:
			drop = pk
	assert_not_null(drop, "은화가 바닥에 떨어졌다")
	var r: Array = ItemDB.SILVER[&"goblin_chief"]
	assert_true(drop.amount >= int(r[0]) and drop.amount <= int(r[1]), "드랍 표의 은화 값(%d)" % drop.amount)
	assert_eq(drop.silver_shape(), SilverLoot.shape_for(drop.amount), "양에 맞는 모양")
	assert_eq(drop.silver_shape(), SilverLoot.Shape.NOTE, "우두머리 고블린 225~350 → 회색 지폐")
