class_name ParegoItems
extends RefCounted
## 5지역 파레고의 재료·증표와 몬스터별 재료 드롭·은화 범위. 형식은 ItemDB와 같고, ItemDB가 합쳐서 쓴다
## (ItemDB.ITEMS·DROPS·SILVER). value는 시장가치다(판매가는 그 절반). 재료 등급은 값으로 정해진다(ItemRarity.material_tier:
## 일반 ~99 · 초일반 100~ · 레어 200~ · 에픽 400~ · 전설 800~ · 신화 1,600~ · 유니크 3,200~).
## 적이 모두 블록을 조립해 만든 몬스터라 재료도 블록 조각이다. 4지역보다 조금씩 비싸다(레벨 75~98).
## 보스 「거대 렉오」: 처음 쓰러뜨리면 렉오의 핵(보스 핵: 대장간에 넣으면 신화~슈퍼가 아주 드물게)과 거대 블록을 준다.

const ITEMS := {
	# 조립 병정
	&"soldier_brick": {"name": "병정 블록", "value": 190, "color": Color(0.8, 0.12, 0.1),
		"desc": "조립 병정의 몸에서 빠진 빨간 2×2 블록. 돌기를 눌러 보면 딸깍 소리가 난다."},
	&"assembly_core": {"name": "조립 핵", "value": 460, "color": Color(1.0, 0.85, 0.2),
		"desc": "조립 병정을 붙들고 있던 노랗게 빛나는 1×1 블록. 이것이 없으면 블록이 다시 모이지 못한다."},
	# 꼬마 블록이
	&"tiny_brick": {"name": "꼬마 블록", "value": 150, "color": Color(0.3, 0.7, 0.95),
		"desc": "꼬마 블록이가 남긴 작은 블록. 아직 조금 꼼지락거린다."},
	&"shiny_stud": {"name": "반짝 돌기", "value": 300, "color": Color(1.0, 0.95, 0.6),
		"desc": "꼬마 블록이 머리 위에서 반짝이던 돌기 하나. 모아 두면 예쁘다."},
	# 합체 블록 거인
	&"merge_seam": {"name": "합체 이음새", "value": 1300, "color": Color(0.95, 0.45, 0.9),
		"desc": "꼬마 블록이들을 하나로 붙여 주던 무지개빛 이음새. 대장간에서 귀하게 쓴다."},
	&"big_brick": {"name": "큰 2×4 블록", "value": 230, "color": Color(0.2, 0.45, 0.85),
		"desc": "합체 블록 거인의 팔다리였던 커다란 블록. 무겁지만 튼튼하다."},
	# 블록 투척꾼
	&"ouch_brick": {"name": "밟으면 아픈 블록", "value": 170, "color": Color(0.95, 0.55, 0.1),
		"desc": "블록 투척꾼이 던지던 작은 블록. 맨발로 밟으면 정말 아프다."},
	&"bag_strap": {"name": "블록 가방 끈", "value": 380, "color": Color(0.45, 0.3, 0.2),
		"desc": "블록 투척꾼의 가방을 매달던 납작한 판 끈."},
	# 블록 멍멍이
	&"tail_stud": {"name": "꼬리 돌기", "value": 180, "color": Color(0.95, 0.9, 0.85),
		"desc": "블록 멍멍이 꼬리 끝에서 흔들리던 하얀 돌기."},
	&"brick_fang": {"name": "블록 송곳니", "value": 360, "color": Color(0.92, 0.92, 0.88),
		"desc": "블록 멍멍이의 뾰족한 하얀 블록 이빨. 끝이 둥글어서 다치지는 않는다."},
	# 태엽 블록새
	&"wing_plate": {"name": "날개 판", "value": 170, "color": Color(0.98, 0.78, 0.1),
		"desc": "태엽 블록새의 날개였던 얇은 노란 판."},
	&"windup_key": {"name": "태엽 열쇠", "value": 420, "color": Color(0.85, 0.7, 0.35),
		"desc": "태엽 블록새 등에 꽂혀 돌던 열쇠. 돌리면 끼리릭 소리가 난다."},
	# 흔들 블록탑
	&"tower_brick": {"name": "알록 블록 더미", "value": 240, "color": Color(0.6, 0.3, 0.8),
		"desc": "흔들 블록탑에서 무너져 내린 여러 빛깔 블록 한 줌."},
	&"cornerstone": {"name": "주춧돌 블록", "value": 620, "color": Color(0.95, 0.95, 0.95),
		"desc": "흔들 블록탑을 받치던 하얀 받침판. 이것만 있으면 탑이 다시 선다고 한다."},
	# 희귀 「무지개 블록 용」
	&"rainbow_stud": {"name": "무지개 돌기", "value": 720, "color": Color(0.6, 0.85, 1.0),
		"desc": "무지개 블록 용의 등줄기에 박혀 있던 돌기. 보는 쪽에 따라 빛깔이 바뀐다."},
	&"rainbow_scale": {"name": "무지개 블록 비늘", "value": 3600, "color": Color(1.0, 0.55, 0.7), "trophy": true,
		"desc": "무지개 블록 용의 가슴에서 빛나던 일곱 빛깔 블록. 희귀 몬스터를 쓰러뜨린 증표로, 잡화점이 값을 높이 쳐 준다."},
	# 보스 「거대 렉오」
	&"giant_brick": {"name": "거대 블록", "value": 1500, "color": Color(0.85, 0.2, 0.15),
		"desc": "「거대 렉오」의 몸을 덮고 있던 커다란 블록. 들면 묵직하고, 돌기를 맞추면 어떤 블록에도 꼭 맞는다. 무기 공방에서 상위 강화에 쓴다."},
	&"reko_core": {"name": "렉오의 핵", "value": 6200, "color": Color(1.0, 0.75, 0.3), "trophy": true, "core": true,
		"desc": "「거대 렉오」의 가슴에서 빛나던 네 빛깔 핵 블록. 아직 따뜻하다. 보스를 쓰러뜨린 증표다."},
}

## 몬스터별 재료 드롭: [아이템, 확률, 최소, 최대]
const DROPS := {
	&"brick_soldier": [[&"soldier_brick", 0.75, 1, 2], [&"assembly_core", 0.3, 1, 1]],
	&"brick_bit": [[&"tiny_brick", 0.75, 1, 2], [&"shiny_stud", 0.3, 1, 1]],
	&"brick_titan": [[&"merge_seam", 1.0, 1, 1], [&"big_brick", 1.0, 2, 4]],
	&"brick_thrower": [[&"ouch_brick", 0.8, 1, 3], [&"bag_strap", 0.3, 1, 1]],
	&"brick_hound": [[&"tail_stud", 0.75, 1, 2], [&"brick_fang", 0.35, 1, 1]],
	&"brick_bird": [[&"wing_plate", 0.8, 1, 2], [&"windup_key", 0.35, 1, 1]],
	&"brick_tower": [[&"tower_brick", 0.9, 1, 3], [&"cornerstone", 0.4, 1, 1]],
	&"rainbow_dragon": [[&"rainbow_scale", 1.0, 1, 1], [&"rainbow_stud", 1.0, 2, 3]],
	&"giant_reko": [[&"giant_brick", 1.0, 2, 3]],
}

## 몬스터별 은화 범위
const SILVER := {
	&"brick_soldier": [75, 115],
	&"brick_bit": [55, 85],
	&"brick_titan": [560, 800],
	&"brick_thrower": [70, 110],
	&"brick_hound": [65, 100],
	&"brick_bird": [65, 100],
	&"brick_tower": [220, 320],
	&"rainbow_dragon": [1800, 2600],
	&"giant_reko": [2800, 3400],
}
