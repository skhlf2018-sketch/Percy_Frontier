extends TestCase
## 아이템 등급 12단계(순서·이름·색·빛기둥), 무기 시장가치(등급 범위, 가장 비싼 무기 3억 5082만 원),
## 예전 저장(6단계 희귀도·옛 경제의 은화) 옮기기.

const ORDER: Array[String] = ["일반", "초일반", "레어", "에픽", "전설", "신화", "유니크", "울트라", "슈퍼", "개발자", "해커", "meme"]
const TOP_VALUE := 3_508_200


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


func test_twelve_grades_in_order() -> void:
	assert_eq(ItemRarity.COUNT, 12)
	assert_eq(ItemRarity.TABLE.size(), 12)
	assert_eq(ItemRarity.Tier.size(), 12)
	for i in ORDER.size():
		assert_eq(ItemRarity.tier_name(i), ORDER[i], "%d번째 등급" % (i + 1))
	assert_eq(ItemRarity.Tier.STANDARD, 0, "일반이 가장 낮다")
	assert_eq(ItemRarity.tier_name(ItemRarity.Tier.IMPROVED), "초일반")
	assert_eq(ItemRarity.tier_name(ItemRarity.Tier.MYTHIC), "신화")
	assert_eq(ItemRarity.tier_name(ItemRarity.Tier.UNIQUE), "유니크")
	assert_eq(ItemRarity.tier_name(ItemRarity.Tier.HACKER), "해커")
	assert_eq(ItemRarity.Tier.MEME, 11, "meme가 가장 높다")
	assert_eq(ItemRarity.TOP, ItemRarity.Tier.MEME)
	assert_eq(ItemRarity.tier_name(99), "meme", "범위를 넘으면 맨 위 등급")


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


func test_most_expensive_weapon_is_exactly_350820000_won() -> void:
	var best := 0
	var best_name := ""
	# 이름 있는 무기 전부와, 기본 무기를 굴려서 나올 수 있는 등급(전설까지) 전부
	for id: StringName in WeaponDrops.NAMED:
		var named := WeaponDrops.named_item(id)
		if named.market_value() > best:
			best = named.market_value()
			best_name = named.display_name()
	for base in _all_bases():
		for t in ItemRarity.COUNT:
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
