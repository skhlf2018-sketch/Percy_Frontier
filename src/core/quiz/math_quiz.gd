class_name MathQuiz
extends RefCounted
## 수학 퀴즈 문제 만들기(습힝킁승의 쉬운 퀴즈, 세디아 보스 스핑크스의 스킬 「퀴즈타임」). 화면 없이 시험할 수 있다.
## 규칙: 보기는 셋, 정답은 하나, 오답 둘은 정답과도 서로도 다르다. 문제·답·보기는 모두 0 이상의 정수(음수·소수 없음).
## 난이도(사장님 기준 "적당히, 너무 어렵지 않게", 초등 고학년):
##  - EASY(습힝킁승): 한 자리 덧셈·뺄셈(3 + 1, 8 - 5)
##  - BOSS(스핑크스): 두 자리 덧셈·뺄셈(합은 99 이하), 구구단 곱셈(2~9단), 나머지 없는 나눗셈(몫 2~9).
##    단계가 오를수록 종류가 늘어난다: 1단계 덧셈·뺄셈 → 2단계 곱셈 추가 → 3단계 나눗셈 추가.

enum Level { EASY, BOSS }
enum Op { ADD, SUB, MUL, DIV }

const CHOICES := 3
const SIGNS := {Op.ADD: "+", Op.SUB: "-", Op.MUL: "×", Op.DIV: "÷"}


## 문제 하나
class Problem:
	var a: int = 0
	var b: int = 0
	var op: int = Op.ADD
	var answer: int = 0
	## 보기 셋(화면 순서). choices[answer_index]가 정답이다.
	var choices: Array[int] = []
	var answer_index: int = 0

	func text() -> String:
		return "%d %s %d = ?" % [a, MathQuiz.SIGNS[op], b]

	func is_correct(index: int) -> bool:
		return index == answer_index

	## 화면에 보일 보기 글(번호와 점): "1. 42"
	func choice_text(index: int) -> String:
		return MathQuiz.choice_label(index, choices[index]) if index >= 0 and index < choices.size() else ""


## 보기 표기(사장님 결정): 번호와 점, 그리고 답. 0번 보기 → "1. 42"
static func choice_label(index: int, value: int) -> String:
	return "%d. %d" % [index + 1, value]


## 단계에 따라 낼 수 있는 연산(EASY는 단계와 상관없이 덧셈·뺄셈)
static func ops_for(level: int, phase: int = 1) -> Array[int]:
	var out: Array[int] = [Op.ADD, Op.SUB]
	if level == Level.BOSS and phase >= 2:
		out.append(Op.MUL)
	if level == Level.BOSS and phase >= 3:
		out.append(Op.DIV)
	return out


## 문제를 만든다. phase: 스핑크스의 전투 단계(1~3)
static func make(level: int, rng: RandomNumberGenerator, phase: int = 1) -> Problem:
	var ops := ops_for(level, phase)
	var op: int = ops[rng.randi() % ops.size()]
	return make_op(level, op, rng)


## 연산을 정해 문제를 만든다.
static func make_op(level: int, op: int, rng: RandomNumberGenerator) -> Problem:
	var p := Problem.new()
	p.op = op
	if level == Level.EASY:
		match op:
			Op.SUB:
				p.a = rng.randi_range(2, 9)
				p.b = rng.randi_range(1, p.a - 1)
			_:
				p.op = Op.ADD
				p.a = rng.randi_range(1, 9)
				p.b = rng.randi_range(1, 9)
	else:
		match op:
			Op.ADD:
				p.a = rng.randi_range(11, 79)
				p.b = rng.randi_range(10, 99 - p.a)
			Op.SUB:
				p.a = rng.randi_range(21, 99)
				p.b = rng.randi_range(10, p.a - 5)
			Op.MUL:
				p.a = rng.randi_range(2, 9)
				p.b = rng.randi_range(2, 9)
			Op.DIV:
				var q := rng.randi_range(2, 9)
				p.b = rng.randi_range(2, 9)
				p.a = p.b * q
	p.answer = solve(p.op, p.a, p.b)
	var wrong := distractors(p, level, rng)
	var all: Array[int] = [p.answer, wrong[0], wrong[1]]
	# 보기 순서를 섞는다(정답 자리가 고르게 나오게).
	for i in range(all.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := all[i]
		all[i] = all[j]
		all[j] = t
	p.choices = all
	p.answer_index = all.find(p.answer)
	return p


static func solve(op: int, a: int, b: int) -> int:
	match op:
		Op.ADD:
			return a + b
		Op.SUB:
			return a - b
		Op.MUL:
			return a * b
		Op.DIV:
			return a / b if b != 0 else 0
	return 0


## 그럴듯한 오답 둘: 받아올림을 잊은 값(±10), 곱셈표의 이웃 칸(±a, ±b), 하나 차이(±1, ±2).
## 0 이상이고 정답과도 서로도 다르다.
static func distractors(p: Problem, level: int, rng: RandomNumberGenerator) -> Array[int]:
	var pool: Array[int] = []
	match p.op:
		Op.ADD, Op.SUB:
			if level == Level.EASY:
				pool.assign([1, -1, 2, -2])
			else:
				pool.assign([10, -10, 1, -1, 2, -2, 11, -9])
		Op.MUL:
			pool.assign([p.a, -p.a, p.b, -p.b, 1, -1, 2])
		Op.DIV:
			pool.assign([1, -1, 2, -2, 3])
	# 섞은 뒤 앞에서부터 쓸 수 있는 값을 고른다.
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := pool[i]
		pool[i] = pool[j]
		pool[j] = t
	var out: Array[int] = []
	for d in pool:
		var v := p.answer + d
		if v >= 0 and v != p.answer and not out.has(v):
			out.append(v)
		if out.size() >= CHOICES - 1:
			return out
	# 모자라면 정답 위쪽 수로 채운다(0 근처의 작은 답).
	var k := 1
	while out.size() < CHOICES - 1:
		var v := p.answer + k
		if v != p.answer and not out.has(v):
			out.append(v)
		k += 1
	return out
