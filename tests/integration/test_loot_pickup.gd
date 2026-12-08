extends TestCase
## 바닥에 떨어진 재료·탄약·회복품(사장님 결정: 실제 물건처럼). 떠서 돌지 않고 땅에 놓이며, 모양만 바뀌었을 뿐
## 줍는 방법·양·알림은 그대로다. 탄약의 모양은 줍는 사람의 총이 쓰는 탄 종류를 따른다.

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_loot_pickup.cfg")
	world = TestWorld.create(runner, 80.0)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		n.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_loot_pickup.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _settle(pk: Pickup) -> void:
	for i in 120:
		await wait_physics_frames(1)
		if pk.is_grounded():
			break


## 땅에 놓이고(떠서 움직이지 않는다) 모양이 땅에 닿아 있다.
func _check_resting(pk: Pickup, what: String) -> void:
	assert_true(pk.is_grounded(), "%s: 땅에 놓인다" % what)
	var y0 := pk._mesh.global_position.y
	var yaw0 := pk.loot_model().global_rotation.y
	await wait_physics_frames(20)
	assert_near(pk._mesh.global_position.y, y0, 0.001, "%s: 떠서 움직이지 않는다" % what)
	assert_near(pk.loot_model().global_rotation.y, yaw0, 0.001, "%s: 돌지 않는다" % what)
	assert_lt(absf(pk.loot_model().global_position.y), 0.02, "%s: 모양이 땅에 닿아 있다(%.3f)" % [what, pk.loot_model().global_position.y])


func _walk_to(p: Player, pk: Pickup) -> void:
	p.global_position = pk.global_position + Vector3(1.5, 0.0, 0.0)
	p.reset_physics_interpolation()
	for i in 120:
		await wait_physics_frames(1)
		if not is_instance_valid(pk):
			break


func test_materials_rest_on_ground_and_pay_exact_count() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(3)
	var notices: Array[String] = []
	var on_notice := func(text: String, _k: int) -> void: notices.append(text)
	GameEvents.notice.connect(on_notice)
	# 형태군마다 한 재료씩
	var picks := {}
	for id: StringName in MaterialLoot.FORMS:
		var f := MaterialLoot.form_of(id)
		if not picks.has(f):
			picks[f] = id
	assert_eq(picks.size(), MaterialLoot.Form.size())
	for f: int in picks:
		var id: StringName = picks[f]
		var pk := Pickup.spawn_material(world.root, Vector3(12, 1.5, 0), id, 3)
		await _settle(pk)
		assert_eq(pk.loot_form(), f, "%s: %s 모양" % [ItemDB.name_of(id), MaterialLoot.form_name(f)])
		await _check_resting(pk, ItemDB.name_of(id))
		var before := GameState.item_count(id)
		await _walk_to(p, pk)
		assert_false(is_instance_valid(pk), "%s: 주웠다" % ItemDB.name_of(id))
		assert_eq(GameState.item_count(id) - before, 3, "%s: 정확히 3개" % ItemDB.name_of(id))
		assert_true(notices.has("%s +3" % ItemDB.name_of(id)), "알림: %s +3" % ItemDB.name_of(id))
		p.global_position = Vector3.ZERO
		p.reset_physics_interpolation()
		await wait_physics_frames(2)
	GameEvents.notice.disconnect(on_notice)


func test_ammo_shape_follows_weapons_and_refills() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(3)
	var pk := Pickup.spawn_ammo(world.root, Vector3(12, 1.5, 0))
	await _settle(pk)
	var expect: Array[StringName] = []
	for w: WeaponData in [p.weapons.primary, p.weapons.secondary]:
		if not w.uses_heat and not expect.has(w.ammo_type):
			expect.append(w.ammo_type)
	assert_eq(pk.ammo_shapes(), SupplyLoot.ammo_shapes_for(expect), "들고 있는 총의 탄 모양(%s)" % SupplyLoot.ammo_label(expect))
	await _check_resting(pk, "탄약")
	# 총을 바꾸면 바닥의 탄 모양도 그 탄으로 바뀐다.
	GameState.set_primary_weapon(&"shotgun_logger")
	p.weapons.load_loadout()
	await wait_seconds(0.7)
	assert_true(pk.ammo_shapes().has(SupplyLoot.Ammo.SHELL), "산탄총을 들면 산탄이 놓여 보인다")
	assert_lt(absf(pk.loot_model().global_position.y), 0.02, "바뀐 모양도 땅에 닿아 있다")
	# 줍기: 예전처럼 탄이 채워지고 알림이 뜬다.
	p.ammo.take(&"shell", 999)
	var notices: Array[String] = []
	var on_notice := func(text: String, _k: int) -> void: notices.append(text)
	GameEvents.notice.connect(on_notice)
	await _walk_to(p, pk)
	GameEvents.notice.disconnect(on_notice)
	assert_false(is_instance_valid(pk), "탄약을 주웠다")
	assert_gt(p.ammo.get_count(&"shell"), 0, "산탄이 채워졌다")
	var joined := ", ".join(notices)
	assert_true(joined.contains("산탄 +"), "알림: %s" % joined)


func test_consumable_rests_and_adds_one() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(3)
	p.consumable_counts[&"field_suture"] = 0
	var pk := Pickup.spawn_consumable(world.root, Vector3(12, 1.5, 0), &"field_suture")
	await _settle(pk)
	await _check_resting(pk, "응급 봉합제")
	var notices: Array[String] = []
	var on_notice := func(text: String, _k: int) -> void: notices.append(text)
	GameEvents.notice.connect(on_notice)
	await _walk_to(p, pk)
	GameEvents.notice.disconnect(on_notice)
	assert_false(is_instance_valid(pk), "주웠다")
	assert_eq(int(p.consumable_counts.get(&"field_suture", 0)), 1, "봉합제 1개")
	assert_true(notices.has("응급 봉합제 +1"), "알림")


## 비탈에 떨어지면 모양이 땅의 기울기에 맞춰 눕는다.
func test_lies_along_slope() -> void:
	world.spawn_player(Vector3(0, 0, 0))
	var ramp := world.add_box(Vector3(14, 0.5, 0), Vector3(4, 1, 4))
	ramp.rotation.z = deg_to_rad(18.0)
	await wait_physics_frames(3)
	var pk := Pickup.spawn_material(world.root, Vector3(14, 3.0, 0), &"maw_scale", 1)
	await _settle(pk)
	var up := pk.loot_model().global_basis.y.normalized()
	assert_gt(rad_to_deg(up.angle_to(Vector3.UP)), 10.0, "비탈을 따라 기울었다")
