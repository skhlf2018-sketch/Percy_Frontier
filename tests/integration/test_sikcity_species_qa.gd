extends TestCase
## 식시티 몬스터 8종과 공룡 3종이 실제로 달려들어 공격하고(플레이어가 피해를 입고), 쓰러뜨리면 죽고 전리품이 나오는지(오류 없이)를 본다.

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_sik_species_qa.cfg")
	world = TestWorld.create(runner, 160.0)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	TimeFx.reset()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_sik_species_qa.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func test_every_sik_species_attacks_and_dies_cleanly() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	await wait_physics_frames(3)
	var report: Array[String] = []
	for id: StringName in SikSpecies.ALL:
		var e := world.spawn_species(id, Vector3(3, 0, -8), 0.0)
		await wait_physics_frames(2)
		e.alert(p)
		var taken := 0.0
		var first_hit_frame := -1
		var last_hp := p.stats.hp
		for f in 420:
			await wait_physics_frames(1)
			if p.stats.hp < last_hp:
				taken += last_hp - p.stats.hp
				if first_hit_frame < 0:
					first_hit_frame = f
			p.stats.hp = p.stats.max_hp
			last_hp = p.stats.hp
			if not p.alive:
				break
		report.append("%s Lv %d: 7초 동안 %d 피해, 첫 타격 %s프레임" % [e.data.display_name, e.data.level, int(taken), str(first_hit_frame)])
		assert_gt(taken, 0.0, "%s: 달려들어 때린다" % id)
		assert_true(e.is_alive(), "%s: 살아 있다" % id)
		# 쓰러뜨린다 → 죽음 상태, 전리품 발생에 오류가 없다
		e._apply_damage(e.data.max_hp * 3.0, DamageInfo.create(e.data.max_hp * 3.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
		await wait_physics_frames(6)
		assert_false(e.is_alive(), "%s: 쓰러졌다" % id)
		await wait_physics_frames(60)
		if is_instance_valid(e):
			e.queue_free()
		await wait_frames(2)
	print("[QA-몬스터]\n", "\n".join(report))
