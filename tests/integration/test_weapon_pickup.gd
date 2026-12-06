extends TestCase
## 바닥의 무기: 희귀도 표시, 주우면 가방(인벤토리)으로, 가방에서 바꿔 들기·버리기, 줍기 전 비교.

const GAME := preload("res://src/main/game.tscn")

var game: Game


func before_each() -> void:
	Settings.load_settings("user://test_pickup.cfg")
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	runner.add_child(game)
	await wait_physics_frames(4)


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	await wait_frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_pickup.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _pickups() -> Array[WeaponPickup]:
	var out: Array[WeaponPickup] = []
	for n in tree().current_scene.get_children() if tree().current_scene else runner.get_children():
		if n is WeaponPickup and not n.is_queued_for_deletion():
			out.append(n)
	for n in game.get_children():
		if n is WeaponPickup and not n.is_queued_for_deletion() and not out.has(n):
			out.append(n)
	return out


func _drop_ahead(it: WeaponItem, dist: float = 1.8) -> WeaponPickup:
	var p := game.player
	var at := p.global_position + p.look_basis() * Vector3(0, 0, -dist)
	return WeaponPickup.drop(p, it, at)


func test_pickup_goes_to_bag_and_keeps_current_weapon() -> void:
	var old_melee := GameState.equipped_item(WeaponItem.Slot.MELEE)
	var cleaver := WeaponItem.create(&"goblin_cleaver", ItemRarity.Tier.RARE, [&"keen", &"serrated"] as Array[StringName])
	var pickup := _drop_ahead(cleaver)
	await wait_physics_frames(2)
	assert_not_null(pickup)
	assert_true(pickup.get_prompt(game.player).contains("가방으로"), "주우면 가방에 들어간다고 알려 준다")
	pickup.interact(game.player)
	await wait_physics_frames(3)
	assert_true(GameState.bag.has(cleaver), "가방에 들어간다")
	assert_true(GameState.equipped_item(WeaponItem.Slot.MELEE) == old_melee, "지금 든 무기는 그대로(버릴 필요 없다)")
	assert_false(is_instance_valid(pickup) and not pickup.is_queued_for_deletion(), "주운 무기는 바닥에서 사라진다")
	for p in _pickups():
		assert_false(p.item == old_melee, "들던 무기는 떨어지지 않는다")
	assert_true(GameState.warehouse.is_empty(), "창고로 가지 않는다")


func test_bag_equip_swaps_and_drop_puts_weapon_on_ground() -> void:
	var old_melee := GameState.equipped_item(WeaponItem.Slot.MELEE)
	var cleaver := WeaponItem.create(&"goblin_cleaver", ItemRarity.Tier.RARE, [&"keen", &"serrated"] as Array[StringName])
	GameState.add_to_bag(cleaver)
	game.menus.open_status(StatusWindow.TAB_ITEMS)
	await wait_frames(2)
	var sw := game.menus.status_window
	var labels: Array[String] = []
	for l in sw._items_box.find_children("*", "Label", true, false):
		labels.append((l as Label).text)
	assert_true(labels.has(cleaver.display_name()), "가방 창에 무기가 보인다")
	assert_true(sw.equip_bag_item(0), "가방에서 장착")
	await wait_physics_frames(3)
	assert_true(GameState.equipped_item(WeaponItem.Slot.MELEE) == cleaver, "주운 무기를 든다")
	assert_true(game.player.weapons.melee_item == cleaver, "무기 관리자가 새 무기를 쓴다")
	assert_true(GameState.bag[0] == old_melee, "들던 무기는 그 가방 자리로")
	var dropped := sw.drop_bag_item(0)
	assert_not_null(dropped, "버리기")
	assert_true(GameState.bag.is_empty())
	assert_lt(dropped.global_position.distance_to(game.player.global_position), 3.0, "그 자리에 떨어진다")
	game.menus.close_all()
	# 전투 중에는 바꿔 들 수 없다.
	GameState.add_to_bag(WeaponItem.create(&"hand_axe"))
	game.player.mark_combat()
	assert_false(sw.equip_bag_item(0), "전투 중에는 바꿔 들지 못한다")


func test_full_bag_blocks_pickup() -> void:
	for i in GameState.BAG_SIZE:
		GameState.add_to_bag(WeaponItem.create(&"hand_axe"))
	var pickup := _drop_ahead(WeaponItem.create(&"bone_spear"))
	await wait_physics_frames(2)
	assert_ne(pickup.get_block_reason(game.player), "", "가득 차면 줍지 못한다고 알린다")
	pickup.interact(game.player)
	await wait_physics_frames(2)
	assert_true(is_instance_valid(pickup) and not pickup.is_queued_for_deletion(), "바닥에 그대로 있다")
	assert_eq(GameState.bag.size(), GameState.BAG_SIZE)


func test_gun_pickup_uses_item_magazine() -> void:
	var smg := WeaponItem.create(&"scrap_smg", ItemRarity.Tier.IMPROVED, [&"extended_mag"] as Array[StringName])
	var pickup := _drop_ahead(smg)
	await wait_physics_frames(2)
	pickup.interact(game.player)
	await wait_physics_frames(3)
	assert_true(GameState.equip_from_bag(GameState.bag.find(smg)), "가방에서 든다")
	await wait_physics_frames(2)
	assert_eq(GameState.primary_weapon, &"scrap_smg")
	game.player.weapons.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_physics_frames(2)
	assert_eq(game.player.weapons.current_gun().capacity, smg.mag_capacity(), "확장 탄창이 탄창 크기를 늘린다")
	var rifle_in_bag := false
	for it in GameState.bag:
		if it.base_id == &"rifle_bfa3":
			rifle_in_bag = true
	assert_true(rifle_in_bag, "들던 소총은 가방에 들어간다")


func test_player_can_target_pickup_on_ground() -> void:
	var p := game.player
	var pickup := _drop_ahead(WeaponItem.create(&"hand_axe"), 1.6)
	p.pitch = deg_to_rad(-35.0)
	await wait_physics_frames(4)
	assert_true(p.interaction_target == pickup, "내려다보면 바닥의 무기를 가리킨다")
	var hud_text := Hud.compare_text(pickup.item, GameState.equipped_item(WeaponItem.Slot.MELEE))
	assert_true(hud_text.contains("바닥의 무기") and hud_text.contains("지금 든 무기"), "비교 창에 두 무기가 나온다")
	assert_true(game.hud._compare.visible, "비교 창이 뜬다")


func test_rarity_beam_and_label_show_tier() -> void:
	var legend := WeaponItem.roll(&"chief_greatblade", ItemRarity.Tier.LEGENDARY, RandomNumberGenerator.new())
	var pickup := _drop_ahead(legend)
	await wait_physics_frames(2)
	assert_true(pickup._label.text.contains("도살자의 대도"))
	assert_true(pickup._label.text.contains("전설"))
	var common := _drop_ahead(WeaponItem.create(&"hand_axe"), 2.6)
	await wait_physics_frames(2)
	assert_gt(pickup._light.light_energy, common._light.light_energy, "희귀할수록 빛이 강하다")
	assert_ne(pickup._beam_mat.albedo_color.to_rgba32() & 0xFFFFFF00, common._beam_mat.albedo_color.to_rgba32() & 0xFFFFFF00,
		"희귀도마다 빛 색이 다르다")


# --- 희귀 몬스터가 떨어뜨리는 이름 있는 무기(드롭으로만 얻는다) ---

func test_rare_monster_first_kill_drops_named_weapon() -> void:
	var p := game.player
	var e := EnemyBody.create(&"serial_rabbit")
	game.field.add_child(e)
	e.global_position = p.global_position + p.look_basis() * Vector3(0, 0, -4.0)
	await wait_physics_frames(3)
	var held := GameState.equipped_item(WeaponItem.Slot.MELEE)
	e.receive_hit(DamageInfo.create(99999.0, DamageInfo.Kind.GUN, p), null)
	await wait_physics_frames(3)
	var named: WeaponPickup = null
	for pk in _pickups():
		if pk.item and pk.item.display_name() == "연쇄의 앞니":
			named = pk
	assert_not_null(named, "연쇄살인범토끼를 처음 쓰러뜨리면 「연쇄의 앞니」를 떨어뜨린다")
	if named == null:
		return
	assert_eq(named.item.rarity, ItemRarity.Tier.EPIC)
	assert_true(named.get_prompt(p).contains("가방으로"), "드롭 무기도 주우면 가방으로")
	named.interact(p)
	await wait_physics_frames(3)
	assert_eq(GameState.bag.size(), 1)
	assert_eq(GameState.bag[0].display_name(), "연쇄의 앞니", "이름 있는 무기가 가방에 들어간다")
	assert_true(GameState.equipped_item(WeaponItem.Slot.MELEE) == held, "들던 근접 무기는 그대로")


# --- 피의 단검 ---

func test_two_blood_daggers_merge_into_twin_without_dropping() -> void:
	var p := game.player
	var a := WeaponItem.create(&"blood_dagger", ItemRarity.Tier.IMPROVED, [&"keen"] as Array[StringName])
	var first := _drop_ahead(a)
	await wait_physics_frames(2)
	first.interact(p)
	await wait_physics_frames(3)
	assert_true(GameState.bag.has(a), "첫 자루는 보통 줍기(가방으로)")
	assert_true(GameState.equip_from_bag(GameState.bag.find(a)), "가방에서 든다")
	var b := WeaponItem.create(&"blood_dagger", ItemRarity.Tier.RARE, [&"balanced", &"serrated"] as Array[StringName])
	var second := _drop_ahead(b, 2.4)
	await wait_physics_frames(2)
	var before := _pickups().size()
	var bag_before := GameState.bag.size()
	assert_true(second.get_prompt(p).contains("합쳐진다"), "합쳐진다고 알려 준다")
	var banners: Array[String] = []
	var cb := func(title: String, _sub: String, _kind: int) -> void: banners.append(title)
	GameEvents.announcement.connect(cb)
	second.interact(p)
	GameEvents.announcement.disconnect(cb)
	await wait_physics_frames(3)
	var twin := GameState.equipped_item(WeaponItem.Slot.MELEE)
	assert_eq(twin.base_id, &"blood_dagger_twin", "둘이 합쳐져 [양손] 많은 피의 단검이 된다")
	assert_eq(twin.display_name(), "[양손] 많은 피의 단검")
	assert_true(twin.melee_data().dual, "쌍검처럼 두 손에 쥔다")
	assert_eq(twin.rarity, ItemRarity.Tier.RARE, "더 높은 희귀도를 잇는다")
	assert_true(twin.has_perk(&"serrated") and twin.has_perk(&"keen"), "두 자루의 특성을 잇는다")
	assert_true(game.player.weapons.melee_item == twin, "들고 있던 짝이면 근접 칸에 바로 든다")
	assert_eq(_pickups().size(), before - 1, "버리는 무기가 없다(바닥에 새로 떨어지지 않는다)")
	assert_eq(GameState.bag.size(), bag_before, "가방 칸을 쓰지 않는다")
	assert_true(GameState.warehouse.is_empty())
	var announced := false
	for t in banners:
		if t.contains("많은 피의 단검"):
			announced = true
	assert_true(announced, "합쳐졌다는 알림")


func test_blood_dagger_merges_with_one_in_bag() -> void:
	var p := game.player
	var sword := GameState.equipped_item(WeaponItem.Slot.MELEE)
	GameState.add_to_bag(WeaponItem.create(&"hand_axe"))
	GameState.add_to_bag(WeaponItem.create(&"blood_dagger"))
	var pickup := _drop_ahead(WeaponItem.create(&"blood_dagger", ItemRarity.Tier.EPIC))
	await wait_physics_frames(2)
	assert_true(pickup.get_prompt(p).contains("가방의 피의 단검"), "가방의 단검과 합쳐진다고 알려 준다")
	pickup.interact(p)
	await wait_physics_frames(3)
	assert_eq(GameState.bag.size(), 2, "가방 칸을 더 쓰지 않는다")
	assert_eq(GameState.bag[1].base_id, &"blood_dagger_twin", "짝이 있던 가방 칸에 쌍검이 남는다")
	assert_eq(GameState.bag[1].rarity, ItemRarity.Tier.EPIC)
	assert_true(GameState.equipped_item(WeaponItem.Slot.MELEE) == sword, "들던 검은 그대로")


func test_blood_dagger_merges_with_one_in_warehouse() -> void:
	var p := game.player
	var sword := GameState.equipped_item(WeaponItem.Slot.MELEE)
	GameState.store_item(WeaponItem.create(&"hand_axe"))
	GameState.store_item(WeaponItem.create(&"blood_dagger"))
	var pickup := _drop_ahead(WeaponItem.create(&"blood_dagger"))
	await wait_physics_frames(2)
	assert_true(pickup.get_prompt(p).contains("창고"), "창고의 단검과 합쳐진다고 알려 준다")
	pickup.interact(p)
	await wait_physics_frames(3)
	assert_eq(GameState.warehouse.size(), 1, "창고의 단검이 쓰인다")
	assert_eq(GameState.bag.size(), 1)
	assert_eq(GameState.bag[0].base_id, &"blood_dagger_twin", "쌍검은 가방으로")
	assert_true(GameState.equipped_item(WeaponItem.Slot.MELEE) == sword, "들던 검은 그대로")
	for pk in _pickups():
		assert_false(pk.item == sword, "검은 바닥에 떨어지지 않는다")


func test_blood_dagger_without_partner_goes_to_bag() -> void:
	var p := game.player
	var sword := GameState.equipped_item(WeaponItem.Slot.MELEE)
	var pickup := _drop_ahead(WeaponItem.create(&"blood_dagger"))
	await wait_physics_frames(2)
	assert_true(pickup.get_prompt(p).contains("가방으로"))
	pickup.interact(p)
	await wait_physics_frames(3)
	assert_eq(GameState.bag.size(), 1)
	assert_eq(GameState.bag[0].base_id, &"blood_dagger")
	assert_true(GameState.equipped_item(WeaponItem.Slot.MELEE) == sword)


func test_taking_blood_dagger_from_warehouse_merges() -> void:
	GameState.equip_item(WeaponItem.create(&"blood_dagger"))
	GameState.store_item(WeaponItem.create(&"blood_dagger", ItemRarity.Tier.EPIC))
	assert_true(GameState.take_from_warehouse(0))
	assert_eq(GameState.melee_weapon, &"blood_dagger_twin", "든 단검과 창고의 단검이 합쳐진다")
	assert_eq(GameState.equipped_item(WeaponItem.Slot.MELEE).rarity, ItemRarity.Tier.EPIC)
	assert_true(GameState.warehouse.is_empty(), "두 자루 모두 쓰인다")
	assert_true(GameState.bag.is_empty())
	# 가방의 단검을 단검을 든 채로 들면 합쳐진다.
	GameState.equip_item(WeaponItem.create(&"blood_dagger"))
	GameState.add_to_bag(WeaponItem.create(&"blood_dagger"))
	assert_true(GameState.equip_from_bag(0))
	assert_eq(GameState.melee_weapon, &"blood_dagger_twin")
	assert_true(GameState.bag.is_empty())
