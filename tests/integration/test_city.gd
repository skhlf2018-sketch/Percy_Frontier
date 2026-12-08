extends TestCase
## 4지역 포르스 시티와 시티 포탈: 「동물의 왕-국」을 쓰러뜨린 캐릭터에게만 짐승왕의 광장에 포탈이 보이고 탈 수 있다.
## 포탈을 타면 홀로그램 마을에 도착하고(돌아가는 포탈도 있다), 어느 지역에 있었는지 저장되며, 나침반 해골은 보스가 있는
## 기계성 성문을 가리킨다. 마을은 홀로그램(집·간판·주민)이고 대장간·금전점이 있다. 적은 모두 로봇이다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_city"

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_city.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_city.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(doc := {}) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)


## 보스 기록을 채운 저장 문서. region에서 시작한다.
static func doc_with(bosses: Array[StringName], region: StringName, checkpoint: String) -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "네온"
	for b in bosses:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(region), "state": GameState.to_dict(),
		"player": {}, "checkpoint": checkpoint, "time": 10.0}}
	GameState.reset_session()
	return doc


const THREE: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom"]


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
	assert_true(RegionDB.has_region(RegionDB.CITY))
	assert_true(RegionDB.has_region(RegionDB.CITADEL))
	assert_eq(RegionDB.region_number(RegionDB.CITY), 4)
	assert_eq(RegionDB.region_name(RegionDB.CITY), "포르스 시티")
	assert_eq(RegionDB.unlock_boss(RegionDB.CITY), &"beast_kingdom", "열쇠는 동물의 왕-국")
	assert_eq(RegionDB.boss_of(RegionDB.CITY), &"ruined_robot")
	assert_eq(RegionDB.parent_of(RegionDB.CITADEL), RegionDB.CITY, "기계성은 포르스 시티의 실내 구역")
	assert_true(RegionDB.is_interior(RegionDB.CITADEL))
	assert_near(RegionDB.half_extent(RegionDB.CITY) * 2.0, 896.0, 1.0, "써디 정글과 같은 크기")
	assert_true(RegionDB.areas(RegionDB.CITY).has(&"holo_village"))
	assert_eq(RegionDB.region_of_area(&"pit_hall"), RegionDB.CITADEL)


func test_city_portal_hidden_without_kingdom_kill() -> void:
	await _start(doc_with([&"mire_maw", &"sphinx"] as Array[StringName], RegionDB.JUNGLE, "Supply_beast_plaza"))
	var portal := game.jungle.city_portal
	assert_not_null(portal, "짐승왕의 광장에 포탈 자리가 있다")
	assert_eq(portal.destination, RegionDB.CITY)
	assert_eq(portal.required_boss, &"beast_kingdom")
	await wait_frames(3)
	assert_false(portal.is_open_for(game.player), "「동물의 왕-국」을 쓰러뜨리지 않았으면 볼 수도 탈 수도 없다")
	assert_false(portal.is_shown())
	assert_eq(portal.collision_layer, 0, "상호작용 판정이 없다")
	assert_false(game.use_portal(game.player, portal), "억지로 타도 안 된다")
	await wait_physics_frames(4)
	assert_not_null(game.jungle, "정글에 그대로 있다")
	assert_null(game.city)
	assert_eq(portal.label_text, "포르스 시티 포탈")
	var plaza := Vector2(game.jungle.arena.center.x, game.jungle.arena.center.z)
	assert_lt(Vector2(portal.global_position.x, portal.global_position.z).distance_to(plaza), JungleLayout.PLAZA_RADIUS,
		"포탈은 짐승왕의 광장 안에 있다")


func test_portal_opens_when_kingdom_dies() -> void:
	await _start(doc_with([&"mire_maw", &"sphinx"] as Array[StringName], RegionDB.JUNGLE, "Supply_beast_plaza"))
	var portal := game.jungle.city_portal
	game.jungle.arena._on_boss_died(null)
	await wait_frames(3)
	assert_true(GameState.boss_defeated(&"beast_kingdom"))
	assert_true(portal.is_open_for(game.player), "쓰러뜨리면 그 캐릭터는 탈 수 있다")
	assert_true(portal.is_shown())


# --- 지역 이동·저장 ---

func test_travel_to_city_save_load_and_back() -> void:
	await _start(doc_with(THREE, RegionDB.JUNGLE, "Supply_beast_plaza"))
	var portal := game.jungle.city_portal
	await wait_frames(2)
	assert_true(portal.is_shown(), "「동물의 왕-국」을 쓰러뜨린 저장에는 포탈이 보인다")
	await _travel_by_portal(portal)
	var c := game.city
	assert_not_null(c, "포르스 시티로 옮겼다")
	assert_null(game.jungle)
	assert_eq(GameState.current_region, RegionDB.CITY)
	assert_true(GameState.regions_visited.has(RegionDB.CITY), "새 지역 발견 기록")
	assert_eq(game.checkpoint_point, c.gate_supply, "홀로그램 마을 거점이 부활 지점")
	assert_lt(game.player.global_position.distance_to(c.return_portal.global_position), 6.0, "돌아가는 포탈 앞에 선다")
	await wait_physics_frames(40)
	assert_eq(c.current_area(), &"holo_village", "홀로그램 마을에 도착")
	assert_true(game.player.global_position.y > c.terrain.height_at(game.player.global_position.x, game.player.global_position.z) - 0.5,
		"땅 위에 서 있다")
	# 저장하고 다시 불러오면 포르스 시티에서 시작한다.
	c.day_night.advance_to(22.0)
	var spot := c.terrain.point_at(CityLayout.VILLAGE + Vector2(6, -8))
	game.player.global_position = spot + Vector3.UP * 0.2
	game.player.reset_physics_interpolation()
	await wait_physics_frames(20)
	assert_true(game.save_to("1"), "포르스 시티에서 저장")
	var doc := SaveSystem.read("1")
	assert_eq(String(doc.game.region), String(RegionDB.CITY), "어느 지역인지 저장된다")
	var saved_pos := game.player.global_position
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc)
	await wait_physics_frames(10)
	c = game.city
	assert_not_null(c, "불러오면 포르스 시티에서 시작한다")
	assert_near(game.player.global_position.distance_to(saved_pos), 0.0, 0.6, "저장한 곳")
	assert_near(c.day_night.hour, 22.0, 0.2, "시각")
	assert_eq(String(game.checkpoint_point.name), "Supply_holo_village")
	# 쓰러지면 홀로그램 마을에서 부활
	game.player.stats.take_damage(99999.0)
	await wait_seconds(Game.RESPAWN_DELAY + 0.5)
	assert_true(game.player.alive, "부활했다")
	assert_lt(game.player.global_position.distance_to(c.gate_supply.respawn_transform().origin), 1.5, "마을 거점에서 다시 시작")
	# 돌아가는 포탈: 짐승왕의 광장 포탈 앞에 서고, 광장 앞 거점이 부활 지점이 된다.
	await _travel_by_portal(c.return_portal)
	assert_not_null(game.jungle, "써디 정글로 돌아왔다")
	assert_lt(game.player.global_position.distance_to(game.jungle.city_portal.global_position), 6.0, "광장의 시티 포탈 앞")
	assert_eq(String(game.checkpoint_point.name), "Supply_beast_plaza", "광장 앞 거점이 부활 지점")


## 기계성 성문으로 드나든다(실내 구역). 안에서는 해골이 없고, 나오면 성문 앞에 선다.
func test_castle_door_to_citadel_and_back() -> void:
	await _start(doc_with(THREE, RegionDB.CITY, "Supply_castle_front"))
	var c := game.city
	var door := c.castle.door
	assert_not_null(door)
	assert_eq(door.destination, RegionDB.CITADEL)
	await wait_frames(2)
	assert_true(door.is_open_for(game.player), "성문은 누구나 지난다")
	await _travel_by_portal(door)
	var cd := game.citadel
	assert_not_null(cd, "기계성 안으로 들어왔다")
	assert_eq(GameState.current_region, RegionDB.CITADEL)
	assert_eq(cd.boss_marker(), Vector2.INF, "성 안에서는 해골이 보이지 않는다")
	assert_lt(game.player.global_position.distance_to(cd.exit_door.global_position), 6.0, "입구 성문 앞")
	assert_eq(game.checkpoint_point, cd.gate_supply)
	await _travel_by_portal(cd.exit_door)
	assert_not_null(game.city, "도시로 나왔다")
	assert_lt(game.player.global_position.distance_to(game.city.castle.door.global_position), 6.0, "기계성 성문 앞")
	assert_eq(String(game.checkpoint_point.name), "Supply_castle_front", "성 앞 거점")


# --- 지역 구성 ---

func test_city_places_and_layout() -> void:
	await _start(doc_with(THREE, RegionDB.CITY, "Supply_holo_village"))
	var c := game.city
	assert_eq(c.region_name(), "포르스 시티")
	assert_ge(CityLayout.AREAS.size(), 8, "알아볼 수 있는 장소가 여럿")
	for id: StringName in CityLayout.AREAS:
		if id == &"city_streets":
			continue
		var at := CityLayout.place(id)
		assert_ne(at, Vector2.INF, "장소 %s 자리" % id)
		assert_eq(c.area_at(at), id, "장소 %s" % id)
	assert_eq(c.area_at(Vector2(-150, -150)), &"city_streets")
	# 바둑판 찻길과 고층 건물
	assert_true(c.layout.is_road(Vector2(-96, 150)), "남북 찻길")
	assert_true(c.layout.is_road(Vector2(150, -96)), "동서 찻길")
	assert_gt(c.layout.buildings().size(), 150, "고층 건물이 많다")
	var tall := 0
	for row: Array in c.layout.buildings():
		if float(row[1]) > 80.0:
			tall += 1
	assert_gt(tall, 10, "아주 높은 빌딩(마천루)")
	assert_false(c.layout.in_building(CityLayout.VILLAGE), "마을 자리에는 건물이 없다")
	assert_gt(c.decor.sign_count, 30, "네온 간판")
	# 건물에 충돌이 있다(찻길 쪽에서 건물로 쏜 광선이 막힌다).
	var r: Rect2 = c.layout.buildings()[0][0]
	var cc := r.get_center()
	var q := PhysicsRayQueryParameters3D.create(Vector3(cc.x, 30.0, cc.y), Vector3(cc.x, -5.0, cc.y), CombatLayers.WORLD)
	await wait_physics_frames(2)
	var hit := c.get_world_3d().direct_space_state.intersect_ray(q)
	assert_false(hit.is_empty(), "건물은 막혀 있다")
	# 거점·비콘·기계성
	for name: String in ["Supply_holo_village", "Supply_neon_street", "Supply_central_plaza", "Supply_scrapyard_gate",
			"Supply_power_plant", "Supply_light_park", "Supply_tower_district", "Supply_castle_front"]:
		assert_not_null(c.supply_point_by_name(name), name)
	for id: StringName in CityLayout.BEACONS:
		assert_true(c.layout.is_open_ground(CityLayout.BEACONS[id], 1.0), "비콘 %s는 열린 땅에 있다" % id)
	assert_not_null(c.map_texture(), "지도 그림")
	GameState.reveal_map(CityLayout.BEACONS[&"central_plaza"], 20.0)
	var targets := game.travel_targets(c.gate_supply)
	assert_true(targets.has(c.supply_point_by_name("Supply_central_plaza")), "가 본 비콘으로 공명 이동")
	# 지연 생성 무리와 길찾기 칸, 무리는 건물 안에 서지 않는다.
	assert_gt(c.encounters_node.groups.size(), 60, "넓은 도시의 무리")
	assert_lt(c.encounters_node.spawned_count(), c.encounters_node.groups.size() / 2, "멀리 있는 무리는 아직 만들지 않는다")
	for g in c.encounters_node.groups:
		var p := Vector2(g.global_position.x, g.global_position.z)
		assert_false(c.layout.in_building(p, 1.0), "무리 %s가 건물 안에 있다" % g.name)
	for i in 240:
		await wait_physics_frames(1)
		if c.encounters_node.is_baked():
			break
	assert_true(c.encounters_node.is_baked(), "플레이어 둘레 길찾기 칸을 구웠다")
	game.menus.open_status(StatusWindow.TAB_MAP)
	await wait_frames(3)
	assert_eq(game.menus.status_window._map_view.field, c, "지도가 포르스 시티를 보인다")
	game.menus.close_all()
	await wait_frames(2)
	assert_true(game.hud._area_label.text.begins_with("포르스 시티"), "지역 이름: %s" % game.hud._area_label.text)


## 적은 모두 로봇이다: 도시의 무리에는 로봇 종만 있다.
func test_all_enemies_are_robots() -> void:
	var layout := CityLayout.new()
	var seen := {}
	for spec: Array in layout.encounter_specs():
		for m: Array in spec[2]:
			seen[StringName(m[0])] = true
	for id: StringName in seen:
		assert_true(CitySpecies.OUTDOOR.has(id), "도시 무리의 %s는 로봇 종" % id)
	for id: StringName in CitySpecies.OUTDOOR:
		assert_true(seen.has(id), "%s가 도시 어딘가에 산다" % id)
	for spec: Array in CitadelLayout.ENCOUNTERS:
		for m: Array in spec[2]:
			assert_true(CitySpecies.OUTDOOR.has(StringName(m[0])), "기계성 안의 %s도 로봇" % m[0])
	for id: StringName in CitySpecies.OUTDOOR + [CitySpecies.BOSS]:
		var d := GameDB.enemy(id)
		assert_eq(d.bleed_mult, 0.0, "%s: 로봇은 피를 흘리지 않는다" % id)
		assert_eq(d.poison_mult, 0.0, "%s: 로봇은 독이 듣지 않는다" % id)
		assert_eq(MonsterCatalog.SPECIES_REGION.get(id, &""), RegionDB.CITY, "%s는 포르스 시티 종" % id)
		assert_between_level(d.level, 45, 80, id)
	# 사장님이 정한 이름: 깨진 글자 그대로
	assert_eq(GameDB.enemy(&"glitch_robot").display_name, "오)?,<류]난 로#@봇")
	assert_eq(GameDB.enemy(&"robot_spider").display_name, "로봇 거미")
	assert_eq(GameDB.enemy(&"ruined_robot").display_name, "파멸된 로봇")
	assert_eq(GameDB.enemy(&"ruined_robot").attacks.size(), 0, "보스는 공격 패턴이 없다")


func assert_between_level(level: int, lo: int, hi: int, id: StringName) -> void:
	assert_ge(level, lo, "%s 레벨" % id)
	assert_le(level, hi, "%s 레벨" % id)


# --- 홀로그램 마을 ---

func test_hologram_village_has_forge_and_changer() -> void:
	await _start(doc_with(THREE, RegionDB.CITY, "Supply_holo_village"))
	var c := game.city
	assert_true(RegionVillage.has_village(RegionDB.CITY))
	assert_eq(RegionVillage.village_name(RegionDB.CITY), "홀로그램 마을")
	assert_not_null(c.village, "마을 시설")
	var smith := c.village.npc_for(&"forge")
	var changer := c.village.npc_for(&"changer")
	assert_not_null(smith, "대장간 주인")
	assert_not_null(changer, "금전점 주인")
	assert_eq(smith.region, RegionDB.CITY, "대장간은 포르스 시티 무기를 만든다")
	assert_true(Forge.has_forge(RegionDB.CITY))
	for base in Forge.weapons_for(RegionDB.CITY):
		var from_city := false
		for e in WeaponDrops.sources_of(base):
			if MonsterCatalog.SPECIES_REGION.get(e, &"") == RegionDB.CITY:
				from_city = true
		assert_true(from_city, "포르스 시티 대장간의 %s는 이 지역 로봇이 떨어뜨린다" % base)
	# 홀로그램: 집·나무·주민·시설 주인이 홀로그램 셰이더로 그려진다.
	assert_gt(c.holo.holograms.size(), 12, "홀로그램으로 그린 것이 많다")
	assert_eq(c.holo.citizens.size(), HoloVillage.CITIZENS, "홀로그램 주민")
	var holo_shader := load("res://assets/shaders/hologram.gdshader")
	for g in c.holo.holograms:
		var m := g.material_override as ShaderMaterial
		assert_not_null(m, "%s: 홀로그램 재질" % g.name)
		if m:
			assert_eq(m.shader, holo_shader, "%s: 홀로그램 셰이더" % g.name)
	var smith_geo := 0
	for g in smith.find_children("*", "GeometryInstance3D", true, false):
		if g is Label3D:
			continue
		smith_geo += 1
		assert_eq(((g as GeometryInstance3D).material_override as ShaderMaterial).shader, holo_shader, "대장장이도 홀로그램")
	assert_gt(smith_geo, 0)
	# 휴식 거점과 대장간·금전점 대화
	assert_eq(String(c.gate_supply.name), "Supply_holo_village")
	assert_lt(Vector2(c.gate_supply.global_position.x, c.gate_supply.global_position.z).distance_to(CityLayout.VILLAGE), 20.0,
		"거점은 마을 안")
	# 대장간: 4지역 로봇 재료로 4지역 무기가 나온다.
	GameState.add_item(&"shock_cell", 10)
	game.services.talk(smith)
	assert_true(_press_choice("무기를 만든다"), "대장간 메뉴")
	game.services.add_forge_material(&"shock_cell", 10)
	game.services.open_forge(smith)
	assert_true(_press_choice("만들기!"), "만들기 단추")
	assert_eq(GameState.bag.size(), 1, "무기가 가방으로")
	assert_true(Forge.weapons_for(RegionDB.CITY).has(GameState.bag[0].base_id), "포르스 시티 대장간 무기 가운데 하나")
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


# --- 나침반 해골 ---

func test_skull_marker_points_to_castle() -> void:
	await _start(doc_with(THREE, RegionDB.CITY, "Supply_holo_village"))
	var c := game.city
	var m := c.boss_marker()
	assert_ne(m, Vector2.INF, "안 잡은 보스의 해골 표식")
	assert_lt(m.distance_to(CityLayout.CASTLE_DOOR), 2.0, "기계성 성문을 가리킨다")
	await wait_frames(3)
	var skulls := 0
	for mk: Dictionary in game.hud._compass.markers:
		if mk.get("kind", &"") == &"boss":
			skulls += 1
			assert_true(String(mk.text).ends_with("m"), "거리(m)를 보인다")
	assert_eq(skulls, 1, "나침반에 해골 하나")
	GameState.record_boss(&"ruined_robot", "defeated")
	assert_eq(c.boss_marker(), Vector2.INF, "잡았으면 해골이 없다")
