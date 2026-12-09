class_name ItemDB
extends RefCounted
## 재료·의뢰 물품(기획서 §11.2: 일반 화폐 1종과 지역 재료). 재료는 무게 제한 없는 별도 보관함에 들어간다(§11.5).
## 몬스터별 드롭 표와 은화 범위도 여기서 정한다. 수치는 시험 후 조정한다.
## value는 시장가치(은화, Money). 잡화점은 시장가치의 절반(Money.SELL_RATIO)에 사 간다.
## 표와 1시간 경제: docs/design/아이템_등급_화폐_시장가치.md (0.6.0까지의 값보다 시장가치 10배·은화 5배)

const BASE_ITEMS := {
	&"rabbit_fur": {"name": "살인토끼 털", "value": 60, "color": Color(0.92, 0.9, 0.84),
		"desc": "부드럽지만 질긴 털. 잡화점에서 사 간다."},
	&"rabbit_fang": {"name": "날카로운 앞니", "value": 140, "color": Color(0.95, 0.95, 0.9),
		"desc": "살인토끼의 앞니. 무기 공방에서 날붙이 강화에 쓴다."},
	&"stone_scale": {"name": "돌비늘 조각", "value": 200, "color": Color(0.55, 0.52, 0.48),
		"desc": "바위등 돌격수의 등껍질 조각. 단단해서 장비 강화와 설비 수리에 쓰인다."},
	&"charger_horn": {"name": "돌격수 뿔", "value": 600, "color": Color(0.72, 0.62, 0.45),
		"desc": "좀처럼 온전히 얻기 힘든 뿔. 공방에서 총기 강화에 쓴다."},
	&"fire_spore": {"name": "발화 포자", "value": 100, "color": Color(1.0, 0.55, 0.2),
		"desc": "문지르면 불꽃이 튀는 포자. 조심해서 다뤄야 한다."},
	&"spore_sac": {"name": "포자 주머니", "value": 240, "color": Color(0.95, 0.4, 0.3),
		"desc": "포자 사수의 발화 주머니. 공명 연구소가 연구용으로 산다."},
	&"herb_basket": {"name": "약초 바구니", "value": 0, "color": Color(0.6, 0.8, 0.4), "quest": true,
		"desc": "여관 주인 마르타가 늪 연못가에서 잃어버린 바구니."},
	# --- 1지역 새 종의 재료 ---
	&"rabbit_horn": {"name": "뿔토끼 뿔", "value": 120, "color": Color(0.82, 0.76, 0.62),
		"desc": "짧고 단단한 뿔. 갈아서 화살촉이나 장식에 쓴다."},
	&"wolf_pelt": {"name": "잿빛 늑대 가죽", "value": 140, "color": Color(0.55, 0.53, 0.5),
		"desc": "두껍고 따뜻한 가죽. 잡화점에서 사 간다."},
	&"wolf_fang": {"name": "늑대 송곳니", "value": 180, "color": Color(0.94, 0.92, 0.85),
		"desc": "날카로운 송곳니. 무기 공방에서 날붙이 강화에 쓴다."},
	&"alpha_mane": {"name": "우두머리의 갈기", "value": 600, "color": Color(0.25, 0.23, 0.22),
		"desc": "늑대 우두머리의 검은 갈기. 사냥꾼들이 높이 쳐 준다."},
	&"goblin_trinket": {"name": "고블린 장신구", "value": 100, "color": Color(0.7, 0.55, 0.3),
		"desc": "뼈와 쇳조각을 엮은 장신구. 잡동사니지만 값은 쳐 준다."},
	&"scrap_parts": {"name": "녹슨 부품", "value": 120, "color": Color(0.55, 0.45, 0.38),
		"desc": "고블린 총에서 떼어 낸 부품. 무기 공방에서 총기 손질에 쓴다."},
	&"hex_bead": {"name": "주술 구슬", "value": 300, "color": Color(0.35, 0.9, 0.55),
		"desc": "고블린 주술사의 구슬. 희미하게 빛난다. 공명 연구소가 산다."},
	&"chief_seal": {"name": "두목의 인장", "value": 800, "color": Color(0.85, 0.7, 0.3),
		"desc": "고블린 두목이 목에 걸던 인장. 퍼시 경비대에 가져가면 좋아한다."},
	&"moss_hide": {"name": "이끼등 가죽", "value": 160, "color": Color(0.4, 0.48, 0.3),
		"desc": "이끼가 낀 두꺼운 가죽 조각."},
	&"boar_tusk": {"name": "멧돼지 엄니", "value": 160, "color": Color(0.92, 0.88, 0.76),
		"desc": "휘어진 엄니. 손잡이나 장식으로 쓴다."},
	&"thorn_bristle": {"name": "가시 갈기", "value": 100, "color": Color(0.5, 0.42, 0.3),
		"desc": "멧돼지 등의 억센 가시털. 솔을 만든다."},
	&"toad_gland": {"name": "두꺼비 독샘", "value": 180, "color": Color(0.7, 0.75, 0.3),
		"desc": "쓸개즙이 든 샘. 조심해서 다루면 약재가 된다."},
	&"mantis_blade": {"name": "사마귀 낫", "value": 300, "color": Color(0.46, 0.4, 0.3),
		"desc": "나무껍질 사마귀의 앞다리 낫. 가볍고 날카롭다."},
	&"spider_silk": {"name": "거미줄 뭉치", "value": 140, "color": Color(0.9, 0.9, 0.92),
		"desc": "끈적한 거미줄. 말리면 질긴 실이 된다."},
	&"venom_sac": {"name": "독주머니", "value": 220, "color": Color(0.5, 0.2, 0.5),
		"desc": "동굴 거미의 독주머니."},
	&"bat_wing": {"name": "박쥐 날개막", "value": 80, "color": Color(0.25, 0.2, 0.2),
		"desc": "얇고 질긴 막."},
	&"mother_core": {"name": "포자 모체의 핵", "value": 900, "color": Color(1.0, 0.45, 0.3),
		"desc": "아직 따뜻한 붉은 핵. 공명 연구소가 탐내는 표본."},
	# 희귀 전리품: 희귀 몬스터를 쓰러뜨린 증표. 값이 높고, "모두 판다"에서 빠진다.
	&"serial_fang": {"name": "연쇄살인범의 앞니", "value": 900, "color": Color(0.8, 0.15, 0.15), "trophy": true,
		"desc": "검은 토끼의 붉게 물든 앞니. 희귀 짐승을 쓰러뜨린 증표로, 잡화점이 값을 높이 쳐 준다."},
	&"silver_mane": {"name": "은갈기", "value": 1200, "color": Color(0.8, 0.88, 1.0), "trophy": true,
		"desc": "서리가 맺힌 은빛 갈기. 희귀 짐승을 쓰러뜨린 증표로, 잡화점이 값을 높이 쳐 준다."},
	&"oneeye_lens": {"name": "외눈의 조준경", "value": 1100, "color": Color(0.45, 0.75, 1.0), "trophy": true,
		"desc": "외눈 저격수가 아끼던 조준경. 깨진 렌즈 너머로 아직 먼 곳이 또렷하다. 잡화점이 값을 높이 쳐 준다."},
	&"gold_horn": {"name": "황금뿔", "value": 1500, "color": Color(1.0, 0.8, 0.3), "trophy": true,
		"desc": "황금뿔 돌격수의 뿔. 희귀 짐승을 쓰러뜨린 증표로, 잡화점이 값을 높이 쳐 준다."},
	# 보스 재료(기획서 §11.2)
	&"maw_scale": {"name": "늪턱 비늘판", "value": 450, "color": Color(0.36, 0.42, 0.26),
		"desc": "늪턱 구렁의 등에서 떨어진 두꺼운 비늘판. 무기 공방에서 상위 강화에 쓴다."},
	&"maw_core": {"name": "늪턱 구렁의 핵", "value": 2600, "color": Color(0.95, 0.35, 0.3), "trophy": true, "core": true,
		"desc": "늪턱 구렁의 목 아래에서 꺼낸 붉은 핵. 아직도 느리게 뛴다. 보스를 쓰러뜨린 증표로, 값을 매기기 어려운 표본이다."},
	# --- 2지역 세디아의 재료 ---
	&"cactus_spine": {"name": "선인장 가시", "value": 100, "color": Color(0.85, 0.82, 0.6),
		"desc": "바늘처럼 곧은 가시 다발. 화살촉이나 바늘로 쓴다."},
	&"cactus_flesh": {"name": "선인장 속살", "value": 140, "color": Color(0.55, 0.8, 0.45),
		"desc": "물기가 많은 초록 속살. 사막에서는 귀한 물이다."},
	&"giant_heartbloom": {"name": "거인의 심장꽃", "value": 800, "color": Color(1.0, 0.35, 0.4),
		"desc": "선인장 거인의 가슴에 피어 있던 붉은 꽃. 시들지 않는다. 공명 연구소가 탐낸다."},
	&"scorpion_carapace": {"name": "전갈 등딱지", "value": 180, "color": Color(0.4, 0.3, 0.22),
		"desc": "가볍고 단단한 등딱지 조각. 방패를 덧대는 데 쓴다."},
	&"venom_gland": {"name": "전갈 독주머니", "value": 260, "color": Color(0.55, 0.95, 0.3),
		"desc": "꼬리 끝의 독주머니. 해독제를 만드는 데 쓴다."},
	&"sphinx_whisker": {"name": "아기 스핑크스 수염", "value": 300, "color": Color(0.95, 0.85, 0.55),
		"desc": "습힝킁승의 금빛 수염. 만지면 간질간질하다."},
	&"worm_tooth": {"name": "모래굴 벌레 이빨", "value": 220, "color": Color(0.92, 0.88, 0.8),
		"desc": "둥근 입에 빙 둘러 나 있던 이빨. 톱니처럼 깔쭉하다."},
	&"vulture_feather": {"name": "독수리 깃털", "value": 120, "color": Color(0.35, 0.28, 0.22),
		"desc": "길고 단단한 깃털. 깃펜이나 화살 깃으로 쓴다."},
	&"old_bandage": {"name": "낡은 붕대", "value": 90, "color": Color(0.85, 0.8, 0.66),
		"desc": "미라가 감고 있던 붕대. 바싹 말라 불이 잘 붙는다."},
	&"cursed_amulet": {"name": "저주받은 부적", "value": 450, "color": Color(0.35, 0.75, 0.85),
		"desc": "미라의 목에 걸려 있던 푸른 부적. 밤이면 희미하게 빛난다."},
	# --- 2지역 세디아 새 종의 재료(대피라미드·야외) ---
	&"mimic_tongue": {"name": "미믹의 혀", "value": 400, "color": Color(0.85, 0.3, 0.36),
		"desc": "보물상자 미믹의 긴 혀. 아직도 꿈틀거린다. 공명 연구소가 표본으로 산다."},
	&"old_gold_coin": {"name": "옛 금화", "value": 300, "color": Color(1.0, 0.8, 0.3),
		"desc": "피라미드 보물상자에서 쏟아진 옛 왕국의 금화. 잡화점이 기꺼이 사 간다."},
	&"turban_cloth": {"name": "터번 천", "value": 120, "color": Color(0.9, 0.84, 0.7),
		"desc": "사막 고블린의 터번을 풀어낸 길고 질긴 천."},
	&"scarab_shell": {"name": "풍뎅이 등딱지", "value": 220, "color": Color(0.62, 0.5, 0.2),
		"desc": "금빛 광택이 도는 단단한 등딱지 조각. 장신구나 방패 장식에 쓴다."},
	&"guardian_core": {"name": "수호자의 청금석", "value": 700, "color": Color(0.25, 0.4, 0.9),
		"desc": "석상 수호자의 가슴에서 빛나던 푸른 돌. 손에 쥐면 미세하게 떨린다."},
	&"guardian_rubble": {"name": "석상 파편", "value": 140, "color": Color(0.74, 0.62, 0.45),
		"desc": "깎아 다듬은 사암 조각. 설비 수리에 쓴다."},
	&"priest_mask": {"name": "사제의 금 가면", "value": 1400, "color": Color(0.95, 0.74, 0.3), "trophy": true,
		"desc": "미라 사제가 쓰던 금 가면. 희귀 언데드를 쓰러뜨린 증표로, 잡화점이 값을 높이 쳐 준다."},
	&"lizard_frill": {"name": "도마뱀 목도리", "value": 160, "color": Color(0.9, 0.5, 0.22),
		"desc": "모래 도마뱀의 주황빛 주름 막. 부채를 만든다."},
	&"fox_ear_tuft": {"name": "사막 여우 귀털", "value": 180, "color": Color(0.95, 0.88, 0.72),
		"desc": "커다란 귀 끝의 부드러운 털 뭉치."},
	# --- 1지역 새 종의 재료 ---
	&"owl_feather": {"name": "올빼미 깃털", "value": 140, "color": Color(0.55, 0.48, 0.38),
		"desc": "가장자리가 빗살처럼 부드러운 깃털. 소리 없이 나는 비밀이 여기에 있다."},
	&"crayfish_claw": {"name": "가재 집게", "value": 160, "color": Color(0.6, 0.18, 0.12),
		"desc": "강 가재의 붉은 큰 집게. 껍데기를 깨면 살이 많다."},
	&"vine_bulb": {"name": "아귀꽃 알뿌리", "value": 200, "color": Color(0.5, 0.25, 0.4),
		"desc": "덩굴 아귀꽃의 자줏빛 알뿌리. 약재상이 해독제 재료로 산다."},
	# 2지역 보스 재료
	&"sphinx_mane": {"name": "스핑크스의 금빛 갈기", "value": 600, "color": Color(1.0, 0.8, 0.35),
		"desc": "스핑크스의 갈기 한 줌. 햇빛처럼 따뜻하다. 무기 공방에서 상위 강화에 쓴다."},
	&"sphinx_core": {"name": "스핑크스의 핵", "value": 3800, "color": Color(1.0, 0.7, 0.25), "trophy": true, "core": true,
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
## 몬스터별 은화 범위(처치 한 번에 떨어뜨리는 은화)
const BASE_SILVER := {
	&"killer_rabbit": [10, 25],
	&"rock_charger": [75, 125],
	&"spore_spitter": [20, 40],
	&"horn_rabbit": [15, 30],
	&"serial_rabbit": [200, 300],
	&"ash_wolf": [20, 40],
	&"wolf_alpha": [150, 225],
	&"silvermane": [250, 350],
	&"goblin_scout": [25, 50],
	&"goblin_brute": [30, 60],
	&"goblin_gunner": [35, 65],
	&"goblin_thrower": [30, 60],
	&"goblin_shaman": [50, 90],
	&"goblin_chief": [225, 350],
	&"oneeye_sniper": [275, 400],
	&"mossback_calf": [10, 25],
	&"goldhorn_charger": [350, 500],
	&"thorn_boar": [20, 40],
	&"bog_toad": [15, 35],
	&"bark_mantis": [30, 60],
	&"cave_spider": [25, 45],
	&"cave_bat": [5, 15],
	&"bloat_pod": [0, 10],
	&"spore_mother": [200, 300],
	&"mire_maw": [900, 1200],
	&"needle_cactus": [30, 55],
	&"barrel_cactus": [30, 50],
	&"cactus_giant": [300, 450],
	&"venom_scorpion": [40, 70],
	&"baby_sphinx": [70, 110],
	&"sand_worm": [45, 75],
	&"dune_vulture": [25, 45],
	&"bandage_mummy": [50, 80],
	&"sphinx": [1300, 1700],
	&"chest_mimic": [350, 600],
	&"desert_goblin": [45, 75],
	&"sand_scarab": [40, 65],
	&"stone_guardian": [200, 300],
	&"mummy_priest": [300, 450],
	&"sand_lizard": [30, 50],
	&"dune_fox": [30, 50],
	&"gloom_owl": [20, 35],
	&"river_crayfish": [15, 30],
	&"snap_vine": [20, 35],
}

## 지역별 파일의 재료·드롭·은화를 합친 표(3지역 정글은 JungleItems, 4지역 포르스 시티는 CityItems, 5지역 파레고는 ParegoItems).
## 다른 곳은 늘 이 세 표를 본다.
static var ITEMS: Dictionary = BASE_ITEMS.merged(JungleItems.ITEMS).merged(CityItems.ITEMS).merged(ParegoItems.ITEMS)
static var DROPS: Dictionary = BASE_DROPS.merged(JungleItems.DROPS).merged(CityItems.DROPS).merged(ParegoItems.DROPS)
static var SILVER: Dictionary = BASE_SILVER.merged(JungleItems.SILVER).merged(CityItems.SILVER).merged(ParegoItems.SILVER)


static func has_item(id: StringName) -> bool:
	return ITEMS.has(id)


static func name_of(id: StringName) -> String:
	return ITEMS[id].name if ITEMS.has(id) else String(id)


## 시장가치(은화). 의뢰 물품은 0(값을 매기지 않는다).
static func value_of(id: StringName) -> int:
	return int(ITEMS[id].value) if ITEMS.has(id) else 0


## 잡화점이 하나에 쳐 주는 값(시장가치의 절반)
static func sell_price_of(id: StringName) -> int:
	return Money.sell_price(value_of(id))


## 설명에 붙이는 값 한 줄: "시장가치 은화 60 (6000원) · 팔면 은화 30"
static func value_line(id: StringName) -> String:
	if is_quest_item(id) or value_of(id) <= 0:
		return "의뢰 물품 · 값을 매기지 않는다"
	return "시장가치 %s · 팔면 %s" % [Money.full_text(value_of(id)), Money.text(sell_price_of(id))]


static func color_of(id: StringName) -> Color:
	return ITEMS[id].color if ITEMS.has(id) else Color(1, 1, 1)


## 재료 등급(무기와 같은 14등급, ItemRarity.Tier). 시장가치로 정한다(ItemRarity.material_tier):
## 일반 ~99 · 초일반 100~ · 레어 200~ · 에픽 400~ · 전설 800~ · 신화 1,600~ · 유니크 3,200~ (은화).
## 표에 "grade"를 적으면 그 등급을 쓴다(지금은 없다). 의뢰 물품은 일반.
static func tier_of(id: StringName) -> int:
	if not ITEMS.has(id):
		return ItemRarity.Tier.STANDARD
	var row: Dictionary = ITEMS[id]
	if row.has("grade"):
		return ItemRarity.clamp_tier(int(row.grade))
	return ItemRarity.material_tier(value_of(id))


## 전리품(재료) 등급 이름(사장님 결정: 전리품은 무기와 달리 7단계). 유니크 값어치부터는 모두 「레인보우」다.
## 대장간 계산은 예전처럼 tier_of(값으로 정한 속 등급)를 그대로 쓴다. 이 7단계는 보이는 이름·색이다.
const LOOT_GRADE_NAMES: Array[String] = ["일반", "초일반", "레어", "에픽", "레전더리", "신화", "레인보우"]
const LOOT_GRADE_TOP := 6


## 전리품 등급(0 일반 ~ 6 레인보우)
static func loot_grade_of(id: StringName) -> int:
	return mini(tier_of(id), LOOT_GRADE_TOP)


## 전리품 등급의 색·효과를 빌려 올 무기 등급(레인보우는 무지개 효과가 있는 meme의 것을 쓴다)
static func display_tier_of(id: StringName) -> int:
	var grade := loot_grade_of(id)
	return ItemRarity.Tier.MEME if grade >= LOOT_GRADE_TOP else grade


static func tier_name_of(id: StringName) -> String:
	return LOOT_GRADE_NAMES[loot_grade_of(id)]


## 등급 색(목록 글자). 재료 자체의 색은 color_of.
static func tier_color_of(id: StringName) -> Color:
	return ItemRarity.tier_color(display_tier_of(id))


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
