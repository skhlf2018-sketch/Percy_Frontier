class_name SkillData
extends Resource
## 몬스터 스킬 정의(기획서 §8.5). 공명 장치가 몬스터의 법칙을 분석해 재현한 능력이다.
## 공명을 소모하고 짧은 재사용 시간을 가진다.

## PULSE 주변 파동, DASH 무적 도약, SHIELD 보호막, PROJECTILE 곡사 폭발탄,
## HOWL 주변 적 경직, PULL 조준한 적 끌어오기(무거우면 내가 끌려간다), TRAP 거미줄 덫(속박 지대),
## CHARGE 밀려나지 않는 돌진(부딪힌 적을 튕겨 냄), SONAR 주변 적 노출, MINE 밟으면 터지는 포자낭,
## REGEN 지혈과 지속 회복, SLASH 전방 부채꼴 연속 베기,
## THORNS 가시 갑옷(근접으로 때린 적에게 피해와 출혈을 되돌린다), VENOM 조준한 적 하나에 곧게 꽂히는 독침(약점 배율 적용),
## BURROW 모래 속에 숨어(무적, 적의 눈에 보이지 않음) 빠르게 움직이다 끝나면 솟구쳐 둘레를 쳐 올린다,
## PARRY 짧은 패리 자세(duration초): 그 사이 들어온 보스가 아닌 적의 공격은 피해 없이 받아치고 그 피해의 20%를 공격한 적에게 돌려준다,
## HEAL 치유 스킬(사장님 결정: 「봉합」 대신): 진화 단계마다 이름과 회복 방식이 바뀐다(재생 → 회복 → 부활 → 완전회복, SkillEvolution.HEAL_STAGES)
enum Kind { PULSE, DASH, SHIELD, PROJECTILE, HOWL, PULL, TRAP, CHARGE, SONAR, MINE, REGEN, SLASH, THORNS, VENOM, BURROW, PARRY, HEAL }
enum Role { DAMAGE, MOBILITY, CONTROL, DEFENSE, SUPPORT }

const ROLE_NAMES := ["피해", "이동", "제어", "방어", "탐지"]

@export var id: StringName
@export var display_name: String = ""
## HUD 슬롯에 표시할 짧은 이름
@export var short_name: String = ""
## 진화 단계(0~3)마다 바뀌는 이름(치유 스킬만). 비어 있으면 display_name 그대로 쓴다.
@export var stage_names: PackedStringArray = PackedStringArray()
@export_multiline var description: String = ""
## 분석 대상 몬스터 id. 비어 있으면 공명 장치 기본 기록.
@export var source_enemy: StringName
@export var kind: Kind = Kind.PULSE
@export var role: Role = Role.DAMAGE
@export var resonance_cost: float = 30.0
@export var cooldown: float = 5.0
@export var color: Color = Color(0.6, 0.85, 1.0)

@export_group("효과")
@export var damage: float = 20.0
@export var radius: float = 6.0
## 돌진 거리
@export var distance: float = 8.0
## 돌진 시간, 보호막 지속 시간, 패리 자세 시간
@export var duration: float = 0.25
@export var speed: float = 30.0
@export var gravity: float = 12.0
@export var shield_amount: float = 60.0
@export var stagger: float = 20.0
@export var knockback: float = 5.0
## 장갑 내구에 주는 피해 배율
@export var armor_damage_mult: float = 1.0
## 지속 회복량(REGEN)
@export var heal_amount: float = 0.0
## 속박 이동 배율(TRAP)
@export var slow_mult: float = 1.0
## 부채꼴 반각(도, SLASH)과 베는 횟수
@export var arc_deg: float = 50.0
@export var hits: int = 1
## 남아 있는 시간(TRAP 덫, MINE 포자낭), 효과 지속 시간(HOWL 경직, SONAR 노출)
@export var linger: float = 0.0

@export_group("치유(HEAL)")
## 바로 회복하는 양(최대 HP에 대한 비율)
@export var heal_instant_ratio: float = 0.0
## 시간에 걸쳐 회복하는 양(최대 HP에 대한 비율)과 그 시간은 heal_amount·duration을 쓰지 않고 이 값을 쓴다
@export var heal_over_time_ratio: float = 0.0
## 시전 동작 시간(그동안 사격할 수 없다)
@export var cast_time: float = 0.0
## 버팀(부활): 이 시간 동안 쓰러질 피해를 한 번 받아도 HP 1로 버틴다
@export var last_stand_time: float = 0.0

@export_group("상태이상 축적")
@export var burn_buildup: float = 0.0
@export var chill_buildup: float = 0.0
@export var shock_buildup: float = 0.0
@export var bleed_buildup: float = 0.0
@export var poison_buildup: float = 0.0


func role_label() -> String:
	return ROLE_NAMES[role]


## 진화 단계에 맞는 이름(치유 스킬은 단계마다 이름이 다르다)
func name_at(stage: int) -> String:
	if stage_names.is_empty():
		return display_name
	return stage_names[clampi(stage, 0, stage_names.size() - 1)]


func status_buildup() -> Dictionary:
	return StatusEffects.buildup_from(burn_buildup, chill_buildup, shock_buildup, bleed_buildup, poison_buildup)
