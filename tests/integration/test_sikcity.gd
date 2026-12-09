extends TestCase
## 6지역 식시티와 식시티 포탈: 「거대 렉오」를 쓰러뜨린 캐릭터에게만 블록성 안뜰에 포탈이 보이고 탈 수 있다.
## 포탈을 타면 움집 마을에 도착하고(돌아가는 포탈도 있다), 어느 지역에 있었는지 저장된다. 고인돌·선돌·움집·돌담·망루·옛 사당이
## 서 있는 옛날 세상이고, 마을에 대장간·금전점이 있다. 적은 원시 부족 전사들과 옛날 짐승이며 레벨은 100~136이다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_sikcity"
const FOUR: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot"]
const FIVE: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_sikcity.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_sikcity.cfg"))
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
	assert_true(RegionDB.has_region(RegionDB.SIKCITY))
	assert_eq(RegionDB.region_number(RegionDB.SIKCITY), 6)
	assert_eq(RegionDB.region_name(RegionDB.SIKCITY), "식시티", "사장님이 지은 이름")
	assert_eq(RegionDB.unlock_boss(RegionDB.SIKCITY), &"giant_reko", "열쇠는 거대 렉오")
	assert_eq(RegionDB.boss_of(RegionDB.SIKCITY), &"cho_gochujang", "지역 보스는 진짜 보스 초~고추장")
	assert_false(RegionDB.is_interior(RegionDB.SIKCITY))
	assert_near(RegionDB.half_extent(RegionDB.SIKCITY) * 2.0, 896.0, 1.0, "파레고와 같은 크기")
	assert_true(RegionDB.areas(RegionDB.SIKCITY).has(&"hut_village"))
	assert_eq(RegionDB.region_of_area(&"dolmen_altar"), RegionDB.SIKCITY)
	assert_gt(RegionDB.xp_scale(RegionDB.SIKCITY), RegionDB.xp_scale(RegionDB.PAREGO), "경험치 배수가 5지역보다 크다")
	assert_false(WeaponDrops.is_end_region(RegionDB.SIKCITY), "식시티는 끝 지역이 아니다(ROYAL·GOD 없음)")


func test_sik_portal_hidden_without_reko_kill_and_opens_on_kill() -> void:
	await _start(doc_with(FOUR, RegionDB.PAREGO, "Supply_castle_site"))
	var portal := game.parego.sik_portal
	assert_not_null(portal, "블록성 안뜰에 포탈 자리가 있다")
	assert_eq(portal.destination, RegionDB.SIKCITY)
	assert_eq(portal.required_boss, &"giant_reko")
	await wait_frames(3)
	assert_false(portal.is_open_for(game.player), "「거대 렉오」를 쓰러뜨리지 않았으면 볼 수도 탈 수도 없다")
	assert_false(portal.is_shown())
	assert_false(game.use_portal(game.player, portal), "억지로 타도 안 된다")
	await wait_physics_frames(4)
	assert_not_null(game.parego, "파레고에 그대로 있다")
	assert_true(game.parego.arena.contains(portal.global_position, 0.5), "포탈은 안뜰 안에 있다")
	game.parego.arena._on_boss_died(null)
	await wait_frames(3)
	assert_true(GameState.boss_defeated(&"giant_reko"))
	assert_true(portal.is_open_for(game.player), "쓰러뜨리면 그 캐릭터는 탈 수 있다")
	assert_true(portal.is_shown())


# --- 지역 이동·저장 ---

func test_travel_to_sikcity_save_load_and_back() -> void:
	await _start(doc_with(FIVE, RegionDB.PAREGO, "Supply_castle_site"))
	var portal := game.parego.sik_portal
	await wait_frames(2)
	assert_true(portal.is_shown(), "「거대 렉오」를 쓰러뜨린 저장에는 포탈이 보인다")
	await _travel_by_portal(portal)
	var sk := game.sikcity
	assert_not_null(sk, "식시티로 옮겼다")
	assert_null(game.parego)
	assert_eq(GameState.current_region, RegionDB.SIKCITY)
	assert_true(GameState.regions_visited.has(RegionDB.SIKCITY), "새 지역 발견 기록")
	assert_eq(game.checkpoint_point, sk.gate_supply, "움집 마을 거점이 부활 지점")
	assert_lt(game.player.global_position.distance_to(sk.return_portal.global_position), 6.0, "돌아가는 포탈 앞에 선다")
	await wait_physics_frames(40)
	assert_eq(sk.current_area(), &"hut_village", "움집 마을에 도착")
	var gp := game.player.global_position
	assert_true(gp.y > sk.terrain.height_at(gp.x, gp.z) - 0.5, "땅 위에 서 있다")
	sk.day_night.advance_to(21.0)
	game.player.global_position = sk.terrain.point_at(SikLayout.VILLAGE + Vector2(6, 14)) + Vector3.UP * 0.2
	game.player.reset_physics_interpolation()
	await wait_physics_frames(20)
	assert_true(game.save_to("1"), "식시티에서 저장")
	var doc := SaveSystem.read("1")
	assert_eq(String(doc.game.region), String(RegionDB.SIKCITY), "어느 지역인지 저장된다")
	var saved_pos := game.player.global_position
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc)
	await wait_physics_frames(10)
	sk = game.sikcity
	assert_not_null(sk, "불러오면 식시티에서 시작한다")
	assert_near(game.player.global_position.distance_to(saved_pos), 0.0, 0.6, "저장한 곳")
	assert_near(sk.day_night.hour, 21.0, 0.2, "시각")
	assert_eq(String(game.checkpoint_point.name), "Supply_hut_village")
	# 밤에는 모닥불이 밝아진다.
	sk._update_night()
	assert_gt(sk.hut_village.fire_light.light_energy, 2.0, "밤에 모닥불이 밝다")
	# 쓰러지면 움집 마을에서 부활
	game.player.stats.take_damage(99999.0)
	await wait_seconds(Game.RESPAWN_DELAY + 0.5)
	assert_true(game.player.alive, "부활했다")
	assert_lt(game.player.global_position.distance_to(sk.gate_supply.respawn_transform().origin), 1.5, "마을 거점에서 다시 시작")
	# 돌아가는 포탈: 블록성 안뜰의 식시티 포탈 앞에 선다.
	await _travel_by_portal(sk.return_portal)
	assert_not_null(game.parego, "파레고로 돌아왔다")
	assert_lt(game.player.global_position.distance_to(game.parego.sik_portal.global_position), 6.0, "안뜰의 식시티 포탈 앞")


# --- 지역 구성 ---

func test_sikcity_places_and_old_world() -> void:
	await _start(doc_with(FIVE, RegionDB.SIKCITY, "Supply_hut_village"))
	var sk := game.sikcity
	assert_eq(sk.region_name(), "식시티")
	assert_ge(SikLayout.AREAS.size(), 8, "알아볼 수 있는 장소가 여럿")
	for id: StringName in SikLayout.AREAS:
		var at := SikLayout.place(id)
		assert_ne(at, Vector2.INF, "장소 %s 자리" % id)
		assert_eq(sk.area_at(at), id, "장소 %s" % id)
	# 옛날 세상: 고인돌(작은 것부터 큰 것까지)·선돌·움집·나무·바위
	var d := sk.decor
	assert_gt(d.dolmen_count, 20, "고인돌이 여럿: %d" % d.dolmen_count)
	var sizes := {}
	for item: Array in sk.layout.decor():
		if item[0] == SikLayout.Deco.DOLMEN:
			sizes[int(item[2])] = true
	assert_true(sizes.has(0) and sizes.has(1) and sizes.has(2), "작은·중간·큰 고인돌")
	assert_gt(d.menhir_count, 30, "선돌")
	assert_ge(d.hut_count, SikVillage.HUTS.size() + 5, "마을과 야영지의 움집")
	assert_gt(int(d.counts.get(SikLayout.Deco.PINE, 0)), 150, "바늘잎 숲")
	assert_gt(int(d.counts.get(SikLayout.Deco.ROCK, 0)), 20, "바위")
	assert_gt(sk.hut_village.wall_count, 30, "마을 돌담")
	assert_true(d.structures.is_in_group(RegionEncounters.NAV_SOURCE_GROUP), "움집·울타리·울은 길찾기에 들어간다")
	# 땅: 마을·제단 터는 평평, 동굴 벼랑은 높다
	var vh := sk.terrain.height_at(SikLayout.VILLAGE.x, SikLayout.VILLAGE.y)
	assert_near(sk.terrain.height_at(SikLayout.VILLAGE.x + 10.0, SikLayout.VILLAGE.y - 10.0), vh, 0.3, "마을은 평평")
	var ac := SikLayout.ARENA.get_center()
	assert_near(sk.terrain.height_at(ac.x + 20.0, ac.y + 10.0), sk.terrain.height_at(ac.x, ac.y), 0.3, "제단 터는 평평")
	var top := 0.0
	for x in range(-380, -160, 20):
		for z in range(-400, -270, 20):
			top = maxf(top, sk.terrain.height_at(x, z))
	assert_gt(top, vh + 6.0, "동굴 벼랑은 높다")
	for item: Array in sk.layout.decor():
		assert_false(SikLayout.in_arena_site(item[1], 2.0), "제단 터에 장식이 없다(%s)" % item[1])
	# 거점·비콘
	assert_not_null(sk.supply_point_by_name("Supply_hut_village"))
	for id: StringName in SikLayout.BEACONS:
		assert_not_null(sk.supply_point_by_name("Supply_%s" % id), "비콘 %s" % id)
		assert_true(sk.layout.is_open_ground(SikLayout.BEACONS[id], 1.0), "비콘 %s는 열린 땅에 있다" % id)
	assert_not_null(sk.map_texture(), "지도 그림")
	# 무리: 막힌 자리·제단 울 안에 서지 않고, 이 지역 종만 있다(Lv 100~136).
	assert_gt(sk.encounters_node.groups.size(), 50, "넓은 들판의 무리")
	var kinds := {}
	for g in sk.encounters_node.groups:
		var gp := Vector2(g.global_position.x, g.global_position.z)
		assert_false(sk.layout.blocked(gp, 0.5), "무리 %s가 나무·바위 속에 있다" % g.name)
		assert_false(SikLayout.in_arena(gp, 4.0), "무리 %s가 제단 울 안에 있다" % g.name)
	for spec: Array in sk.layout.encounter_specs():
		for m: Array in spec[2]:
			kinds[StringName(m[0])] = true
	for id: StringName in kinds:
		assert_true(SikSpecies.OUTDOOR.has(id), "식시티 종만: %s" % id)
		var lv := GameDB.enemy(id).level
		assert_true(lv >= 100 and lv <= 136, "%s Lv %d" % [id, lv])
	for id: StringName in SikSpecies.OUTDOOR:
		assert_true(kinds.has(id), "들판에 %s가 있다" % id)
	for i in 240:
		await wait_physics_frames(1)
		if sk.encounters_node.is_baked():
			break
	assert_true(sk.encounters_node.is_baked(), "플레이어 둘레 길찾기 칸을 구웠다")
	await wait_frames(2)
	assert_true(game.hud._area_label.text.begins_with("식시티"), "지역 이름: %s" % game.hud._area_label.text)


func test_hut_village_has_forge_and_changer() -> void:
	await _start(doc_with(FIVE, RegionDB.SIKCITY, "Supply_hut_village"))
	var sk := game.sikcity
	assert_true(RegionVillage.has_village(RegionDB.SIKCITY))
	assert_eq(RegionVillage.village_name(RegionDB.SIKCITY), "움집 마을")
	var smith := sk.village.npc_for(&"forge")
	var changer := sk.village.npc_for(&"changer")
	assert_not_null(smith, "대장간 주인")
	assert_not_null(changer, "금전점 주인")
	assert_eq(smith.region, RegionDB.SIKCITY)
	assert_true(Forge.has_forge(RegionDB.SIKCITY))
	assert_ne(Forge.weapons_for(RegionDB.SIKCITY), Forge.weapons_for(RegionDB.PAREGO), "5지역과 다른 무기를 만든다")
	for base in Forge.weapons_for(RegionDB.SIKCITY):
		var from_here := false
		for e in WeaponDrops.sources_of(base):
			if MonsterCatalog.SPECIES_REGION.get(e, &"") == RegionDB.SIKCITY:
				from_here = true
		assert_true(from_here, "움집 대장간의 %s는 이 지역 몬스터가 떨어뜨린다" % base)
	assert_lt(Vector2(sk.gate_supply.global_position.x, sk.gate_supply.global_position.z).distance_to(SikLayout.VILLAGE), 20.0,
		"거점은 마을 안")
	# 대장간: 식시티 재료로 식시티 무기가 나온다.
	GameState.add_item(&"mammoth_tusk", 4)
	game.services.talk(smith)
	assert_true(_press_choice("무기를 만든다"), "대장간 메뉴")
	game.services.add_forge_material(&"mammoth_tusk", 4)
	game.services.open_forge(smith)
	assert_true(_press_choice("만들기!"), "만들기 단추")
	assert_eq(GameState.bag.size(), 1, "무기가 가방으로")
	assert_true(Forge.weapons_for(RegionDB.SIKCITY).has(GameState.bag[0].base_id), "식시티 대장간 무기 가운데 하나")
	game.menus.close_all()
	GameState.add_silver(300)
	game.services.talk(changer)
	assert_true(_press_choice("돈을 바꾼다"))
	assert_true(_press_choice("은화 100개"))
	assert_eq(GameState.wallet.count(Money.GOLD_UNIT), 1)
	game.menus.close_all()
	await wait_frames(2)


## 재료·무기·칭호 표: 모든 재료에 형태군이 있고, 보스 보상 무기 둘은 전설~유니크로 나온다.
func test_drops_and_rewards_tables() -> void:
	for id: StringName in SikItems.ITEMS:
		assert_true(ItemDB.has_item(id), "%s가 ItemDB에 있다" % id)
		assert_ne(MaterialLoot.form_of(id), -1, "%s 형태군" % id)
	for id: StringName in SikSpecies.ENEMIES.map(func(e: EnemyData) -> StringName: return e.id):
		assert_true(ItemDB.DROPS.has(id), "%s 재료 드롭" % id)
		assert_true(ItemDB.SILVER.has(id), "%s 은화" % id)
	assert_true(ItemDB.is_core(&"cho_core"), "보스 핵")
	# 초~고추장을 잡고 나온 무기(초고추장 무기)만 얻을 수 있다(사장님 결정). 고추장 무기는 보상·드롭 표·대장간 어디에도 없다.
	var id := &"cho_chili_greatblade"
	assert_true(WeaponDrops.BOSS_REWARDS.has(id), "%s는 보스 보상 무기" % id)
	for i in 30:
		var it := WeaponDrops.named_item(id)
		assert_not_null(it)
		assert_true(it.rarity >= ItemRarity.Tier.LEGENDARY and it.rarity <= ItemRarity.Tier.UNIQUE, "%s 전설~유니크" % id)
	assert_eq(WeaponDrops.boss_first_kill(&"cho_gochujang").custom_name, "초~고추장의 고추 대검", "처음 쓰러뜨리면 그 자리에 초고추장 무기")
	assert_null(SikDrops.boss_stored(&"cho_gochujang"), "공방 창고로 가는 무기는 없다")
	var lure := SikDrops.CHIEF_LURE
	assert_false(WeaponDrops.BOSS_REWARDS.has(lure), "고추장 무기는 보스 보상이 아니다")
	for table: Dictionary in [WeaponDrops.BOSS_FIRST_KILL, WeaponDrops.BOSS_STORED, SikDrops.BOSS_FIRST_KILL, SikDrops.BOSS_STORED]:
		for boss_id: StringName in table:
			assert_ne(table[boss_id], lure, "보스 %s 보상이 고추장 무기가 아니다" % boss_id)
	for enemy_id: StringName in SikDrops.TABLE:
		for entry: Dictionary in SikDrops.TABLE[enemy_id]:
			assert_ne(entry.get("named", &""), lure, "%s 드롭 표에 고추장 무기가 없다" % enemy_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 200:
		var made := Forge.make(RegionDB.SIKCITY, {&"cho_core": 1, &"mammoth_tusk": 3}, rng)
		assert_true(made == null or made.custom_name != SikDrops.lure_name(), "대장간이 고추장 무기를 만들지 않는다")
	assert_eq(TitleDB.title_name(&"chapter6_diploma"), "챕터 6 수료증")
	assert_eq(TitleDB.title_name(&"cho_emptier"), "초고추장을 비운 자")
	var elk := WeaponDrops.roll(&"giant_elk", 1.0, true, RandomNumberGenerator.new())
	assert_eq(elk.size(), 1, "큰뿔사슴을 처음 쓰러뜨리면 이름 있는 무기를 반드시")
	assert_eq(elk[0].custom_name, "큰뿔 손도끼")


## 털코뿔소의 연속 돌진: 다 마친 돌진 뒤 상대 쪽으로 다시 방향을 잡고 세 번까지 이어서 돌진한다(벽에 부딪히면 끊긴다).
func test_rhino_chains_three_charges() -> void:
	await _start(doc_with(FIVE, RegionDB.SIKCITY, "Supply_hut_village"))
	var sk := game.sikcity
	var p := game.player
	var at := SikLayout.VILLAGE + Vector2(0, -60)
	p.global_position = sk.terrain.point_at(at + Vector2(0, -10)) + Vector3.UP * 0.2
	p.reset_physics_interpolation()
	var r := EnemyBody.create(&"woolly_rhino") as SikBeast
	sk.add_child(r)
	r.global_position = sk.terrain.point_at(at) + Vector3.UP * 0.1
	r.reset_physics_interpolation()
	await wait_physics_frames(2)
	r.alert(p)
	r.target = p
	var charge: EnemyAttackData = null
	for a in r.data.attacks:
		if a.id == &"rhino_charge":
			charge = a
	assert_not_null(charge)
	r._start_attack(charge)
	assert_eq(r.chain_count, 1, "첫 돌진")
	r._end_attack(true)
	assert_eq(r.chain_count, 2, "두 번째 돌진이 곧바로 이어진다")
	assert_eq(String(r._attack.id), "rhino_charge")
	assert_lt(r._attack_timer, charge.windup * 0.7, "이어지는 돌진은 전조가 짧다")
	r._end_attack(true)
	assert_eq(r.chain_count, 3, "세 번째 돌진")
	r._end_attack(true)
	assert_null(r._attack, "세 번에서 끝난다")
	assert_true(r._cooldowns.has(&"rhino_charge"), "다 마치면 재사용 대기")
	# 벽에 부딪히면 끊긴다.
	r._cooldowns.clear()
	r._set_state(Enemy.State.CHASE)
	r._start_attack(charge)
	r._crash(1.0)
	assert_eq(r.chain_count, 1, "부딪히면 이어지지 않는다")
	assert_eq(r.state, Enemy.State.STUNNED)
	r.queue_free()


func _press_choice(text_part: String) -> bool:
	for b in game.menus.choice_menu._list.get_children():
		if b is Button and not b.disabled and b.text.contains(text_part) and not b.is_queued_for_deletion():
			b.pressed.emit()
			return true
	return false
