class_name CitySpecies
extends RefCounted
## 4지역 포르스 시티의 몬스터 등록: 데이터(GameDB.ENEMIES에 합쳐진다)와 몸 설계(EnemyBody가 찾는다). 적은 모두 로봇이다.
## 일반 4종(「오)?,<류]난 로#@봇」·로봇 거미·감시 드론·파수 포탑) + 강화 경비 로봇 + 정예 고철 거인 + 희귀 황금 배달 로봇
## + 보스 「파멸된 로봇」. 데이터 수치는 tools/gen_enemy_data_city.py의 표에서 만든다. 몸 설계 형식은 EnemyBody.PLANS와 같다.

const W := Hurtbox.Zone.WEAK_POINT
const N := Hurtbox.Zone.NORMAL
const A := Hurtbox.Zone.ARMOR
const B := CreatureAnimator.Body

## 도시 야외에 사는 일반·강화·정예·희귀 종
const OUTDOOR: Array[StringName] = [&"glitch_robot", &"robot_spider", &"patrol_drone", &"sentry_turret", &"guard_robot",
	&"scrap_golem", &"gold_courier"]
const BOSS := &"ruined_robot"
## 보스가 부르는 로봇(사장님 결정: 「오)?,<류]난 로#@봇」과 로봇 거미를 섞어 15마리)
const GLITCH := &"glitch_robot"
const SPIDER := &"robot_spider"

## 내보내기 빌드에서도 빠지지 않도록 preload로 적는다.
const ENEMIES := [
	preload("res://data/enemies/glitch_robot.tres"),
	preload("res://data/enemies/robot_spider.tres"),
	preload("res://data/enemies/patrol_drone.tres"),
	preload("res://data/enemies/sentry_turret.tres"),
	preload("res://data/enemies/guard_robot.tres"),
	preload("res://data/enemies/scrap_golem.tres"),
	preload("res://data/enemies/gold_courier.tres"),
	preload("res://data/enemies/ruined_robot.tres"),
]

const PLANS := {
	&"glitch_robot": {
		"script": "res://src/enemies/city/glitch_robot.gd", "data": "res://data/enemies/glitch_robot.tres",
		"body": B.BIPED, "leg": 0.55, "run": 4.6, "collision": [0.3, 1.75, 0.88], "eye": 1.65,
		"hurtboxes": [
			["CircuitHurtbox", W, 2.2, "깨진 머리 회로", ["sphere", 0.11], &"circuit", {}],
			["HeadHurtbox", N, 1.3, "머리", ["box", Vector3(0.28, 0.26, 0.28)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.26, 0.95], Vector3(0, 1.2, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.22, 0.85], Vector3(0, 0.45, 0), {}],
		],
	},
	&"robot_spider": {
		"script": "res://src/enemies/city/robot_spider.gd", "data": "res://data/enemies/robot_spider.tres",
		"body": B.CRAWLER, "leg": 0.85, "run": 7.0, "collision": [0.4, 0.8, 0.45], "eye": 0.5,
		"hurtboxes": [
			["BatteryHurtbox", W, 2.4, "등의 전지", ["sphere", 0.17], &"battery", {}],
			["HeadHurtbox", N, 1.3, "머리", ["sphere", 0.13], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.55, 0.28, 0.6)], Vector3(0, 0.47, -0.05), {}],
		],
	},
	&"patrol_drone": {
		"script": "res://src/enemies/city/patrol_drone.gd", "data": "res://data/enemies/patrol_drone.tres",
		"body": B.FLYER, "leg": 0.3, "run": 8.0, "collision": [0.26, 0.52, 0.0], "eye": 0.0,
		"hurtboxes": [
			["LensHurtbox", W, 2.4, "카메라 렌즈", ["sphere", 0.08], &"lens", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.56, 0.2, 0.6)], Vector3(0, 0.02, 0), {}],
			["RotorHurtbox", N, 0.7, "날개", ["box", Vector3(1.1, 0.08, 0.9)], Vector3(0, 0.08, 0), {}],
		],
	},
	&"sentry_turret": {
		"script": "res://src/enemies/city/sentry_turret.gd", "data": "res://data/enemies/sentry_turret.tres",
		"body": B.STATIC, "leg": 0.4, "run": 1.0, "collision": [0.62, 1.4, 0.7], "eye": 1.1,
		"hurtboxes": [
			["FinsHurtbox", W, 2.2, "냉각 핀", ["box", Vector3(0.6, 0.4, 0.2)], &"fins", {}],
			["ShieldHurtbox", A, 1.0, "포신 덮개", ["box", Vector3(0.95, 0.62, 0.16)], &"shield",
				{"armor": 220.0, "pass": 0.15, "broken_zone": N, "broken_mult": 1.2}],
			["TurretHurtbox", N, 1.0, "포대", ["box", Vector3(0.8, 0.46, 0.6)], &"turret", {}],
			["ColumnHurtbox", N, 0.9, "기둥", ["capsule", 0.3, 0.9], Vector3(0, 0.45, 0), {}],
		],
	},
	&"guard_robot": {
		"script": "res://src/enemies/city/guard_robot.gd", "data": "res://data/enemies/guard_robot.tres",
		"body": B.BIPED, "leg": 0.66, "run": 5.0, "collision": [0.36, 2.05, 1.03], "eye": 1.98,
		"hurtboxes": [
			["ShieldHurtbox", A, 1.0, "방패", ["box", Vector3(0.14, 1.15, 0.78)], &"shield",
				{"armor": 300.0, "pass": 0.05, "broken_zone": N, "broken_mult": 1.0}],
			["BatteryHurtbox", W, 2.2, "등 배터리", ["box", Vector3(0.4, 0.44, 0.18)], &"battery", {}],
			["HeadHurtbox", N, 1.3, "머리", ["sphere", 0.2], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["capsule", 0.32, 1.2], Vector3(0, 1.45, 0), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.26, 1.0], Vector3(0, 0.55, 0), {}],
		],
	},
	&"scrap_golem": {
		"script": "res://src/enemies/city/scrap_golem.gd", "data": "res://data/enemies/scrap_golem.tres",
		"body": B.BIPED, "leg": 1.05, "run": 3.8, "collision": [0.75, 3.3, 1.65], "eye": 3.2,
		"hurtboxes": [
			["CoreHurtbox", W, 2.6, "자석 코어", ["sphere", 0.3], &"core", {"disabled": true}],
			["HeadHurtbox", N, 1.2, "머리", ["box", Vector3(0.42, 0.34, 0.42)], &"head", {}],
			["BodyHurtbox", N, 1.0, "고철 몸통", ["box", Vector3(1.15, 1.0, 0.75)], Vector3(0, 2.55, 0.05), {}],
			["LegsHurtbox", N, 0.8, "다리", ["capsule", 0.5, 1.8], Vector3(0, 0.9, 0), {}],
		],
	},
	&"gold_courier": {
		"script": "res://src/enemies/city/gold_courier.gd", "data": "res://data/enemies/gold_courier.tres",
		"body": B.STATIC, "leg": 0.5, "run": 7.0, "collision": [0.5, 1.2, 0.62], "eye": 1.0,
		"hurtboxes": [
			["CargoHurtbox", W, 2.6, "열린 짐칸", ["box", Vector3(0.56, 0.4, 0.56)], &"cargo", {"disabled": true}],
			["HeadHurtbox", N, 1.2, "머리", ["sphere", 0.17], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(0.84, 0.62, 1.14)], &"chassis", {}],
		],
	},
	# --- 4지역 보스 ---
	&"ruined_robot": {
		"script": "res://src/enemies/city/ruined_robot.gd", "data": "res://data/enemies/ruined_robot.tres",
		"body": B.STATIC, "leg": 1.0, "run": 1.0, "collision": [1.7, 6.0, 3.0], "eye": 5.4,
		"hurtboxes": [
			["HeartHurtbox", W, 2.8, "멈춘 심장", ["sphere", 0.55], &"heart", {"disabled": true}],
			["HeadHurtbox", N, 1.2, "머리", ["box", Vector3(1.1, 0.9, 1.0)], &"head", {}],
			["BodyHurtbox", N, 1.0, "몸통", ["box", Vector3(2.9, 2.3, 1.7)], Vector3(0, 3.55, 0.1), {}],
			["LegsHurtbox", N, 0.8, "무릎 꿇은 다리", ["box", Vector3(2.6, 1.5, 3.0)], Vector3(0, 0.9, 0.0), {}],
		],
	},
}


static func has_plan(species: StringName) -> bool:
	return PLANS.has(species)


static func plan(species: StringName) -> Dictionary:
	return PLANS.get(species, {})
