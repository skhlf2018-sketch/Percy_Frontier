class_name EnemyLevel
extends RefCounted
## 개체 하나의 레벨을 바꾼다(보스가 부르는 소환수처럼 "레벨 고정"인 개체, 사장님 결정: 「동물의 왕-국」과 그 소환수는 Lv 20).
## 종의 데이터(EnemyData)는 같은 종이 함께 쓰므로 개체마다 복사해 고친다(도감·드롭은 같은 종 id로 센다).
## 레벨 한 단계마다 체력 ×1.08, 주는 피해 ×1.06(복리, 기획서 §5.1: 지역 위험대 기준의 고정 레벨).
## 정예로 올리면(일반·강화 종만): 위협 등급 정예, 체력 ×1.6, 피해 ×1.2, 경직 저항 ×1.5, 경험치 ×2.
## 트리에 넣기 전에(EnemyBody.create 바로 뒤) 불러야 체력이 새 최대치로 찬다.

const HP_PER_LEVEL := 1.08
const DAMAGE_PER_LEVEL := 1.06
const XP_PER_LEVEL := 1.05
const ELITE_HP := 1.6
const ELITE_DAMAGE := 1.2
const ELITE_POISE := 1.5
const ELITE_XP := 2.0


## 레벨 차이만큼의 체력 배율
static func hp_scale(from_level: int, to_level: int) -> float:
	return pow(HP_PER_LEVEL, float(to_level - from_level))


## 레벨 차이만큼의 피해 배율
static func damage_scale(from_level: int, to_level: int) -> float:
	return pow(DAMAGE_PER_LEVEL, float(to_level - from_level))


## e를 level로 맞춘다. elite면 정예로 올리고, hp_mult·damage_mult(소환수를 약하게 부를 때 등)를 더 곱한다.
static func apply(e: Enemy, level: int, elite: bool = false, hp_mult: float = 1.0, damage_mult: float = 1.0) -> void:
	if e == null or e.data == null:
		return
	var src := e.data
	var d := src.duplicate() as EnemyData
	var hp_k := hp_scale(src.level, level) * hp_mult
	var dmg_k := damage_scale(src.level, level) * damage_mult
	var xp_k := pow(XP_PER_LEVEL, float(level - src.level))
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
