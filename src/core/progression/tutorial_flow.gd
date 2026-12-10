class_name TutorialFlow
extends RefCounted
## 처음 시작할 때 나오는 조작 튜토리얼의 진행 규칙(사장님 결정: 보스 「늪턱 구렁」 전에 구르기 등을 배운다).
## 화면과 상관없는 순수 로직이다. 화면 쪽(TutorialGuide)이 게임에서 일어난 일을 사건(event)으로 넣으면,
## 지금 단계가 바라는 사건이 모두 모였을 때 다음 단계로 넘어간다. 글만 읽고 넘기는 단계는 없다(직접 해 봐야 넘어간다).
## 사건 이름과 양:
##   move(걸은 m) · look(둘러본 각도, 라디안) · sprint(달린 m) · jump(번) · dodge(번) · evade(연습 적의 공격을 구르기로 피한 번)
##   gun_hit(총으로 맞힌 번) · aim_hit(정조준한 채 맞힌 번) · reload(번) · melee_hit(근접 무기로 맞힌 번) · block(막은 번)
##   parry(패리로 받아친 번) · heal(치유 스킬을 쓴 번) · pickup(주운 번) · device(공명 장치를 연 번)

signal step_passed(index: int)
signal finished(skipped: bool)

## 저장에 남는 상태(GameState.tutorial)
const PENDING := &"pending"
const DONE := &"done"
const SKIPPED := &"skipped"

## 건너뛰기 키를 이만큼(초) 누르고 있으면 건너뛴다.
const SKIP_HOLD := 1.5

## 단계 목록. need: 사건 → 필요한 양. text: 할 일(쉬운 말, 11살이 읽는다). keys: 보여 줄 키(입력 동작 이름, 또는 그대로 쓰는 글).
## 줄은 \n으로 직접 나눈다(한글은 자동 줄바꿈이 낱말 가운데서 끊길 수 있다).
## dummy: 연습 허수아비가 필요한지와 그 공격 모양(&"" 없음, &"idle" 서 있기만, &"heavy" 빨간 ▲ 공격, &"light" 노란 ◇ 공격).
## {parry}·{heal}처럼 중괄호로 쓴 자리는 화면이 실제 이름으로 바꾼다.
const STEPS: Array[Dictionary] = [
	{"id": &"move", "need": {&"move": 5.0, &"look": 1.2}, "dummy": &"",
		"text": "걸어 보고, 마우스로 주위를 둘러봐요.",
		"keys": [&"move_forward", &"move_left", &"move_back", &"move_right", "마우스"]},
	{"id": &"sprint", "need": {&"sprint": 10.0}, "dummy": &"",
		"text": "누른 채로 앞으로 가면 달려요. 달려 봐요!",
		"keys": [&"sprint", &"move_forward"]},
	{"id": &"jump", "need": {&"jump": 2.0}, "dummy": &"",
		"text": "점프해 봐요.",
		"keys": [&"jump"]},
	{"id": &"dodge", "need": {&"dodge": 2.0}, "dummy": &"",
		"text": "구르기! 구르는 동안은 잠깐 무적이에요.\n굴러 봐요.",
		"keys": [&"dodge", "이동 키와 함께"]},
	{"id": &"evade", "need": {&"evade": 2.0}, "dummy": &"heavy",
		"text": "허수아비 가까이 가요.\n빨간 ▲가 뜨면 뒤나 옆으로 굴러서 피해요!",
		"keys": [&"dodge"]},
	{"id": &"shoot", "need": {&"gun_hit": 3.0}, "dummy": &"idle",
		"text": "총을 들고 허수아비를 쏴서 맞혀요.",
		"keys": [&"weapon_1", &"fire"]},
	{"id": &"aim", "need": {&"aim_hit": 2.0}, "dummy": &"idle",
		"text": "누른 채 쏘면 정조준!\n흰 조준선 대신 총의 조준기로 겨눠요.",
		"keys": [&"aim", &"fire"]},
	{"id": &"reload", "need": {&"reload": 1.0}, "dummy": &"",
		"text": "총알을 다시 채워요. 재장전!",
		"keys": [&"reload"]},
	{"id": &"melee", "need": {&"melee_hit": 2.0}, "dummy": &"idle",
		"text": "근접 무기로 바꿔서 허수아비를 베요.",
		"keys": [&"weapon_3", &"fire"]},
	{"id": &"block", "need": {&"block": 1.0}, "dummy": &"light",
		"text": "근접 무기를 든 채 누르고 있으면 막기!\n허수아비의 공격을 막아요.",
		"keys": [&"weapon_3", &"aim"]},
	{"id": &"parry", "need": {&"parry": 1.0}, "dummy": &"light",
		"text": "노란 ◇가 뜨면 조금 기다렸다가, 맞기 바로 전에 패리!\n나는 안 다치고 상대가 조금 다쳐요. (보스에게는 안 통해요)",
		"keys": ["{parry}"]},
	{"id": &"heal", "need": {&"heal": 1.0}, "dummy": &"",
		"text": "다쳤어요! 치유 스킬 「{heal}」을 써요.\n공명 장치가 몸을 낫게 해요.",
		"keys": [&"consumable_1"]},
	{"id": &"loot", "need": {&"pickup": 1.0}, "dummy": &"",
		"text": "앞에 떨어진 은화를 주워요. 가까이 가면 저절로 주워요.",
		"keys": [&"move_forward"]},
	{"id": &"device", "need": {&"device": 1.0}, "dummy": &"",
		"text": "공명 장치를 열어 봐요. 상태·가방·스킬이 있어요.\n주운 무기는 가방에서 바꿔 들어요.",
		"keys": [&"status_window"]},
]

## 끝났을 때 보여 주는 마무리 한 줄
const FINISH_TEXT := "다 배웠어요! 보스는 아주 세요. 빨간 ▲가 보이면 굴러요!"

## 지금 단계(STEPS의 번호). STEPS.size()면 다 끝났다.
var index: int = 0
## 지금 단계에서 모은 사건의 양
var progress: Dictionary = {}
var is_finished: bool = false
var was_skipped: bool = false
## 건너뛰기 키를 누르고 있는 시간
var skip_hold: float = 0.0


static func step_count() -> int:
	return STEPS.size()


## start_index 단계부터 시작한다(저장에서 이어 할 때).
func start(start_index: int = 0) -> void:
	index = clampi(start_index, 0, STEPS.size() - 1)
	progress = {}
	is_finished = false
	was_skipped = false
	skip_hold = 0.0


func is_active() -> bool:
	return not is_finished


## 지금 단계(끝났으면 빈 사전)
func current() -> Dictionary:
	return STEPS[index] if not is_finished and index < STEPS.size() else {}


func current_id() -> StringName:
	var s := current()
	return s.get("id", &"") as StringName


## 지금 단계가 바라는 연습 허수아비의 모양(&"" 없음)
func current_dummy() -> StringName:
	var s := current()
	return s.get("dummy", &"") as StringName


## 사건을 넣는다. 지금 단계가 바라는 사건이 아니면 무시한다. 이 사건으로 단계를 통과했으면 true.
func feed(event: StringName, amount: float = 1.0) -> bool:
	if is_finished or amount <= 0.0:
		return false
	var need: Dictionary = current().get("need", {})
	if not need.has(event):
		return false
	progress[event] = minf(float(progress.get(event, 0.0)) + amount, float(need[event]))
	if not _met(need):
		return false
	var passed := index
	index += 1
	progress = {}
	step_passed.emit(passed)
	if index >= STEPS.size():
		is_finished = true
		finished.emit(false)
	return true


func _met(need: Dictionary) -> bool:
	for k in need:
		if float(progress.get(k, 0.0)) < float(need[k]):
			return false
	return true


## 지금 단계를 얼마나 했는지(0~1). 바라는 사건이 여럿이면 평균.
func step_ratio() -> float:
	var need: Dictionary = current().get("need", {})
	if need.is_empty():
		return 1.0 if is_finished else 0.0
	var sum := 0.0
	for k in need:
		sum += clampf(float(progress.get(k, 0.0)) / maxf(float(need[k]), 0.001), 0.0, 1.0)
	return sum / float(need.size())


## 횟수로 세는 단계면 "1/2" 같은 글(한 번이면 되거나 거리·각도로 세면 빈 글)
func count_text() -> String:
	var need: Dictionary = current().get("need", {})
	if need.size() != 1:
		return ""
	var k: StringName = need.keys()[0]
	if k in [&"move", &"look", &"sprint"] or float(need[k]) <= 1.0:
		return ""
	return "%d/%d" % [int(progress.get(k, 0.0)), int(need[k])]


## 화면에 보일 진행(예: "3 / 14"). 지금 단계 번호는 1부터.
func progress_text() -> String:
	return "%d / %d" % [mini(index + 1, STEPS.size()), STEPS.size()]


## 건너뛴다.
func skip() -> void:
	if is_finished:
		return
	is_finished = true
	was_skipped = true
	finished.emit(true)


## 건너뛰기 키를 누르고 있는지 매 프레임 알린다. 오래 누르면 건너뛴다(건너뛰었으면 true).
## 손을 떼면 처음부터 다시 센다.
func hold_skip(pressed: bool, delta: float) -> bool:
	if is_finished:
		return false
	skip_hold = skip_hold + delta if pressed else 0.0
	if skip_hold >= SKIP_HOLD:
		skip()
		return true
	return false


func skip_ratio() -> float:
	return clampf(skip_hold / SKIP_HOLD, 0.0, 1.0)


## 저장에 남길 상태
func saved_state() -> StringName:
	if not is_finished:
		return PENDING
	return SKIPPED if was_skipped else DONE


## 저장된 상태로 이번에 튜토리얼을 보여 줄지. 비어 있으면(튜토리얼이 생기기 전의 옛 저장) 보여 주지 않는다.
static func should_run(saved: StringName) -> bool:
	return saved == PENDING
