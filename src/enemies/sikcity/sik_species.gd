class_name SikSpecies
extends RefCounted
## 6지역 식시티(옛날 세상)의 몬스터 등록: 데이터(GameDB.ENEMIES에 합쳐진다)와 몸 설계(EnemyBody가 찾는다).
## 사장님 결정: 원시 부족 전사들과 옛날 동물, 레벨은 전부 Lv 100~136.
## 일반 6종(돌창 전사·돌팔매꾼·북 치는 주술사·검치호랑이·동굴곰·털코뿔소) + 강화 털북숭이 매머드 + 희귀 「큰뿔사슴」(밤에만)
## + 부하 보스 「추장추장 고~추장」(Lv 140, 진짜 보스 아님) + 보스 「고추장고추장 초~고추장」(Lv 150).
## 고인돌 제단 밑 더 옛날 세상 「식#@싯2347..?티」(SikDeepWorld)의 공룡 셋(사장님 결정: 전부 Lv 130~135):
## 세뿔 방패룡(Lv 131) · 곤봉꼬리 갑옷룡(Lv 133) · 강화 긴목 땅울림룡(Lv 135). 실루엣·공격·약점이 서로 다르다.
## 데이터 수치는 tools/gen_enemy_data_sik.py의 표에서 만든다. 몸 설계 형식은 EnemyBody.PLANS와 같다.

const W := Hurtbox.Zone.WEAK_POINT
const N := Hurtbox.Zone.NORMAL
const A := Hurtbox.Zone.ARMOR
const B := CreatureAnimator.Body

## 들판에 사는 일반·강화·희귀 종
const OUTDOOR: Array[StringName] = [&"spear_warrior", &"sling_hunter", &"drum_shaman", &"sabertooth", &"cave_bear",
	&"woolly_rhino", &"woolly_mammoth", &"giant_elk"]
## 고인돌 제단 밑(SikDeepWorld)에 사는 공룡
const DINOS: Array[StringName] = [&"tri_horn", &"club_tail", &"long_neck"]
## 이 지역의 일반·강화·희귀 종(카탈로그)
const ALL: Array[StringName] = [&"spear_warrior", &"sling_hunter", &"drum_shaman", &"sabertooth", &"cave_bear",
	&"woolly_rhino", &"woolly_mammoth", &"giant_elk", &"tri_horn", &"club_tail", &"long_neck"]
## 부하 보스(진짜 보스가 아니다)와 지역 보스
const SUB_BOSS := &"gochu_chief"
const BOSS := &"cho_gochujang"
## 초~고추장이 처음 되살아날 때 같이 나오는 스포츠카(보스 소환수, 카탈로그 종이 아니다)
const SPORTS_CAR := &"sports_car"

## 내보내기 빌드에서도 빠지지 않도록 preload로 적는다.
const ENEMIES := [
	preload("res://data/enemies/spear_warrior.tres"),
	preload("res://data/enemies/sling_hunter.tres"),
	preload("res://data/enemies/drum_shaman.tres"),
	preload("res://data/enemies/sabertooth.tres"),
	preload("res://data/enemies/cave_bear.tres"),
	preload("res://data/enemies/woolly_rhino.tres"),
	preload("res://data/enemies/woolly_mammoth.tres"),
	preload("res://data/enemies/giant_elk.tres"),
	preload("res://data/enemies/gochu_chief.tres"),
	preload("res://data/enemies/cho_gochujang.tres"),
	preload("res://data/enemies/tri_horn.tres"),
	preload("res://data/enemies/club_tail.tres"),
	preload("res://data/enemies/long_neck.tres"),
	preload("res://data/enemies/sports_car.tres"),
]

const PLANS := {
	&"spear_warrior": {
		"script": "res://src/enemies/sikcity/sik_tribesman.gd", "data": "res://data/enemies/spear_warrior.tres",
		"body": B.BIPED, "leg": 0.92, "run": 5.2, "collision": [0.32, 1.85, 0.92], "eye": 1.72,
		"hurtboxes": [
			["ForeheadHurtbox", W, 2.2, "붉게 칠한 이마", ["sphere", 0.1], &"forehead", {}],
			["HeadHurtbox", N, 1.3, "머리", ["sphere", 0.14], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.26, 1.0], Vector3(0, 1.2, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.22, 0.95], Vector3(0, 0.48, 0), {}],
		],
	},
	&"sling_hunter": {
		"script": "res://src/enemies/sikcity/sik_tribesman.gd", "data": "res://data/enemies/sling_hunter.tres",
		"body": B.BIPED, "leg": 0.88, "run": 4.8, "collision": [0.3, 1.75, 0.88], "eye": 1.65,
		"hurtboxes": [
			["PouchHurtbox", W, 2.2, "허리의 돌주머니", ["sphere", 0.12], &"pouch", {}],
			["HeadHurtbox", N, 1.3, "머리", ["sphere", 0.13], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.24, 1.0], Vector3(0, 1.15, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.2, 0.9], Vector3(0, 0.46, 0), {}],
		],
	},
	&"drum_shaman": {
		"script": "res://src/enemies/sikcity/drum_shaman.gd", "data": "res://data/enemies/drum_shaman.tres",
		"body": B.BIPED, "leg": 0.9, "run": 4.4, "collision": [0.32, 1.8, 0.9], "eye": 1.68,
		"hurtboxes": [
			["DrumHurtbox", W, 2.2, "가슴의 가죽 북", ["box", Vector3(0.44, 0.44, 0.22)], &"drum", {}],
			["HeadHurtbox", N, 1.3, "뼈 가면", ["sphere", 0.14], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.24, 1.0], Vector3(0, 1.15, 0.05), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.2, 0.9], Vector3(0, 0.46, 0), {}],
		],
	},
	&"sabertooth": {
		"script": "res://src/enemies/sikcity/sik_beast.gd", "data": "res://data/enemies/sabertooth.tres",
		"body": B.QUADRUPED, "leg": 0.9, "run": 7.6, "collision": [0.45, 1.4, 0.7], "eye": 1.3,
		"hurtboxes": [
			["FangHurtbox", W, 2.4, "긴 송곳니", ["box", Vector3(0.2, 0.32, 0.14)], &"fangs", {}],
			["HeadHurtbox", N, 1.3, "머리", ["box", Vector3(0.4, 0.36, 0.5)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.6, 0.6, 1.6)], Vector3(0, 1.0, 0.05), {}],
		],
	},
	&"cave_bear": {
		"script": "res://src/enemies/sikcity/sik_beast.gd", "data": "res://data/enemies/cave_bear.tres",
		"body": B.QUADRUPED, "leg": 0.95, "run": 5.4, "collision": [0.7, 1.75, 1.0], "eye": 1.3,
		"hurtboxes": [
			["HumpHurtbox", W, 2.2, "어깨 혹", ["sphere", 0.3], &"hump", {}],
			["HeadHurtbox", N, 1.2, "머리", ["box", Vector3(0.55, 0.5, 0.7)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(1.1, 1.0, 2.0)], Vector3(0, 1.0, 0.05), {}],
		],
	},
	&"woolly_rhino": {
		"script": "res://src/enemies/sikcity/sik_beast.gd", "data": "res://data/enemies/woolly_rhino.tres",
		"body": B.QUADRUPED, "leg": 1.0, "run": 5.2, "collision": [0.85, 2.0, 1.0], "eye": 1.4,
		"hurtboxes": [
			["ManeHurtbox", W, 2.2, "목덜미 갈기 밑", ["sphere", 0.3], &"mane", {}],
			["HeadHurtbox", N, 1.1, "머리", ["box", Vector3(0.6, 0.6, 0.9)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(1.2, 1.3, 2.3)], Vector3(0, 1.15, 0.05), {}],
		],
	},
	&"woolly_mammoth": {
		"script": "res://src/enemies/sikcity/sik_beast.gd", "data": "res://data/enemies/woolly_mammoth.tres",
		"body": B.QUADRUPED, "leg": 1.9, "run": 4.6, "collision": [1.35, 3.7, 1.9], "eye": 3.0,
		"hurtboxes": [
			["TailHurtbox", W, 2.4, "짧은 꼬리 밑", ["sphere", 0.38], &"tail_root", {}],
			["HeadHurtbox", N, 1.1, "머리", ["box", Vector3(1.3, 1.5, 1.4)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(2.0, 2.1, 3.6)], Vector3(0, 2.25, 0.1), {}],
			["LegsHurtbox", N, 0.8, "다리", ["box", Vector3(1.8, 1.4, 2.8)], Vector3(0, 0.7, 0.0), {}],
		],
	},
	&"giant_elk": {
		"script": "res://src/enemies/sikcity/sik_beast.gd", "data": "res://data/enemies/giant_elk.tres",
		"body": B.QUADRUPED, "leg": 1.25, "run": 6.6, "collision": [0.6, 2.4, 1.2], "eye": 2.4,
		"hurtboxes": [
			["BrowHurtbox", W, 2.6, "뿔 사이 하얀 이마", ["sphere", 0.16], &"brow", {}],
			["HeadHurtbox", N, 1.2, "머리", ["box", Vector3(0.36, 0.4, 0.7)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.9, 1.0, 2.1)], Vector3(0, 1.55, 0.05), {}],
			["LegsHurtbox", N, 0.8, "다리", ["box", Vector3(0.8, 1.0, 1.6)], Vector3(0, 0.55, 0.0), {}],
		],
	},
	# 공룡 셋: 앞에서 보이는 단단한 곳(프릴·등 골판)은 피해가 크게 준다(ARMOR).
	&"tri_horn": {
		"script": "res://src/enemies/sikcity/sik_beast.gd", "data": "res://data/enemies/tri_horn.tres",
		"body": B.QUADRUPED, "leg": 1.2, "run": 5.6, "collision": [0.95, 2.2, 1.2], "eye": 1.7,
		"hurtboxes": [
			["TailRootHurtbox", W, 2.4, "꼬리 뿌리", ["sphere", 0.4], &"tail_root", {}],
			["FrillHurtbox", A, 0.35, "뼈 프릴(단단하다)", ["box", Vector3(2.2, 1.7, 0.3)], &"frill", {}],
			["HeadHurtbox", N, 1.1, "머리", ["box", Vector3(0.8, 0.8, 1.2)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(1.6, 1.6, 2.8)], Vector3(0, 1.3, 0.1), {}],
			["LegsHurtbox", N, 0.8, "다리", ["box", Vector3(1.5, 0.9, 2.2)], Vector3(0, 0.45, 0.0), {}],
		],
	},
	&"club_tail": {
		"script": "res://src/enemies/sikcity/sik_beast.gd", "data": "res://data/enemies/club_tail.tres",
		"body": B.QUADRUPED, "leg": 0.85, "run": 3.9, "collision": [1.05, 1.7, 0.85], "eye": 1.0,
		"hurtboxes": [
			["ThroatHurtbox", W, 2.4, "목 밑 부드러운 살", ["sphere", 0.28], &"throat", {}],
			["PlatesHurtbox", A, 0.3, "등 골판(단단하다)", ["box", Vector3(2.0, 0.5, 2.4)], &"plates", {}],
			["ClubHurtbox", A, 0.4, "꼬리 곤봉", ["sphere", 0.5], &"club", {}],
			["HeadHurtbox", N, 1.1, "머리", ["box", Vector3(0.7, 0.55, 0.8)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(1.9, 1.0, 2.6)], Vector3(0, 0.95, 0.1), {}],
		],
	},
	&"long_neck": {
		"script": "res://src/enemies/sikcity/sik_beast.gd", "data": "res://data/enemies/long_neck.tres",
		"body": B.QUADRUPED, "leg": 2.1, "run": 3.6, "collision": [1.7, 4.2, 2.1], "eye": 6.2,
		"hurtboxes": [
			["SmallHeadHurtbox", W, 2.6, "높이 달린 작은 머리", ["sphere", 0.42], &"small_head", {}],
			["NeckHurtbox", N, 0.9, "긴 목", ["capsule", 0.5, 3.2], &"neck_mid", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(2.7, 2.6, 4.2)], Vector3(0, 2.6, 0.2), {}],
			["LegsHurtbox", N, 0.8, "다리", ["box", Vector3(2.4, 1.8, 3.4)], Vector3(0, 0.9, 0.0), {}],
		],
	},
	# 두 추장: 약점은 머리 위 고추 장식(늘). 빨개지는 얼굴 덮개는 GochujangBoss가 붙인다.
	&"gochu_chief": {
		"script": "res://src/enemies/sikcity/gochujang_boss.gd", "data": "res://data/enemies/gochu_chief.tres",
		"body": B.BIPED, "leg": 1.38, "run": 4.4, "collision": [0.6, 2.75, 1.38], "eye": 2.55,
		"hurtboxes": [
			["CrownHurtbox", W, 2.2, "머리 위 고추 장식", ["sphere", 0.26], &"crown", {}],
			["HeadHurtbox", N, 1.2, "머리", ["sphere", 0.22], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.5, 1.5], Vector3(0, 1.75, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["box", Vector3(0.8, 1.4, 0.5)], Vector3(0, 0.7, 0), {}],
		],
	},
	&"cho_gochujang": {
		"script": "res://src/enemies/sikcity/gochujang_boss.gd", "data": "res://data/enemies/cho_gochujang.tres",
		"body": B.BIPED, "leg": 1.6, "run": 4.6, "collision": [0.7, 3.2, 1.6], "eye": 2.95,
		"hurtboxes": [
			["CrownHurtbox", W, 2.2, "머리 위 고추 장식", ["sphere", 0.3], &"crown", {}],
			["HeadHurtbox", N, 1.2, "머리", ["sphere", 0.26], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.58, 1.75], Vector3(0, 2.05, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["box", Vector3(0.95, 1.6, 0.6)], Vector3(0, 0.8, 0), {}],
		],
	},
	# 스포츠카: 네 바퀴 위의 낮고 납작한 몸(굴러간다). 약점은 뒤의 뜨거운 배기구.
	&"sports_car": {
		"script": "res://src/enemies/sikcity/sports_car.gd", "data": "res://data/enemies/sports_car.tres",
		"body": B.STATIC, "leg": 0.4, "run": 9.0, "collision": [0.95, 1.9, 0.95], "eye": 1.0,
		"hurtboxes": [
			["ExhaustHurtbox", W, 2.2, "뜨거운 배기구", ["box", Vector3(0.9, 0.3, 0.3)], &"exhaust", {}],
			["CabinHurtbox", N, 1.1, "유리 지붕", ["box", Vector3(1.3, 0.45, 1.6)], &"cabin", {}],
			["BodyHurtbox", N, 1.0, "차체", ["box", Vector3(1.95, 0.7, 4.3)], &"chassis", {}],
		],
	},
}


static func has_plan(species: StringName) -> bool:
	return PLANS.has(species)


static func plan(species: StringName) -> Dictionary:
	return PLANS.get(species, {})
