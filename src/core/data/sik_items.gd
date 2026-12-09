class_name SikItems
extends RefCounted
## 6지역 식시티의 재료·증표와 몬스터별 재료 드롭·은화 범위. 형식은 ItemDB와 같고, ItemDB가 합쳐서 쓴다
## (ItemDB.ITEMS·DROPS·SILVER). value는 시장가치다(판매가는 그 절반). 재료 등급은 값으로 정해진다(ItemRarity.material_tier).
## 원시 부족의 돌·뼈·가죽과 옛날 짐승의 털·상아·뿔이다. 5지역보다 조금씩 비싸다(레벨 100~136).
## 보스 「고추장고추장 초~고추장」: 처음 쓰러뜨리면 초~고추장의 핵(보스 핵: 대장간에 넣으면 신화~슈퍼가 아주 드물게)과 초고추장 한 병.

const ITEMS := {
	# 돌창 전사
	&"flint_spearhead": {"name": "부싯돌 창촉", "value": 250, "color": Color(0.38, 0.38, 0.4),
		"desc": "돌창 전사의 창끝이던 날카로운 부싯돌. 가장자리를 손톱으로 쓸면 사각사각 소리가 난다."},
	&"ochre_paint": {"name": "붉은 흙 물감", "value": 520, "color": Color(0.7, 0.22, 0.1),
		"desc": "부족 전사들이 이마에 바르던 붉은 흙 덩이. 침을 묻혀 문지르면 진한 빛깔이 묻어난다."},
	# 돌팔매꾼
	&"sling_stone": {"name": "매끈한 팔매 돌", "value": 200, "color": Color(0.55, 0.53, 0.5),
		"desc": "냇가에서 골라 온 동글납작한 돌. 손에 쥐면 딱 들어맞는다."},
	&"sling_cord": {"name": "가죽 팔매 끈", "value": 480, "color": Color(0.42, 0.28, 0.16),
		"desc": "돌팔매꾼이 쓰던 질긴 가죽 끈. 가운데에 돌을 얹는 넓은 주머니가 있다."},
	# 북 치는 주술사
	&"drum_hide": {"name": "북 가죽", "value": 280, "color": Color(0.86, 0.74, 0.55),
		"desc": "주술사의 북에 팽팽하게 매어 두었던 가죽. 붉은 흙으로 동그라미가 그려져 있다."},
	&"bone_mask": {"name": "짐승 뼈 가면", "value": 650, "color": Color(0.88, 0.84, 0.72),
		"desc": "주술사가 쓰던 길쭉한 뼈 가면. 눈구멍 너머가 왠지 깜깜하다."},
	# 검치호랑이
	&"saber_pelt": {"name": "검치호랑이 가죽", "value": 300, "color": Color(0.66, 0.48, 0.28),
		"desc": "희미한 줄무늬가 있는 황갈색 가죽. 두툼하고 따뜻하다."},
	&"saber_fang": {"name": "검치 송곳니", "value": 640, "color": Color(0.95, 0.92, 0.82),
		"desc": "단검만큼 긴 송곳니. 끝이 아직 날카롭다."},
	# 동굴곰
	&"bear_pelt": {"name": "동굴곰 털가죽", "value": 310, "color": Color(0.27, 0.18, 0.11),
		"desc": "짙은 갈색의 긴 털가죽. 동굴 냄새가 밴 채로 묵직하다."},
	&"bear_claw": {"name": "동굴곰 발톱", "value": 600, "color": Color(0.85, 0.8, 0.7),
		"desc": "굵고 휘어진 앞발 발톱. 돌바닥도 긁어 판다."},
	# 털코뿔소
	&"rhino_wool": {"name": "코뿔소 털", "value": 330, "color": Color(0.36, 0.22, 0.13),
		"desc": "털코뿔소의 거친 적갈색 털 한 뭉치. 비에 젖어도 금방 마른다."},
	&"rhino_horn": {"name": "코뿔소 뿔", "value": 700, "color": Color(0.55, 0.5, 0.4),
		"desc": "콧등에서 앞으로 휘어 자란 긴 뿔. 단단해서 대장간에서 귀하게 쓴다."},
	# 털북숭이 매머드
	&"mammoth_wool": {"name": "매머드 털뭉치", "value": 360, "color": Color(0.42, 0.22, 0.12),
		"desc": "매머드의 긴 적갈색 털을 한 움큼 뜯어 뭉친 것. 실을 자으면 아주 따뜻한 옷이 된다."},
	&"mammoth_tusk": {"name": "매머드 상아", "value": 1600, "color": Color(0.92, 0.87, 0.72),
		"desc": "둥글게 휜 상아 한 토막. 무늬가 고와서 대장간이 귀하게 쓴다."},
	# 희귀 「큰뿔사슴」
	&"elk_antler": {"name": "큰뿔 조각", "value": 950, "color": Color(0.72, 0.64, 0.5),
		"desc": "큰뿔사슴의 뿔 가지 하나. 이것만으로도 팔뚝만 하다."},
	&"elk_crown": {"name": "큰뿔사슴의 손바닥 뿔", "value": 4800, "color": Color(0.9, 0.82, 0.6), "trophy": true,
		"desc": "손바닥처럼 넓게 펼친 큰 뿔. 희귀 몬스터를 쓰러뜨린 증표로, 잡화점이 값을 높이 쳐 준다."},
	# 부하 보스 「추장추장 고~추장」
	&"chief_gochujang": {"name": "추장의 고추장", "value": 900, "color": Color(0.62, 0.05, 0.03),
		"desc": "고~추장의 항아리에서 흘러나온 새빨간 고추장 한 덩이. 냄새만 맡아도 얼굴이 화끈거린다."},
	&"chief_chili": {"name": "고추 왕관 장식", "value": 1300, "color": Color(0.85, 0.08, 0.04),
		"desc": "고~추장의 머리에 꽂혀 있던 말린 붉은 고추. 추장의 표시다."},
	# 보스 「고추장고추장 초~고추장」
	&"vinegar_gochujang": {"name": "초고추장 한 병", "value": 2000, "color": Color(0.95, 0.3, 0.12),
		"desc": "초~고추장이 들고 다니던 새콤매콤한 초고추장. 무기 공방에서 상위 강화에 쓴다(먹지는 말 것)."},
	# 공룡(고인돌 제단 밑 「식#@싯2347..?티」)
	&"dino_scale": {"name": "공룡 비늘 가죽", "value": 380, "color": Color(0.38, 0.4, 0.28),
		"desc": "올록볼록한 비늘이 촘촘한 두꺼운 공룡 가죽 한 장. 칼끝이 잘 들어가지 않는다."},
	&"frill_shard": {"name": "프릴 뼈 조각", "value": 760, "color": Color(0.72, 0.5, 0.3),
		"desc": "세뿔 방패룡의 프릴 가장자리에서 떨어진 뼈 조각. 방패를 만들어도 될 만큼 단단하다."},
	&"club_knob": {"name": "꼬리 곤봉 혹", "value": 820, "color": Color(0.6, 0.52, 0.4),
		"desc": "곤봉꼬리 갑옷룡의 꼬리 끝에서 떨어진 묵직한 뼈 혹. 망치 머리로 쓰기 좋다."},
	&"long_neck_bone": {"name": "긴목 목뼈", "value": 1700, "color": Color(0.9, 0.86, 0.74),
		"desc": "긴목 땅울림룡의 목뼈 한 마디. 어른 몸통만 하다. 대장간이 귀하게 쓴다."},
	&"cho_core": {"name": "초~고추장의 핵", "value": 8200, "color": Color(1.0, 0.4, 0.2), "trophy": true, "core": true,
		"desc": "「고추장고추장 초~고추장」의 가슴에서 화끈하게 뛰던 붉은 핵. 손에 쥐면 땀이 난다. 보스를 쓰러뜨린 증표다."},
}

## 몬스터별 재료 드롭: [아이템, 확률, 최소, 최대]
const DROPS := {
	&"spear_warrior": [[&"flint_spearhead", 0.75, 1, 2], [&"ochre_paint", 0.3, 1, 1]],
	&"sling_hunter": [[&"sling_stone", 0.8, 1, 3], [&"sling_cord", 0.3, 1, 1]],
	&"drum_shaman": [[&"drum_hide", 0.75, 1, 2], [&"bone_mask", 0.3, 1, 1]],
	&"sabertooth": [[&"saber_pelt", 0.75, 1, 2], [&"saber_fang", 0.35, 1, 1]],
	&"cave_bear": [[&"bear_pelt", 0.8, 1, 2], [&"bear_claw", 0.35, 1, 2]],
	&"woolly_rhino": [[&"rhino_wool", 0.8, 1, 2], [&"rhino_horn", 0.35, 1, 1]],
	&"woolly_mammoth": [[&"mammoth_wool", 1.0, 2, 3], [&"mammoth_tusk", 0.5, 1, 1]],
	&"giant_elk": [[&"elk_crown", 1.0, 1, 1], [&"elk_antler", 1.0, 2, 3]],
	&"gochu_chief": [[&"chief_gochujang", 1.0, 1, 2], [&"chief_chili", 0.5, 1, 1]],
	&"cho_gochujang": [[&"vinegar_gochujang", 1.0, 2, 3]],
	&"tri_horn": [[&"dino_scale", 0.8, 1, 2], [&"frill_shard", 0.35, 1, 1]],
	&"club_tail": [[&"dino_scale", 0.8, 1, 2], [&"club_knob", 0.35, 1, 1]],
	&"long_neck": [[&"dino_scale", 1.0, 2, 3], [&"long_neck_bone", 0.5, 1, 1]],
	# 초~고추장이 되살아날 때 나오는 스포츠카: 재료는 없고 은화만
	&"sports_car": [],
}

## 몬스터별 은화 범위
const SILVER := {
	&"spear_warrior": [100, 150],
	&"sling_hunter": [90, 140],
	&"drum_shaman": [110, 160],
	&"sabertooth": [100, 150],
	&"cave_bear": [120, 170],
	&"woolly_rhino": [120, 175],
	&"woolly_mammoth": [300, 420],
	&"giant_elk": [2400, 3400],
	&"gochu_chief": [1500, 2000],
	&"cho_gochujang": [3600, 4400],
	&"tri_horn": [130, 185],
	&"club_tail": [135, 190],
	&"long_neck": [320, 450],
	&"sports_car": [250, 350],
}
