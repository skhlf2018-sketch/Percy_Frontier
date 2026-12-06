class_name JungleDrops
extends RefCounted
## 3지역 베르데온 밀림(정글)의 무기 드롭(기획서 §11.1, 이 표의 기본 무기는 밀림 관문 대장간도 만든다: Forge). 형식은 WeaponDrops와 같고,
## WeaponDrops가 이 표도 함께 본다(roll·named_item·sources_of). 등급은 숫자가 아니라 이름(ItemRarity.Tier.EPIC·UNIQUE)으로
## 적어 두었다(등급 열거가 12단계로 바뀌어도 같은 이름을 따른다). 보스 전용 무기는 유니크, 희귀 몬스터의 것은 에픽.

## 이름 있는 무기: 기본 무기, 희귀도, 이름, 특성, 얻는 곳
const NAMED := {
	# 희귀 몬스터 이끼섬 거북
	&"tortoise_harpoon": {"base": &"bone_spear", "tier": ItemRarity.Tier.EPIC, "name": "거북섬의 작살",
		"perks": [&"heavy_blow", &"keen", &"resonant"], "source": &"moss_tortoise"},
	# 3지역 보스 「동물의 왕-국」
	&"roar_of_all": {"base": &"shotgun_logger", "tier": ItemRarity.Tier.UNIQUE, "name": "만물의 포효",
		"perks": [&"pack_breaker", &"heavy_blow", &"venomous"], "source": &"beast_kingdom"},
	&"beast_king_fang": {"base": &"chief_greatblade", "tier": ItemRarity.Tier.UNIQUE, "name": "짐승왕의 송곳니",
		"perks": [&"butcher", &"serrated", &"counter_edge"], "source": &"beast_kingdom"},
}

## 몬스터별 무기 드롭(탐사대가 남긴 무기: 투숭이가 훔쳐 간 것, 둥지에 물어 간 것, 삼킨 것, 몸에 박힌 것)
const TABLE := {
	&"jungle_monkey": [{"base": &"pistol_bf9", "chance": 0.04}],
	&"great_beak": [{"base": &"scrap_smg", "chance": 0.05}],
	&"gulp_trap": [{"base": &"sword_survey", "chance": 0.06}],
	&"rhino_beetle": [{"base": &"hand_axe", "chance": 0.15, "tiers": WeaponDrops.TIERS_ELITE}],
	&"shadow_jaguar": [{"base": &"karambit_hook", "chance": 0.3, "tiers": WeaponDrops.TIERS_ELITE}],
	&"vine_snake": [{"base": &"twin_moon", "chance": 0.04}],
	&"moss_tortoise": [{"named": &"tortoise_harpoon", "chance": 0.2, "first": true}],
}

## 보스를 처음 쓰러뜨릴 때 그 자리에 놓는 무기 / 공방 창고로 바로 보내는 무기
const BOSS_FIRST_KILL := {&"beast_kingdom": &"roar_of_all"}
const BOSS_STORED := {&"beast_kingdom": &"beast_king_fang"}


static func has_named(id: StringName) -> bool:
	return NAMED.has(id)


static func named_item(id: StringName) -> WeaponItem:
	return WeaponDrops.named_item(id)


static func boss_first_kill(boss_id: StringName) -> WeaponItem:
	return named_item(BOSS_FIRST_KILL.get(boss_id, &""))


static func boss_stored(boss_id: StringName) -> WeaponItem:
	return named_item(BOSS_STORED.get(boss_id, &""))
