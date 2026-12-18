class_name BugDrops
extends RefCounted
## 8지역 「버그 세상」(이름은 임시)의 무기 드롭(기획서 §11.1). 이 표의 기본 무기는 저장 마을 대장간도 만든다(Forge).
## 형식은 WeaponDrops와 같고, WeaponDrops가 이 표도 함께 본다(roll·named_item·sources_of).
## 고장 난 세상에 흘러든 앞 지역 무기들이다(그림이 덜 입혀진 채로 떨어진다).
## 보스 「오류」(이름 임시): 처음 쓰러뜨리면 그 자리에 「오류의 깨진 조준경」(저격총, 이름 임시), 무기 공방 창고로 「널 포인터 단검」
## (이름 임시). 보스 보상 무기라 전설~유니크 가운데 하나로 나온다(WeaponDrops.BOSS_REWARDS, 사장님 결정).
## 희귀 「와이어프레임」: 처음 쓰러뜨리면 「와이어 채찍 단검」(유니크)을 반드시 떨어뜨린다.

## 이름 있는 무기: 기본 무기, 희귀도, 이름, 특성, 얻는 곳
const NAMED := {
	&"wire_karambit": {"base": &"karambit_hook", "tier": ItemRarity.Tier.UNIQUE, "name": "와이어 채찍 단검",
		"perks": [&"quick_hands", &"serrated", &"keen"], "source": &"wire_ghost"},
	&"error_scope_rifle": {"base": &"sniper_l14", "tier": ItemRarity.Tier.UNIQUE, "name": "오류의 깨진 조준경",
		"perks": [&"one_eye", &"chain_weak", &"keen"], "source": &"glitch_error"},
	&"null_pointer_dagger": {"base": &"blood_dagger", "tier": ItemRarity.Tier.UNIQUE, "name": "널 포인터 단검",
		"perks": [&"counter_edge", &"serrated", &"butcher"], "source": &"glitch_error"},
}

## 몬스터별 무기 드롭
const TABLE := {
	&"grey_wolf": [{"base": &"blood_dagger", "chance": 0.04}],
	&"tpose_dummy": [{"base": &"rifle_bfa3", "chance": 0.05}],
	&"missing_cube": [{"base": &"energy_re2", "chance": 0.05}],
	&"clone_goblin": [{"base": &"scrap_smg", "chance": 0.05}, {"base": &"hand_axe", "chance": 0.03}],
	&"lag_spider": [{"base": &"shotgun_logger", "chance": 0.05}],
	&"lod_mammoth": [{"base": &"bone_spear", "chance": 0.15, "tiers": WeaponDrops.TIERS_ELITE}],
	&"wire_ghost": [{"named": &"wire_karambit", "chance": 0.2, "first": true},
		{"base": &"karambit_hook", "chance": 0.15, "tiers": WeaponDrops.TIERS_ELITE}],
}

## 보스를 처음 쓰러뜨릴 때 그 자리에 놓는 무기 / 공방 창고로 바로 보내는 무기
const BOSS_FIRST_KILL := {&"glitch_error": &"error_scope_rifle"}
const BOSS_STORED := {&"glitch_error": &"null_pointer_dagger"}


static func has_named(id: StringName) -> bool:
	return NAMED.has(id)


static func named_item(id: StringName) -> WeaponItem:
	return WeaponDrops.named_item(id)


static func boss_first_kill(boss_id: StringName) -> WeaponItem:
	return named_item(BOSS_FIRST_KILL.get(boss_id, &""))


static func boss_stored(boss_id: StringName) -> WeaponItem:
	return named_item(BOSS_STORED.get(boss_id, &""))
