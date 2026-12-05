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
	# 1지역 퍼시 외곽권 25종 + 2지역 세디아 9종(선인장 셋·독전갈·습힝킁승·모래굴 벌레·모래 독수리·붕대 미라·스핑크스)
	assert_eq(int(prog[&"normal"].made) + int(prog[&"rare"].made) + int(prog[&"boss"].made), 25 + 9, "1지역 25종 + 2지역 9종")
	assert_eq(int(prog[&"boss"].made), 2, "늪턱 구렁과 스핑크스")


func test_every_catalog_species_has_distinct_identity() -> void:
	# 같은 이름이나 같은 id의 종이 둘 있으면 안 된다.
	var ids := {}
	var names := {}
	for e: EnemyData in GameDB.ENEMIES:
		assert_false(ids.has(e.id), "id 중복: %s" % e.id)
		assert_false(names.has(e.display_name), "이름 중복: %s" % e.display_name)
		ids[e.id] = true
		names[e.display_name] = true
