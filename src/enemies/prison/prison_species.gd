class_name PrisonSpecies
extends RefCounted
## 7지역 「세비」(사장님이 지은 이름)의 교도관 등록: 데이터(GameDB.ENEMIES에 합쳐진다)와 몸 설계(EnemyBody가 찾는다).
## 사장님 결정: 교도관은 전부 Lv 145~180, 보스 「교도관 대표」와 싸워 이겨야 밖으로 나간다.
## 일반 5종(순찰 교도관 Lv 145 · 감시견 152 · 전기봉 교도관 158 · 방패 교도관 165 · 감시탑 사수 170)
## + 정예 「열쇠 든 간수장」(Lv 180, 쓰러뜨리면 지름길 열쇠) + 보스 「교도관 대표」(Lv 190, 본부장 기본값).
## 실루엣(모자·헬멧·방패·네발·탑 위)·패턴(곤봉·감전·방패 돌진·냄새·저격)·약점이 서로 다르다.
## 데이터 수치는 tools/gen_enemy_data_prison.py의 표에서 만든다. 몸 설계 형식은 EnemyBody.PLANS와 같다.

const W := Hurtbox.Zone.WEAK_POINT
const N := Hurtbox.Zone.NORMAL
const A := Hurtbox.Zone.ARMOR
const B := CreatureAnimator.Body

## 이 지역의 일반·정예 종(카탈로그)
const ALL: Array[StringName] = [&"patrol_guard", &"guard_dog", &"shock_guard", &"shield_guard", &"tower_gunner", &"head_jailer"]
const BOSS := &"warden_chief"
## 손전등으로 보는 종(감시견은 냄새, 감시탑 사수는 탐조등)
const FLASHLIGHT: Array[StringName] = [&"patrol_guard", &"shock_guard", &"shield_guard", &"head_jailer"]

const ENEMIES := [
	preload("res://data/enemies/patrol_guard.tres"),
	preload("res://data/enemies/guard_dog.tres"),
	preload("res://data/enemies/shock_guard.tres"),
	preload("res://data/enemies/shield_guard.tres"),
	preload("res://data/enemies/tower_gunner.tres"),
	preload("res://data/enemies/head_jailer.tres"),
	preload("res://data/enemies/warden_chief.tres"),
]

const PLANS := {
	&"patrol_guard": {
		"script": "res://src/enemies/prison/prison_guard.gd", "data": "res://data/enemies/patrol_guard.tres",
		"body": B.BIPED, "leg": 0.95, "run": 5.0, "collision": [0.32, 1.85, 0.92], "eye": 1.75,
		"hurtboxes": [
			["RadioHurtbox", W, 2.2, "가슴의 무전기", ["box", Vector3(0.12, 0.16, 0.1)], &"radio", {}],
			["HeadHurtbox", N, 1.3, "머리", ["sphere", 0.15], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.27, 1.0], Vector3(0, 1.22, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.22, 0.95], Vector3(0, 0.48, 0), {}],
		],
	},
	&"guard_dog": {
		"script": "res://src/enemies/prison/prison_guard.gd", "data": "res://data/enemies/guard_dog.tres",
		"body": B.QUADRUPED, "leg": 0.8, "run": 8.0, "collision": [0.36, 1.0, 0.55], "eye": 0.95,
		"hurtboxes": [
			["CollarHurtbox", W, 2.4, "목줄 아래 목", ["sphere", 0.14], &"collar", {}],
			["HeadHurtbox", N, 1.3, "머리", ["sphere", 0.17], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.4, 0.5, 1.15)], Vector3(0, 0.68, 0.05), {}],
		],
	},
	&"shock_guard": {
		"script": "res://src/enemies/prison/prison_guard.gd", "data": "res://data/enemies/shock_guard.tres",
		"body": B.BIPED, "leg": 0.95, "run": 5.0, "collision": [0.32, 1.85, 0.92], "eye": 1.75,
		"hurtboxes": [
			["BatteryHurtbox", W, 2.3, "허리의 배터리 통", ["box", Vector3(0.14, 0.2, 0.14)], &"battery", {}],
			["HeadHurtbox", N, 1.3, "머리", ["sphere", 0.15], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.27, 1.0], Vector3(0, 1.22, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.22, 0.95], Vector3(0, 0.48, 0), {}],
		],
	},
	# 방패 교도관: 정면의 진압 방패는 깨지지 않는 장갑(피해 대부분을 막는다). 등의 무전기 배낭이 약점.
	&"shield_guard": {
		"script": "res://src/enemies/prison/prison_guard.gd", "data": "res://data/enemies/shield_guard.tres",
		"body": B.BIPED, "leg": 1.0, "run": 4.5, "collision": [0.38, 1.9, 0.95], "eye": 1.78,
		"hurtboxes": [
			["ShieldHurtbox", A, 1.0, "진압 방패", ["box", Vector3(0.78, 1.35, 0.14)], &"shield",
				{"armor": 1.0e9, "pass": 0.06, "broken_zone": A, "broken_mult": 0.06}],
			["PackHurtbox", W, 2.4, "등의 무전기 배낭", ["box", Vector3(0.34, 0.42, 0.2)], &"pack", {}],
			["HeadHurtbox", N, 1.2, "헬멧", ["sphere", 0.16], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.3, 1.0], Vector3(0, 1.24, 0.04), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.24, 0.95], Vector3(0, 0.48, 0), {}],
		],
	},
	# 감시탑 사수: 탑 위에서 움직이지 않는다.
	&"tower_gunner": {
		"script": "res://src/enemies/prison/prison_guard.gd", "data": "res://data/enemies/tower_gunner.tres",
		"body": B.BIPED, "leg": 0.95, "run": 1.0, "collision": [0.32, 1.85, 0.92], "eye": 1.75,
		"hurtboxes": [
			["BinocularsHurtbox", W, 2.3, "목에 건 쌍안경", ["box", Vector3(0.16, 0.1, 0.12)], &"binoculars", {}],
			["HeadHurtbox", N, 1.3, "헬멧", ["sphere", 0.16], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.27, 1.0], Vector3(0, 1.22, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.22, 0.95], Vector3(0, 0.48, 0), {}],
		],
	},
	&"head_jailer": {
		"script": "res://src/enemies/prison/prison_guard.gd", "data": "res://data/enemies/head_jailer.tres",
		"body": B.BIPED, "leg": 1.1, "run": 4.6, "collision": [0.42, 2.1, 1.05], "eye": 2.0,
		"hurtboxes": [
			["KeysHurtbox", W, 2.4, "허리의 열쇠꾸러미", ["box", Vector3(0.18, 0.26, 0.2)], &"keys", {}],
			["HeadHurtbox", N, 1.3, "머리", ["sphere", 0.17], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.34, 1.2], Vector3(0, 1.4, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.26, 1.05], Vector3(0, 0.55, 0), {}],
		],
	},
	&"warden_chief": {
		"script": "res://src/enemies/prison/warden_boss.gd", "data": "res://data/enemies/warden_chief.tres",
		"body": B.BIPED, "leg": 1.38, "run": 4.8, "collision": [0.55, 2.65, 1.33], "eye": 2.55,
		"hurtboxes": [
			["WhistleHurtbox", W, 2.2, "가슴의 금빛 호루라기", ["sphere", 0.16], &"whistle", {}],
			["HeadHurtbox", N, 1.2, "머리", ["sphere", 0.22], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.48, 1.5], Vector3(0, 1.8, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["box", Vector3(0.8, 1.4, 0.5)], Vector3(0, 0.7, 0), {}],
		],
	},
}


static func has_plan(species: StringName) -> bool:
	return PLANS.has(species)


static func plan(species: StringName) -> Dictionary:
	return PLANS.get(species, {})
