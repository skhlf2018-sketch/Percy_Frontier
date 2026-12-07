class_name KarambitCombo
extends RefCounted
## 갈고리 단검(카람빗) 콤보(사장님 결정): 손가락 고리에 걸어 칼을 휙휙 돌리며 빠르게 찌르고,
## 칼을 쥔 주먹으로 치고, 어퍼컷으로 올려 쳐 마무리한다.
## 약공격을 이어 누르면 아래 다섯 단계를 차례로 낸다(마지막 뒤에는 처음으로). 강공격은 따로 「올려 베기」(어퍼컷)다.
## 값은 모두 무기 데이터(MeleeData)의 약공격 값에 곱하는 배율이다. 등급별 피해 배수는 WeaponItem이 따로 곱한다.

enum Move { STAB, STAB_BACK, HOOK, SPIN_FLURRY, UPPERCUT }


## 콤보 한 단계
class Step:
	var move: int = Move.STAB
	var name: String = ""
	## 한 번 맞힐 때의 피해 배율(light_damage에 곱한다)
	var damage: float = 1.0
	var stagger: float = 1.0
	var bleed: float = 1.0
	var reach: float = 1.0
	var radius: float = 1.0
	## 준비·회복 시간 배율(light_windup·light_recovery에 곱한다)
	var windup: float = 1.0
	var recovery: float = 1.0
	## 연타 수와 연타 사이 간격(초, 무기 속도로 나눈다)
	var hits: int = 1
	var gap: float = 0.0
	## 준비 동안 / 맞힌 뒤 칼을 고리로 돌리는 바퀴 수
	var spin_windup: float = 0.0
	var spin_recovery: float = 0.0
	## 강한 타격(넉백·멈칫 연출)과 띄우기(m/s)
	var heavy: bool = false
	var launch: float = 0.0
	## 밀어내는 속도(m/s). 찌르기는 거의 밀지 않아 콤보가 이어지는 동안 적이 사거리 안에 남는다.
	var knockback: float = 0.5
	## 맞혔을 때의 화면 흔들림·효과음
	var shake: float = 0.12
	var hit_sound: StringName = &"stab_hit"
	var hit_pitch: float = 1.0
	var swing_pitch: float = 1.0


const STEPS: Array[Dictionary] = [
	{"move": Move.STAB, "name": "찌르기", "damage": 1.0, "stagger": 1.0, "bleed": 1.0, "reach": 1.0, "radius": 0.8,
		"windup": 1.0, "recovery": 0.75, "shake": 0.1, "hit_sound": &"stab_hit", "swing_pitch": 1.35},
	{"move": Move.STAB_BACK, "name": "되찌르기", "damage": 1.0, "stagger": 1.0, "bleed": 1.0, "reach": 1.0, "radius": 0.8,
		"windup": 1.0, "recovery": 1.0, "spin_recovery": 1.0, "shake": 0.1, "hit_sound": &"stab_hit", "hit_pitch": 1.12,
		"swing_pitch": 1.45},
	{"move": Move.HOOK, "name": "주먹 훅", "damage": 0.9, "stagger": 2.0, "bleed": 0.2, "reach": 0.8, "radius": 1.3,
		"windup": 1.5, "recovery": 0.9, "shake": 0.2, "knockback": 1.2, "hit_sound": &"punch_hit", "swing_pitch": 0.8},
	{"move": Move.SPIN_FLURRY, "name": "회전 연타", "damage": 0.65, "stagger": 0.6, "bleed": 0.8, "reach": 1.05,
		"radius": 0.9, "windup": 2.5, "recovery": 0.9, "hits": 3, "gap": 0.07, "spin_windup": 1.0, "knockback": 0.2,
		"shake": 0.08, "hit_sound": &"stab_hit", "hit_pitch": 1.25, "swing_pitch": 1.6},
	{"move": Move.UPPERCUT, "name": "어퍼컷", "damage": 3.0, "stagger": 3.0, "bleed": 1.2, "reach": 1.0, "radius": 1.1,
		"windup": 1.8, "recovery": 2.2, "spin_recovery": 1.0, "heavy": true, "launch": 3.5, "knockback": 3.0, "shake": 0.38,
		"hit_sound": &"uppercut_hit", "swing_pitch": 0.75},
]

## 강공격(버튼을 눌러 모았다가): 낮게 웅크렸다 올려 베는 어퍼컷. 피해·경직·시간은 강공격 값을 그대로 쓴다.
const HEAVY: Dictionary = {"move": Move.UPPERCUT, "name": "올려 베기", "radius": 1.1, "spin_recovery": 1.0,
	"heavy": true, "launch": 4.0, "knockback": 4.0, "shake": 0.4, "hit_sound": &"uppercut_hit", "hit_pitch": 0.9, "swing_pitch": 0.7}

static var _steps: Array[Step] = []
static var _heavy: Step


static func count() -> int:
	return STEPS.size()


## i번째 단계(0부터). 범위를 넘으면 돌아간다.
static func step(i: int) -> Step:
	if _steps.is_empty():
		for d: Dictionary in STEPS:
			_steps.append(_make(d))
	return _steps[posmod(i, _steps.size())]


static func heavy() -> Step:
	if _heavy == null:
		_heavy = _make(HEAVY)
	return _heavy


static func _make(d: Dictionary) -> Step:
	var s := Step.new()
	for key: String in d:
		s.set(key, d[key])
	return s
