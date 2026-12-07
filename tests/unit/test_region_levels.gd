extends TestCase
## 챕터(지역)가 올라갈수록 몬스터와 보스 레벨도 올라간다(사장님 결정): 뒤 지역 몬스터의 가장 낮은 레벨이
## 앞 지역 몬스터(보스 포함)의 가장 높은 레벨보다 높다. 보스와 보스가 부르는 소환수의 고정 레벨도 지역마다 높아진다.
## 대피라미드 안은 세디아, 기계성 안은 포르스 시티에 센다(MonsterCatalog.SPECIES_REGION).

## 몬스터가 사는 지역(지역 번호 차례)
const REGIONS: Array[StringName] = [&"percy_outskirts", &"sedia", &"jungle", &"city", &"parego"]


## 지역 → [가장 낮은 레벨, 가장 높은 레벨, 보스 레벨(없으면 -1)]
func _ranges() -> Dictionary:
	var out := {}
	for id: StringName in MonsterCatalog.SPECIES_REGION:
		var rid: StringName = MonsterCatalog.SPECIES_REGION[id]
		var d := GameDB.enemy(id)
		assert_not_null(d, "%s 데이터" % id)
		if d == null:
			continue
		var r: Array = out.get(rid, [999, -1, -1])
		r[0] = mini(int(r[0]), d.level)
		r[1] = maxi(int(r[1]), d.level)
		if d.threat_tier == EnemyData.ThreatTier.BOSS:
			r[2] = maxi(int(r[2]), d.level)
		out[rid] = r
	return out


func test_regions_are_in_chapter_order() -> void:
	for i in REGIONS.size():
		assert_eq(RegionDB.region_number(REGIONS[i]), i + 1, "%s는 %d지역" % [REGIONS[i], i + 1])
	var ranges := _ranges()
	for rid: StringName in ranges:
		assert_true(REGIONS.has(rid), "알 수 없는 지역 %s" % rid)


## 뒤 지역 레벨 > 앞 지역 레벨
func test_later_region_levels_are_higher() -> void:
	var ranges := _ranges()
	for i in range(1, REGIONS.size()):
		var prev: Array = ranges[REGIONS[i - 1]]
		var cur: Array = ranges[REGIONS[i]]
		assert_gt(int(cur[0]), int(prev[1]), "%d지역 %s(Lv %d~%d)는 %d지역 %s(Lv %d~%d)보다 높다" % [i + 1, REGIONS[i], cur[0], cur[1], i,
			REGIONS[i - 1], prev[0], prev[1]])


## 지역 보스가 그 지역에서 가장 높고, 보스 레벨도 지역마다 올라간다(5지역 「거대 렉오」는 4지역 「파멸된 로봇」보다 높다).
func test_boss_levels_rise_each_region() -> void:
	var ranges := _ranges()
	var last := -1
	for rid in REGIONS:
		var r: Array = ranges[rid]
		assert_ne(int(r[2]), -1, "%s에 보스가 있다" % rid)
		assert_eq(int(r[2]), int(r[1]), "%s 보스가 그 지역에서 가장 높다" % rid)
		assert_gt(int(r[2]), last, "%s 보스 레벨이 앞 지역 보스보다 높다" % rid)
		last = int(r[2])
		assert_eq(GameDB.enemy(RegionDB.boss_of(rid)).level, int(r[2]), "%s의 보스(RegionDB)" % rid)
	assert_gt(GameDB.enemy(&"giant_reko").level, GameDB.enemy(&"ruined_robot").level)


## 보스가 부르는 소환수의 고정 레벨도 지역 차례대로 높고, 다음 지역 몬스터보다는 낮다.
func test_summon_fixed_levels_follow_regions() -> void:
	var ranges := _ranges()
	var fixed := [[&"jungle", BeastKingdom.FIXED_LEVEL], [&"city", RuinedRobot.FIXED_LEVEL], [&"parego", GiantReko.FIXED_LEVEL]]
	var last := -1
	for f: Array in fixed:
		var rid: StringName = f[0]
		var lv: int = f[1]
		var r: Array = ranges[rid]
		assert_eq(lv, int(r[2]), "%s 소환수는 보스와 같은 레벨" % rid)
		assert_gt(lv, last)
		last = lv
		var next := REGIONS.find(rid) + 1
		if next < REGIONS.size():
			var nr: Array = ranges[REGIONS[next]]
			assert_lt(lv, int(nr[0]), "%s 소환수(Lv %d)는 다음 지역 몬스터보다 낮다" % [rid, lv])
