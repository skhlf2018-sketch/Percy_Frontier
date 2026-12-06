extends TestCase
## 퀴즈 문제 만들기(MathQuiz)와 퀴즈 한 번(QuizSession): 화면 없이 규칙을 확인한다.
## 정답 1개, 서로 다른 오답 2개, 음수·소수 없음, 난이도(습힝킁승: 한 자리 덧셈·뺄셈 / 스핑크스: 단계별).


func _check_problem(p: MathQuiz.Problem, label: String) -> void:
	assert_eq(p.choices.size(), 3, "%s: 보기 셋" % label)
	assert_eq(p.choices[p.answer_index], p.answer, "%s: 정답 자리" % label)
	assert_eq(p.answer, MathQuiz.solve(p.op, p.a, p.b), "%s: 정답 계산" % label)
	var seen := {}
	var correct := 0
	for c in p.choices:
		assert_ge(c, 0, "%s: 음수 없음 %s" % [label, p.text()])
		assert_false(seen.has(c), "%s: 보기가 서로 다르다 %s %s" % [label, p.text(), str(p.choices)])
		seen[c] = true
		if c == p.answer:
			correct += 1
	assert_eq(correct, 1, "%s: 정답은 하나" % label)
	assert_ge(p.a, 0)
	assert_ge(p.b, 0)


func test_easy_is_single_digit_add_sub() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 400:
		var p := MathQuiz.make(MathQuiz.Level.EASY, rng)
		_check_problem(p, "쉬움")
		assert_true(p.op == MathQuiz.Op.ADD or p.op == MathQuiz.Op.SUB, "덧셈·뺄셈만")
		assert_true(p.a >= 1 and p.a <= 9 and p.b >= 1 and p.b <= 9, "한 자리 수: %s" % p.text())


func test_boss_difficulty_grows_by_phase() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var ops_seen := {1: {}, 2: {}, 3: {}}
	for phase in [1, 2, 3]:
		for i in 400:
			var p := MathQuiz.make(MathQuiz.Level.BOSS, rng, phase)
			_check_problem(p, "보스 %d단계" % phase)
			ops_seen[phase][p.op] = true
			match p.op:
				MathQuiz.Op.ADD:
					assert_true(p.a >= 10 and p.b >= 10 and p.answer <= 99, "두 자리 덧셈: %s" % p.text())
				MathQuiz.Op.SUB:
					assert_true(p.a >= 10 and p.b >= 10 and p.answer >= 1, "두 자리 뺄셈: %s" % p.text())
				MathQuiz.Op.MUL:
					assert_true(p.a >= 2 and p.a <= 9 and p.b >= 2 and p.b <= 9, "구구단: %s" % p.text())
				MathQuiz.Op.DIV:
					assert_eq(p.a % p.b, 0, "나머지 없는 나눗셈: %s" % p.text())
					assert_true(p.answer >= 2 and p.answer <= 9 and p.b >= 2 and p.b <= 9, "몫과 나누는 수는 2~9: %s" % p.text())
	assert_eq(ops_seen[1].keys().size(), 2, "1단계는 덧셈·뺄셈")
	assert_false(ops_seen[1].has(MathQuiz.Op.MUL))
	assert_true(ops_seen[2].has(MathQuiz.Op.MUL), "2단계부터 곱셈")
	assert_false(ops_seen[2].has(MathQuiz.Op.DIV))
	assert_true(ops_seen[3].has(MathQuiz.Op.DIV), "3단계부터 나눗셈")


func test_answer_position_varies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var spots := {}
	for i in 60:
		spots[MathQuiz.make(MathQuiz.Level.BOSS, rng, 3).answer_index] = true
	assert_eq(spots.size(), 3, "정답 자리가 한곳에 몰리지 않는다")


func test_small_answers_still_get_two_distinct_wrong_choices() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var p := MathQuiz.Problem.new()
	p.op = MathQuiz.Op.SUB
	p.a = 2
	p.b = 1
	p.answer = 1
	var wrong := MathQuiz.distractors(p, MathQuiz.Level.EASY, rng)
	assert_eq(wrong.size(), 2)
	assert_ne(wrong[0], wrong[1])
	for w in wrong:
		assert_ge(w, 0)
		assert_ne(w, 1)


func test_session_correct_wrong_timeout_cancel() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var p := MathQuiz.make(MathQuiz.Level.EASY, rng)
	var got: Array[int] = []
	var s := QuizSession.create(p, 10.0, "시험")
	s.resolved.connect(func(q: QuizSession) -> void: got.append(q.outcome))
	assert_true(s.is_open())
	assert_true(s.answer(p.answer_index))
	assert_eq(s.outcome, QuizSession.Outcome.CORRECT)
	assert_false(s.answer((p.answer_index + 1) % 3), "한 번 답하면 끝")
	var w := QuizSession.create(p, 10.0, "시험")
	w.answer((p.answer_index + 1) % 3)
	assert_eq(w.outcome, QuizSession.Outcome.WRONG)
	var t := QuizSession.create(p, 2.0, "시험")
	t.tick(1.0)
	assert_true(t.is_open())
	assert_near(t.time_ratio(), 0.5)
	t.tick(1.1)
	assert_eq(t.outcome, QuizSession.Outcome.TIMEOUT)
	assert_eq(t.chosen, -1)
	var c := QuizSession.create(p, 10.0, "시험")
	c.cancel()
	assert_eq(c.outcome, QuizSession.Outcome.CANCELLED)
	assert_false(c.answer(0))
	assert_eq(got, [QuizSession.Outcome.CORRECT] as Array[int], "결과 신호는 한 번만")


## 보기는 "1. 답", "2. 답", "3. 답"처럼 번호와 점으로 보인다(스핑크스·습힝킁승 같은 창).
func test_choice_labels_use_number_and_dot() -> void:
	assert_eq(MathQuiz.choice_label(0, 42), "1. 42")
	assert_eq(MathQuiz.choice_label(2, 7), "3. 7")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var p := MathQuiz.make(MathQuiz.Level.BOSS, rng, 2)
	for i in 3:
		assert_eq(p.choice_text(i), "%d. %d" % [i + 1, p.choices[i]])
	var panel := QuizPanel.new()
	runner.add_child(panel)
	var s := QuizSession.create(p, 10.0, "퀴즈타임!")
	panel.show_quiz(s, null)
	for i in 3:
		assert_eq(panel._buttons[i].text, "%d. %d" % [i + 1, p.choices[i]], "화면 보기 %d" % (i + 1))
	s.cancel()
	panel.queue_free()
