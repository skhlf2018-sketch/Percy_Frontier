class_name EnemyAttackData
extends Resource
## 적 공격 패턴 하나. 전조(windup) → 판정(active) → 회복(recovery) 순서로 진행한다.
## 강한 공격은 충분한 전조를 가진다(기획서 §8.7). 전조의 모양·색·소리는 스킬 「패리」가 통하는지를 알린다
## (보스가 아닌 적의 공격은 노란 ◇와 짧은 두 음, 보스의 공격은 빨간 ▲와 낮은 울음, Enemy.telegraph_info).

enum TokenGroup { NONE, MELEE, RANGED }

enum Kind {
	## 제자리 타격
	STRIKE,
	## 짧게 뛰어드는 공격
	LUNGE,
	## 직선 돌진. 벽에 부딪히면 스스로 기절할 수 있다.
	CHARGE,
	## 투사체
	PROJECTILE,
	## 총격(즉발). 전조 동안 붉은 조준선을 보이고, 끝나기 직전에 조준을 고정한다. 고정된 선에서 비키면 피할 수 있다.
	SHOT,
	## 피해 없는 행동(울부짖기, 치유 주문, 함성, 안개 걸음 등). 종별 스크립트가 효과를 낸다.
	SPECIAL,
}

@export var id: StringName
## 몬스터·보스 배율(EnemyPower)을 이미 곱했는지(두 번 곱하지 않게). 파일에는 남지 않는다.
@export_storage var power_scaled: bool = false
@export var display_name: String = ""
@export var kind: Kind = Kind.STRIKE
## 가벼운 공격인지(막기로 잘 막힌다). false면 강한 공격: 막아도 조금만 줄고 전조가 0.8초 이상이다.
## 예전 「막기 타이밍 패링」 가능 여부였던 값이라 이름이 그대로다. 스킬 「패리」는 이 값과 상관없이
## 보스가 아닌 적의 공격이면 통한다(Enemy.parry_works_on).
@export var parryable: bool = true
@export var min_range: float = 0.0
@export var max_range: float = 2.5
@export var windup: float = 0.6
@export var active_time: float = 0.25
@export var recovery: float = 0.8
@export var cooldown: float = 2.0
@export var damage: float = 10.0
## 판정 거리(타격·돌진)
@export var reach: float = 1.6
@export var hit_angle_deg: float = 80.0
## 뛰어들기·돌진 속도
@export var move_speed: float = 0.0
@export var knockback: float = 4.0
## 선택 가중치
@export var weight: float = 1.0
## 동시 공격 수 제한(공격권) 그룹. 근접과 원거리는 따로 센다.
@export var token_group: TokenGroup = TokenGroup.MELEE
## 돌진이 벽에 부딪혔을 때 스스로 기절하는 시간(0이면 기절하지 않음)
@export var wall_stun: float = 0.0

## 총격: 발사 직전 조준을 고정하는 시간(초). 이때부터 조준선이 멈춘다.
@export var aim_lock: float = 0.25

@export_group("투사체")
@export var projectile_speed: float = 18.0
@export var projectile_gravity: float = 9.0
@export var projectile_blast_radius: float = 3.0

@export_group("상태이상 축적")
@export var burn_buildup: float = 0.0
@export var chill_buildup: float = 0.0
@export var shock_buildup: float = 0.0
@export var bleed_buildup: float = 0.0
@export var poison_buildup: float = 0.0


func status_buildup() -> Dictionary:
	return StatusEffects.buildup_from(burn_buildup, chill_buildup, shock_buildup, bleed_buildup, poison_buildup)
