extends TestCase
## (임시 점검, 커밋하지 않음) 실제 피라미드에서 스핑크스·미믹을 실제 총으로 확인

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_qa7a"

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_qa7a.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	Input.action_release(&"move_forward")
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_qa7a.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _defeated_doc() -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "모래"
	GameState.record_boss(&"mire_maw", "seen")
	GameState.record_boss(&"mire_maw", "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(RegionDB.SEDIA),
		"state": GameState.to_dict(), "player": {}, "checkpoint": "Supply_sedia_gate", "time": 10.0}}
	GameState.reset_session()
	return doc


func _start_pyramid() -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = _defeated_doc()
	runner.add_child(game)
	await wait_physics_frames(6)
	game.change_region(RegionDB.PYRAMID)
	await wait_physics_frames(10)


func _place(p: Player, at: Vector3, look_at := Vector3.INF) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	if look_at != Vector3.INF:
		TestWorld.aim_at(p, look_at)


func _hold(p: Player, frames: int) -> void:
	for i in frames:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp


func _fire(p: Player, seconds: float) -> void:
	p.weapons.press_trigger()
	for i in int(seconds * 60.0):
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		p.weapons.press_trigger()
	p.weapons.release_trigger()


func test_sphinx_real_fire() -> void:
	await _start_pyramid()
	var arena := game.pyramid.arena
	var boss := arena.boss
	var p := game.player
	print("QA door_center=", arena.door_center, " normal=", arena.door_normal, " boss=", boss.global_position, " rect=", arena.rect)
	# 1) 방 밖 통로에서 실제 총
	var outside := arena.door_center + arena.door_normal * 6.0
	_place(p, outside + Vector3.UP * 0.1, boss.global_position + Vector3.UP * 2.0)
	await _hold(p, 10)
	var ammo0: Variant = null
	var hp0 := boss.hp
	await _fire(p, 2.0)
	print("QA outside fire: boss.hp %s -> %s nullified=%d dormant=%s fighting=%s ammo=%s" % [hp0, boss.hp, boss.nullified_hits, boss.dormant, arena.fighting, ammo0])
	assert_eq(boss.hp, hp0, "방 밖 총격은 피해 0")
	assert_true(boss.dormant, "방 밖 총격은 깨우지 않는다")
	# 문턱(문 가운데)에서도
	_place(p, arena.door_center + Vector3.UP * 0.1, boss.global_position + Vector3.UP * 2.0)
	await _hold(p, 6)
	await _fire(p, 1.5)
	print("QA doorway fire: boss.hp %s nullified=%d dormant=%s" % [boss.hp, boss.nullified_hits, boss.dormant])
	assert_eq(boss.hp, hp0)
	assert_true(boss.dormant)
	# 2) 방 안으로 들어서면 잠긴다
	_place(p, arena.door_center - arena.door_normal * 2.0 + Vector3.UP * 0.1, boss.global_position)
	await _hold(p, 30)
	print("QA inside: fighting=%s gate_locked=%s minions=%d guarded=%s" % [arena.fighting, arena.is_gate_locked(), boss.minions_alive(), boss.guarded])
	assert_true(arena.fighting)
	assert_true(arena.is_gate_locked())
	# 결계 안: 일반 공격(앞발 할퀴기)을 하는가
	var used := {}
	boss.state_changed.connect(func(_s: int) -> void:
		if boss._attack:
			used[boss._attack.id] = true)
	# 보스 앞 3m에 선다(결계 중)
	var claw_hits := 0
	_place(p, boss.global_position + Vector3(0, 0.1, 3.0), boss.global_position)
	var hp_start := p.stats.hp
	for i in 600:
		await wait_physics_frames(1)
		if boss.minions_alive() > 0:
			# 소환수 때문에 죽지 않게
			pass
		if p.stats.hp < p.stats.max_hp * 0.6:
			p.stats.hp = p.stats.max_hp
		if used.has(&"claw_swipe"):
			break
	print("QA guarded=%s used attacks=%s" % [boss.guarded, used.keys()])
	assert_true(used.has(&"claw_swipe"), "결계 중에도 일반 공격")
	# 3) 소환수를 다 잡고 방 안에서 실제 총
	for m in boss.minions:
		if is_instance_valid(m) and m.is_alive():
			m._apply_damage(m.hp + 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
	await _hold(p, 5)
	print("QA after minions dead: guarded=%s" % boss.guarded)
	assert_false(boss.guarded)
	# 4) 벌 피해와 일반 공격 피해 비교
	boss._cancel_quiz()
	_place(p, boss.global_position + Vector3(0, 0.1, 2.5), boss.global_position)
	boss.state = Enemy.State.IDLE
	await _hold(p, 3)
	var before := p.stats.hp
	boss._riddle_penalty()
	var penalty := before - p.stats.hp
	print("QA penalty damage=", penalty, " claw=", boss.penalty_damage() / Sphinx.PENALTY_NORMAL_MULT, " difficulty=", Settings.difficulty_params().damage_taken)
	var claw_base := 28.0 * float(Settings.difficulty_params().damage_taken)
	assert_near(penalty, claw_base * 2.0, 0.5, "벌은 일반 공격의 2배")
	# 5) 방 안에서 쏘면 피해가 들어간다
	boss.hp = boss.data.max_hp if "max_hp" in boss.data else boss.hp
	_place(p, boss.global_position + Vector3(0, 0.1, 9.0), boss.global_position + Vector3.UP * 1.8)
	await _hold(p, 10)
	var h1 := boss.hp
	await _fire(p, 2.0)
	print("QA inside fire: boss.hp %s -> %s guarded=%s window=%s" % [h1, boss.hp, boss.guarded, boss.window_left()])
	assert_lt(boss.hp, h1, "방 안에서 쏘면 맞는다")


func test_mimic_room_real() -> void:
	await _start_pyramid()
	var py := game.pyramid
	var room := py.rooms[0]
	for i in 10:
		await wait_physics_frames(1)
		if room.mimic:
			break
	var mimic := room.mimic as ChestMimic
	var p := game.player
	var inside := room.door_center - room.door_normal * 3.0
	_place(p, inside + Vector3.UP * 0.2, mimic.global_position)
	await _hold(p, 10)
	var near := mimic.global_position + (inside - mimic.global_position).normalized() * 2.4
	_place(p, Vector3(near.x, 0.2, near.z), mimic.global_position)
	await _hold(p, 12)
	print("QA mimic awake=%s locked=%s" % [not mimic.disguised, room.is_locked])
	var used := {}
	var hits := 0
	mimic.state_changed.connect(func(_s: int) -> void:
		if mimic._attack:
			used[mimic._attack.id] = true)
	for i in 900:
		var before := p.stats.hp
		await wait_physics_frames(1)
		if p.stats.hp < before:
			hits += 1
		p.stats.hp = p.stats.max_hp
	print("QA mimic hits=%d attacks=%s overhead_health=%s name_tag=%s label='%s' hidden=%s" % [hits, used.keys(), mimic.shows_overhead_health(), mimic.shows_name_tag(), mimic.display_label(), mimic.hidden_from_hud()])
	assert_gt(hits, 0, "미믹이 실제로 문다")
	assert_false(mimic.shows_overhead_health(), "깨어난 뒤에도 체력바가 없어야 한다(사장님 결정)")


func test_sphinx_los_debug() -> void:
	await _start_pyramid()
	var arena := game.pyramid.arena
	var boss := arena.boss
	var p := game.player
	var space := game.pyramid.get_world_3d().direct_space_state
	for dist: float in [1.0, 3.0, 6.0, 10.0]:
		var from := arena.door_center + arena.door_normal * dist + Vector3.UP * 1.6
		var to := boss.global_position + Vector3.UP * 2.0
		var q := PhysicsRayQueryParameters3D.create(from, to, CombatLayers.PLAYER_ATTACK_MASK)
		q.collide_with_areas = true
		var hit := space.intersect_ray(q)
		print("QA LOS dist=%.0f from=%s hit=%s at=%s" % [dist, from, hit.collider.get_path() if not hit.is_empty() else "none", hit.position if not hit.is_empty() else Vector3.ZERO])
	# 방 안 다른 위치(문 정면에서 9m 안쪽)
	var from2 := arena.door_center - arena.door_normal * 4.0 + Vector3.UP * 1.6
	var q2 := PhysicsRayQueryParameters3D.create(from2, boss.global_position + Vector3.UP * 2.0, CombatLayers.PLAYER_ATTACK_MASK)
	q2.collide_with_areas = true
	var h2 := space.intersect_ray(q2)
	print("QA LOS inside4 hit=%s" % (h2.collider.get_path() if not h2.is_empty() else "none"))
	print("QA boss hurtboxes:")
	for hb in boss.find_children("*", "Hurtbox", true, false):
		print("   ", hb.get_path(), " pos=", (hb as Node3D).global_position, " enabled=", (hb as Hurtbox).is_enabled() if hb.has_method("is_enabled") else "?")
