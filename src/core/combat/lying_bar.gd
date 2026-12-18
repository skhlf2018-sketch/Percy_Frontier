class_name LyingBar
extends RefCounted
## 8지역 보스 「오류」(이름은 임시)의 거짓말하는 체력바(사장님 결정: "체력바가 거짓말을 한다"). 화면 없이 시험한다.
## 보이는 수치만 틀리고 실제 체력은 정직하게 깎인다(보스의 hp는 그대로). 시간 t(싸움이 시작된 뒤 초)와 진짜 비율로만 정한다.
## 거짓말은 PERIOD초마다 바뀐다(깜빡이지 않는다 — 한 구간 안에서는 천천히 움직이거나 멈춰 있다):
##  0 부풀리기: 진짜보다 INFLATE만큼 많게(가득 차 보인다)
##  1 거꾸로: 때릴수록 차오른다(1 - 진짜)
##  2 멈춤: 99%에서 꿈쩍도 안 한다
##  3 출렁임: 천천히(WAVE_PERIOD초) 오르내린다
## 무엇이 진짜인지 알아챌 단서(공정하게):
##  - 정직한 순간: 거짓말 구간이 바뀔 때마다 맨 앞 TRUTH_TIME초는 진짜를 보여 준다. 그동안은 보스 이름도 깨지지 않고(「오류」),
##    체력바 안내 줄에 「정직」이라고 뜬다. 거짓말하는 동안은 이름이 깨져 보인다(「오#류」).
##  - 단계(페이즈) 문턱은 진짜 체력으로 넘어간다(50%) — 단계 알림은 거짓말하지 않는다.
##  - 보스 몸 둘레의 깨진 조각(SHARDS개)이 진짜 체력만큼만 남는다(조각 하나 = 체력 1/SHARDS) — ErrorBoss가 보여 준다.

const PERIOD := 8.0
const TRUTH_TIME := 2.0
const MODES := 4
const INFLATE := 0.3
const FROZEN := 0.99
const WAVE_PERIOD := 4.0
## 거짓말이라도 빈 체력바(0)는 보이지 않는다(살아 있는데 비어 보이면 헷갈린다 — "거의 다 됐다"까지만)
const MIN_SHOWN := 0.03
const SHARDS := 12


## 구간 번호
static func cycle_of(t: float) -> int:
	return int(floor(maxf(t, 0.0) / PERIOD))


## 지금 거짓말 방식(0..MODES-1). 구간마다 차례로 바뀐다.
static func mode_at(t: float) -> int:
	return cycle_of(t) % MODES


## 지금이 정직한 순간인지(구간 맨 앞 TRUTH_TIME초)
static func is_truthful(t: float) -> bool:
	return fmod(maxf(t, 0.0), PERIOD) < TRUTH_TIME


## 체력바에 보이는 비율. 진짜가 0이면(쓰러짐) 0을 보여 준다.
static func shown_ratio(true_ratio: float, t: float) -> float:
	var r := clampf(true_ratio, 0.0, 1.0)
	if r <= 0.0:
		return 0.0
	if is_truthful(t):
		return r
	var v := r
	match mode_at(t):
		0:
			v = r + INFLATE
		1:
			v = 1.0 - r
		2:
			v = FROZEN
		3:
			v = 0.55 + 0.35 * sin(TAU * maxf(t, 0.0) / WAVE_PERIOD)
	return clampf(v, MIN_SHOWN, 1.0)


## 거짓말하는 방식의 이름(안내 줄)
static func mode_name(t: float) -> String:
	if is_truthful(t):
		return "정직"
	return ["부풀림", "거꾸로", "멈춤", "출렁임"][mode_at(t)]


## 보스 이름: 정직한 순간에는 그대로, 거짓말하는 동안은 가운데에 깨진 글자를 끼운다.
static func shown_name(real_name: String, t: float) -> String:
	if is_truthful(t) or real_name.length() < 2:
		return real_name
	var cut := int(real_name.length() / 2.0)
	return real_name.substr(0, cut) + "#" + real_name.substr(cut)


## 진짜 체력만큼 남는 몸 둘레 조각 수(올림: 조금이라도 남으면 한 조각은 남는다)
static func shards_left(true_ratio: float) -> int:
	if true_ratio <= 0.0:
		return 0
	return clampi(ceili(true_ratio * SHARDS - 0.0001), 1, SHARDS)
