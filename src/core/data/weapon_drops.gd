class_name WeaponDrops
extends RefCounted
## 무기 드롭(기획서 §11.1, §14 희귀 몬스터·보스 전용 보상). 무기는 가게에서 팔지 않는다. 몬스터에게서 얻거나
## 마을 대장간에서 재료로 만든다(Forge: 그 지역 몬스터가 떨어뜨리는 기본 무기를 만든다. 이름 있는 무기·피의 단검은 드롭으로만).
## - 고블린이 손에 든 무기는 Goblin이 쓰러질 때 그 무기를 그대로 떨어뜨린다(Goblin.WEAPONS).
## - 그 밖의 무기는 아래 표대로 몬스터가 떨어뜨린다(먹잇감이 된 탐사대의 유품, 굴에 쌓아 둔 물건 등).
## - 이름 있는 무기(희귀 몬스터·보스 전용)는 특성과 이름이 정해져 있어 굴리지 않는다.
##   희귀 몬스터는 처음 쓰러뜨리면 반드시, 그 뒤로는 정한 확률로 떨어뜨린다.
##   보스는 다시 싸우지 않으므로 처음 쓰러뜨릴 때 확정으로 놓는다(MireArena).
## 떨어진 무기는 바닥의 무기(WeaponPickup)가 되고, 주우면 가방(인벤토리)에 들어간다.
## 확률에는 행운 능력치의 드롭 배율이 곱해진다. 수치는 시험 후 조정한다.
## 등급은 14단계(ItemRarity). 굴려서 나오는 무기는 전설까지이고, 신화부터는 이름 있는 무기로만 나온다.
## ROYAL·GOD는 끝 지역(END_REGIONS, 나중에 만든다) 몬스터를 잡았을 때만 따로 굴린다(roll_end_region, 사장님 결정):
## ROYAL 0.0000437% · GOD 0.00000126%. 그 밖의 길(일반 드롭·대장간·보스 보상)에서는 절대 나오지 않는다.

## 등급 가중치(칸 번호 = ItemRarity.Tier): [일반, 초일반, 레어, 에픽, 전설, 신화, 유니크, 울트라, 슈퍼, 개발자, 해커, meme]
## 보통 몬스터(사장님 결정 2026-12): 일반 50 · 초일반 29.76 · 레어 10 · 에픽 5 · 전설 2.5 · 신화 1.9 · 유니크 0.5 · 울트라 0.2 ·
## 슈퍼 0.09 · meme 0.05(개발자·해커는 안 나온다). 사장님 숫자의 합이 100.24라, 사장님 말대로 넘는 0.24를 초일반(30)에서 빼 딱 100%다.
## ROYAL·GOD는 여기 없다: 끝 지역 몬스터에서만 따로 굴린다(아래 ROYAL_CHANCE·GOD_CHANCE, 그대로).
const TIERS_COMMON: Array[float] = [50.0, 29.76, 10.0, 5.0, 2.5, 1.9, 0.5, 0.2, 0.09, 0.0, 0.0, 0.05]
## 정예 몬스터(사장님 결정 2026-12: 보통 몬스터보다 좋은 등급은 "약간" 높게, 낮은 등급은 낮게. 처음 잡은 숫자는 너무 높다고 해서 낮췄다):
## 일반 41.7 · 초일반 29 · 레어 14 · 에픽 7.5 · 전설 4 · 신화 2.6 · 유니크 0.7 · 울트라 0.3 · 슈퍼 0.13 · meme 0.07 (합 100%. 숫자는 본부장이 잡은 것)
const TIERS_ELITE: Array[float] = [41.7, 29.0, 14.0, 7.5, 4.0, 2.6, 0.7, 0.3, 0.13, 0.0, 0.0, 0.07]

## 무지개 뿅망치(meme)의 드롭 확률: 살인토끼 5,000마리에 한 번(0.02%, 행운이 높으면 조금 더)
const MEME_CHANCE := 0.0002

## 끝 지역(사장님 결정: 나중에 만든다)의 지역 id. 이 지역 몬스터를 잡았을 때만 ROYAL·GOD를 굴린다.
## 아직 끝 지역이 없어 비어 있다 — 그래서 지금은 어디서도 ROYAL·GOD가 나오지 않는다. 끝 지역을 만들면 여기에 적는다.
const END_REGIONS: Array[StringName] = []
## 끝 지역 몬스터 한 마리를 잡을 때 ROYAL 무기가 나올 확률: 0.0000437% (= 4.37e-7, 사장님 결정. 약 229만 마리에 한 번)
const ROYAL_CHANCE := 4.37e-7
## 끝 지역 몬스터 한 마리를 잡을 때 GOD 무기가 나올 확률: 0.00000126% (= 1.26e-8, 사장님 결정. 약 7937만 마리에 한 번)
const GOD_CHANCE := 1.26e-8
## 끝 지역 전용 이름 있는 무기(ROYAL·GOD). 다른 표(NAMED·지역 표·보스 보상)에는 넣지 않는다.
## GOD 무기는 여러 종류다: 기본 무기를 GOD 등급으로 굴린 것과 이 표의 이름 있는 GOD 무기.
## 그 가운데 가장 비싼 것이 「창세의 새벽」(1조 2003억 8226만 7344원, WeaponItem.FIXED_WON)이다.
const END_NAMED := {
	&"genesis_dawn": {"base": &"genesis_dawn", "tier": ItemRarity.Tier.GOD, "name": "창세의 새벽",
		"perks": [&"keen", &"resonant", &"counter_edge", &"chain_weak"], "source": &""},
}

## 이름 있는 무기: 기본 무기, 등급, 이름, 특성, 얻는 곳
const NAMED := {
	&"chain_incisor": {"base": &"karambit_hook", "tier": ItemRarity.Tier.EPIC, "name": "연쇄의 앞니",
		"perks": [&"keen", &"serrated", &"chain_weak"], "source": &"serial_rabbit"},
	&"silver_half_moon": {"base": &"twin_moon", "tier": ItemRarity.Tier.EPIC, "name": "은갈기 반달",
		"perks": [&"quick_hands", &"resonant", &"counter_edge"], "source": &"silvermane"},
	&"goldhorn_logger": {"base": &"shotgun_logger", "tier": ItemRarity.Tier.LEGENDARY, "name": "황금뿔 벌목꾼",
		"perks": [&"pack_breaker", &"keen", &"heavy_blow"], "source": &"goldhorn_charger"},
	&"oneeye_l14": {"base": &"sniper_l14", "tier": ItemRarity.Tier.LEGENDARY, "name": "외눈의 L-14",
		"perks": [&"one_eye", &"steady", &"resonant"], "source": &"oneeye_sniper"},
	&"maw_awl": {"base": &"pistol_bf9", "tier": ItemRarity.Tier.UNIQUE, "name": "늪턱의 송곳",
		"perks": [&"keen", &"serrated", &"last_rounds"], "source": &"mire_maw"},
	&"maw_fang": {"base": &"maw_fang", "tier": ItemRarity.Tier.UNIQUE, "name": "늪턱 이빨",
		"perks": [&"butcher", &"serrated", &"heavy_blow"], "source": &"mire_maw"},
	# 2지역 세디아 보스 스핑크스
	&"riddle_eye": {"base": &"bolt_rifle", "tier": ItemRarity.Tier.UNIQUE, "name": "수수께끼의 눈",
		"perks": [&"one_eye", &"keen", &"chain_weak"], "source": &"sphinx"},
	&"sand_king_claw": {"base": &"twin_moon", "tier": ItemRarity.Tier.UNIQUE, "name": "모래왕의 발톱",
		"perks": [&"counter_edge", &"venomous", &"quick_hands"], "source": &"sphinx"},
	# 2지역 세디아 희귀 몬스터 미라 사제
	&"priest_sunlight": {"base": &"energy_re2", "tier": ItemRarity.Tier.EPIC, "name": "태양 사제의 빛",
		"perks": [&"incendiary", &"resonant", &"keen"], "source": &"mummy_priest"},
	# meme 등급: 지금 얻을 수 있는 가장 비싼 무기(시장가치 3억 5082만 원). 살인토끼가 아주아주 드물게 떨어뜨린다.
	&"rainbow_mallet": {"base": &"rainbow_mallet", "tier": ItemRarity.Tier.MEME, "name": "무지개 뿅망치",
		"perks": [&"heavy_blow", &"quick_hands", &"chain_weak"], "source": &"killer_rabbit"},
}

## 몬스터별 무기 드롭. base: 기본 무기(등급을 굴린다) 또는 named: 이름 있는 무기,
## chance: 확률, first: 처음 쓰러뜨리면 반드시, tiers: 등급 가중치(없으면 TIERS_COMMON)
const TABLE := {
	&"killer_rabbit": [{"base": &"blood_dagger", "chance": 0.05}, {"named": &"rainbow_mallet", "chance": MEME_CHANCE}],
	&"thorn_boar": [{"base": &"sword_survey", "chance": 0.05}],
	&"bog_toad": [{"base": &"pistol_bf9", "chance": 0.05}],
	&"ash_wolf": [{"base": &"twin_moon", "chance": 0.04}],
	&"cave_spider": [{"base": &"energy_re2", "chance": 0.04}],
	&"bark_mantis": [{"base": &"karambit_hook", "chance": 0.08}],
	&"wolf_alpha": [{"base": &"rifle_bfa3", "chance": 0.3, "tiers": TIERS_ELITE}],
	&"rock_charger": [{"base": &"shotgun_logger", "chance": 0.25, "tiers": TIERS_ELITE}],
	&"serial_rabbit": [{"named": &"chain_incisor", "chance": 0.2, "first": true}],
	&"silvermane": [{"named": &"silver_half_moon", "chance": 0.2, "first": true}],
	&"goldhorn_charger": [{"named": &"goldhorn_logger", "chance": 0.2, "first": true}],
	&"oneeye_sniper": [{"named": &"oneeye_l14", "chance": 0.2, "first": true}],
	# 2지역 세디아: 탐사대가 남긴 무기(먹잇감의 유품, 둥지에 물어 간 것, 몸에 박힌 것)
	&"venom_scorpion": [{"base": &"karambit_hook", "chance": 0.06}],
	&"cactus_giant": [{"base": &"hand_axe", "chance": 0.3, "tiers": TIERS_ELITE}],
	&"sand_worm": [{"base": &"rifle_bfa3", "chance": 0.05}],
	&"dune_vulture": [{"base": &"scrap_smg", "chance": 0.05}],
	&"bandage_mummy": [{"base": &"sword_survey", "chance": 0.08}],
	&"baby_sphinx": [{"base": &"bolt_rifle", "chance": 0.06}],
	# 대피라미드: 보물상자 미믹은 옛 탐사대의 무기를 삼켜 두었다(다른 상자마다 다른 무기).
	&"chest_mimic": [{"base": &"twin_moon", "chance": 0.12, "tiers": TIERS_ELITE},
		{"base": &"scrap_smg", "chance": 0.1, "tiers": TIERS_ELITE}, {"base": &"shotgun_logger", "chance": 0.06, "tiers": TIERS_ELITE}],
	&"desert_goblin": [{"base": &"karambit_hook", "chance": 0.05}],
	&"stone_guardian": [{"base": &"hand_axe", "chance": 0.2, "tiers": TIERS_ELITE}],
	&"mummy_priest": [{"named": &"priest_sunlight", "chance": 0.2, "first": true}],
	&"sand_scarab": [{"base": &"pipe_shotgun", "chance": 0.04}],
	&"dune_fox": [{"base": &"twin_moon", "chance": 0.04}],
	# 1지역 새 종
	&"gloom_owl": [{"base": &"karambit_hook", "chance": 0.04}],
	&"river_crayfish": [{"base": &"pistol_bf9", "chance": 0.04}],
}

## 보스를 처음 쓰러뜨릴 때 그 자리에 놓는 이름 있는 무기(바닥의 무기: 주우면 가방으로)
const BOSS_FIRST_KILL := {&"mire_maw": &"maw_awl", &"sphinx": &"riddle_eye"}
## 보스를 처음 쓰러뜨릴 때 공방 창고로 바로 보내는 확정 보상(기획서 §16.2)
const BOSS_STORED := {&"mire_maw": &"maw_fang", &"sphinx": &"sand_king_claw"}
## 두 자루가 모여 합쳐지는 무기: 합쳐진 무기 → 재료 무기
const MERGED_FROM := {&"blood_dagger_twin": &"blood_dagger"}


## 이름 있는 무기를 새로 만든다. 모르는 id면 null.
## fixed_tier: 0 이상이면 그 등급으로 만든다(시험·표 확인용). 보통은 표의 등급, 보스 보상은 전설~유니크 가운데 하나.
static func named_item(id: StringName, fixed_tier: int = -1) -> WeaponItem:
	var d := named_def(id)
	if d.is_empty():
		return null
	var perks: Array[StringName] = []
	perks.assign(d.perks)
	var tier := int(d.tier)
	# 사장님 결정: 보스를 잡으면 나오는 무기는 전설~유니크 가운데 하나로 나온다(표에 유니크로 적힌 보스 무기).
	if fixed_tier >= 0:
		tier = fixed_tier
	elif BOSS_REWARDS.has(id):
		tier = BOSS_REWARD_TIERS[randi() % BOSS_REWARD_TIERS.size()]
	return WeaponItem.create(d.base, tier, perks, String(d.name))


## 보스 보상 무기(전설~유니크 가운데 하나로 나온다)
const BOSS_REWARDS: Array[StringName] = [&"maw_awl", &"maw_fang", &"riddle_eye", &"sand_king_claw", &"roar_of_all", &"beast_king_fang",
	&"ruin_railgun", &"stopped_heart_blade", &"reko_stud_rifle", &"reko_brick_spear",
	&"cho_chili_greatblade", &"warden_chain_sickle", &"kiramki", &"gate_key_shotgun", &"error_scope_rifle", &"null_pointer_dagger"]
const BOSS_REWARD_TIERS: Array[int] = [ItemRarity.Tier.LEGENDARY, ItemRarity.Tier.MYTHIC, ItemRarity.Tier.UNIQUE]


## 이름 있는 무기의 정의(지역별 표도 찾는다: 3지역 JungleDrops, 4지역 CityDrops, 5지역 ParegoDrops, 6지역 SikDrops, 끝 지역 END_NAMED).
## 모르면 빈 사전.
static func named_def(id: StringName) -> Dictionary:
	if NAMED.has(id):
		return NAMED[id]
	if JungleDrops.NAMED.has(id):
		return JungleDrops.NAMED[id]
	if END_NAMED.has(id):
		return END_NAMED[id]
	if ParegoDrops.NAMED.has(id):
		return ParegoDrops.NAMED[id]
	if SikDrops.NAMED.has(id):
		return SikDrops.NAMED[id]
	if PrisonDrops.NAMED.has(id):
		return PrisonDrops.NAMED[id]
	if BugDrops.NAMED.has(id):
		return BugDrops.NAMED[id]
	return CityDrops.NAMED.get(id, {})


## 종의 무기 드롭 표(지역별 표도 찾는다)
static func table_of(enemy_id: StringName) -> Array:
	if TABLE.has(enemy_id):
		return TABLE[enemy_id]
	if JungleDrops.TABLE.has(enemy_id):
		return JungleDrops.TABLE[enemy_id]
	if ParegoDrops.TABLE.has(enemy_id):
		return ParegoDrops.TABLE[enemy_id]
	if SikDrops.TABLE.has(enemy_id):
		return SikDrops.TABLE[enemy_id]
	if PrisonDrops.TABLE.has(enemy_id):
		return PrisonDrops.TABLE[enemy_id]
	if BugDrops.TABLE.has(enemy_id):
		return BugDrops.TABLE[enemy_id]
	return CityDrops.TABLE.get(enemy_id, [])


## 보스가 처음 쓰러질 때 놓는 이름 있는 무기(없으면 null)
static func boss_first_kill(boss_id: StringName) -> WeaponItem:
	var id: StringName = BOSS_FIRST_KILL.get(boss_id, JungleDrops.BOSS_FIRST_KILL.get(boss_id,
		CityDrops.BOSS_FIRST_KILL.get(boss_id, ParegoDrops.BOSS_FIRST_KILL.get(boss_id, SikDrops.BOSS_FIRST_KILL.get(boss_id,
		PrisonDrops.BOSS_FIRST_KILL.get(boss_id, BugDrops.BOSS_FIRST_KILL.get(boss_id, &"")))))))
	return named_item(id)


## 처치 무기 드롭을 굴린다. first_kill: 이 종을 처음 쓰러뜨렸는지(이름 있는 무기 확정 조건)
static func roll(enemy_id: StringName, luck_mult: float, first_kill: bool, rng: RandomNumberGenerator) -> Array[WeaponItem]:
	var out: Array[WeaponItem] = []
	for entry: Dictionary in table_of(enemy_id):
		var sure := first_kill and bool(entry.get("first", false))
		if not sure and rng.randf() >= minf(float(entry.chance) * luck_mult, 1.0):
			continue
		if entry.has("named"):
			var it := named_item(entry.named)
			if it:
				out.append(it)
			continue
		var tiers: Array = entry.get("tiers", TIERS_COMMON)
		out.append(WeaponItem.roll(entry.base, roll_tier(tiers, rng), rng))
	return out


# --- 끝 지역의 ROYAL·GOD ---

## 끝 지역인지(실내 구역은 바깥 지역으로 센다). regions는 시험에서 가짜 끝 지역을 넣을 때만 바꾼다.
static func is_end_region(region_id: StringName, regions: Array[StringName] = END_REGIONS) -> bool:
	if region_id == &"":
		return false
	var outer := RegionDB.parent_of(region_id)
	return regions.has(region_id) or (outer != &"" and regions.has(outer))


## 끝 지역 몬스터인지(그 종이 사는 지역이 끝 지역인지, MonsterCatalog.SPECIES_REGION)
static func is_end_species(enemy_id: StringName, regions: Array[StringName] = END_REGIONS) -> bool:
	return is_end_region(MonsterCatalog.SPECIES_REGION.get(enemy_id, &""), regions)


## 0~1 사이 수 하나(u)로 끝 지역 드롭 등급을 정한다: GOD(u < GOD_CHANCE), ROYAL(그다음 ROYAL_CHANCE 폭), 아니면 -1.
static func end_grade(u: float) -> int:
	if u < GOD_CHANCE:
		return ItemRarity.Tier.GOD
	if u < GOD_CHANCE + ROYAL_CHANCE:
		return ItemRarity.Tier.ROYAL
	return -1


## 끝 지역에서 그 등급(ROYAL·GOD)으로 나오는 무기 후보: 대장간이 만드는 보통 기본 무기 전부(그 등급으로 특성을 굴린다)와
## 끝 지역 전용 이름 있는 무기 가운데 그 등급인 것. "named:<id>" 또는 "base:<id>" 꼴로 돌려준다.
static func end_pool(grade: int) -> Array[String]:
	var out: Array[String] = []
	var bases: Array[StringName] = []
	for rid: StringName in RegionDB.ORDER:
		for b in Forge.weapons_for(rid):
			if not bases.has(b):
				bases.append(b)
	for b in bases:
		out.append("base:%s" % b)
	for id: StringName in END_NAMED:
		if int(END_NAMED[id].tier) == grade:
			out.append("named:%s" % id)
	return out


## 끝 지역 드롭 등급이 정해졌을 때 무기 하나를 만든다(후보 가운데 고르게 하나).
static func end_weapon(grade: int, rng: RandomNumberGenerator) -> WeaponItem:
	if grade != ItemRarity.Tier.ROYAL and grade != ItemRarity.Tier.GOD:
		return null
	var pool := end_pool(grade)
	if pool.is_empty():
		return null
	var pick := pool[rng.randi() % pool.size()]
	if pick.begins_with("named:"):
		return named_item(StringName(pick.trim_prefix("named:")))
	return WeaponItem.roll(StringName(pick.trim_prefix("base:")), grade, rng)


## 끝 지역 몬스터를 잡았을 때만 ROYAL·GOD를 굴린다(그 밖의 몬스터는 늘 null). 확률은 사장님이 정한 그대로
## (행운 배율을 곱하지 않는다). 지금은 END_REGIONS가 비어 있어 늘 null이다.
static func roll_end_region(enemy_id: StringName, rng: RandomNumberGenerator, regions: Array[StringName] = END_REGIONS) -> WeaponItem:
	if not is_end_species(enemy_id, regions):
		return null
	return end_weapon(end_grade(rng.randf()), rng)


## 등급 가중치에서 하나를 고른다.
static func roll_tier(weights: Array, rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for w in weights:
		total += float(w)
	var pick := rng.randf() * total
	for i in weights.size():
		pick -= float(weights[i])
		if pick < 0.0 and float(weights[i]) > 0.0:
			return i
	for i in range(weights.size() - 1, -1, -1):
		if float(weights[i]) > 0.0:
			return i
	return 0


## 이 기본 무기를 얻는 몬스터 id 목록(표·이름 있는 무기·고블린이 든 무기·보스 보상·합치기 재료 모두)
static func sources_of(base_id: StringName) -> Array[StringName]:
	if MERGED_FROM.has(base_id):
		return sources_of(MERGED_FROM[base_id])
	var out: Array[StringName] = []
	# 지역별 표(3지역 정글은 JungleDrops, 4지역 포르스 시티는 CityDrops, 5지역 파레고는 ParegoDrops)도 함께 본다.
	for drops: Dictionary in [TABLE, JungleDrops.TABLE, CityDrops.TABLE, ParegoDrops.TABLE, SikDrops.TABLE, PrisonDrops.TABLE,
			BugDrops.TABLE]:
		for enemy_id: StringName in drops:
			for entry: Dictionary in drops[enemy_id]:
				var b: StringName = entry.get("base", &"")
				if entry.has("named"):
					b = named_def(entry.named).get("base", &"")
				if b == base_id and not out.has(enemy_id):
					out.append(enemy_id)
	for table: Dictionary in [BOSS_FIRST_KILL, BOSS_STORED, JungleDrops.BOSS_FIRST_KILL, JungleDrops.BOSS_STORED,
			CityDrops.BOSS_FIRST_KILL, CityDrops.BOSS_STORED, ParegoDrops.BOSS_FIRST_KILL, ParegoDrops.BOSS_STORED,
			SikDrops.BOSS_FIRST_KILL, SikDrops.BOSS_STORED, PrisonDrops.BOSS_FIRST_KILL, PrisonDrops.BOSS_STORED,
			BugDrops.BOSS_FIRST_KILL, BugDrops.BOSS_STORED]:
		for boss_id: StringName in table:
			var named := named_def(table[boss_id])
			if named.get("base", &"") == base_id and not out.has(boss_id):
				out.append(boss_id)
	for enemy_id: StringName in Goblin.ROLE_OF:
		var spec: Dictionary = Goblin.WEAPONS.get(Goblin.ROLE_OF[enemy_id], {})
		for b: Array in spec.get("bases", []):
			if b[0] == base_id and float(spec.get("drop", 0.0)) > 0.0 and not out.has(enemy_id):
				out.append(enemy_id)
	return out
