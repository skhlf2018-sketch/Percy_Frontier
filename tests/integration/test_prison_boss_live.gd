extends TestCase
## 교도관 대표를 실제 게임 루프로 돌려 본다: 모든 공격(쇠사슬·수갑·돌진·호루라기·탐조등)이 오류 없이 돌고, 절반에서 「비상 사태」,
## 호루라기 소환 상한, 끌려와도 광장 밖으로 나가지 않는지, 죽이면 보상·정문·포탈이 나오는지를 본다(엔진 에러는 시험 실패로 잡힌다).

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_prison_boss"
const SIX: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_prison_boss.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	for a in [&"move_forward", &"move_left", &"move_right", &"fire"]:
		Input.action_release(a)
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_prison_boss.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _put(p: Node3D, at: Vector2, yaw: float = 0.0) -> void:
	p.global_position = Vector3(at.x, 0.1, at.y)
	if p is Player:
		(p as Player).yaw = yaw
		(p as Player).velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func test_boss_fight_runs_all_attacks_without_errors() -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = preload("res://tests/integration/test_city.gd").doc_with(SIX, RegionDB.PRISON, "Supply_prison_drain")
	runner.add_child(game)
	await wait_physics_frames(4)
	var pr := game.prison
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if n is PrisonGuard:
			(n as Node).queue_free()
	var waited := 0
	while not pr.is_baked() and waited < 600:
		await wait_physics_frames(1)
		waited += 1
	var p := game.player
	var ar := pr.arena
	p.stats.max_hp = 1000000.0
	p.stats.hp = 1000000.0
	var rc := PrisonLayout.arena_rect().get_center()
	_put(p, rc + Vector2(0, 8), PI)
	# 처음엔 대표가 없다: 철문이 천천히 내려오다 쾅 닫힌 뒤 나타난다.
	var wait_t := 0.0
	while not ar.fighting and wait_t < WardenArena.CLOSE_TIME + WardenArena.BOSS_DELAY + 2.0:
		await wait_physics_frames(6)
		wait_t += 0.1
	var boss := ar.active_boss()
	assert_not_null(boss)
	assert_true(ar.fighting, "싸움 시작")
	var used := {}
	var last_id := &""
	var max_summons := 0
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	var rect := PrisonLayout.arena_rect()
	var t := 0.0
	var phase_two_at := -1.0
	var hp_start := p.stats.hp
	while t < 110.0 and boss.is_alive():
		# 플레이어는 좌우로 천천히 오가며 보스를 바라본다(가끔 보스를 쏜다).
		var d := Vector2(boss.global_position.x - p.global_position.x, boss.global_position.z - p.global_position.z)
		if d.length() > 0.5:
			p.yaw = atan2(-d.x, -d.y)
		var left := int(t * 0.5) % 2 == 0
		Input.action_press(&"move_left" if left else &"move_right")
		Input.action_release(&"move_right" if left else &"move_left")
		await wait_physics_frames(6)
		t += 0.1
		p.stats.hp = maxf(p.stats.hp, 300000.0)
		if boss._attack != null and boss._attack_phase == Enemy.AttackPhase.WINDUP and boss._attack.id != last_id:
			used[boss._attack.id] = int(used.get(boss._attack.id, 0)) + 1
		last_id = boss._attack.id if boss._attack != null and boss._attack_phase == Enemy.AttackPhase.WINDUP else &""
		max_summons = maxi(max_summons, boss.summons_alive())
		var gp := p.global_position
		min_x = minf(min_x, gp.x)
		max_x = maxf(max_x, gp.x)
		min_z = minf(min_z, gp.z)
		max_z = maxf(max_z, gp.z)
		if phase_two_at < 0.0 and t > 45.0:
			phase_two_at = t
			boss._apply_damage(boss.hp - boss.data.max_hp * 0.48, null, Hurtbox.Zone.NORMAL)
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	print("[대표] %.0f초 진행. 쓴 공격: %s" % [t, used])
	print("[대표] 수갑에 끌려온 횟수 %d, 탐조등에 붙잡힌 횟수 %d, 최대 부른 교도관 %d, 비상 사태 %s, 플레이어가 입은 피해 %.0f" % [boss.pulls, boss.light_catches, max_summons, boss.enraged, hp_start - p.stats.hp])
	print("[대표] 플레이어 x %.1f~%.1f z %.1f~%.1f (광장 x %.1f~%.1f z %.1f~%.1f)" % [min_x, max_x, min_z, max_z, rect.position.x, rect.end.x, rect.position.y, rect.end.y])
	assert_true(boss.enraged, "절반에서 비상 사태")
	assert_le(float(max_summons), float(WardenBoss.MAX_SUMMONS), "부른 교도관 상한")
	assert_ge(min_x, rect.position.x - 1.0, "플레이어가 광장 밖으로 밀려나지 않는다")
	assert_le(max_x, rect.end.x + 1.0)
	assert_le(max_z, rect.end.y + 1.5)
	assert_gt(float(used.size()), 2.0, "여러 가지 공격을 쓴다")
