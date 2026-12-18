extends TestCase
## 세비(감옥)를 교도관이 살아 있는 채로 돌려 본다: 교도관 종마다 싸우고 전리품을 내는지, 경보가 울렸다 풀리는지(지원 상한),
## 계속 죽어도 다시 살아나는지, 거점에서 쉬면 보급이 되는지. 엔진 에러가 나면 시험 실패로 잡힌다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_prison_live"
const SIX: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_prison_live.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_prison_live.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(checkpoint: String = "Supply_prison_cell") -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = preload("res://tests/integration/test_city.gd").doc_with(SIX, RegionDB.PRISON, checkpoint)
	runner.add_child(game)
	await wait_physics_frames(4)


func _put(p: Node3D, at: Vector2, yaw: float = 0.0) -> void:
	p.global_position = Vector3(at.x, 0.1, at.y)
	if p is Player:
		(p as Player).yaw = yaw
		(p as Player).velocity = Vector3.ZERO
	else:
		p.rotation.y = yaw
	p.reset_physics_interpolation()


func _guards() -> Array[PrisonGuard]:
	var out: Array[PrisonGuard] = []
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if is_instance_valid(n) and n is PrisonGuard:
			out.append(n)
	return out


func _quiet() -> void:
	for g in _guards():
		g.queue_free()
	await wait_frames(2)


func _tough() -> void:
	game.player.stats.max_hp = 10000000.0
	game.player.stats.hp = 10000000.0


## 교도관 종마다: 플레이어를 쫓아 실제로 때리고(체력이 줄어든다), 쓰러지면 전리품을 낸다.
func test_each_guard_species_fights_and_drops_loot() -> void:
	await _start("Supply_prison_drain")
	var pr := game.prison
	await _quiet()
	game.prison.alarm.process_mode = Node.PROCESS_MODE_DISABLED
	_tough()
	var yard := PrisonLayout.cell_center(Vector2i(3, 9))
	for id in PrisonSpecies.ALL:
		_tough()
		var g := EnemyBody.create(id) as PrisonGuard
		assert_not_null(g, String(id))
		if g == null:
			continue
		pr.add_child(g)
		var at := yard + Vector2(0, 0)
		if g.is_tower():
			# 사수는 탑 위에서 움직이지 않는다: 마당 한가운데에서 올려다 본다(경보가 울린 것으로 치고 알린다).
			at = PrisonLayout.cell_center(Vector2i(0, 8))
			g.global_position = Vector3(at.x, PrisonLayout.OUTDOOR_H + 0.2, at.y)
			g.reset_physics_interpolation()
			_put(game.player, PrisonLayout.cell_center(Vector2i(3, 9)))
		else:
			_put(g, at, 0.0)
			_put(game.player, at + Vector2(0, -7), PI)
		await wait_physics_frames(3)
		var hp0 := game.player.stats.hp
		g._spawn_grace = 0.0
		g.alert(game.player)
		var hit := false
		var pickups0 := _pickup_count()
		for i in 60 * 9:
			await wait_physics_frames(1)
			if game.player.stats.hp < hp0 - 0.5:
				hit = true
				break
		print("[교도관] %s Lv %d: 9초 안에 때렸나 %s (체력 %.0f → %.0f)" % [id, g.data.level, hit, hp0, game.player.stats.hp])
		if id != &"tower_gunner":
			assert_true(hit, "%s: 쫓아와 실제로 때린다" % id)
		# 쓰러뜨린다 → 전리품(앞 교도관의 전리품을 그사이 주워 수가 줄 수 있으니, 쓰러뜨리기 바로 전에 다시 센다)
		pickups0 = _pickup_count()
		g._apply_damage(g.hp + 10.0, null, Hurtbox.Zone.NORMAL)
		await wait_physics_frames(6)
		assert_false(g.is_alive(), "%s: 쓰러진다" % id)
		assert_gt(float(_pickup_count()), float(pickups0), "%s: 전리품(은화 등)을 낸다" % id)
		await wait_seconds(0.4)


func _pickup_count() -> int:
	return tree().root.find_children("*", "Pickup", true, false).size()


## 교도관이 살아 있는 마당에서 들켜 경보가 울리고, 환기구로 숨으면 풀린다. 지원 상한(동시 3·경보당 6)을 넘지 않는다.
func test_live_alarm_cycle_then_hide_in_vent() -> void:
	await _start("Supply_prison_drain")
	var pr := game.prison
	var al := pr.alarm
	_tough()
	# 마당 한가운데(탐조등·순찰 교도관이 있다)에서 들킬 때까지 기다린다.
	_put(game.player, PrisonLayout.cell_center(Vector2i(4, 10)))
	var raised := false
	var max_alive := 0
	for i in 60 * 45:
		await wait_physics_frames(1)
		max_alive = maxi(max_alive, al.reinforcements_alive())
		assert_le(float(al.spawned_this_alarm), float(PrisonAlarm.MAX_PER_ALARM), "경보당 지원 상한")
		if al.is_active():
			raised = true
		if raised and i > 60 * 20:
			break
	print("[경보] 울림 %s, 최대 동시 지원 %d, 이번 경보 지원 %d, 울린 횟수 %d" % [raised, max_alive, al.spawned_this_alarm, al.raise_count])
	assert_true(raised, "마당에 서 있으면 들킨다")
	assert_le(float(max_alive), float(PrisonAlarm.MAX_ALIVE), "동시에 살아 있는 지원은 상한까지")
	# 환기구로 도망쳐 숨는다(웅크리고 가만히): 경보가 풀리고 교도관이 포기해야 한다.
	_put(game.player, PrisonLayout.cell_center(Vector2i(9, 17)))
	game.player.stats.hp = game.player.stats.max_hp
	var calmed_at := -1.0
	for i in 60 * 60:
		await wait_physics_frames(1)
		if not al.is_active():
			calmed_at = float(i) / 60.0
			break
	print("[경보] 환기구에 숨은 뒤 풀리기까지 %.1f초" % calmed_at)
	assert_gt(calmed_at, -0.5, "숨으면 경보가 풀린다(18초 + 여유)")
	assert_lt(calmed_at, PrisonAlarm.CALM_TIME + 10.0, "너무 오래 걸리지 않는다")
	# 교도관도 6초 뒤에는 쫓기를 그만둔다(환기구 입구에서 기다리는 일이 없다).
	await wait_seconds(PrisonGuard.HIDE_GIVE_UP + 3.0)
	# 감시견은 냄새로 찾는 종이라 환기구 출구에서 기다린다(어그로 규칙: 30걸음 넘게 떨어지면 풀린다). 손전등 교도관만 센다.
	var still := 0
	for g in _guards():
		if g.is_alive() and g.is_engaged() and not g.is_tower() and not g.is_sniffer():
			still += 1
			print("[경보]   쫓는 중: %s 칸 %s 플레이어까지 %.1fm 지원 %s 어그로 %s" % [g.data.id, PrisonLayout.cell_at(Vector2(g.global_position.x, g.global_position.z)),
				g.global_position.distance_to(game.player.global_position), g.is_reinforcement, g.state])
	print("[경보] 환기구에 숨은 지 %.0f초 뒤에도 쫓는 교도관: %d" % [calmed_at + PrisonGuard.HIDE_GIVE_UP + 3.0, still])
	assert_eq(still, 0, "숨은 사람을 찾지 못하면 손전등 교도관은 쫓기를 그만둔다")


## 계속 죽어도(경보 중이든 정문 길이든 광장이든) 거점에서 다시 살아나 다시 시작할 수 있다.
## 배수구 그늘에서 살아난 직후 서 있으면 순찰 교도관 손전등에 곧바로 걸릴 수 있으므로(경보가 감옥 전체로 번진다), 웅크려 숨는다.
func test_dying_repeatedly_respawns_at_checkpoint_and_can_hide() -> void:
	await _start("Supply_prison_drain")
	var pr := game.prison
	var spots := [PrisonLayout.cell_center(Vector2i(5, 9)), PrisonLayout.arena_rect().get_center() + Vector2(0, 6),
		PrisonLayout.cell_center(Vector2i(4, 10)), PrisonLayout.cell_center(Vector2i(9, 17))]
	for round in 4:
		_put(game.player, spots[round % spots.size()], PI)
		await wait_physics_frames(30)
		game.player.stats.take_damage(99999999.0)
		await wait_seconds(0.5)
		assert_false(pr.alarm.is_active(), "죽으면 경보는 그친다(%d번째)" % (round + 1))
		assert_false(pr.arena.is_gate_locked(), "죽으면 광장 철문이 열린다(%d번째)" % (round + 1))
		await wait_seconds(Game.RESPAWN_DELAY)
		assert_true(game.player.alive, "%d번째 죽음 뒤 다시 살아난다" % (round + 1))
		assert_eq(game.region.region_id(), RegionDB.PRISON)
		var at := Vector2(game.player.global_position.x, game.player.global_position.z)
		assert_true(PrisonLayout.is_floor(PrisonLayout.cell_at(at)), "감옥 바닥 위에서 살아난다")
		assert_eq(game.checkpoint_point, pr.drain_supply)
		# 살아나자마자 웅크리면 그늘에 숨어 들키지 않는다(서 있으면 순찰 교도관에게 곧바로 걸릴 수 있다).
		Input.action_press(&"crouch")
		await wait_seconds(8.0)
		Input.action_release(&"crouch")
		assert_false(pr.alarm.is_active(), "그늘에서 웅크리면 경보가 다시 울리지 않는다(%d번째)" % (round + 1))
		var p0 := game.player.global_position
		Input.action_press(&"move_forward")
		await wait_seconds(0.5)
		Input.action_release(&"move_forward")
		assert_true(game.player.global_position.distance_to(p0) > 0.5, "살아난 뒤 곧바로 움직일 수 있다")


## 거점(깨어난 감방·죄수 은신처·배수구 그늘)에서 쉬면 체력·탄약이 찬다 — 감옥 밖으로 못 나가도 보급이 된다.
func test_rest_at_each_supply_point_resupplies() -> void:
	await _start("Supply_prison_cell")
	var pr := game.prison
	await _quiet()
	for sp: SupplyPoint in [pr.cell_supply, pr.hideout_supply, pr.drain_supply]:
		_put(game.player, Vector2(sp.global_position.x, sp.global_position.z))
		await wait_physics_frames(3)
		var primary := game.player.weapons.primary
		game.player.ammo.counts[primary.ammo_type] = 0
		game.player.stats.hp = 1.0
		game.player._last_combat = -1000.0
		game.rest_at(game.player, sp)
		assert_gt(int(game.player.ammo.counts[primary.ammo_type]), 0, "%s: 쉬면 탄약이 찬다" % sp.label_text)
		assert_eq(game.player.stats.hp, game.player.stats.max_hp, "%s: 쉬면 체력이 찬다" % sp.label_text)
	# 은신처에는 대장간(땜쟁이)과 금전점(동전쥐)이 있다.
	var npcs := 0
	for n in pr.find_children("*", "TownNpc", true, false):
		npcs += 1
	print("[은신처] 마을 사람 수 %d" % npcs)
	assert_ge(float(npcs), 2.0, "은신처에 대장장이와 환전상이 있다")


## 감시탑 사수: 탑 위에서 마당의 플레이어를 쏜다. 경보 중이거나 탐조등에 걸렸을 때만 본다. 담 가까이(탑 바로 밑)는 못 맞힌다(사각지대)는 것도 숫자로 본다.
func test_tower_gunner_shoots_from_the_wall_when_alarm_is_on() -> void:
	await _start("Supply_prison_drain")
	var pr := game.prison
	_tough()
	for g in _guards():
		if not g.is_tower():
			g.queue_free()
	await wait_frames(2)
	var tower: PrisonGuard = null
	for g in _guards():
		if g.is_tower() and g.global_position.x < 0.0:
			tower = g
	assert_not_null(tower, "서쪽 탑 사수")
	if tower == null:
		return
	var results := {}
	for dist: float in [6.0, 12.0, 20.0, 30.0]:
		# 사수 쪽 탐조등을 멈춰 두고(빛 대신 경보로 보게 한다), 마당에서 사수까지 dist m 떨어진 곳에 선다.
		var at := Vector2(tower.global_position.x + dist, tower.global_position.z)
		_put(game.player, at)
		await wait_physics_frames(3)
		pr.alarm.raise(game.player.global_position, "시험")
		tower.alert(game.player)
		var hp0 := game.player.stats.hp
		var shot := false
		for i in 60 * 7:
			await wait_physics_frames(1)
			pr.alarm.calm_left = PrisonAlarm.CALM_TIME
			# 장소 발견 경험치로 레벨이 오르면 최대 체력이 다시 계산된다. 몬스터 공격력 2배(EnemyPower) 뒤로는 그 체력으로
			# 두세 발이면 붙잡혀 감방으로 가(교도관이 처음으로 돌아가) 시험이 끊기므로 다시 넉넉히 둔다.
			if game.player.stats.max_hp < 1000000.0:
				_tough()
				hp0 = game.player.stats.hp
			if game.player.stats.hp < hp0 - 1.0:
				shot = true
				break
		results[dist] = shot
		pr.alarm.calm(true)
		tower.reset_physics_interpolation()
		await wait_physics_frames(5)
	print("[사수] 거리별로 7초 안에 맞았나: %s" % [results])
	assert_true(bool(results[20.0]) or bool(results[30.0]), "마당 한가운데(20~30m)에서는 탑 사수가 맞힌다")
