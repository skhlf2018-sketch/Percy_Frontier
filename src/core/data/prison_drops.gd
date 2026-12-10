class_name PrisonDrops
extends RefCounted
## 7지역 「세비」(사장님이 지은 이름)의 무기 드롭(기획서 §11.1). 이 표의 기본 무기는 죄수 은신처 대장간도 만든다(Forge).
## 형식은 WeaponDrops와 같고, WeaponDrops가 이 표도 함께 본다(roll·named_item·sources_of).
## 교도관들이 압수품 창고에서 꺼내 들고 다니는 무기다.
## 보스 「교도관 대표」: 처음 쓰러뜨리면 그 자리에 「키람키」(열쇠로 만든 카람빗, 이름은 사장님이 지은 그대로),
## 무기 공방 창고로 「정문 열쇠 산탄총」(이름은 임시). 예전의 바닥 보상 「대표의 수갑 사슬낫」은 키람키로 바뀌었다(이름 표는 남겨 둔다).
## 보스 보상 무기라 전설~유니크 가운데 하나로 나온다(WeaponDrops.BOSS_REWARDS, 사장님 결정).
## 정예 「열쇠 든 간수장」: 처음 쓰러뜨리면 「간수장의 쇠몽둥이」(유니크)를 반드시 떨어뜨린다.

## 이름 있는 무기: 기본 무기, 희귀도, 이름, 특성, 얻는 곳
const NAMED := {
	&"jailer_club": {"base": &"goblin_cleaver", "tier": ItemRarity.Tier.UNIQUE, "name": "간수장의 쇠몽둥이",
		"perks": [&"heavy_blow", &"keen", &"butcher"], "source": &"head_jailer"},
	&"warden_chain_sickle": {"base": &"karambit_hook", "tier": ItemRarity.Tier.UNIQUE, "name": "대표의 수갑 사슬낫",
		"perks": [&"counter_edge", &"serrated", &"keen"], "source": &"warden_chief"},
	&"kiramki": {"base": &"kiramki", "tier": ItemRarity.Tier.UNIQUE, "name": "키람키",
		"perks": [&"counter_edge", &"serrated", &"keen"], "source": &"warden_chief"},
	&"gate_key_shotgun": {"base": &"pipe_shotgun", "tier": ItemRarity.Tier.UNIQUE, "name": "정문 열쇠 산탄총",
		"perks": [&"pack_breaker", &"heavy_blow", &"incendiary"], "source": &"warden_chief"},
}

## 몬스터별 무기 드롭
const TABLE := {
	&"patrol_guard": [{"base": &"pistol_bf9", "chance": 0.05}],
	&"guard_dog": [{"base": &"blood_dagger", "chance": 0.04}],
	&"shock_guard": [{"base": &"energy_re2", "chance": 0.04}],
	&"shield_guard": [{"base": &"pipe_shotgun", "chance": 0.05}],
	&"tower_gunner": [{"base": &"sniper_l14", "chance": 0.05}, {"base": &"bolt_rifle", "chance": 0.03}],
	&"head_jailer": [{"named": &"jailer_club", "chance": 0.2, "first": true},
		{"base": &"goblin_cleaver", "chance": 0.15, "tiers": WeaponDrops.TIERS_ELITE}],
}

## 보스를 처음 쓰러뜨릴 때 그 자리에 놓는 무기 / 공방 창고로 바로 보내는 무기
const BOSS_FIRST_KILL := {&"warden_chief": &"kiramki"}
const BOSS_STORED := {&"warden_chief": &"gate_key_shotgun"}


static func has_named(id: StringName) -> bool:
	return NAMED.has(id)


static func named_item(id: StringName) -> WeaponItem:
	return WeaponDrops.named_item(id)


static func boss_first_kill(boss_id: StringName) -> WeaponItem:
	return named_item(BOSS_FIRST_KILL.get(boss_id, &""))


static func boss_stored(boss_id: StringName) -> WeaponItem:
	return named_item(BOSS_STORED.get(boss_id, &""))
