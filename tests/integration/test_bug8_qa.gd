extends TestCase
## 8지역 「에#$이21^티*&!」 주임 검사(QA): 사장님 규칙을 실제 입력·실제 싸움으로 깨 보려는 시험.
##  - 훔치는 것은 총 쏘기·정조준·가방 열기뿐, 근접·구르기·ESC·움직이기는 절대 안 막힌다.
##  - ESC 메뉴가 열린 동안은 다 되고, 게임으로 돌아오면 남은 시간만큼 다시 막힌다.
##  - 쓰러짐·부활·저장 불러오기 뒤나 보스전 밖으로 막힘이 새지 않는다.
## 주임이 찾은 고장(수석이 고쳐 지금은 통과한다):
##  1. test_clone_goblin_copies_vanish_when_the_group_resets — 복제본이 무리에 안 묶여 휴식·되돌림마다 쌓였다(EncounterGroup.adopt)
##  2. test_steal_telegraph_roll_timing_matches_what_the_screen_says — 구르기는 전조 마지막 0.22초만 지켰다
##     (이제 전조가 시작된 뒤 한 번이라도 구르면 지킨다 — ErrorBoss.rolled_since_reach)
##  3. test_region_change_while_stolen_does_not_carry_over — 지역을 옮겨도 도둑맞은 버튼이 남았다(Game.change_region에서 비운다)
##  4. test_esc_close_blocks_again_without_a_free_frame — ESC 메뉴를 닫은 뒤 한 물리 프레임 동안 막힌 버튼이 됐다(MenuLayer.resumed)

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_bug8_qa"
const SEVEN: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang",
	&"warden_chief"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_bug8_qa.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	for a in [&"fire", &"aim", &"move_forward", &"sprint", &"crouch"]:
		Input.action_release(a)
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_bug8_qa.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(region: StringName = RegionDB.BUG, checkpoint: String = "Supply_error_front") -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = preload("res://tests/integration/test_city.gd").doc_with(SEVEN, region, checkpoint)
	runner.add_child(game)
	await wait_physics_frames(4)


func _put(p: Node3D, at: Vector2, yaw: float = 0.0) -> void:
	var y := 0.1
	if game and game.bugworld:
		y = game.bugworld.ground_point(at).y + 0.1
	p.global_position = Vector3(at.x, y, at.y)
	if p is Player:
		(p as Player).yaw = yaw
		(p as Player).velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func _quiet() -> void:
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if is_instance_valid(n) and not (n is ErrorBoss):
			(n as Node).queue_free()
	await wait_frames(2)


func _enter_arena(ar: ErrorArena) -> void:
	_put(game.player, Vector2(ar.center.x, ar.center.z) + Vector2(0, 12), PI)
	var t := 0.0
	while not ar.fighting and t < 3.0:
		await wait_physics_frames(6)
		t += 0.1


## 진짜 입력 사건을 게임에 보낸다(Input.parse_input_event — 키 설정을 거치는 같은 길).
func _press(action: StringName, pressed: bool = true) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _tank(p: Player) -> void:
	p.stats.max_hp = 100000000.0
	p.stats.hp = p.stats.max_hp


## 한 판 시작: 방에 들어가 싸움을 시작하고 보스의 자동 공격을 막아(시험이 조용히 돌게) 둔다.
func _fight_ready() -> Array:
	await _start()
	await _quiet()
	var ar := game.bugworld.arena
	await _enter_arena(ar)
	var boss := ar.active_boss()
	assert_true(ar.fighting, "싸움이 시작됐다")
	_tank(game.player)
	# 보스가 알아서 공격하지 못하게 멀리 두고 멈춘다(시험이 부르는 것만 일어난다)
	boss._spawn_grace = 9999.0
	return [ar, boss]


# --- 규칙 1: 총을 뺏겨도 이길 방법이 늘 있다 ---

func test_all_three_stolen_still_hurts_boss_with_melee_real_swing() -> void:
	var st := await _fight_ready()
	var ar: ErrorArena = st[0]
	var boss: ErrorBoss = st[1]
	var p := game.player
	for b: StringName in [StolenButtons.SHOOT, StolenButtons.AIM, StolenButtons.BAG]:
		assert_eq(boss.try_steal(p, b), b)
	assert_eq(p.stolen_buttons.stolen().size(), 3, "셋 다 도둑맞았다")
	# 근접 무기로 바꿔(키 3) 보스 앞에서 진짜 왼쪽 버튼으로 휘두른다.
	_press(&"weapon_3")
	await wait_seconds(1.0)
	assert_true(p.weapons.is_melee_equipped(), "총을 뺏겨도 근접 무기로 바꿀 수 있다")
	var at := Vector2(boss.global_position.x, boss.global_position.z)
	_put(p, at + Vector2(0, 2.4), 0.0)
	p.yaw = atan2(-(at.x - p.global_position.x), -(at.y - p.global_position.z))
	await wait_physics_frames(3)
	var hp0 := boss.hp
	_press(&"fire")
	for i in 12:
		p.yaw = atan2(-(boss.global_position.x - p.global_position.x), -(boss.global_position.z - p.global_position.z))
		await wait_seconds(0.25)
	_press(&"fire", false)
	assert_lt(boss.hp, hp0, "총 쏘기·정조준·가방을 다 뺏겨도 근접으로 보스를 때릴 수 있다 (체력 %d → %d)" % [int(hp0), int(boss.hp)])
	assert_eq(p.stolen_buttons.stolen().size(), 3, "싸우는 동안 아직 도둑맞은 채")


func test_quick_melee_and_dodge_and_move_work_while_all_stolen() -> void:
	var st := await _fight_ready()
	var boss: ErrorBoss = st[1]
	var p := game.player
	for b: StringName in [StolenButtons.SHOOT, StolenButtons.AIM, StolenButtons.BAG]:
		boss.try_steal(p, b)
	p.weapons.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_seconds(0.8)
	p.weapons.try_quick_melee()
	await wait_physics_frames(2)
	assert_true(p.weapons.is_quick_meleeing(), "총을 든 채 빠른 근접은 된다")
	await wait_seconds(0.8)
	var at0 := p.global_position
	Input.action_press(&"move_forward")
	await wait_seconds(0.6)
	Input.action_release(&"move_forward")
	assert_gt(p.global_position.distance_to(at0), 0.5, "움직이기는 늘 된다")
	var before := p.stats.stamina
	_press(&"dodge")
	await wait_physics_frames(3)
	_press(&"dodge", false)
	assert_true(p.is_dodging() or p.stats.stamina < before, "구르기는 늘 된다")
	_press(&"jump")
	await wait_physics_frames(3)
	_press(&"jump", false)
	assert_gt(p.velocity.y, 0.0, "점프도 된다(%s)" % p.velocity)


# --- 규칙 2: ESC ---

func test_esc_spam_never_refunds_or_leaks() -> void:
	var st := await _fight_ready()
	var boss: ErrorBoss = st[1]
	var p := game.player
	boss.try_steal(p, StolenButtons.SHOOT)
	var left0 := p.stolen_buttons.time_left(StolenButtons.SHOOT)
	var frames := 0
	for i in 12:
		game.open_pause()
		assert_true(tree().paused)
		assert_false(p.stolen_buttons.is_blocked(StolenButtons.SHOOT), "ESC 메뉴가 열린 동안은 된다 (%d번째)" % i)
		assert_false(p.stolen_buttons.is_action_blocked(&"fire"))
		await wait_frames(2)
		game.menus.close_all()
		await wait_physics_frames(2)
		frames += 1
		assert_true(p.stolen_buttons.is_blocked(StolenButtons.SHOOT), "게임으로 돌아온 다음 물리 프레임부터 다시 막힌다 (%d번째)" % i)
	var left1 := p.stolen_buttons.time_left(StolenButtons.SHOOT)
	assert_near(left0 - left1, float(frames) / 60.0, 0.12, "ESC를 눌러도 시간은 돌아온 뒤 흐른 만큼만 줄어든다(%.2f → %.2f)" % [left0, left1])
	assert_gt(left1, 0.0)


## ESC 메뉴를 닫은 바로 그 순간(물리 프레임을 한 번도 기다리지 않고)부터 다시 막힌다(수석이 고침: 예전에는 다음 물리
## 프레임에 tick이 돌 때까지 한 프레임 동안 막힌 버튼이 됐다). 닫는 길 셋(계속하기 버튼·ESC로 닫기·모두 닫기)을 다 본다.
func test_esc_close_blocks_again_without_a_free_frame() -> void:
	var st := await _fight_ready()
	var boss: ErrorBoss = st[1]
	var p := game.player
	boss.try_steal(p, StolenButtons.SHOOT)
	boss.try_steal(p, StolenButtons.BAG)
	var ways: Array[Callable] = [
		func() -> void: game.menus.pause_menu.resume_requested.emit(),
		func() -> void: game.menus.pause_menu.close(),
		func() -> void: game.menus.close_all(),
	]
	for i in ways.size():
		game.open_pause()
		assert_false(p.stolen_buttons.is_blocked(StolenButtons.SHOOT), "메뉴가 열린 동안은 된다 (%d)" % i)
		await wait_frames(2)
		ways[i].call()
		assert_false(game.menus.is_open(), "메뉴가 닫혔다 (%d)" % i)
		assert_false(tree().paused, "게임이 다시 돈다 (%d)" % i)
		# 같은 프레임 — 물리 프레임을 기다리지 않는다
		assert_true(p.stolen_buttons.is_blocked(StolenButtons.SHOOT), "닫은 바로 그 순간부터 총 쏘기가 막힌다 (%d)" % i)
		assert_true(p.stolen_buttons.is_action_blocked(&"fire"), "fire 입력도 막힌다 (%d)" % i)
		assert_true(p.stolen_buttons.is_action_blocked(&"status_window"), "가방(Tab)도 막힌다 (%d)" % i)
		assert_false(p.stolen_buttons.menu_open, "(%d)" % i)
		await wait_physics_frames(2)


func test_esc_in_real_event_path_and_resume_by_key() -> void:
	var st := await _fight_ready()
	var boss: ErrorBoss = st[1]
	var p := game.player
	boss.try_steal(p, StolenButtons.BAG)
	boss.try_steal(p, StolenButtons.AIM)
	_press(&"pause")
	await wait_frames(2)
	assert_true(game.menus.is_open(), "진짜 ESC 입력으로 메뉴가 열린다")
	assert_false(p.stolen_buttons.is_blocked(StolenButtons.BAG))
	assert_false(p.stolen_buttons.is_blocked(StolenButtons.AIM))
	_press(&"pause", false)
	# 메뉴 안에서 ESC로 닫기
	_press(&"pause")
	await wait_frames(2)
	_press(&"pause", false)
	assert_false(game.menus.is_open(), "ESC를 다시 누르면 닫힌다")
	await wait_physics_frames(3)
	assert_true(p.stolen_buttons.is_blocked(StolenButtons.BAG), "돌아오면 가방이 다시 막힌다")
	assert_true(p.stolen_buttons.is_blocked(StolenButtons.AIM), "돌아오면 정조준이 다시 막힌다")
	# 막힌 가방 키(Tab)를 진짜 입력으로
	_press(&"status_window")
	await wait_frames(2)
	_press(&"status_window", false)
	assert_false(game.menus.is_open(), "가방을 뺏기면 Tab이 안 열린다")
	_press(&"map")
	await wait_frames(2)
	_press(&"map", false)
	assert_false(game.menus.is_open(), "지도 키도 같은 창이라 안 열린다")
	_press(&"journal")
	await wait_frames(2)
	_press(&"journal", false)
	assert_false(game.menus.is_open(), "의뢰 키도 같은 창이라 안 열린다")


func test_aim_stolen_while_already_aiming_drops_scope() -> void:
	var st := await _fight_ready()
	var boss: ErrorBoss = st[1]
	var p := game.player
	p.weapons.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_seconds(0.9)
	p.weapons.simulate_aim(true)
	await wait_seconds(0.8)
	assert_gt(p.weapons.ads_blend, 0.5, "정조준이 됐다")
	boss.try_steal(p, StolenButtons.AIM)
	await wait_seconds(0.8)
	assert_lt(p.weapons.ads_blend, 0.05, "정조준 중에 훔치면 겨눔이 풀린다")
	# 총 쏘기는 정조준을 뺏겨도 된다(허리 쏘기)
	p.stolen_buttons.clear()
	p.stolen_buttons.steal(StolenButtons.AIM, 5.0)
	var gun := p.weapons.current_gun()
	var mag := gun.mag
	p.weapons.simulate_hold(true)
	await wait_physics_frames(15)
	p.weapons.simulate_hold(false)
	assert_lt(gun.mag, mag, "정조준만 뺏겼으면 총은 나간다")
	p.weapons.simulate_aim(false)


# --- 규칙 3: 쓰러짐·부활·저장 불러오기·지역 이동 뒤 ---

func test_death_clears_buttons_and_fight_resets_then_no_leak_on_retry() -> void:
	var st := await _fight_ready()
	var ar: ErrorArena = st[0]
	var boss: ErrorBoss = st[1]
	var p := game.player
	for b: StringName in [StolenButtons.SHOOT, StolenButtons.AIM, StolenButtons.BAG]:
		boss.try_steal(p, b)
	assert_eq(p.stolen_buttons.stolen().size(), 3)
	p.stats.max_hp = 100.0
	p.stats.hp = 100.0
	var info := DamageInfo.create(1.0e9, DamageInfo.Kind.ENEMY_MELEE, boss)
	info.parryable = false
	p.receive_enemy_attack(info)
	await wait_physics_frames(2)
	assert_false(p.alive, "쓰러졌다")
	assert_true(p.stolen_buttons.stolen().is_empty(), "쓰러지면 도둑맞은 버튼을 돌려준다")
	var t := 0.0
	while not p.alive and t < 8.0:
		await wait_physics_frames(6)
		t += 0.1
	assert_true(p.alive, "거점에서 되살아난다")
	await wait_physics_frames(6)
	assert_false(ar.fighting, "플레이어가 쓰러지면 싸움이 처음으로 돌아간다")
	assert_true(boss.dormant)
	assert_near(boss.health_ratio(), 1.0, 0.0001)
	assert_true(p.stolen_buttons.stolen().is_empty(), "되살아난 뒤에도 막힘이 없다")
	assert_false(ar.is_gate_locked())
	# 다시 들어가면 다시 시작, 이번에도 새지 않는다
	_tank(p)
	await _enter_arena(ar)
	assert_true(ar.fighting, "다시 싸움이 시작된다")
	assert_true(p.stolen_buttons.stolen().is_empty(), "다시 시작할 때는 아무것도 안 막혀 있다")


func test_region_change_while_stolen_does_not_carry_over() -> void:
	var st := await _fight_ready()
	var boss: ErrorBoss = st[1]
	var p := game.player
	boss.try_steal(p, StolenButtons.SHOOT)
	boss.try_steal(p, StolenButtons.BAG)
	game.change_region(RegionDB.PRISON)
	await wait_physics_frames(10)
	assert_true(p.stolen_buttons.stolen().is_empty(), "다른 지역으로 가면 막힘이 따라가지 않는다 (남은 것: %s)" % [p.stolen_buttons.stolen()])


func test_save_while_stolen_then_load_has_no_block() -> void:
	await _start(RegionDB.BUG, "Supply_broken_plain")
	await _quiet()
	var p := game.player
	await wait_seconds(Player.COMBAT_LINGER + 0.5)
	p.stolen_buttons.steal(StolenButtons.SHOOT, 9.0)
	p.stolen_buttons.steal(StolenButtons.BAG, 9.0)
	var ok := game.save_to("1")
	var doc := SaveSystem.read("1")
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	if not ok:
		print("    (저장이 막혀 있다: %s)" % game.save_block_reason())
		return
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)
	assert_true(game.player.stolen_buttons.stolen().is_empty(), "불러온 캐릭터에는 도둑맞은 버튼이 없다")
	assert_false(game.player.stolen_buttons.menu_open)


# --- 규칙 4: 보스전 밖으로 새지 않는다 ---

func test_boss_dormant_or_outside_never_steals() -> void:
	await _start()
	await _quiet()
	var ar := game.bugworld.arena
	var boss := ar.active_boss()
	var p := game.player
	assert_true(boss.dormant)
	# 방 밖(문 앞)에서 오래 서 있어도(보스는 잠든 채) 아무것도 훔치지 않는다
	_put(p, BugLayout.ARENA_FRONT)
	await wait_seconds(3.0)
	assert_true(p.stolen_buttons.stolen().is_empty())
	assert_eq(boss.steals, 0)
	# 방 밖에서 쏜 공격은 무효이고 보스를 깨우지 않는다
	var info := DamageInfo.create(5000.0, DamageInfo.Kind.GUN, p)
	assert_true(boss.attack_from_outside(info))
	boss.receive_hit(info, null)
	assert_true(boss.dormant, "방 밖 공격은 보스를 깨우지 못한다")
	assert_eq(boss.hp, boss.data.max_hp, "방 밖 공격은 체력을 깎지 못한다")




# --- 구르기로 훔치기를 지키는 시간 ---

func _steal_attack(boss: ErrorBoss) -> EnemyAttackData:
	for a in boss.data.attacks:
		if a.id == ErrorBoss.STEAL_ID:
			return a
	return null


## 훔치기 전조가 roll_at(0..1)만큼 찼을 때 구르면 지키는가. true면 버튼을 도둑맞았다.
func _steal_trial(boss: ErrorBoss, roll_at: float) -> bool:
	var p := game.player
	p.stolen_buttons.clear()
	p.stats.stamina = p.stats.max_stamina
	boss._cooldowns.clear()
	boss._spawn_grace = 0.0
	boss.target = p
	boss._sees_target = true
	boss._start_attack(_steal_attack(boss))
	var t := 0.0
	while boss.reach_progress() < roll_at and t < 3.0 and boss.state == Enemy.State.ATTACK:
		await wait_physics_frames(1)
		t += 1.0 / 60.0
	if roll_at >= 0.0:
		p.try_dodge()
	await wait_seconds(1.6)
	var stolen := not p.stolen_buttons.stolen().is_empty()
	boss._end_attack(false)
	boss._set_state(Enemy.State.IDLE)
	return stolen


func test_steal_telegraph_roll_timing_matches_what_the_screen_says() -> void:
	var st := await _fight_ready()
	var boss: ErrorBoss = st[1]
	var p := game.player
	boss._spawn_grace = 9999.0
	var rows: Array[String] = []
	var early_guarded := false
	for at in [0.05, 0.3, 0.6, 0.75, 0.85, 0.92, 0.97]:
		# 보스와 떨어져 서서 구르기 방향 영향이 없게 한다
		_put(p, Vector2(boss.global_position.x, boss.global_position.z) + Vector2(0, 9), 0.0)
		await wait_physics_frames(20)
		var stolen: bool = await _steal_trial(boss, at)
		rows.append("전조 %d%%에 구르면 → %s" % [int(at * 100.0), "도둑맞음" if stolen else "지킴"])
		if at <= 0.6 and not stolen:
			early_guarded = true
	print("[훔치기 전조 구르기] 구르기 무적 %.2f초 / 전조 %.1f초\n  %s" % [Player.DODGE_IFRAMES, _steal_attack(boss).windup, "\n  ".join(rows)])
	# 화면 문구 「오류가 버튼을 노린다 — 구르면 지킨다」는 전조 중 언제 굴러도 지킨다고 읽힌다.
	assert_true(early_guarded, "전조 앞쪽 60% 안에 구르면 지킨다(화면은 끝까지 차기 전에 구르면 지킨다고 말한다)")
	for r: String in rows:
		assert_true(r.ends_with("지킴"), "전조 중 언제 굴러도 지킨다: " + r)


## 전조가 시작되기 전에 미리 굴러 둔 것은 치지 않는다(전조가 시작된 뒤 구르기를 시작해야 지킨다). 구르지 않으면 훔친다.
func test_steal_roll_before_telegraph_does_not_count() -> void:
	var st := await _fight_ready()
	var boss: ErrorBoss = st[1]
	var p := game.player
	_put(p, Vector2(boss.global_position.x, boss.global_position.z) + Vector2(0, 9), 0.0)
	await wait_physics_frames(20)
	# 구르지 않으면 훔친다
	var stolen_idle: bool = await _steal_trial(boss, -1.0)
	assert_true(stolen_idle, "구르지 않으면 버튼을 도둑맞는다")
	boss._spawn_grace = 9999.0
	# 굴러 둔 직후(무적이 아직 남은 때) 전조가 시작되면, 그 구르기로는 못 지킨다
	_put(p,Vector2(boss.global_position.x, boss.global_position.z) + Vector2(0, 9), 0.0)
	await wait_physics_frames(40)
	p.stolen_buttons.clear()
	p.stats.stamina = p.stats.max_stamina
	assert_true(p.try_dodge(), "구른다")
	await wait_physics_frames(2)
	assert_true(p.is_invulnerable(), "아직 구르는 중")
	boss._cooldowns.clear()
	boss._spawn_grace = 0.0
	boss.target = p
	boss._sees_target = true
	boss._start_attack(_steal_attack(boss))
	assert_false(boss.rolled_since_reach(p), "전조 전에 구른 것은 치지 않는다")
	await wait_seconds(1.6)
	assert_false(p.stolen_buttons.stolen().is_empty(), "전조 전에 미리 굴러 둔 것으로는 못 지킨다")
	boss._end_attack(false)
	boss._set_state(Enemy.State.IDLE)


# --- 숫자: Lv 230 안팎 캐릭터(전설 무기)로 보스가 몇 분 걸리고 몇 대 맞으면 쓰러지는가 ---

func _aim_at(p: Player, target: Vector3) -> void:
	var from := p.get_aim_transform().origin
	var d := target - from
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())


func test_numbers_live_dps_and_incoming_damage_lv230() -> void:
	var st := await _fight_ready()
	var ar: ErrorArena = st[0]
	var boss: ErrorBoss = st[1]
	var p := game.player
	# Lv 230 캐릭터: 능력 포인트의 절반(343)을 기교에, 전설 소총
	GameState.progress.level = 230
	GameState.progress.unspent_points = 343
	GameState.progress.allocate(PlayerProgress.Stat.DEX, 343)
	var item := WeaponItem.create(&"rifle_bfa3", ItemRarity.Tier.LEGENDARY)
	GameState.equip_item(item)
	p.weapons.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_seconds(1.0)
	var php := GameState.progress.max_hp()
	var gun := p.weapons.current_gun()
	assert_not_null(gun)
	# 들어오는 피해를 센다(맞는 값 목록). 플레이어는 죽지 않게 체력만 넉넉히 두고 맞은 만큼을 따로 센다.
	var hits: Array[float] = []
	var on_hit := func(amount: float, _pos: Vector3, _blocked: bool) -> void:
		hits.append(amount)
	GameEvents.player_damaged.connect(on_hit)
	boss._spawn_grace = 0.0
	var hp0 := boss.hp
	var sec := 0.0
	var fired_ammo := 0
	var steal_logged := 0
	_press(&"fire")
	var rounds := 0
	while sec < 60.0:
		_tank(p)
		p.ammo.counts[gun.data.ammo_type] = 9999 if "ammo_type" in gun.data else 0
		# 보스에게서 12m 떨어진 곳을 지킨다
		var bp := Vector2(boss.global_position.x, boss.global_position.z)
		var pp := Vector2(p.global_position.x, p.global_position.z)
		if not ar.player_inside(p):
			_put(p, Vector2(ar.center.x, ar.center.z) + Vector2(0, 12), PI)
		_aim_at(p, boss.global_position + Vector3.UP * 1.6)
		await wait_physics_frames(1)
		sec += 1.0 / 60.0
	_press(&"fire", false)
	GameEvents.player_damaged.disconnect(on_hit)
	var dealt := hp0 - boss.hp
	var dps := dealt / sec
	var ttk := boss.data.max_hp / maxf(dps, 1.0) / 60.0
	var sum := 0.0
	var by := {}
	for h in hits:
		sum += h
		by[int(h)] = int(by.get(int(h), 0)) + 1
	print("[Lv230 실전] 소총(전설)+기교 절반 DPS %.0f/초(맞힘 100%% 가정에 가까움) → 오류 체력 %d를 %.1f분에 잡는다" % [dps, int(boss.data.max_hp), ttk])
	print("[Lv230 실전] 60초 동안 맞은 횟수 %d, 합계 %d (분당 %d), 피해별 횟수 %s, 훔친 횟수 %d, 캐릭터 최대 체력(체력 포인트 0) %d → 가장 센 한 방 900이면 %d번" % [
		hits.size(), int(sum), int(sum), by, boss.steals, int(php), ceili(php / 900.0)])
	assert_gt(dealt, 0.0, "소총으로 보스에게 피해를 준다")


# --- 몬스터 고장: 복제된 고블린이 남아 쌓이지 않는가 ---

func _count_copies() -> int:
	var n := 0
	for e in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if is_instance_valid(e) and e is BugMonster and (e as BugMonster).is_copy and not (e as Node).is_queued_for_deletion():
			n += 1
	return n


## 복제본은 무리(EncounterGroup)가 아닌 곳에서 생긴다. 무리를 처음으로 되돌리거나(휴식·사망·멀어짐) 치우면 복제본도 같이 사라져야 한다.
func test_clone_goblin_copies_vanish_when_the_group_resets() -> void:
	await _start(RegionDB.BUG, "Supply_broken_plain")
	await _quiet()
	var bw := game.bugworld
	var group: EncounterGroup = null
	for g in bw.encounters_node.groups:
		if g.roster().has(&"clone_goblin"):
			group = g
			break
	assert_not_null(group, "복제된 고블린 무리가 있다")
	if group == null:
		return
	var cycles_rows: Array[String] = []
	var carried := 0
	for cycle in 3:
		group.reset()
		await wait_physics_frames(4)
		var hurt := 0
		for m in group.members:
			if is_instance_valid(m) and m is BugMonster:
				(m as BugMonster)._spawn_grace = 0.0
				m._apply_damage(m.data.max_hp * 0.6, null, Hurtbox.Zone.NORMAL)
				hurt += 1
		await wait_physics_frames(4)
		var copies := _count_copies()
		# 한 마리가 두 번 갈라지지 않는다
		for m in group.members:
			if is_instance_valid(m) and m is BugMonster:
				m._apply_damage(m.data.max_hp * 0.1, null, Hurtbox.Zone.NORMAL)
		await wait_physics_frames(3)
		var copies_after_more_hits := _count_copies()
		cycles_rows.append("%d번째: 맞은 원본 %d → 복제본 %d (더 때린 뒤 %d)" % [cycle + 1, hurt, copies, copies_after_more_hits])
		assert_le(copies_after_more_hits - carried, hurt, "한 마리당 복제본은 하나뿐이다(더 때려도 또 갈라지지 않는다)")
		carried = copies_after_more_hits
	print("[복제 고블린] 무리를 되돌릴 때마다 복제본이 남는가\n  " + "\n  ".join(cycles_rows))
	group.reset()
	await wait_physics_frames(6)
	assert_eq(_count_copies(), 0, "무리를 처음으로 되돌리면 복제본도 같이 사라진다(안 그러면 휴식·멀어짐마다 복제본이 쌓인다)")


func _spawn_mon(id: StringName, at: Vector2) -> BugMonster:
	var e := EnemyBody.create(id) as BugMonster
	game.bugworld.add_child(e)
	e.global_position = game.bugworld.ground_point(at) + Vector3.UP * 0.2
	e.home_position = e.global_position
	e.reset_physics_interpolation()
	return e


## 회색 몬스터 7종을 실제로 20초씩 싸우게 해, 종마다 자기 고장 패턴이 나오는지, 와이어프레임이 안 그려진 채 공격하지 않는지 본다.
func test_live_species_patterns_and_wire_ghost_never_attacks_unseen() -> void:
	await _start(RegionDB.BUG, "Supply_broken_plain")
	await _quiet()
	game.bugworld.encounters_node.process_mode = Node.PROCESS_MODE_DISABLED
	var p := game.player
	var base := BugLayout.BEACONS[&"broken_plain"] + Vector2(0, 30)
	var rows: Array[String] = []
	for id: StringName in BugSpecies.ALL:
		_put(p, base, PI)
		_tank(p)
		await wait_physics_frames(4)
		var m := _spawn_mon(id, base + Vector2(0, -13))
		await wait_physics_frames(4)
		m.alert(p)
		var used := {}
		var unseen_attacks := 0
		var t := 0.0
		var min_d := INF
		var hit_log: Array[float] = []
		var on_hit := func(a: float, _pos: Vector3, _b: bool) -> void:
			hit_log.append(a)
		GameEvents.player_damaged.connect(on_hit)
		while t < 20.0 and is_instance_valid(m) and m.is_alive():
			_tank(p)
			await wait_physics_frames(3)
			t += 3.0 / 60.0
			p.yaw = atan2(-(m.global_position.x - p.global_position.x), -(m.global_position.z - p.global_position.z))
			if m._attack != null:
				used[m._attack.id] = true
				if id == &"wire_ghost" and m.state == Enemy.State.ATTACK and not m.is_drawn():
					unseen_attacks += 1
			min_d = minf(min_d, m.global_position.distance_to(p.global_position))
		GameEvents.player_damaged.disconnect(on_hit)
		rows.append("%s: 쓴 공격 %s, 가장 가까이 %.1fm, 나를 맞힌 횟수 %d, 건너뛴 횟수 %d, 보이지 않는 채 공격한 프레임 %d" % [id, used.keys(), min_d, hit_log.size(),
			m.skips if is_instance_valid(m) else -1, unseen_attacks])
		assert_eq(unseen_attacks, 0, "%s가 안 그려진 채로 공격하지 않는다" % id)
		assert_gt(float(used.size()), 0.0, "%s가 20초 동안 한 번은 공격했다" % id)
		if is_instance_valid(m):
			m.queue_free()
		await wait_frames(2)
	print("[회색 몬스터 20초 실전]\n  " + "\n  ".join(rows))
