class_name BugSpecies
extends RefCounted
## 8지역 「버그 세상」(이름은 임시)의 몬스터 등록: 데이터(GameDB.ENEMIES에 합쳐진다)와 몸 설계(EnemyBody가 찾는다).
## 사장님 결정: 그림이 안 입혀진 회색 몬스터·이름이 깨진 몬스터. 레벨은 본부장 임시값 Lv 185~215, 보스 Lv 230.
## 일반 5종(회색 늑#대 Lv 185 · T자 사람_기본자세 190 · 텍스처 없음 195 · 복제된 고블린 (2) 199 · 렉 걸린 거ㅁ1 204)
## + 정예 「매머드_저화질」(Lv 212) + 희귀 「와이어프레임」(Lv 215, 밤에만) + 보스 「오류」(Lv 230, 이름 임시).
## 실루엣(늑대·T자 사람·떠 있는 상자·고블린·거미·각진 매머드·선만 남은 사람)·고장(건너뛰기·T자 회전·체크무늬·복제·렉·저화질·
## 늦게 그려짐)·약점이 서로 다르다. 데이터 수치는 tools/gen_enemy_data_bug.py의 표에서 만든다. 몸 설계 형식은 EnemyBody.PLANS와 같다.

const W := Hurtbox.Zone.WEAK_POINT
const N := Hurtbox.Zone.NORMAL
const A := Hurtbox.Zone.ARMOR
const B := CreatureAnimator.Body

## 이 지역의 일반·정예·희귀 종(카탈로그)
const ALL: Array[StringName] = [&"grey_wolf", &"tpose_dummy", &"missing_cube", &"clone_goblin", &"lag_spider", &"lod_mammoth",
	&"wire_ghost"]
const BOSS := &"glitch_error"

const ENEMIES := [
	preload("res://data/enemies/grey_wolf.tres"),
	preload("res://data/enemies/tpose_dummy.tres"),
	preload("res://data/enemies/missing_cube.tres"),
	preload("res://data/enemies/clone_goblin.tres"),
	preload("res://data/enemies/lag_spider.tres"),
	preload("res://data/enemies/lod_mammoth.tres"),
	preload("res://data/enemies/wire_ghost.tres"),
	preload("res://data/enemies/glitch_error.tres"),
]

const PLANS := {
	&"grey_wolf": {
		"script": "res://src/enemies/bug/bug_monster.gd", "data": "res://data/enemies/grey_wolf.tres",
		"body": B.QUADRUPED, "leg": 0.8, "run": 8.2, "collision": [0.36, 1.0, 0.58], "eye": 0.9,
		"hurtboxes": [
			["SeamHurtbox", W, 2.2, "목 이음매", ["sphere", 0.13], Vector3(0, 0.78, -0.36), {}],
			["HeadHurtbox", N, 1.2, "머리", ["sphere", 0.15], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.36, 0.48, 1.0)], Vector3(0, 0.66, 0.05), {}],
		],
	},
	# T자 사람: 편 두 팔도 맞는다(조금 덜 아프다).
	&"tpose_dummy": {
		"script": "res://src/enemies/bug/bug_monster.gd", "data": "res://data/enemies/tpose_dummy.tres",
		"body": B.BIPED, "leg": 0.95, "run": 5.0, "collision": [0.32, 1.85, 0.92], "eye": 1.75,
		"hurtboxes": [
			["SeamHurtbox", W, 2.3, "목 이음매", ["sphere", 0.11], Vector3(0, 1.56, 0), {}],
			["HeadHurtbox", N, 1.2, "머리", ["sphere", 0.15], &"head", {}],
			["ArmsHurtbox", N, 0.7, "편 두 팔", ["box", Vector3(1.6, 0.16, 0.16)], Vector3(0, 1.42, 0), {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.27, 1.0], Vector3(0, 1.22, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.22, 0.95], Vector3(0, 0.48, 0), {}],
		],
	},
	# 텍스처 없음: 앞면 가운데의 빛나는 점이 약점, 상자 모서리는 단단하다.
	&"missing_cube": {
		"script": "res://src/enemies/bug/bug_monster.gd", "data": "res://data/enemies/missing_cube.tres",
		"body": B.STATIC, "leg": 0.4, "run": 4.6, "collision": [0.72, 2.2, 1.6], "eye": 1.6,
		"hurtboxes": [
			["CoreHurtbox", W, 2.4, "가운데 빛나는 점", ["sphere", 0.2], &"core", {}],
			["CubeHurtbox", A, 0.45, "체크무늬 상자(모서리가 단단하다)", ["box", Vector3(1.4, 1.4, 1.4)], Vector3(0, 1.6, 0), {}],
		],
	},
	&"clone_goblin": {
		"script": "res://src/enemies/bug/bug_monster.gd", "data": "res://data/enemies/clone_goblin.tres",
		"body": B.BIPED, "leg": 0.55, "run": 5.6, "collision": [0.3, 1.2, 0.6], "eye": 1.1,
		"hurtboxes": [
			["HeadHurtbox", W, 2.2, "머리", ["sphere", 0.13], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.22, 0.9], Vector3(0, 0.72, 0), {}],
		],
	},
	&"lag_spider": {
		"script": "res://src/enemies/bug/bug_monster.gd", "data": "res://data/enemies/lag_spider.tres",
		"body": B.CRAWLER, "leg": 0.85, "run": 7.5, "collision": [0.4, 0.8, 0.45], "eye": 0.5,
		"hurtboxes": [
			["FrameHurtbox", W, 2.4, "등의 멈춘 화면 조각", ["sphere", 0.17], &"battery", {}],
			["HeadHurtbox", N, 1.3, "머리", ["sphere", 0.13], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.55, 0.28, 0.6)], Vector3(0, 0.47, -0.05), {}],
		],
	},
	&"lod_mammoth": {
		"script": "res://src/enemies/bug/bug_monster.gd", "data": "res://data/enemies/lod_mammoth.tres",
		"body": B.QUADRUPED, "leg": 1.9, "run": 5.0, "collision": [1.35, 3.7, 1.9], "eye": 3.0,
		"hurtboxes": [
			["TailHurtbox", W, 2.4, "짧은 꼬리 밑", ["sphere", 0.38], &"tail_root", {}],
			["HeadHurtbox", N, 1.1, "머리", ["box", Vector3(1.3, 1.5, 1.4)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(2.0, 2.1, 3.6)], Vector3(0, 2.25, 0.1), {}],
			["LegsHurtbox", N, 0.8, "다리", ["box", Vector3(1.8, 1.4, 2.8)], Vector3(0, 0.7, 0.0), {}],
		],
	},
	&"wire_ghost": {
		"script": "res://src/enemies/bug/bug_monster.gd", "data": "res://data/enemies/wire_ghost.tres",
		"body": B.BIPED, "leg": 1.03, "run": 6.4, "collision": [0.33, 1.95, 0.98], "eye": 1.85,
		"hurtboxes": [
			["VertexHurtbox", W, 2.4, "가슴의 빛나는 꼭짓점", ["sphere", 0.12], Vector3(0, 1.45, -0.22), {}],
			["HeadHurtbox", N, 1.2, "머리", ["sphere", 0.16], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.28, 1.05], Vector3(0, 1.3, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.23, 1.0], Vector3(0, 0.52, 0), {}],
		],
	},
	&"glitch_error": {
		"script": "res://src/enemies/bug/error_boss.gd", "data": "res://data/enemies/glitch_error.tres",
		"body": B.BIPED, "leg": 1.6, "run": 5.4, "collision": [0.62, 3.1, 1.55], "eye": 2.95,
		"hurtboxes": [
			["CoreHurtbox", W, 2.2, "가슴의 깨진 핵", ["sphere", 0.26], Vector3(0, 2.35, -0.42), {}],
			["HeadHurtbox", N, 1.2, "머리", ["sphere", 0.26], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.56, 1.75], Vector3(0, 2.05, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["box", Vector3(0.95, 1.6, 0.6)], Vector3(0, 0.8, 0), {}],
		],
	},
}


static func has_plan(species: StringName) -> bool:
	return PLANS.has(species)


static func plan(species: StringName) -> Dictionary:
	return PLANS.get(species, {})
