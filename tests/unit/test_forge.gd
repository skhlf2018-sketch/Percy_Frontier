extends TestCase
## 대장간 제작(사장님 결정): 재료도 12등급, 희귀한 재료를 넣을수록 높은 등급이 잘 나온다. 지역 대장간은 그 지역 무기를 만든다.
## 돈 복사가 안 된다(만든 무기의 기대 시장가치 ≤ 점수 ≤ 재료 시장가치의 90%), 전설까지만, 드롭 전용 무기는 안 나온다.

const MAT_CHECK_SEED := 1234


func after_each() -> void:
	GameState.reset_session()


func _all_materials() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ItemDB.ITEMS:
		if Forge.is_material(id):
			out.append(id)
	return out


# --- 재료 등급 ---

func test_every_material_has_a_grade_matching_its_value() -> void:
	var mats := _all_materials()
	assert_gt(mats.size(), 60, "재료가 많다")
	for id in mats:
		var t := ItemDB.tier_of(id)
		var r := ItemRarity.material_value_range(t)
		assert_ge(ItemDB.value_of(id), r[0], "%s(%s)의 값은 그 등급 범위 안" % [id, ItemRarity.tier_name(t)])
		if r[1] >= 0:
			assert_le(ItemDB.value_of(id), r[1], "%s의 값은 그 등급 범위 안" % id)
		if ItemDB.is_trophy(id):
			assert_ge(t, ItemRarity.Tier.LEGENDARY, "희귀 전리품 %s는 전설 이상" % id)
		if ItemDB.is_core(id):
			assert_ge(t, ItemRarity.Tier.MYTHIC, "보스 핵 %s는 신화 이상" % id)
	assert_eq(ItemDB.tier_name_of(&"rabbit_fur"), "일반", "토끼 털은 일반")
	assert_eq(ItemDB.tier_of(&"wolf_fang"), ItemRarity.Tier.IMPROVED)
	assert_eq(ItemDB.tier_of(&"stone_scale"), ItemRarity.Tier.RARE)
	assert_eq(ItemDB.tier_of(&"charger_horn"), ItemRarity.Tier.EPIC)
	assert_eq(ItemDB.tier_of(&"gold_horn"), ItemRarity.Tier.LEGENDARY)
	assert_eq(ItemDB.tier_of(&"maw_core"), ItemRarity.Tier.MYTHIC)
	assert_eq(ItemDB.tier_of(&"kingdom_core"), ItemRarity.Tier.UNIQUE)
	assert_eq(ItemDB.tier_color_of(&"stone_scale"), ItemRarity.tier_color(ItemRarity.Tier.RARE), "등급 색")
	assert_false(Forge.is_material(&"herb_basket"), "의뢰 물품은 재료가 아니다")
	# 비쌀수록 등급이 낮지 않다.
	for a in mats:
		for b in mats:
			if ItemDB.value_of(a) > ItemDB.value_of(b):
				assert_ge(ItemDB.tier_of(a), ItemDB.tier_of(b), "%s ≥ %s" % [a, b])


# --- 지역 대장간 ---

func test_each_region_forge_makes_its_own_drop_weapons() -> void:
	var regions: Array[StringName] = [RegionDB.PERCY, RegionDB.SEDIA, RegionDB.JUNGLE]
	var pools := {}
	for rid in regions:
		var pool := Forge.weapons_for(rid)
		pools[rid] = pool
		assert_ge(pool.size(), 5, "%s 대장간이 만드는 무기가 여럿" % rid)
		for base in pool:
			assert_false(Forge.DROP_ONLY.has(base), "%s: 드롭 전용 %s는 만들지 않는다" % [rid, base])
			var from_region := false
			for e in WeaponDrops.sources_of(base):
				if MonsterCatalog.SPECIES_REGION.get(e, &"") == rid:
					from_region = true
			assert_true(from_region, "%s 대장간의 %s는 그 지역 몬스터가 떨어뜨린다" % [rid, base])
	assert_eq(Forge.weapons_for(RegionDB.PYRAMID), pools[RegionDB.SEDIA], "피라미드 안은 세디아 대장간")
	assert_ne(pools[RegionDB.PERCY], pools[RegionDB.SEDIA], "지역마다 만드는 무기가 다르다")
	assert_ne(pools[RegionDB.SEDIA], pools[RegionDB.JUNGLE])
	assert_true((pools[RegionDB.PERCY] as Array).has(&"sniper_l14"), "퍼시: 외눈 저격수의 L-14")
	assert_false((pools[RegionDB.JUNGLE] as Array).has(&"sniper_l14"), "밀림에는 L-14가 없다")
	for rid in regions:
		for bad: StringName in [&"blood_dagger", &"blood_dagger_twin", &"rainbow_mallet", &"maw_fang"]:
			assert_false((pools[rid] as Array).has(bad), "%s는 드롭으로만" % bad)


# --- 확률 ---

func test_odds_sum_to_one_and_need_enough_score() -> void:
	var base := &"sword_survey"
	var need := Forge.need_score(base)
	assert_eq(need, 580, "탐사 도검 일반 값 = 필요한 점수")
	var few := {&"rabbit_fur": 5}
	assert_lt(Forge.score_of(few), need)
	var none := Forge.odds(base, few)
	for p in none:
		assert_eq(p, 0.0, "점수가 모자라면 만들 수 없다")
	assert_ne(Forge.block_reason(RegionDB.PERCY, base, few, few, false), "")
	var ok := {&"rabbit_fur": 17}
	assert_ge(Forge.score_of(ok), need, "토끼 털 17개면 만들 수 있다")
	assert_eq(Forge.block_reason(RegionDB.PERCY, base, ok, ok, false), "")
	assert_ne(Forge.block_reason(RegionDB.PERCY, base, ok, ok, true), "", "가방이 가득 차면 못 만든다")
	assert_ne(Forge.block_reason(RegionDB.PERCY, base, ok, {&"rabbit_fur": 16}, false), "", "재료가 모자라면 못 만든다")
	assert_ne(Forge.block_reason(RegionDB.JUNGLE, &"sniper_l14", ok, ok, false), "", "그 대장간이 만들지 않는 무기")
	var rng := RandomNumberGenerator.new()
	rng.seed = MAT_CHECK_SEED
	var mats := _all_materials()
	for i in 200:
		var m := {}
		for k in rng.randi_range(1, 4):
			m[mats[rng.randi() % mats.size()]] = rng.randi_range(1, 30)
		var p := Forge.odds(base, m)
		var sum := 0.0
		for x in p:
			sum += x
			assert_ge(x, 0.0)
		if Forge.score_of(m) >= need:
			assert_near(sum, 1.0, 0.0001, "확률 합은 1")
		else:
			assert_eq(sum, 0.0)


## 같은 개수라도 희귀한 재료를 넣으면 높은 등급이 잘 나온다.
func test_rarer_materials_give_better_odds() -> void:
	var base := &"pistol_bf9"
	var ladder: Array[StringName] = [&"rabbit_fur", &"wolf_fang", &"stone_scale", &"charger_horn", &"gold_horn", &"maw_core"]
	var prev_mean := -1.0
	var prev_top := -1.0
	for id in ladder:
		var m := {id: 6}
		var p := Forge.odds(base, m)
		if Forge.score_of(m) < Forge.need_score(base):
			continue
		var mean := 0.0
		var top := 0.0
		for t in p.size():
			mean += p[t] * t
			if t >= ItemRarity.Tier.RARE:
				top += p[t]
		assert_gt(mean, prev_mean, "%s 6개가 더 낮은 재료보다 평균 등급이 높다" % id)
		assert_ge(top, prev_top, "%s: 레어 이상 확률이 줄지 않는다" % id)
		prev_mean = mean
		prev_top = top
	assert_gt(prev_mean, 3.5, "보스 핵이면 거의 전설")


## 재료를 하나씩 더 넣을 때마다 높은 등급 쪽 확률(○○ 이상)이 줄지 않는다(아이가 넣어 봐도 헷갈리지 않게).
func test_adding_material_never_lowers_upper_odds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var mats := _all_materials()
	for base: StringName in [&"pistol_bf9", &"sword_survey", &"sniper_l14", &"chief_greatblade"]:
		for trial in 12:
			var m := {}
			var prev := Forge.odds(base, m)
			for step in 40:
				var id: StringName = mats[rng.randi() % mats.size()]
				m[id] = int(m.get(id, 0)) + 1
				var cur := Forge.odds(base, m)
				var tail_prev := 0.0
				var tail_cur := 0.0
				for t in range(ItemRarity.COUNT - 1, -1, -1):
					tail_prev += prev[t]
					tail_cur += cur[t]
					if prev.max() > 0.0:
						assert_ge(tail_cur + 1e-6, tail_prev, "%s: 재료를 더 넣었는데 %s 이상 확률이 줄었다" % [base, ItemRarity.tier_name(t)])
				prev = cur


## 가장 희귀한 재료보다 한 등급 위까지만: 일반 재료만으로는 아무리 많이 넣어도 초일반까지.
func test_tier_reach_caps_by_rarest_material() -> void:
	var base := &"pistol_bf9"
	var lots := {&"rabbit_fur": 500}
	var p := Forge.odds(base, lots)
	assert_eq(p[ItemRarity.Tier.IMPROVED], 1.0, "토끼 털만 잔뜩이면 초일반 확정")
	assert_true(Forge.is_saturated(base, lots), "점수가 넘쳤다")
	assert_false(Forge.helps(base, lots, &"bat_wing"), "같은 등급 재료는 더 넣어도 소용없다")
	assert_true(Forge.helps(base, lots, &"stone_scale"), "더 희귀한 재료는 도움이 된다")
	var with_rare := lots.duplicate()
	with_rare[&"stone_scale"] = 1
	var q := Forge.odds(base, with_rare)
	assert_gt(q[ItemRarity.Tier.EPIC], 0.0, "레어 재료가 하나 들어가면 에픽까지 나온다")
	assert_eq(q[ItemRarity.Tier.LEGENDARY], 0.0, "전설은 아직")


## 제작으로는 전설까지(신화부터는 이름 있는 무기로만). 가장 비싼 무기와 meme 등급은 제작으로 나오지 않는다.
func test_forge_never_makes_mythic_or_meme() -> void:
	var best := {&"kingdom_core": 99, &"sphinx_core": 99, &"maw_core": 99}
	for rid: StringName in [RegionDB.PERCY, RegionDB.SEDIA, RegionDB.JUNGLE]:
		for base in Forge.weapons_for(rid):
			var p := Forge.odds(base, best)
			assert_eq(p[ItemRarity.Tier.LEGENDARY], 1.0, "%s: 보스 핵을 잔뜩 넣으면 전설 확정" % base)
			for t in range(ItemRarity.Tier.MYTHIC, ItemRarity.COUNT):
				assert_eq(p[t], 0.0, "%s는 제작으로 나오지 않는다" % ItemRarity.tier_name(t))
			assert_lt(Forge.tier_value(base, Forge.MAX_TIER), 20_000, "제작 무기의 최고 값은 전설 범위")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 200:
		var it := Forge.make(&"twin_moon", best, rng)
		assert_eq(it.rarity, ItemRarity.Tier.LEGENDARY)
		assert_ne(it.base_id, &"rainbow_mallet")
		assert_lt(it.market_value(), 3_508_200)


# --- 돈 복사 금지 ---

## 어떤 재료를 넣어도: 기대 시장가치 ≤ 점수 ≤ 재료 시장가치의 90%. 그래서 만든 무기를 파는 것이
## 재료를 그냥 파는 것보다 늘 덜 받는다(재료를 사서 만들어 팔면 더 크게 손해).
func test_no_money_loop() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var mats := _all_materials()
	var checked := 0
	for rid: StringName in [RegionDB.PERCY, RegionDB.SEDIA, RegionDB.JUNGLE]:
		var pool := Forge.weapons_for(rid)
		for i in 150:
			var m := {}
			for k in rng.randi_range(1, 5):
				m[mats[rng.randi() % mats.size()]] = rng.randi_range(1, 25)
			var base: StringName = pool[rng.randi() % pool.size()]
			if Forge.score_of(m) < Forge.need_score(base):
				continue
			checked += 1
			var value := Forge.value_of(m)
			var ev := Forge.expected_value(base, m)
			assert_le(ev, float(Forge.score_of(m)) + 0.01, "기대 시장가치 ≤ 점수")
			assert_le(float(Forge.score_of(m)), value * 0.9 + 0.01, "점수 ≤ 재료 시장가치의 90%")
			# 재료를 가게에 팔 때 받는 돈 vs 만든 무기를 팔 때 받는 돈(기대값)
			var sell_materials := 0
			for id: StringName in m:
				sell_materials += ItemDB.sell_price_of(id) * int(m[id])
			assert_lt(ev * Money.SELL_RATIO, float(sell_materials) + 1.0, "만들어 팔면 재료를 그냥 파는 것보다 덜 받는다")
			# 재료를 시장가치에 사서(살 수 있다면) 만들어 팔면 손해
			assert_lt(ev * Money.SELL_RATIO, float(value), "사서 만들어 팔면 손해")
	assert_gt(checked, 200, "충분히 많은 조합을 봤다")


## 실제로 굴려 봐도 평균 시장가치가 점수를 넘지 않는다.
func test_rolled_average_stays_under_score() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var recipes: Array[Dictionary] = [
		{&"rabbit_fur": 20},
		{&"wolf_fang": 10, &"stone_scale": 6},
		{&"charger_horn": 4, &"alpha_mane": 2, &"spore_sac": 5},
		{&"gold_horn": 3, &"silver_mane": 2},
	]
	for m in recipes:
		var base := &"rifle_bfa3"
		var n := 3000
		var sum := 0.0
		for i in n:
			sum += float(Forge.make(base, m, rng).market_value())
		var avg := sum / float(n)
		assert_le(avg, float(Forge.score_of(m)) * 1.04, "%s: 평균 %.0f ≤ 점수 %d" % [m, avg, Forge.score_of(m)])
		assert_near(avg, Forge.expected_value(base, m), maxf(Forge.expected_value(base, m) * 0.05, 30.0), "굴린 평균 ≈ 기대값")


## 가게에서 재료와 무기를 팔지 않는다(무기는 드롭과 제작으로만).
func test_shops_sell_no_materials_or_weapons() -> void:
	for id: StringName in TownServices.SHOP_CONSUMABLES:
		assert_false(ItemDB.has_item(id), "잡화점은 재료를 팔지 않는다: %s" % id)
		assert_null(GameDB.weapon(id))
		assert_null(GameDB.melee(id))


# --- GameState.forge ---

func test_forge_uses_materials_and_fills_bag() -> void:
	GameState.add_item(&"rabbit_fur", 30)
	GameState.add_item(&"wolf_fang", 4)
	var m := {&"rabbit_fur": 20, &"wolf_fang": 4}
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var it := GameState.forge(RegionDB.PERCY, &"sword_survey", m, rng)
	assert_not_null(it, "만들었다")
	assert_eq(it.base_id, &"sword_survey")
	assert_le(it.rarity, ItemRarity.Tier.RARE, "가장 희귀한 재료(초일반)보다 한 등급 위까지")
	assert_eq(GameState.item_count(&"rabbit_fur"), 10, "넣은 재료는 없어진다")
	assert_eq(GameState.item_count(&"wolf_fang"), 0)
	assert_true(GameState.bag.has(it), "가방에 들어간다")
	# 재료가 모자라면 아무것도 바뀌지 않는다.
	assert_null(GameState.forge(RegionDB.PERCY, &"sword_survey", m, rng))
	assert_eq(GameState.item_count(&"rabbit_fur"), 10)
	assert_eq(GameState.bag.size(), 1)
	# 그 대장간이 만들지 않는 무기는 안 된다.
	GameState.add_item(&"gold_horn", 5)
	assert_null(GameState.forge(RegionDB.JUNGLE, &"sniper_l14", {&"gold_horn": 5}, rng))
	assert_null(GameState.forge(RegionDB.PERCY, &"rainbow_mallet", {&"gold_horn": 5}, rng), "무지개 뿅망치는 만들 수 없다")
	assert_eq(GameState.item_count(&"gold_horn"), 5)
	# 가방이 가득 차면 막는다.
	while not GameState.bag_full():
		GameState.bag.append(WeaponItem.create(&"hand_axe"))
	assert_null(GameState.forge(RegionDB.PERCY, &"sword_survey", {&"gold_horn": 1}, rng), "가방이 가득 차면 못 만든다")
	assert_eq(GameState.item_count(&"gold_horn"), 5, "막히면 재료를 쓰지 않는다")
	# 만든 무기는 저장·불러오기에 남는다.
	GameState.bag.resize(1)
	var doc: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.reset_session()
	GameState.from_dict(doc)
	assert_eq(GameState.bag.size(), 1)
	assert_eq(GameState.bag[0].base_id, &"sword_survey")
	assert_eq(GameState.bag[0].rarity, it.rarity)
	assert_eq(GameState.item_count(&"rabbit_fur"), 10)
