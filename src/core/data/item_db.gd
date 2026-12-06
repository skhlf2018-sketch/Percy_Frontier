class_name ItemDB
extends RefCounted
## 재료·의뢰 물품(기획서 §11.2: 일반 화폐 1종과 지역 재료). 재료는 무게 제한 없는 별도 보관함에 들어간다(§11.5).
## 몬스터별 드롭 표와 은화 범위도 여기서 정한다. 수치는 시험 후 조정한다.

const BASE_ITEMS := {
	&"rabbit_fur": {"name": "살인토끼 털", "value": 6, "color": Color(0.92, 0.9, 0.84),
		"desc": "부드럽지만 질긴 털. 잡화점에서 사 간다."},
	&"rabbit_fang": {"name": "날카로운 앞니", "value": 14, "color": Color(0.95, 0.95, 0.9),
		"desc": "살인토끼의 앞니. 무기 공방에서 날붙이 강화에 쓴다."},
	&"stone_scale": {"name": "돌비늘 조각", "value": 20, "color": Color(0.55, 0.52, 0.48),
		"desc": "바위등 돌격수의 등껍질 조각. 단단해서 장비 강화와 설비 수리에 쓰인다."},
	&"charger_horn": {"name": "돌격수 뿔", "value": 60, "color": Color(0.72, 0.62, 0.45),
		"desc": "좀처럼 온전히 얻기 힘든 뿔. 공방에서 총기 강화에 쓴다."},
	&"fire_spore": {"name": "발화 포자", "value": 10, "color": Color(1.0, 0.55, 0.2),
		"desc": "문지르면 불꽃이 튀는 포자. 조심해서 다뤄야 한다."},
	&"spore_sac": {"name": "포자 주머니", "value": 24, "color": Color(0.95, 0.4, 0.3),
		"desc": "포자 사수의 발화 주머니. 공명 연구소가 연구용으로 산다."},
	&"herb_basket": {"name": "약초 바구니", "value": 0, "color": Color(0.6, 0.8, 0.4), "quest": true,
		"desc": "여관 주인 마르타가 늪 연못가에서 잃어버린 바구니."},
	# --- 1지역 새 종의 재료 ---
	&"rabbit_horn": {"name": "뿔토끼 뿔", "value": 12, "color": Color(0.82, 0.76, 0.62),
		"desc": "짧고 단단한 뿔. 갈아서 화살촉이나 장식에 쓴다."},
	&"wolf_pelt": {"name": "잿빛 늑대 가죽", "value": 14, "color": Color(0.55, 0.53, 0.5),
		"desc": "두껍고 따뜻한 가죽. 잡화점에서 사 간다."},
	&"wolf_fang": {"name": "늑대 송곳니", "value": 18, "color": Color(0.94, 0.92, 0.85),
		"desc": "날카로운 송곳니. 무기 공방에서 날붙이 강화에 쓴다."},
	&"alpha_mane": {"name": "우두머리의 갈기", "value": 60, "color": Color(0.25, 0.23, 0.22),
		"desc": "늑대 우두머리의 검은 갈기. 사냥꾼들이 높이 쳐 준다."},
	&"goblin_trinket": {"name": "고블린 장신구", "value": 10, "color": Color(0.7, 0.55, 0.3),
		"desc": "뼈와 쇳조각을 엮은 장신구. 잡동사니지만 값은 쳐 준다."},
	&"scrap_parts": {"name": "녹슨 부품", "value": 12, "color": Color(0.55, 0.45, 0.38),
		"desc": "고블린 총에서 떼어 낸 부품. 무기 공방에서 총기 손질에 쓴다."},
	&"hex_bead": {"name": "주술 구슬", "value": 30, "color": Color(0.35, 0.9, 0.55),
		"desc": "고블린 주술사의 구슬. 희미하게 빛난다. 공명 연구소가 산다."},
	&"chief_seal": {"name": "두목의 인장", "value": 80, "color": Color(0.85, 0.7, 0.3),
		"desc": "고블린 두목이 목에 걸던 인장. 퍼시 경비대에 가져가면 좋아한다."},
	&"moss_hide": {"name": "이끼등 가죽", "value": 16, "color": Color(0.4, 0.48, 0.3),
		"desc": "이끼가 낀 두꺼운 가죽 조각."},
	&"boar_tusk": {"name": "멧돼지 엄니", "value": 16, "color": Color(0.92, 0.88, 0.76),
		"desc": "휘어진 엄니. 손잡이나 장식으로 쓴다."},
	&"thorn_bristle": {"name": "가시 갈기", "value": 10, "color": Color(0.5, 0.42, 0.3),
		"desc": "멧돼지 등의 억센 가시털. 솔을 만든다."},
	&"toad_gland": {"name": "두꺼비 독샘", "value": 18, "color": Color(0.7, 0.75, 0.3),
		"desc": "쓸개즙이 든 샘. 조심해서 다루면 약재가 된다."},
	&"mantis_blade": {"name": "사마귀 낫", "value": 30, "color": Color(0.46, 0.4, 0.3),
		"desc": "나무껍질 사마귀의 앞다리 낫. 가볍고 날카롭다."},
	&"spider_silk": {"name": "거미줄 뭉치", "value": 14, "color": Color(0.9, 0.9, 0.92),
		"desc": "끈적한 거미줄. 말리면 질긴 실이 된다."},
	&"venom_sac": {"name": "독주머니", "value": 22, "color": Color(0.5, 0.2, 0.5),
		"desc": "동굴 거미의 독주머니."},
	&"bat_wing": {"name": "박쥐 날개막", "value": 8, "color": Color(0.25, 0.2, 0.2),
		"desc": "얇고 질긴 막."},
	&"mother_core": {"name": "포자 모체의 핵", "value": 90, "color": Color(1.0, 0.45, 0.3),
		"desc": "아직 따뜻한 붉은 핵. 공명 연구소가 탐내는 표본."},
	# 희귀 전리품: 희귀 몬스터를 쓰러뜨린 증표. 값이 높고, "모두 판다"에서 빠진다.
	&"serial_fang": {"name": "연쇄살인범의 앞니", "value": 90, "color": Color(0.8, 0.15, 0.15), "trophy": true,
		"desc": "검은 토끼의 붉게 물든 앞니. 희귀 짐승을 쓰러뜨린 증표로, 잡화점이 값을 높이 쳐 준다."},
	&"silver_mane": {"name": "은갈기", "value": 120, "color": Color(0.8, 0.88, 1.0), "trophy": true,
		"desc": "서리가 맺힌 은빛 갈기. 희귀 짐승을 쓰러뜨린 증표로, 잡화점이 값을 높이 쳐 준다."},
	&"oneeye_lens": {"name": "외눈의 조준경", "value": 110, "color": Color(0.45, 0.75, 1.0), "trophy": true,
		"desc": "외눈 저격수가 아끼던 조준경. 깨진 렌즈 너머로 아직 먼 곳이 또렷하다. 잡화점이 값을 높이 쳐 준다."},
	&"gold_horn": {"name": "황금뿔", "value": 150, "color": Color(1.0, 0.8, 0.3), "trophy": true,
		"desc": "황금뿔 돌격수의 뿔. 희귀 짐승을 쓰러뜨린 증표로, 잡화점이 값을 높이 쳐 준다."},
	# 보스 재료(기획서 §11.2)
	&"maw_scale": {"name": "늪턱 비늘판", "value": 45, "color": Color(0.36, 0.42, 0.26),
		"desc": "늪턱 구렁의 등에서 떨어진 두꺼운 비늘판. 무기 공방에서 상위 강화에 쓴다."},
	&"maw_core": {"name": "늪턱 구렁의 핵", "value": 260, "color": Color(0.95, 0.35, 0.3), "trophy": true, "core": true,
		"desc": "늪턱 구렁의 목 아래에서 꺼낸 붉은 핵. 아직도 느리게 뛴다. 보스를 쓰러뜨린 증표로, 값을 매기기 어려운 표본이다."},
	# --- 2지역 세디아의 재료 ---
	&"cactus_spine": {"name": "선인장 가시", "value": 10, "color": Color(0.85, 0.82, 0.6),
		"desc": "바늘처럼 곧은 가시 다발. 화살촉이나 바늘로 쓴다."},
	&"cactus_flesh": {"name": "선인장 속살", "value": 14, "color": Color(0.55, 0.8, 0.45),
		"desc": "물기가 많은 초록 속살. 사막에서는 귀한 물이다."},
	&"giant_heartbloom": {"name": "거인의 심장꽃", "value": 80, "color": Color(1.0, 0.35, 0.4),
		"desc": "선인장 거인의 가슴에 피어 있던 붉은 꽃. 시들지 않는다. 공명 연구소가 탐낸다."},
	&"scorpion_carapace": {"name": "전갈 등딱지", "value": 18, "color": Color(0.4, 0.3, 0.22),
		"desc": "가볍고 단단한 등딱지 조각. 방패를 덧대는 데 쓴다."},
	&"venom_gland": {"name": "전갈 독주머니", "value": 26, "color": Color(0.55, 0.95, 0.3),
		"desc": "꼬리 끝의 독주머니. 해독제를 만드는 데 쓴다."},
	&"sphinx_whisker": {"name": "아기 스핑크스 수염", "value": 30, "color": Color(0.95, 0.85, 0.55),
		"desc": "습힝킁승의 금빛 수염. 만지면 간질간질하다."},
	&"worm_tooth": {"name": "모래굴 벌레 이빨", "value": 22, "color": Color(0.92, 0.88, 0.8),
		"desc": "둥근 입에 빙 둘러 나 있던 이빨. 톱니처럼 깔쭉하다."},
	&"vulture_feather": {"name": "독수리 깃털", "value": 12, "color": Color(0.35, 0.28, 0.22),
		"desc": "길고 단단한 깃털. 깃펜이나 화살 깃으로 쓴다."},
	&"old_bandage": {"name": "낡은 붕대", "value": 9, "color": Color(0.85, 0.8, 0.66),
		"desc": "미라가 감고 있던 붕대. 바싹 말라 불이 잘 붙는다."},
	&"cursed_amulet": {"name": "저주받은 부적", "value": 45, "color": Color(0.35, 0.75, 0.85),
		"desc": "미라의 목에 걸려 있던 푸른 부적. 밤이면 희미하게 빛난다."},
	# --- 2지역 세디아 새 종의 재료(대피라미드·야외) ---
	&"mimic_tongue": {"name": "미믹의 혀", "value": 40, "color": Color(0.85, 0.3, 0.36),
		"desc": "보물상자 미믹의 긴 혀. 아직도 꿈틀거린다. 공명 연구소가 표본으로 산다."},
	&"old_gold_coin": {"name": "옛 금화", "value": 30, "color": Color(1.0, 0.8, 0.3),
		"desc": "피라미드 보물상자에서 쏟아진 옛 왕국의 금화. 잡화점이 기꺼이 사 간다."},
	&"turban_cloth": {"name": "터번 천", "value": 12, "color": Color(0.9, 0.84, 0.7),
		"desc": "사막 고블린의 터번을 풀어낸 길고 질긴 천."},
	&"scarab_shell": {"name": "풍뎅이 등딱지", "value": 22, "color": Color(0.62, 0.5, 0.2),
		"desc": "금빛 광택이 도는 단단한 등딱지 조각. 장신구나 방패 장식에 쓴다."},
	&"guardian_core": {"name": "수호자의 청금석", "value": 70, "color": Color(0.25, 0.4, 0.9),
		"desc": "석상 수호자의 가슴에서 빛나던 푸른 돌. 손에 쥐면 미세하게 떨린다."},
	&"guardian_rubble": {"name": "석상 파편", "value": 14, "color": Color(0.74, 0.62, 0.45),
		"desc": "깎아 다듬은 사암 조각. 설비 수리에 쓴다."},
	&"priest_mask": {"name": "사제의 금 가면", "value": 140, "color": Color(0.95, 0.74, 0.3), "trophy": true,
		"desc": "미라 사제가 쓰던 금 가면. 희귀 언데드를 쓰러뜨린 증표로, 잡화점이 값을 높이 쳐 준다."},
	&"lizard_frill": {"name": "도마뱀 목도리", "value": 16, "color": Color(0.9, 0.5, 0.22),
		"desc": "모래 도마뱀의 주황빛 주름 막. 부채를 만든다."},
	&"fox_ear_tuft": {"name": "사막 여우 귀털", "value": 18, "color": Color(0.95, 0.88, 0.72),
		"desc": "커다란 귀 끝의 부드러운 털 뭉치."},
	# --- 1지역 새 종의 재료 ---
	&"owl_feather": {"name": "올빼미 깃털", "value": 14, "color": Color(0.55, 0.48, 0.38),
		"desc": "가장자리가 빗살처럼 부드러운 깃털. 소리 없이 나는 비밀이 여기에 있다."},
	&"crayfish_claw": {"name": "가재 집게", "value": 16, "color": Color(0.6, 0.18, 0.12),
		"desc": "강 가재의 붉은 큰 집게. 껍데기를 깨면 살이 많다."},
	&"vine_bulb": {"name": "아귀꽃 알뿌리", "value": 20, "color": Color(0.5, 0.25, 0.4),
		"desc": "덩굴 아귀꽃의 자줏빛 알뿌리. 약재상이 해독제 재료로 산다."},
	# 2지역 보스 재료
	&"sphinx_mane": {"name": "스핑크스의 금빛 갈기", "value": 60, "color": Color(1.0, 0.8, 0.35),
		"desc": "스핑크스의 갈기 한 줌. 햇빛처럼 따뜻하다. 무기 공방에서 상위 강화에 쓴다."},
	&"sphinx_core": {"name": "스핑크스의 핵", "value": 380, "color": Color(1.0, 0.7, 0.25), "trophy": true, "core": true,
		"desc": "스핑크스의 이마 보석 뒤에서 꺼낸 금빛 핵. 들여다보면 문제가 하나 떠오른다. 보스를 쓰러뜨린 증표다."},
}

## 몬스터별 재료 드롭: [아이템, 확률, 최소, 최대]
const BASE_DROPS := {
	&"killer_rabbit": [[&"rabbit_fur", 0.7, 1, 2], [&"rabbit_fang", 0.25, 1, 1]],
	&"rock_charger": [[&"stone_scale", 1.0, 2, 3], [&"charger_horn", 0.3, 1, 1]],
	&"spore_spitter": [[&"fire_spore", 0.8, 1, 2], [&"spore_sac", 0.3, 1, 1]],
	&"horn_rabbit": [[&"rabbit_fur", 0.7, 1, 2], [&"rabbit_horn", 0.5, 1, 1]],
	&"serial_rabbit": [[&"serial_fang", 1.0, 1, 1], [&"rabbit_fang", 1.0, 2, 3], [&"rabbit_fur", 1.0, 2, 3]],
	&"ash_wolf": [[&"wolf_pelt", 0.6, 1, 1], [&"wolf_fang", 0.3, 1, 1]],
	&"wolf_alpha": [[&"alpha_mane", 1.0, 1, 1], [&"wolf_pelt", 1.0, 1, 2], [&"wolf_fang", 0.7, 1, 2]],
	&"silvermane": [[&"silver_mane", 1.0, 1, 1], [&"wolf_fang", 1.0, 1, 2]],
	&"goblin_scout": [[&"goblin_trinket", 0.5, 1, 1]],
	&"goblin_brute": [[&"goblin_trinket", 0.5, 1, 2]],
	&"goblin_gunner": [[&"scrap_parts", 0.6, 1, 2], [&"goblin_trinket", 0.3, 1, 1]],
	&"goblin_thrower": [[&"goblin_trinket", 0.5, 1, 1], [&"rabbit_fang", 0.2, 1, 1]],
	&"goblin_shaman": [[&"hex_bead", 0.8, 1, 2], [&"goblin_trinket", 0.4, 1, 1]],
	&"goblin_chief": [[&"chief_seal", 1.0, 1, 1], [&"goblin_trinket", 1.0, 2, 3], [&"scrap_parts", 0.6, 1, 2]],
	&"oneeye_sniper": [[&"oneeye_lens", 1.0, 1, 1], [&"scrap_parts", 1.0, 2, 3]],
	&"mossback_calf": [[&"moss_hide", 0.7, 1, 1], [&"stone_scale", 0.3, 1, 1]],
	&"goldhorn_charger": [[&"gold_horn", 1.0, 1, 1], [&"stone_scale", 1.0, 3, 5], [&"charger_horn", 0.6, 1, 1]],
	&"thorn_boar": [[&"boar_tusk", 0.5, 1, 2], [&"thorn_bristle", 0.6, 1, 2]],
	&"bog_toad": [[&"toad_gland", 0.6, 1, 1]],
	&"bark_mantis": [[&"mantis_blade", 0.5, 1, 1]],
	&"cave_spider": [[&"spider_silk", 0.7, 1, 2], [&"venom_sac", 0.3, 1, 1]],
	&"cave_bat": [[&"bat_wing", 0.5, 1, 1]],
	&"bloat_pod": [[&"fire_spore", 0.5, 1, 2]],
	&"spore_mother": [[&"mother_core", 1.0, 1, 1], [&"spore_sac", 1.0, 2, 3], [&"fire_spore", 1.0, 3, 5]],
	&"mire_maw": [[&"maw_scale", 1.0, 3, 4]],
	&"needle_cactus": [[&"cactus_spine", 0.8, 1, 3], [&"cactus_flesh", 0.35, 1, 1]],
	&"barrel_cactus": [[&"cactus_flesh", 0.7, 1, 2], [&"cactus_spine", 0.5, 1, 2]],
	&"cactus_giant": [[&"giant_heartbloom", 1.0, 1, 1], [&"cactus_spine", 1.0, 3, 5], [&"cactus_flesh", 1.0, 2, 3]],
	&"venom_scorpion": [[&"scorpion_carapace", 0.6, 1, 1], [&"venom_gland", 0.4, 1, 1]],
	&"baby_sphinx": [[&"sphinx_whisker", 0.8, 1, 2]],
	&"sand_worm": [[&"worm_tooth", 0.7, 1, 2]],
	&"dune_vulture": [[&"vulture_feather", 0.8, 1, 3]],
	&"bandage_mummy": [[&"old_bandage", 0.9, 1, 3], [&"cursed_amulet", 0.15, 1, 1]],
	&"sphinx": [[&"sphinx_mane", 1.0, 2, 3]],
	&"chest_mimic": [[&"old_gold_coin", 1.0, 2, 4], [&"mimic_tongue", 0.6, 1, 1]],
	&"desert_goblin": [[&"turban_cloth", 0.6, 1, 1], [&"goblin_trinket", 0.35, 1, 1]],
	&"sand_scarab": [[&"scarab_shell", 0.7, 1, 2]],
	&"stone_guardian": [[&"guardian_rubble", 1.0, 2, 3], [&"guardian_core", 0.5, 1, 1]],
	&"mummy_priest": [[&"priest_mask", 1.0, 1, 1], [&"old_bandage", 1.0, 2, 3], [&"cursed_amulet", 0.6, 1, 1]],
	&"sand_lizard": [[&"lizard_frill", 0.6, 1, 1]],
	&"dune_fox": [[&"fox_ear_tuft", 0.6, 1, 1]],
	&"gloom_owl": [[&"owl_feather", 0.8, 1, 2]],
	&"river_crayfish": [[&"crayfish_claw", 0.7, 1, 2]],
	&"snap_vine": [[&"vine_bulb", 0.6, 1, 1]],
}
## 몬스터별 은화 범위
const BASE_SILVER := {
	&"killer_rabbit": [2, 5],
	&"rock_charger": [15, 25],
	&"spore_spitter": [4, 8],
	&"horn_rabbit": [3, 6],
	&"serial_rabbit": [40, 60],
	&"ash_wolf": [4, 8],
	&"wolf_alpha": [30, 45],
	&"silvermane": [50, 70],
	&"goblin_scout": [5, 10],
	&"goblin_brute": [6, 12],
	&"goblin_gunner": [7, 13],
	&"goblin_thrower": [6, 12],
	&"goblin_shaman": [10, 18],
	&"goblin_chief": [45, 70],
	&"oneeye_sniper": [55, 80],
	&"mossback_calf": [2, 5],
	&"goldhorn_charger": [70, 100],
	&"thorn_boar": [4, 8],
	&"bog_toad": [3, 7],
	&"bark_mantis": [6, 12],
	&"cave_spider": [5, 9],
	&"cave_bat": [1, 3],
	&"bloat_pod": [0, 2],
	&"spore_mother": [40, 60],
	&"mire_maw": [180, 240],
	&"needle_cactus": [6, 11],
	&"barrel_cactus": [6, 10],
	&"cactus_giant": [60, 90],
	&"venom_scorpion": [8, 14],
	&"baby_sphinx": [14, 22],
	&"sand_worm": [9, 15],
	&"dune_vulture": [5, 9],
	&"bandage_mummy": [10, 16],
	&"sphinx": [260, 340],
	&"chest_mimic": [70, 120],
	&"desert_goblin": [9, 15],
	&"sand_scarab": [8, 13],
	&"stone_guardian": [40, 60],
	&"mummy_priest": [60, 90],
	&"sand_lizard": [6, 10],
	&"dune_fox": [6, 10],
	&"gloom_owl": [4, 7],
	&"river_crayfish": [3, 6],
	&"snap_vine": [4, 7],
}

## 지역별 파일의 재료·드롭·은화를 합친 표(3지역 정글은 JungleItems). 다른 곳은 늘 이 세 표를 본다.
static var ITEMS: Dictionary = BASE_ITEMS.merged(JungleItems.ITEMS)
static var DROPS: Dictionary = BASE_DROPS.merged(JungleItems.DROPS)
static var SILVER: Dictionary = BASE_SILVER.merged(JungleItems.SILVER)


static func has_item(id: StringName) -> bool:
	return ITEMS.has(id)


static func name_of(id: StringName) -> String:
	return ITEMS[id].name if ITEMS.has(id) else String(id)


static func value_of(id: StringName) -> int:
	return int(ITEMS[id].value) if ITEMS.has(id) else 0


static func color_of(id: StringName) -> Color:
	return ITEMS[id].color if ITEMS.has(id) else Color(1, 1, 1)


## 희귀 전리품(희귀 몬스터를 쓰러뜨린 증표)
static func is_trophy(id: StringName) -> bool:
	return ITEMS.has(id) and bool(ITEMS[id].get("trophy", false))


## 보스 핵
static func is_core(id: StringName) -> bool:
	return ITEMS.has(id) and bool(ITEMS[id].get("core", false))


## "모두 판다"에서 빼는 물건(의뢰 물품, 희귀 전리품, 핵)
static func is_keepsake(id: StringName) -> bool:
	return is_quest_item(id) or is_trophy(id) or is_core(id)


static func is_quest_item(id: StringName) -> bool:
	return ITEMS.has(id) and bool(ITEMS[id].get("quest", false))


## 처치 드롭을 굴린다: [[아이템, 개수], ...]
static func roll_drops(enemy_id: StringName, luck_mult: float, rng: RandomNumberGenerator) -> Array:
	var out := []
	for entry in DROPS.get(enemy_id, []):
		if rng.randf() < minf(float(entry[1]) * luck_mult, 1.0):
			out.append([entry[0], rng.randi_range(int(entry[2]), int(entry[3]))])
	return out


static func roll_silver(enemy_id: StringName, rng: RandomNumberGenerator) -> int:
	var r: Array = SILVER.get(enemy_id, [0, 0])
	return rng.randi_range(int(r[0]), int(r[1]))
