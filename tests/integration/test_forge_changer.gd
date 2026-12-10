extends TestCase
## 실제 장면에서 대장간과 금전점을 연다: 퍼시(무기 공방이 대장간, 광장 북쪽에 금전점 노점), 세디아 관문과 밀림 관문의
## 대장간·금전점 노점. 메뉴 버튼을 눌러 돈을 바꾸고 무기를 만든다. HUD 돈 표시가 지갑과 같다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_forge"

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_forge.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_forge.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(doc := {}) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)


## 보스 기록을 채운 저장 문서. region에서 시작한다.
func _doc(bosses: Array[StringName], region: StringName, checkpoint: String) -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "대장"
	for b in bosses:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(region), "state": GameState.to_dict(),
		"player": {}, "checkpoint": checkpoint, "time": 10.0}}
	GameState.reset_session()
	return doc


func _menu() -> ChoiceMenu:
	return game.menus.choice_menu


## 선택 메뉴에서 글자가 들어간 첫 버튼을 누른다. 눌렀으면 true.
func _press_choice(text_part: String) -> bool:
	for c in _menu()._list.get_children():
		if c is Button and not c.disabled and c.text.contains(text_part) and not c.is_queued_for_deletion():
			c.pressed.emit()
			return true
	return false


## 글자가 들어간 버튼(눌리지 않는 줄 포함)이 있는지
func _has_row(text_part: String) -> bool:
	for c in _menu()._list.get_children():
		if c is Button and c.text.contains(text_part) and not c.is_queued_for_deletion():
			return true
	return false


## 주민이 서 있는 자리에 벽·노점이 겹치지 않는다(주민 자신의 몸체와 지형은 뺀다).
func _assert_clear(npc: TownNpc, world: Node3D) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = 0.35
	shape.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, npc.global_position + Vector3.UP * 0.95)
	q.collision_mask = CombatLayers.WORLD
	var own: Array[RID] = []
	for body in npc.find_children("*", "StaticBody3D", true, false):
		own.append((body as StaticBody3D).get_rid())
	q.exclude = own
	var names: Array[String] = []
	for h: Dictionary in world.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var c: Object = h.collider
		var terrain := world.get_node_or_null("Terrain")
		if c is Node and not (terrain != null and (c == terrain or terrain.is_ancestor_of(c as Node))):
			names.append(String((c as Node).name))
	assert_true(names.is_empty(), "%s 자리가 막혔다: %s" % [npc.npc_id, names])


func test_percy_money_changer() -> void:
	await _start()
	var changer: TownNpc = game.field.npcs.get(&"changer")
	assert_not_null(changer, "퍼시에 금전점 주인이 있다")
	assert_eq(changer.service, &"changer")
	assert_not_null(game.field.town.find_child("Stall_changer", true, false), "금전점 노점")
	var p2 := Vector2(changer.global_position.x, changer.global_position.z)
	assert_lt(p2.distance_to(FieldLayout.TOWN_CENTER), PercyTown.PALISADE_RADIUS - 1.0, "목책 안")
	_assert_clear(changer, game.field)
	GameState.add_silver(250)
	GameState.receive_money(10_000)
	await wait_frames(2)
	assert_eq(game.hud._silver_label.text, "다이화 1 · 플레탄화 0 · 금화 0 · 은화 250", "HUD는 지갑의 화폐별 개수를 보인다")
	game.services.talk(changer)
	assert_true(_menu().visible, "대화가 열린다")
	assert_true(_press_choice("돈을 바꾼다"))
	assert_true(_has_row("은화 100개"), "은화를 금화로 바꾸는 줄")
	assert_true(_press_choice("은화 100개"))
	assert_eq(GameState.wallet.coins, [1, 0, 1, 150] as Array[int], "은화 100 → 금화 1")
	assert_true(_press_choice("다이화 1개"), "다이화를 작은 돈으로")
	assert_eq(GameState.wallet.coins, [0, 10, 1, 150] as Array[int], "다이화 1 → 플레탄화 10")
	assert_false(_press_choice("금화 10개  →"), "금화가 모자라면 누를 수 없다")
	assert_true(_press_choice("모두 큰 돈으로"))
	assert_eq(GameState.wallet.coins, [1, 0, 2, 50] as Array[int])
	assert_eq(GameState.silver, 10_250, "수수료 없음")
	# 메뉴를 닫으면(메뉴가 열린 동안은 게임이 멈춘다) HUD가 바뀐 지갑을 보인다.
	game.menus.close_all()
	await wait_frames(3)
	assert_eq(game.hud._silver_label.text, "다이화 1 · 플레탄화 0 · 금화 2 · 은화 50")
	# 잡화점에서 사면 지갑에서 알아서 내고 거슬러 받는다(탄약 한 묶음).
	game.player.ammo.counts[&"rifle"] = 0
	game.services.open_shop(game.field.npcs[&"merchant"])
	var price := _ammo_price(&"rifle")
	assert_true(_press_choice(AmmoInventory.type_name(&"rifle")))
	assert_eq(GameState.silver, 10_250 - price)
	# 가게에 팔면 큰 돈으로 받는다.
	GameState.add_item(&"gold_horn", 1)
	var before := GameState.wallet.to_array()
	game.services.open_sell(game.field.npcs[&"merchant"])
	assert_true(_press_choice(ItemDB.name_of(&"gold_horn")))
	assert_eq(GameState.silver, 10_250 - price + 750, "황금뿔은 750에 팔린다")
	assert_eq(GameState.wallet.count(Money.GOLD_UNIT), before[Money.GOLD_UNIT] + 7, "판 돈은 큰 돈으로 받는다(금화 7 · 은화 50)")


## 잡화점의 탄약 한 묶음 값
func _ammo_price(type: StringName) -> int:
	for item in TownServices.SHOP_AMMO:
		if item[0] == type:
			return int(item[2])
	return 0


## 글자로 시작하는 버튼(눌리지 않는 줄 포함)이 있는지
func _has_row_prefix(prefix: String) -> bool:
	for c in _menu()._list.get_children():
		if c is Button and (c as Button).text.begins_with(prefix) and not c.is_queued_for_deletion():
			return true
	return false


## 글자가 들어간 첫 줄의 목록 안 순서(없으면 -1)
func _row_index(text_part: String) -> int:
	var i := 0
	for c in _menu()._list.get_children():
		if c.is_queued_for_deletion():
			continue
		if (c is Button and (c as Button).text.contains(text_part)) or (c is Label and (c as Label).text.contains(text_part)):
			return i
		i += 1
	return -1


func test_percy_smith_forges_weapon() -> void:
	await _start()
	var smith: TownNpc = game.field.npcs[&"smith"]
	GameState.add_item(&"rabbit_fur", 30)
	GameState.add_item(&"wolf_fang", 3)
	GameState.add_item(&"herb_basket", 1)
	game.services.talk(smith)
	assert_true(_press_choice("무기를 만든다"), "대장장이에게 만들기가 있다")
	# 무기를 고르는 단계가 없다: 바로 대장간 화면이 열리고, 나올 수 있는 무기 목록과 "무작위" 안내가 보인다.
	assert_true(_menu()._subtitle.text.contains("어떤 무기가 나올지는 몰라요"), "무작위라고 쉽게 알려 준다")
	assert_ge(_row_index("나올 수 있는 무기"), 0, "나올 수 있는 무기 목록")
	assert_true(_has_row("L-14"), "퍼시 대장간은 L-14도 만든다")
	assert_false(_has_row("피의 단검"), "피의 단검은 드롭으로만")
	assert_false(_has_row("무지개"), "무지개 뿅망치는 만들 수 없다")
	assert_false(_has_row("다른 무기 고르기"), "무기 고르기 단계는 없다")
	assert_false(_press_choice("L-14"), "나올 수 있는 무기 줄은 누를 수 없다(고르지 않는다)")
	assert_false(_has_row("약초 바구니"), "의뢰 물품은 재료 목록에 없다")
	assert_true(_has_row("아직 만들 수 없어요"), "재료가 없으면 만들 수 없다고 알려 준다")
	assert_false(_press_choice("만들기!"), "재료 없이는 만들기를 누를 수 없다")
	for i in 20:
		assert_true(_press_choice("넣기:  " + ItemDB.name_of(&"rabbit_fur")), "누르면 하나 넣는다")
	assert_eq(int(game.services.forge_materials[&"rabbit_fur"]), 20)
	assert_true(_press_choice("넣기:  " + ItemDB.name_of(&"wolf_fang")))
	assert_true(_has_row("초일반"), "나올 등급 확률이 보인다")
	# 넣은 재료를 누르면 하나 뺀다.
	assert_true(_press_choice("빼기:  살인토끼 털 ×20"))
	assert_eq(int(game.services.forge_materials[&"rabbit_fur"]), 19)
	var odds := Forge.odds(RegionDB.PERCY, game.services.forge_materials)
	assert_gt(odds[ItemRarity.Tier.IMPROVED], 0.0)
	assert_true(_press_choice("만들기!"))
	assert_eq(GameState.bag.size(), 1, "만든 무기가 가방에 들어간다")
	assert_true(Forge.weapons_for(RegionDB.PERCY).has(GameState.bag[0].base_id), "퍼시 대장간 무기 가운데 하나")
	assert_eq(GameState.item_count(&"rabbit_fur"), 11, "넣은 재료는 없어진다")
	assert_eq(GameState.item_count(&"wolf_fang"), 2)
	assert_true(game.services.forge_materials.is_empty(), "다 만들면 대장간이 빈다")
	assert_true(_has_row("하나 더 만든다"), "완성 화면")
	# 가방이 가득 차면 만들 수 없다.
	while not GameState.bag_full():
		GameState.bag.append(WeaponItem.create(&"hand_axe"))
	assert_true(_press_choice("하나 더 만든다"))
	game.services.add_forge_material(&"rabbit_fur", 11)
	game.services.add_forge_material(&"wolf_fang", 2)
	game.services.open_forge(smith)
	assert_false(_press_choice("만들기!"), "가방이 가득 차면 만들 수 없다")
	assert_eq(GameState.item_count(&"rabbit_fur"), 11)


## 보스 핵·희귀 전리품은 목록 아래쪽에 따로 있고, 넣기 전에 한 번 더 묻는다(실수로 넣지 않게). 넣으면 신화~슈퍼 확률이 보인다.
func test_forge_asks_before_precious_materials() -> void:
	await _start()
	var smith: TownNpc = game.field.npcs[&"smith"]
	GameState.add_item(&"rabbit_fur", 30)
	GameState.add_item(&"maw_core", 2)
	GameState.add_item(&"gold_horn", 1)
	game.services.talk(smith)
	assert_true(_press_choice("무기를 만든다"))
	var core_name := ItemDB.name_of(&"maw_core")
	var fur_row := _row_index("넣기:  " + ItemDB.name_of(&"rabbit_fur"))
	var precious_header := _row_index("아껴 둔 재료")
	var core_row := _row_index(core_name)
	assert_ge(fur_row, 0)
	assert_gt(precious_header, fur_row, "아껴 둔 재료는 보통 재료보다 아래")
	assert_gt(core_row, precious_header, "보스 핵은 아껴 둔 재료 칸에")
	assert_gt(_row_index(ItemDB.name_of(&"gold_horn")), precious_header, "희귀 전리품도 아껴 둔 재료 칸에")
	assert_false(_has_row_prefix("신화  "), "핵을 넣기 전에는 신화 확률이 안 보인다")
	# 누르면 바로 넣지 않고 묻는다. "아니요"면 그대로다.
	assert_true(_press_choice(core_name))
	assert_true(_menu()._subtitle.text.contains("정말 넣을까요"), "한 번 더 묻는다")
	assert_true(game.services.forge_materials.is_empty(), "묻는 동안은 아직 안 넣었다")
	assert_true(_press_choice("아니요"))
	assert_true(game.services.forge_materials.is_empty(), "아니요를 누르면 안 넣는다")
	# "네"면 하나 넣고, 신화~슈퍼 확률이 보인다.
	assert_true(_press_choice(core_name))
	assert_true(_press_choice("네, 하나 넣을게요"))
	assert_eq(int(game.services.forge_materials.get(&"maw_core", 0)), 1, "네를 누르면 하나 넣는다")
	for tier_name: String in ["신화", "유니크", "울트라", "슈퍼"]:
		assert_true(_has_row_prefix(tier_name + "  "), "보스 핵을 넣으면 %s 확률이 보인다" % tier_name)
	assert_false(_has_row_prefix("개발자"), "슈퍼보다 위는 안 보인다")
	assert_true(_has_row("번에 1번"), "아주 드문 확률은 '약 N번에 1번'으로도 알려 준다")
	# 보통 재료는 묻지 않고 바로 넣는다(Shift로 여러 개 넣는 것도 보통 재료만).
	assert_true(_press_choice("넣기:  " + ItemDB.name_of(&"rabbit_fur")))
	assert_eq(int(game.services.forge_materials.get(&"rabbit_fur", 0)), 1)


func test_sedia_and_jungle_villages() -> void:
	await _start(_doc([&"mire_maw", &"sphinx"] as Array[StringName], RegionDB.SEDIA, "Supply_sedia_gate"))
	var d := game.desert
	assert_not_null(d)
	assert_not_null(d.village, "세디아에 마을이 있다")
	var smith := d.village.npc_for(&"forge")
	var changer := d.village.npc_for(&"changer")
	assert_not_null(smith, "세디아 대장간")
	assert_not_null(changer, "세디아 금전점")
	# 사장님 결정: 세디아의 마을은 오아시스(푸른 샘)에 있다. 관문 야영지에는 없다.
	var beacon: Vector2 = DesertLayout.BEACONS[&"oasis"]
	var beacon_sp := d.supply_point_by_name("Supply_oasis")
	assert_not_null(beacon_sp, "푸른 샘 비콘(휴식 거점)")
	for npc: TownNpc in [smith, changer]:
		var at := Vector2(npc.global_position.x, npc.global_position.z)
		assert_lt(at.distance_to(DesertLayout.OASIS_VILLAGE), DesertLayout.VILLAGE_RADIUS - 3.0, "푸른 샘 마을 마당 안")
		assert_lt(at.distance_to(beacon), 25.0, "비콘(휴식 거점) 옆")
		assert_gt(at.distance_to(DesertLayout.GATE), 200.0, "관문 야영지에는 남기지 않는다")
		assert_eq(d.area_at(at), &"oasis", "푸른 샘 구역")
		assert_gt(at.distance_to(DesertLayout.OASIS), DesertLayout.OASIS_RADIUS * 1.3 + 4.0, "물에서 떨어져 있다")
		assert_gt(npc.global_position.y, DesertLayout.OASIS_WATER + 0.5, "물 위가 아니라 마른 땅")
		assert_near(npc.global_position.y, d.terrain.height_at(at.x, at.y), 0.3, "땅 위에 선다")
		_assert_clear(npc, d)
		# 비콘에서 주인 앞까지 걸어 들어갈 수 있다: 1m마다 높이가 0.6m보다 크게 바뀌지 않는다(가파른 비탈·벽이 없다).
		var front := at + (beacon - at).normalized() * 1.5
		var steps := int(ceil(beacon.distance_to(front)))
		var prev_h := d.terrain.height_at(beacon.x, beacon.y)
		for i in range(1, steps + 1):
			var q := beacon.lerp(front, float(i) / float(steps))
			var h := d.terrain.height_at(q.x, q.y)
			assert_lt(absf(h - prev_h), 0.6, "%s까지 가는 길이 가파르지 않다" % npc.npc_id)
			assert_gt(h, DesertLayout.OASIS_WATER + 0.3, "가는 길이 물에 잠기지 않는다")
			prev_h = h
	# 노점은 서로·비콘·야자와 겹치지 않는다.
	assert_eq(d.village.stalls.size(), 2, "노점 둘")
	var spots: Array[Vector2] = []
	for s: VillageStall in d.village.stalls:
		# 노점 한가운데는 주인 뒤 1.9m
		var c3 := s.global_transform * Vector3(0, 0, -1.9)
		spots.append(Vector2(c3.x, c3.z))
	assert_gt(spots[0].distance_to(spots[1]), 6.0, "노점끼리 떨어져 있다")
	for c in spots:
		assert_gt(c.distance_to(beacon), 5.0, "비콘과 겹치지 않는다")
		for cs: Node in d.decor.find_children("*", "CollisionShape3D", true, false):
			var p := (cs as Node3D).global_position
			assert_gt(c.distance_to(Vector2(p.x, p.z)), 4.0, "야자·바위와 겹치지 않는다")
	# 마을 둘레에는 야외 무리가 없다.
	for spec: Array in d.layout.encounter_specs():
		var p2 := Vector2(float(spec[0]), float(spec[1]))
		assert_gt(p2.distance_to(DesertLayout.OASIS_VILLAGE), DesertLayout.VILLAGE_SAFE_RADIUS - 0.01, "마을 가까이에 무리가 없다")
	# 대장간: 세디아 무기 가운데 무작위로, 사막 재료로 만든다.
	GameState.add_item(&"scorpion_carapace", 10)
	game.services.talk(smith)
	assert_true(_press_choice("무기를 만든다"))
	assert_false(_has_row("L-14"), "세디아 대장간에는 L-14가 없다")
	assert_true(_has_row("갈고리 단검"), "세디아 대장간 목록")
	game.services.add_forge_material(&"scorpion_carapace", 10)
	game.services.open_forge(smith)
	assert_true(_press_choice("만들기!"))
	assert_eq(GameState.bag.size(), 1)
	assert_true(Forge.weapons_for(RegionDB.SEDIA).has(GameState.bag[0].base_id), "세디아 대장간 무기 가운데 하나")
	assert_eq(GameState.item_count(&"scorpion_carapace"), 0)
	game.menus.close_all()
	# 금전점
	GameState.add_silver(300)
	game.services.talk(changer)
	assert_true(_press_choice("돈을 바꾼다"))
	assert_true(_press_choice("은화 100개"))
	assert_eq(GameState.wallet.count(Money.GOLD_UNIT), 1)
	game.menus.close_all()
	# 밀림 관문
	game.change_region(RegionDB.JUNGLE)
	await wait_physics_frames(6)
	var j := game.jungle
	assert_not_null(j)
	assert_not_null(j.village, "밀림 관문이 마을이다")
	var jsmith := j.village.npc_for(&"forge")
	var jchanger := j.village.npc_for(&"changer")
	assert_not_null(jsmith)
	assert_not_null(jchanger)
	for npc: TownNpc in [jsmith, jchanger]:
		var at := Vector2(npc.global_position.x, npc.global_position.z)
		assert_lt(at.distance_to(JungleLayout.GATE), 20.0, "관문 야영지 안")
		_assert_clear(npc, j)
	game.services.talk(jsmith)
	assert_true(_press_choice("무기를 만든다"))
	assert_true(_has_row("반달 단검"), "밀림 대장간이 만드는 무기")
	assert_false(_has_row("녹슨 볼트 소총"), "밀림 몬스터는 볼트 소총을 떨어뜨리지 않는다")
	game.menus.close_all()
	game.services.talk(jchanger)
	assert_true(_press_choice("돈을 바꾼다"))
	assert_true(_has_row("모두 큰 돈으로"))
