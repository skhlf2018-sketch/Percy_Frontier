class_name SikDrops
extends RefCounted
## 6지역 식시티의 무기 드롭(기획서 §11.1). 이 표의 기본 무기는 식시티 움집 마을 대장간도 만든다(Forge).
## 형식은 WeaponDrops와 같고, WeaponDrops가 이 표도 함께 본다(roll·named_item·sources_of).
## 부족 사람들이 옛 탐사대의 짐에서 주워 들고 다니거나, 옛날 짐승의 굴에 굴러다니던 무기다. 파레고와 겹치지 않게 골랐다.
## 이름 있는 무기: 희귀 「큰뿔사슴」의 「큰뿔 손도끼」(유니크, 처음 쓰러뜨리면 반드시).
## 보스 「고추장고추장 초~고추장」: 처음 쓰러뜨리면 그 자리에 「고추장 항아리 산탄총」, 공방 창고로 「초~고추장의 고추 대검」.
## 둘 다 보스 보상 무기라 전설~유니크 가운데 하나로 나온다(WeaponDrops.BOSS_REWARDS, 사장님 결정). 이름은 임시(사장님이 바꿀 수 있다).

## 이름 있는 무기: 기본 무기, 희귀도, 이름, 특성, 얻는 곳
const NAMED := {
	# 희귀 몬스터 큰뿔사슴
	&"elk_antler_axe": {"base": &"hand_axe", "tier": ItemRarity.Tier.UNIQUE, "name": "큰뿔 손도끼",
		"perks": [&"heavy_blow", &"serrated", &"keen"], "source": &"giant_elk"},
	# 6지역 보스 「고추장고추장 초~고추장」
	&"gochu_jar_shotgun": {"base": &"shotgun_logger", "tier": ItemRarity.Tier.UNIQUE, "name": "고추장 항아리 산탄총",
		"perks": [&"incendiary", &"pack_breaker", &"heavy_blow"], "source": &"cho_gochujang"},
	&"cho_chili_greatblade": {"base": &"chief_greatblade", "tier": ItemRarity.Tier.UNIQUE, "name": "초~고추장의 고추 대검",
		"perks": [&"butcher", &"counter_edge", &"incendiary"], "source": &"cho_gochujang"},
}

## 몬스터별 무기 드롭
const TABLE := {
	&"spear_warrior": [{"base": &"bone_spear", "chance": 0.05}],
	&"sling_hunter": [{"base": &"pistol_bf9", "chance": 0.04}, {"base": &"scrap_smg", "chance": 0.03}],
	&"drum_shaman": [{"base": &"karambit_hook", "chance": 0.04}],
	&"sabertooth": [{"base": &"sword_survey", "chance": 0.04}],
	&"cave_bear": [{"base": &"hand_axe", "chance": 0.05}],
	&"woolly_rhino": [{"base": &"rifle_bfa3", "chance": 0.04}],
	&"woolly_mammoth": [{"base": &"chief_greatblade", "chance": 0.15, "tiers": WeaponDrops.TIERS_ELITE}],
	&"giant_elk": [{"named": &"elk_antler_axe", "chance": 0.2, "first": true}],
}

## 보스를 처음 쓰러뜨릴 때 그 자리에 놓는 무기 / 공방 창고로 바로 보내는 무기
const BOSS_FIRST_KILL := {&"cho_gochujang": &"gochu_jar_shotgun"}
const BOSS_STORED := {&"cho_gochujang": &"cho_chili_greatblade"}


static func has_named(id: StringName) -> bool:
	return NAMED.has(id)


static func named_item(id: StringName) -> WeaponItem:
	return WeaponDrops.named_item(id)


static func boss_first_kill(boss_id: StringName) -> WeaponItem:
	return named_item(BOSS_FIRST_KILL.get(boss_id, &""))


static func boss_stored(boss_id: StringName) -> WeaponItem:
	return named_item(BOSS_STORED.get(boss_id, &""))
