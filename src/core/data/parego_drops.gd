class_name ParegoDrops
extends RefCounted
## 5지역 파레고의 무기 드롭(기획서 §11.1). 이 표의 기본 무기는 블록 마을 대장간도 만든다(Forge).
## 형식은 WeaponDrops와 같고, WeaponDrops가 이 표도 함께 본다(roll·named_item·sources_of).
## 블록 몬스터가 몸속에 끼워 넣어 두었거나(조립하다 주워 끼운 것), 블록 더미에 섞여 있던 옛 탐사대의 무기다.
## 포르스 시티와 겹치지 않는 무기들로 골라 대장간 목록이 4지역과 다르다.
## 이름 있는 무기: 희귀 「무지개 블록 용」의 「무지개 블록 도끼」(유니크). 여기 오는 플레이어는 4지역 보스의 유니크 레일건·
## 울트라 칼을 들고 오므로 희귀 몬스터의 무기를 4지역(신화)보다 한 등급 올렸다.
## 보스 「거대 렉오」: 처음 쓰러뜨리면 그 자리에 「렉오의 돌기 소총」, 공방 창고로 「렉오의 블록 창」. 둘 다 보스 보상 무기라
## 전설~유니크 가운데 하나로 나온다(WeaponDrops.BOSS_REWARDS, 사장님 결정). 앞 보스들이 쓰지 않은 기본 무기(돌격 소총·뼈 창)로 골랐다.

## 이름 있는 무기: 기본 무기, 희귀도, 이름, 특성, 얻는 곳
const NAMED := {
	# 희귀 몬스터 무지개 블록 용
	&"rainbow_brick_axe": {"base": &"hand_axe", "tier": ItemRarity.Tier.UNIQUE, "name": "무지개 블록 도끼",
		"perks": [&"heavy_blow", &"pack_breaker", &"keen"], "source": &"rainbow_dragon"},
	# 5지역 보스 「거대 렉오」
	&"reko_stud_rifle": {"base": &"rifle_bfa3", "tier": ItemRarity.Tier.UNIQUE, "name": "렉오의 돌기 소총",
		"perks": [&"extended_mag", &"heavy_blow", &"chain_weak"], "source": &"giant_reko"},
	&"reko_brick_spear": {"base": &"bone_spear", "tier": ItemRarity.Tier.UNIQUE, "name": "렉오의 블록 창",
		"perks": [&"butcher", &"counter_edge", &"keen"], "source": &"giant_reko"},
}

## 몬스터별 무기 드롭
const TABLE := {
	&"brick_soldier": [{"base": &"bone_spear", "chance": 0.05}],
	&"brick_bit": [{"base": &"twin_moon", "chance": 0.04}],
	&"brick_thrower": [{"base": &"pipe_shotgun", "chance": 0.05}],
	&"brick_hound": [{"base": &"hand_axe", "chance": 0.04}],
	&"brick_bird": [{"base": &"bolt_rifle", "chance": 0.05}],
	&"brick_tower": [{"base": &"shotgun_logger", "chance": 0.15, "tiers": WeaponDrops.TIERS_ELITE}],
	&"brick_titan": [{"base": &"sniper_l14", "chance": 0.25, "tiers": WeaponDrops.TIERS_ELITE}],
	&"rainbow_dragon": [{"named": &"rainbow_brick_axe", "chance": 0.2, "first": true}],
}

## 보스를 처음 쓰러뜨릴 때 그 자리에 놓는 무기 / 공방 창고로 바로 보내는 무기
const BOSS_FIRST_KILL := {&"giant_reko": &"reko_stud_rifle"}
const BOSS_STORED := {&"giant_reko": &"reko_brick_spear"}


static func has_named(id: StringName) -> bool:
	return NAMED.has(id)


static func named_item(id: StringName) -> WeaponItem:
	return WeaponDrops.named_item(id)


static func boss_first_kill(boss_id: StringName) -> WeaponItem:
	return named_item(BOSS_FIRST_KILL.get(boss_id, &""))


static func boss_stored(boss_id: StringName) -> WeaponItem:
	return named_item(BOSS_STORED.get(boss_id, &""))
