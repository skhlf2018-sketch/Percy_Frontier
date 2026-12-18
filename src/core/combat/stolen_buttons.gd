class_name StolenButtons
extends RefCounted
## 8지역 보스 「오류」(이름은 임시)가 훔쳐 가는 버튼(사장님 결정). 화면 없이 시험한다(규칙만 맡고, 알림은 부르는 쪽이 띄운다).
##  - 훔칠 수 있는 것은 덜 중요한 것만: 총 쏘기·정조준(조준경)·가방 열기(STEALABLE).
##  - 진짜 중요한 것은 절대 못 훔친다: 움직이기·달리기·점프·웅크리기·구르기·ESC(일시정지)·근접 공격(빠른 근접 포함)·
##    상호작용·무기 바꾸기·스킬·재장전 등 STEALABLE에 없는 것은 모두(NEVER는 시험·설명용 목록).
##    총 쏘기를 뺏겨도 근접 무기 휘두르기(같은 왼쪽 버튼)와 빠른 근접은 늘 된다 — 싸울 방법이 늘 남는다.
##  - 훔친 버튼은 정해진 시간(초)이 지나면 저절로 돌아온다(tick). 싸움이 끝나거나 처음으로 돌아가면 모두 돌아온다(clear).
##  - ESC(일시정지 메뉴): 사장님 확정 — "ESC 메뉴에서는 전부 되고, 게임으로 돌아오면 다시 막힌다"(RESUME_KEEPS_STEAL = true).
##      true(확정): ESC 메뉴가 열려 있는 동안은 막힌 버튼이 전부 되고, 게임으로 돌아가면 남은 시간만큼 다시 막힌다
##                  (메뉴가 열린 동안은 게임이 멈춰 남은 시간도 줄지 않는다).
##      false(쓰지 않음, 남겨 둔 다른 방식): ESC를 누르면 막힌 버튼이 모두 풀린 채로 계속되고, 보스가 다음에 훔칠 때 다시 막힌다.

## 사장님 확정: true. false는 남겨 둔 다른 방식("ESC를 누르면 풀린 채로 계속")이다.
const RESUME_KEEPS_STEAL := true

const SHOOT := &"shoot"
const AIM := &"aim"
const BAG := &"bag"
## 훔칠 수 있는 버튼(덜 중요한 것만): 버튼 → 이름
const STEALABLE := {SHOOT: "총 쏘기", AIM: "정조준(조준경)", BAG: "가방 열기"}
## 절대 못 훔치는 버튼(진짜 중요한 것). STEALABLE에 없는 것은 이 목록에 없어도 모두 못 훔친다.
const NEVER: Array[StringName] = [&"move", &"sprint", &"jump", &"crouch", &"dodge", &"pause", &"melee", &"melee_quick",
	&"block", &"interact", &"weapon_swap", &"skill", &"reload", &"heal"]
## 게임 입력 이름(project.godot의 input) → 막히는 버튼. 여기 없는 입력은 절대 막히지 않는다.
## 가방은 공명 장치 창(Tab·M·J가 모두 같은 창을 열고 그 안에 가방 탭이 있다)을 여는 세 키를 함께 막는다.
const ACTIONS := {&"fire": SHOOT, &"aim": AIM, &"status_window": BAG, &"map": BAG, &"journal": BAG}

## 버튼 → 남은 시간(초)
var _left: Dictionary = {}
## ESC 메뉴가 열려 있는지(열린 동안은 막힌 버튼이 전부 된다)
var menu_open: bool = false
## 이 개체가 쓰는 ESC 방식(시험에서 두 방식을 모두 본다). 보통은 RESUME_KEEPS_STEAL.
var resume_keeps: bool = RESUME_KEEPS_STEAL
## 훔쳐 간 횟수·ESC로 되찾은 횟수(시험용)
var steals: int = 0
var menu_restores: int = 0


static func can_steal(button: StringName) -> bool:
	return STEALABLE.has(button)


static func button_name(button: StringName) -> String:
	return String(STEALABLE.get(button, String(button)))


## 게임 입력 이름이 막힐 수 있는 버튼이면 그 버튼, 아니면 &""
static func button_of_action(action: StringName) -> StringName:
	return ACTIONS.get(action, &"")


## 버튼을 seconds초 동안 훔친다. 훔칠 수 없는 버튼(진짜 중요한 것)이면 false. 이미 훔쳤으면 남은 시간을 더 긴 쪽으로 늘린다.
func steal(button: StringName, seconds: float) -> bool:
	if not can_steal(button) or seconds <= 0.0:
		return false
	_left[button] = maxf(float(_left.get(button, 0.0)), seconds)
	steals += 1
	return true


## 지금 이 버튼이 막혀 있는지(ESC 메뉴가 열린 동안은 늘 false)
func is_blocked(button: StringName) -> bool:
	if menu_open:
		return false
	return float(_left.get(button, 0.0)) > 0.0


## 게임 입력 이름으로 묻는다(fire·aim·status_window·map·journal 말고는 늘 false)
func is_action_blocked(action: StringName) -> bool:
	var b := button_of_action(action)
	return b != &"" and is_blocked(b)


## 훔쳐 간 채인지(ESC 메뉴와 상관없이)
func is_stolen(button: StringName) -> bool:
	return float(_left.get(button, 0.0)) > 0.0


func time_left(button: StringName) -> float:
	return maxf(float(_left.get(button, 0.0)), 0.0)


## 훔쳐 간 버튼들(이름 차례)
func stolen() -> Array[StringName]:
	var out: Array[StringName] = []
	for b: StringName in STEALABLE:
		if is_stolen(b):
			out.append(b)
	return out


## 아직 훔치지 않은 버튼들
func free_buttons() -> Array[StringName]:
	var out: Array[StringName] = []
	for b: StringName in STEALABLE:
		if not is_stolen(b):
			out.append(b)
	return out


## 게임이 돌아가는 동안 부른다(게임이 멈춘 동안 — ESC 메뉴 — 에는 불리지 않는다). 시간이 다 된 버튼을 돌려주고 그 목록을 준다.
## 메뉴가 열려 있었다면 게임으로 돌아온 것이므로 메뉴 표시를 끈다(RESUME_KEEPS_STEAL이면 여기서부터 다시 막힌다).
func tick(delta: float) -> Array[StringName]:
	if menu_open:
		menu_open = false
	var back: Array[StringName] = []
	for b: StringName in _left.keys():
		var t := float(_left[b]) - delta
		if t <= 0.0:
			_left.erase(b)
			back.append(b)
		else:
			_left[b] = t
	return back


## ESC(일시정지 메뉴)를 열었다. 막힌 버튼이 무조건 다시 된다. 되찾은 버튼 목록을 준다.
##  - resume_keeps(true): 메뉴가 열린 동안만 된다(돌아가면 남은 시간만큼 다시 막힌다).
##  - resume_keeps(false): 모두 풀어 버린다(다음에 훔칠 때까지 계속 된다).
func on_menu_opened() -> Array[StringName]:
	var was := stolen()
	menu_open = true
	if not was.is_empty():
		menu_restores += 1
	if not resume_keeps:
		_left.clear()
	return was


## 게임으로 돌아왔다. 메뉴가 모두 닫힌 바로 그때 Game이 부른다(MenuLayer.resumed) — 다음 물리 프레임(tick)을 기다리면
## 그 사이 한 프레임 동안 막힌 버튼이 되는 틈이 생긴다. tick이 처음 불릴 때도 같은 일을 한다(다른 길로 멈춤이 풀렸을 때를 위해).
func on_menu_closed() -> void:
	menu_open = false


## 모두 돌려준다(싸움이 끝나거나 처음으로 돌아갈 때, 쓰러졌을 때)
func clear() -> Array[StringName]:
	var was := stolen()
	_left.clear()
	return was


## 막힌 버튼을 눌렀을 때 보여 줄 글(남은 시간 포함)
func blocked_text(button: StringName) -> String:
	var esc := "ESC 메뉴가 열린 동안은 된다" if resume_keeps else "ESC를 누르면 되찾는다"
	return "「%s」 버튼을 오류가 훔쳐 갔다 — %d초 뒤 돌아온다(%s)" % [button_name(button), ceili(time_left(button)), esc]
