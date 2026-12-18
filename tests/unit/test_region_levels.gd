extends TestCase
## 지역 레벨(사장님 결정): 퍼시 외곽권 몬스터 Lv 1~14·보스 20, 세디아 18~32·보스 40, 써디 정글 37~48·보스 50,
## 포르스 시티 45~73·보스 80, 파레고 75~98·보스 109, 식시티 100~136·보스 150(부하 보스 고~추장 140), 세비(감옥) 교도관 145~180·보스 교도관 대표 190(임시), 「에#$이21^티*&!」 185~215·보스 오류 230(본부장 임시값). 챕터가 올라갈수록 지역의 가장 낮은 레벨·가장 높은 레벨·보스 레벨이
## 모두 앞 지역보다 높다(써디 정글과 포르스 시티처럼 범위가 조금 겹칠 수는 있다). 보스가 부르는 소환수는 보스와 같은 레벨이다.
## 대피라미드 안은 세디아, 기계성 안은 포르스 시티에 센다(MonsterCatalog.SPECIES_REGION).

## 몬스터가 사는 지역(지역 번호 차례)
const REGIONS: Array[StringName] = [&"percy_outskirts", &"sedia", &"jungle", &"city", &"parego", &"sikcity", &"prison", &"bugworld"]
## 지역 → [가장 낮은 몬스터 레벨, 가장 높은 몬스터 레벨, 보스 레벨](사장님이 정한 숫자 그대로)
const TABLE := {
	&"percy_outskirts": [1, 14, 20],
	&"sedia": [18, 32, 40],
	&"jungle": [37, 48, 50],
	&"city": [45, 73, 80],
	&"parego": [75, 98, 109],
	&"sikcity": [100, 136, 150],
	&"prison": [145, 180, 190],
	&"bugworld": [185, 215, 230],
}


## 지역 → [보스를 뺀 가장 낮은 레벨, 보스를 뺀 가장 높은 레벨, 보스 레벨(없으면 -1)]
func _ranges() -> Dictionary:
	var out := {}
	for id: StringName in MonsterCatalog.SPECIES_REGION:
		var rid: StringName = MonsterCatalog.SPECIES_REGION[id]
		var d := GameDB.enemy(id)
		assert_not_null(d, "%s 데이터" % id)
		if d == null:
			continue
		var r: Array = out.get(rid, [999, -1, -1])
		if d.threat_tier == EnemyData.ThreatTier.BOSS:
			r[2] = maxi(int(r[2]), d.level)
		else:
			r[0] = mini(int(r[0]), d.level)
			r[1] = maxi(int(r[1]), d.level)
		out[rid] = r
	return out


func test_regions_are_in_chapter_order() -> void:
	for i in REGIONS.size():
		assert_eq(RegionDB.region_number(REGIONS[i]), i + 1, "%s는 %d지역" % [REGIONS[i], i + 1])
	var ranges := _ranges()
	for rid: StringName in ranges:
		assert_true(REGIONS.has(rid), "알 수 없는 지역 %s" % rid)


## 지역마다 가장 낮은·가장 높은 몬스터 레벨과 보스 레벨이 사장님이 정한 숫자와 정확히 같다(양 끝 값을 실제로 가진 종이 있다).
func test_region_levels_match_table() -> void:
	var ranges := _ranges()
	for rid in REGIONS:
		var r: Array = ranges.get(rid, [])
		var want: Array = TABLE[rid]
		assert_eq(r, want, "%s 레벨: Lv %s~%s · 보스 %s" % [rid, want[0], want[1], want[2]])
		assert_eq(GameDB.enemy(RegionDB.boss_of(rid)).level, int(want[2]), "%s의 보스(RegionDB)" % rid)


## 뒤 지역은 가장 낮은 레벨·가장 높은 레벨·보스 레벨이 모두 앞 지역보다 높다.
func test_later_region_levels_are_higher() -> void:
	var ranges := _ranges()
	for i in range(1, REGIONS.size()):
		var prev: Array = ranges[REGIONS[i - 1]]
		var cur: Array = ranges[REGIONS[i]]
		for k in 3:
			assert_gt(int(cur[k]), int(prev[k]), "%d지역 %s %s(Lv %d)는 %d지역 %s(Lv %d)보다 높다" % [i + 1, REGIONS[i],
				["최저", "최고", "보스"][k], cur[k], i, REGIONS[i - 1], prev[k]])


## 지역 보스는 그 지역의 어떤 몬스터보다 레벨이 높다(5지역 「거대 렉오」는 4지역 「파멸된 로봇」보다 높다).
func test_boss_is_highest_in_region() -> void:
	var ranges := _ranges()
	for rid in REGIONS:
		var r: Array = ranges[rid]
		assert_ne(int(r[2]), -1, "%s에 보스가 있다" % rid)
		assert_gt(int(r[2]), int(r[1]), "%s 보스가 그 지역에서 가장 높다" % rid)
	assert_gt(GameDB.enemy(&"giant_reko").level, GameDB.enemy(&"ruined_robot").level)


## 보스가 부르는 소환수의 고정 레벨은 그 보스와 같고(동물의 왕-국 50 · 파멸된 로봇 80 · 거대 렉오 109), 지역 차례대로 높다.
## 동물의 왕-국의 분신도 데이터가 보스와 같은 레벨이다.
func test_summon_fixed_levels_follow_regions() -> void:
	var ranges := _ranges()
	var fixed := [[&"jungle", BeastKingdom.FIXED_LEVEL, 50], [&"city", RuinedRobot.FIXED_LEVEL, 80],
		[&"parego", GiantReko.FIXED_LEVEL, 109]]
	var last := -1
	for f: Array in fixed:
		var rid: StringName = f[0]
		var lv: int = f[1]
		var r: Array = ranges[rid]
		assert_eq(lv, int(f[2]), "%s 소환수 Lv %d" % [rid, f[2]])
		assert_eq(lv, int(r[2]), "%s 소환수는 보스와 같은 레벨" % rid)
		assert_gt(lv, int(r[1]), "%s 소환수는 그 지역 몬스터보다 높다" % rid)
		assert_gt(lv, last)
		last = lv
	assert_eq(GameDB.enemy(JungleSpecies.CLONE).level, BeastKingdom.FIXED_LEVEL, "분신은 왕과 같은 레벨")


## 스핑크스 방의 소환수(미라·사막 고블린)는 예전부터 레벨을 바꾸지 않고 자기 종의 레벨로 나온다(체력 60%·피해 70%만 줄인다).
## 그래서 세디아 범위 안의 레벨이고 스핑크스보다 낮다.
func test_sphinx_summons_keep_species_level() -> void:
	var sphinx := GameDB.enemy(&"sphinx").level
	for id: StringName in [Sphinx.SUMMON_MUMMY, Sphinx.SUMMON_GOBLIN]:
		var lv := GameDB.enemy(id).level
		assert_ge(lv, 18, "%s Lv %d" % [id, lv])
		assert_le(lv, 32, "%s Lv %d" % [id, lv])
		assert_lt(lv, sphinx)


## 소환수의 세기: 레벨이 오른 비율만큼(체력은 비례, 피해는 0.75제곱) 세진다. 레벨을 넓힌 뒤에도 예전 세기와 비슷하다.
func test_enemy_level_scales_by_ratio() -> void:
	assert_near(EnemyLevel.hp_scale(40, 80), 2.0, 0.0001, "레벨 2배면 체력 2배")
	assert_near(EnemyLevel.damage_scale(40, 80), pow(2.0, 0.75), 0.0001)
	assert_near(EnemyLevel.hp_scale(50, 50), 1.0, 0.0001)
	# 예전 값(괄호)과 비슷한지: 꼬마 블록이 Lv 109(516) · 파멸된 로봇의 로봇 거미(617)·오류 로봇(874) · 고철 거인 정예(4,536)
	# 예전 값은 사장님 배율(EnemyPower: 몬스터 체력 2배) 전이라 그만큼 곱해 본다.
	var k := EnemyPower.HP_MULT
	var bit := GameDB.enemy(&"brick_bit")
	assert_near(bit.max_hp * EnemyLevel.hp_scale(bit.level, GiantReko.FIXED_LEVEL) * GiantReko.MINION_HP_MULT, 516.0 * k, 516.0 * k * 0.05)
	var spider := GameDB.enemy(&"robot_spider")
	assert_near(spider.max_hp * EnemyLevel.hp_scale(spider.level, RuinedRobot.FIXED_LEVEL) * RuinedRobot.SUMMON_HP_MULT, 617.0 * k,
		617.0 * k * 0.08)
	var glitch := GameDB.enemy(&"glitch_robot")
	assert_near(glitch.max_hp * EnemyLevel.hp_scale(glitch.level, RuinedRobot.FIXED_LEVEL) * RuinedRobot.SUMMON_HP_MULT, 874.0 * k,
		874.0 * k * 0.08)
	var golem := GameDB.enemy(RuinedRobot.ELITE_ID)
	assert_near(golem.max_hp * EnemyLevel.hp_scale(golem.level, RuinedRobot.FIXED_LEVEL), 4536.0 * k, 4536.0 * k * 0.05)
