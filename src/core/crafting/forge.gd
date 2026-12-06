class_name Forge
extends RefCounted
## 대장간 제작(사장님 결정, 예전 "무기 제작 없음"을 바꿈): 지역마다 마을의 대장간에 재료를 넣으면 무기 한 자루가 나온다.
## 재료도 무기와 같은 12등급이고(ItemDB.tier_of), 희귀한 재료를 넣을수록 높은 등급이 잘 나온다.
## 표와 예: docs/design/아이템_등급_화폐_시장가치.md §9
##
##  1. 만들 무기는 그 지역 대장간이 만드는 무기(그 지역 드롭 표의 기본 무기) 가운데 고른다(weapons_for).
##     드롭으로만 얻는 무기(피의 단검·[양손] 많은 피의 단검·무지개 뿅망치·늪턱 이빨, 이름 있는 무기)는 나오지 않는다.
##  2. 넣은 재료 하나의 제작 점수 = 시장가치 × 등급 비율(SCORE_RATIO: 일반 60% … 유니크부터 90%). 희귀할수록 더 쳐 준다.
##  3. 점수가 그 무기의 일반 등급 값(기준값, 은화 500~999) 이상이어야 만들 수 있다.
##  4. 나올 등급의 확률은 "나올 무기의 기대 시장가치 = 점수"가 되도록 맞춘다(넘지 않는다). 점수는 재료 시장가치의
##     60~90%뿐이라, 만든 무기를 팔아도 재료를 그냥 파는 것보다 늘 덜 받는다(돈 복사가 안 된다).
##  5. 가장 희귀한 재료보다 한 등급 위까지만 나온다(TIER_REACH). 점수가 그 등급 값을 넘으면 그 등급이 확정이고,
##     더 넣어도 좋아지지 않는다(더 희귀한 재료를 넣어야 한다). 제작으로는 전설까지만 나온다(MAX_TIER: 신화부터는
##     이름 있는 무기로만 나온다. 가장 비싼 무지개 뿅망치·meme 등급은 제작으로 나오지 않는다).
## 재료는 모두 없어지고 무기는 가방으로 간다(GameState.forge). 화면 없이 테스트한다(tests/unit/test_forge.gd).

## 제작으로 나오는 가장 높은 등급
const MAX_TIER := ItemRarity.Tier.LEGENDARY
## 가장 희귀한 재료보다 몇 등급 위까지 나오는지
const TIER_REACH := 1
## 재료 등급별 점수 비율(시장가치에 곱한다). 모두 1보다 작다(돈 복사 금지).
const SCORE_RATIO: Array[float] = [0.6, 0.65, 0.7, 0.75, 0.8, 0.85, 0.9, 0.9, 0.9, 0.9, 0.9, 0.9]
## 확률의 퍼짐(등급 축 정규분포의 폭). 한가운데 등급이 약 2/3, 위아래 이웃 등급이 1/6쯤씩 나온다.
const SPREAD := 0.6
## 드롭으로만 얻는 기본 무기(제작에서 나오지 않는다)
const DROP_ONLY: Array[StringName] = [&"blood_dagger", &"blood_dagger_twin", &"rainbow_mallet", &"maw_fang"]


# --- 지역 대장간이 만드는 무기 ---

## 대장간을 찾는 지역(실내 구역은 바깥 지역의 대장간)
static func forge_region(region_id: StringName) -> StringName:
	var parent := RegionDB.parent_of(region_id)
	return parent if parent != &"" else region_id


## 그 지역 대장간이 만드는 기본 무기: 그 지역 몬스터가 떨어뜨리는 기본 무기(드롭 표·고블린이 든 무기)에서
## 드롭 전용 무기를 뺀 것. 주무기·보조 총기·근접 무기 순, 같은 칸은 기준값 순.
static func weapons_for(region_id: StringName) -> Array[StringName]:
	var rid := forge_region(region_id)
	var out: Array[StringName] = []
	for drops: Dictionary in [WeaponDrops.TABLE, JungleDrops.TABLE]:
		for enemy_id: StringName in drops:
			if MonsterCatalog.SPECIES_REGION.get(enemy_id, &"") != rid:
				continue
			for entry: Dictionary in drops[enemy_id]:
				if entry.has("base"):
					_add_base(out, entry.base)
	for enemy_id: StringName in Goblin.ROLE_OF:
		if MonsterCatalog.SPECIES_REGION.get(enemy_id, &"") != rid:
			continue
		var spec: Dictionary = Goblin.WEAPONS.get(Goblin.ROLE_OF[enemy_id], {})
		if float(spec.get("drop", 0.0)) <= 0.0:
			continue
		for b: Array in spec.get("bases", []):
			_add_base(out, b[0])
	out.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ia := WeaponItem.create(a)
		var ib := WeaponItem.create(b)
		if ia.slot() != ib.slot():
			return ia.slot() < ib.slot()
		if ia.price() != ib.price():
			return ia.price() < ib.price()
		return String(a) < String(b))
	return out


static func _add_base(out: Array[StringName], base: StringName) -> void:
	if out.has(base) or DROP_ONLY.has(base) or not WeaponItem.create(base).is_valid():
		return
	out.append(base)


static func makes(region_id: StringName, base: StringName) -> bool:
	return weapons_for(region_id).has(base)


# --- 재료 ---

## 대장간에 넣을 수 있는 재료인지(값이 있는 재료. 의뢰 물품은 안 된다)
static func is_material(id: StringName) -> bool:
	return ItemDB.has_item(id) and not ItemDB.is_quest_item(id) and ItemDB.value_of(id) > 0


## 재료 하나의 제작 점수: 시장가치 × 등급 비율
static func piece_score(id: StringName) -> int:
	if not is_material(id):
		return 0
	return int(floor(float(ItemDB.value_of(id)) * SCORE_RATIO[ItemDB.tier_of(id)]))


## 넣은 재료(id → 개수)의 제작 점수 합
static func score_of(materials: Dictionary) -> int:
	var sum := 0
	for id: StringName in materials:
		sum += piece_score(id) * maxi(int(materials[id]), 0)
	return sum


## 넣은 재료의 시장가치 합(은화)
static func value_of(materials: Dictionary) -> int:
	var sum := 0
	for id: StringName in materials:
		if is_material(id):
			sum += ItemDB.value_of(id) * maxi(int(materials[id]), 0)
	return sum


static func piece_count(materials: Dictionary) -> int:
	var n := 0
	for id: StringName in materials:
		n += maxi(int(materials[id]), 0)
	return n


## 넣은 재료 가운데 가장 높은 등급(없으면 -1)
static func best_tier(materials: Dictionary) -> int:
	var best := -1
	for id: StringName in materials:
		if is_material(id) and int(materials[id]) > 0:
			best = maxi(best, ItemDB.tier_of(id))
	return best


## 나올 수 있는 가장 높은 등급(가장 희귀한 재료 + TIER_REACH, 전설까지). 재료가 없으면 -1.
static func tier_cap(materials: Dictionary) -> int:
	var best := best_tier(materials)
	return -1 if best < 0 else mini(best + TIER_REACH, MAX_TIER)


# --- 등급 확률 ---

## 만들 수 있는 가장 낮은 점수: 그 무기의 일반 등급 시장가치(기준값)
static func need_score(base: StringName) -> int:
	return tier_value(base, ItemRarity.Tier.STANDARD)


## 그 무기가 그 등급으로 나왔을 때의 시장가치(은화)
static func tier_value(base: StringName, tier: int) -> int:
	return WeaponItem.value_of(base, tier)


## 등급별 확률(ItemRarity.COUNT칸, 합 1). 만들 수 없으면 모두 0.
## 기대 시장가치(expected_value)가 점수를 넘지 않는 가장 높은 분포를 고른다.
static func odds(base: StringName, materials: Dictionary) -> Array[float]:
	var out: Array[float] = []
	out.resize(ItemRarity.COUNT)
	out.fill(0.0)
	var score := float(score_of(materials))
	var cap := tier_cap(materials)
	if cap < 0 or (GameDB.weapon(base) == null and GameDB.melee(base) == null) or score < float(need_score(base)):
		return out
	var w: Array[float] = []
	for t in cap + 1:
		w.append(float(tier_value(base, t)))
	if score >= w[cap]:
		out[cap] = 1.0
		return out
	var lo := -4.0
	var hi := float(cap) + 4.0
	if _expected(_shape(lo, cap), w) > score:
		out[0] = 1.0
		return out
	# 분포의 가운데(tau)를 오른쪽으로 옮길수록 높은 등급이 고르게 늘고 기대값도 커진다. 점수를 넘지 않는 가장 큰 tau.
	for i in 48:
		var mid := (lo + hi) * 0.5
		if _expected(_shape(mid, cap), w) <= score:
			lo = mid
		else:
			hi = mid
	var p := _shape(lo, cap)
	for t in cap + 1:
		out[t] = p[t]
	return out


## 등급 축 정규분포(가운데 tau, 0..cap에서 잘라 합을 1로)
static func _shape(tau: float, cap: int) -> Array[float]:
	var p: Array[float] = []
	var sum := 0.0
	for t in cap + 1:
		var d := (float(t) - tau) / SPREAD
		var v := exp(-0.5 * d * d)
		p.append(v)
		sum += v
	if sum <= 0.0:
		# tau가 아주 멀면(잘림) 가까운 끝 등급
		for t in cap + 1:
			p[t] = 0.0
		p[0 if tau < 0.0 else cap] = 1.0
		return p
	for t in cap + 1:
		p[t] /= sum
	return p


static func _expected(p: Array[float], w: Array[float]) -> float:
	var e := 0.0
	for t in p.size():
		e += p[t] * w[t]
	return e


## 나올 무기의 기대 시장가치(은화)
static func expected_value(base: StringName, materials: Dictionary) -> float:
	var p := odds(base, materials)
	var e := 0.0
	for t in p.size():
		if p[t] > 0.0:
			e += p[t] * float(tier_value(base, t))
	return e


## 점수가 넘친다: 지금 나올 수 있는 가장 높은 등급이 확정이라, 같은 등급 이하의 재료를 더 넣어도 좋아지지 않는다.
static func is_saturated(base: StringName, materials: Dictionary) -> bool:
	var cap := tier_cap(materials)
	return cap >= 0 and score_of(materials) >= tier_value(base, cap)


## 이 재료를 하나 더 넣으면 확률이 좋아지는지(넘쳤을 때 같은 등급 이하 재료는 소용없다)
static func helps(base: StringName, materials: Dictionary, id: StringName) -> bool:
	if not is_material(id):
		return false
	if not is_saturated(base, materials):
		return true
	return ItemDB.tier_of(id) > best_tier(materials) and tier_cap(materials) < MAX_TIER


## 만들 수 없는 이유(만들 수 있으면 ""). have: 가진 재료(id → 개수), bag_full: 가방이 가득 찼는지
static func block_reason(region_id: StringName, base: StringName, materials: Dictionary, have: Dictionary,
		bag_full: bool) -> String:
	if not makes(region_id, base):
		return "이 대장간에서는 만들 수 없는 무기예요."
	if piece_count(materials) <= 0:
		return "재료를 넣어 주세요."
	for id: StringName in materials:
		if not is_material(id):
			return "%s은(는) 재료로 쓸 수 없어요." % ItemDB.name_of(id)
		if int(have.get(id, 0)) < int(materials[id]):
			return "%s이(가) 모자라요." % ItemDB.name_of(id)
	if score_of(materials) < need_score(base):
		return "점수가 %d 더 필요해요." % (need_score(base) - score_of(materials))
	if bag_full:
		return "가방이 가득 찼어요. 무기를 팔거나 창고에 맡겨 주세요."
	return ""


## 등급을 굴린다(odds대로). 만들 수 없으면 -1.
static func roll_tier(base: StringName, materials: Dictionary, rng: RandomNumberGenerator) -> int:
	var p := odds(base, materials)
	var pick := rng.randf()
	var last := -1
	for t in p.size():
		if p[t] <= 0.0:
			continue
		last = t
		pick -= p[t]
		if pick < 0.0:
			return t
	return last


## 무기 한 자루를 만든다(재료를 빼거나 가방에 넣지는 않는다: GameState.forge). 만들 수 없으면 null.
static func make(base: StringName, materials: Dictionary, rng: RandomNumberGenerator) -> WeaponItem:
	var tier := roll_tier(base, materials, rng)
	if tier < 0:
		return null
	return WeaponItem.roll(base, tier, rng)


## 확률 한 줄: "일반 12% · 초일반 70% · 레어 18%"(1% 아래는 "<1%")
static func odds_text(p: Array[float]) -> String:
	var parts: Array[String] = []
	for t in p.size():
		if p[t] >= 0.0005:
			parts.append("%s %s" % [ItemRarity.tier_name(t), percent_text(p[t])])
	return " · ".join(parts)


static func percent_text(x: float) -> String:
	if x >= 0.995:
		return "100%"
	if x < 0.01:
		return "1% 미만"
	return "%d%%" % int(round(x * 100.0))
