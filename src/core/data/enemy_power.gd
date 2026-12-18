class_name EnemyPower
extends RefCounted
## 몬스터·보스의 체력·공격력 배율(사장님 결정, 1~8지역 모든 지역): 사장님이 다시 바꾸기 쉽게 여기 상수 셋만 고치면 된다.
##  - 일반·강화·희귀·정예 몬스터(보스가 부르는 소환수·분신·스포츠카 포함): 체력 ×HP_MULT, 공격력 ×MONSTER_DAMAGE_MULT
##  - 보스(보스 등급 — 부하 보스 「추장추장 고~추장」 포함): 체력 ×HP_MULT, 공격력 ×BOSS_DAMAGE_MULT(보스는 공격력 2배가 아니다)
##  - 보스의 고정 피해(스핑크스 퀴즈 벌 = 돌진의 2배, 늪턱 「진흙 속으로」)는 공격 데이터에서 나오므로 함께 바뀐다.
##    필살기 %(고~추장의 공격력 +75% 등)는 그대로 곱한다. 초~고추장의 부활 체력도 보스 체력이라 ×HP_MULT(ChoArena.revive_hp).
## 데이터(.tres)와 생성 표(tools/gen_enemy_data*.py)에는 배율을 곱하지 않은 값(기준값)을 둔다. 게임이 데이터를 처음 쓸 때
## 한 번만 곱한다(EnemyData.power_scaled 표시 — 복사한 데이터도 표시를 물려받아 두 번 곱해지지 않는다).
## 경험치·드롭·플레이어 쪽 숫자는 바꾸지 않는다. 훈련장 허수아비(몬스터가 아니다)는 그대로 둔다.

const HP_MULT := 2.0
const MONSTER_DAMAGE_MULT := 2.0
const BOSS_DAMAGE_MULT := 1.5
## 배율을 받지 않는 것(몬스터가 아닌 훈련용 허수아비)
const EXEMPT: Array[StringName] = [&"training_dummy"]

static var _all_done := false


static func is_boss(d: EnemyData) -> bool:
	return d != null and d.threat_tier == EnemyData.ThreatTier.BOSS


static func hp_mult(d: EnemyData) -> float:
	if d == null or EXEMPT.has(d.id):
		return 1.0
	return HP_MULT


static func damage_mult(d: EnemyData) -> float:
	if d == null or EXEMPT.has(d.id):
		return 1.0
	return BOSS_DAMAGE_MULT if is_boss(d) else MONSTER_DAMAGE_MULT


## 코드에 적힌 몬스터의 고정 피해(아기 스핑크스 벌, 블록 던지기 발판 등)에 곱한다.
static func monster_damage(base: float) -> float:
	return base * MONSTER_DAMAGE_MULT


## 보스 체력으로 쓰는 코드의 고정 값(초~고추장 부활 체력)에 곱한다.
static func boss_hp(base: float) -> float:
	return base * HP_MULT


## 데이터에 배율을 한 번만 곱한다(이미 곱했으면 그대로). 같은 데이터를 돌려준다.
static func ensure(d: EnemyData) -> EnemyData:
	if d == null or d.power_scaled:
		return d
	d.power_scaled = true
	if EXEMPT.has(d.id):
		return d
	d.max_hp = d.max_hp * hp_mult(d)
	var k := damage_mult(d)
	for a in d.attacks:
		if a != null and not a.power_scaled:
			a.power_scaled = true
			a.damage = a.damage * k
	return d


## 게임의 모든 몬스터 데이터(GameDB.ENEMIES)에 한 번 곱한다. 처음 부를 때만 일한다(몬스터가 생기기 전에 부른다).
static func ensure_all() -> void:
	if _all_done:
		return
	_all_done = true
	for d: EnemyData in GameDB.ENEMIES:
		ensure(d)
