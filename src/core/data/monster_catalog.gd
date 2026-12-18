class_name MonsterCatalog
extends RefCounted
## 몬스터 카탈로그 목표(기획서 §14.1: 일반 250 · 희귀 50, §16.1: 지역 보스 12). 유니크 몬스터는 없앴다.
## 도감의 수집 현황과 문서(docs/design/몬스터_카탈로그.md)가 같은 목표를 쓴다.

const CATEGORIES: Array[StringName] = [&"normal", &"rare", &"boss"]
const TARGETS := {&"normal": 250, &"rare": 50, &"boss": 12}
const NAMES := {&"normal": "일반", &"rare": "희귀", &"boss": "보스"}
## 지역별 목표(기획서 §25.3: 한 번에 다 만들지 않고 지역별로 채운다). 문서의 「지역별 배분」 표와 같다.
## 지금 만든 지역만 적는다(1지역 퍼시 외곽권, 2지역 세디아 — 대피라미드 안은 세디아에 센다, 3지역 써디 정글,
## 4지역 포르스 시티 — 기계성 안은 포르스 시티에 센다, 5지역 파레고, 6지역 식시티, 7지역 세비(감옥)).
const REGION_TARGETS := {
	&"percy_outskirts": {&"normal": 20, &"rare": 4, &"boss": 1},
	&"sedia": {&"normal": 22, &"rare": 4, &"boss": 1},
	&"jungle": {&"normal": 22, &"rare": 4, &"boss": 1},
	&"city": {&"normal": 22, &"rare": 5, &"boss": 1},
	&"parego": {&"normal": 22, &"rare": 5, &"boss": 1},
	&"sikcity": {&"normal": 22, &"rare": 5, &"boss": 1},
	&"prison": {&"normal": 22, &"rare": 5, &"boss": 1},
	&"bugworld": {&"normal": 22, &"rare": 5, &"boss": 1},
}
## 이 빌드에 있는 종이 사는 지역(도감 지역별 현황). 새 종을 만들면 여기에 적는다(테스트가 빠진 종을 찾는다).
const SPECIES_REGION := {
	# 1지역 퍼시 외곽권
	&"killer_rabbit": &"percy_outskirts", &"horn_rabbit": &"percy_outskirts", &"serial_rabbit": &"percy_outskirts",
	&"mossback_calf": &"percy_outskirts", &"rock_charger": &"percy_outskirts", &"goldhorn_charger": &"percy_outskirts",
	&"thorn_boar": &"percy_outskirts", &"bog_toad": &"percy_outskirts", &"spore_spitter": &"percy_outskirts",
	&"bloat_pod": &"percy_outskirts", &"spore_mother": &"percy_outskirts", &"ash_wolf": &"percy_outskirts",
	&"wolf_alpha": &"percy_outskirts", &"silvermane": &"percy_outskirts", &"bark_mantis": &"percy_outskirts",
	&"cave_spider": &"percy_outskirts", &"cave_bat": &"percy_outskirts", &"goblin_scout": &"percy_outskirts",
	&"goblin_brute": &"percy_outskirts", &"goblin_gunner": &"percy_outskirts", &"goblin_thrower": &"percy_outskirts",
	&"goblin_shaman": &"percy_outskirts", &"goblin_chief": &"percy_outskirts", &"oneeye_sniper": &"percy_outskirts",
	&"mire_maw": &"percy_outskirts", &"gloom_owl": &"percy_outskirts", &"river_crayfish": &"percy_outskirts",
	&"snap_vine": &"percy_outskirts",
	# 2지역 세디아(대피라미드 포함)
	&"needle_cactus": &"sedia", &"barrel_cactus": &"sedia", &"cactus_giant": &"sedia", &"venom_scorpion": &"sedia",
	&"baby_sphinx": &"sedia", &"sand_worm": &"sedia", &"dune_vulture": &"sedia", &"bandage_mummy": &"sedia",
	&"sphinx": &"sedia", &"chest_mimic": &"sedia", &"desert_goblin": &"sedia", &"sand_scarab": &"sedia",
	&"stone_guardian": &"sedia", &"mummy_priest": &"sedia", &"sand_lizard": &"sedia", &"dune_fox": &"sedia",
	# 3지역 써디 정글(야외 8종 + 보스 + 보스가 부를 때만 나오는 정글 고블린. 왕의 분신은 카탈로그에 세지 않는다)
	&"jungle_monkey": &"jungle", &"dart_frog": &"jungle", &"vine_snake": &"jungle", &"shadow_jaguar": &"jungle",
	&"great_beak": &"jungle", &"gulp_trap": &"jungle", &"rhino_beetle": &"jungle", &"moss_tortoise": &"jungle",
	&"beast_kingdom": &"jungle", &"jungle_goblin": &"jungle",
	# 4지역 포르스 시티(적은 모두 로봇. 기계성 안 포함)
	&"glitch_robot": &"city", &"robot_spider": &"city", &"patrol_drone": &"city", &"sentry_turret": &"city",
	&"guard_robot": &"city", &"scrap_golem": &"city", &"gold_courier": &"city", &"ruined_robot": &"city",
	# 5지역 파레고(적은 모두 블록을 조립해 만든 몬스터. 「합체 블록 거인」은 꼬마 블록이들이 합체해야만 나온다. 보스 「거대 렉오」)
	&"brick_soldier": &"parego", &"brick_bit": &"parego", &"brick_titan": &"parego", &"brick_thrower": &"parego",
	&"brick_hound": &"parego", &"brick_bird": &"parego", &"brick_tower": &"parego", &"rainbow_dragon": &"parego",
	&"giant_reko": &"parego",
	# 6지역 식시티(원시 부족과 옛날 짐승. 부하 보스 「추장추장 고~추장」은 진짜 보스가 아니라 일반(정예처럼)으로 센다)
	&"spear_warrior": &"sikcity", &"sling_hunter": &"sikcity", &"drum_shaman": &"sikcity", &"sabertooth": &"sikcity",
	&"cave_bear": &"sikcity", &"woolly_rhino": &"sikcity", &"woolly_mammoth": &"sikcity", &"giant_elk": &"sikcity", &"gochu_chief": &"sikcity",
	&"cho_gochujang": &"sikcity",
	# 식시티 고인돌 제단 밑 「식#@싯2347..?티」의 공룡(식시티에 센다)
	&"tri_horn": &"sikcity", &"club_tail": &"sikcity", &"long_neck": &"sikcity",
	# 7지역 세비(감옥)(이름은 임시): 교도관(전부 Lv 145~180)과 보스 「교도관 대표」
	&"patrol_guard": &"prison", &"guard_dog": &"prison", &"shock_guard": &"prison", &"shield_guard": &"prison",
	&"tower_gunner": &"prison", &"head_jailer": &"prison", &"warden_chief": &"prison",
	# 8지역 「에#$이21^티*&!야」: 그림이 안 입혀진 회색 몬스터·이름이 깨진 몬스터(Lv 185~215)와 보스 「오류」(Lv 230)
	&"grey_wolf": &"bugworld", &"tpose_dummy": &"bugworld", &"missing_cube": &"bugworld", &"clone_goblin": &"bugworld",
	&"lag_spider": &"bugworld", &"lod_mammoth": &"bugworld", &"wire_ghost": &"bugworld", &"glitch_error": &"bugworld",
}
## 보스 등급(패리가 안 통하고 보스 체력바가 뜬다)이지만 지역 보스가 아닌 부하 보스. 카탈로그에서는 일반으로 센다
## (보스 12종 = 기본 12개 지역마다 1종, 기획서 §16.1).
const SUB_BOSSES: Array[StringName] = [&"gochu_chief"]


## 위협 등급으로 카탈로그 구분을 정한다(일반·강화·정예는 일반 카탈로그).
static func category_of(data: EnemyData) -> StringName:
	if SUB_BOSSES.has(data.id):
		return &"normal"
	match data.threat_tier:
		EnemyData.ThreatTier.RARE:
			return &"rare"
		EnemyData.ThreatTier.BOSS:
			return &"boss"
	return &"normal"


## 구분별 {"target": 목표, "made": 이 빌드에 있는 종 수, "found": 도감에 오른 종 수}
static func progress() -> Dictionary:
	var out := {}
	for c in CATEGORIES:
		out[c] = {"target": TARGETS[c], "made": 0, "found": 0}
	for data: EnemyData in GameDB.ENEMIES:
		if not data.in_catalog:
			continue
		var c := category_of(data)
		out[c].made += 1
		if is_found(data):
			out[c].found += 1
	return out


static func is_found(data: EnemyData) -> bool:
	return GameState.bestiary.is_discovered(data.id)


## 종이 사는 지역(모르면 &"")
static func region_of(data: EnemyData) -> StringName:
	return SPECIES_REGION.get(data.id, &"")


## 지역의 구분별 {"target": 목표, "made": 이 빌드에 있는 종 수}
static func region_progress(region_id: StringName) -> Dictionary:
	var out := {}
	var targets: Dictionary = REGION_TARGETS.get(region_id, {})
	for c in CATEGORIES:
		out[c] = {"target": int(targets.get(c, 0)), "made": 0}
	for data: EnemyData in GameDB.ENEMIES:
		if data.in_catalog and region_of(data) == region_id:
			out[category_of(data)].made += 1
	return out
