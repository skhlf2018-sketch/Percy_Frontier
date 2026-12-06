extends TestCase
## (임시 점검, 커밋하지 않음) 사막 고블린을 실제 총·근접으로 쏠 때 튕겨 나가는지

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_qa7c.cfg")
	world = TestWorld.create(runner, 160.0)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	TimeFx.reset()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_qa7c.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _run_gun(gun_id: StringName, dist: float, seconds: float) -> Dictionary:
	var p := world.spawn_player(Vector3(0, 0, 0))
	GameState.equip_item(WeaponItem.create(gun_id))
	await wait_physics_frames(3)
	var data := GameDB.weapon(gun_id)
	var slot := WeaponManager.Slot.PRIMARY if data.slot == WeaponData.Slot.PRIMARY else WeaponManager.Slot.SECONDARY
	p.weapons.select_slot(slot)
	var g := world.spawn_species(&"desert_goblin", Vector3(0, 0, -dist), 0.0) as DesertGoblin
	world.bake()
	await wait_physics_frames(30)
	g.alert(p)
	var max_speed := 0.0
	var max_kb := 0.0
	var max_step := 0.0
	var hp0 := g.hp
	var last := g.global_position
	var rolls := 0
	var was_rolling := false
	for i in int(seconds * 60.0):
		p.stats.hp = p.stats.max_hp
		TestWorld.aim_at(p, g.global_position + Vector3.UP * 1.0)
		p.weapons.press_trigger()
		await wait_physics_frames(1)
		if not is_instance_valid(g) or not g.is_alive():
			break
		var step := Vector2(g.global_position.x - last.x, g.global_position.z - last.z).length()
		max_step = maxf(max_step, step)
		max_speed = maxf(max_speed, step * 60.0)
		max_kb = maxf(max_kb, g.knockback_speed())
		if g.is_rolling() and not was_rolling:
			rolls += 1
		was_rolling = g.is_rolling()
		last = g.global_position
	p.weapons.release_trigger()
	var out := {"max_speed": max_speed, "max_kb": max_kb, "max_step": max_step, "damage": hp0 - (g.hp if is_instance_valid(g) else 0.0), "rolls": rolls}
	return out


func test_goblin_shot_by_each_gun() -> void:
	var worst := 0.0
	for gun_id in [&"rifle_bfa3", &"pipe_shotgun", &"shotgun_logger", &"scrap_smg", &"sniper_l14", &"bolt_rifle", &"energy_re2"]:
		var r := await _run_gun(gun_id, 22.0, 3.0)
		print("QA goblin vs %s: max_speed=%.1f m/s max_knockback=%.2f max_step=%.2f dmg=%.0f rolls=%d" % [gun_id, r.max_speed, r.max_kb, r.max_step, r.damage, r.rolls])
		worst = maxf(worst, r.max_speed)
		world.root.queue_free()
		await wait_frames(2)
		world = TestWorld.create(runner, 160.0)
		GameState.reset_session()
	assert_lt(worst, 12.0, "고블린이 총에 맞고 비정상 속도로 튕김(%.1f m/s)" % worst)
