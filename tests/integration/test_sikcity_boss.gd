extends TestCase
## 6지역 식시티의 두 추장(사장님 결정)과 새 보스 흐름(2026-12):
## - 부하 보스 「추장추장 고~추장」 Lv 140(진짜 보스 아님, 보스 등급이라 패리가 안 통한다)은 고인돌 제단에서 싸운다.
##   쓰러지면 그 자리에 고추장 무기(「고추장 항아리 산탄총」)가 떨어진다. 초~고추장은 이제 고인돌 위에서 뛰어내리지 않는다.
## - 그 무기가 가방에 들어오면 바닥이 꺼져 떨어지고, 떨어지는 동안 유령이 무기를 가져간다(연출을 본 것이 저장에 남는다).
##   떨어진 곳은 제단 밑 더 옛날 세상 「식#@싯2347..?티」(공룡 Lv 130~135, 골짜기 미로).
## - 그 끝 둥지에서 진짜 보스 「고추장고추장 초~고추장」 Lv 150(체력 250,000)과 싸운다. 처음 잡을 때 유령이 되살린다(300,000 + 스포츠카 3대). 이기면 포탈(고인돌 제단으로)과 초고추장 무기.
## - 초~고추장을 쓰러뜨린 캐릭터는 떨어지지 않고, 고추장 무기는 누구도 끝내 가질 수 없다.
## - 필살기(체력 절반쯤에 한 번, 먹는 동안이 빈틈, 큰 한 방으로 건너뛰지 못한다): 고~추장 +75%·+25%·+30%, 초~고추장 +125%·+50%·+50%.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_sik_boss"
const FIVE: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_sik_boss.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_sik_boss.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(region: StringName = RegionDB.SIKCITY, checkpoint: String = "Supply_altar_front", flags: Array = [],
		more_bosses: Array[StringName] = []) -> void:
	var bosses: Array[StringName] = FIVE.duplicate()
	bosses.append_array(more_bosses)
	var doc := preload("res://tests/integration/test_city.gd").doc_with(bosses, region, checkpoint)
	var st: Dictionary = doc.game.state
	st["story"] = flags
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	# 고인돌 제단은 Lv 120부터 열린다(사장님 결정).
	GameState.progress.level = maxi(GameState.progress.level, GochujangArena.MIN_LEVEL)
	await wait_physics_frames(6)


func _place(p: Player, at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()


## frames 동안 플레이어를 살려 두고(체력 가득) 싸움터 안쪽 자리에 붙잡아 둔다.
func _hold(frames: int, keep_at := Vector3.INF) -> void:
	for i in frames:
		await wait_physics_frames(1)
		if game.player.alive:
			game.player.stats.hp = game.player.stats.max_hp
		if keep_at != Vector3.INF and game.player.global_position.distance_to(keep_at) > 3.0:
			_place(game.player, keep_at)


func _hold_until(cond: Callable, frames: int, keep_at := Vector3.INF) -> bool:
	for i in frames:
		if cond.call():
			return true
		await _hold(1, keep_at)
	return bool(cond.call())


func _spot(arena: GochujangArena) -> Vector3:
	return arena.center + Vector3(0, 0.3, 20.0)


func _enter() -> GochujangArena:
	var arena := game.sikcity.arena
	_place(game.player, _spot(arena))
	await _hold_until(func() -> bool: return arena.fighting, 120, _spot(arena))
	return arena


## Lv 120이 안 되면 고인돌 제단이 잠겨 있고, 고~추장과 싸울 수 없다(사장님 결정: 식시티만).
func test_altar_is_locked_below_level_120() -> void:
	await _start()
	var arena := game.sikcity.arena
	GameState.progress.level = GochujangArena.MIN_LEVEL - 1
	await wait_physics_frames(4)
	assert_true(arena.level_locked())
	assert_true(arena.is_gate_locked(), "레벨이 모자라면 문이 닫혀 있다")
	assert_false(arena.fighting)
	assert_true(arena.active_boss().dormant, "고~추장은 깨어나지 않는다")
	GameState.progress.level = GochujangArena.MIN_LEVEL
	await wait_physics_frames(4)
	assert_false(arena.level_locked())
	assert_false(arena.is_gate_locked(), "Lv 120이 되면 문이 열린다")


func _hit(b: GochujangBoss, amount: float) -> void:
	b._apply_damage(amount, DamageInfo.create(amount, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)


# --- 등록·수치 ---

func test_bosses_registered_levels_and_buffs() -> void:
	var chief := GameDB.enemy(&"gochu_chief")
	var cho := GameDB.enemy(&"cho_gochujang")
	assert_eq(chief.display_name, "추장추장 고~추장", "사장님이 지은 이름 그대로")
	assert_eq(cho.display_name, "고추장고추장 초~고추장", "사장님이 지은 이름 그대로")
	assert_eq(chief.level, 140)
	assert_eq(cho.level, 150)
	assert_eq(chief.threat_tier, EnemyData.ThreatTier.BOSS, "부하 보스도 보스 등급(패리가 안 통한다)")
	assert_eq(cho.threat_tier, EnemyData.ThreatTier.BOSS)
	assert_gt(cho.max_hp, GameDB.enemy(&"giant_reko").max_hp, "진짜 보스는 거대 렉오(38,000)보다 높다")
	# 사장님 결정(2026-12): 두 추장 모두 체력 250,000. 공격력: 고~추장 박치기 150 · 휘두르기 200, 초~고추장 박치기 230 · 내려치기 300.
	# 게임 안 값은 사장님 배율(EnemyPower, 모든 지역: 보스 체력 2배·공격력 1.5배)을 곱한 것이다(둘 다 보스로 센다).
	assert_eq(cho.max_hp, 250000.0 * EnemyPower.HP_MULT)
	assert_eq(chief.max_hp, 250000.0 * EnemyPower.HP_MULT)
	var dmg := func(d: EnemyData, id: StringName) -> float:
		for a in d.attacks:
			if a.id == id:
				return a.damage
		return -1.0
	assert_eq(dmg.call(chief, &"headbutt"), 150.0 * EnemyPower.BOSS_DAMAGE_MULT, "고~추장 박치기(약한 공격)")
	assert_eq(dmg.call(chief, &"jar_swing"), 200.0 * EnemyPower.BOSS_DAMAGE_MULT, "고~추장 일반 공격(항아리 휘두르기, 센 공격)")
	var splash: float = dmg.call(chief, &"paste_splash")
	assert_true(splash >= 150.0 * EnemyPower.BOSS_DAMAGE_MULT and splash <= 200.0 * EnemyPower.BOSS_DAMAGE_MULT, "고추장 뿌리기는 150~200 사이: %s" % splash)
	assert_eq(dmg.call(cho, &"headbutt"), 230.0 * EnemyPower.BOSS_DAMAGE_MULT, "초~고추장 박치기")
	assert_eq(dmg.call(cho, &"bottle_smash"), 300.0 * EnemyPower.BOSS_DAMAGE_MULT, "초~고추장 일반 공격(병 내려치기)")
	for id: StringName in [&"sour_spray", &"ground_stomp"]:
		var v: float = dmg.call(cho, id)
		assert_true(v >= 230.0 * EnemyPower.BOSS_DAMAGE_MULT and v <= 300.0 * EnemyPower.BOSS_DAMAGE_MULT, "%s는 230~300 사이: %s" % [id, v])
	# 스포츠카(초~고추장이 되살아날 때): 체력 5,000, 공격은 한 번에 30 — 몬스터로 세어 체력·공격력 2배(10,000 · 60)
	var car := GameDB.enemy(&"sports_car")
	assert_not_null(car)
	assert_eq(car.max_hp, 5000.0 * EnemyPower.HP_MULT)
	assert_false(car.in_catalog, "보스 소환수는 카탈로그 종이 아니다")
	for a in car.attacks:
		assert_eq(a.damage, 30.0 * EnemyPower.MONSTER_DAMAGE_MULT, "스포츠카 %s 한 번에 60" % a.id)
	# 필살기 수치(사장님 결정, 글자 그대로)
	var b1: Dictionary = GochujangBoss.BUFFS[&"gochu_chief"]
	assert_near(float(b1.attack), 0.75, 0.0001, "고~추장 공격력 +75%")
	assert_near(float(b1.attack_speed), 0.25, 0.0001, "공격속도 +25%")
	assert_near(float(b1.move), 0.30, 0.0001, "이동속도 +30%")
	assert_near(float(b1.headbutt), 0.30, 0.0001, "박치기 +30%")
	var b2: Dictionary = GochujangBoss.BUFFS[&"cho_gochujang"]
	assert_near(float(b2.attack), 1.25, 0.0001, "초~고추장 공격력 +125%")
	assert_near(float(b2.attack_speed), 0.50, 0.0001, "공격속도 +50%")
	assert_near(float(b2.move), 0.50, 0.0001, "이동속도 +50%")
	assert_near(float(b2.headbutt), 0.50, 0.0001, "박치기 +50%")
	# 둘 다 박치기(돌진, 막을 수 없다)와 필살기가 있다.
	for d: EnemyData in [chief, cho]:
		var ids := d.attacks.map(func(a: EnemyAttackData) -> StringName: return a.id)
		assert_true(ids.has(&"headbutt"), "%s 박치기" % d.id)
		assert_true(ids.has(&"feast"), "%s 필살기" % d.id)
		for a in d.attacks:
			if a.id == &"headbutt":
				assert_eq(a.kind, EnemyAttackData.Kind.CHARGE, "박치기는 머리로 들이받는 돌진")
				assert_false(a.parryable)
	# 지역 보스는 진짜 보스, 부하 보스는 카탈로그에서 일반으로 센다.
	assert_eq(RegionDB.boss_of(RegionDB.SIKCITY), &"cho_gochujang")
	assert_true(MonsterCatalog.SUB_BOSSES.has(&"gochu_chief"))


# --- 싸움터 규칙 ---

func test_altar_locks_clears_nullifies_and_skull_marker() -> void:
	await _start()
	var sk := game.sikcity
	var arena := sk.arena
	assert_not_null(arena.chief, "제단 앞에 고~추장")
	assert_true(arena.chief.dormant, "쭈그려 앉아 기다린다")
	assert_eq(sk.area_at(SikLayout.ARENA.get_center()), &"dolmen_altar")
	assert_false(arena.chief.parry_skill_works(), "부하 보스에게도 패리가 안 통한다")
	var marker := sk.boss_marker()
	assert_ne(marker, Vector2.INF, "해골 표식")
	await wait_frames(3)
	var skulls := 0
	for m: Dictionary in game.hud._compass.markers:
		if m.get("kind", &"") == &"boss":
			skulls += 1
	assert_eq(skulls, 1, "나침반에 해골 표식")
	# 선돌 울이 막고 문으로만 드나든다.
	var space := sk.get_world_3d().direct_space_state
	var y := arena.center.y + 2.0
	var wall := PhysicsRayQueryParameters3D.create(Vector3(15, y, SikLayout.ARENA.end.y + 6.0), Vector3(15, y, SikLayout.ARENA.end.y - 6.0),
		CombatLayers.WORLD)
	assert_false(space.intersect_ray(wall).is_empty(), "선돌 울이 막는다")
	var door := PhysicsRayQueryParameters3D.create(Vector3(0, y, SikLayout.ARENA.end.y + 6.0), Vector3(0, y, SikLayout.ARENA.end.y - 6.0),
		CombatLayers.WORLD)
	assert_true(space.intersect_ray(door).is_empty(), "열린 문으로 지나간다")
	# 안과 밖에 몬스터 하나씩
	var inside := EnemyBody.create(&"spear_warrior")
	sk.add_child(inside)
	inside.global_position = arena.center + Vector3(-12, 0.3, 6)
	inside.reset_physics_interpolation()
	var outside := EnemyBody.create(&"sabertooth")
	sk.add_child(outside)
	outside.global_position = arena.gate_center + Vector3(6, 0.3, 16)
	outside.reset_physics_interpolation()
	await _hold(3)
	arena = await _enter()
	assert_true(arena.fighting, "들어서자 싸움이 시작된다")
	assert_false(arena.chief.dormant, "고~추장이 일어난다")
	assert_true(arena.is_gate_locked(), "문이 통나무 창살로 잠긴다")
	await wait_frames(2)
	assert_ge(arena.cleared_at_start, 1, "안의 몬스터가 사라졌다")
	assert_false(is_instance_valid(inside) and not inside.is_queued_for_deletion())
	assert_true(is_instance_valid(outside) and not outside.is_queued_for_deletion(), "밖의 몬스터는 그대로")
	await _hold(40, _spot(arena))
	var gc := arena.gate_center
	var q := PhysicsRayQueryParameters3D.create(gc + Vector3(0, 1.5, 3.0), gc + Vector3(0, 1.5, -3.0), CombatLayers.WORLD)
	assert_false(space.intersect_ray(q).is_empty(), "창살이 문을 막는다")
	# 밖에서 한 공격은 무효
	var chief := arena.chief
	var hp0 := chief.hp
	_place(game.player, gc + Vector3(0, 0.3, 6.0))
	var info := DamageInfo.create(500.0, DamageInfo.Kind.GUN, game.player)
	assert_true(chief.attack_from_outside(info), "울 밖에 서 있으면")
	assert_null(chief.receive_hit(info, null), "공격이 닿지 않는다")
	chief._apply_damage(500.0, info, Hurtbox.Zone.WEAK_POINT)
	assert_eq(chief.hp, hp0, "피해 0(무효)")
	assert_gt(chief.nullified_hits, 0)
	_place(game.player, _spot(arena))
	_hit(chief, 1200.0)
	assert_lt(chief.hp, hp0, "안에서는 들어간다")
	var bar := sk.boss_bar_state()
	assert_eq(String(bar.get("name", "")), "추장추장 고~추장", "보스 체력바")


# --- 필살기 ---

func test_chief_feast_cannot_be_skipped_opens_window_and_buffs() -> void:
	await _start()
	var arena := await _enter()
	var chief := arena.chief
	assert_false(chief.enraged)
	assert_near(chief.attack_mult(), 1.0, 0.0001)
	var base_mult := chief.damage_mult
	var base_head := chief.headbutt_damage()
	# 큰 한 방으로도 절반 아래로 내려가지 않는다(먹는 장면을 건너뛰지 못한다).
	_hit(chief, chief.data.max_hp * 5.0)
	assert_true(chief.is_alive())
	assert_near(chief.health_ratio(), GochujangBoss.FEAST_RATIO, 0.001, "절반에서 멈춘다")
	_hit(chief, 5000.0)
	assert_near(chief.health_ratio(), GochujangBoss.FEAST_RATIO, 0.001, "먹기 전에는 더 내려가지 않는다")
	assert_true(chief.feast_pending(), "고추장을 먹으러 간다")
	# 먹기 시작하면(전조) 빈틈: 공격하지 않고, 맞으면 체력이 깎인다.
	var ok := await _hold_until(func() -> bool: return chief.is_feasting(), 600, _spot(arena))
	assert_true(ok, "필살기를 시작했다")
	var hp_feast := chief.hp
	_hit(chief, 800.0)
	assert_lt(chief.hp, hp_feast, "먹는 동안 맞는다(빈틈)")
	assert_eq(String(chief._attack.id), "feast")
	ok = await _hold_until(func() -> bool: return chief.enraged, 240, _spot(arena))
	assert_true(ok, "다 먹었다")
	# 버프 수치(사장님 결정): 공격력 +75% · 공격속도 +25% · 이동속도와 박치기 +30%
	assert_near(chief.attack_mult(), 1.75, 0.0001)
	assert_near(chief.attack_speed_mult(), 1.25, 0.0001)
	assert_near(chief.move_mult(), 1.30, 0.0001)
	assert_near(chief.headbutt_mult(), 1.30, 0.0001)
	assert_near(chief.damage_mult, base_mult * 1.75, 0.0001, "공격력 버프가 피해 배율에 든다")
	assert_near(chief.headbutt_damage(), base_head * 1.75 * 1.30, 0.01, "박치기 = 기본 × 공격력 × 박치기")
	# 필살기 뒤 숫자(사장님 결정 고정): 박치기 150 × 1.75 × 1.3 ≈ 341, 항아리 휘두르기 200 × 1.75 = 350
	assert_near(base_mult, 1.0, 0.0001)
	assert_near(chief.headbutt_damage(), 341.25 * EnemyPower.BOSS_DAMAGE_MULT, 0.01, "필살기 뒤 고~추장 박치기 약 341 × 1.5")
	for a in chief.data.attacks:
		if a.id == &"jar_swing":
			assert_near(a.damage * chief.damage_mult, 350.0 * EnemyPower.BOSS_DAMAGE_MULT, 0.01, "필살기 뒤 고~추장 휘두르기 350 × 1.5")
	# 얼굴이 빨개진다(얼굴 덮개가 보이고 붉은 빛).
	await _hold(90, _spot(arena))
	assert_gt(chief.red_amount(), 0.95, "얼굴이 새빨개졌다")
	assert_true(chief._face.visible, "빨간 얼굴이 보인다")
	assert_gt(chief._face_mat.albedo_color.a, 0.5)
	assert_true(arena.boss_bar_state().get("hot", false), "체력바 안내가 빨개진 것을 알린다")
	# 필살기는 한 번뿐이고 버프는 끝까지 간다.
	_hit(chief, 2000.0)
	await _hold(120, _spot(arena))
	assert_true(chief.enraged, "버프는 끝까지")
	assert_false(chief.is_feasting(), "두 번 먹지 않는다")
	# 공격속도: 재사용 대기도 짧아진다.
	chief._cooldowns.clear()
	var a: EnemyAttackData = chief.data.attacks[0]
	chief._attack = a
	chief._end_attack(true)
	assert_near(float(chief._cooldowns[a.id]), a.cooldown * float(Settings.difficulty_params().attack_cooldown_mult) / 1.25, 0.001,
		"재사용 대기 ÷ 1.25")


# --- 새 흐름: 고추장 무기 → 꺼지는 바닥·유령 → 아래 지역 ---

func _kill_chief(arena: GochujangArena) -> void:
	var chief := arena.chief
	chief.feast_started = true
	_hit(chief, chief.data.max_hp * 2.0)
	await wait_physics_frames(2)


func test_chief_drops_lure_bagging_it_falls_ghost_takes_it_and_lands_below() -> void:
	await _start()
	var sk := game.sikcity
	var arena := await _enter()
	await _kill_chief(arena)
	assert_false(arena.chief.is_alive(), "고~추장이 쓰러졌다")
	assert_eq(arena.stage, GochujangArena.Stage.DOWN)
	assert_false(arena.is_gate_locked(), "문이 열린다")
	assert_false(GameState.boss_defeated(&"gochu_chief"), "부하 보스는 지역 보스 처치 기록에 남지 않는다")
	assert_false(GameState.boss_defeated(&"cho_gochujang"))
	assert_true(GameState.boss_loot_pending(&"gochu_chief"), "고추장 무기가 바닥에 있다")
	var lure := arena.lure
	assert_not_null(lure, "그 자리에 고추장 무기")
	assert_eq(lure.item.custom_name, "고추장 항아리 산탄총")
	assert_lt(Vector2(lure.global_position.x, lure.global_position.z).distance_to(
		Vector2(arena.chief.global_position.x, arena.chief.global_position.z)), 3.0, "쓰러진 자리")
	assert_eq(sk.boss_marker(), SikLayout.ALTAR, "해골 표식은 제단")
	for e in runner.get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		assert_ne((e as Enemy).data.id, &"cho_gochujang", "초~고추장이 고인돌 위에서 뛰어내리지 않는다")
	# 줍는다 → 가방에 들어오는 순간 바닥이 꺼진다.
	var xp0 := GameState.progress.total_xp
	lure.interact(game.player)
	assert_true(GameState.owns_named("고추장 항아리 산탄총"), "가방에 들어왔다")
	assert_true(game.is_story_playing(), "연출이 시작됐다")
	assert_false(game.player.input_enabled, "조작을 막는다")
	assert_true(game.player.is_invulnerable(), "연출 중에는 다치지 않는다")
	assert_ne(game.save_block_reason(), "", "연출 중에는 저장하지 않는다")
	assert_false(GochuGhostFall.seen())
	var fall := game.ghost_fall
	var ok := await _hold_until(func() -> bool: return fall.taken, int(GochuGhostFall.TAKE_AT * 60.0) + 30)
	assert_true(ok, "유령이 무기를 가져갔다")
	assert_not_null(fall._ghost, "유령이 보인다")
	assert_false(GameState.owns_named("고추장 항아리 산탄총"), "가방에서 사라졌다")
	assert_true(GochuGhostFall.seen(), "연출을 본 것이 남는다")
	ok = await _hold_until(func() -> bool: return game.sikdeep != null, 200)
	assert_true(ok, "아래 지역으로 떨어졌다")
	ok = await _hold_until(func() -> bool: return not game.is_story_playing(), 120)
	assert_true(ok, "연출이 끝났다")
	assert_true(game.player.input_enabled, "다시 움직인다")
	assert_false(game.player.is_invulnerable())
	assert_eq(game.region.region_id(), RegionDB.SIK_DEEP)
	assert_eq(RegionDB.region_name(RegionDB.SIK_DEEP), "식#@싯2347..?티", "사장님이 지은 이름 그대로")
	assert_true(game.player.camera.current, "플레이어 눈으로 돌아왔다")
	var land := SikDeepLayout.cell_center(SikDeepLayout.START)
	assert_lt(Vector2(game.player.global_position.x, game.player.global_position.z).distance_to(land), 8.0, "떨어진 자리")
	assert_eq(game.checkpoint_point, game.sikdeep.landing_supply, "부활 지점은 떨어진 자리")
	assert_lt(GameState.progress.total_xp - xp0, 100000, "고~추장 경험치를 다시 벌지 않는다")
	# 저장: 지역과 이야기 표시가 남는다.
	var saved := game.collect_save()
	assert_eq(String(saved.region), "sikcity_deep")
	assert_true((saved.state.story as Array).has("gochu_ghost_seen"), "저장에 이야기 진행")
	assert_false(game.save_block_reason().contains("연출"), "연출이 끝나면 연출 때문에 막히지 않는다")
	# 아래에서도 해골 표식이 초~고추장(둥지)을 가리킨다.
	assert_ne(game.sikdeep.boss_marker(), Vector2.INF)
	assert_true(SikDeepLayout.in_arena(game.sikdeep.boss_marker(), 1.0), "해골은 둥지")


## 연출을 본 캐릭터: 고~추장이 다시 나오지 않고(경험치 반복 벌이 없음) 제단 앞 꺼진 구멍으로 뛰어내려 아래 지역으로 간다.
func test_seen_character_skips_chief_and_jumps_into_hole() -> void:
	await _start(RegionDB.SIKCITY, "Supply_altar_front", ["gochu_ghost_seen"])
	var sk := game.sikcity
	var arena := sk.arena
	assert_null(arena.chief, "고~추장은 다시 나오지 않는다")
	assert_not_null(arena.fall_hole, "제단 앞에 꺼진 구멍")
	assert_eq(sk.boss_marker(), SikLayout.ALTAR, "위에서는 해골이 제단을 가리킨다")
	assert_true(arena.fall_hole.is_open_for(game.player))
	assert_true(game.use_portal(game.player, arena.fall_hole), "뛰어내린다")
	var ok := await _hold_until(func() -> bool: return game.sikdeep != null, 30)
	assert_true(ok)
	assert_eq(game.checkpoint_point, game.sikdeep.landing_supply)
	# 아래에서 쓰러지면 떨어진 자리에서 다시 시작한다.
	var far := SikDeepLayout.cell_center(Vector2i(9, 7))
	_place(game.player, Vector3(far.x, 0.3, far.y))
	await wait_physics_frames(2)
	game.player.stats.take_damage(999999.0)
	await wait_seconds(Game.RESPAWN_DELAY + 0.6)
	assert_true(game.player.alive)
	assert_eq(game.region.region_id(), RegionDB.SIK_DEEP, "아래 지역 그대로")
	var land := game.sikdeep.landing_supply.global_position
	assert_lt(game.player.global_position.distance_to(land), 6.0, "떨어진 자리에서 다시 시작")
	# 위로 올라가는 덩굴 출구는 없다(사장님 결정).
	assert_null(game.sikdeep.find_child("VineExit", true, false), "덩굴 출구는 없다")



## 고추장 무기를 줍지 않고 떠났다 돌아와도(불러와도) 고~추장은 다시 나오지 않고 무기가 제단 앞에 그대로 있다.
func test_unpicked_lure_waits_and_chief_does_not_respawn() -> void:
	await _start()
	var arena := await _enter()
	await _kill_chief(arena)
	assert_true(GameState.boss_loot_pending(&"gochu_chief"))
	var doc := {"game": game.collect_save()}
	game.queue_free()
	await wait_frames(3)
	GameState.reset_session()
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(8)
	var a2 := game.sikcity.arena
	assert_null(a2.chief, "고~추장은 다시 나오지 않는다")
	assert_not_null(a2.lure, "고추장 무기가 제단 앞에 그대로")
	assert_false(GochuGhostFall.seen())
	assert_null(a2.fall_hole, "아직 구멍은 없다")


## 초~고추장을 이미 쓰러뜨린 캐릭터: 고~추장은 나오지 않고, 고추장 무기가 어떻게든 가방에 들어와도 바닥이 꺼지지 않는다
## (유령이 곧바로 가져가 끝내 가질 수 없다). 본부장 해석: 고추장 무기 자체가 떨어지지 않는다(사장님 확인 필요).
func test_cho_defeated_character_does_not_fall_and_cannot_keep_lure() -> void:
	var cho: Array[StringName] = [&"cho_gochujang"]
	await _start(RegionDB.SIKCITY, "Supply_altar_front", [], cho)
	var arena := game.sikcity.arena
	assert_null(arena.chief)
	assert_not_null(arena.fall_hole, "초~고추장을 쓰러뜨린 캐릭터도 꺼진 구멍으로 공룡 골짜기에 다시 간다")
	assert_false(GochuGhostFall.lure_allowed(), "고추장 무기가 떨어지지 않는다")
	assert_null(arena._place_lure(Vector2(0, -290)))
	assert_eq(game.sikcity.boss_marker(), Vector2.INF, "해골 표식 없음")
	var item := GochuGhostFall.make_lure()
	assert_true(GameState.add_to_bag(item))
	await wait_physics_frames(2)
	assert_false(game.is_story_playing(), "바닥이 꺼지지 않는다")
	assert_eq(game.region.region_id(), RegionDB.SIKCITY)
	assert_false(GameState.owns_named(SikDrops.lure_name()), "그래도 고추장 무기는 가질 수 없다")


# --- 아래 지역 「식#@싯2347..?티」 ---

func test_deep_valley_is_a_maze_with_dinosaurs_130_to_135() -> void:
	# 골짜기 미로: 떨어진 자리에서 둥지까지 걸어서 닿고, 갈림길·막다른 길이 있다.
	var reach := SikDeepLayout.reachable_from(SikDeepLayout.START)
	assert_true(reach.has(SikDeepLayout.GATE), "둥지 문까지 길이 있다")
	assert_true(reach.has(Vector2i(5, 2)), "둥지 안까지")
	var dead_ends := 0
	var forks := 0
	for r in SikDeepLayout.ROWS:
		for c in SikDeepLayout.COLS:
			var cc := Vector2i(c, r)
			if SikDeepLayout.kind_at(cc) != "." and SikDeepLayout.kind_at(cc) != "S":
				continue
			assert_true(reach.has(cc), "모든 골짜기 칸에 닿는다 %s" % cc)
			var n := SikDeepLayout.neighbors(cc).size()
			if n == 1:
				dead_ends += 1
			elif n >= 3:
				forks += 1
	assert_ge(dead_ends, 2, "막다른 길")
	assert_ge(forks, 3, "갈림길")
	# 공룡: 셋 이상, 전부 Lv 130~135, 실루엣(모델)·공격·약점이 서로 다르다.
	assert_ge(SikSpecies.DINOS.size(), 3)
	var weak_labels := {}
	var attack_sets := {}
	for id: StringName in SikSpecies.DINOS:
		var d := GameDB.enemy(id)
		assert_not_null(d, "%s 데이터" % id)
		assert_true(d.level >= 130 and d.level <= 135, "%s Lv %d" % [id, d.level])
		assert_eq(d.family, "공룡")
		assert_true(MonsterCatalog.SPECIES_REGION.has(id), "%s 카탈로그 지역" % id)
		assert_true(SikModels.has_model(d.model_id), "%s 모델" % id)
		assert_true(ItemDB.DROPS.has(id) and ItemDB.SILVER.has(id), "%s 재료·은화" % id)
		var plan: Dictionary = SikSpecies.plan(id)
		for hb: Array in plan.hurtboxes:
			if hb[1] == Hurtbox.Zone.WEAK_POINT:
				weak_labels[String(hb[3])] = true
		var ids: Array[String] = []
		for a in d.attacks:
			ids.append(String(a.id))
		attack_sets[",".join(ids)] = true
	assert_eq(weak_labels.size(), SikSpecies.DINOS.size(), "약점이 서로 다르다")
	assert_eq(attack_sets.size(), SikSpecies.DINOS.size(), "공격 패턴이 서로 다르다")
	# 실제 지역: 무리는 공룡만, 골짜기 바닥에(둥지 밖), 둥지에는 초~고추장(Lv 150, 체력 52,000).
	await _start(RegionDB.SIK_DEEP, "Supply_deep_landing", ["gochu_ghost_seen"])
	var deep := game.sikdeep
	assert_not_null(deep)
	assert_eq(RegionDB.parent_of(RegionDB.SIK_DEEP), RegionDB.SIKCITY)
	assert_ge(deep.groups.size(), 6)
	var kinds := {}
	for g in deep.groups:
		var gp := Vector2(g.global_position.x, g.global_position.z)
		assert_true(SikDeepLayout.is_floor(SikDeepLayout.cell_at(gp)), "%s 골짜기 바닥" % g.name)
		assert_false(SikDeepLayout.in_arena(gp, 2.0), "%s 둥지 밖" % g.name)
		for e in g.members:
			kinds[e.data.id] = true
			assert_true(SikSpecies.DINOS.has(e.data.id), "공룡만: %s" % e.data.id)
			assert_true(e.data.level >= 130 and e.data.level <= 135)
	for id: StringName in SikSpecies.DINOS:
		assert_true(kinds.has(id), "골짜기에 %s" % id)
	var cho := deep.arena.boss
	assert_not_null(cho, "둥지에 초~고추장")
	assert_eq(cho.data.level, 150)
	assert_eq(cho.data.max_hp, 250000.0 * EnemyPower.HP_MULT)
	assert_true(cho.dormant)
	assert_not_null(deep.map_texture())
	assert_eq(deep.area_at(SikDeepLayout.arena_rect().get_center()), &"cho_den")
	for i in 300:
		await wait_physics_frames(1)
		if deep.is_baked():
			break
	assert_true(deep.is_baked(), "길찾기 그물")
	# 벼랑이 막는다: 떨어진 자리에서 남쪽 벽으로 쏜 광선이 맞는다.
	var space := deep.get_world_3d().direct_space_state
	var s := SikDeepLayout.cell_center(SikDeepLayout.START)
	var q := PhysicsRayQueryParameters3D.create(Vector3(s.x, 2.0, s.y), Vector3(s.x, 2.0, s.y + 20.0), CombatLayers.WORLD)
	assert_false(space.intersect_ray(q).is_empty(), "벼랑")


func _den_spot(arena: ChoArena) -> Vector3:
	return arena.center + Vector3(0, 0.3, 12.0)


func _enter_den() -> ChoArena:
	var arena := game.sikdeep.arena
	_place(game.player, _den_spot(arena))
	await _hold_until(func() -> bool: return arena.fighting, 120, _den_spot(arena))
	return arena


func test_cho_in_den_feast_rewards_portal_and_weapon() -> void:
	await _start(RegionDB.SIK_DEEP, "Supply_deep_den", ["gochu_ghost_seen"])
	var deep := game.sikdeep
	var arena := await _enter_den()
	var spot := _den_spot(arena)
	assert_true(arena.fighting, "둥지에 들어서자 싸움이 시작된다")
	assert_true(arena.is_gate_locked(), "문이 통나무 창살로 잠긴다")
	var cho := arena.boss
	assert_false(cho.dormant)
	await _hold(30, spot)
	assert_eq(String(deep.boss_bar_state().get("name", "")), "고추장고추장 초~고추장")
	assert_false(arena.portal.is_open_for(game.player), "쓰러뜨리기 전에는 포탈이 없다")
	# 밖에서 한 공격은 무효
	var hp0 := cho.hp
	_place(game.player, arena.gate_center + Vector3(0, 0.3, 6.0))
	var info := DamageInfo.create(500.0, DamageInfo.Kind.GUN, game.player)
	assert_true(cho.attack_from_outside(info), "둥지 밖")
	cho._apply_damage(500.0, info, Hurtbox.Zone.WEAK_POINT)
	assert_eq(cho.hp, hp0, "피해 0(무효)")
	_place(game.player, spot)
	# 필살기 수치 그대로
	_hit(cho, cho.data.max_hp * 3.0)
	assert_near(cho.health_ratio(), 0.5, 0.001, "절반에서 멈춘다")
	var ok := await _hold_until(func() -> bool: return cho.enraged, 900, spot)
	assert_true(ok, "초고추장을 들이켰다")
	assert_near(cho.attack_mult(), 2.25, 0.0001, "공격력 +125%")
	assert_near(cho.attack_speed_mult(), 1.5, 0.0001, "공격속도 +50%")
	assert_near(cho.move_mult(), 1.5, 0.0001, "이동속도 +50%")
	assert_near(cho.headbutt_mult(), 1.5, 0.0001, "박치기 +50%")
	# 필살기 뒤 숫자(사장님 결정 고정): 박치기 230 × 2.25 × 1.5 ≈ 776, 병 내려치기 300 × 2.25 = 675
	assert_near(cho.headbutt_damage(), 776.25 * EnemyPower.BOSS_DAMAGE_MULT, 0.01, "필살기 뒤 초~고추장 박치기 약 776 × 1.5")
	for a in cho.data.attacks:
		if a.id == &"bottle_smash":
			assert_near(a.damage * cho.damage_mult, 675.0 * EnemyPower.BOSS_DAMAGE_MULT, 0.01, "필살기 뒤 초~고추장 내려치기 675 × 1.5")
	var silver0 := GameState.wallet.total()
	# 처음 잡을 때: 체력을 다 깎아도 죽지 않고 유령이 되살린다(조작 막고 무적).
	assert_true(cho.revive_armed, "아직 못 깬 캐릭터: 되살아나기가 켜져 있다")
	_hit(cho, cho.data.max_hp * 2.0)
	assert_true(cho.is_alive(), "처음에는 죽지 않는다")
	assert_true(cho.reviving, "쓰러져 되살아나기를 기다린다")
	assert_false(GameState.boss_defeated(&"cho_gochujang"), "아직 처치 기록이 없다")
	await wait_physics_frames(2)
	assert_true(arena.is_reviving(), "유령 연출")
	assert_true(game.player.story_lock, "연출 동안 조작을 막고 무적")
	assert_false(game.player.input_enabled)
	assert_not_null(arena.revive_scene._ghost, "고추장 무기를 훔쳐 간 유령이 나타난다")
	var hp_down := cho.hp
	_hit(cho, 1000.0)
	assert_eq(cho.hp, hp_down, "쓰러져 있는 동안은 맞지 않는다")
	assert_eq(int(deep.boss_bar_state().get("phase", 0)), 2)
	ok = await _hold_until(func() -> bool: return cho.revived, 260, spot)
	assert_true(ok, "유령의 마법으로 되살아났다")
	assert_eq(cho.data.max_hp, 300000.0 * EnemyPower.HP_MULT, "되살아난 체력 300,000 × 2(보스로 센다)")
	assert_eq(cho.hp, 300000.0 * EnemyPower.HP_MULT)
	assert_near(cho.health_ratio(), 1.0, 0.0001, "체력바가 300,000 기준으로 다시 찬다")
	assert_true(cho.enraged, "필살기를 먹은 상태 그대로")
	assert_near(cho.headbutt_damage(), 776.25 * EnemyPower.BOSS_DAMAGE_MULT, 0.01)
	assert_eq(arena.cars.size(), ChoArena.CAR_COUNT, "스포츠카 3대")
	assert_eq(arena.cars_alive(), 3)
	for c in arena.cars:
		assert_eq(c.data.id, &"sports_car")
		assert_eq(c.data.max_hp, 5000.0 * EnemyPower.HP_MULT, "스포츠카 체력 5,000 × 2")
		assert_eq(c.hp, 5000.0 * EnemyPower.HP_MULT)
		assert_eq(c.data.level, 150)
		assert_true(arena.contains(c.global_position), "둥지 안")
		for a in c.data.attacks:
			assert_near(a.damage * c.damage_mult, 30.0 * EnemyPower.MONSTER_DAMAGE_MULT, 0.001, "스포츠카 공격 한 번에 30 × 2")
	assert_eq(int(deep.boss_bar_state().get("phase", 0)), 3)
	ok = await _hold_until(func() -> bool: return not game.player.story_lock, 120, spot)
	assert_true(ok, "연출이 끝나면 다시 움직인다")
	assert_true(game.player.input_enabled)
	assert_false(arena.is_reviving())
	assert_eq(arena.cars_alive(), 3, "둥지 청소가 스포츠카를 없애지 않는다")
	assert_false(GameState.boss_defeated(&"cho_gochujang"), "되살아난 뒤 쓰러뜨려야 처치 기록")
	# 스포츠카가 남아 있어도 초~고추장을 때릴 수 있다(방벽 없음).
	var hp_rev := cho.hp
	_hit(cho, 1000.0)
	assert_lt(cho.hp, hp_rev, "스포츠카가 있어도 맞는다")
	_hit(cho, cho.data.max_hp * 2.0)
	assert_false(cho.is_alive(), "되살아난 뒤에는 쓰러진다")
	assert_eq(arena.revive_count, 1, "되살아나기는 한 번뿐")
	await wait_physics_frames(3)
	assert_eq(arena.cars_alive(), 0, "초~고추장이 쓰러지면 남은 스포츠카는 사라진다")
	assert_true(GameState.boss_defeated(&"cho_gochujang"), "처치 기록")
	assert_eq(deep.boss_marker(), Vector2.INF, "해골이 사라진다")
	assert_false(arena.is_gate_locked(), "문이 열린다")
	assert_true(GameState.titles.has(&"chapter6_diploma"), "칭호 「챕터 6 수료증」")
	assert_true(GameState.titles.has(&"cho_emptier"), "칭호 「초고추장을 비운 자」")
	assert_eq(GameState.item_count(&"cho_core"), 1, "초~고추장의 핵")
	assert_ge(GameState.wallet.total() - silver0, ChoArena.FIRST_KILL_SILVER)
	# 그 자리에 초고추장 무기
	var dropped: WeaponPickup = null
	for n in runner.get_tree().root.find_children("*", "WeaponPickup", true, false):
		if (n as WeaponPickup).boss_loot == &"cho_gochujang":
			dropped = n
	assert_not_null(dropped, "바닥에 초고추장 무기")
	assert_eq(dropped.item.custom_name, "초~고추장의 고추 대검")
	assert_true(dropped.item.rarity >= ItemRarity.Tier.LEGENDARY and dropped.item.rarity <= ItemRarity.Tier.UNIQUE,
		"보스 무기는 전설~유니크")
	dropped.interact(game.player)
	assert_true(GameState.owns_named("초~고추장의 고추 대검"), "초고추장 무기는 얻는다")
	assert_false(GameState.owns_named("고추장 항아리 산탄총"), "고추장 무기는 없다")
	await wait_physics_frames(2)
	assert_false(game.is_story_playing(), "초고추장 무기로는 바닥이 꺼지지 않는다")
	# 포탈이 생긴다: 타면 식시티 고인돌 제단 앞으로 돌아간다.
	assert_true(arena.portal.is_open_for(game.player), "포탈이 열렸다")
	assert_true(game.use_portal(game.player, arena.portal))
	ok = await _hold_until(func() -> bool: return game.sikcity != null, 30)
	assert_true(ok, "식시티로 돌아왔다")
	var altar := game.sikcity.altar_supply().global_position
	assert_lt(game.player.global_position.distance_to(altar), 8.0, "고인돌 제단 앞")
	assert_null(game.sikcity.arena.chief, "고~추장은 다시 나오지 않는다")
	assert_eq(game.sikcity.boss_marker(), Vector2.INF)
	# 식시티의 보스 포탈: 파레고로 돌아가는 것과 7지역 「세비」(감옥)로 가는 것(꺼진 구멍은 문). 감옥 포탈은 초~고추장을 깬 캐릭터에게 보인다.
	var portals := game.sikcity.find_children("*", "RegionPortal", true, false).filter(
		func(n: Node) -> bool: return not (n is RegionDoor))
	assert_eq(portals.size(), 2)
	assert_true(game.sikcity.prison_portal.is_open_for(game.player), "초~고추장을 쓰러뜨리면 세비 포탈이 보인다")


## 되살아난 뒤 쓰러지면 처음으로: 다시 250,000부터, 스포츠카는 사라지고, 되살아나기도 다시 한다(아직 못 깬 캐릭터).
func test_cho_revive_resets_when_player_dies() -> void:
	await _start(RegionDB.SIK_DEEP, "Supply_deep_den", ["gochu_ghost_seen"])
	var arena := await _enter_den()
	var spot := _den_spot(arena)
	var cho := arena.boss
	cho.feast_started = true
	_hit(cho, cho.data.max_hp * 2.0)
	assert_true(cho.reviving)
	var ok := await _hold_until(func() -> bool: return cho.revived and not game.player.story_lock, 400, spot)
	assert_true(ok, "되살아났다")
	assert_eq(arena.cars_alive(), 3)
	game.player.stats.take_damage(99999.0)
	await wait_physics_frames(4)
	assert_false(arena.fighting, "싸움이 처음으로 돌아갔다")
	assert_true(cho.is_alive())
	assert_false(cho.revived)
	assert_eq(cho.data.max_hp, 250000.0 * EnemyPower.HP_MULT, "다시 250,000 × 2부터")
	assert_near(cho.health_ratio(), 1.0, 0.0001)
	assert_true(cho.revive_armed, "되살아나기도 다시 한다")
	await wait_physics_frames(2)
	assert_eq(arena.cars_alive(), 0, "스포츠카는 사라진다")
	assert_false(GameState.boss_defeated(&"cho_gochujang"))
	await wait_seconds(Game.RESPAWN_DELAY + 0.5)
	assert_true(game.player.alive)


## 둥지에서 쓰러지면 처음으로: 초~고추장은 체력을 다 채우고 둥지 가운데로 돌아가고, 문이 열린다.
func test_dying_in_den_resets_cho() -> void:
	await _start(RegionDB.SIK_DEEP, "Supply_deep_den", ["gochu_ghost_seen"])
	var arena := await _enter_den()
	var cho := arena.boss
	_hit(cho, 5000.0)
	game.player.stats.take_damage(99999.0)
	await wait_physics_frames(4)
	assert_false(arena.fighting, "싸움이 처음으로 돌아갔다")
	assert_true(cho.is_alive())
	assert_true(cho.dormant)
	assert_near(cho.health_ratio(), 1.0, 0.0001, "체력 가득")
	assert_false(arena.is_gate_locked())
	assert_false(GameState.boss_defeated(&"cho_gochujang"))
	await wait_seconds(Game.RESPAWN_DELAY + 0.5)
	assert_true(game.player.alive)


func test_leaving_or_dying_resets_chief() -> void:
	await _start()
	var arena := await _enter()
	var chief := arena.chief
	_hit(chief, 3000.0)
	game.player.stats.take_damage(99999.0)
	await wait_physics_frames(4)
	assert_false(arena.fighting, "싸움이 처음으로 돌아갔다")
	assert_eq(arena.stage, GochujangArena.Stage.CHIEF)
	assert_true(arena.chief.is_alive(), "고~추장이 다시 앉아 있다")
	assert_true(arena.chief.dormant)
	assert_near(arena.chief.health_ratio(), 1.0, 0.0001, "체력 가득")
	assert_false(arena.is_gate_locked())
	assert_null(arena.lure, "무기는 떨어지지 않았다")
	await wait_seconds(Game.RESPAWN_DELAY + 0.5)
	assert_true(game.player.alive)
