extends TestCase
## 세디아 몬스터: 절차적 모델과 피격 부위, 선인장 괴물의 위장과 깨어남, 독전갈의 독(걸려 있는 동안 꾸준히 피해, 저절로 풀림),
## 습힝킁승의 쉬운 퀴즈, 모래굴 벌레의 솟구치기, 스핑크스의 「퀴즈타임」(30초마다, 키·클릭으로 답한다).

const SPECIES: Array[StringName] = [
	&"needle_cactus", &"barrel_cactus", &"cactus_giant", &"venom_scorpion", &"baby_sphinx", &"sand_worm",
	&"dune_vulture", &"bandage_mummy", &"chest_mimic", &"desert_goblin", &"sand_scarab", &"stone_guardian",
	&"mummy_priest", &"sand_lizard", &"dune_fox", &"sphinx",
]

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_sedia_monsters.cfg")
	world = TestWorld.create(runner, 120.0)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	TimeFx.reset()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_sedia_monsters.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	return ev


func test_every_species_builds_body() -> void:
	for id in SPECIES:
		var e := world.spawn_species(id, Vector3(0, 0, -8), 0.0)
		await wait_physics_frames(2)
		assert_not_null(e.rig(), "%s: 절차적 모델" % id)
		var weak := false
		for hb in e.find_children("*", "Hurtbox", true, false):
			if (hb as Hurtbox).zone == Hurtbox.Zone.WEAK_POINT:
				weak = true
		assert_true(weak, "%s: 약점 부위" % id)
		assert_true(e.get_node_or_null(^"CollisionShape3D") != null, "%s: 이동 충돌체" % id)
		assert_not_null(GameDB.enemy(id), "%s: 도감 데이터" % id)
		assert_true(ItemDB.DROPS.has(id), "%s: 재료 드롭" % id)
		e.queue_free()
		await wait_frames(1)


func test_species_fight_without_errors() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	await wait_physics_frames(3)
	for id in SPECIES:
		var e := world.spawn_species(id, Vector3(4, 0, -7), 0.0)
		await wait_physics_frames(2)
		if e is CactusMimic:
			(e as CactusMimic).wake(p)
		elif e is ChestMimic:
			(e as ChestMimic).wake(p)
		elif e is StoneGuardian:
			(e as StoneGuardian).wake(p)
		elif e is Sphinx:
			(e as Sphinx).awaken(p)
		else:
			e.alert(p)
		for i in 150:
			await wait_physics_frames(1)
			p.stats.hp = p.stats.max_hp
			if p.is_answering_quiz():
				p.answer_quiz(p.quiz.problem.answer_index)
		assert_true(e.is_alive() or e.state == Enemy.State.DEAD)
		e.queue_free()
		await wait_frames(2)


func test_cactus_pretends_then_wakes_when_near() -> void:
	var p := world.spawn_player(Vector3(0, 0, 20))
	var c := world.spawn_species(&"needle_cactus", Vector3(0, 0, 0), 0.0) as CactusMimic
	world.bake()
	await wait_physics_frames(20)
	assert_true(c.disguised, "선인장인 척한다")
	assert_eq(c.state, Enemy.State.IDLE)
	assert_false(c._features[0].visible, "눈이 보이지 않는다")
	# 바라봐도 도감에 오르지 않는다(정체를 숨긴다).
	TestWorld.aim_at(p, c.global_position + Vector3.UP * 1.5)
	await wait_physics_frames(20)
	assert_false(GameState.bestiary.is_discovered(&"needle_cactus"), "선인장인 척할 때는 관찰되지 않는다")
	var before := c.global_position
	p.global_position = Vector3(0, 0, 4.5)
	p.reset_physics_interpolation()
	await wait_physics_frames(20)
	assert_false(c.disguised, "가까이 가면 깨어난다")
	assert_true(c.is_engaged(), "싸움을 건다")
	assert_true(c._features[0].visible, "눈이 뜬다")
	assert_lt(before.distance_to(c.home_position), 0.5)


func test_cactus_wakes_when_shot_from_afar() -> void:
	var p := world.spawn_player(Vector3(0, 0, 25))
	var c := world.spawn_species(&"barrel_cactus", Vector3(0, 0, 0), 0.0) as CactusMimic
	await wait_physics_frames(5)
	assert_true(c.disguised)
	var info := DamageInfo.create(5.0, DamageInfo.Kind.GUN, p)
	c.receive_hit(info, null)
	await wait_physics_frames(3)
	assert_false(c.disguised, "맞으면 깨어난다")
	assert_eq(c.target, p)


func test_scorpion_sting_poisons_and_wears_off() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var s := world.spawn_species(&"venom_scorpion", Vector3(0, 0, -2.0), 0.0)
	await wait_physics_frames(3)
	var sting: EnemyAttackData = null
	for a in s.data.attacks:
		if a.id == &"tail_sting":
			sting = a
	assert_not_null(sting)
	assert_gt(sting.poison_buildup, 0.0, "독침은 독을 쌓는다")
	var info := DamageInfo.create(sting.damage, DamageInfo.Kind.ENEMY_MELEE, s)
	info.parryable = false
	info.status_buildup = sting.status_buildup()
	info.direction = Vector3.BACK
	p.receive_enemy_attack(info)
	p.receive_enemy_attack(info)
	assert_true(p.status.is_active(StatusEffects.Type.POISON), "독에 걸린다")
	s.queue_free()
	var hp := p.stats.hp
	await wait_seconds(1.1)
	assert_lt(p.stats.hp, hp - 1.0, "걸려 있는 동안 HP가 꾸준히 준다")
	await wait_seconds(StatusEffects.PLAYER_DOT[StatusEffects.Type.POISON].duration)
	assert_false(p.status.is_active(StatusEffects.Type.POISON), "시간이 지나면 저절로 풀린다")


func test_baby_sphinx_asks_easy_quiz_and_keys_answer() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var b := world.spawn_species(&"baby_sphinx", Vector3(0, 0, -5), 0.0) as BabySphinx
	world.bake()
	await wait_physics_frames(3)
	b.alert(p)
	for i in 240:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if p.is_answering_quiz():
			break
	assert_true(p.is_answering_quiz(), "싸우는 중 퀴즈를 낸다")
	var q := p.quiz
	assert_eq(q.asker(), b)
	assert_true(q.problem.op == MathQuiz.Op.ADD or q.problem.op == MathQuiz.Op.SUB, "한 자리 덧셈·뺄셈")
	assert_lt(q.problem.a, 10)
	assert_near(Engine.time_scale, Player.QUIZ_TIME_SCALE, 0.001, "퀴즈 동안 게임이 느려진다")
	assert_null(b.receive_hit(DamageInfo.create(10.0, DamageInfo.Kind.GUN, p), null), "문제를 내는 동안은 맞지 않는다")
	# 숫자 키로 답한다(무기는 바뀌지 않는다).
	var slot := p.weapons.current_slot
	var key: Key = [KEY_1, KEY_2, KEY_3][q.problem.answer_index]
	p._input(_key(key))
	await wait_physics_frames(2)
	assert_eq(q.outcome, QuizSession.Outcome.CORRECT, "숫자 키로 답했다")
	assert_eq(p.weapons.current_slot, slot, "1·2·3은 무기 교체 대신 답")
	assert_near(Engine.time_scale, 1.0, 0.001, "답하면 원래 속도")
	assert_eq(b.state, Enemy.State.STUNNED, "맞히면 어지러워 비틀거린다")
	assert_true(b.is_dizzy())


func test_baby_sphinx_wrong_answer_penalty() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var b := world.spawn_species(&"baby_sphinx", Vector3(0, 0, -5), 0.0) as BabySphinx
	world.bake()
	await wait_physics_frames(3)
	b.alert(p)
	for i in 240:
		await wait_physics_frames(1)
		if p.is_answering_quiz():
			break
	assert_true(p.is_answering_quiz())
	p.stats.hp = p.stats.max_hp
	var hp := p.stats.hp
	p.answer_quiz((p.quiz.problem.answer_index + 1) % 3)
	await wait_physics_frames(2)
	assert_lt(p.stats.hp, hp, "틀리면 모래를 끼얹는다(피해)")
	assert_true(p.status.is_snared(), "둔화")
	assert_ne(b.state, Enemy.State.STUNNED)


func test_sand_worm_hides_then_bursts() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var w := world.spawn_species(&"sand_worm", Vector3(0, 0, -10), 0.0) as SandWorm
	await wait_physics_frames(3)
	assert_true(w.buried, "모래 속에 숨어 있다")
	assert_null(w.receive_hit(DamageInfo.create(10.0, DamageInfo.Kind.GUN, p), null), "숨어 있으면 맞지 않는다")
	for i in 360:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if not w.buried:
			break
	assert_false(w.buried, "알아채면 솟구친다")
	var near := Vector2(w.global_position.x - p.global_position.x, w.global_position.z - p.global_position.z).length()
	assert_lt(near, 4.0, "발밑에서 솟는다")


## 스핑크스가 불러낸 소환수를 곧바로 쓰러뜨린다(퀴즈 시험에서 결계를 걷어 낸다).
func _clear_minions(sx: Sphinx) -> void:
	for m in sx.minions:
		if is_instance_valid(m) and m.is_alive():
			m._apply_damage(m.hp + 10.0, null, Hurtbox.Zone.NORMAL)


## 스핑크스의 「퀴즈타임」: 싸움 30초마다 문제, 숫자 키·화면 버튼(클릭)으로 답한다. 맞히면 흔들리고 보석이 드러난다.
## 소환수가 남아 있는 동안(결계)에는 내지 않으므로 여기서는 소환수를 곧바로 쓰러뜨린다.
func test_sphinx_quiz_time_every_30_seconds() -> void:
	var p := world.spawn_player(Vector3(0, 0, 12))
	var sx := world.spawn_species(&"sphinx", Vector3(0, 0, -6), 0.0) as Sphinx
	world.bake()
	await wait_physics_frames(3)
	sx.set_arena(sx.global_position, 22.0, 60.0)
	var started: Array[float] = []
	var clock := [0.0]
	sx.quiz_started.connect(func(_s: QuizSession) -> void: started.append(clock[0]))
	sx.awaken(p)
	# 30초 남짓 싸운다(플레이어는 쓰러지지 않게 채워 준다). 결계가 깨질 때 3초 휘청이는 동안에는 기다린다.
	for i in int(36.0 * 60.0):
		await wait_physics_frames(1)
		clock[0] += 1.0 / 60.0
		# 보스 공격력 1.5배(EnemyPower) 뒤로는 처음 캐릭터가 한 방에 쓰러질 수 있어 넉넉히 둔다(퀴즈 주기만 본다).
		p.stats.max_hp = 100000.0
		p.stats.hp = p.stats.max_hp
		_clear_minions(sx)
		if p.is_answering_quiz():
			break
	assert_eq(started.size(), 1, "퀴즈타임이 열렸다")
	if started.is_empty():
		return
	assert_between(started[0], Sphinx.QUIZ_INTERVAL - 1.0, Sphinx.QUIZ_INTERVAL + Sphinx.OPEN_STAGGER + 2.0, "30초 뒤")
	var q := p.quiz
	assert_eq(q.title, "퀴즈타임!")
	assert_near(q.time_limit, Sphinx.QUIZ_LIMIT, 0.01, "10초")
	assert_true(sx.is_quizzing())
	assert_eq(sx.state, Enemy.State.ATTACK)
	assert_null(sx.receive_hit(DamageInfo.create(50.0, DamageInfo.Kind.GUN, p), null), "퀴즈 동안 결계")
	# 공격하지 않고 기다린다.
	var hp := p.stats.hp
	for i in 60:
		await wait_physics_frames(1)
	assert_true(q.is_open(), "느린 시간 속에서도 기다린다")
	assert_eq(p.stats.hp, hp, "퀴즈 동안 스핑크스는 공격하지 않는다")
	# 화면의 보기 버튼을 누른다(마우스 클릭·터치와 같은 경로).
	var panel := QuizPanel.new()
	runner.add_child(panel)
	panel.show_quiz(q, p)
	assert_true(panel.visible)
	panel._buttons[q.problem.answer_index].pressed.emit()
	await wait_physics_frames(2)
	assert_eq(q.outcome, QuizSession.Outcome.CORRECT, "버튼으로 답했다")
	assert_eq(sx.state, Enemy.State.STUNNED, "크게 흔들린다")
	await wait_physics_frames(2)
	assert_true(sx.gem_exposed(), "이마의 보석이 드러난다")
	assert_eq(sx.quizzes_solved, 1)
	panel.queue_free()
	# 다음 퀴즈도 30초 뒤(시간을 앞당겨 확인한다)
	sx._quiz_clock = Sphinx.QUIZ_INTERVAL - 0.5
	for i in int(12.0 * 60.0):
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		_clear_minions(sx)
		if p.is_answering_quiz():
			break
	assert_true(p.is_answering_quiz(), "다시 퀴즈타임")
	assert_eq(sx.quizzes_asked, 2)
	# 틀리면 모래 번개
	hp = p.stats.hp
	var key: Key = [KEY_1, KEY_2, KEY_3][(p.quiz.problem.answer_index + 1) % 3]
	p._input(_key(key))
	await wait_physics_frames(2)
	assert_lt(p.stats.hp, hp, "틀리면 벌")
	assert_ne(sx.state, Enemy.State.STUNNED)


func test_sphinx_quiz_timeout_counts_real_seconds() -> void:
	var p := world.spawn_player(Vector3(0, 0, 12))
	var sx := world.spawn_species(&"sphinx", Vector3(0, 0, -6), 0.0) as Sphinx
	await wait_physics_frames(3)
	sx.set_arena(sx.global_position, 22.0, 60.0)
	sx.awaken(p)
	sx._quiz_clock = Sphinx.QUIZ_INTERVAL
	for i in 600:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		_clear_minions(sx)
		if p.is_answering_quiz():
			break
	assert_true(p.is_answering_quiz())
	var q := p.quiz
	p.stats.hp = p.stats.max_hp
	# 실제 10초(게임은 0.3배속이라 물리 프레임 수로는 600)
	for i in int((Sphinx.QUIZ_LIMIT + 0.5) * 60.0):
		await wait_frames(1)
		if not q.is_open():
			break
	assert_eq(q.outcome, QuizSession.Outcome.TIMEOUT, "시간 초과")
	assert_lt(p.stats.hp, p.stats.max_hp, "시간 초과도 벌")


func test_sphinx_phases_and_no_wall_stun() -> void:
	var p := world.spawn_player(Vector3(0, 0, 12))
	var sx := world.spawn_species(&"sphinx", Vector3(0, 0, -6), 0.0) as Sphinx
	await wait_physics_frames(3)
	sx.set_arena(sx.global_position, 22.0, 60.0)
	sx.awaken(p)
	await wait_physics_frames(2)
	sx._apply_damage(sx.data.max_hp * 0.4, null, Hurtbox.Zone.NORMAL)
	assert_eq(sx.phase, 2, "2단계")
	assert_true(sx.guarded, "단계 문턱에서 틈이 끝나고 결계를 두른다(다시 소환)")
	# 이 시험은 단계 패턴만 본다: 결계를 걷어 내고 3단계로 넘긴다.
	sx.guarded = false
	sx._pending_summon = false
	sx._apply_damage(sx.data.max_hp * 0.4, null, Hurtbox.Zone.NORMAL)
	assert_eq(sx.phase, 3, "3단계")
	# 사장님 결정(2026-12): 보스는 부딪혀서 기절하지 않는다(덮치기에 벽 충돌 기절이 없다).
	for a in sx.data.attacks:
		assert_eq(a.wall_stun, 0.0, "%s: 벽 충돌 기절 없음" % a.id)


func assert_between(v: float, lo: float, hi: float, message: String = "") -> void:
	assert_ge(v, lo, message)
	assert_le(v, hi, message)


# --- 세디아 분석 스킬(가시 갑옷·독침 쏘기·모래 숨기): 저마다 기능이 다르다 ---

func test_thorn_armor_reflects_melee_hits() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var e := world.spawn_species(&"venom_scorpion", Vector3(0, 0, -2.0), 0.0)
	await wait_physics_frames(3)
	GameState.unlock_skill(&"thorn_armor")
	p.stats.resonance = p.stats.max_resonance
	assert_true(p.skills.cast_slot(GameState.skill_slots.find(&"thorn_armor")), "가시 갑옷")
	assert_gt(p.thorns_left, 0.0)
	var hp := e.hp
	var info := DamageInfo.create(8.0, DamageInfo.Kind.ENEMY_MELEE, e)
	info.direction = Vector3.BACK
	p.receive_enemy_attack(info)
	assert_lt(e.hp, hp, "때린 적이 가시에 찔린다")
	assert_gt(e.status.get_buildup(StatusEffects.Type.BLEED) + e.status.get_remaining(StatusEffects.Type.BLEED), 0.0, "출혈")


func test_venom_sting_poisons_aimed_enemy() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var e := world.spawn_species(&"baby_sphinx", Vector3(0, 0, -12.0), 0.0)
	await wait_physics_frames(4)
	TestWorld.aim_at(p, e.global_position + Vector3.UP * 0.55)
	GameState.unlock_skill(&"venom_sting")
	p.stats.resonance = p.stats.max_resonance
	await wait_physics_frames(1)
	assert_true(p.skills.cast_slot(GameState.skill_slots.find(&"venom_sting")))
	assert_true(e.status.is_active(StatusEffects.Type.POISON) or e.status.get_buildup(StatusEffects.Type.POISON) > 50.0,
		"조준한 적에게 독")
	assert_lt(e.hp, e.data.max_hp, "피해")


func test_sand_hide_conceals_then_erupts() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var e := world.spawn_species(&"bandage_mummy", Vector3(0, 0, -3.0), 0.0)
	world.bake()
	await wait_physics_frames(4)
	GameState.unlock_skill(&"sand_hide")
	p.stats.resonance = p.stats.max_resonance
	assert_true(p.skills.cast_slot(GameState.skill_slots.find(&"sand_hide")))
	assert_true(p.is_burrowed())
	assert_true(p.is_invulnerable(), "숨어 있는 동안 무적")
	assert_false(e.can_see(p), "적의 눈에 보이지 않는다")
	var hp := e.hp
	await wait_seconds(2.8)
	assert_false(p.is_burrowed())
	assert_lt(e.hp, hp, "끝나면 솟구쳐 둘레를 친다")
