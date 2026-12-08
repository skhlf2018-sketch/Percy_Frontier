extends TestCase
## 5지역 파레고와 파레고 포탈: 「파멸된 로봇」을 쓰러뜨린 캐릭터에게만 기계성 왕좌의 방에 포탈이 보이고 탈 수 있다.
## 포탈을 타면 블록 마을에 도착하고(돌아가는 포탈도 있다), 어느 지역에 있었는지 저장된다. 땅·나무·집·바위가 모두
## 돌기 달린 블록이고, 마을에 대장간·금전점이 있다. 적은 모두 블록을 조립해 만든 몬스터다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_parego"
const FOUR: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot"]
const THREE: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_parego.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_parego.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(doc := {}) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)


static func doc_with(bosses: Array[StringName], region: StringName, checkpoint: String) -> Dictionary:
	return preload("res://tests/integration/test_city.gd").doc_with(bosses, region, checkpoint)


func _stand_before(p: Player, portal: RegionPortal) -> void:
	var t := portal.exit_transform()
	p.global_position = t.origin + Vector3.UP * 0.1
	p.yaw = atan2(-(portal.global_position.x - t.origin.x), -(portal.global_position.z - t.origin.z))
	p.pitch = 0.0
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func _travel_by_portal(portal: RegionPortal) -> void:
	_stand_before(game.player, portal)
	await wait_physics_frames(6)
	assert_eq(game.player.interaction_target, portal, "포탈 앞에서 E 안내가 뜬다")
	game.player.try_interact()
	await wait_physics_frames(8)


# --- 지역 등록과 포탈 자격 ---

func test_region_registered() -> void:
	assert_true(RegionDB.has_region(RegionDB.PAREGO))
	assert_eq(RegionDB.region_number(RegionDB.PAREGO), 5)
	assert_eq(RegionDB.region_name(RegionDB.PAREGO), "파레고", "사장님이 지은 이름")
	assert_eq(RegionDB.unlock_boss(RegionDB.PAREGO), &"ruined_robot", "열쇠는 파멸된 로봇")
	assert_false(RegionDB.is_interior(RegionDB.PAREGO))
	assert_near(RegionDB.half_extent(RegionDB.PAREGO) * 2.0, 896.0, 1.0, "포르스 시티와 같은 크기")
	assert_true(RegionDB.areas(RegionDB.PAREGO).has(&"brick_village"))
	assert_eq(RegionDB.region_of_area(&"rainbow_towers"), RegionDB.PAREGO)
	assert_false(WeaponDrops.is_end_region(RegionDB.PAREGO), "파레고는 끝 지역이 아니다(ROYAL·GOD 없음)")


func test_parego_portal_hidden_without_ruined_robot_kill() -> void:
	await _start(doc_with(THREE, RegionDB.CITADEL, "Supply_throne_ante"))
	var portal := game.citadel.parego_portal
	assert_not_null(portal, "왕좌의 방에 포탈 자리가 있다")
	assert_eq(portal.destination, RegionDB.PAREGO)
	assert_eq(portal.required_boss, &"ruined_robot")
	await wait_frames(3)
	assert_false(portal.is_open_for(game.player), "「파멸된 로봇」을 쓰러뜨리지 않았으면 볼 수도 탈 수도 없다")
	assert_false(portal.is_shown())
	assert_eq(portal.collision_layer, 0, "상호작용 판정이 없다")
	assert_false(game.use_portal(game.player, portal), "억지로 타도 안 된다")
	await wait_physics_frames(4)
	assert_not_null(game.citadel, "기계성에 그대로 있다")
	assert_null(game.parego)
	assert_eq(portal.label_text, "파레고 포탈")
	assert_true(game.citadel.arena.contains(portal.global_position, 0.5), "포탈은 왕좌의 방 안에 있다")


func test_portal_opens_when_ruined_robot_dies() -> void:
	await _start(doc_with(THREE, RegionDB.CITADEL, "Supply_throne_ante"))
	var portal := game.citadel.parego_portal
	game.citadel.arena._on_boss_died(null)
	await wait_frames(3)
	assert_true(GameState.boss_defeated(&"ruined_robot"))
	assert_true(portal.is_open_for(game.player), "쓰러뜨리면 그 캐릭터는 탈 수 있다")
	assert_true(portal.is_shown())


# --- 지역 이동·저장 ---

func test_travel_to_parego_save_load_and_back() -> void:
	await _start(doc_with(FOUR, RegionDB.CITADEL, "Supply_throne_ante"))
	var portal := game.citadel.parego_portal
	await wait_frames(2)
	assert_true(portal.is_shown(), "「파멸된 로봇」을 쓰러뜨린 저장에는 포탈이 보인다")
	await _travel_by_portal(portal)
	var pg := game.parego
	assert_not_null(pg, "파레고로 옮겼다")
	assert_null(game.citadel)
	assert_eq(GameState.current_region, RegionDB.PAREGO)
	assert_true(GameState.regions_visited.has(RegionDB.PAREGO), "새 지역 발견 기록")
	assert_eq(game.checkpoint_point, pg.gate_supply, "블록 마을 거점이 부활 지점")
	assert_lt(game.player.global_position.distance_to(pg.return_portal.global_position), 6.0, "돌아가는 포탈 앞에 선다")
	await wait_physics_frames(40)
	assert_eq(pg.current_area(), &"brick_village", "블록 마을에 도착")
	var gp := game.player.global_position
	assert_true(gp.y > pg.terrain.height_at(gp.x, gp.z) - 0.5, "땅 위에 서 있다")
	# 저장하고 다시 불러오면 파레고에서 시작한다.
	pg.day_night.advance_to(21.0)
	game.player.global_position = pg.terrain.point_at(ParegoLayout.VILLAGE + Vector2(6, 14)) + Vector3.UP * 0.2
	game.player.reset_physics_interpolation()
	await wait_physics_frames(20)
	assert_true(game.save_to("1"), "파레고에서 저장")
	var doc := SaveSystem.read("1")
	assert_eq(String(doc.game.region), String(RegionDB.PAREGO), "어느 지역인지 저장된다")
	var saved_pos := game.player.global_position
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc)
	await wait_physics_frames(10)
	pg = game.parego
	assert_not_null(pg, "불러오면 파레고에서 시작한다")
	assert_near(game.player.global_position.distance_to(saved_pos), 0.0, 0.6, "저장한 곳")
	assert_near(pg.day_night.hour, 21.0, 0.2, "시각")
	assert_eq(String(game.checkpoint_point.name), "Supply_brick_village")
	# 밤에는 마을 등불이 켜진다.
	pg._update_night()
	assert_gt(pg.brick_village.lamps[0].light_energy, 0.5, "밤에 블록 등불이 켜진다")
	# 쓰러지면 블록 마을에서 부활
	game.player.stats.take_damage(99999.0)
	await wait_seconds(Game.RESPAWN_DELAY + 0.5)
	assert_true(game.player.alive, "부활했다")
	assert_lt(game.player.global_position.distance_to(pg.gate_supply.respawn_transform().origin), 1.5, "마을 거점에서 다시 시작")
	# 돌아가는 포탈: 기계성 왕좌의 방 포탈 앞에 서고, 왕좌의 방 앞 거점이 부활 지점이 된다.
	await _travel_by_portal(pg.return_portal)
	assert_not_null(game.citadel, "기계성으로 돌아왔다")
	assert_lt(game.player.global_position.distance_to(game.citadel.parego_portal.global_position), 6.0, "왕좌 옆 파레고 포탈 앞")
	assert_eq(String(game.checkpoint_point.name), "Supply_throne_ante", "왕좌의 방 앞 거점이 부활 지점")


# --- 지역 구성 ---

func test_parego_places_and_layout() -> void:
	await _start(doc_with(FOUR, RegionDB.PAREGO, "Supply_brick_village"))
	var pg := game.parego
	assert_eq(pg.region_name(), "파레고")
	assert_ge(ParegoLayout.AREAS.size(), 8, "알아볼 수 있는 장소가 여럿")
	for id: StringName in ParegoLayout.AREAS:
		var at := ParegoLayout.place(id)
		assert_ne(at, Vector2.INF, "장소 %s 자리" % id)
		assert_eq(pg.area_at(at), id, "장소 %s" % id)
	# 모두 블록: 나무·바위·꽃·탑·흩어진 블록, 무지개 다리, 가장자리 블록 산
	var d := pg.decor
	assert_gt(int(d.counts.get(ParegoLayout.Deco.TREE_ROUND, 0)) + int(d.counts.get(ParegoLayout.Deco.TREE_PINE, 0)), 150, "블록 나무가 많다")
	assert_gt(int(d.counts.get(ParegoLayout.Deco.ROCK, 0)), 20, "블록 바위")
	assert_gt(int(d.counts.get(ParegoLayout.Deco.FLOWER, 0)), 100, "꽃 블록")
	assert_gt(d.tower_count, 10, "무지개 탑 언덕의 블록 탑")
	assert_gt(d.mountain_count, 30, "가장자리 블록 산")
	assert_lt(d.triangles, 3000000, "삼각형 수(성능): %d" % d.triangles)
	# 블록 장식은 반들한 플라스틱 재질이고, 멀리서는 돌기를 뺀다(LOD).
	var with_lod := 0
	for c in d.get_children():
		var mi := c as MeshInstance3D
		if mi and String(mi.name).begins_with("Bricks_"):
			assert_eq(mi.material_override, ParegoKit.plastic_material(), "%s: 플라스틱" % mi.name)
			assert_true(ParegoKit.plastic_material().vertex_color_is_srgb, "정점 색은 sRGB")
			if mi.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_INDEX:
				with_lod += 1
	assert_gt(with_lod, 10, "블록 메시")
	# 땅은 계단(판 두 장 단위)이다: 언덕은 높고 마을·호수·성터는 평평하다.
	var hill := pg.terrain.height_at(ParegoLayout.HILLS.get_center().x, ParegoLayout.HILLS.get_center().y)
	assert_near(fmod(hill, ParegoLayout.STEP), 0.0, 0.01, "땅 높이는 판 두 장 단위")
	var top := 0.0
	for x in range(140, 380, 20):
		for z in range(-100, 110, 20):
			top = maxf(top, pg.terrain.height_at(x, z))
	assert_gt(top, 4.0, "블록 바위 언덕은 높다")
	assert_near(pg.terrain.height_at(ParegoLayout.VILLAGE.x, ParegoLayout.VILLAGE.y), 0.0, 0.01, "마을은 평평")
	assert_near(pg.terrain.height_at(ParegoLayout.LAKE.x, ParegoLayout.LAKE.y), 0.0, 0.01, "호수는 평평")
	assert_near(pg.terrain.height_at(ParegoLayout.CASTLE.get_center().x, ParegoLayout.CASTLE.get_center().y), 0.0, 0.01, "성터는 평평")
	# 성터(블록성과 앞마당): 나무·바위가 없다.
	for item: Array in pg.layout.decor():
		var p: Vector2 = item[1]
		assert_false(ParegoLayout.in_castle_site(p, 2.0), "성터에 장식이 없다(%s)" % p)
	# 거점·비콘
	for name: String in ["Supply_brick_village", "Supply_flower_meadow", "Supply_brick_forest", "Supply_block_hills",
			"Supply_plate_lake", "Supply_toy_yard", "Supply_rainbow_towers", "Supply_castle_site"]:
		assert_not_null(pg.supply_point_by_name(name), name)
	for id: StringName in ParegoLayout.BEACONS:
		assert_true(pg.layout.is_open_ground(ParegoLayout.BEACONS[id], 1.0), "비콘 %s는 열린 땅에 있다" % id)
		assert_true(pg.layout.on_path(ParegoLayout.BEACONS[id], 0.5), "비콘 %s는 타일 길 위" % id)
	assert_not_null(pg.map_texture(), "지도 그림")
	GameState.reveal_map(ParegoLayout.BEACONS[&"flower_meadow"], 20.0)
	var targets := game.travel_targets(pg.gate_supply)
	assert_true(targets.has(pg.supply_point_by_name("Supply_flower_meadow")), "가 본 비콘으로 공명 이동")
	# 지연 생성 무리와 길찾기 칸, 무리는 막힌 자리·성 안에 서지 않는다. 성터에는 성문 양옆의 흔들 블록탑 둘만 선다.
	assert_gt(pg.encounters_node.groups.size(), 60, "넓은 들판의 무리")
	assert_lt(pg.encounters_node.spawned_count(), pg.encounters_node.groups.size() / 2, "멀리 있는 무리는 아직 만들지 않는다")
	var site_guards := 0
	for g in pg.encounters_node.groups:
		var gp := Vector2(g.global_position.x, g.global_position.z)
		assert_false(pg.layout.blocked(gp, 0.5), "무리 %s가 나무·바위 속에 있다" % g.name)
		assert_false(ParegoLayout.in_castle(gp, 4.0), "무리 %s가 블록성 안이나 성벽에 있다" % g.name)
		if ParegoLayout.in_castle_site(gp):
			site_guards += 1
			assert_true(String(g.name).contains("brick_tower"), "성터에는 성문 지킴이 흔들 블록탑만(%s)" % g.name)
	assert_eq(site_guards, 2, "성문 양옆의 흔들 블록탑 둘")
	for i in 240:
		await wait_physics_frames(1)
		if pg.encounters_node.is_baked():
			break
	assert_true(pg.encounters_node.is_baked(), "플레이어 둘레 길찾기 칸을 구웠다")
	game.menus.open_status(StatusWindow.TAB_MAP)
	await wait_frames(3)
	assert_eq(game.menus.status_window._map_view.field, pg, "지도가 파레고를 보인다")
	game.menus.close_all()
	await wait_frames(2)
	assert_true(game.hud._area_label.text.begins_with("파레고"), "지역 이름: %s" % game.hud._area_label.text)


## 적은 모두 블록 몬스터다: 파레고의 무리에는 블록 종만 있고, 「합체 블록 거인」은 들판에 없다(합체로만 나온다).
func test_all_enemies_are_brick_monsters() -> void:
	var layout := ParegoLayout.new()
	var seen := {}
	for spec: Array in layout.encounter_specs():
		for m: Array in spec[2]:
			seen[StringName(m[0])] = true
	for id: StringName in seen:
		assert_true(ParegoSpecies.OUTDOOR.has(id), "파레고 무리의 %s는 블록 종" % id)
	for id: StringName in ParegoSpecies.OUTDOOR:
		assert_true(seen.has(id), "%s가 파레고 어딘가에 산다" % id)
	assert_false(seen.has(ParegoSpecies.MERGED), "합체 블록 거인은 들판에 두지 않는다")
	for id: StringName in ParegoSpecies.ALL:
		var d := GameDB.enemy(id)
		assert_eq(d.bleed_mult, 0.0, "%s: 블록은 피를 흘리지 않는다" % id)
		assert_eq(d.poison_mult, 0.0, "%s: 블록은 독이 듣지 않는다" % id)
		assert_gt(d.burn_mult, 1.0, "%s: 플라스틱이라 불에 약하다" % id)
		assert_eq(MonsterCatalog.SPECIES_REGION.get(id, &""), RegionDB.PAREGO, "%s는 파레고 종" % id)
		assert_ge(d.level, 75, "%s: 파레고 레벨대(Lv 75~98, 사장님 결정)" % id)
		assert_le(d.level, 98, "%s 레벨" % id)
		assert_gt(d.level, GameDB.enemy(&"scrap_golem").level, "%s: 4지역 몬스터(최고 Lv 73)보다 높다" % id)
		# 상표 이름을 쓰지 않는다.
		for bad: String in brand_words():
			var plain := (d.display_name + " " + d.description).replace("파레고", "")
			assert_false(plain.contains(bad), "%s: 상표 이름을 쓰지 않는다" % id)
	assert_eq(GameDB.enemy(&"rainbow_dragon").appears, "day", "무지개 블록 용은 낮에만")


## 게임 안 글자에 실제 장난감 상표 이름이 없다(지역 이름 「파레고」만 사장님이 지은 그대로).
func test_no_toy_brand_names() -> void:
	var texts: Array[String] = []
	for id: StringName in ParegoItems.ITEMS:
		texts.append(String(ParegoItems.ITEMS[id].name))
		texts.append(String(ParegoItems.ITEMS[id].desc))
	for id: StringName in ParegoDrops.NAMED:
		texts.append(String(ParegoDrops.NAMED[id].name))
	for id: StringName in ParegoLayout.AREAS:
		texts.append(String(ParegoLayout.AREAS[id]))
	for id: StringName in ParegoLayout.BEACON_NAMES:
		texts.append(String(ParegoLayout.BEACON_NAMES[id]))
	texts.append(RegionDB.region_subtitle(RegionDB.PAREGO))
	texts.append(RegionVillage.village_name(RegionDB.PAREGO))
	for t in texts:
		# 지역 이름 「파레고」(사장님이 지은 이름)만 빼고 본다.
		var plain := t.replace("파레고", "")
		for bad: String in brand_words():
			assert_false(plain.contains(bad), "상표 이름이 없다: %s" % t)


# --- 블록 마을 ---

func test_brick_village_has_forge_and_changer() -> void:
	await _start(doc_with(FOUR, RegionDB.PAREGO, "Supply_brick_village"))
	var pg := game.parego
	assert_true(RegionVillage.has_village(RegionDB.PAREGO))
	assert_eq(RegionVillage.village_name(RegionDB.PAREGO), "블록 마을")
	assert_not_null(pg.village, "마을 시설")
	var smith := pg.village.npc_for(&"forge")
	var changer := pg.village.npc_for(&"changer")
	assert_not_null(smith, "대장간 주인")
	assert_not_null(changer, "금전점 주인")
	assert_eq(smith.region, RegionDB.PAREGO, "대장간은 파레고 무기를 만든다")
	assert_true(Forge.has_forge(RegionDB.PAREGO))
	assert_ne(Forge.weapons_for(RegionDB.PAREGO), Forge.weapons_for(RegionDB.CITY), "4지역과 다른 무기를 만든다")
	for base in Forge.weapons_for(RegionDB.PAREGO):
		var from_here := false
		for e in WeaponDrops.sources_of(base):
			if MonsterCatalog.SPECIES_REGION.get(e, &"") == RegionDB.PAREGO:
				from_here = true
		assert_true(from_here, "블록 마을 대장간의 %s는 이 지역 몬스터가 떨어뜨린다" % base)
	# 블록 마을: 블록 집·분수·등불
	assert_eq(pg.brick_village.house_count, ParegoVillage.HOUSES.size(), "블록 집")
	assert_gt(pg.brick_village.brick_count, 300, "블록을 쌓아 지었다")
	assert_eq(String(pg.gate_supply.name), "Supply_brick_village")
	assert_lt(Vector2(pg.gate_supply.global_position.x, pg.gate_supply.global_position.z).distance_to(ParegoLayout.VILLAGE), 20.0,
		"거점은 마을 안")
	# 노점은 장난감 플라스틱
	for stall in pg.village.stalls:
		var plastic := 0
		for g in stall.find_children("*", "MeshInstance3D", true, false):
			if (g as MeshInstance3D).material_override == ParegoKit.plastic_material():
				plastic += 1
		assert_gt(plastic, 0, "%s: 플라스틱 노점" % stall.name)
	# 대장간: 파레고 블록 재료로 파레고 무기가 나온다.
	GameState.add_item(&"cornerstone", 10)
	game.services.talk(smith)
	assert_true(_press_choice("무기를 만든다"), "대장간 메뉴")
	game.services.add_forge_material(&"cornerstone", 10)
	game.services.open_forge(smith)
	assert_true(_press_choice("만들기!"), "만들기 단추")
	assert_eq(GameState.bag.size(), 1, "무기가 가방으로")
	assert_true(Forge.weapons_for(RegionDB.PAREGO).has(GameState.bag[0].base_id), "파레고 대장간 무기 가운데 하나")
	game.menus.close_all()
	# 금전점
	GameState.add_silver(300)
	game.services.talk(changer)
	assert_true(_press_choice("돈을 바꾼다"))
	assert_true(_press_choice("은화 100개"))
	assert_eq(GameState.wallet.count(Money.GOLD_UNIT), 1)
	game.menus.close_all()
	await wait_frames(2)


func _press_choice(text_part: String) -> bool:
	for b in game.menus.choice_menu._list.get_children():
		if b is Button and not b.disabled and b.text.contains(text_part) and not b.is_queued_for_deletion():
			b.pressed.emit()
			return true
	return false


## 쓰지 않는 상표 이름(지역 이름 「파레고」에서 앞 글자를 뗀 두 글자와 그 영문 표기). 글자 그대로 적지 않으려고 만들어 쓴다.
static func brand_words() -> Array[String]:
	var en := String.chr(76) + String.chr(69) + String.chr(71) + String.chr(79)
	return ["파레고".substr(1), en, en.capitalize(), en.to_lower()]
