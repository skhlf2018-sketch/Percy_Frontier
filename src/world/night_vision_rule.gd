class_name NightVisionRule
extends RefCounted
## 야간투시(사장님 결정: "밤 정글, 도시 야간투시 효과 부여")가 켜질지 정하는 규칙. 화면 없이 시험한다.
## - 밤의 「써디 정글」과 「포르스 시티」(바깥)에서만 켜진다. 다른 지역과 실내 구역(기계성·대피라미드)은 켜지 않는다:
##   기계성은 벽 빛줄·천장 등으로 따로 밝히고, 바깥 시각과 상관없이 늘 같은 빛이라 밤이 따로 없다.
## - 밤: 해가 져서 빛이 다 사라지는 19:15부터 해가 떠서 땅이 다시 밝아지는 5:45까지(DayNight의 해 높이 기준).
## - 설정 「야간투시 자동」(night_vision_auto)을 끄면 켜지지 않는다.
## 켜고 끌 때는 FADE_TIME초에 걸쳐 부드럽게 바뀐다(NightVision이 step()으로 세기를 옮긴다).

## 야간투시를 쓰는 지역(바깥 지역만)
const REGIONS: Array[StringName] = [RegionDB.JUNGLE, RegionDB.CITY]
## 켜지는 시각(해가 진 뒤 빛이 다 사라질 때)
const ON_HOUR := 19.25
## 꺼지는 시각(해가 뜬 뒤 땅이 다시 밝아질 때)
const OFF_HOUR := 5.75
## 꺼짐 → 켜짐(또는 반대)에 걸리는 시간(실제 초)
const FADE_TIME := 1.6


## 이 지역에서 야간투시를 쓰는지(실내 구역·다른 지역은 아니다)
static func applies_to(region_id: StringName) -> bool:
	return REGIONS.has(region_id)


## 이 시각이 야간투시가 필요한 어두운 밤인지(0..24시)
static func is_dark_hour(hour: float) -> bool:
	var h := fposmod(hour, 24.0)
	return h >= ON_HOUR or h < OFF_HOUR


## 지금 야간투시를 켜야 하는지
static func wanted(region_id: StringName, hour: float, auto_enabled: bool) -> bool:
	return auto_enabled and applies_to(region_id) and is_dark_hour(hour)


## 저격 조준경의 야간투시(사장님 「야간투시저격」, 본부장 기본값 — 사장님 확인 필요): 밤(19:15~5:45)에는 모든 지역에서,
## 어두운 감옥 세비에서는 늘 켜진다. 저격총 조준경의 기능이라 설정 「야간투시 자동」과 상관없다.
static func scope_wanted(region_id: StringName, hour: float) -> bool:
	return region_id == RegionDB.PRISON or is_dark_hour(hour)


## 세기(0..1)를 목표(켬 1, 끔 0) 쪽으로 delta초만큼 옮긴다.
static func step(amount: float, want_on: bool, delta: float) -> float:
	return move_toward(clampf(amount, 0.0, 1.0), 1.0 if want_on else 0.0, maxf(delta, 0.0) / FADE_TIME)
