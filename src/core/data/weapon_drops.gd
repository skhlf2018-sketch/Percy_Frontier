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
## 등급은 12단계(ItemRarity). 굴려서 나오는 무기는 전설까지이고, 신화부터는 이름 있는 무기로만 나온다.

## 등급 가중치 [일반, 초일반, 레어, 에픽, 전설]
const TIERS_COMMON: Array[int] = [70, 24, 6, 0, 0]
const TIERS_ELITE: Array[int] = [0, 35, 45, 17, 3]

## 무지개 뿅망치(meme)의 드롭 확률: 살인토끼 5,000마리에 한 번(0.02%, 행운이 높으면 조금 더)
const MEME_CHANCE := 0.0002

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
	# meme 등급: 게임에서 가장 비싼 무기(시장가치 3억 5082만 원). 살인토끼가 아주아주 드물게 떨어뜨린다.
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
	&"ruin_railgun", &"stopped_heart_blade"]
const BOSS_REWARD_TIERS: Array[int] = [ItemRarity.Tier.LEGENDARY, ItemRarity.Tier.MYTHIC, ItemRarity.Tier.UNIQUE]


## 이름 있는 무기의 정의(지역별 표도 찾는다: 3지역 JungleDrops, 4지역 CityDrops). 모르면 빈 사전.
static func named_def(id: StringName) -> Dictionary:
	if NAMED.has(id):
		return NAMED[id]
	if JungleDrops.NAMED.has(id):
		return JungleDrops.NAMED[id]
	return CityDrops.NAMED.get(id, {})


## 종의 무기 드롭 표(지역별 표도 찾는다)
static func table_of(enemy_id: StringName) -> Array:
	if TABLE.has(enemy_id):
		return TABLE[enemy_id]
	if JungleDrops.TABLE.has(enemy_id):
		return JungleDrops.TABLE[enemy_id]
	return CityDrops.TABLE.get(enemy_id, [])


## 보스가 처음 쓰러질 때 놓는 이름 있는 무기(없으면 null)
static func boss_first_kill(boss_id: StringName) -> WeaponItem:
	var id: StringName = BOSS_FIRST_KILL.get(boss_id, JungleDrops.BOSS_FIRST_KILL.get(boss_id,
		CityDrops.BOSS_FIRST_KILL.get(boss_id, &"")))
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
	# 지역별 표(3지역 정글은 JungleDrops, 4지역 포디 시티는 CityDrops)도 함께 본다.
	for drops: Dictionary in [TABLE, JungleDrops.TABLE, CityDrops.TABLE]:
		for enemy_id: StringName in drops:
			for entry: Dictionary in drops[enemy_id]:
				var b: StringName = entry.get("base", &"")
				if entry.has("named"):
					b = named_def(entry.named).get("base", &"")
				if b == base_id and not out.has(enemy_id):
					out.append(enemy_id)
	for table: Dictionary in [BOSS_FIRST_KILL, BOSS_STORED, JungleDrops.BOSS_FIRST_KILL, JungleDrops.BOSS_STORED,
			CityDrops.BOSS_FIRST_KILL, CityDrops.BOSS_STORED]:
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
