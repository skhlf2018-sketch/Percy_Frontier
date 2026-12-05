class_name QuizSession
extends RefCounted
## 한 플레이어에게 낸 퀴즈 한 번(문제, 제한 시간, 결과). 화면 없이 시험할 수 있다.
## 낸 쪽(습힝킁승·스핑크스)은 resolved 신호로 결과를 받아 상과 벌을 준다.
## 제한 시간은 게임 속도와 무관한 실제 시간으로 잰다(퀴즈 동안 게임이 느려져도 10초는 10초).

signal resolved(session: QuizSession)

enum Outcome { PENDING, CORRECT, WRONG, TIMEOUT, CANCELLED }

var problem: MathQuiz.Problem
var title: String = "퀴즈"
var time_limit: float = 10.0
var time_left: float = 10.0
var outcome: int = Outcome.PENDING
## 고른 보기(시간이 다 됐거나 취소됐으면 -1)
var chosen: int = -1
## 문제를 낸 몬스터(약한 참조)
var _asker: WeakRef = null


static func create(p: MathQuiz.Problem, limit: float, quiz_title: String, asker: Object = null) -> QuizSession:
	var q := QuizSession.new()
	q.problem = p
	q.time_limit = maxf(limit, 0.5)
	q.time_left = q.time_limit
	q.title = quiz_title
	q._asker = weakref(asker) if asker else null
	return q


func asker() -> Object:
	return _asker.get_ref() if _asker else null


func is_open() -> bool:
	return outcome == Outcome.PENDING


func is_correct() -> bool:
	return outcome == Outcome.CORRECT


## 보기를 고른다(0..2). 이번 선택으로 퀴즈가 끝났으면 true(이미 끝났거나 범위 밖이면 false).
func answer(index: int) -> bool:
	if not is_open() or index < 0 or index >= problem.choices.size():
		return false
	chosen = index
	_finish(Outcome.CORRECT if problem.is_correct(index) else Outcome.WRONG)
	return true


## 실제 경과 시간(초)만큼 줄인다. 다 되면 시간 초과로 끝난다.
func tick(real_delta: float) -> void:
	if not is_open():
		return
	time_left = maxf(0.0, time_left - real_delta)
	if time_left <= 0.0:
		_finish(Outcome.TIMEOUT)


## 낸 쪽이 쓰러지거나 플레이어가 쓰러지면 상도 벌도 없이 닫는다.
func cancel() -> void:
	if is_open():
		_finish(Outcome.CANCELLED)


func time_ratio() -> float:
	return clampf(time_left / time_limit, 0.0, 1.0)


func _finish(result: int) -> void:
	outcome = result
	resolved.emit(self)
