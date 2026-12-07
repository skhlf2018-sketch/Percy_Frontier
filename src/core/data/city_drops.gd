class_name CityDrops
extends RefCounted
## 4지역 포디 시티의 무기 드롭(기획서 §11.1). 이 표의 기본 무기는 홀로그램 마을 대장간도 만든다(Forge).
## 형식은 WeaponDrops와 같고, WeaponDrops가 이 표도 함께 본다(roll·named_item·sources_of).
## 로봇이 몸속에 넣어 두었거나(고장 난 로봇이 주워 담은 것), 고철 거인의 몸에 엉겨 붙은 옛 탐사대의 무기다.
## 이름 있는 무기: 희귀 「황금 배달 로봇」은 에픽, 보스 「파멸된 로봇」은 유니크.

## 이름 있는 무기: 기본 무기, 희귀도, 이름, 특성, 얻는 곳
const NAMED := {
	# 희귀 몬스터 황금 배달 로봇
	&"lightning_delivery": {"base": &"energy_re2", "tier": ItemRarity.Tier.EPIC, "name": "번개 배송",
		"perks": [&"quick_hands", &"keen", &"resonant"], "source": &"gold_courier"},
	# 4지역 보스 「파멸된 로봇」
	&"ruin_railgun": {"base": &"sniper_l14", "tier": ItemRarity.Tier.UNIQUE, "name": "파멸의 레일건",
		"perks": [&"one_eye", &"heavy_blow", &"chain_weak"], "source": &"ruined_robot"},
	&"stopped_heart_blade": {"base": &"sword_survey", "tier": ItemRarity.Tier.UNIQUE, "name": "멈춘 심장의 칼날",
		"perks": [&"butcher", &"counter_edge", &"quick_hands"], "source": &"ruined_robot"},
}

## 몬스터별 무기 드롭
const TABLE := {
	&"glitch_robot": [{"base": &"sword_survey", "chance": 0.05}],
	&"robot_spider": [{"base": &"karambit_hook", "chance": 0.04}],
	&"patrol_drone": [{"base": &"energy_re2", "chance": 0.05}],
	&"sentry_turret": [{"base": &"scrap_smg", "chance": 0.08}],
	&"guard_robot": [{"base": &"pistol_bf9", "chance": 0.15, "tiers": WeaponDrops.TIERS_ELITE}],
	&"scrap_golem": [{"base": &"rifle_bfa3", "chance": 0.25, "tiers": WeaponDrops.TIERS_ELITE}],
	&"gold_courier": [{"named": &"lightning_delivery", "chance": 0.2, "first": true}],
}

## 보스를 처음 쓰러뜨릴 때 그 자리에 놓는 무기 / 공방 창고로 바로 보내는 무기
const BOSS_FIRST_KILL := {&"ruined_robot": &"ruin_railgun"}
const BOSS_STORED := {&"ruined_robot": &"stopped_heart_blade"}


static func has_named(id: StringName) -> bool:
	return NAMED.has(id)


static func named_item(id: StringName) -> WeaponItem:
	return WeaponDrops.named_item(id)


static func boss_first_kill(boss_id: StringName) -> WeaponItem:
	return named_item(BOSS_FIRST_KILL.get(boss_id, &""))


static func boss_stored(boss_id: StringName) -> WeaponItem:
	return named_item(BOSS_STORED.get(boss_id, &""))
