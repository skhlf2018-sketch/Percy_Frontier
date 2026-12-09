extends TestCase
## 대장간 제작(사장님 결정): 재료도 무기와 같은 14등급, 희귀한 재료를 넣을수록 높은 등급이 잘 나온다. 지역 대장간은 그 지역 무기를 만든다.
## 무기는 고르지 않는다: 그 대장간 목록 가운데 하나가 고르게 무작위로 나온다.
## 보통 재료로는 전설까지, 보스 핵을 넣으면 신화~슈퍼가 아주 드물게(슈퍼보다 위는 절대 안 나온다).
## 돈 복사가 안 된다(만든 무기의 기대 시장가치 ≤ 점수 ≤ 재료 시장가치의 90%), 드롭 전용 무기는 안 나온다.

const MAT_CHECK_SEED := 1234
const REGIONS: Array[StringName] = [RegionDB.PERCY, RegionDB.SEDIA, RegionDB.JUNGLE, RegionDB.CITY]
const CORES: Array[StringName] = [&"maw_core", &"sphinx_core", &"kingdom_core", &"ruin_core"]


func after_each() -> void:
	GameState.reset_session()


func _all_materials() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ItemDB.ITEMS:
		if Forge.is_material(id):
			out.append(id)
	return out


func assert_between(x: float, lo: float, hi: float, message: String = "") -> void:
	assert_ge(x, lo, message)
	assert_le(x, hi, message)


## 그 등급 이상이 나올 확률
func _at_least(p: Array[float], tier: int) -> float:
	var s := 0.0
	for t in range(tier, p.size()):
		s += p[t]
	return s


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
			assert_true(Forge.is_precious(id), "희귀 전리품 %s는 아껴 둘 재료" % id)
		if ItemDB.is_core(id):
			assert_ge(t, ItemRarity.Tier.MYTHIC, "보스 핵 %s는 신화 이상" % id)
			assert_true(Forge.is_precious(id), "보스 핵 %s는 아껴 둘 재료" % id)
	for id in CORES:
		assert_true(ItemDB.is_core(id), "%s는 보스 핵" % id)
	assert_false(Forge.is_precious(&"rabbit_fur"), "보통 재료는 아껴 둘 재료가 아니다")
	assert_eq(ItemDB.tier_name_of(&"rabbit_fur"), "일반", "토끼 털은 일반")


## 전리품 등급은 7단계다(사장님 결정): 일반·초일반·레어·에픽·레전더리·신화·레인보우
func test_loot_has_seven_grades() -> void:
	assert_eq(ItemDB.LOOT_GRADE_NAMES, ["일반", "초일반", "레어", "에픽", "레전더리", "신화", "레인보우"] as Array[String])
	var seen := {}
	for id: StringName in ItemDB.ITEMS:
		var name := ItemDB.tier_name_of(id)
		assert_true(ItemDB.LOOT_GRADE_NAMES.has(name), "%s의 등급 이름 %s" % [id, name])
		seen[name] = true
		if ItemDB.tier_of(id) >= ItemRarity.Tier.UNIQUE:
			assert_eq(name, "레인보우", "%s는 레인보우" % id)
			assert_eq(ItemRarity.fx_of(ItemDB.display_tier_of(id)), ItemRarity.Fx.RAINBOW, "레인보우는 무지개로 빛난다")
	assert_true(seen.has("레전더리"), "레전더리 전리품이 있다")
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
	var pools := {}
	for rid in REGIONS:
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
	assert_eq(Forge.need_score(RegionDB.PYRAMID), Forge.need_score(RegionDB.SEDIA))
	assert_ne(pools[RegionDB.PERCY], pools[RegionDB.SEDIA], "지역마다 만드는 무기가 다르다")
	assert_ne(pools[RegionDB.SEDIA], pools[RegionDB.JUNGLE])
	assert_ne(pools[RegionDB.JUNGLE], pools[RegionDB.CITY], "포르스 시티(홀로그램 마을) 대장간은 4지역 무기를 만든다")
	assert_eq(Forge.weapons_for(RegionDB.CITADEL), pools[RegionDB.CITY], "기계성 안은 포르스 시티 대장간")
	assert_true((pools[RegionDB.CITY] as Array).has(&"energy_re2"), "포르스 시티: 감시 드론의 RE-2")
	assert_true((pools[RegionDB.PERCY] as Array).has(&"sniper_l14"), "퍼시: 외눈 저격수의 L-14")
	assert_false((pools[RegionDB.JUNGLE] as Array).has(&"sniper_l14"), "밀림에는 L-14가 없다")
	for rid in REGIONS:
		for bad: StringName in [&"blood_dagger", &"blood_dagger_twin", &"rainbow_mallet", &"maw_fang"]:
			assert_false((pools[rid] as Array).has(bad), "%s는 드롭으로만" % bad)
	# 목록을 고쳐도 다음에 받는 목록은 그대로다(복사본을 준다).
	var copy := Forge.weapons_for(RegionDB.PERCY)
	copy.clear()
	assert_eq(Forge.weapons_for(RegionDB.PERCY), pools[RegionDB.PERCY])


## 무기는 고르지 않는다: 그 대장간 목록에서 고르게 무작위로 나온다(목록 밖의 무기는 절대 안 나온다).
func test_weapon_is_random_from_region_pool() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var m := {&"wolf_fang": 10, &"stone_scale": 6}
	for rid in REGIONS:
		var pool := Forge.weapons_for(rid)
		var counts := {}
		var n := 300 * pool.size()
		for i in n:
			var it := Forge.make(rid, m, rng)
			assert_not_null(it)
			assert_true(pool.has(it.base_id), "%s 대장간 목록의 무기만 나온다(%s)" % [rid, it.base_id])
			counts[it.base_id] = int(counts.get(it.base_id, 0)) + 1
		for base in pool:
			var share := float(counts.get(base, 0)) / float(n)
			assert_near(share, 1.0 / pool.size(), 0.04, "%s: %s는 고르게 나온다(%.3f)" % [rid, base, share])


# --- 확률 ---

func test_odds_sum_to_one_and_need_enough_score() -> void:
	var rid := RegionDB.PERCY
	var need := Forge.need_score(rid)
	var avg := 0.0
	for b in Forge.weapons_for(rid):
		avg += float(Forge.tier_value(b, ItemRarity.Tier.STANDARD))
	avg /= float(Forge.weapons_for(rid).size())
	assert_eq(need, int(ceil(avg - 0.0001)), "필요한 점수 = 그 대장간 무기들의 일반 등급 값 평균")
	assert_between(need, 500, 999)
	var fur := Forge.piece_score(&"rabbit_fur")
	var enough := int(ceil(float(need) / float(fur)))
	var few := {&"rabbit_fur": enough - 1}
	assert_lt(Forge.score_of(few), need)
	var none := Forge.odds(rid, few)
	for p in none:
		assert_eq(p, 0.0, "점수가 모자라면 만들 수 없다")
	assert_ne(Forge.block_reason(rid, few, few, false), "")
	var ok := {&"rabbit_fur": enough}
	assert_ge(Forge.score_of(ok), need, "토끼 털 %d개면 만들 수 있다" % enough)
	assert_eq(Forge.block_reason(rid, ok, ok, false), "")
	assert_ne(Forge.block_reason(rid, ok, ok, true), "", "가방이 가득 차면 못 만든다")
	assert_ne(Forge.block_reason(rid, ok, {&"rabbit_fur": enough - 1}, false), "", "재료가 모자라면 못 만든다")
	assert_ne(Forge.block_reason(&"nowhere", ok, ok, false), "", "대장간이 없는 곳")
	var rng := RandomNumberGenerator.new()
	rng.seed = MAT_CHECK_SEED
	var mats := _all_materials()
	for region in REGIONS:
		for i in 200:
			var m := {}
			for k in rng.randi_range(1, 4):
				m[mats[rng.randi() % mats.size()]] = rng.randi_range(1, 30)
			var p := Forge.odds(region, m)
			var sum := 0.0
			for x in p:
				sum += x
				assert_ge(x, 0.0)
			if Forge.score_of(m) >= Forge.need_score(region):
				assert_near(sum, 1.0, 0.0001, "확률 합은 1")
			else:
				assert_eq(sum, 0.0)


## 같은 개수라도 희귀한 재료를 넣으면 높은 등급이 잘 나온다.
func test_rarer_materials_give_better_odds() -> void:
	var ladder: Array[StringName] = [&"rabbit_fur", &"wolf_fang", &"stone_scale", &"charger_horn", &"gold_horn", &"maw_core"]
	for rid in REGIONS:
		var prev_mean := -1.0
		var prev_top := -1.0
		for id in ladder:
			var m := {id: 6}
			var p := Forge.odds(rid, m)
			if Forge.score_of(m) < Forge.need_score(rid):
				continue
			var mean := 0.0
			for t in p.size():
				mean += p[t] * t
			var top := _at_least(p, ItemRarity.Tier.RARE)
			assert_gt(mean, prev_mean, "%s: %s 6개가 더 낮은 재료보다 평균 등급이 높다" % [rid, id])
			assert_ge(top, prev_top, "%s: 레어 이상 확률이 줄지 않는다" % id)
			prev_mean = mean
			prev_top = top
		assert_gt(prev_mean, 3.5, "보스 핵이면 거의 전설 이상")


## 재료를 하나씩 더 넣을 때마다 높은 등급 쪽 확률(○○ 이상)이 줄지 않는다(아이가 넣어 봐도 헷갈리지 않게). 보스 핵도 섞는다.
func test_adding_material_never_lowers_upper_odds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var mats := _all_materials()
	for rid in REGIONS:
		for trial in 12:
			var m := {}
			var prev := Forge.odds(rid, m)
			for step in 40:
				var id: StringName = mats[rng.randi() % mats.size()]
				if step % 9 == 4:
					id = CORES[rng.randi() % CORES.size()]
				m[id] = int(m.get(id, 0)) + 1
				var cur := Forge.odds(rid, m)
				if prev.max() > 0.0:
					for t in ItemRarity.COUNT:
						assert_ge(_at_least(cur, t) + 1e-6, _at_least(prev, t),
							"%s: 재료를 더 넣었는데 %s 이상 확률이 줄었다" % [rid, ItemRarity.tier_name(t)])
				prev = cur


## 가장 희귀한 재료보다 한 등급 위까지만: 일반 재료만으로는 아무리 많이 넣어도 초일반까지.
func test_tier_reach_caps_by_rarest_material() -> void:
	var rid := RegionDB.PERCY
	var lots := {&"rabbit_fur": 500}
	var p := Forge.odds(rid, lots)
	assert_eq(p[ItemRarity.Tier.IMPROVED], 1.0, "토끼 털만 잔뜩이면 초일반 확정")
	assert_true(Forge.is_saturated(rid, lots), "점수가 넘쳤다")
	assert_false(Forge.helps(rid, lots, &"bat_wing"), "같은 등급 재료는 더 넣어도 소용없다")
	assert_true(Forge.helps(rid, lots, &"stone_scale"), "더 희귀한 재료는 도움이 된다")
	var with_rare := lots.duplicate()
	with_rare[&"stone_scale"] = 1
	var q := Forge.odds(rid, with_rare)
	assert_gt(q[ItemRarity.Tier.EPIC], 0.0, "레어 재료가 하나 들어가면 에픽까지 나온다")
	assert_eq(q[ItemRarity.Tier.LEGENDARY], 0.0, "전설은 아직")


## 보통 재료(희귀 전리품·보스 핵이 아닌 신화 재료까지)로는 전설까지. 신화부터는 보스 핵을 넣어야 나온다.
func test_normal_materials_stop_at_legendary() -> void:
	var trophies := {}
	for id: StringName in ItemDB.ITEMS:
		if Forge.is_material(id) and not ItemDB.is_core(id) and ItemDB.tier_of(id) >= ItemRarity.Tier.LEGENDARY:
			trophies[id] = 20
	assert_gt(trophies.size(), 5)
	for rid in REGIONS:
		var p := Forge.odds(rid, trophies)
		assert_eq(p[ItemRarity.Tier.LEGENDARY], 1.0, "%s: 보통 재료를 잔뜩 넣으면 전설 확정" % rid)
		assert_eq(_at_least(p, ItemRarity.Tier.MYTHIC), 0.0, "보스 핵 없이는 신화 이상이 안 나온다")
		assert_false(Forge.helps(rid, trophies, &"gold_horn"), "전설이 꽉 차면 보통 재료는 소용없다")
		assert_true(Forge.helps(rid, trophies, &"maw_core"), "보스 핵은 더 높은 등급 확률을 올린다")


## 보스 핵을 넣으면 신화·유니크·울트라·슈퍼가 아주 드물게 나온다. 높은 지역의 핵일수록, 여러 개 넣을수록 조금 오른다.
func test_boss_core_opens_mythic_to_super_rarely() -> void:
	for rid in REGIONS:
		var prev_unique := 0.0
		for id in CORES:
			var p := Forge.odds(rid, {id: 1})
			var mythic := p[ItemRarity.Tier.MYTHIC]
			var unique := p[ItemRarity.Tier.UNIQUE]
			var ultra := p[ItemRarity.Tier.ULTRA]
			var super_t := p[ItemRarity.Tier.SUPER]
			assert_between(mythic, 0.01, 0.05, "%s %s 1개: 신화 몇 %%" % [rid, id])
			assert_between(unique, 0.003, 0.015, "%s %s 1개: 유니크 1%% 안팎" % [rid, id])
			assert_lt(ultra, unique / 4.0, "울트라는 유니크보다 훨씬 드물다")
			assert_gt(ultra, 0.0)
			assert_lt(super_t, ultra / 2.0, "슈퍼는 울트라보다 더 드물다")
			assert_gt(super_t, 0.0, "그래도 슈퍼가 나올 수는 있다")
			assert_gt(unique, prev_unique, "%s: 높은 지역의 핵일수록 조금 오른다" % id)
			prev_unique = unique
			assert_false(Forge.core_limited(rid, {id: 1}), "지금 대장간들에서는 핵 하나의 확률이 점수에 막히지 않는다")
			for t in range(ItemRarity.Tier.DEVELOPER, ItemRarity.COUNT):
				assert_eq(p[t], 0.0, "%s는 절대 안 나온다" % ItemRarity.tier_name(t))
		# 여러 개: 조금씩 오르지만 넷째까지만 친다.
		var one := Forge.odds(rid, {&"kingdom_core": 1})[ItemRarity.Tier.UNIQUE]
		var two := Forge.odds(rid, {&"kingdom_core": 2})[ItemRarity.Tier.UNIQUE]
		var four := Forge.odds(rid, {&"kingdom_core": 4})[ItemRarity.Tier.UNIQUE]
		var nine := Forge.odds(rid, {&"kingdom_core": 9})[ItemRarity.Tier.UNIQUE]
		assert_gt(two, one, "핵 두 개면 조금 오른다")
		assert_lt(two, one * 1.6, "두 배가 되지는 않는다")
		assert_gt(four, two)
		assert_lt(four, one * 2.0, "넷이어도 두 배 아래")
		assert_near(nine, four, 0.000001, "다섯째부터는 확률에 치지 않는다")
		assert_false(Forge.helps(rid, {&"kingdom_core": 4, &"gold_horn": 30}, &"kingdom_core"), "다섯째 핵은 소용없다")
		assert_true(Forge.helps(rid, {&"maw_core": 4, &"gold_horn": 30}, &"kingdom_core"), "더 센 핵으로는 바꿔 칠 수 있다")


## 어떤 재료를 넣어도 슈퍼보다 위(개발자·해커·meme·ROYAL·GOD)는 절대 안 나오고, 가장 비싼 무기(무지개 뿅망치·창세의 새벽)도 안 나온다.
func test_forge_never_makes_above_super_or_meme() -> void:
	var best := {&"kingdom_core": 99, &"sphinx_core": 99, &"maw_core": 99}
	for rid in REGIONS:
		var p := Forge.odds(rid, best)
		assert_eq(p.size(), ItemRarity.COUNT, "확률 표는 14칸")
		assert_gt(p[ItemRarity.Tier.SUPER], 0.0)
		for t in range(ItemRarity.Tier.DEVELOPER, ItemRarity.COUNT):
			assert_eq(p[t], 0.0, "%s는 제작으로 나오지 않는다" % ItemRarity.tier_name(t))
		assert_eq(p[ItemRarity.Tier.ROYAL], 0.0, "ROYAL은 제작으로 절대 안 나온다")
		assert_eq(p[ItemRarity.Tier.GOD], 0.0, "GOD는 제작으로 절대 안 나온다")
		assert_false(Forge.odds_text(p).contains("ROYAL") or Forge.odds_text(p).contains("GOD"), "확률 줄에도 없다")
		assert_lt(_at_least(p, ItemRarity.Tier.MYTHIC), 0.1, "핵을 잔뜩 넣어도 신화 이상은 드물다")
		for base in Forge.weapons_for(rid):
			assert_lt(Forge.tier_value(base, Forge.CORE_TOP_TIER), 380_000, "제작 무기의 최고 값은 슈퍼 범위")
	assert_eq(Forge.CORE_TOP_TIER, ItemRarity.Tier.SUPER)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen_high := 0
	for i in 2000:
		var it := Forge.make(RegionDB.JUNGLE, best, rng)
		assert_le(it.rarity, ItemRarity.Tier.SUPER)
		assert_lt(it.rarity, ItemRarity.Tier.ROYAL, "ROYAL·GOD는 만들어지지 않는다")
		assert_ge(it.rarity, ItemRarity.Tier.LEGENDARY, "핵을 잔뜩 넣으면 전설 이상")
		assert_ne(it.base_id, &"rainbow_mallet")
		assert_ne(it.base_id, &"genesis_dawn", "가장 비싼 GOD 무기도 만들지 않는다")
		assert_lt(it.market_value(), 380_000)
		assert_lt(it.market_value_won(), 38_000_000)
		if it.rarity > ItemRarity.Tier.LEGENDARY:
			seen_high += 1
			assert_ge(it.perks.size(), 3, "신화 이상 제작 무기는 특성이 3개 이상")
	assert_gt(seen_high, 0, "2000번이면 신화 이상이 몇 번은 나온다")


## 굴린 등급의 빈도가 확률 표와 맞는다(드문 등급까지).
func test_rolled_tiers_follow_odds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var m := {&"kingdom_core": 4, &"gold_horn": 10}
	var p := Forge.odds(RegionDB.JUNGLE, m)
	var counts: Array[int] = []
	counts.resize(ItemRarity.COUNT)
	counts.fill(0)
	var n := 200_000
	for i in n:
		counts[Forge.pick_tier(p, rng)] += 1
	for t in ItemRarity.COUNT:
		var expect := p[t] * n
		var sd := sqrt(maxf(expect * (1.0 - p[t]), 1.0))
		assert_near(float(counts[t]), expect, 5.0 * sd + 2.0, "%s: %d번 (기대 %.0f)" % [ItemRarity.tier_name(t), counts[t], expect])


# --- 돈 복사 금지 ---

## 어떤 재료를 넣어도(보스 핵 포함): 기대 시장가치 ≤ 점수 ≤ 재료 시장가치의 90%. 그래서 만든 무기를 파는 것이
## 재료를 그냥 파는 것보다 늘 덜 받는다(재료를 사서 만들어 팔면 더 크게 손해).
func test_no_money_loop() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var mats := _all_materials()
	var checked := 0
	var recipes: Array[Dictionary] = []
	for id in CORES:
		recipes.append({id: 1})
		recipes.append({id: 4})
		recipes.append({id: 1, &"rabbit_fur": 1})
	recipes.append({&"maw_core": 1, &"sphinx_core": 1, &"kingdom_core": 1, &"gold_horn": 2})
	for i in 150:
		var m := {}
		for k in rng.randi_range(1, 5):
			m[mats[rng.randi() % mats.size()]] = rng.randi_range(1, 25)
		if i % 5 == 0:
			m[CORES[rng.randi() % CORES.size()]] = rng.randi_range(1, 6)
		recipes.append(m)
	for rid in REGIONS:
		for m in recipes:
			if Forge.score_of(m) < Forge.need_score(rid):
				continue
			checked += 1
			var value := Forge.value_of(m)
			var ev := Forge.expected_value(rid, m)
			assert_le(ev, float(Forge.score_of(m)) + 0.01, "%s %s: 기대 시장가치 %.0f ≤ 점수 %d" % [rid, m, ev, Forge.score_of(m)])
			assert_le(float(Forge.score_of(m)), value * 0.9 + 0.01, "점수 ≤ 재료 시장가치의 90%")
			assert_le(ev, value * 0.9 + 0.01, "기대 시장가치 ≤ 재료 시장가치의 90%")
			# 재료를 가게에 팔 때 받는 돈 vs 만든 무기를 팔 때 받는 돈(기대값)
			var sell_materials := 0
			for id: StringName in m:
				sell_materials += ItemDB.sell_price_of(id) * int(m[id])
			assert_lt(ev * Money.SELL_RATIO, float(sell_materials) + 1.0, "만들어 팔면 재료를 그냥 파는 것보다 덜 받는다")
			# 재료를 시장가치에 사서(살 수 있다면) 만들어 팔면 손해
			assert_lt(ev * Money.SELL_RATIO, float(value), "사서 만들어 팔면 손해")
	assert_gt(checked, 300, "충분히 많은 조합을 봤다")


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
		var rid := RegionDB.PERCY
		var n := 3000
		var sum := 0.0
		for i in n:
			sum += float(Forge.make(rid, m, rng).market_value())
		var avg := sum / float(n)
		var ev := Forge.expected_value(rid, m)
		assert_le(avg, float(Forge.score_of(m)) * 1.04, "%s: 평균 %.0f ≤ 점수 %d" % [m, avg, Forge.score_of(m)])
		assert_near(avg, ev, maxf(ev * 0.05, 30.0), "굴린 평균 ≈ 기대값")


## 확률 글자: 드문 확률도 읽을 수 있게(0.99% · 0.021% · 약 4,700번에 1번)
func test_percent_text() -> void:
	assert_eq(Forge.percent_text(1.0), "100%")
	assert_eq(Forge.percent_text(0.23), "23%")
	assert_eq(Forge.percent_text(0.028), "2.8%")
	assert_eq(Forge.percent_text(0.0099), "0.99%")
	assert_eq(Forge.percent_text(0.00021), "0.021%")
	assert_eq(Forge.one_in_text(0.2), "")
	assert_eq(Forge.one_in_text(0.01), "약 100번에 1번")
	assert_eq(Forge.one_in_text(0.000211), "약 4,700번에 1번")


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
	var it := GameState.forge(RegionDB.PERCY, m, rng)
	assert_not_null(it, "만들었다")
	assert_true(Forge.weapons_for(RegionDB.PERCY).has(it.base_id), "퍼시 대장간 목록의 무기")
	assert_le(it.rarity, ItemRarity.Tier.RARE, "가장 희귀한 재료(초일반)보다 한 등급 위까지")
	assert_eq(GameState.item_count(&"rabbit_fur"), 10, "넣은 재료는 없어진다")
	assert_eq(GameState.item_count(&"wolf_fang"), 0)
	assert_true(GameState.bag.has(it), "가방에 들어간다")
	# 재료가 모자라면 아무것도 바뀌지 않는다.
	assert_null(GameState.forge(RegionDB.PERCY, m, rng))
	assert_eq(GameState.item_count(&"rabbit_fur"), 10)
	assert_eq(GameState.bag.size(), 1)
	# 피라미드 안은 세디아 대장간 목록
	GameState.add_item(&"gold_horn", 5)
	var sedia := GameState.forge(RegionDB.PYRAMID, {&"gold_horn": 1}, rng)
	assert_not_null(sedia)
	assert_true(Forge.weapons_for(RegionDB.SEDIA).has(sedia.base_id))
	assert_eq(GameState.item_count(&"gold_horn"), 4)
	GameState.bag.erase(sedia)
	# 가방이 가득 차면 막는다.
	while not GameState.bag_full():
		GameState.bag.append(WeaponItem.create(&"hand_axe"))
	assert_null(GameState.forge(RegionDB.PERCY, {&"gold_horn": 1}, rng), "가방이 가득 차면 못 만든다")
	assert_eq(GameState.item_count(&"gold_horn"), 4, "막히면 재료를 쓰지 않는다")
	# 만든 무기는 저장·불러오기에 남는다.
	GameState.bag.resize(1)
	var doc: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.reset_session()
	GameState.from_dict(doc)
	assert_eq(GameState.bag.size(), 1)
	assert_eq(GameState.bag[0].base_id, it.base_id)
	assert_eq(GameState.bag[0].rarity, it.rarity)
	assert_eq(GameState.item_count(&"rabbit_fur"), 10)


## 보스 핵으로 나온 신화~슈퍼 무기: 특성이 등급마다 하나씩 더 붙고, 저장·불러오기에 남는다.
func test_core_forged_high_tier_weapon_keeps_perks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var expected := {ItemRarity.Tier.MYTHIC: 3, ItemRarity.Tier.UNIQUE: 4, ItemRarity.Tier.ULTRA: 5, ItemRarity.Tier.SUPER: 6}
	for tier: int in expected:
		for base: StringName in [&"bolt_rifle", &"goblin_cleaver", &"rifle_bfa3"]:
			var it := WeaponItem.roll(base, tier, rng)
			var sig: Array = WeaponPerks.SIGNATURES.get(base, [])
			var want := int(expected[tier]) + (0 if sig.is_empty() else 1)
			assert_eq(it.perks.size(), want, "%s %s 특성 수" % [base, ItemRarity.tier_name(tier)])
			var seen := {}
			for p in it.perks:
				assert_false(seen.has(p), "같은 특성이 두 번 붙지 않는다")
				seen[p] = true
			if not sig.is_empty():
				assert_true(it.has_perk(sig[0]), "고유 특성")
				assert_eq(it.display_name(), String(sig[1]), "고유 이름")
			var back := WeaponItem.from_dict(JSON.parse_string(JSON.stringify(it.to_dict())))
			assert_eq(back.rarity, tier)
			assert_eq(back.perks, it.perks)
