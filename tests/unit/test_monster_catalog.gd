extends TestCase
## 몬스터 카탈로그 목표(일반 250 · 희귀 50 · 보스 12, 유니크는 없앰)와 수집 현황.


func after_each() -> void:
	GameState.reset_session()


func test_targets_match_design() -> void:
	assert_eq(MonsterCatalog.TARGETS[&"normal"], 250)
	assert_eq(MonsterCatalog.TARGETS[&"rare"], 50)
	assert_eq(MonsterCatalog.TARGETS[&"boss"], 12)
	assert_false(MonsterCatalog.TARGETS.has(&"unique"), "유니크 몬스터는 없앴다")
	assert_eq(MonsterCatalog.CATEGORIES, [&"normal", &"rare", &"boss"] as Array[StringName])


func test_training_dummy_is_not_counted() -> void:
	var dummy := GameDB.enemy(&"training_dummy")
	assert_false(dummy.in_catalog)
	var made := 0
	for c in MonsterCatalog.CATEGORIES:
		made += int(MonsterCatalog.progress()[c].made)
	var catalog := GameDB.ENEMIES.filter(func(e: EnemyData) -> bool: return e.in_catalog)
	assert_eq(made, catalog.size(), "카탈로그 대상만 센다")


func test_found_counts_follow_bestiary() -> void:
	var before: int = MonsterCatalog.progress()[&"normal"].found
	GameState.bestiary.record(GameDB.enemy(&"killer_rabbit"), Bestiary.Event.OBSERVE)
	assert_eq(int(MonsterCatalog.progress()[&"normal"].found), before + 1, "도감에 오르면 센다")
	GameState.bestiary.record(GameDB.enemy(&"mire_maw"), Bestiary.Event.OBSERVE)
	assert_eq(int(MonsterCatalog.progress()[&"boss"].found), 1, "보스도 도감에 오르면 센다")


func test_no_unique_monsters_remain() -> void:
	assert_null(GameDB.enemy(&"night_predator"), "밤의 포식자는 게임에서 뺐다")
	for e: EnemyData in GameDB.ENEMIES:
		assert_true(e.threat_tier <= EnemyData.ThreatTier.BOSS, "%s: 유니크 등급이 없다" % e.id)
	assert_eq(EnemyData.TIER_NAMES.size(), EnemyData.ThreatTier.size())
	var prog := MonsterCatalog.progress()
	# 1지역 퍼시 외곽권 28종(25 + 그늘 올빼미·강 가재·덩굴 아귀꽃)
	# + 2지역 세디아 16종(9 + 보물상자 미믹·사막 고블린·모래 풍뎅이·석상 수호자·미라 사제·모래 도마뱀·사막 여우)
	# + 3지역 써디 정글 10종(야외의 정글투숭이 + 7종, 보스 「동물의 왕-국」, 보스가 부르는 정글 고블린.
	#   왕의 분신은 카탈로그에 세지 않는다)
	# + 4지역 포르스 시티 8종(로봇 7종: 일반 4·강화 1·정예 1·희귀 1, 보스 「파멸된 로봇」)
	# + 5지역 파레고 9종(블록 몬스터 8종: 일반 5·강화 1·정예 1·희귀 1, 보스 「거대 렉오」)
	# + 6지역 식시티 13종(일반 6·강화 매머드·희귀 큰뿔사슴, 부하 보스 「추장추장 고~추장」은 일반으로, 보스 「고추장고추장 초~고추장」,
	#   제단 밑 「식#@싯2347..?티」의 공룡 셋: 일반 2·강화 1)
	# + 7지역 세비 7종(교도관 일반 5·정예 열쇠 든 간수장, 보스 「교도관 대표」)
	# + 8지역 「에#$이21^티*&!야」 8종(일반 5·정예 매머드_저화질·희귀 와이어프레임, 보스 「오류」 — 이름은 임시)
	assert_eq(int(prog[&"normal"].made) + int(prog[&"rare"].made) + int(prog[&"boss"].made), 28 + 16 + 10 + 8 + 9 + 13 + 7 + 8,
		"1지역 28종 + 2지역 16종 + 3지역 10종 + 4지역 8종 + 5지역 9종 + 6지역 13종 + 7지역 7종 + 8지역 8종")
	assert_false(GameDB.enemy(&"beast_kingdom_clone").in_catalog, "왕의 분신은 보스의 일부라 세지 않는다")
	assert_eq(int(prog[&"boss"].made), 8, "늪턱 구렁, 스핑크스, 동물의 왕-국, 파멸된 로봇, 거대 렉오, 고추장고추장 초~고추장, 교도관 대표, 오류")


func test_every_catalog_species_has_distinct_identity() -> void:
	# 같은 이름이나 같은 id의 종이 둘 있으면 안 된다.
	var ids := {}
	var names := {}
	for e: EnemyData in GameDB.ENEMIES:
		assert_false(ids.has(e.id), "id 중복: %s" % e.id)
		assert_false(names.has(e.display_name), "이름 중복: %s" % e.display_name)
		ids[e.id] = true
		names[e.display_name] = true



## 지역별로 채운다(§25.3): 카탈로그의 모든 종이 사는 지역이 정해져 있고, 지역별 현황이 맞다.
func test_every_species_has_region_and_region_counts() -> void:
	for e: EnemyData in GameDB.ENEMIES:
		if not e.in_catalog:
			continue
		assert_true(RegionDB.has_region(MonsterCatalog.region_of(e)), "%s: 사는 지역" % e.id)
	var percy := MonsterCatalog.region_progress(RegionDB.PERCY)
	assert_eq(int(percy[&"normal"].made), 23, "1지역 일반 23(목표 20)")
	assert_eq(int(percy[&"rare"].made), 4, "1지역 희귀 4")
	assert_eq(int(percy[&"boss"].made), 1)
	var sedia := MonsterCatalog.region_progress(RegionDB.SEDIA)
	assert_eq(int(sedia[&"normal"].made), 14, "2지역 일반 14(목표 22)")
	assert_eq(int(sedia[&"rare"].made), 1, "2지역 희귀 1(미라 사제)")
	assert_eq(int(sedia[&"boss"].made), 1, "스핑크스")
	assert_eq(int(sedia[&"normal"].target), 22)
	var jungle := MonsterCatalog.region_progress(RegionDB.JUNGLE)
	assert_eq(int(jungle[&"normal"].made), 8, "3지역 일반 8(야외 7 + 정글 고블린, 목표 22)")
	assert_eq(int(jungle[&"rare"].made), 1, "3지역 희귀 1(이끼섬 거북)")
	assert_eq(int(jungle[&"boss"].made), 1, "동물의 왕-국")
	var city := MonsterCatalog.region_progress(RegionDB.CITY)
	assert_eq(int(city[&"normal"].made), 6, "4지역 일반 6(일반 4·강화 경비 로봇·정예 고철 거인, 목표 22)")
	assert_eq(int(city[&"rare"].made), 1, "4지역 희귀 1(황금 배달 로봇)")
	assert_eq(int(city[&"boss"].made), 1, "파멸된 로봇")
	var parego := MonsterCatalog.region_progress(RegionDB.PAREGO)
	assert_eq(int(parego[&"normal"].made), 7, "5지역 일반 7(일반 5·강화 흔들 블록탑·정예 합체 블록 거인, 목표 22)")
	assert_eq(int(parego[&"rare"].made), 1, "5지역 희귀 1(무지개 블록 용)")
	assert_eq(int(parego[&"boss"].made), 1, "거대 렉오")
	# 6지역: 부하 보스 「추장추장 고~추장」은 보스 등급(패리 안 통함)이지만 지역 보스가 아니라 일반으로 센다(보스 12종 = 12지역).
	var sik := MonsterCatalog.region_progress(RegionDB.SIKCITY)
	assert_eq(int(sik[&"normal"].made), 11, "6지역 일반 11(일반 6·강화 털북숭이 매머드·부하 보스 고~추장·공룡 셋, 목표 22)")
	assert_eq(int(sik[&"rare"].made), 1, "6지역 희귀 1(큰뿔사슴)")
	assert_eq(int(sik[&"boss"].made), 1, "고추장고추장 초~고추장(진짜 보스만)")
	assert_eq(GameDB.enemy(&"gochu_chief").threat_tier, EnemyData.ThreatTier.BOSS, "고~추장도 보스 등급")
	assert_eq(MonsterCatalog.category_of(GameDB.enemy(&"gochu_chief")), &"normal")
	# 7지역 세비(감옥): 교도관 일반 5 + 정예 간수장, 보스 교도관 대표
	var prison := MonsterCatalog.region_progress(RegionDB.PRISON)
	assert_eq(int(prison[&"normal"].made), 6, "7지역 일반 6(교도관 5·정예 열쇠 든 간수장, 목표 22)")
	assert_eq(int(prison[&"rare"].made), 0, "7지역 희귀는 아직 없다")
	assert_eq(int(prison[&"boss"].made), 1, "교도관 대표")
	# 8지역 「에#$이21^티*&!야」: 회색·깨진 이름 몬스터 일반 5 + 정예 매머드_저화질, 희귀 와이어프레임, 보스 오류
	var bug := MonsterCatalog.region_progress(RegionDB.BUG)
	assert_eq(int(bug[&"normal"].made), 6, "8지역 일반 6(일반 5·정예 매머드_저화질, 목표 22)")
	assert_eq(int(bug[&"rare"].made), 1, "8지역 희귀 1(와이어프레임, 밤에만)")
	assert_eq(int(bug[&"boss"].made), 1, "오류")


## 새 종은 색·능력치만 바꾼 것이 아니다(§14.1~14.2): 같은 족(family)의 종끼리도 모델·공격 구성이 다르다.
func test_new_species_differ_from_relatives() -> void:
	var pairs := [[&"desert_goblin", &"goblin_scout"], [&"dune_fox", &"ash_wolf"], [&"mummy_priest", &"bandage_mummy"],
		[&"gloom_owl", &"cave_bat"], [&"gloom_owl", &"dune_vulture"], [&"chest_mimic", &"barrel_cactus"],
		[&"robot_spider", &"cave_spider"], [&"patrol_drone", &"cave_bat"], [&"patrol_drone", &"great_beak"],
		[&"guard_robot", &"glitch_robot"], [&"scrap_golem", &"guard_robot"],
		[&"brick_titan", &"brick_bit"], [&"brick_thrower", &"brick_soldier"], [&"giant_reko", &"brick_titan"],
		[&"brick_bird", &"cave_bat"], [&"sabertooth", &"shadow_jaguar"], [&"sabertooth", &"ash_wolf"],
		[&"cave_bear", &"rock_charger"], [&"sling_hunter", &"spear_warrior"], [&"drum_shaman", &"goblin_shaman"],
		[&"cho_gochujang", &"gochu_chief"], [&"woolly_mammoth", &"rock_charger"], [&"giant_elk", &"woolly_mammoth"],
		[&"woolly_rhino", &"woolly_mammoth"], [&"woolly_rhino", &"rock_charger"],
		[&"patrol_guard", &"shock_guard"], [&"shield_guard", &"patrol_guard"], [&"guard_dog", &"ash_wolf"],
		[&"head_jailer", &"patrol_guard"], [&"tower_gunner", &"oneeye_sniper"], [&"warden_chief", &"head_jailer"],
		# 8지역: 그림이 안 입혀진 회색 몬스터는 앞 지역 모델 틀을 다시 쓰지만 모델·고장(패턴)·약점이 다르다
		[&"grey_wolf", &"ash_wolf"], [&"tpose_dummy", &"patrol_guard"], [&"clone_goblin", &"goblin_scout"],
		[&"lag_spider", &"robot_spider"], [&"lod_mammoth", &"woolly_mammoth"], [&"wire_ghost", &"tpose_dummy"],
		[&"glitch_error", &"warden_chief"], [&"missing_cube", &"glitch_robot"]]
	for pair: Array in pairs:
		var a := GameDB.enemy(pair[0])
		var b := GameDB.enemy(pair[1])
		assert_ne(a.model_id, b.model_id, "%s ↔ %s: 실루엣(모델)" % pair)
		var ids_a := a.attacks.map(func(x: EnemyAttackData) -> StringName: return x.id)
		var ids_b := b.attacks.map(func(x: EnemyAttackData) -> StringName: return x.id)
		assert_ne(ids_a, ids_b, "%s ↔ %s: 패턴(공격)" % pair)
