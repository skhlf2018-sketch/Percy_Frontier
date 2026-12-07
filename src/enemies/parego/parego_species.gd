class_name ParegoSpecies
extends RefCounted
## 5지역 파레고의 몬스터 등록: 데이터(GameDB.ENEMIES에 합쳐진다)와 몸 설계(EnemyBody가 찾는다).
## 적은 모두 여러 블록을 조립해 만든 몬스터다(사장님 결정).
## 일반 5종(조립 병정·꼬마 블록이·블록 투척꾼·블록 멍멍이·태엽 블록새) + 강화 흔들 블록탑 + 정예 합체 블록 거인
## + 희귀 「무지개 블록 용」 + 보스 「거대 렉오」(사장님이 지은 이름, 블록성 안뜰에 있다).
## 데이터 수치는 tools/gen_enemy_data_parego.py의 표에서 만든다. 몸 설계 형식은 EnemyBody.PLANS와 같다.

const W := Hurtbox.Zone.WEAK_POINT
const N := Hurtbox.Zone.NORMAL
const A := Hurtbox.Zone.ARMOR
const B := CreatureAnimator.Body

## 들판에 사는 일반·강화·희귀 종(「합체 블록 거인」은 들판에 두지 않는다: 꼬마 블록이가 합체해야만 나온다)
const OUTDOOR: Array[StringName] = [&"brick_soldier", &"brick_bit", &"brick_thrower", &"brick_hound", &"brick_bird",
	&"brick_tower", &"rainbow_dragon"]
## 합체로만 나오는 종
const MERGED := &"brick_titan"
## 이 지역의 일반·강화·정예·희귀 종(카탈로그, 보스는 BOSS)
const ALL: Array[StringName] = [&"brick_soldier", &"brick_bit", &"brick_titan", &"brick_thrower", &"brick_hound", &"brick_bird",
	&"brick_tower", &"rainbow_dragon"]
## 보스(블록성 안뜰, GiantRekoArena가 세운다)
const BOSS := &"giant_reko"

## 내보내기 빌드에서도 빠지지 않도록 preload로 적는다.
const ENEMIES := [
	preload("res://data/enemies/brick_soldier.tres"),
	preload("res://data/enemies/brick_bit.tres"),
	preload("res://data/enemies/brick_titan.tres"),
	preload("res://data/enemies/brick_thrower.tres"),
	preload("res://data/enemies/brick_hound.tres"),
	preload("res://data/enemies/brick_bird.tres"),
	preload("res://data/enemies/brick_tower.tres"),
	preload("res://data/enemies/rainbow_dragon.tres"),
	preload("res://data/enemies/giant_reko.tres"),
]

const PLANS := {
	&"brick_soldier": {
		"script": "res://src/enemies/parego/brick_soldier.gd", "data": "res://data/enemies/brick_soldier.tres",
		"body": B.BIPED, "leg": 0.6, "run": 4.8, "collision": [0.34, 1.9, 0.95], "eye": 1.78,
		"hurtboxes": [
			["HelmHurtbox", W, 2.2, "투구 꼭대기 돌기", ["sphere", 0.13], &"helm", {}],
			["CoreHurtbox", W, 2.6, "조립 핵", ["box", Vector3(0.7, 0.5, 0.7)], Vector3(0, 0.3, 0), {"disabled": true}],
			["HeadHurtbox", N, 1.3, "머리", ["box", Vector3(0.34, 0.34, 0.34)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.32, 1.0], Vector3(0, 1.25, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.26, 0.95], Vector3(0, 0.48, 0), {}],
		],
	},
	&"brick_bit": {
		"script": "res://src/enemies/parego/brick_bit.gd", "data": "res://data/enemies/brick_bit.tres",
		"body": B.HOPPER, "leg": 0.22, "run": 6.0, "collision": [0.36, 0.85, 0.43], "eye": 0.62,
		"hurtboxes": [
			["StudHurtbox", W, 2.2, "머리 위 반짝 돌기", ["sphere", 0.14], &"top", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.62, 0.62, 0.62)], Vector3(0, 0.46, 0), {}],
		],
	},
	&"brick_titan": {
		"script": "res://src/enemies/parego/brick_titan.gd", "data": "res://data/enemies/brick_titan.tres",
		"body": B.BIPED, "leg": 1.05, "run": 3.8, "collision": [0.8, 3.3, 1.65], "eye": 3.2,
		"hurtboxes": [
			["SeamHurtbox", W, 2.4, "등의 합체 이음새", ["box", Vector3(1.1, 0.75, 0.25)], &"seam", {}],
			["HeadHurtbox", N, 1.2, "머리", ["box", Vector3(0.58, 0.5, 0.58)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(1.6, 1.15, 0.7)], Vector3(0, 2.6, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.5, 1.8], Vector3(0, 0.9, 0), {}],
		],
	},
	&"brick_thrower": {
		"script": "res://src/enemies/parego/brick_thrower.gd", "data": "res://data/enemies/brick_thrower.tres",
		"body": B.BIPED, "leg": 0.45, "run": 4.6, "collision": [0.4, 1.4, 0.7], "eye": 1.3,
		"hurtboxes": [
			["BagHurtbox", W, 2.2, "등의 블록 가방", ["box", Vector3(0.42, 0.44, 0.3)], &"bag", {}],
			["HeadHurtbox", N, 1.3, "머리", ["box", Vector3(0.3, 0.26, 0.3)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.34, 0.9], Vector3(0, 0.85, 0), {}],
		],
	},
	&"brick_hound": {
		"script": "res://src/enemies/parego/brick_hound.gd", "data": "res://data/enemies/brick_hound.tres",
		"body": B.QUADRUPED, "leg": 0.62, "run": 6.8, "collision": [0.34, 0.95, 0.52], "eye": 0.9,
		"hurtboxes": [
			["TailHurtbox", W, 2.2, "꼬리 끝 돌기", ["sphere", 0.13], &"tail_tip", {}],
			["HeadHurtbox", N, 1.3, "머리", ["box", Vector3(0.34, 0.3, 0.42)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.44, 0.38, 0.95)], Vector3(0, 0.63, 0.02), {}],
		],
	},
	&"brick_bird": {
		"script": "res://src/enemies/parego/brick_bird.gd", "data": "res://data/enemies/brick_bird.tres",
		"body": B.FLYER, "leg": 0.3, "run": 8.0, "collision": [0.3, 0.62, 0.0], "eye": 0.12,
		"hurtboxes": [
			["KeyHurtbox", W, 2.6, "태엽 열쇠", ["box", Vector3(0.3, 0.26, 0.14)], &"key", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["sphere", 0.32], Vector3(0, 0.0, 0.0), {}],
			["WingHurtbox", N, 0.7, "날개", ["box", Vector3(2.1, 0.1, 0.42)], Vector3(0, 0.05, 0.03), {}],
		],
	},
	&"brick_tower": {
		"script": "res://src/enemies/parego/brick_tower.gd", "data": "res://data/enemies/brick_tower.tres",
		"body": B.STATIC, "leg": 0.4, "run": 1.0, "collision": [0.9, 3.0, 1.5], "eye": 3.0,
		"hurtboxes": [
			["BaseHurtbox", W, 2.6, "주춧돌 블록", ["box", Vector3(3.2, 0.6, 3.2)], Vector3(0, 0.3, 0), {"disabled": true}],
			["BodyHurtbox", N, 1.0, "블록 탑", ["box", Vector3(1.7, 3.0, 1.7)], &"mid", {}],
			["TopHurtbox", N, 1.0, "탑 꼭대기", ["box", Vector3(1.7, 2.4, 1.7)], &"top", {}],
		],
	},
	&"rainbow_dragon": {
		"script": "res://src/enemies/parego/rainbow_dragon.gd", "data": "res://data/enemies/rainbow_dragon.tres",
		"body": B.QUADRUPED, "leg": 1.4, "run": 6.0, "collision": [0.95, 2.5, 1.35], "eye": 2.7,
		"hurtboxes": [
			["GemHurtbox", W, 2.6, "가슴의 무지개 블록", ["box", Vector3(0.55, 0.55, 0.35)], &"chest_gem", {"disabled": true}],
			["HeadHurtbox", N, 1.2, "머리", ["box", Vector3(0.7, 0.6, 0.9)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(1.2, 1.0, 2.4)], Vector3(0, 1.72, 0.1), {}],
			["TailHurtbox", N, 0.8, "꼬리", ["box", Vector3(0.5, 0.45, 1.4)], &"tail", {}],
		],
	},
	# 보스: 약점은 머리 꼭대기 금빛 돌기(늘)와 가슴의 핵 블록(가슴 블록이 떨어진 2단계부터). 갑옷 블록은 GiantReko가 따로 붙인다.
	&"giant_reko": {
		"script": "res://src/enemies/parego/giant_reko.gd", "data": "res://data/enemies/giant_reko.tres",
		"body": B.BIPED, "leg": 1.7, "run": 3.6, "collision": [1.6, 8.2, 4.1], "eye": 7.5,
		"hurtboxes": [
			["CrownHurtbox", W, 2.2, "머리 꼭대기 금빛 돌기", ["sphere", 0.5], &"crown", {}],
			["CoreHurtbox", W, 2.8, "가슴의 핵 블록", ["box", Vector3(1.5, 1.5, 0.5)], &"core", {"disabled": true}],
			["HeadHurtbox", N, 1.2, "머리", ["box", Vector3(2.1, 1.3, 1.7)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(3.4, 3.4, 2.0)], &"torso", {}],
			["ArmLHurtbox", N, 0.9, "왼팔", ["capsule", 0.8, 4.4], &"arm_l", {}],
			["ArmRHurtbox", N, 0.9, "오른팔", ["capsule", 0.8, 4.4], &"arm_r", {}],
			["LegsHurtbox", N, 0.8, "다리", ["box", Vector3(3.4, 2.9, 1.5)], Vector3(0, 1.5, 0), {}],
		],
	},
}


static func has_plan(species: StringName) -> bool:
	return PLANS.has(species)


static func plan(species: StringName) -> Dictionary:
	return PLANS.get(species, {})
