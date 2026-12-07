extends TestCase
## 아이템 등급 14단계(순서·이름·색·빛기둥), 무기 시장가치(등급 범위, 지금 얻을 수 있는 가장 비싼 무기 3억 5082만 원,
## 게임 전체에서 가장 비싼 GOD 무기 1조 2003억 8226만 7344원), 예전 저장(6단계 희귀도·옛 경제의 은화) 옮기기.
## ROYAL·GOD(사장님이 나중에 추가)는 끝 지역 몬스터에게서만 나온다(끝 지역은 아직 없다).

const ORDER: Array[String] = ["일반", "초일반", "레어", "에픽", "전설", "신화", "유니크", "울트라", "슈퍼", "개발자", "해커", "meme",
	"ROYAL", "GOD"]
const TOP_VALUE := 3_508_200
## 가장 비싼 GOD 무기의 시장가치(원): 1조 2003억 8226만 7344원
const GOD_TOP_WON := 1_200_382_267_344


func after_each() -> void:
	GameState.reset_session()


## 모든 기본 무기 id(총기와 근접)
func _all_bases() -> Array[StringName]:
	var out: Array[StringName] = []
	for w: WeaponData in GameDB.WEAPONS:
		out.append(w.id)
	for m: MeleeData in GameDB.MELEE:
		out.append(m.id)
	return out


func test_fourteen_grades_in_order() -> void:
	assert_eq(ItemRarity.COUNT, 14)
	assert_eq(ItemRarity.TABLE.size(), 14)
	assert_eq(ItemRarity.Tier.size(), 14)
	assert_eq(ORDER.size(), 14)
	for i in ORDER.size():
		assert_eq(ItemRarity.tier_name(i), ORDER[i], "%d번째 등급" % (i + 1))
	assert_eq(ItemRarity.Tier.STANDARD, 0, "일반이 가장 낮다")
	assert_eq(ItemRarity.tier_name(ItemRarity.Tier.IMPROVED), "초일반")
	assert_eq(ItemRarity.tier_name(ItemRarity.Tier.MYTHIC), "신화")
	assert_eq(ItemRarity.tier_name(ItemRarity.Tier.UNIQUE), "유니크")
	assert_eq(ItemRarity.tier_name(ItemRarity.Tier.HACKER), "해커")
	# 새 등급은 enum 끝에 붙었다: 예전 번호(저장에 남는 값)는 그대로다.
	assert_eq(ItemRarity.Tier.MEME, 11, "meme 번호는 그대로(저장 호환)")
	assert_eq(ItemRarity.Tier.ROYAL, 12, "ROYAL은 meme 위")
	assert_eq(ItemRarity.Tier.GOD, 13, "GOD가 가장 높다")
	assert_eq(ItemRarity.tier_name(ItemRarity.Tier.ROYAL), "ROYAL", "이름은 영문 대문자 그대로")
	assert_eq(ItemRarity.tier_name(ItemRarity.Tier.GOD), "GOD")
	assert_eq(ItemRarity.TOP, ItemRarity.Tier.GOD)
	assert_eq(ItemRarity.tier_name(99), "GOD", "범위를 넘으면 맨 위 등급")
	assert_eq(ItemRarity.MATERIAL_VALUE_MIN.size(), ItemRarity.COUNT, "재료 등급 표도 14칸")
	assert_eq(Forge.SCORE_RATIO.size(), ItemRarity.COUNT, "대장간 점수 비율 표도 14칸")


func test_old_and_new_grade_numbers_survive_save() -> void:
	# 예전 저장의 등급 번호(0~11)는 같은 등급으로 읽힌다. ROYAL·GOD도 저장했다가 그대로 읽는다.
	for t in ItemRarity.COUNT:
		var it := WeaponItem.from_dict(JSON.parse_string(JSON.stringify(WeaponItem.create(&"rifle_bfa3", t).to_dict())))
		assert_eq(it.rarity, t, "%s 저장·읽기" % ORDER[t])
	assert_eq(WeaponItem.from_dict({"base": "rifle_bfa3", "grade": 11}).rarity_name(), "meme", "grade 11은 여전히 meme")
	assert_eq(WeaponItem.from_dict({"base": "rifle_bfa3", "grade": 12}).rarity_name(), "ROYAL")
	assert_eq(WeaponItem.from_dict({"base": "rifle_bfa3", "grade": 13}).rarity_name(), "GOD")


func test_grade_colors_are_unique_and_distinct() -> void:
	for a in ItemRarity.COUNT:
		for b in range(a + 1, ItemRarity.COUNT):
			var ca := ItemRarity.tier_color(a)
			var cb := ItemRarity.tier_color(b)
			assert_ne(ca.to_html(false), cb.to_html(false), "%s와 %s의 색이 같다" % [ORDER[a], ORDER[b]])
			var d := Vector3(ca.r - cb.r, ca.g - cb.g, ca.b - cb.b).length()
			assert_gt(d, 0.25, "%s와 %s의 색이 너무 비슷하다(%.2f)" % [ORDER[a], ORDER[b], d])


func test_higher_grades_are_flashier() -> void:
	for t in range(1, ItemRarity.COUNT):
		assert_gt(ItemRarity.beam_height(t), ItemRarity.beam_height(t - 1), "%s 빛기둥이 더 높다" % ORDER[t])
		assert_gt(ItemRarity.glow(t), ItemRarity.glow(t - 1), "%s 빛이 더 밝다" % ORDER[t])
		assert_ge(ItemRarity.border_width(t), ItemRarity.border_width(t - 1), "%s 테두리가 얇아지지 않는다" % ORDER[t])
	assert_eq(ItemRarity.fx_of(ItemRarity.Tier.STANDARD), ItemRarity.Fx.NONE)
	assert_eq(ItemRarity.fx_of(ItemRarity.Tier.DEVELOPER), ItemRarity.Fx.BLINK, "개발자: 깜빡임")
	assert_eq(ItemRarity.fx_of(ItemRarity.Tier.HACKER), ItemRarity.Fx.GLITCH, "해커: 초록 글리치")
	assert_eq(ItemRarity.fx_of(ItemRarity.Tier.MEME), ItemRarity.Fx.RAINBOW, "meme: 무지개")
	var hacker := ItemRarity.tier_color(ItemRarity.Tier.HACKER)
	assert_true(hacker.g > 0.9 and hacker.r < 0.3 and hacker.b < 0.5, "해커는 초록")
	# 움직이는 등급은 시간에 따라 색이 바뀐다.
	var meme_a := ItemRarity.animated_color(ItemRarity.Tier.MEME, 0.0)
	var meme_b := ItemRarity.animated_color(ItemRarity.Tier.MEME, 1.4)
	assert_ne(meme_a.to_html(false), meme_b.to_html(false), "meme 색은 무지개로 돈다")
	assert_eq(ItemRarity.animated_color(ItemRarity.Tier.RARE, 3.0), ItemRarity.tier_color(ItemRarity.Tier.RARE), "레어는 움직이지 않는다")
	assert_true(ItemRarity.bbcode(ItemRarity.Tier.MEME, "x").contains("[rainbow"), "글자도 무지개")
	assert_true(ItemRarity.bbcode(ItemRarity.Tier.HACKER, "x").contains("[shake"), "글자도 지직")
	# ROYAL·GOD: 눈부심(두 색 사이를 오가다 흰빛으로 번쩍). ROYAL은 진보라+금빛, GOD는 흰 금빛+흰빛.
	for t: int in [ItemRarity.Tier.ROYAL, ItemRarity.Tier.GOD]:
		assert_eq(ItemRarity.fx_of(t), ItemRarity.Fx.RADIANT, "%s: 눈부심" % ORDER[t])
		var seen := {}
		var brightest := 0.0
		for i in 120:
			var col := ItemRarity.animated_color(t, float(i) * 0.05)
			seen[col.to_html(false)] = true
			brightest = maxf(brightest, minf(col.r, minf(col.g, col.b)))
		assert_gt(seen.size(), 20, "%s 색은 시간에 따라 움직인다" % ORDER[t])
		assert_gt(brightest, 0.75, "%s는 이따금 흰빛으로 번쩍인다" % ORDER[t])
		var bb := ItemRarity.bbcode(t, "x")
		assert_true(bb.contains("[wave") and bb.contains("[pulse"), "%s 글자도 움직인다" % ORDER[t])
		assert_gt(ItemRarity.frame_style(t).shadow_size, ItemRarity.frame_style(ItemRarity.Tier.MEME).shadow_size, "테두리 빛이 meme보다 넓다")
	var royal := ItemRarity.tier_color(ItemRarity.Tier.ROYAL)
	assert_true(royal.b > 0.8 and royal.r > 0.4 and royal.g < 0.2, "ROYAL은 진보라")
	var royal_alt: Color = ItemRarity.TABLE[ItemRarity.Tier.ROYAL].alt
	assert_true(royal_alt.r > 0.9 and royal_alt.g > 0.7 and royal_alt.b < 0.4, "ROYAL의 두 번째 색은 금빛")
	assert_eq(ItemRarity.frame_style(ItemRarity.Tier.ROYAL).shadow_color.to_html(false), royal_alt.to_html(false), "ROYAL 테두리는 금빛으로 번진다")
	var god := ItemRarity.tier_color(ItemRarity.Tier.GOD)
	assert_true(god.r > 0.95 and god.g > 0.8 and god.b > 0.5, "GOD는 흰 금빛")
	assert_eq((ItemRarity.TABLE[ItemRarity.Tier.GOD].alt as Color).to_html(false), "ffffff", "GOD의 두 번째 색은 흰빛")


func test_value_ranges_step_up_about_2x() -> void:
	var common := ItemRarity.value_range(ItemRarity.Tier.STANDARD)
	assert_true(common[0] >= 100 and common[1] < 10_000, "일반 무기는 수백~수천 은화")
	assert_eq(ItemRarity.value_range(ItemRarity.Tier.MEME)[1], TOP_VALUE, "meme 최고값 = 3억 5082만 원")
	for t in ItemRarity.COUNT:
		var r := ItemRarity.value_range(t)
		assert_lt(r[0], r[1], "%s 범위" % ORDER[t])
		if t > 0:
			var prev := ItemRarity.value_range(t - 1)
			assert_eq(r[0], prev[1] + 1, "%s 범위는 앞 등급 바로 위에서 시작한다" % ORDER[t])
			var ratio := float(r[0]) / float(prev[0])
			assert_true(ratio > 1.8 and ratio < 2.4, "%s: 등급마다 약 2.1배 (%.2f)" % [ORDER[t], ratio])


func test_every_weapon_value_stays_in_its_grade() -> void:
	for base in _all_bases():
		var it := WeaponItem.create(base)
		assert_true(it.price() >= ItemRarity.BASE_VALUE_MIN and it.price() <= ItemRarity.BASE_VALUE_MAX,
			"%s 기준값 %d은 일반 범위(500~999)" % [base, it.price()])
		var last := 0
		for t in ItemRarity.COUNT:
			it.rarity = t
			var v := it.market_value()
			var r := ItemRarity.value_range(t)
			assert_true(v >= r[0] and v <= r[1], "%s %s: %d가 범위 안" % [base, ORDER[t], v])
			assert_gt(v, last, "%s: 등급이 오르면 값이 오른다" % base)
			last = v
	for id: StringName in WeaponDrops.NAMED:
		var named := WeaponDrops.named_item(id)
		var r := ItemRarity.value_range(named.rarity)
		assert_true(named.market_value() >= r[0] and named.market_value() <= r[1], "%s 범위 안" % named.display_name())


## 끝 지역 전용 기본 무기(지금은 얻을 수 없다: 끝 지역이 아직 없다)
func _end_only_bases() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in WeaponDrops.END_NAMED:
		out.append(StringName(WeaponDrops.END_NAMED[id].base))
	return out


func test_most_expensive_weapon_is_exactly_350820000_won() -> void:
	var best := 0
	var best_name := ""
	# 지금 얻을 수 있는 무기: 이름 있는 무기 전부와, 기본 무기의 meme까지 모든 등급
	# (ROYAL·GOD와 끝 지역 전용 무기는 끝 지역이 생겨야 얻는다: 아래 시험)
	var end_only := _end_only_bases()
	for id: StringName in WeaponDrops.NAMED:
		var named := WeaponDrops.named_item(id)
		if named.market_value() > best:
			best = named.market_value()
			best_name = named.display_name()
	for base in _all_bases():
		if end_only.has(base):
			continue
		for t in ItemRarity.Tier.MEME + 1:
			var it := WeaponItem.create(base, t)
			if base != &"rainbow_mallet":
				assert_lt(it.market_value(), TOP_VALUE, "%s %s는 최고가보다 싸다" % [base, ORDER[t]])
			if it.market_value() > best:
				best = it.market_value()
				best_name = it.display_name()
	assert_eq(best, TOP_VALUE, "가장 비싼 무기는 은화 3,508,200")
	assert_eq(best_name, "무지개 뿅망치")
	var mallet := WeaponDrops.named_item(&"rainbow_mallet")
	assert_eq(mallet.rarity, ItemRarity.Tier.MEME, "meme 등급")
	assert_eq(mallet.market_value(), TOP_VALUE)
	assert_eq(Money.won_text(mallet.market_value()), "3억 5082만 원")
	assert_true(mallet.value_line().contains("3억 5082만 원") and mallet.value_line().contains("다이화 350"))
	mallet.upgrade = 3
	assert_eq(mallet.market_value(), TOP_VALUE, "강화해도 시장가치는 그대로(강화 값은 판매가에만 더한다)")
	# ROYAL 범위는 같은 곡선으로 meme 위에 이었다(그대로 둔다).
	assert_eq(ItemRarity.value_range(ItemRarity.Tier.ROYAL), [TOP_VALUE + 1, 7_399_999] as Array[int], "ROYAL 범위는 그대로")
	assert_eq(ItemRarity.value_range(ItemRarity.Tier.ROYAL)[0], TOP_VALUE + 1, "ROYAL은 meme 최고값 바로 위에서 시작")
	assert_gt(ItemRarity.value_range(ItemRarity.Tier.GOD)[0], ItemRarity.value_range(ItemRarity.Tier.ROYAL)[1])


## 사장님 결정: GOD 무기 가운데 가장 비싼 것의 시장가치는 1조 2003억 8226만 7344원(게임 전체에서 가장 비싼 무기).
## 은화로는 12,003,822,673.44개라 정수가 아니다 → 원(int64)으로 정확히 센다. GOD 범위의 꼭대기가 이 값이다.
func test_most_expensive_god_weapon_is_exactly_1_2_trillion_won() -> void:
	assert_eq(ItemRarity.GOD_TOP_WON, GOD_TOP_WON)
	assert_eq(ItemRarity.value_range_won(ItemRarity.Tier.GOD), [740_000_000, GOD_TOP_WON] as Array[int], "GOD 범위(원)의 꼭대기")
	assert_eq(ItemRarity.value_range(ItemRarity.Tier.GOD), [7_400_000, 12_003_822_673] as Array[int], "은화로는 100원 아래를 버린다")
	assert_eq(ItemRarity.value_range_won(ItemRarity.Tier.MEME), [170_000_000, 350_820_000] as Array[int], "meme 최고값은 그대로")
	assert_eq(ItemRarity.value_range_won(ItemRarity.Tier.ROYAL), [350_820_100, 739_999_900] as Array[int], "ROYAL 범위는 그대로")
	var god := WeaponDrops.named_item(&"genesis_dawn")
	assert_not_null(god, "가장 비싼 GOD 무기")
	assert_eq(god.display_name(), "창세의 새벽", "오리지널 이름")
	assert_eq(god.rarity, ItemRarity.Tier.GOD)
	assert_eq(god.rarity_name(), "GOD")
	assert_eq(god.market_value_won(), GOD_TOP_WON, "정확히 1조 2003억 8226만 7344원")
	assert_eq(Money.korean_won(god.market_value_won()), "1조 2003억 8226만 7344원")
	assert_true(god.value_line().contains("1조 2003억 8226만 7344원"), god.value_line())
	assert_true(god.value_line().contains("은화 73.44"), "화폐 표기도 원과 맞는다: %s" % god.value_line())
	assert_eq(god.market_value(), 12_003_822_673, "은화(정수)로는 100원 아래를 버린다")
	assert_eq(god.sell_value(), 6_001_911_336, "공방이 사 가는 값은 은화 정수(절반)")
	god.upgrade = 3
	assert_eq(god.market_value_won(), GOD_TOP_WON, "강화해도 시장가치는 그대로")
	# 게임 전체에서 가장 비싼 무기: 모든 기본 무기의 모든 등급, 모든 이름 있는 무기(지역 표·끝 지역 표)보다 비싸다.
	var best := 0
	var best_name := ""
	var ties := 0
	var all_named: Array[StringName] = []
	for table: Dictionary in [WeaponDrops.NAMED, JungleDrops.NAMED, CityDrops.NAMED, WeaponDrops.END_NAMED]:
		for id: StringName in table:
			all_named.append(id)
	for id in all_named:
		var it := WeaponDrops.named_item(id, int(WeaponDrops.named_def(id).tier))
		assert_le(it.market_value_won(), GOD_TOP_WON, "%s" % id)
		if it.market_value_won() > best:
			best = it.market_value_won()
			best_name = it.display_name()
		if it.market_value_won() == GOD_TOP_WON:
			ties += 1
	for base in _all_bases():
		for t in ItemRarity.COUNT:
			var it := WeaponItem.create(base, t)
			var won := it.market_value_won()
			assert_le(won, GOD_TOP_WON, "%s %s" % [base, ORDER[t]])
			var r := ItemRarity.value_range_won(t)
			assert_true(won >= r[0] and won <= r[1], "%s %s: 원 값도 등급 범위 안" % [base, ORDER[t]])
			if not WeaponItem.FIXED_WON.has(base):
				assert_eq(won, it.market_value() * Money.WON_PER_SILVER, "%s %s: 보통 무기는 은화 × 100" % [base, ORDER[t]])
				assert_lt(won, GOD_TOP_WON, "%s %s: 보통 무기는 꼭대기보다 싸다" % [base, ORDER[t]])
	assert_eq(best, GOD_TOP_WON)
	assert_eq(best_name, "창세의 새벽")
	assert_eq(ties, 1, "그 값은 한 자루뿐")
	# GOD 무기는 여러 종류다: 보통 기본 무기도 GOD로 나올 수 있고, 그 값은 범위 안에서 훨씬 싸다.
	var god_rifle := WeaponItem.create(&"rifle_bfa3", ItemRarity.Tier.GOD)
	assert_eq(god_rifle.market_value(), 580 * 14_800, "기준값 × GOD 배수")
	assert_eq(god_rifle.market_value_won(), god_rifle.market_value() * 100)


## ROYAL·GOD는 끝 지역 몬스터를 잡았을 때만 나온다(사장님 결정, WeaponDrops.roll_end_region — 확률·관문 시험은 test_weapon_drops).
## 다른 길(드롭 표의 굴리는 등급·이름 있는 무기·보스 보상·고블린·대장간)에서는 절대 나오지 않는다. 끝 지역은 아직 없다.
func test_royal_and_god_only_from_end_regions() -> void:
	var named_tables: Array[Dictionary] = [WeaponDrops.NAMED, JungleDrops.NAMED, CityDrops.NAMED]
	for table in named_tables:
		for id: StringName in table:
			assert_lt(int(table[id].tier), ItemRarity.Tier.ROYAL, "%s는 ROYAL 아래" % id)
			assert_false(WeaponDrops.END_NAMED.has(id), "끝 지역 표와 겹치지 않는다")
	for t: int in WeaponDrops.BOSS_REWARD_TIERS:
		assert_lt(t, ItemRarity.Tier.ROYAL, "보스 보상은 ROYAL 아래")
	# 끝 지역 전용 무기는 어떤 드롭 표·보스 보상에도 없다.
	for id: StringName in WeaponDrops.END_NAMED:
		assert_ge(int(WeaponDrops.END_NAMED[id].tier), ItemRarity.Tier.ROYAL, "%s는 ROYAL·GOD" % id)
		assert_false(WeaponDrops.BOSS_REWARDS.has(id), "보스 보상이 아니다")
		var base: StringName = WeaponDrops.END_NAMED[id].base
		assert_true(WeaponDrops.sources_of(base).is_empty(), "%s를 떨어뜨리는 몬스터는 아직 없다" % base)
		assert_true(Forge.DROP_ONLY.has(base), "대장간에서 만들지 않는다")
		for rid: StringName in RegionDB.ORDER:
			assert_false(Forge.weapons_for(rid).has(base), "%s 대장간에 없다" % rid)
		for table: Dictionary in [WeaponDrops.BOSS_FIRST_KILL, WeaponDrops.BOSS_STORED, JungleDrops.BOSS_FIRST_KILL,
				JungleDrops.BOSS_STORED, CityDrops.BOSS_FIRST_KILL, CityDrops.BOSS_STORED]:
			for boss_id: StringName in table:
				assert_ne(table[boss_id], id, "보스 %s 보상이 아니다" % boss_id)
	# 끝 지역이 아직 없다: 어떤 몬스터를 잡아도 ROYAL·GOD를 굴리지 않는다.
	assert_true(WeaponDrops.END_REGIONS.is_empty(), "끝 지역은 아직 없다")
	var rng0 := RandomNumberGenerator.new()
	rng0.seed = 3
	for data: EnemyData in GameDB.ENEMIES:
		assert_false(WeaponDrops.is_end_species(data.id), "%s는 끝 지역 몬스터가 아니다" % data.id)
		for i in 20:
			assert_null(WeaponDrops.roll_end_region(data.id, rng0), "%s: ROYAL·GOD를 굴리지 않는다" % data.id)
	# 굴리는 등급 가중치(드롭 표·고블린)는 ROYAL 칸까지 닿지 않는다.
	var weight_lists: Array = [WeaponDrops.TIERS_COMMON, WeaponDrops.TIERS_ELITE]
	for drops: Dictionary in [WeaponDrops.TABLE, JungleDrops.TABLE, CityDrops.TABLE]:
		for enemy_id: StringName in drops:
			for entry: Dictionary in drops[enemy_id]:
				if entry.has("tiers"):
					weight_lists.append(entry.tiers)
	for role in Goblin.WEAPONS:
		weight_lists.append(Goblin.WEAPONS[role].tiers)
	for w: Array in weight_lists:
		assert_le(w.size(), ItemRarity.Tier.ROYAL, "가중치 칸이 ROYAL까지 닿지 않는다")
	# 모든 종의 드롭을 처음 처치·행운 최대로 많이 굴려도 ROYAL·GOD는 없다.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var rolled := 0
	for drops: Dictionary in [WeaponDrops.TABLE, JungleDrops.TABLE, CityDrops.TABLE]:
		for enemy_id: StringName in drops:
			for i in 300:
				for it in WeaponDrops.roll(enemy_id, 50.0, i == 0, rng):
					rolled += 1
					assert_lt(it.rarity, ItemRarity.Tier.ROYAL, "%s 드롭 %s" % [enemy_id, it.display_name()])
	assert_gt(rolled, 1000, "충분히 굴렸다")
	# 보스 보상(처음 처치 확정·창고로 가는 것)은 전설~유니크 가운데 하나다.
	for i in 30:
		for id: StringName in WeaponDrops.BOSS_REWARDS:
			var reward := WeaponDrops.named_item(id)
			assert_not_null(reward, "%s 보상" % id)
			assert_between_int(reward.rarity, ItemRarity.Tier.LEGENDARY, ItemRarity.Tier.UNIQUE, "%s 보상 등급" % id)


func assert_between_int(x: int, lo: int, hi: int, message: String = "") -> void:
	assert_ge(x, lo, message)
	assert_le(x, hi, message)


func test_meme_weapon_is_drop_only_and_very_rare() -> void:
	var sources := WeaponDrops.sources_of(&"rainbow_mallet")
	assert_eq(sources, [&"killer_rabbit"] as Array[StringName], "살인토끼만 떨어뜨린다")
	var chance := 0.0
	for entry: Dictionary in WeaponDrops.TABLE[&"killer_rabbit"]:
		if entry.get("named", &"") == &"rainbow_mallet":
			chance = float(entry.chance)
			assert_false(bool(entry.get("first", false)), "처음 잡아도 확정이 아니다")
	assert_gt(chance, 0.0)
	assert_le(chance, 0.001, "아주 낮은 확률")
	for m in ["shop_weapons", "open_buy_weapons", "buy_weapon"]:
		assert_false(TownServices.new(null).has_method(m), "무기는 팔지 않는다")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var got := 0
	for i in 20000:
		for it in WeaponDrops.roll(&"killer_rabbit", 1.0, false, rng):
			if it.base_id == &"rainbow_mallet":
				got += 1
				assert_eq(it.display_name(), "무지개 뿅망치")
	assert_true(got <= 15, "2만 마리에 몇 번뿐 (%d)" % got)


func test_sell_value_is_half_of_market_plus_upgrades() -> void:
	var it := WeaponItem.create(&"pipe_shotgun", ItemRarity.Tier.RARE)
	assert_eq(it.market_value(), int(round(540 * 4.4)))
	assert_eq(it.sell_value(), it.market_value() / 2, "공방은 시장가치의 절반")
	it.upgrade = 2
	assert_eq(it.sell_value(), (it.market_value() + WeaponItem.UPGRADE_SILVER[0] + WeaponItem.UPGRADE_SILVER[1]) / 2,
		"강화에 쓴 은화도 절반을 쳐 준다")
	assert_eq(TownServices.UPGRADE_SILVER, WeaponItem.UPGRADE_SILVER)


# --- 예전 저장 옮기기 ---

func test_legacy_rarity_maps_to_same_named_grade() -> void:
	# 예전 6단계: 표준·개량·희귀·에픽·전설·유니크
	var expect := [ItemRarity.Tier.STANDARD, ItemRarity.Tier.IMPROVED, ItemRarity.Tier.RARE, ItemRarity.Tier.EPIC,
		ItemRarity.Tier.LEGENDARY, ItemRarity.Tier.UNIQUE]
	for old in expect.size():
		assert_eq(ItemRarity.from_legacy(old), int(expect[old]), "예전 %d" % old)
	var fang := WeaponItem.from_dict({"base": "maw_fang", "rarity": 5, "perks": ["butcher"], "upgrade": 1, "name": "늪턱 이빨"})
	assert_eq(fang.rarity, ItemRarity.Tier.UNIQUE, "예전 유니크(5)는 지금 유니크(6)")
	assert_eq(fang.rarity_name(), "유니크")
	assert_eq(fang.upgrade, 1)
	var d := fang.to_dict()
	assert_true(d.has("grade") and not d.has("rarity"), "새 저장은 grade로 적는다")
	assert_eq(WeaponItem.from_dict(d).rarity, ItemRarity.Tier.UNIQUE, "새 저장은 그대로 읽는다")
	assert_eq(WeaponItem.from_dict({"base": "hand_axe", "grade": 5}).rarity, ItemRarity.Tier.MYTHIC, "grade 5는 신화")


func test_old_save_silver_and_weapons_are_migrated() -> void:
	var doc := GameState.to_dict()
	assert_eq(int(doc.economy), Money.ECONOMY_VERSION, "새 저장에는 경제 판이 적힌다")
	# 0.6.0까지의 저장: 경제 판이 없고, 무기 희귀도는 6단계 "rarity"
	doc.erase("economy")
	doc["silver"] = 260
	doc["bag"] = [{"base": "twin_moon", "rarity": 5, "perks": [], "upgrade": 0, "name": "모래왕의 발톱"},
		{"base": "bolt_rifle", "rarity": 3, "perks": ["steady"], "upgrade": 2, "name": ""}]
	doc["equipped"]["2"] = {"base": "karambit_hook", "rarity": 4, "perks": [], "upgrade": 0, "name": ""}
	GameState.from_dict(JSON.parse_string(JSON.stringify(doc)))
	assert_eq(GameState.silver, 260 * Money.LEGACY_SILVER_SCALE, "예전 은화는 지금 경제로 5배")
	assert_eq(GameState.bag.size(), 2)
	assert_eq(GameState.bag[0].rarity, ItemRarity.Tier.UNIQUE, "예전 유니크 → 유니크")
	assert_eq(GameState.bag[1].rarity, ItemRarity.Tier.EPIC, "예전 에픽 → 에픽")
	assert_eq(GameState.bag[1].upgrade, 2)
	assert_eq(GameState.equipped_item(WeaponItem.Slot.MELEE).rarity, ItemRarity.Tier.LEGENDARY, "예전 전설 → 전설")
	# 옮긴 뒤 다시 저장하고 읽으면 더 바뀌지 않는다.
	var again := JSON.parse_string(JSON.stringify(GameState.to_dict())) as Dictionary
	GameState.from_dict(again)
	assert_eq(GameState.silver, 260 * Money.LEGACY_SILVER_SCALE, "두 번 옮기지 않는다")
	assert_eq(GameState.bag[0].rarity, ItemRarity.Tier.UNIQUE)
	assert_eq(GameState.bag[0].display_name(), "모래왕의 발톱")
