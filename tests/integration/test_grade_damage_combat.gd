extends TestCase
## 등급 피해 배수가 실제 전투에 들어가는지, 그리고 보스가 높은 등급 무기에 한 번에 녹지 않는지(단계 문턱).
## - 같은 소총이라도 전설은 일반의 3배로 맞힌다(실제로 쏘아서 확인). 근접 무기도 같은 배수를 곱한다.
## - 늪턱 구렁·스핑크스: 아주 큰 한 방도 65%·30% 문턱에서 멈춘다(동물의 왕-국과 같은 규칙).
## - 스핑크스: 문턱에 닿으면 그 틈이 끝나고 곧바로 결계를 두른 뒤 다시 소환한다(한 틈에 한 단계만).

const DUMMY := preload("res://src/enemies/training_dummy.tscn")

var world: TestWorld
var hits: Array[HitResult] = []


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_grade_damage_combat.cfg")
	world = TestWorld.create(runner, 120.0)
	hits.clear()
	GameEvents.hit_confirmed.connect(_on_hit)


func after_each() -> void:
	GameEvents.hit_confirmed.disconnect(_on_hit)
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	TimeFx.reset()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_grade_damage_combat.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _on_hit(result: HitResult) -> void:
	hits.append(result)


func _fire_once(p: Player) -> void:
	p.weapons.press_trigger()
	await wait_physics_frames(1)
	p.weapons.release_trigger()
	await wait_physics_frames(1)


## 정조준을 끝내고 머리(약점 ×2)를 한 발 쏜다. 맞힌 피해를 돌려준다(빗나가면 -1).
func _headshot_with(item: WeaponItem) -> float:
	GameState.equip_item(item)
	var p := world.spawn_player(Vector3(0, 0, 0))
	var dummy := world.spawn(DUMMY, Vector3(0, 0, -10), PI)
	await wait_physics_frames(3)
	TestWorld.aim_at(p, dummy.global_position + Vector3.UP * 1.8)
	p.weapons.simulate_aim(true)
	for i in 120:
		if p.weapons.ads_blend >= 0.999:
			break
		await wait_physics_frames(1)
	hits.clear()
	await _fire_once(p)
	var dealt := hits[0].damage if hits.size() == 1 and hits[0].zone == Hurtbox.Zone.WEAK_POINT else -1.0
	p.queue_free()
	dummy.queue_free()
	await wait_physics_frames(2)
	return dealt


func test_legendary_rifle_hits_three_times_harder_than_common() -> void:
	var common := await _headshot_with(WeaponItem.create(&"rifle_bfa3"))
	assert_near(common, 14.0 * 2.0, 0.01, "일반 소총 머리 28(예전 그대로)")
	var legend := await _headshot_with(WeaponItem.create(&"rifle_bfa3", ItemRarity.Tier.LEGENDARY))
	assert_near(legend, 14.0 * 3.0 * 2.0, 0.01, "전설 소총 머리 84")
	assert_near(legend / maxf(common, 0.001), 3.0, 0.001, "같은 무기라도 전설은 3배")


func test_melee_weapon_uses_grade_multiplier() -> void:
	GameState.equip_item(WeaponItem.create(&"sword_survey", ItemRarity.Tier.EPIC))
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(3)
	assert_eq(p.weapons.melee_item.rarity, ItemRarity.Tier.EPIC)
	assert_near(p.weapons._melee_damage_mult(), 2.3, 0.0001, "근접 피해에도 등급 배수(에픽 ×2.3)")
	GameState.equip_item(WeaponItem.create(&"sword_survey"))
	await wait_physics_frames(2)
	assert_near(p.weapons._melee_damage_mult(), 1.0, 0.0001, "일반 도검은 예전 그대로")


# --- 보스: 큰 한 방도 단계 문턱에서 멈춘다 ---

func test_mire_maw_cannot_skip_phases() -> void:
	var boss := world.spawn_species(&"mire_maw", Vector3(0, 0, 8), 0.0) as MireMaw
	var p := world.spawn_player(Vector3(0, 0, -10))
	await wait_physics_frames(3)
	boss.awaken(p)
	# 무지개 뿅망치(meme ×34) 강공격 한 방이 3,128이다. 그보다 훨씬 큰 피해도 문턱에서 멈춘다.
	var huge := boss.data.max_hp * 10.0
	boss._apply_damage(huge, DamageInfo.create(1.0, DamageInfo.Kind.MELEE, p), Hurtbox.Zone.NORMAL)
	assert_true(boss.is_alive())
	assert_eq(boss.phase, 2, "2단계로")
	assert_near(boss.health_ratio(), MireMaw.PHASE2_RATIO, 0.002, "65%에서 멈춘다")
	boss._apply_damage(huge, DamageInfo.create(1.0, DamageInfo.Kind.MELEE, p), Hurtbox.Zone.NORMAL)
	assert_true(boss.is_alive())
	assert_eq(boss.phase, 3, "3단계로")
	assert_near(boss.health_ratio(), MireMaw.PHASE3_RATIO, 0.002, "30%에서 멈춘다")
	boss._apply_damage(huge, DamageInfo.create(1.0, DamageInfo.Kind.MELEE, p), Hurtbox.Zone.NORMAL)
	assert_false(boss.is_alive(), "3단계에서는 쓰러뜨릴 수 있다")


func test_mire_maw_small_hits_lose_nothing() -> void:
	# 시작 장비(일반)의 작은 피해는 문턱과 상관없이 그대로 들어간다(예전과 같다).
	var boss := world.spawn_species(&"mire_maw", Vector3(0, 0, 8), 0.0) as MireMaw
	await wait_physics_frames(3)
	var total := 0.0
	while boss.is_alive() and total < boss.data.max_hp * 2.0:
		boss._apply_damage(14.0, null, Hurtbox.Zone.NORMAL)
		total += 14.0
	assert_false(boss.is_alive())
	assert_near(total, ceilf(boss.data.max_hp / 14.0) * 14.0, 14.0 * 2.0, "작은 피해는 거의 잃지 않는다(문턱마다 한 발 이하)")


func _sphinx() -> Array:
	var p := world.spawn_player(Vector3(0, 0, 10))
	var sx := world.spawn_species(&"sphinx", Vector3(0, 0, -8), 0.0) as Sphinx
	world.bake()
	await wait_physics_frames(3)
	sx.set_arena_rect(Rect2(-50, -50, 100, 100))
	return [p, sx]


## 기다리는 동안 플레이어를 채워 주고, 퀴즈타임은 이 시험과 상관없으므로 미룬다.
func _hold(p: Player, frames: int, sx: Sphinx = null) -> void:
	for i in frames:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if sx:
			sx._quiz_clock = 0.0


## 소환수가 나올 때까지 기다렸다가 모두 쓰러뜨리고 결계가 깨질 때까지 기다린다.
func _open_guard(p: Player, sx: Sphinx, wave: int) -> void:
	for i in 600:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		sx._quiz_clock = 0.0
		if sx.waves >= wave and sx.guarded and not sx.resummon_pending():
			break
	assert_eq(sx.waves, wave, "%d번째 소환" % wave)
	assert_eq(sx.minions_alive(), Sphinx.SUMMON_MUMMIES + Sphinx.SUMMON_GOBLINS, "미라 3·사막 고블린 5")
	for m in sx.minions:
		if is_instance_valid(m) and m.is_alive():
			m._apply_damage(m.hp + 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
	await _hold(p, 3, sx)
	assert_false(sx.guarded, "소환수를 다 쓰러뜨리면 결계가 깨진다")


func test_sphinx_loses_one_phase_per_window() -> void:
	var pair: Array = await _sphinx()
	var p: Player = pair[0]
	var sx: Sphinx = pair[1]
	sx.awaken(p)
	await _open_guard(p, sx, 1)
	# 유니크 무기로 몰아 쳐도(아주 큰 피해) 65%에서 멈추고 곧바로 결계를 두른다.
	var big := DamageInfo.create(sx.data.max_hp * 10.0, DamageInfo.Kind.GUN, p)
	assert_not_null(sx.receive_hit(big, null), "틈에는 맞는다")
	assert_eq(sx.phase, 2)
	assert_near(sx.health_ratio(), Sphinx.PHASE2_RATIO, 0.002, "65%에서 멈춘다")
	assert_true(sx.guarded, "단계가 바뀌는 순간 결계")
	assert_true(sx.resummon_pending(), "곧 다시 소환한다")
	assert_eq(sx.window_left(), 0.0, "그 틈은 끝났다")
	var hp := sx.hp
	assert_null(sx.receive_hit(big, null), "결계가 막는다")
	sx._apply_damage(big.amount, big, Hurtbox.Zone.NORMAL)
	assert_eq(sx.hp, hp, "피해 없음")
	# 포효하며 다시 부르고, 다 쓰러뜨려야 다음 틈이 열린다.
	await _open_guard(p, sx, 2)
	sx.receive_hit(big, null)
	assert_eq(sx.phase, 3)
	assert_near(sx.health_ratio(), Sphinx.PHASE3_RATIO, 0.002, "30%에서 멈춘다")
	assert_true(sx.guarded, "다시 결계")
	await _open_guard(p, sx, 3)
	sx.receive_hit(big, null)
	await _hold(p, 3, sx)
	assert_false(sx.is_alive(), "세 번째 틈에 쓰러뜨릴 수 있다")
	assert_eq(sx.waves, 3, "적어도 세 번 소환수를 쓰러뜨려야 한다")


func test_sphinx_window_unchanged_for_small_hits() -> void:
	# 낮은 등급 무기(일반)의 작은 피해로는 문턱에 닿지 않는 한 틈이 그대로 이어진다(예전과 같다).
	var pair: Array = await _sphinx()
	var p: Player = pair[0]
	var sx: Sphinx = pair[1]
	sx.awaken(p)
	await _open_guard(p, sx, 1)
	for i in 20:
		sx.receive_hit(DamageInfo.create(14.0, DamageInfo.Kind.GUN, p), null)
	assert_false(sx.guarded, "결계는 그대로 열려 있다")
	assert_gt(sx.window_left(), 0.0, "공격할 시간이 남아 있다")
	assert_eq(sx.phase, 1)
