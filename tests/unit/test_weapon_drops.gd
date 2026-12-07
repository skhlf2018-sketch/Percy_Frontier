extends TestCase
## 무기 드롭: 모든 무기에 떨어뜨리는 몬스터가 있고, 이름 있는 무기는 희귀 몬스터·보스가 떨어뜨린다
## (대장간 제작은 그 지역 드롭 표의 기본 무기만 만든다: test_forge).
## 살인토끼는 피의 단검을 5% 확률로 떨어뜨린다.


func after_each() -> void:
	GameState.reset_session()


func test_every_weapon_has_a_drop_source() -> void:
	var all: Array[StringName] = []
	for w: WeaponData in GameDB.WEAPONS:
		all.append(w.id)
	for m: MeleeData in GameDB.MELEE:
		all.append(m.id)
	assert_eq(all.size(), 19, "총 8종 · 근접 11종(피의 단검 둘·무지개 뿅망치 포함)")
	for id in all:
		var sources := WeaponDrops.sources_of(id)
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
		assert_true(t >= ItemRarity.Tier.IMPROVED and t <= ItemRarity.Tier.LEGENDARY, "정예 드롭은 개량 이상")
		assert_eq(WeaponDrops.roll_tier([0, 0, 1, 0, 0], rng), ItemRarity.Tier.RARE)


func test_workshop_no_longer_sells_or_crafts_weapons() -> void:
	for m in ["shop_weapons", "open_buy_weapons", "buy_weapon", "open_trophy_craft", "craft_trophy", "shop_item"]:
		assert_false(TownServices.new(null).has_method(m), "공방에 %s가 없다" % m)
