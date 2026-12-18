class_name EnemyLevel
extends RefCounted
## 개체 하나의 레벨을 바꾼다(보스가 부르는 소환수처럼 "레벨 고정"인 개체, 사장님 결정: 「동물의 왕-국」과 그 소환수는 Lv 50,
## 「파멸된 로봇」 계열은 Lv 80, 「거대 렉오」 계열은 Lv 109).
## 종의 데이터(EnemyData)는 같은 종이 함께 쓰므로 개체마다 복사해 고친다(도감·드롭은 같은 종 id로 센다).
## 레벨이 오른 비율만큼 세진다(기획서 §5.1: 지역 위험대 기준의 고정 레벨): 체력은 레벨에 비례(Lv 40 → Lv 80이면 ×2),
## 주는 피해는 레벨 비율의 0.75제곱(×1.68), 경험치는 0.6제곱(×1.52).
## 예전(레벨이 지금의 약 1/3이던 때)에는 레벨 한 단계마다 체력 ×1.08·피해 ×1.06을 복리로 곱했다. 레벨이 넓게 펴진 뒤에도
## 소환수의 세기가 예전과 비슷하도록 레벨 "차이"가 아니라 "비율"로 바꿨다(레벨 차이는 지역마다 폭이 달라 복리로는 크게 어긋난다).
## 정예로 올리면(일반·강화 종만): 위협 등급 정예, 체력 ×1.6, 피해 ×1.2, 경직 저항 ×1.5, 경험치 ×2.
## 트리에 넣기 전에(EnemyBody.create 바로 뒤) 불러야 체력이 새 최대치로 찬다.

const HP_POWER := 1.0
const DAMAGE_POWER := 0.75
const XP_POWER := 0.6
const ELITE_HP := 1.6
const ELITE_DAMAGE := 1.2
const ELITE_POISE := 1.5
const ELITE_XP := 2.0


static func _ratio(from_level: int, to_level: int) -> float:
	return float(maxi(to_level, 1)) / float(maxi(from_level, 1))


## 레벨이 바뀐 만큼의 체력 배율(레벨 비율)
static func hp_scale(from_level: int, to_level: int) -> float:
	return pow(_ratio(from_level, to_level), HP_POWER)


## 레벨이 바뀐 만큼의 피해 배율(레벨 비율의 0.75제곱)
static func damage_scale(from_level: int, to_level: int) -> float:
	return pow(_ratio(from_level, to_level), DAMAGE_POWER)


## 레벨이 바뀐 만큼의 경험치 배율(레벨 비율의 0.6제곱)
static func xp_scale(from_level: int, to_level: int) -> float:
	return pow(_ratio(from_level, to_level), XP_POWER)


## e를 level로 맞춘다. elite면 정예로 올리고, hp_mult·damage_mult(소환수를 약하게 부를 때 등)를 더 곱한다.
static func apply(e: Enemy, level: int, elite: bool = false, hp_mult: float = 1.0, damage_mult: float = 1.0) -> void:
	if e == null or e.data == null:
		return
	var src := EnemyPower.ensure(e.data)
	var d := src.duplicate() as EnemyData
	var hp_k := hp_scale(src.level, level) * hp_mult
	var dmg_k := damage_scale(src.level, level) * damage_mult
	var xp_k := xp_scale(src.level, level)
	d.level = level
	if elite and src.threat_tier < EnemyData.ThreatTier.ELITE and src.threat_tier != EnemyData.ThreatTier.RARE:
		d.threat_tier = EnemyData.ThreatTier.ELITE
		hp_k *= ELITE_HP
		dmg_k *= ELITE_DAMAGE
		xp_k *= ELITE_XP
		d.poise = src.poise * ELITE_POISE
	d.max_hp = maxf(1.0, roundf(src.max_hp * hp_k))
	d.xp_reward = maxi(1, roundi(float(src.xp_reward) * xp_k))
	e.data = d
	e.damage_mult *= dmg_k
	if e.is_inside_tree():
		e.hp = d.max_hp
		e.poise = d.poise
