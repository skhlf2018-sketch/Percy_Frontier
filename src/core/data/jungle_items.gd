class_name JungleItems
extends RefCounted
## 3지역 써디 정글의 재료·증표와 몬스터별 재료 드롭·은화 범위. 형식은 ItemDB와 같고, ItemDB가 합쳐서 쓴다
## (ItemDB.ITEMS·DROPS·SILVER). value는 시장가치다(판매가는 그 절반). 은화는 새 화폐 기준(예전 감각 값의 5배)이다.

const ITEMS := {
	&"monkey_tuft": {"name": "투숭이 털뭉치", "value": 140, "color": Color(0.62, 0.4, 0.2),
		"desc": "정글투숭이 정수리의 삐죽 솟은 털. 늘 두 뭉치씩 나온다는 소문이 있다."},
	&"jungle_fruit": {"name": "밀림 열매", "value": 80, "color": Color(0.98, 0.78, 0.2),
		"desc": "투숭이가 던지던 노란 열매. 달고 향이 진하다."},
	&"frog_slime": {"name": "방울독 점액", "value": 240, "color": Color(0.2, 0.45, 0.95),
		"desc": "방울독 개구리 피부의 푸른 점액. 맨손으로 만지면 따끔하다. 약재 상인이 산다."},
	&"vine_scale": {"name": "덩굴 비늘", "value": 180, "color": Color(0.3, 0.55, 0.18),
		"desc": "덩굴흉내 뱀의 잎 모양 비늘. 장식으로 인기가 있다."},
	&"jaguar_pelt": {"name": "밤그늘 가죽", "value": 900, "color": Color(0.12, 0.11, 0.1),
		"desc": "희미한 고리 무늬가 비치는 검은 가죽. 사냥꾼들이 높이 쳐 준다."},
	&"jaguar_fang": {"name": "표범 송곳니", "value": 400, "color": Color(0.95, 0.93, 0.85),
		"desc": "밤그늘 표범의 긴 송곳니. 무기 공방에서 날붙이 강화에 쓴다."},
	&"beak_shell": {"name": "왕부리 껍질", "value": 260, "color": Color(1.0, 0.55, 0.12),
		"desc": "왕부리새 부리의 단단한 겉껍질 조각. 가볍고 질기다."},
	&"beak_feather": {"name": "왕부리 깃털", "value": 120, "color": Color(0.08, 0.08, 0.09),
		"desc": "윤기 나는 검은 깃털."},
	&"trap_nectar": {"name": "파리지옥 꿀", "value": 240, "color": Color(0.85, 0.2, 0.15),
		"desc": "덫 속살에서 흘러나온 붉은 꿀. 달콤한 냄새로 벌레를 꾄다."},
	&"trap_tooth": {"name": "덫 가시", "value": 140, "color": Color(0.85, 0.8, 0.5),
		"desc": "파리지옥 덫 가장자리의 가시. 바늘로 쓴다."},
	&"beetle_horn": {"name": "철갑충 뿔", "value": 600, "color": Color(0.1, 0.12, 0.18),
		"desc": "뿔장수 철갑충의 큰 뿔. 무기 공방에서 강화 재료로 탐낸다."},
	&"beetle_shell": {"name": "철갑 딱지", "value": 300, "color": Color(0.12, 0.16, 0.26),
		"desc": "검푸르게 반짝이는 딱지날개 조각."},
	&"tortoise_scute": {"name": "거북 등딱지 조각", "value": 700, "color": Color(0.36, 0.3, 0.2),
		"desc": "이끼섬 거북의 등딱지 판. 돌처럼 단단하다."},
	# 정글 고블린(지금은 「동물의 왕-국」이 부를 때만 나오고, 불려 온 것은 재료를 떨어뜨리지 않는다. 야외에 둘 때를 위한 표)
	&"goblin_dart": {"name": "고블린 독침", "value": 90, "color": Color(0.35, 0.7, 0.2),
		"desc": "정글 고블린이 바람총으로 불던 가시 독침. 끝에 초록 독이 말라붙어 있다."},
	&"wood_mask_shard": {"name": "나무 가면 조각", "value": 240, "color": Color(0.46, 0.3, 0.16),
		"desc": "정글 고블린의 긴 코 나무 가면 조각. 흰 흙과 붉은 흙으로 칠한 무늬가 남아 있다."},
	# 희귀 전리품·보스 증표
	&"tortoise_moss": {"name": "이끼섬의 이끼", "value": 2600, "color": Color(0.25, 0.5, 0.15), "trophy": true,
		"desc": "천년을 살았다는 거북 등에서 떼어 온 이끼 한 줌. 희귀 짐승을 쓰러뜨린 증표로, 잡화점이 값을 높이 쳐 준다."},
	&"chimera_mane": {"name": "키메라 갈기", "value": 1200, "color": Color(0.5, 0.3, 0.12),
		"desc": "「동물의 왕-국」의 짙은 갈기. 여러 짐승의 털이 뒤섞여 있다."},
	&"kingdom_core": {"name": "왕국의 핵", "value": 5200, "color": Color(0.3, 1.0, 0.8), "trophy": true, "core": true,
		"desc": "「동물의 왕-국」의 가슴에서 꺼낸 청록빛 핵. 귀를 대면 밀림의 온갖 울음소리가 들린다. 보스를 쓰러뜨린 증표다."},
}

## 몬스터별 재료 드롭: [아이템, 확률, 최소, 최대]
const DROPS := {
	&"jungle_monkey": [[&"monkey_tuft", 0.7, 1, 2], [&"jungle_fruit", 0.4, 1, 2]],
	&"dart_frog": [[&"frog_slime", 0.7, 1, 2]],
	&"vine_snake": [[&"vine_scale", 0.75, 1, 2]],
	&"shadow_jaguar": [[&"jaguar_pelt", 1.0, 1, 1], [&"jaguar_fang", 0.6, 1, 2]],
	&"great_beak": [[&"beak_feather", 0.8, 1, 3], [&"beak_shell", 0.35, 1, 1]],
	&"gulp_trap": [[&"trap_nectar", 0.6, 1, 1], [&"trap_tooth", 0.6, 1, 3]],
	&"rhino_beetle": [[&"beetle_shell", 0.8, 1, 2], [&"beetle_horn", 0.35, 1, 1]],
	&"moss_tortoise": [[&"tortoise_moss", 1.0, 1, 1], [&"tortoise_scute", 1.0, 2, 3]],
	&"beast_kingdom": [[&"chimera_mane", 1.0, 2, 3]],
	&"jungle_goblin": [[&"goblin_dart", 0.7, 1, 3], [&"wood_mask_shard", 0.35, 1, 1]],
}

## 몬스터별 은화 범위
const SILVER := {
	&"jungle_monkey": [50, 80],
	&"dart_frog": [45, 70],
	&"vine_snake": [50, 75],
	&"shadow_jaguar": [350, 500],
	&"great_beak": [40, 65],
	&"gulp_trap": [55, 85],
	&"rhino_beetle": [150, 225],
	&"moss_tortoise": [600, 800],
	&"beast_kingdom": [2000, 2600],
	&"jungle_goblin": [55, 85],
}
