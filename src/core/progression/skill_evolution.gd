class_name SkillEvolution
extends RefCounted
## 스킬 진화(사장님 결정): 모든 스킬은 진화 0에서 3까지 오른다. 처음은 0.
## 스킬을 실제로 쓸 때마다(공명 부족·재사용 대기로 안 나간 것은 빼고) 그 스킬이 진화할지 한 번 굴린다.
## 확률은 어떤 스킬이든 똑같다: 0→1 1%, 1→2 0.3%, 2→3 0.1%. 3이 끝이다. 행운 같은 능력치로 바뀌지 않는다.
## 단계는 캐릭터별·스킬별로 저장한다(GameState.to_dict의 "skill_evolution", 예전 저장은 모두 0).
##
## 진화 효과는 이 파일의 표 하나로 관리한다(evolved()가 단계에 맞게 고친 스킬 자료를 돌려준다).
## - 공통: 위력(피해·보호막·회복·상태이상 축적) POWER, 재사용 COOLDOWN, 공명 소모 COST
## - 범위 스킬은 범위 AREA, 사거리 스킬은 거리 AREA, 지속 스킬은 지속 LASTING, 사마귀 낫은 베는 횟수 +단계
## - 패리: 사장님 규칙(공명 50, 받아치면 피해 0, 20% 돌려줌, 보스에게 안 통함)은 그대로 두고 판정 시간과 재사용만 좋아진다
## - 치유 스킬: 단계마다 이름과 회복 방식이 바뀐다(HEAL_STAGES)

signal stage_raised(skill_id: StringName, stage: int)

const MAX_STAGE := 3
## 단계를 올릴 확률: CHANCES[지금 단계]. 모든 스킬이 같은 표를 쓴다(사장님 결정).
const CHANCES: Array[float] = [0.01, 0.003, 0.001]

## 단계별 배율 [진화 0, 1, 2, 3]
const POWER: Array[float] = [1.0, 1.4, 1.9, 2.6]
const COOLDOWN: Array[float] = [1.0, 0.85, 0.7, 0.55]
const COST: Array[float] = [1.0, 0.85, 0.7, 0.55]
const AREA: Array[float] = [1.0, 1.15, 1.3, 1.5]
const LASTING: Array[float] = [1.0, 1.25, 1.5, 1.8]
## 거미줄 덫의 속박 이동 배율(낮을수록 느려진다)
const SNARE: Array[float] = [1.0, 0.8, 0.6, 0.45]
## 패리: 판정 시간에 더하는 초, 재사용 배율(공명 50·20% 돌려줌은 그대로)
const PARRY_WINDOW_BONUS: Array[float] = [0.0, 0.08, 0.16, 0.25]
const PARRY_COOLDOWN: Array[float] = [1.0, 0.8, 0.6, 0.4]

## 범위(radius)가 넓어지는 스킬, 거리(distance)가 늘어나는 스킬, 지속(duration)·남는 시간(linger)이 늘어나는 스킬
const AREA_KINDS: Array[int] = [SkillData.Kind.PULSE, SkillData.Kind.PROJECTILE, SkillData.Kind.HOWL,
	SkillData.Kind.TRAP, SkillData.Kind.SONAR, SkillData.Kind.MINE, SkillData.Kind.BURROW]
const REACH_KINDS: Array[int] = [SkillData.Kind.DASH, SkillData.Kind.PULL, SkillData.Kind.CHARGE,
	SkillData.Kind.SLASH, SkillData.Kind.VENOM]
const DURATION_KINDS: Array[int] = [SkillData.Kind.SHIELD, SkillData.Kind.THORNS, SkillData.Kind.BURROW]
const LINGER_KINDS: Array[int] = [SkillData.Kind.HOWL, SkillData.Kind.TRAP, SkillData.Kind.SONAR, SkillData.Kind.MINE]

## 치유 스킬 단계표(사장님이 지은 이름: 재생 → 회복 → 부활 → 완전회복). 회복량은 최대 HP에 대한 비율.
## instant 바로 회복, over_time·time 시간에 걸쳐 회복, cost 공명(전투 밖에서는 공명 없이 쓴다), cooldown 재사용,
## cast 시전 동작(그동안 사격할 수 없다), last_stand 그 시간 동안 쓰러질 피해를 한 번 HP 1로 버틴다(부활).
const HEAL_STAGES: Array[Dictionary] = [
	{"name": "재생", "instant": 0.0, "over_time": 0.4, "time": 6.0, "cost": 30.0, "cooldown": 20.0, "cast": 0.6, "last_stand": 0.0},
	{"name": "회복", "instant": 0.45, "over_time": 0.0, "time": 0.0, "cost": 30.0, "cooldown": 18.0, "cast": 0.5, "last_stand": 0.0},
	{"name": "부활", "instant": 0.65, "over_time": 0.0, "time": 0.0, "cost": 30.0, "cooldown": 16.0, "cast": 0.5, "last_stand": 6.0},
	{"name": "완전회복", "instant": 1.0, "over_time": 0.0, "time": 0.0, "cost": 25.0, "cooldown": 15.0, "cast": 0.4, "last_stand": 0.0},
]

## 스킬 id → 단계(0이면 적지 않는다)
var stages: Dictionary = {}

## 단계에 맞게 고친 스킬 자료 캐시: "id:단계" → SkillData
static var _cache: Dictionary = {}


static func chance_for(stage: int) -> float:
	if stage < 0 or stage >= MAX_STAGE:
		return 0.0
	return CHANCES[stage]


func stage_of(skill_id: StringName) -> int:
	return int(stages.get(skill_id, 0))


## 검사·시험용: 단계를 바로 정한다(0~3). 올랐으면 진화 신호도 보낸다.
func set_stage(skill_id: StringName, stage: int, announce: bool = false) -> void:
	var s := clampi(stage, 0, MAX_STAGE)
	var before := stage_of(skill_id)
	if s <= 0:
		stages.erase(skill_id)
	else:
		stages[skill_id] = s
	if announce and s > before:
		stage_raised.emit(skill_id, s)


## 스킬을 한 번 썼다: 진화할지 굴린다. 올랐으면 true(stage_raised 신호).
## roll_value: 시험용 0..1 값(음수면 무작위)
func roll(skill_id: StringName, roll_value: float = -1.0) -> bool:
	var s := stage_of(skill_id)
	if s >= MAX_STAGE:
		return false
	var r := roll_value if roll_value >= 0.0 else randf()
	if r >= CHANCES[s]:
		return false
	stages[skill_id] = s + 1
	stage_raised.emit(skill_id, s + 1)
	return true


func to_dict() -> Dictionary:
	var out := {}
	for k in stages:
		if int(stages[k]) > 0:
			out[String(k)] = int(stages[k])
	return out


## 저장에서 읽는다. 없는 스킬·이상한 값은 건너뛴다(예전 저장은 기록이 없어 모두 0).
func from_dict(d: Variant) -> void:
	stages = {}
	if not (d is Dictionary):
		return
	for k in d:
		var id := StringName(String(k))
		if GameDB.skill(id) == null:
			continue
		var s := clampi(int(d[k]), 0, MAX_STAGE)
		if s > 0:
			stages[id] = s


# --- 진화 효과 ---

## 단계에 맞게 고친 스킬 자료(진화 0이면 원래 자료 그대로). 시전·HUD·공명 장치 창이 이것을 쓴다.
static func evolved(skill: SkillData, stage: int) -> SkillData:
	if skill == null:
		return null
	var s := clampi(stage, 0, MAX_STAGE)
	if s == 0 and skill.kind != SkillData.Kind.HEAL:
		return skill
	var key := "%s:%d" % [skill.id, s]
	var cached: SkillData = _cache.get(key, null)
	if cached:
		return cached
	var e: SkillData = skill.duplicate()
	match skill.kind:
		SkillData.Kind.HEAL:
			var h: Dictionary = HEAL_STAGES[s]
			e.display_name = skill.name_at(s)
			e.short_name = skill.name_at(s)
			e.heal_instant_ratio = float(h.instant)
			e.heal_over_time_ratio = float(h.over_time)
			e.duration = float(h.time)
			e.resonance_cost = float(h.cost)
			e.cooldown = float(h.cooldown)
			e.cast_time = float(h.cast)
			e.last_stand_time = float(h.last_stand)
		SkillData.Kind.PARRY:
			e.duration = skill.duration + PARRY_WINDOW_BONUS[s]
			e.cooldown = skill.cooldown * PARRY_COOLDOWN[s]
		_:
			e.damage = skill.damage * POWER[s]
			e.shield_amount = skill.shield_amount * POWER[s]
			e.heal_amount = skill.heal_amount * POWER[s]
			e.burn_buildup = skill.burn_buildup * POWER[s]
			e.chill_buildup = skill.chill_buildup * POWER[s]
			e.shock_buildup = skill.shock_buildup * POWER[s]
			e.bleed_buildup = skill.bleed_buildup * POWER[s]
			e.poison_buildup = skill.poison_buildup * POWER[s]
			e.stagger = skill.stagger * POWER[s]
			e.cooldown = skill.cooldown * COOLDOWN[s]
			e.resonance_cost = roundf(skill.resonance_cost * COST[s])
			if skill.kind in AREA_KINDS:
				e.radius = skill.radius * AREA[s]
			if skill.kind in REACH_KINDS:
				e.distance = skill.distance * AREA[s]
			if skill.kind in DURATION_KINDS:
				e.duration = skill.duration * LASTING[s]
			if skill.kind in LINGER_KINDS:
				e.linger = skill.linger * LASTING[s]
			if skill.kind == SkillData.Kind.TRAP:
				e.slow_mult = skill.slow_mult * SNARE[s]
			if skill.kind == SkillData.Kind.SLASH:
				e.hits = skill.hits + s
	_cache[key] = e
	return e


## 그 단계의 진화 효과를 한 줄로(공명 장치 창). 진화 0이면 빈 글.
static func effect_text(skill: SkillData, stage: int) -> String:
	var s := clampi(stage, 0, MAX_STAGE)
	if skill == null:
		return ""
	if skill.kind == SkillData.Kind.HEAL:
		return heal_text(s)
	if s == 0:
		return ""
	if skill.kind == SkillData.Kind.PARRY:
		return "판정 +%.2f초 · 재사용 −%d%%" % [PARRY_WINDOW_BONUS[s], roundi((1.0 - PARRY_COOLDOWN[s]) * 100.0)]
	var parts: Array[String] = ["위력 ×%.1f" % POWER[s], "재사용 −%d%%" % roundi((1.0 - COOLDOWN[s]) * 100.0),
		"공명 −%d%%" % roundi((1.0 - COST[s]) * 100.0)]
	if skill.kind in AREA_KINDS:
		parts.append("범위 ×%.2f" % AREA[s])
	if skill.kind in REACH_KINDS:
		parts.append("거리 ×%.2f" % AREA[s])
	if skill.kind in DURATION_KINDS or skill.kind in LINGER_KINDS:
		parts.append("지속 ×%.2f" % LASTING[s])
	if skill.kind == SkillData.Kind.TRAP:
		parts.append("속박 더 강하게")
	if skill.kind == SkillData.Kind.SLASH:
		parts.append("베기 +%d번" % s)
	return " · ".join(parts)


## 치유 스킬 단계의 효과 글
static func heal_text(stage: int) -> String:
	var h: Dictionary = HEAL_STAGES[clampi(stage, 0, MAX_STAGE)]
	var parts: Array[String] = []
	if float(h.instant) >= 1.0:
		parts.append("HP를 모두 회복")
	elif float(h.instant) > 0.0:
		parts.append("HP %d%% 바로 회복" % roundi(float(h.instant) * 100.0))
	if float(h.over_time) > 0.0:
		parts.append("%d초 동안 HP %d%% 서서히 회복" % [int(h.time), roundi(float(h.over_time) * 100.0)])
	if float(h.last_stand) > 0.0:
		parts.append("%d초 동안 쓰러질 피해를 한 번 HP 1로 버팀" % int(h.last_stand))
	return " · ".join(parts)
