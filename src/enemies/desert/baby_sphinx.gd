class_name BabySphinx
extends Enemy
## 습힝킁승(아기 스핑크스): 싸우는 중에 아주 쉬운 퀴즈(한 자리 덧셈·뺄셈)를 낸다.
## - 처음 마주치면 곧 한 문제, 그 뒤로는 싸우는 동안 20초마다 한 문제. 제한 시간 8초.
## - 맞히면 어지러워 비틀거린다(5초 기절, 그동안 받는 피해 +50%). 틀리거나 시간이 다 되면 깔깔 웃으며
##   모래를 끼얹는다(작은 피해와 2.5초 둔화).
## - 문제를 내는 동안에는 공격하지 않고 아무것도 맞지 않는다(퀴즈 동안 게임도 느려진다: Player.pose_quiz).
## 그 밖에는 앞발로 톡톡 치고(가벼운 공격), 폴짝 덮친다(강한 공격).

const QUIZ_INTERVAL := 20.0
const QUIZ_LIMIT := 8.0
const FIRST_QUIZ_DELAY := 1.2
const DIZZY_TIME := 5.0
const DIZZY_DAMAGE_MULT := 1.5
const PENALTY_DAMAGE := 8.0

## 지금 낸 퀴즈(없으면 null)
var quiz: QuizSession = null
var _quiz_clock: float = 0.0
var _dizzy: float = 0.0
var _rng := RandomNumberGenerator.new()


func _on_ready() -> void:
	_rng.randomize()


func is_quizzing() -> bool:
	return quiz != null and quiz.is_open()


func is_dizzy() -> bool:
	return _dizzy > 0.0


## 다음 퀴즈까지 남은 시간(초)
func quiz_time_left() -> float:
	return maxf(0.0, QUIZ_INTERVAL - _quiz_clock)


func _on_alerted() -> void:
	_quiz_clock = QUIZ_INTERVAL - FIRST_QUIZ_DELAY


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	_dizzy = maxf(0.0, _dizzy - delta)
	if is_engaged() and not is_quizzing():
		_quiz_clock += delta


func _process_chase(delta: float) -> void:
	if target and target.alive and _quiz_clock >= QUIZ_INTERVAL and not target.is_answering_quiz() and _spawn_grace <= 0.0:
		_quiz_clock = 0.0
		_force_attack(&"riddle")
		return
	super._process_chase(delta)


func _force_attack(id: StringName) -> void:
	for a in data.attacks:
		if a.id == id:
			_start_attack(a)
			return


func _attack_allowed(a: EnemyAttackData) -> bool:
	if a.id == &"riddle":
		return false
	return super._attack_allowed(a)


## 퀴즈는 공격이 아니므로 전조 표시를 하지 않는다.
func telegraph_info() -> Dictionary:
	if _attack and _attack.id == &"riddle":
		return {}
	return super.telegraph_info()


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"riddle":
		Sfx.play_at(&"heal_chime", global_position + Vector3.UP, 2.0, 1.3)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id != &"riddle" or target == null:
		return
	var p := MathQuiz.make(MathQuiz.Level.EASY, _rng)
	var session := QuizSession.create(p, QUIZ_LIMIT, "%s의 퀴즈" % data.display_name, self)
	if target.pose_quiz(session):
		quiz = session
		session.resolved.connect(_on_quiz_resolved)
		GameEvents.notify("%s이(가) 문제를 낸다! 숫자 키 1·2·3 또는 보기를 눌러 답하세요" % data.display_name,
			GameEvents.NoticeKind.INFO)


func _process_attack(delta: float) -> void:
	# 답을 기다리는 동안은 가만히 앉아 바라본다.
	if is_quizzing() and _attack and _attack.id == &"riddle":
		_stop(delta)
		if target:
			_face_toward(target.global_position, delta)
		return
	super._process_attack(delta)


func _on_quiz_resolved(session: QuizSession) -> void:
	if session != quiz:
		return
	quiz = null
	_quiz_clock = 0.0
	if state == State.DEAD:
		return
	if _attack and _attack.id == &"riddle":
		_end_attack(true)
	match session.outcome:
		QuizSession.Outcome.CORRECT:
			_dizzy = DIZZY_TIME
			_state_timer = DIZZY_TIME
			_set_state(State.STUNNED)
			Sfx.play_at(&"perfect_evade", global_position + Vector3.UP, 0.0, 1.2)
			GameEvents.notify("정답! %s이(가) 어지러워 비틀거린다 — 지금 공격하세요" % data.display_name, GameEvents.NoticeKind.INFO)
			var p := _find_player()
			if p:
				p.stats.add_resonance(15.0)
		QuizSession.Outcome.WRONG, QuizSession.Outcome.TIMEOUT:
			_giggle_penalty()


## 틀렸을 때: 깔깔 웃으며 모래를 끼얹는다(작은 피해와 둔화).
func _giggle_penalty() -> void:
	Sfx.play_at(&"rabbit_squeal", global_position + Vector3.UP, 2.0, 1.6)
	var p := _find_player()
	if p == null or not p.alive:
		return
	CombatFx.explosion(self, p.global_position + Vector3.UP * 0.5, 1.6, Color(0.92, 0.8, 0.55))
	var info := DamageInfo.create(EnemyPower.monster_damage(PENALTY_DAMAGE), DamageInfo.Kind.ENEMY_PROJECTILE, self)
	info.parryable = false
	info.direction = (p.global_position - global_position).normalized()
	info.hit_position = p.global_position
	p.receive_area_damage(info)
	p.status.apply_snare(2.5, 0.5)
	GameEvents.notify("땡! %s이(가) 깔깔 웃으며 모래를 끼얹었다" % data.display_name, GameEvents.NoticeKind.WARNING)


## 문제를 내는 동안에는 맞지 않는다.
func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if is_quizzing():
		return null
	return super.receive_hit(info, hurtbox)


func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	if is_dizzy() and info != null and info.is_from_player():
		amount *= DIZZY_DAMAGE_MULT
	super._apply_damage(amount, info, zone)


func _lose_target() -> void:
	_cancel_quiz()
	super._lose_target()


func _die(info: DamageInfo, zone: int) -> void:
	_cancel_quiz()
	super._die(info, zone)


func _cancel_quiz() -> void:
	if quiz:
		var q := quiz
		quiz = null
		q.cancel()


func _anim_action() -> StringName:
	if state == State.ATTACK and _attack and _attack.id == &"riddle":
		return &"howl"
	return super._anim_action()
