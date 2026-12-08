class_name DamageInfo
extends RefCounted
## 한 번의 공격이 전달하는 피해 정보.

enum Kind { GUN, MELEE, SKILL, STATUS, ENEMY_MELEE, ENEMY_PROJECTILE, EXPLOSION }

var amount: float = 0.0
var kind: Kind = Kind.GUN
var attacker: Node = null
## 경직 누적치(대상의 경직 저항을 깎는 양)
var stagger: float = 0.0
## 장갑 내구에 주는 피해 배율
var armor_damage_mult: float = 1.0
## 상태이상 축적치: StatusEffects.Type -> float
var status_buildup: Dictionary = {}
var hit_position: Vector3 = Vector3.ZERO
## 공격이 진행한 방향(넉백·피격 방향 표시용)
var direction: Vector3 = Vector3.FORWARD
## 강공격 여부(빙결 대상 추가 피해 등)
var heavy: bool = false
## 공명 획득 배율(산탄처럼 한 번의 사격이 여러 번 명중하는 경우 나눈다)
var resonance_mult: float = 1.0
## 적의 공격일 때: 가벼운 공격인지(막기로 잘 막힌다, MeleeData.block_reduction). false면 강한 공격이라
## 막아도 조금만 줄어든다(unparryable_block_reduction). 예전 「막기 타이밍 패링」 시절의 이름을 그대로 쓴다.
## 스킬 「패리」가 통하는지는 이 값이 아니라 공격한 적이 보스인지로 정한다(Enemy.parry_works_on).
var parryable: bool = true
## 넉백 속도(m/s)
var knockback: float = 0.0
## 위로 띄우는 속도(m/s). 어퍼컷처럼 올려 치는 공격이 땅 위의 가벼운 적을 살짝 띄운다.
var launch: float = 0.0
## 부위 판정을 건너뛰는 피해(지속 피해 등)
var ignore_zones: bool = false
## 적의 방어력을 무시하는 피해(패리로 돌려주는 피해처럼 정해진 양을 그대로 주는 것)
var ignore_defense: bool = false
## 경직·기절한 대상에게 더하는 피해 비율(무기 특성 「무리 깨기」)
var bonus_vs_staggered: float = 0.0


static func create(p_amount: float, p_kind: Kind, p_attacker: Node = null) -> DamageInfo:
	var info := DamageInfo.new()
	info.amount = p_amount
	info.kind = p_kind
	info.attacker = p_attacker
	return info


func is_from_player() -> bool:
	return kind == Kind.GUN or kind == Kind.MELEE or kind == Kind.SKILL


func is_melee() -> bool:
	return kind == Kind.MELEE
