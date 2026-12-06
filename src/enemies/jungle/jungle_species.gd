class_name JungleSpecies
extends RefCounted
## 3지역 써디 정글의 몬스터 등록: 데이터(GameDB.ENEMIES에 합쳐진다)와 몸 설계(EnemyBody가 찾는다).
## 정글투숭이 + 7종(희귀 1: 이끼섬 거북) + 보스 「동물의 왕-국」과 보스가 부르는 것(정글 고블린, 카탈로그에 세지 않는 분신).
## 데이터 수치는 tools/gen_enemy_data_jungle.py의 표에서 만든다. 몸 설계 형식은 EnemyBody.PLANS와 같다.

const W := Hurtbox.Zone.WEAK_POINT
const N := Hurtbox.Zone.NORMAL
const A := Hurtbox.Zone.ARMOR
const B := CreatureAnimator.Body

## 이 지역 야외에 사는 일반·희귀 종: 정글투숭이 + 7종(사장님 결정). 보스가 1단계 「왕국의 부름」으로 종류마다 한 마리씩 부른다
## (정글투숭이는 한 쌍).
const SUBJECTS: Array[StringName] = [&"jungle_monkey", &"dart_frog", &"vine_snake", &"shadow_jaguar", &"great_beak",
	&"gulp_trap", &"rhino_beetle", &"moss_tortoise"]
const BOSS := &"beast_kingdom"
## 보스가 부를 때만 나타나는 것: 정글 고블린(3단계, 카탈로그 일반 종)과 왕의 분신(3단계, 카탈로그에 세지 않는다)
const GOBLIN := &"jungle_goblin"
const CLONE := &"beast_kingdom_clone"

## 내보내기 빌드에서도 빠지지 않도록 preload로 적는다.
const ENEMIES := [
	preload("res://data/enemies/jungle_monkey.tres"),
	preload("res://data/enemies/dart_frog.tres"),
	preload("res://data/enemies/vine_snake.tres"),
	preload("res://data/enemies/shadow_jaguar.tres"),
	preload("res://data/enemies/great_beak.tres"),
	preload("res://data/enemies/gulp_trap.tres"),
	preload("res://data/enemies/rhino_beetle.tres"),
	preload("res://data/enemies/moss_tortoise.tres"),
	preload("res://data/enemies/beast_kingdom.tres"),
	preload("res://data/enemies/jungle_goblin.tres"),
	preload("res://data/enemies/beast_kingdom_clone.tres"),
]

const PLANS := {
	&"jungle_monkey": {
		"script": "res://src/enemies/jungle/jungle_monkey.gd", "data": "res://data/enemies/jungle_monkey.tres",
		"body": B.BIPED, "leg": 0.48, "run": 4.2, "collision": [0.3, 1.2, 0.6], "eye": 1.05,
		"hurtboxes": [
			["HeadHurtbox", W, 2.0, "머리", ["sphere", 0.16], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.24, 0.8], Vector3(0, 0.68, 0), {}],
		],
	},
	&"dart_frog": {
		"script": "res://src/enemies/jungle/dart_frog.gd", "data": "res://data/enemies/dart_frog.tres",
		"body": B.HOPPER, "leg": 0.3, "run": 6.0, "collision": [0.38, 0.76, 0.38], "eye": 0.5,
		"hurtboxes": [
			["ThroatHurtbox", W, 2.4, "울음주머니", ["sphere", 0.2], &"throat", {"disabled": true}],
			["HeadHurtbox", N, 1.3, "머리", ["sphere", 0.22], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.7, 0.42, 0.8)], Vector3(0, 0.32, 0.06), {}],
		],
	},
	&"vine_snake": {
		"script": "res://src/enemies/jungle/vine_snake.gd", "data": "res://data/enemies/vine_snake.tres",
		"body": B.SERPENT, "leg": 0.3, "run": 6.0, "collision": [0.3, 0.6, 0.3], "eye": 0.55,
		"hurtboxes": [
			["HeadHurtbox", W, 2.0, "머리", ["sphere", 0.17], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.5, 0.4, 2.4)], Vector3(0, 0.22, 0.7), {}],
		],
	},
	&"shadow_jaguar": {
		"script": "res://src/enemies/jungle/shadow_jaguar.gd", "data": "res://data/enemies/shadow_jaguar.tres",
		"body": B.QUADRUPED, "leg": 0.85, "run": 8.0, "collision": [0.4, 1.1, 0.62], "eye": 0.92,
		"hurtboxes": [
			["HeadHurtbox", W, 1.9, "머리", ["sphere", 0.18], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.44, 0.5, 1.25)], Vector3(0, 0.72, 0.05), {}],
		],
	},
	&"great_beak": {
		"script": "res://src/enemies/jungle/great_beak.gd", "data": "res://data/enemies/great_beak.tres",
		"body": B.FLYER, "leg": 0.3, "run": 8.0, "collision": [0.26, 0.52, 0.0], "eye": 0.15,
		"hurtboxes": [
			["BeakHurtbox", A, 1.0, "큰 부리", ["box", Vector3(0.14, 0.18, 0.46)], &"beak",
				{"armor": 80.0, "pass": 0.0, "broken_zone": N, "broken_mult": 1.0}],
			["HeadHurtbox", W, 2.2, "머리", ["sphere", 0.12], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["sphere", 0.22], Vector3(0, 0.0, 0.0), {}],
			["WingHurtbox", N, 0.7, "날개", ["box", Vector3(1.9, 0.08, 0.4)], Vector3(0, 0.06, 0.05), {}],
		],
	},
	&"gulp_trap": {
		"script": "res://src/enemies/jungle/gulp_trap.gd", "data": "res://data/enemies/gulp_trap.tres",
		"body": B.STATIC, "leg": 0.4, "run": 1.0, "collision": [0.55, 1.0, 0.5], "eye": 0.7,
		"hurtboxes": [
			["MawHurtbox", W, 2.6, "붉은 덫 속살", ["sphere", 0.34], &"maw", {"disabled": true}],
			["TrapHurtbox", N, 0.9, "덫 잎", ["box", Vector3(1.5, 0.45, 1.3)], Vector3(0, 0.5, 0), {}],
			["StalkHurtbox", N, 1.0, "줄기", ["capsule", 0.22, 0.7], Vector3(0, 0.3, 0), {}],
		],
	},
	&"rhino_beetle": {
		"script": "res://src/enemies/jungle/rhino_beetle.gd", "data": "res://data/enemies/rhino_beetle.tres",
		"body": B.CRAWLER, "leg": 0.6, "run": 6.0, "collision": [0.55, 1.1, 0.55], "eye": 0.7,
		"hurtboxes": [
			["BellyHurtbox", W, 2.4, "배", ["box", Vector3(0.8, 0.22, 1.1)], Vector3(0, 0.3, 0.2), {"disabled": true}],
			["WingHurtbox", W, 2.0, "날개 밑", ["box", Vector3(1.3, 0.2, 1.0)], Vector3(0, 1.05, 0.35), {"disabled": true}],
			["HeadHurtbox", A, 1.0, "뿔 머리", ["box", Vector3(0.6, 0.55, 0.75)], &"head",
				{"armor": 150.0, "pass": 0.1, "broken_zone": N, "broken_mult": 1.2}],
			["ShellHurtbox", A, 1.0, "딱지날개", ["box", Vector3(1.05, 0.5, 1.5)], Vector3(0, 0.82, 0.25),
				{"armor": 220.0, "pass": 0.2, "broken_zone": N, "broken_mult": 1.1}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.9, 0.5, 1.4)], Vector3(0, 0.5, 0.2), {}],
		],
	},
	&"moss_tortoise": {
		"script": "res://src/enemies/jungle/moss_tortoise.gd", "data": "res://data/enemies/moss_tortoise.tres",
		"body": B.QUADRUPED, "leg": 0.8, "run": 2.5, "collision": [1.25, 2.6, 1.3], "eye": 1.3,
		"hurtboxes": [
			["HeadHurtbox", W, 2.2, "머리", ["sphere", 0.36], &"head", {}],
			["ShellHurtbox", A, 1.0, "이끼 등딱지", ["box", Vector3(2.7, 1.5, 3.1)], Vector3(0, 1.75, 0.2),
				{"armor": 900.0, "pass": 0.08, "broken_zone": N, "broken_mult": 1.2}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(2.2, 0.9, 2.6)], Vector3(0, 0.8, 0.2), {}],
		],
	},
	# --- 3지역 보스 ---
	&"beast_kingdom": {
		"script": "res://src/enemies/jungle/beast_kingdom.gd", "data": "res://data/enemies/beast_kingdom.tres",
		"body": B.QUADRUPED, "leg": 2.0, "run": 6.5, "collision": [1.2, 2.8, 1.7], "eye": 2.9,
		"hurtboxes": [
			["HeartHurtbox", W, 2.8, "왕국의 심장", ["sphere", 0.5], &"heart", {"disabled": true}],
			["HeadHurtbox", N, 1.2, "사자 머리", ["sphere", 0.7], &"head", {}],
			["TailHeadHurtbox", N, 1.3, "뱀 꼬리 머리", ["sphere", 0.38], &"tail_head", {}],
			["ShellHurtbox", A, 1.0, "거북 등딱지", ["box", Vector3(2.0, 0.7, 2.4)], &"shell",
				{"armor": 520.0, "pass": 0.2, "broken_zone": N, "broken_mult": 1.15}],
			["WingLHurtbox", A, 1.0, "왼날개", ["box", Vector3(0.5, 0.6, 1.6)], &"wing_l",
				{"armor": 260.0, "pass": 0.25, "broken_zone": N, "broken_mult": 1.1}],
			["WingRHurtbox", A, 1.0, "오른날개", ["box", Vector3(0.5, 0.6, 1.6)], &"wing_r",
				{"armor": 260.0, "pass": 0.25, "broken_zone": N, "broken_mult": 1.1}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(1.6, 1.6, 3.6)], Vector3(0, 1.8, 0.2), {}],
		],
	},
	# --- 보스가 부르는 것 ---
	&"jungle_goblin": {
		"script": "res://src/enemies/jungle/jungle_goblin.gd", "data": "res://data/enemies/jungle_goblin.tres",
		"body": B.BIPED, "leg": 0.5, "run": 4.8, "collision": [0.28, 1.12, 0.57], "eye": 1.04,
		"hurtboxes": [
			["GourdHurtbox", W, 2.4, "독 박", ["sphere", 0.11], &"gourd", {}],
			["MaskHurtbox", A, 1.0, "나무 가면", ["box", Vector3(0.26, 0.36, 0.1)], &"mask",
				{"armor": 60.0, "pass": 0.1, "broken_zone": W, "broken_mult": 2.0}],
			["HeadHurtbox", N, 1.2, "뒤통수", ["sphere", 0.12], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.2, 0.85], Vector3(0, 0.66, 0), {}],
		],
	},
	&"beast_kingdom_clone": {
		"script": "res://src/enemies/jungle/beast_kingdom_clone.gd", "data": "res://data/enemies/beast_kingdom_clone.tres",
		"body": B.QUADRUPED, "leg": 1.17, "run": 6.0, "collision": [0.7, 1.64, 1.0], "eye": 1.7,
		"hurtboxes": [
			["HeartHurtbox", W, 2.4, "분신의 심장", ["sphere", 0.3], &"heart", {}],
			["HeadHurtbox", N, 1.2, "사자 머리", ["sphere", 0.42], &"head", {}],
			["TailHeadHurtbox", N, 1.3, "뱀 꼬리 머리", ["sphere", 0.22], &"tail_head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.95, 0.95, 2.1)], Vector3(0, 1.05, 0.12), {}],
		],
	},
}


static func has_plan(species: StringName) -> bool:
	return PLANS.has(species)


static func plan(species: StringName) -> Dictionary:
	return PLANS.get(species, {})
