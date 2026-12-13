extends TestCase
## 사장님 결정(2026-12): 모든 보스는 돌진이 벽·기둥에 부딪혀도 기절하지 않는다.
## 돌진이 벽에 막히면 그 자리에 멈추고 평소의 회복 동작으로 넘어간다(벽에 끼어 계속 밀지 않는다).
## 늪턱 구렁은 test_mire_maw(test_charge_into_wall_stops_without_stun)가 본다.

## 돌진(CHARGE)이 있는 보스와 그 돌진
const CHARGERS := {
	&"sphinx": &"pounce",
	&"beast_kingdom": &"horn_charge",
	&"gochu_chief": &"headbutt",
	&"cho_gochujang": &"headbutt",
	&"warden_chief": &"warden_charge",
}

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_boss_wall_settings.cfg")
	world = TestWorld.create(runner, 120.0)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_boss_wall_settings.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func test_boss_charges_stop_at_walls_without_stun() -> void:
	var x := -48.0
	var p := world.spawn_player(Vector3(0, 0, -24))
	p.stats.max_hp = 1000000.0
	p.stats.hp = p.stats.max_hp
	await wait_physics_frames(3)
	for id: StringName in CHARGERS:
		var boss := world.spawn_species(id, Vector3(x, 0, 0), 0.0)
		assert_not_null(boss, "%s를 만든다" % id)
		assert_true(boss.is_boss(), "%s는 보스" % id)
		# 보스 앞 6m에 벽(플레이어는 그 너머)
		world.add_box(Vector3(x, 2.5, -7.0), Vector3(10, 5, 1))
		p.global_position = Vector3(x, 0.1, -24.0)
		p.velocity = Vector3.ZERO
		p.reset_physics_interpolation()
		await wait_physics_frames(3)
		if "dormant" in boss:
			boss.set(&"dormant", false)
		if "guarded" in boss:
			boss.set(&"guarded", false)
		boss.target = p
		boss.rotation.y = 0.0
		var charge: EnemyAttackData = null
		for a in boss.data.attacks:
			if a.id == CHARGERS[id]:
				charge = a
		assert_not_null(charge, "%s의 돌진" % id)
		assert_eq(charge.kind, EnemyAttackData.Kind.CHARGE)
		assert_eq(charge.wall_stun, 0.0, "%s: 벽 충돌 기절 없음" % id)
		boss._start_attack(charge)
		var stunned := false
		var bumped := false
		for i in 240:
			await wait_physics_frames(1)
			p.stats.hp = p.stats.max_hp
			if boss.state == Enemy.State.STUNNED:
				stunned = true
			if boss._attack == charge and boss._attack_phase == Enemy.AttackPhase.RECOVERY:
				if not bumped:
					assert_lt(boss.global_position.z, -1.0, "%s: 벽까지 달려갔다" % id)
				bumped = true
				assert_lt(Vector2(boss.velocity.x, boss.velocity.z).length(), 0.5, "%s: 벽 앞에서 멈춘다" % id)
			if bumped and boss._attack != charge:
				break
		assert_false(stunned, "%s: 벽에 부딪혀도 기절하지 않는다" % id)
		assert_true(bumped, "%s: 돌진이 끝나면 회복 동작으로 넘어간다" % id)
		assert_gt(boss.global_position.z, -6.5, "%s: 벽을 뚫고 가지 않았다" % id)
		boss.queue_free()
		x += 24.0
		await wait_physics_frames(2)
