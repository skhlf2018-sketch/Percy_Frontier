extends TestCase
## 무기 드롭: 모든 무기에 떨어뜨리는 몬스터가 있고, 이름 있는 무기는 희귀 몬스터·보스가 떨어뜨린다
## (대장간 제작은 그 지역 드롭 표의 기본 무기만 만든다: test_forge).
## 살인토끼는 피의 단검을 5% 확률로 떨어뜨린다. ROYAL·GOD는 끝 지역 몬스터를 잡았을 때만 따로 굴린다
## (ROYAL 0.0000437% · GOD 0.00000126%, 사장님 결정. 끝 지역은 아직 없다).


func after_each() -> void:
	GameState.reset_session()


func test_every_weapon_has_a_drop_source() -> void:
	var all: Array[StringName] = []
	for w: WeaponData in GameDB.WEAPONS:
		all.append(w.id)
	for m: MeleeData in GameDB.MELEE:
		all.append(m.id)
	assert_eq(all.size(), 21, "총 8종 · 근접 13종(피의 단검 둘·무지개 뿅망치·창세의 새벽·세비 보스의 키람키 포함)")
	var end_only: Array[StringName] = []
	for id: StringName in WeaponDrops.END_NAMED:
		end_only.append(StringName(WeaponDrops.END_NAMED[id].base))
	assert_true(end_only.has(&"genesis_dawn"), "창세의 새벽은 끝 지역 전용")
	for id in all:
		var sources := WeaponDrops.sources_of(id)
		if end_only.has(id):
			# 끝 지역 전용 무기: 끝 지역이 생기면 그 지역 몬스터가 떨어뜨린다(지금은 없다).
			assert_true(sources.is_empty(), "%s: 끝 지역이 없어 아직 떨어뜨리는 몬스터가 없다" % id)
			continue
		assert_false(sources.is_empty(), "%s: 떨어뜨리는 몬스터가 있어야 한다" % id)
		for e in sources:
			assert_not_null(GameDB.enemy(e), "%s: 출처 %s는 실제 몬스터" % [id, e])


func test_table_entries_are_valid() -> void:
	for enemy_id: StringName in WeaponDrops.TABLE:
		assert_not_null(GameDB.enemy(enemy_id), "표의 몬스터 %s" % enemy_id)
		for entry: Dictionary in WeaponDrops.TABLE[enemy_id]:
			if entry.has("named"):
				assert_not_null(WeaponDrops.named_item(entry.named), "이름 있는 무기 %s" % entry.named)
			else:
				var it := WeaponItem.create(entry.base)
				assert_true(it.is_valid(), "기본 무기 %s" % entry.base)
			assert_gt(float(entry.chance), 0.0)
			assert_true(float(entry.chance) <= 1.0)


func test_named_weapons_come_from_their_rare_monsters() -> void:
	var expect := {
		&"serial_rabbit": ["연쇄의 앞니", &"karambit_hook"],
		&"silvermane": ["은갈기 반달", &"twin_moon"],
		&"goldhorn_charger": ["황금뿔 벌목꾼", &"shotgun_logger"],
		&"oneeye_sniper": ["외눈의 L-14", &"sniper_l14"],
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for enemy_id: StringName in expect:
		assert_eq(GameDB.enemy(enemy_id).threat_tier, EnemyData.ThreatTier.RARE, "%s는 희귀 몬스터" % enemy_id)
		var drops := WeaponDrops.roll(enemy_id, 1.0, true, rng)
		assert_eq(drops.size(), 1, "%s: 처음 쓰러뜨리면 반드시 떨어뜨린다" % enemy_id)
		if drops.size() == 1:
			assert_eq(drops[0].display_name(), String(expect[enemy_id][0]))
			assert_eq(drops[0].base_id, expect[enemy_id][1])
			assert_eq(drops[0].perks.size(), 3, "특성은 정해져 있다")
	# 그 뒤로는 확률(20%)
	var got := 0
	for i in 2000:
		got += WeaponDrops.roll(&"serial_rabbit", 1.0, false, rng).size()
	assert_true(got > 300 and got < 500, "두 번째부터는 약 20%% (%d/2000)" % got)


func test_boss_named_weapon_is_maw_awl() -> void:
	var awl := WeaponDrops.boss_first_kill(&"mire_maw")
	assert_not_null(awl)
	assert_eq(awl.display_name(), "늪턱의 송곳")
	assert_eq(awl.base_id, &"pistol_bf9")
	# 사장님 결정: 보스 보상 무기는 전설~유니크 가운데 하나로 나온다.
	var seen := {}
	for i in 200:
		var w := WeaponDrops.boss_first_kill(&"mire_maw")
		assert_true(w.rarity >= ItemRarity.Tier.LEGENDARY and w.rarity <= ItemRarity.Tier.UNIQUE, "전설~유니크")
		seen[w.rarity] = true
	assert_eq(seen.size(), 3, "전설·신화·유니크가 모두 나온다")
	assert_true(awl.has_perk(&"last_rounds"))
	assert_null(WeaponDrops.boss_first_kill(&"killer_rabbit"))
	var fang := WeaponDrops.named_item(WeaponDrops.BOSS_STORED[&"mire_maw"])
	assert_eq(fang.base_id, &"maw_fang")
	assert_eq(fang.display_name(), "늪턱 이빨")


func test_killer_rabbit_drops_blood_dagger_five_percent() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var got := 0
	var n := 6000
	for i in n:
		var drops := WeaponDrops.roll(&"killer_rabbit", 1.0, i == 0, rng)
		for it in drops:
			# 아주 드물게(0.02%) 무지개 뿅망치가 섞일 수 있다.
			assert_true(it.base_id == &"blood_dagger" or it.base_id == &"rainbow_mallet", "살인토끼의 무기: %s" % it.base_id)
			if it.base_id == &"blood_dagger":
				got += 1
	var ratio := float(got) / float(n)
	assert_true(ratio > 0.04 and ratio < 0.06, "피의 단검 약 5%% (%.3f)" % ratio)
	assert_eq(WeaponDrops.roll(&"training_dummy", 1.0, true, rng).size(), 0, "표에 없는 적은 무기를 떨어뜨리지 않는다")


func test_luck_raises_weapon_drop_chance() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var base := 0
	var lucky := 0
	for i in 4000:
		base += WeaponDrops.roll(&"killer_rabbit", 1.0, false, rng).size()
		lucky += WeaponDrops.roll(&"killer_rabbit", 2.0, false, rng).size()
	assert_gt(lucky, base, "행운의 드롭 배율이 무기 드롭에도 곱해진다")


func test_tier_weights_pick_only_allowed_tiers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 500:
		var t := WeaponDrops.roll_tier(WeaponDrops.TIERS_ELITE, rng)
		assert_true(t != ItemRarity.Tier.DEVELOPER and t != ItemRarity.Tier.HACKER and t <= ItemRarity.Tier.MEME, "정예 드롭에 개발자·해커·ROYAL·GOD는 없다")
		assert_eq(WeaponDrops.roll_tier([0, 0, 1, 0, 0], rng), ItemRarity.Tier.RARE)


func test_workshop_no_longer_sells_or_crafts_weapons() -> void:
	for m in ["shop_weapons", "open_buy_weapons", "buy_weapon", "open_trophy_craft", "craft_trophy", "shop_item"]:
		assert_false(TownServices.new(null).has_method(m), "공방에 %s가 없다" % m)


## 사장님 결정: ROYAL은 0.0000437%(= 4.37e-7), GOD는 0.00000126%(= 1.26e-8). 끝 지역 몬스터를 잡았을 때만 굴린다.
func test_end_region_royal_god_rates() -> void:
	assert_eq(WeaponDrops.ROYAL_CHANCE, 4.37e-7, "ROYAL 확률")
	assert_eq(WeaponDrops.GOD_CHANCE, 1.26e-8, "GOD 확률")
	assert_near(WeaponDrops.ROYAL_CHANCE * 100.0, 0.0000437, 1e-12, "ROYAL 0.0000437%")
	assert_near(WeaponDrops.GOD_CHANCE * 100.0, 0.00000126, 1e-14, "GOD 0.00000126%")
	assert_lt(WeaponDrops.GOD_CHANCE, WeaponDrops.ROYAL_CHANCE, "GOD가 더 드물다")
	# 0~1 사이 수 하나로 등급을 정한다: GOD 폭 GOD_CHANCE, 그다음 ROYAL 폭 ROYAL_CHANCE, 나머지는 없음.
	var g := WeaponDrops.GOD_CHANCE
	var r := WeaponDrops.ROYAL_CHANCE
	assert_eq(WeaponDrops.end_grade(0.0), ItemRarity.Tier.GOD)
	assert_eq(WeaponDrops.end_grade(g * 0.999), ItemRarity.Tier.GOD)
	assert_eq(WeaponDrops.end_grade(g), ItemRarity.Tier.ROYAL)
	assert_eq(WeaponDrops.end_grade(g + r * 0.999), ItemRarity.Tier.ROYAL)
	assert_eq(WeaponDrops.end_grade(g + r), -1)
	assert_eq(WeaponDrops.end_grade(0.5), -1)
	assert_eq(WeaponDrops.end_grade(1.0), -1)
	# 난수기(randf)가 그만큼 작은 수를 낼 수 있다(0과 GOD_CHANCE 사이에 낼 수 있는 값이 여럿이다: 2^-32 간격).
	assert_lt(pow(2.0, -32.0) * 10.0, g, "GOD 확률도 난수기로 표현할 수 있다")


## 끝 지역만 굴린다: 끝 지역 목록에 든 지역(과 그 실내 구역)의 몬스터만. 목록은 지금 비어 있다.
func test_end_region_gate() -> void:
	assert_true(WeaponDrops.END_REGIONS.is_empty(), "끝 지역은 아직 없다")
	for rid: StringName in RegionDB.ORDER:
		assert_false(WeaponDrops.is_end_region(rid), "%s는 끝 지역이 아니다" % rid)
	# 가짜 끝 지역으로 관문을 시험한다(실내 구역은 바깥 지역으로 센다).
	var fake: Array[StringName] = [RegionDB.CITY]
	assert_true(WeaponDrops.is_end_region(RegionDB.CITY, fake))
	assert_true(WeaponDrops.is_end_region(RegionDB.CITADEL, fake), "기계성 안도 바깥 지역으로 센다")
	assert_false(WeaponDrops.is_end_region(RegionDB.JUNGLE, fake))
	assert_false(WeaponDrops.is_end_region(&"", fake))
	assert_true(WeaponDrops.is_end_species(&"glitch_robot", fake), "그 지역 몬스터")
	assert_false(WeaponDrops.is_end_species(&"killer_rabbit", fake), "다른 지역 몬스터")
	assert_false(WeaponDrops.is_end_species(&"no_such_monster", fake))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 200:
		assert_null(WeaponDrops.roll_end_region(&"killer_rabbit", rng, fake), "끝 지역 밖 몬스터는 굴리지 않는다")
		assert_null(WeaponDrops.roll_end_region(&"glitch_robot", rng), "지금은 끝 지역이 없다")


## ROYAL·GOD가 나오면: 그 등급의 무기 한 자루. GOD는 여러 종류(보통 기본 무기의 GOD + 이름 있는 「창세의 새벽」).
func test_end_region_weapons() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	assert_null(WeaponDrops.end_weapon(-1, rng))
	assert_null(WeaponDrops.end_weapon(ItemRarity.Tier.MEME, rng), "ROYAL·GOD 말고는 만들지 않는다")
	var god_kinds := {}
	var royal_kinds := {}
	for i in 600:
		var gw := WeaponDrops.end_weapon(ItemRarity.Tier.GOD, rng)
		assert_not_null(gw)
		assert_eq(gw.rarity, ItemRarity.Tier.GOD, "GOD")
		assert_true(gw.is_valid())
		god_kinds[gw.base_id] = true
		var rw := WeaponDrops.end_weapon(ItemRarity.Tier.ROYAL, rng)
		assert_not_null(rw)
		assert_eq(rw.rarity, ItemRarity.Tier.ROYAL, "ROYAL")
		assert_ne(rw.base_id, &"genesis_dawn", "창세의 새벽은 GOD로만")
		royal_kinds[rw.base_id] = true
	assert_true(god_kinds.has(&"genesis_dawn"), "GOD에서 창세의 새벽이 나올 수 있다")
	assert_gt(god_kinds.size(), 5, "GOD 무기는 종류가 여럿이다")
	assert_gt(royal_kinds.size(), 5, "ROYAL 무기도 종류가 여럿이다")
	var pool := WeaponDrops.end_pool(ItemRarity.Tier.GOD)
	assert_true(pool.has("named:genesis_dawn"))
	assert_false(WeaponDrops.end_pool(ItemRarity.Tier.ROYAL).has("named:genesis_dawn"))
	for entry in pool:
		assert_false(entry.contains("rainbow_mallet") or entry.contains("blood_dagger") or entry.contains("maw_fang"),
			"드롭 전용 기본 무기는 끝 지역 후보에 넣지 않는다: %s" % entry)


## 보통 몬스터의 무기 등급 확률(사장님 결정): 일반 50 · 초일반 29.76 · 레어 10 · 에픽 5 · 전설 2.5 · 신화 1.9 · 유니크 0.5 ·
## 울트라 0.2 · 슈퍼 0.09 · meme 0.05. 개발자·해커·ROYAL·GOD는 나오지 않는다.
func test_common_tier_weights_set_by_owner() -> void:
	var want := {ItemRarity.Tier.STANDARD: 50.0, ItemRarity.Tier.IMPROVED: 29.76, ItemRarity.Tier.RARE: 10.0, ItemRarity.Tier.EPIC: 5.0,
		ItemRarity.Tier.LEGENDARY: 2.5, ItemRarity.Tier.MYTHIC: 1.9, ItemRarity.Tier.UNIQUE: 0.5, ItemRarity.Tier.ULTRA: 0.2,
		ItemRarity.Tier.SUPER: 0.09, ItemRarity.Tier.DEVELOPER: 0.0, ItemRarity.Tier.HACKER: 0.0, ItemRarity.Tier.MEME: 0.05}
	assert_eq(WeaponDrops.TIERS_COMMON.size(), 12)
	var sum := 0.0
	for w in WeaponDrops.TIERS_COMMON:
		sum += w
	assert_near(sum, 100.0, 0.0001, "합이 딱 100%")
	for t: int in want:
		assert_near(WeaponDrops.TIERS_COMMON[t], float(want[t]), 0.0001, ItemRarity.tier_name(t))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var counts := {}
	var n := 200000
	for i in n:
		var t := WeaponDrops.roll_tier(WeaponDrops.TIERS_COMMON, rng)
		counts[t] = int(counts.get(t, 0)) + 1
	assert_false(counts.has(ItemRarity.Tier.DEVELOPER) or counts.has(ItemRarity.Tier.HACKER), "개발자·해커는 안 나온다")
	var r1 := float(counts.get(ItemRarity.Tier.STANDARD, 0)) / n
	assert_true(r1 >= 0.49 and r1 <= 0.51, "일반 약 50%")
	var r2 := float(counts.get(ItemRarity.Tier.LEGENDARY, 0)) / n
	assert_true(r2 >= 0.022 and r2 <= 0.028, "전설 약 2.5%")
	var r3 := float(counts.get(ItemRarity.Tier.MYTHIC, 0)) / n
	assert_true(r3 >= 0.016 and r3 <= 0.022, "신화 약 1.9%")
	assert_gt(int(counts.get(ItemRarity.Tier.MEME, 0)), 0, "meme도 아주 드물게 나온다")


## 정예 몬스터는 보통 몬스터보다 낮은 등급(일반·초일반)은 덜 나오고, 레어부터는 더 잘 나온다(사장님 결정). 합은 100%.
func test_elite_tiers_are_better_than_common() -> void:
	var sum := 0.0
	for w in WeaponDrops.TIERS_ELITE:
		sum += w
	assert_near(sum, 100.0, 0.0001, "합이 딱 100%")
	assert_eq(WeaponDrops.TIERS_ELITE.size(), WeaponDrops.TIERS_COMMON.size())
	for t in WeaponDrops.TIERS_COMMON.size():
		var c := WeaponDrops.TIERS_COMMON[t]
		var e := WeaponDrops.TIERS_ELITE[t]
		if t <= ItemRarity.Tier.IMPROVED:
			assert_lt(e, c, "%s는 정예가 덜 나온다" % ItemRarity.tier_name(t))
		elif c > 0.0:
			assert_gt(e, c, "%s는 정예가 더 잘 나온다" % ItemRarity.tier_name(t))
		else:
			assert_eq(e, 0.0, "%s는 안 나온다" % ItemRarity.tier_name(t))
