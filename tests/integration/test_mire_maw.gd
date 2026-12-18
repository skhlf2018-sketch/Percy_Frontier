extends TestCase
## 1지역 보스 늪턱 구렁: 잠든 채 숨어 있다가 깨어나 포효하고, 정해진 패턴 없이(처음부터 모든 공격을 무작위로, 같은 공격을
## 되풀이하지 않게) 짧은 전조로 세게 덮치지만 공정하며(사장님 결정 2026-12), 돌진이 벽에 부딪혀도 기절하지 않고 멈추며
## (사장님 결정 2026-12), 잠수해 발밑에서 솟구친 뒤 박혀 목 아래 약점이 드러난다. 싸움터 밖의 상대는 쫓지 않고 숨어서 회복한다.
## 최초 처치 보상과 보스 기록, 의뢰 단계, 저장도 확인한다.

## 예전(2026-12 강화 전) 값: 공격마다 [전조, 회복, 재사용, 피해]
const BEFORE := {
	&"jaw_snap": Vector4(0.8, 1.0, 2.4, 26), &"lunge_bite": Vector4(1.1, 1.4, 5.0, 38), &"tail_sweep": Vector4(0.9, 1.1, 4.0, 22),
	&"mud_spit": Vector4(0.9, 0.8, 4.5, 12), &"death_roll": Vector4(1.2, 1.6, 7.0, 30),
	# 진흙 속으로: 쉬는 틈 = 회복 0.1 + 솟구친 뒤 박혀 있는 시간 2.5
	&"submerge": Vector4(0.9, 2.6, 13.0, 34),
}

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_maw_settings.cfg")
	world = TestWorld.create(runner, 120.0)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_maw_settings.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _spawn_boss(at := Vector3.ZERO) -> MireMaw:
	var e := world.spawn_species(&"mire_maw", at, 0.0) as MireMaw
	return e


func _attack(boss: MireMaw, id: StringName) -> EnemyAttackData:
	for a in boss.data.attacks:
		if a.id == id:
			return a
	return null


## 보스가 이 공격을 끝낼 때까지(또는 limit 프레임) 기다린다.
func _wait_attack_done(boss: MireMaw, id: StringName, limit: int) -> void:
	for i in limit:
		await wait_physics_frames(1)
		if not (boss.state == Enemy.State.ATTACK and boss._attack and boss._attack.id == id):
			return


func test_boss_sleeps_hidden_until_awakened() -> void:
	var boss := _spawn_boss()
	await wait_physics_frames(3)
	assert_not_null(boss.rig(), "절차적 모델")
	assert_true(boss.dormant, "처음에는 진흙 속에 잠들어 있다")
	assert_true(boss.is_hidden())
	assert_eq(boss.collision_layer, 0, "잠든 동안은 부딪히지 않는다")
	for hb: Hurtbox in boss.find_children("*", "Hurtbox", true, false):
		assert_false(hb.is_enabled(), "잠든 동안은 맞힐 수 없다: %s" % hb.name)
	var info := DamageInfo.create(50.0, DamageInfo.Kind.GUN, null)
	assert_null(boss.receive_hit(info, null), "범위 피해도 받지 않는다")
	assert_eq(boss.hp, boss.data.max_hp)
	# 가까이 있어도 저절로 깨지 않는다(싸움터가 깨운다).
	var p := world.spawn_player(Vector3(0, 0, -8))
	await wait_physics_frames(30)
	assert_true(boss.dormant, "싸움터가 깨우기 전에는 잠들어 있다")
	p.queue_free()


func test_awakening_roar_exposes_throat() -> void:
	var boss := _spawn_boss()
	var p := world.spawn_player(Vector3(0, 0, -9))
	world.bake()
	await wait_physics_frames(3)
	var woke := [false]
	boss.awakened.connect(func() -> void: woke[0] = true)
	boss.awaken(p)
	assert_true(woke[0], "깨어남 신호")
	assert_false(boss.dormant)
	assert_eq(boss.collision_layer, CombatLayers.ENEMY, "몸이 드러난다")
	var roared := false
	var exposed_during_roar := false
	for i in 150:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if boss.state == Enemy.State.ATTACK and boss._attack and boss._attack.id == &"roar":
			roared = true
			if boss.throat_exposed():
				exposed_during_roar = true
	assert_true(roared, "깨어나면 먼저 포효한다")
	assert_true(exposed_during_roar, "포효하는 동안 목 아래 턱살이 드러난다")
	assert_true(boss.telegraph_info().is_empty() or boss._attack == null or boss._attack.id != &"roar", "포효는 공격 전조로 표시하지 않는다")


## 사장님 결정(패턴 없음): 단계마다 공격이 늘지 않고 처음부터 모든 공격을 쓴다. 단계 문턱(65%·30%)과 포효, 한 방에
## 문턱을 건너뛰지 못하는 규칙은 그대로이고, 단계가 오를수록 전조가 짧아진다.
func test_all_attacks_from_the_start_and_phases_shorten_telegraphs() -> void:
	var boss := _spawn_boss()
	var p := world.spawn_player(Vector3(0, 0, -9))
	await wait_physics_frames(3)
	boss.awaken(p)
	boss.target = p
	boss.rotation.y = 0.0
	var phases: Array[int] = []
	boss.phase_changed.connect(func(ph: int) -> void: phases.append(ph))
	for id: StringName in [&"jaw_snap", &"lunge_bite", &"mud_spit", &"submerge", &"death_roll"]:
		assert_true(boss._attack_allowed(_attack(boss, id)), "1단계부터 %s" % id)
	assert_false(boss._attack_allowed(_attack(boss, &"roar")), "포효는 무작위로 고르지 않는다")
	var jaw := _attack(boss, &"jaw_snap")
	var w1 := boss.windup_time(jaw)
	boss._apply_damage(boss.data.max_hp * 0.4, null, Hurtbox.Zone.NORMAL)
	assert_eq(boss.phase, 2, "HP 65% 미만이면 2단계")
	assert_near(boss.health_ratio(), MireMaw.PHASE2_RATIO, 0.002, "한 번에 문턱 아래로는 내려가지 않는다")
	assert_true(boss._pending_roar, "단계가 바뀌면 포효한다")
	var w2 := boss.windup_time(jaw)
	boss._apply_damage(boss.data.max_hp * 0.4, null, Hurtbox.Zone.NORMAL)
	assert_eq(boss.phase, 3, "HP 30% 미만이면 3단계")
	assert_eq(phases, [2, 3] as Array[int])
	var w3 := boss.windup_time(jaw)
	assert_true(w1 > w2 and w2 > w3, "단계가 오를수록 전조가 짧아진다(%.2f → %.2f → %.2f)" % [w1, w2, w3])
	assert_ge(w3, MireMaw.MIN_TELEGRAPH, "그래도 전조는 보인다")
	assert_near(boss.windup_time(_attack(boss, &"roar")), _attack(boss, &"roar").windup, 0.001, "포효는 짧아지지 않는다")


## 무엇이 나올지 미리 알 수 없다: 쓸 수 있는 공격 가운데 무작위로 고르고, 바로 앞에 쓴 공격은 다시 고르지 않는다.
func test_attack_choice_is_random_and_never_repeats_back_to_back() -> void:
	var boss := _spawn_boss()
	await wait_physics_frames(2)
	var options: Array[EnemyAttackData] = []
	for id: StringName in [&"jaw_snap", &"lunge_bite", &"tail_sweep", &"mud_spit", &"submerge", &"death_roll"]:
		options.append(_attack(boss, id))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var recent: Array[StringName] = []
	var seq: Array[StringName] = []
	var pairs := {}
	for i in 400:
		var a := MireMaw.pick_attack(options, recent, rng)
		assert_not_null(a)
		if seq.size() > 0:
			assert_ne(a.id, seq[seq.size() - 1], "바로 앞 공격을 되풀이하지 않는다(%d번째)" % i)
			pairs["%s>%s" % [seq[seq.size() - 1], a.id]] = true
		seq.append(a.id)
		recent.append(a.id)
		if recent.size() > MireMaw.RECENT_WEIGHT.size():
			recent.remove_at(0)
	var counts := {}
	for id in seq:
		counts[id] = int(counts.get(id, 0)) + 1
	assert_eq(counts.size(), options.size(), "여섯 공격을 모두 쓴다")
	for id: StringName in counts:
		assert_gt(counts[id], 30, "%s도 자주 나온다(%d)" % [id, counts[id]])
	assert_gt(pairs.size(), 22, "정해진 차례가 없다: 다음 공격이 여러 가지로 이어진다(이어짐 %d가지)" % pairs.size())
	# 같은 시드가 아니면 다른 순서가 나온다(차례가 정해져 있지 않다).
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 78
	var recent2: Array[StringName] = []
	var differs := false
	for i in 12:
		var a := MireMaw.pick_attack(options, recent2, rng2)
		recent2.append(a.id)
		if recent2.size() > 3:
			recent2.remove_at(0)
		if a.id != seq[i]:
			differs = true
	assert_true(differs, "싸울 때마다 순서가 다르다")
	# 쓸 수 있는 공격이 하나뿐이면 한 번은 더 쓰지만 세 번 잇달아 쓰지는 않는다.
	var one: Array[EnemyAttackData] = [_attack(boss, &"jaw_snap")]
	assert_not_null(MireMaw.pick_attack(one, [&"lunge_bite", &"jaw_snap"] as Array[StringName], rng), "두 번째는 쓴다")
	assert_null(MireMaw.pick_attack(one, [&"jaw_snap", &"jaw_snap"] as Array[StringName], rng), "세 번 잇달아 쓰지 않는다")
	assert_null(MireMaw.pick_attack([] as Array[EnemyAttackData], [] as Array[StringName], rng))


## 겁나 어렵지만 공정하다: 모든 공격에 전조가 있고 피하거나 막을 수 있으며, 가장 센 공격도 보스 도전 레벨(Lv 18)
## 체력의 40~50%다(한 방에 죽지 않는다). 예전보다 전조·쉬는 틈이 짧고 피해가 크다.
func test_hard_but_fair_numbers() -> void:
	var boss := _spawn_boss()
	await wait_physics_frames(2)
	var pr := PlayerProgress.new()
	pr.add_xp(PlayerProgress.total_xp_to(18))
	assert_eq(pr.level, 18)
	var hp := pr.max_hp()
	assert_near(hp, 202.0, 0.01, "보스 도전 레벨 Lv 18의 체력")
	var strongest := 0.0
	for a in boss.data.attacks:
		if a.id == &"roar":
			continue
		strongest = maxf(strongest, a.damage)
		# 사장님 결정: 가장 센 「진흙 속으로」만 120(체력의 약 60%). 나머지는 절반보다 작다.
		# 사장님 배율(EnemyPower, 보스 공격력 1.5배)만큼 한도도 함께 늘린다(기준값으로는 예전과 같은 한도).
		assert_lt(a.damage, hp * (0.6 if a.id == &"submerge" else 0.5) * EnemyPower.BOSS_DAMAGE_MULT,
			"%s 한 방(%d)이 너무 크지 않다" % [a.id, int(a.damage)])
		boss.phase = 3
		assert_ge(boss.windup_time(a), MireMaw.MIN_TELEGRAPH, "%s: 3단계에서도 전조가 있다" % a.id)
		boss.phase = 1
		var old: Vector4 = BEFORE[a.id]
		assert_lt(a.windup, old.x, "%s: 전조가 예전(%.2f초)보다 짧다" % [a.id, old.x])
		var rest := a.recovery + (MireMaw.STUCK_TIME if a.id == &"submerge" else 0.0)
		assert_lt(rest, old.y, "%s: 공격 뒤 쉬는 틈이 예전(%.2f초)보다 짧다" % [a.id, old.y])
		assert_lt(a.cooldown, old.z, "%s: 다시 쓰기까지가 예전(%.1f초)보다 짧다" % [a.id, old.z])
		assert_gt(a.damage, old.w * 1.9, "%s: 피해가 예전(%d)의 거의 두 배 이상" % [a.id, int(old.w)])
		# 막거나 피하는 법: 막기(턱), 회피·옆으로 비키기, 꼬리는 머리 쪽, 솟구치기는 붉은 고리 밖(보스라 스킬 「패리」는 안 통한다)
		assert_true(a.parryable or a.windup > 0.0, "%s: 막거나 피할 수 있다" % a.id)
	assert_ge(strongest, hp * 0.4, "가장 센 공격이 체력의 40%% 이상(%d)" % int(strongest))
	assert_eq(strongest, 120.0 * EnemyPower.BOSS_DAMAGE_MULT, "사장님 결정: 가장 센 공격 「진흙 속으로」 120 × 보스 공격력 1.5배 = 180")
	assert_true(_attack(boss, &"jaw_snap").parryable, "턱 내리꽂기는 가벼운 공격이라 막기로 크게 줄인다")
	assert_false(boss.parry_skill_works(), "보스에게는 스킬 「패리」가 통하지 않는다")
	assert_eq(boss.data.max_hp, 18000.0 * EnemyPower.HP_MULT, "사장님 결정: 늪턱 구렁 체력 18,000 × 체력 2배 = 36,000")
	# 솟구치기 붉은 고리: 걸어서도(5.2m/s) 고리 밖으로 나갈 시간이 있다.
	assert_gt(MireMaw.BURST_TELEGRAPH * Player.WALK_SPEED, MireMaw.BURST_RADIUS + Player.RADIUS, "붉은 고리를 보고 걸어 나갈 수 있다")


## 실제로 싸우면(1단계 그대로) 여러 공격이 섞여 나오고, 같은 공격을 세 번 잇달아 쓰지 않는다.
func test_live_fight_mixes_attacks() -> void:
	var boss := _spawn_boss()
	var p := world.spawn_player(Vector3(2, 0, -7))
	world.bake()
	await wait_physics_frames(3)
	boss.awaken(p)
	# 한 방에 쓰러지지 않게 시험 캐릭터의 체력을 넉넉히 둔다(가장 센 공격이 120).
	p.stats.max_hp = 5000.0
	p.stats.hp = 5000.0
	var used: Array[StringName] = []
	var last_attack: EnemyAttackData = null
	for i in 60 * 40:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		p.global_position = Vector3(2.0 + sin(i * 0.004) * 6.0, p.global_position.y, -7.0 + cos(i * 0.003) * 4.0)
		var a: EnemyAttackData = boss._attack if boss.state == Enemy.State.ATTACK else null
		if a and a != last_attack and a.id != &"roar":
			used.append(a.id)
		last_attack = a
		if boss.phase != 1:
			break
	assert_eq(boss.phase, 1, "피해 없이 1단계")
	var kinds := {}
	for id in used:
		kinds[id] = true
	assert_ge(used.size(), 8, "40초 동안 여러 번 공격한다(%d번)" % used.size())
	assert_ge(kinds.size(), 4, "1단계부터 여러 공격이 섞여 나온다(%s)" % [kinds.keys()])
	for i in range(2, used.size()):
		assert_false(used[i] == used[i - 1] and used[i] == used[i - 2], "같은 공격을 세 번 잇달아 쓰지 않는다: %s" % [used])


## 사장님 결정(2026-12): 보스는 부딪혀서 기절하지 않는다. 뛰어들어 물기·몸 굴려 돌진이 벽에 막히면
## 기절하지 않고 그 자리에 멈춰 평소의 회복 동작으로 넘어간다(벽에 끼어 계속 밀지 않는다).
func test_charge_into_wall_stops_without_stun() -> void:
	var boss := _spawn_boss()
	for id: StringName in [&"lunge_bite", &"death_roll"]:
		var a := _attack(boss, id)
		assert_not_null(a)
		assert_eq(a.wall_stun, 0.0, "%s: 보스 공격에는 벽 충돌 기절이 없다" % id)
	# 보스 앞 7m에 벽, 그 너머에 플레이어
	world.add_box(Vector3(0, 2.0, -10.0), Vector3(12, 4, 1))
	var p := world.spawn_player(Vector3(0, 0, -16))
	await wait_physics_frames(3)
	boss.awaken(p)
	boss._pending_roar = false
	await wait_physics_frames(40)
	if boss._attack:
		boss._end_attack(false)
	boss._set_state(Enemy.State.CHASE)
	boss.rotation.y = 0.0
	boss._force_attack(&"lunge_bite")
	var stunned := false
	var bumped := false
	var recovery_frames := 0
	for i in 200:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if boss.state == Enemy.State.STUNNED:
			stunned = true
		if boss.state == Enemy.State.ATTACK and boss._attack and boss._attack.id == &"lunge_bite" \
				and boss._attack_phase == Enemy.AttackPhase.RECOVERY:
			bumped = true
			recovery_frames += 1
			assert_lt(Vector2(boss.velocity.x, boss.velocity.z).length(), 0.5, "벽 앞에서 멈춘다(계속 밀지 않는다)")
		if bumped and boss.state != Enemy.State.ATTACK:
			break
	assert_false(stunned, "벽에 부딪혀도 정신을 잃지 않는다")
	assert_true(bumped, "벽에 막히면 회복 동작으로 넘어간다")
	assert_gt(boss.global_position.z, -9.5, "벽을 뚫고 가지 않았다")
	assert_false(boss.throat_exposed(), "부딪힌 것만으로는 턱살이 드러나지 않는다")


func test_submerge_travels_underground_and_bursts_under_player() -> void:
	var boss := _spawn_boss()
	var p := world.spawn_player(Vector3(3, 0, -10))
	await wait_physics_frames(3)
	boss.awaken(p)
	boss._pending_roar = false
	boss.phase = 2
	await wait_physics_frames(40)
	if boss._attack:
		boss._end_attack(false)
	boss._set_state(Enemy.State.CHASE)
	# 솟구치기(피해 120)에 맞아도 쓰러지지 않게 체력을 넉넉히 둔다. 레벨 1(체력 100)은 한 방에 쓰러져, 보스가 표적을 잃고 가만히 선
	# 상태로 돌아가는 바람에(표적 확인 시점이 판마다 달라) 「박혀 있는 동안 턱살이 드러난다」가 가끔 실패했다.
	p.stats.max_hp = 1000.0
	p.stats.hp = p.stats.max_hp
	var hp0 := p.stats.hp
	boss._force_attack(&"submerge")
	var went_under := false
	var ring_seen := false
	var stuck := false
	for i in 400:
		await wait_physics_frames(1)
		if boss._underground:
			went_under = true
			assert_eq(boss.collision_layer, 0)
			var hb: Hurtbox = boss.find_children("HeadHurtbox", "Hurtbox", true, false)[0]
			assert_false(hb.is_enabled(), "땅속에서는 맞힐 수 없다")
		if boss._burst_ring and is_instance_valid(boss._burst_ring):
			ring_seen = true
		if boss.state == Enemy.State.STUNNED and boss._stuck:
			stuck = true
			break
	assert_true(went_under, "진흙 속으로 들어간다")
	assert_true(ring_seen, "솟구치기 전에 붉은 고리로 자리를 알린다")
	assert_true(stuck, "솟구친 뒤 박혀 움직이지 못한다")
	assert_lt(p.stats.hp, hp0, "가만히 서 있던 플레이어는 솟구치기에 맞는다")
	var flat := Vector2(boss.global_position.x - p.global_position.x, boss.global_position.z - p.global_position.z)
	assert_lt(flat.length(), 6.0, "플레이어 가까이에서 솟구친다")
	await wait_physics_frames(2)
	assert_true(boss.throat_exposed(), "박혀 있는 동안 턱살이 드러난다")


func test_tail_sweep_spares_the_head_side() -> void:
	var boss := _spawn_boss()
	var p := world.spawn_player(Vector3(0, 0, -4))
	await wait_physics_frames(3)
	boss.awaken(p)
	boss.target = p
	boss.rotation.y = 0.0
	boss._attack_dir = -boss.global_basis.z
	var sweep := _attack(boss, &"tail_sweep")
	assert_false(boss._try_hit_target(sweep), "머리 쪽 앞은 꼬리에 맞지 않는다")
	p.global_position = Vector3(0, 0, 5.0)
	boss._attack_hit_done = false
	assert_true(boss._try_hit_target(sweep), "뒤쪽은 꼬리에 맞는다")
	assert_false(boss._attack_allowed(_attack(boss, &"jaw_snap")), "뒤에 있으면 턱 내리꽂기를 하지 않는다")
	assert_true(boss._attack_allowed(sweep), "뒤에 있으면 꼬리를 휘두를 수 있다")


func test_player_outside_arena_makes_boss_hide_and_heal() -> void:
	var boss := _spawn_boss()
	var p := world.spawn_player(Vector3(0, 0, -10))
	await wait_physics_frames(3)
	boss.awaken(p)
	boss._pending_roar = false
	boss._apply_damage(boss.data.max_hp * 0.2, null, Hurtbox.Zone.NORMAL)
	var hp_hurt := boss.hp
	p.global_position = Vector3(0, 0, -(boss.fight_radius + 8.0))
	p.reset_physics_interpolation()
	var hid := false
	for i in 400:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if boss._hiding:
			hid = true
			break
	assert_true(hid, "싸움터 밖에 머무르면 진흙 속에 숨는다")
	var info := DamageInfo.create(30.0, DamageInfo.Kind.GUN, p)
	assert_null(boss.receive_hit(info, null), "숨어 있는 동안은 맞지 않는다")
	await wait_physics_frames(60)
	assert_gt(boss.hp, hp_hurt, "숨어 있는 동안 상처가 아문다")
	p.global_position = Vector3(0, 0, -8)
	p.reset_physics_interpolation()
	for i in 60:
		await wait_physics_frames(1)
		if not boss._hiding:
			break
	assert_false(boss._hiding, "싸움터로 돌아오면 다시 솟아오른다")


func test_reset_fight_returns_to_sleep() -> void:
	var boss := _spawn_boss()
	var p := world.spawn_player(Vector3(0, 0, -10))
	await wait_physics_frames(3)
	boss.awaken(p)
	boss._apply_damage(boss.data.max_hp * 0.5, null, Hurtbox.Zone.NORMAL)
	var back: Hurtbox = boss.find_children("BackHurtbox", "Hurtbox", true, false)[0]
	back.apply_armor_damage(9999.0)
	await wait_physics_frames(5)
	boss.reset_fight()
	assert_true(boss.dormant)
	assert_eq(boss.hp, boss.data.max_hp, "체력이 모두 돌아온다")
	assert_eq(boss.phase, 1)
	assert_true(back.is_armor_intact(), "부서진 등 골판도 돌아온다")
	assert_true(boss.is_hidden())


func test_first_kill_rewards_once_and_records() -> void:
	var arena := MireArena.new()
	arena._on_boss_died(null)
	assert_true(GameState.boss_defeated(&"mire_maw"), "처치 기록")
	var fang: WeaponItem = null
	for it in GameState.warehouse:
		if it.base_id == &"maw_fang":
			fang = it
	assert_not_null(fang, "유니크 대검이 창고에 들어온다")
	if fang:
		# 사장님 결정: 보스 보상 무기는 전설~유니크 가운데 하나로 나온다(늘 유니크가 아니다).
		assert_true(WeaponDrops.BOSS_REWARD_TIERS.has(fang.rarity), "전설~유니크 가운데 하나 (%s)" % fang.rarity_name())
		assert_true(fang.has_perk(&"serrated"))
	assert_eq(GameState.item_count(&"maw_core"), 1, "보스 핵")
	assert_true(GameState.titles.has(&"maw_hunter"), "칭호")
	var silver := GameState.silver
	arena._on_boss_died(null)
	assert_eq(GameState.item_count(&"maw_core"), 1, "두 번 받지 않는다")
	assert_eq(GameState.silver, silver)
	arena.free()


func test_reward_goes_in_even_when_warehouse_is_full_and_survives_save() -> void:
	while not GameState.warehouse_full():
		GameState.store_item(WeaponItem.create(&"pistol_bf9"))
	GameState.store_reward(WeaponItem.create(&"maw_fang", ItemRarity.Tier.UNIQUE, [], "늪턱 이빨"))
	assert_eq(GameState.warehouse.size(), GameState.WAREHOUSE_SIZE + 1, "가득 찬 창고에도 확정 보상은 들어간다")
	var doc := GameState.to_dict()
	GameState.reset_session()
	GameState.from_dict(doc)
	var found := false
	for it in GameState.warehouse:
		if it.base_id == &"maw_fang":
			found = true
	assert_true(found, "불러와도 보상이 남아 있다")


func test_boss_record_saves_and_quest_counts_prior_defeat() -> void:
	GameState.record_boss(&"mire_maw", "seen")
	GameState.record_boss(&"mire_maw", "attempts")
	GameState.record_boss(&"mire_maw", "defeated")
	var doc := GameState.to_dict()
	GameState.reset_session()
	GameState.from_dict(doc)
	assert_true(GameState.boss_defeated(&"mire_maw"), "보스 처치 기록이 저장된다")
	assert_eq(int(GameState.boss_record(&"mire_maw").attempts), 1)
	# 먼저 쓰러뜨렸어도 의뢰의 보스 단계는 인정된다(기획서 §17.2).
	var q := GameState.quests
	q.start(&"mire_maw_hunt")
	assert_true(q.try_talk_step(&"mire_maw_hunt", &"hunter"))
	assert_eq(q.step_of(&"mire_maw_hunt"), 2, "보스 단계를 건너뛰고 보고 단계로")


func test_quest_boss_step_completes_on_defeat() -> void:
	var q := GameState.quests
	q.start(&"mire_maw_hunt")
	q.try_talk_step(&"mire_maw_hunt", &"hunter")
	assert_eq(q.step_of(&"mire_maw_hunt"), 1)
	GameState.record_boss(&"mire_maw", "defeated")
	assert_eq(q.step_of(&"mire_maw_hunt"), 2, "보스를 쓰러뜨리면 단계가 넘어간다")
	assert_true(q.try_talk_step(&"mire_maw_hunt", &"clerk"))
	assert_true(q.is_done(&"mire_maw_hunt"))
