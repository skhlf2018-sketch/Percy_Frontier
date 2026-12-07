extends TestCase
## 갈고리 단검(카람빗) 콤보: 찌르기·되찌르기·주먹 훅·회전 연타·어퍼컷이 입력대로 이어지고,
## 단계마다 피해가 다르며, 어퍼컷은 적을 띄우고 휘청이게 한다. 무기 교체·피격·구르기에 상태가 꼬이지 않는다.

const DUMMY := preload("res://src/enemies/training_dummy.tscn")
const RABBIT := preload("res://src/enemies/killer_rabbit.tscn")

var world: TestWorld
var hits: Array[HitResult] = []
var techniques: Array[String] = []


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_karambit_combo.cfg")
	world = TestWorld.create(runner)
	hits.clear()
	techniques.clear()
	GameEvents.hit_confirmed.connect(_on_hit)


func after_each() -> void:
	GameEvents.hit_confirmed.disconnect(_on_hit)
	TimeFx.reset()
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_karambit_combo.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _on_hit(r: HitResult) -> void:
	hits.append(r)


func _karambit_player(pos: Vector3 = Vector3.ZERO) -> Player:
	var p := world.spawn_player(pos)
	p.weapons.technique_used.connect(func(n: String) -> void: techniques.append(n))
	await wait_physics_frames(3)
	GameState.equip_item(WeaponItem.create(&"karambit_hook"))
	await wait_physics_frames(2)
	p.weapons.select_slot(WeaponManager.Slot.MELEE)
	await wait_seconds(WeaponManager.MELEE_EQUIP_TIME + 0.1)
	return p


## 공격 버튼을 4 물리 프레임마다 짧게 누르며(연타) 나온 콤보 단계 번호를 차례로 모은다.
func _mash(p: Player, seconds: float) -> Array[int]:
	var seen: Array[int] = []
	var frames := int(seconds * 60.0)
	for f in frames:
		if f % 4 == 0:
			p.weapons.press_trigger()
		await wait_physics_frames(1)
		var i := p.weapons.karambit_step_index()
		if i >= 0 and (seen.is_empty() or seen[seen.size() - 1] != i):
			seen.append(i)
		# 스태미나가 모자라 콤보가 끊기지 않게
		p.stats.stamina = p.stats.max_stamina
	return seen


func test_combo_table_has_five_moves_and_uppercut_finishes_strongest() -> void:
	assert_eq(KarambitCombo.count(), 5)
	var names: Array[String] = []
	var best := 0.0
	for i in KarambitCombo.count():
		var s := KarambitCombo.step(i)
		names.append(s.name)
		best = maxf(best, s.damage * float(s.hits))
	assert_eq(names, ["찌르기", "되찌르기", "주먹 훅", "회전 연타", "어퍼컷"] as Array[String])
	var up := KarambitCombo.step(4)
	assert_eq(up.move, KarambitCombo.Move.UPPERCUT)
	assert_near(up.damage, best, 0.0001, "마무리 어퍼컷이 가장 세다")
	assert_gt(up.launch, 0.0, "어퍼컷은 띄운다")
	assert_gt(up.shake, KarambitCombo.step(0).shake, "어퍼컷 화면 흔들림이 더 크다")
	assert_eq(KarambitCombo.step(3).hits, 3, "회전 연타는 세 번 찌른다")
	assert_gt(KarambitCombo.step(3).spin_windup, 0.0, "회전 연타 직전에 칼을 돌린다")
	assert_eq(KarambitCombo.step(2).hit_sound, &"punch_hit", "주먹 훅은 주먹 소리")
	assert_true(GameDB.melee(&"karambit_hook").karambit_combo)
	assert_false(GameDB.melee(&"twin_moon").karambit_combo, "반달 단검은 원래대로")


## 약공격 다섯 번의 평균 초당 피해가 예전(세 번째가 1.5배인 3연격)과 크게 다르지 않다.
func test_combo_dps_close_to_previous() -> void:
	var m := GameDB.melee(&"karambit_hook")
	var overhead := 2.0 / 60.0
	var old_dmg := m.light_damage * (2.0 + m.combo_finisher_mult)
	var old_time := 3.0 * (m.light_windup + m.light_recovery + overhead)
	var new_dmg := 0.0
	var new_time := 0.0
	for i in KarambitCombo.count():
		var s := KarambitCombo.step(i)
		new_dmg += m.light_damage * s.damage * float(s.hits)
		new_time += m.light_windup * s.windup + m.light_recovery * s.recovery + s.gap * float(s.hits - 1) + overhead
	var ratio := (new_dmg / new_time) / (old_dmg / old_time)
	assert_gt(ratio, 0.9, "초당 피해가 크게 줄지 않는다")
	assert_lt(ratio, 1.15, "초당 피해가 크게 늘지 않는다")


func test_mashing_runs_the_combo_in_order_and_wraps() -> void:
	var p: Player = await _karambit_player()
	var seen := await _mash(p, 3.2)
	assert_ge(seen.size(), 6, "연타하면 콤보가 끊기지 않고 이어진다: %s" % [seen])
	if seen.size() >= 6:
		assert_eq(seen.slice(0, 6), [0, 1, 2, 3, 4, 0] as Array[int], "찌르기→되찌르기→주먹 훅→회전 연타→어퍼컷→다시 찌르기")


func test_each_step_deals_its_own_damage() -> void:
	var p: Player = await _karambit_player()
	var dummy := world.spawn(DUMMY, Vector3(0, 0, -1.6), PI)
	# 장갑판·머리 판정을 떼어 몸통만 맞게 한다(부위 배율 없이 단계별 피해만 비교).
	for n: String in ["PlateHurtbox", "HeadHurtbox"]:
		dummy.get_node(n).free()
	await wait_physics_frames(3)
	TestWorld.aim_at(p, dummy.global_position + Vector3.UP * 0.6)
	# 단계마다 한 번씩 눌러, 그 단계가 맞힌 피해를 모은다.
	var per_step: Array[float] = []
	var per_hits: Array[int] = []
	for i in KarambitCombo.count():
		hits.clear()
		p.weapons.press_trigger()
		await wait_physics_frames(2)
		assert_eq(p.weapons.karambit_step_index(), i, "%d번째 단계" % (i + 1))
		while p.weapons.karambit_step_index() == i:
			await wait_physics_frames(1)
		p.stats.stamina = p.stats.max_stamina
		var total := 0.0
		for r in hits:
			total += r.damage
		per_step.append(total)
		per_hits.append(hits.size())
	assert_eq(per_hits, [1, 1, 1, 3, 1] as Array[int], "회전 연타만 세 번 맞힌다")
	var single := per_step[0]
	assert_gt(single, 0.0)
	assert_near(per_step[1], single, single * 0.05, "되찌르기는 찌르기와 같다")
	assert_lt(per_step[2], single, "주먹 훅은 찌르기보다 약하다")
	assert_gt(per_step[3], single * 1.5, "회전 연타 세 번은 찌르기보다 세다")
	assert_gt(per_step[4], single * 2.5, "어퍼컷 마무리가 가장 세다")
	for v in per_step:
		assert_le(v, per_step[4])


func test_uppercut_launches_and_staggers() -> void:
	var p: Player = await _karambit_player()
	var rabbit := world.spawn(RABBIT, Vector3(0, 0, -1.4), PI)
	await wait_physics_frames(10)
	# 한 방에 쓰러지지 않게 체력을 넉넉히(뜨는지 보려는 것)
	rabbit.hp = 1000.0
	var ground := rabbit.global_position.y
	TestWorld.aim_at(p, rabbit.global_position + Vector3.UP * 0.2)
	# 버튼을 눌러 모았다가 놓으면 강공격 「올려 베기」(어퍼컷)
	p.weapons.simulate_hold(true)
	await wait_seconds(p.weapons.melee.heavy_charge_time + 0.05)
	p.weapons.simulate_hold(false)
	assert_eq(p.weapons.karambit_move_name(), "올려 베기")
	var top := ground
	for i in 30:
		await wait_physics_frames(1)
		top = maxf(top, rabbit.global_position.y)
	assert_false(hits.is_empty(), "맞혔다")
	assert_gt(top - ground, 0.12, "맞은 토끼가 살짝 떠오른다")
	var staggered := false
	for r in hits:
		staggered = staggered or r.staggered
	assert_true(staggered, "크게 휘청인다")


func test_weapon_change_mid_combo_resets_cleanly() -> void:
	var p: Player = await _karambit_player()
	p.weapons.press_trigger()
	await wait_physics_frames(4)
	p.weapons.press_trigger()
	await wait_physics_frames(2)
	assert_ne(p.weapons.karambit_step_index(), -1, "콤보 중")
	# 콤보 도중엔 칸을 바꿀 수 없다(기존 규칙). 장비 자체가 바뀌면 콤보를 깨끗이 끊는다.
	p.weapons.select_slot(WeaponManager.Slot.PRIMARY)
	assert_eq(p.weapons.current_slot, WeaponManager.Slot.MELEE, "공격 중엔 무기를 바꾸지 않는다")
	GameState.equip_item(WeaponItem.create(&"karambit_hook", ItemRarity.Tier.LEGENDARY))
	await wait_physics_frames(2)
	assert_eq(p.weapons.karambit_step_index(), -1, "장비가 바뀌면 콤보가 끊긴다")
	assert_false(p.weapons._queued_attack, "미리 누른 공격도 지운다")
	assert_false(p.weapons.is_twirling())
	await wait_seconds(WeaponManager.MELEE_EQUIP_TIME + 0.1)
	p.weapons.press_trigger()
	await wait_physics_frames(3)
	assert_eq(p.weapons.karambit_step_index(), 0, "다시 처음(찌르기)부터")
	await wait_seconds(0.5)
	# 총으로 갔다가 돌아와도 처음부터
	p.weapons.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_seconds(0.8)
	p.weapons.select_slot(WeaponManager.Slot.MELEE)
	await wait_seconds(WeaponManager.MELEE_EQUIP_TIME + 0.1)
	p.weapons.press_trigger()
	await wait_physics_frames(3)
	assert_eq(p.weapons.karambit_step_index(), 0)


func test_getting_hit_mid_combo_does_not_break_state() -> void:
	var p: Player = await _karambit_player()
	var rabbit := world.spawn(RABBIT, Vector3(0, 0, -6.0), PI)
	await wait_physics_frames(3)
	p.weapons.press_trigger()
	await wait_physics_frames(3)
	p.receive_enemy_attack(DamageInfo.create(5.0, DamageInfo.Kind.ENEMY_MELEE, rabbit))
	await wait_seconds(0.6)
	assert_eq(p.weapons.karambit_step_index(), -1, "공격이 끝나면 쉰다")
	p.weapons.press_trigger()
	await wait_physics_frames(3)
	assert_eq(p.weapons.karambit_step_index(), 1, "맞고 나서도 콤보가 이어진다(되찌르기)")
	await wait_seconds(0.6)
	# 방어는 공격이 끝난 뒤에 된다.
	p.weapons.simulate_aim(true)
	await wait_physics_frames(2)
	assert_true(p.weapons.is_blocking())
	p.weapons.simulate_aim(false)


func test_dodge_then_queued_attack_becomes_dash_strike() -> void:
	var p: Player = await _karambit_player(Vector3(0, 0, 3.0))
	p.weapons.press_trigger()
	await wait_physics_frames(6)
	# 회복 중에 구르고 공격을 누르면, 공격이 끝나는 대로 돌진 베기가 나간다(구르기 뒤 공격 규칙 유지).
	assert_true(p.try_dodge())
	p.weapons.press_trigger()
	await wait_seconds(0.3)
	assert_true(techniques.has("돌진 베기"), "구르며 누른 공격은 돌진 베기")
	await wait_seconds(0.8)
	assert_false(p.weapons.is_using_technique())


func test_twirls_before_flurry_and_while_idle() -> void:
	var p: Player = await _karambit_player()
	var view: Dictionary = p.weapons._views.get(&"karambit_hook", {})
	var spin: Node3D = view.get("spin")
	assert_not_null(spin)
	# 대기 중에도 가끔 한 바퀴 돌린다.
	var idle_turn := false
	for i in int((WeaponManager.IDLE_TWIRL_MAX + 0.5) * 60.0):
		await wait_frames(1)
		if absf(spin.rotation.z) > 0.5:
			idle_turn = true
			break
	assert_true(idle_turn, "가만히 있어도 가끔 칼을 돌린다")
	await wait_seconds(WeaponManager.IDLE_TWIRL_TIME + 0.1)
	# 콤보 네 번째(회전 연타) 준비 동안 칼이 돈다.
	var spun_in_flurry := false
	for f in 150:
		if f % 4 == 0:
			p.weapons.press_trigger()
		await wait_physics_frames(1)
		p.stats.stamina = p.stats.max_stamina
		if p.weapons.karambit_step_index() == 3 and p.weapons._melee_phase == WeaponManager.MeleePhase.WINDUP \
				and absf(spin.rotation.z) > 0.5:
			spun_in_flurry = true
	assert_true(spun_in_flurry, "회전 연타 직전에 칼을 휙 돌린다")
	await wait_seconds(1.5)
	assert_near(spin.rotation.z, 0.0, 0.0001, "돌리기가 끝나면 제자리")
