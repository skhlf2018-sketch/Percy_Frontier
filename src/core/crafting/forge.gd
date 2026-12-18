class_name Forge
extends RefCounted
## 대장간 제작(사장님 결정, 예전 "무기 제작 없음"을 바꿈): 지역마다 마을의 대장간에 재료를 넣으면 무기 한 자루가 나온다.
## 재료도 무기와 같은 14등급이고(ItemDB.tier_of), 희귀한 재료를 넣을수록 높은 등급이 잘 나온다.
## 표와 예: docs/design/아이템_등급_화폐_시장가치.md §10
##
##  1. 무기는 고르지 않는다(사장님 결정). 그 지역 대장간 목록(weapons_for: 그 지역 드롭 표의 기본 무기) 가운데
##     하나가 고르게 무작위로 나온다. 드롭으로만 얻는 무기(피의 단검·[양손] 많은 피의 단검·무지개 뿅망치·늪턱 이빨·
##     창세의 새벽, 이름 있는 무기)는 나오지 않는다.
##  2. 넣은 재료 하나의 제작 점수 = 시장가치 × 등급 비율(SCORE_RATIO: 일반 60% … 유니크부터 90%). 희귀할수록 더 쳐 준다.
##  3. 점수가 그 대장간의 필요 점수(목록 무기들의 일반 등급 값 평균, need_score) 이상이어야 만들 수 있다.
##  4. 등급 확률은 점수로만 정한다(어떤 무기가 나오든 같다). "나올 무기의 기대 시장가치(목록 평균) = 점수"가 되도록
##     맞춘다(넘지 않는다). 점수는 재료 시장가치의 60~90%뿐이라, 만든 무기를 팔아도 재료를 그냥 파는 것보다 늘 덜 받는다.
##  5. 보통 등급(일반~전설): 가장 희귀한 재료보다 한 등급 위까지만 나온다(TIER_REACH). 점수가 그 등급 값을 넘으면 그 등급이
##     확정이고, 더 넣어도 좋아지지 않는다(더 희귀한 재료를 넣어야 한다). 보통 재료로는 전설까지(MAX_TIER).
##  6. 보스 핵(ItemDB.is_core)을 넣으면 신화·유니크·울트라·슈퍼가 아주 드물게 나온다(CORE_ODDS, 사장님 결정).
##     높은 지역의 핵(시장가치가 큰 핵)일수록 조금 더, 핵을 여러 개 넣으면 조금씩 더(두 번째부터 절반씩, CORE_MAX_COUNT개까지).
##     슈퍼보다 위(개발자·해커·meme·ROYAL·GOD)는 절대 나오지 않는다. 높은 등급 몫의 기대 시장가치는 점수에서 먼저 떼고
##     (점수의 CORE_SHARE_MAX까지), 남은 점수로 보통 등급 확률을 맞춘다. 그래서 합쳐도 기대 시장가치가 점수를 넘지 않는다.
## 재료는 모두 없어지고 무기는 가방으로 간다(GameState.forge). 화면 없이 테스트한다(tests/unit/test_forge.gd).

## 보통 재료로 나오는 가장 높은 등급
const MAX_TIER := ItemRarity.Tier.LEGENDARY
## 보스 핵을 넣었을 때 나올 수 있는 가장 높은 등급(이보다 위는 제작으로 절대 나오지 않는다)
const CORE_TOP_TIER := ItemRarity.Tier.SUPER
## 보스 핵이 여는 등급(신화·유니크·울트라·슈퍼)
const CORE_TIERS: Array[int] = [ItemRarity.Tier.MYTHIC, ItemRarity.Tier.UNIQUE, ItemRarity.Tier.ULTRA, ItemRarity.Tier.SUPER]
## 기준 보스 핵 하나(시장가치 CORE_REF_VALUE = 늪턱 구렁의 핵)가 더하는 확률: 신화 · 유니크 · 울트라 · 슈퍼
const CORE_ODDS: Array[float] = [0.02, 0.007, 0.0008, 0.00015]
const CORE_REF_VALUE := 2600
## 핵이 여럿이면 강한 핵부터 첫째 100%, 둘째 50%, 셋째 25%, 넷째 12.5%만 더한다(다섯째부터는 확률에 치지 않는다).
const CORE_STACK := 0.5
const CORE_MAX_COUNT := 4
## 높은 등급 몫의 기대 시장가치는 점수의 이 비율을 넘지 않는다(넘으면 그만큼 확률을 줄인다. 지금 대장간들에서는 넘지 않는다).
const CORE_SHARE_MAX := 0.5
## 가장 희귀한 재료보다 몇 등급 위까지 나오는지
const TIER_REACH := 1
## 재료 등급별 점수 비율(시장가치에 곱한다). 모두 1보다 작다(돈 복사 금지).
const SCORE_RATIO: Array[float] = [0.6, 0.65, 0.7, 0.75, 0.8, 0.85, 0.9, 0.9, 0.9, 0.9, 0.9, 0.9, 0.9, 0.9]
## 확률의 퍼짐(등급 축 정규분포의 폭). 한가운데 등급이 약 2/3, 위아래 이웃 등급이 1/6쯤씩 나온다.
const SPREAD := 0.6
## 보통 등급 확률을 화면에 적는 가장 작은 값(이보다 작으면 줄을 뺀다)
const SHOWN_MIN := 0.0005
## 드롭으로만 얻는 기본 무기(제작에서 나오지 않는다)
const DROP_ONLY: Array[StringName] = [&"blood_dagger", &"blood_dagger_twin", &"rainbow_mallet", &"maw_fang", &"genesis_dawn"]

## 지역 → 대장간 목록, 지역 → 등급별 평균 시장가치(데이터는 게임 중에 바뀌지 않는다)
static var _pool_cache: Dictionary = {}
static var _value_cache: Dictionary = {}


# --- 지역 대장간이 만드는 무기 ---

## 대장간을 찾는 지역(실내 구역은 바깥 지역의 대장간)
static func forge_region(region_id: StringName) -> StringName:
	var parent := RegionDB.parent_of(region_id)
	return parent if parent != &"" else region_id


## 그 지역 대장간이 만드는 기본 무기(이 가운데 하나가 무작위로 나온다): 그 지역 몬스터가 떨어뜨리는 기본 무기
## (드롭 표·고블린이 든 무기)에서 드롭 전용 무기를 뺀 것. 주무기·보조 총기·근접 무기 순, 같은 칸은 기준값 순.
static func weapons_for(region_id: StringName) -> Array[StringName]:
	var rid := forge_region(region_id)
	if _pool_cache.has(rid):
		var cached: Array[StringName] = _pool_cache[rid]
		return cached.duplicate()
	var out: Array[StringName] = []
	for drops: Dictionary in [WeaponDrops.TABLE, JungleDrops.TABLE, CityDrops.TABLE, ParegoDrops.TABLE, SikDrops.TABLE,
			PrisonDrops.TABLE, BugDrops.TABLE]:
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
	_pool_cache[rid] = out.duplicate()
	return out


static func _add_base(out: Array[StringName], base: StringName) -> void:
	if out.has(base) or DROP_ONLY.has(base) or not WeaponItem.create(base).is_valid():
		return
	out.append(base)


static func makes(region_id: StringName, base: StringName) -> bool:
	return weapons_for(region_id).has(base)


## 대장간이 있는 지역인지(만들 무기가 하나라도 있는지)
static func has_forge(region_id: StringName) -> bool:
	return not weapons_for(region_id).is_empty()


# --- 재료 ---

## 대장간에 넣을 수 있는 재료인지(값이 있는 재료. 의뢰 물품은 안 된다)
static func is_material(id: StringName) -> bool:
	return ItemDB.has_item(id) and not ItemDB.is_quest_item(id) and ItemDB.value_of(id) > 0


## 아껴 둘 재료(보스 핵·희귀 전리품): 대장간 화면에서 따로 두고, 넣기 전에 한 번 더 묻는다.
static func is_precious(id: StringName) -> bool:
	return is_material(id) and (ItemDB.is_core(id) or ItemDB.is_trophy(id))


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


## 보통 등급으로 나올 수 있는 가장 높은 등급(가장 희귀한 재료 + TIER_REACH, 전설까지). 재료가 없으면 -1.
static func tier_cap(materials: Dictionary) -> int:
	var best := best_tier(materials)
	return -1 if best < 0 else mini(best + TIER_REACH, MAX_TIER)


# --- 보스 핵 ---

## 넣은 보스 핵 개수
static func core_count(materials: Dictionary) -> int:
	var n := 0
	for id: StringName in materials:
		if is_material(id) and ItemDB.is_core(id):
			n += maxi(int(materials[id]), 0)
	return n


## 보스 핵 하나의 세기: 기준 핵(늪턱 구렁의 핵)이 1. 시장가치가 클수록(높은 지역의 핵일수록) 조금 세다(√ 값 비율).
static func core_power(id: StringName) -> float:
	if not (is_material(id) and ItemDB.is_core(id)):
		return 0.0
	return sqrt(float(ItemDB.value_of(id)) / float(CORE_REF_VALUE))


## 넣은 보스 핵 전체의 세기: 센 핵부터 1 · 1/2 · 1/4 · 1/8을 곱해 더한다(CORE_MAX_COUNT개까지).
static func core_strength(materials: Dictionary) -> float:
	var powers: Array[float] = []
	for id: StringName in materials:
		var p := core_power(id)
		if p > 0.0:
			for i in maxi(int(materials[id]), 0):
				powers.append(p)
	powers.sort()
	powers.reverse()
	var sum := 0.0
	var weight := 1.0
	for i in mini(powers.size(), CORE_MAX_COUNT):
		sum += powers[i] * weight
		weight *= CORE_STACK
	return sum


## 보스 핵이 여는 높은 등급(신화~슈퍼)의 확률(ItemRarity.COUNT칸, 나머지는 0). 점수의 CORE_SHARE_MAX를 넘지 않게 줄인 값.
static func core_odds(region_id: StringName, materials: Dictionary) -> Array[float]:
	var q: Array[float] = []
	q.resize(ItemRarity.COUNT)
	q.fill(0.0)
	var s := core_strength(materials)
	var w := tier_values(region_id)
	if s <= 0.0 or w.is_empty():
		return q
	var ev := 0.0
	for i in CORE_TIERS.size():
		var t := CORE_TIERS[i]
		q[t] = CORE_ODDS[i] * s
		ev += q[t] * w[t]
	var budget := CORE_SHARE_MAX * float(score_of(materials))
	if ev > budget and ev > 0.0:
		var k := budget / ev
		for t: int in CORE_TIERS:
			q[t] *= k
	return q


## 높은 등급 몫이 점수에 막혀 줄어 있는지(그럴 때는 어떤 재료든 더 넣으면 높은 등급 확률이 오른다)
static func core_limited(region_id: StringName, materials: Dictionary) -> bool:
	var s := core_strength(materials)
	var w := tier_values(region_id)
	if s <= 0.0 or w.is_empty():
		return false
	var ev := 0.0
	for i in CORE_TIERS.size():
		ev += CORE_ODDS[i] * s * w[CORE_TIERS[i]]
	return ev > CORE_SHARE_MAX * float(score_of(materials)) + 0.01


# --- 등급 확률 ---

## 그 무기가 그 등급으로 나왔을 때의 시장가치(은화)
static func tier_value(base: StringName, tier: int) -> int:
	return WeaponItem.value_of(base, tier)


## 그 대장간에서 나올 무기의 등급별 평균 시장가치(ItemRarity.COUNT칸). 무기는 목록에서 고르게 나오므로 목록의 평균이다.
## 대장간이 없으면 빈 배열.
static func tier_values(region_id: StringName) -> Array[float]:
	var rid := forge_region(region_id)
	if _value_cache.has(rid):
		var cached: Array[float] = _value_cache[rid]
		return cached.duplicate()
	var pool := weapons_for(rid)
	var w: Array[float] = []
	if not pool.is_empty():
		for t in ItemRarity.COUNT:
			var sum := 0.0
			for b in pool:
				sum += float(tier_value(b, t))
			w.append(sum / float(pool.size()))
	_value_cache[rid] = w.duplicate()
	return w


## 만들 수 있는 가장 낮은 점수: 그 대장간 무기들의 일반 등급 시장가치 평균(올림). 대장간이 없으면 -1.
static func need_score(region_id: StringName) -> int:
	var w := tier_values(region_id)
	return -1 if w.is_empty() else int(ceil(w[ItemRarity.Tier.STANDARD] - 0.0001))


## 등급별 확률(ItemRarity.COUNT칸, 합 1). 만들 수 없으면 모두 0.
## 보스 핵 몫(신화~슈퍼)을 먼저 정하고, 남은 점수로 보통 등급(일반~tier_cap) 확률을 맞춘다.
## 기대 시장가치(expected_value)는 점수를 넘지 않는다.
static func odds(region_id: StringName, materials: Dictionary) -> Array[float]:
	var out: Array[float] = []
	out.resize(ItemRarity.COUNT)
	out.fill(0.0)
	var w := tier_values(region_id)
	var cap := tier_cap(materials)
	var score := float(score_of(materials))
	if w.is_empty() or cap < 0 or score < float(need_score(region_id)):
		return out
	var q := core_odds(region_id, materials)
	var pj := 0.0
	var ej := 0.0
	for t: int in CORE_TIERS:
		pj += q[t]
		ej += q[t] * w[t]
	var p := _normal_odds(w, cap, (score - ej) / (1.0 - pj))
	for t in cap + 1:
		out[t] = p[t] * (1.0 - pj)
	for t: int in CORE_TIERS:
		out[t] += q[t]
	return out


## 보통 등급(0..cap)의 확률: 기대 시장가치가 target을 넘지 않는 가장 높은 종 모양 분포
static func _normal_odds(w: Array[float], cap: int, target: float) -> Array[float]:
	var out: Array[float] = []
	out.resize(cap + 1)
	out.fill(0.0)
	if target >= w[cap]:
		out[cap] = 1.0
		return out
	var lo := -4.0
	var hi := float(cap) + 4.0
	if _expected(_shape(lo, cap), w) > target:
		out[0] = 1.0
		return out
	# 분포의 가운데(tau)를 오른쪽으로 옮길수록 높은 등급이 고르게 늘고 기대값도 커진다. target을 넘지 않는 가장 큰 tau.
	for i in 48:
		var mid := (lo + hi) * 0.5
		if _expected(_shape(mid, cap), w) <= target:
			lo = mid
		else:
			hi = mid
	return _shape(lo, cap)


## 보스 핵 몫을 뗀 뒤 보통 등급에 남는 목표 기대값
static func _normal_target(region_id: StringName, materials: Dictionary) -> float:
	var w := tier_values(region_id)
	var q := core_odds(region_id, materials)
	var pj := 0.0
	var ej := 0.0
	for t: int in CORE_TIERS:
		pj += q[t]
		ej += q[t] * w[t]
	return (float(score_of(materials)) - ej) / (1.0 - pj)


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


## 나올 무기의 기대 시장가치(은화): 등급 확률 × 그 등급 무기들의 평균 값
static func expected_value(region_id: StringName, materials: Dictionary) -> float:
	var p := odds(region_id, materials)
	var w := tier_values(region_id)
	var e := 0.0
	for t in p.size():
		if p[t] > 0.0:
			e += p[t] * w[t]
	return e


## 보통 등급의 점수가 넘친다: 지금 나올 수 있는 가장 높은 보통 등급이 확정이라, 같은 등급 이하의 재료를 더 넣어도
## 좋아지지 않는다(더 희귀한 재료나 보스 핵을 넣어야 한다).
static func is_saturated(region_id: StringName, materials: Dictionary) -> bool:
	var cap := tier_cap(materials)
	var w := tier_values(region_id)
	if cap < 0 or w.is_empty() or score_of(materials) < need_score(region_id):
		return false
	return _normal_target(region_id, materials) >= w[cap]


## 이 재료를 하나 더 넣으면 확률이 좋아지는지(넘쳤을 때 같은 등급 이하 재료는 소용없다)
static func helps(region_id: StringName, materials: Dictionary, id: StringName) -> bool:
	if not is_material(id):
		return false
	if not is_saturated(region_id, materials):
		return true
	if ItemDB.tier_of(id) > best_tier(materials) and tier_cap(materials) < MAX_TIER:
		return true
	if core_limited(region_id, materials):
		return true
	if ItemDB.is_core(id):
		var more := materials.duplicate()
		more[id] = int(more.get(id, 0)) + 1
		return core_strength(more) > core_strength(materials) + 0.0001
	return false


## 만들 수 없는 이유(만들 수 있으면 ""). have: 가진 재료(id → 개수), bag_full: 가방이 가득 찼는지
static func block_reason(region_id: StringName, materials: Dictionary, have: Dictionary, bag_full: bool) -> String:
	if not has_forge(region_id):
		return "이 대장간에서는 무기를 만들 수 없어요."
	if piece_count(materials) <= 0:
		return "재료를 넣어 주세요."
	for id: StringName in materials:
		if not is_material(id):
			return "%s은(는) 재료로 쓸 수 없어요." % ItemDB.name_of(id)
		if int(have.get(id, 0)) < int(materials[id]):
			return "%s이(가) 모자라요." % ItemDB.name_of(id)
	if score_of(materials) < need_score(region_id):
		return "점수가 %d 더 필요해요." % (need_score(region_id) - score_of(materials))
	if bag_full:
		return "가방이 가득 찼어요. 무기를 팔거나 창고에 맡겨 주세요."
	return ""


## 확률 표(p)대로 등급 하나를 고른다. 모두 0이면 -1.
static func pick_tier(p: Array[float], rng: RandomNumberGenerator) -> int:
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


## 등급을 굴린다(odds대로). 만들 수 없으면 -1.
static func roll_tier(region_id: StringName, materials: Dictionary, rng: RandomNumberGenerator) -> int:
	return pick_tier(odds(region_id, materials), rng)


## 나올 무기를 굴린다: 대장간 목록에서 고르게 하나. 대장간이 없으면 &"".
static func roll_base(region_id: StringName, rng: RandomNumberGenerator) -> StringName:
	var pool := weapons_for(region_id)
	if pool.is_empty():
		return &""
	return pool[rng.randi() % pool.size()]


## 무기 한 자루를 만든다(재료를 빼거나 가방에 넣지는 않는다: GameState.forge). 만들 수 없으면 null.
## 등급은 점수로, 무기 종류는 대장간 목록에서 무작위로 정한다.
static func make(region_id: StringName, materials: Dictionary, rng: RandomNumberGenerator) -> WeaponItem:
	var tier := roll_tier(region_id, materials, rng)
	if tier < 0:
		return null
	var base := roll_base(region_id, rng)
	if base == &"":
		return null
	return WeaponItem.roll(base, tier, rng)


## 확률 한 줄: "일반 12% · 초일반 70% · 레어 18% · 신화 2% · 유니크 0.7%"
## 보통 등급은 0.05% 이상만, 보스 핵 등급(신화~슈퍼)은 아주 작아도 적는다.
static func odds_text(p: Array[float]) -> String:
	var parts: Array[String] = []
	for t in p.size():
		if p[t] >= SHOWN_MIN or (t > MAX_TIER and p[t] > 0.0):
			parts.append("%s %s" % [ItemRarity.tier_name(t), percent_text(p[t])])
	return " · ".join(parts)


## 확률 글자: 10% 이상은 정수, 그 아래는 두 자리까지 보인다(2.8% · 0.99% · 0.021%).
static func percent_text(x: float) -> String:
	if x >= 0.995:
		return "100%"
	if x <= 0.0:
		return "0%"
	var pct := x * 100.0
	if pct >= 10.0:
		return "%d%%" % int(round(pct))
	if pct >= 1.0:
		return "%s%%" % String.num(pct, 1)
	if pct >= 0.1:
		return "%s%%" % String.num(pct, 2)
	if pct >= 0.001:
		return "%s%%" % String.num(pct, 3)
	return "0.001% 미만"


## 아주 드문 확률을 쉬운 말로: "약 4,700번에 1번"(5%보다 크면 "")
static func one_in_text(x: float) -> String:
	if x <= 0.0 or x > 0.05:
		return ""
	var n := 1.0 / x
	# 큰 수는 어림한다(4,734 → 4,700)
	var step := 1.0
	if n >= 1000.0:
		step = 100.0
	elif n >= 100.0:
		step = 10.0
	return "약 %s번에 1번" % Money.grouped(int(round(n / step) * step))
