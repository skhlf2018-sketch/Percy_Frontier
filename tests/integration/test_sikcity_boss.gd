extends TestCase
## 6지역 식시티의 두 추장(사장님 결정)과 고인돌 제단 싸움터:
## - 부하 보스 「추장추장 고~추장」 Lv 140(진짜 보스 아님, 보스 등급이라 패리가 안 통한다) → 쓰러지면 연출 한 박자 뒤 진짜 보스
##   「고추장고추장 초~고추장」 Lv 150이 같은 싸움터에 나온다. 둘 다 박치기(돌진)를 한다.
## - 필살기(체력 절반쯤에 한 번, 먹는 동안이 빈틈, 큰 한 방으로 건너뛰지 못한다): 고~추장 공격력 +75%·공격속도 +25%·이동속도와
##   박치기 +30%, 초~고추장 +125%·+50%·+50%. 먹은 뒤 얼굴이 빨개지고 버프는 끝까지 간다.
## - 싸움터에 들어서면 문이 통나무 창살로 잠기고, 안의 몬스터는 사라지고, 밖에서 한 공격은 무효다.
## - 처치 기록·보상·칭호·해골 표식은 진짜 보스 기준. 고~추장만 잡고 나가면 다시 고~추장부터.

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


func _start() -> void:
	var doc := preload("res://tests/integration/test_city.gd").doc_with(FIVE, RegionDB.SIKCITY, "Supply_altar_front")
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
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
	assert_lt(chief.max_hp, cho.max_hp, "부하 보스는 그보다 낮다")
	assert_eq(cho.max_hp, 52000.0)
	assert_eq(chief.max_hp, 30000.0)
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
	assert_null(arena.boss, "초~고추장은 아직 없다")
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


# --- 이어짐·보상 ---

func test_chief_falls_then_cho_appears_and_rewards_follow_true_boss() -> void:
	await _start()
	var sk := game.sikcity
	var arena := await _enter()
	var chief := arena.chief
	chief.feast_started = true
	_hit(chief, chief.data.max_hp * 2.0)
	assert_false(chief.is_alive(), "고~추장이 쓰러졌다")
	assert_eq(arena.stage, GochujangArena.Stage.ENTRANCE, "연출 한 박자")
	assert_null(arena.boss, "아직 초~고추장은 없다")
	assert_true(arena.is_gate_locked(), "문은 그대로 잠겨 있다")
	assert_false(GameState.boss_defeated(&"gochu_chief"), "부하 보스는 지역 보스 처치 기록에 남지 않는다")
	assert_false(GameState.boss_defeated(&"cho_gochujang"))
	assert_ne(sk.boss_marker(), Vector2.INF, "해골 표식은 그대로")
	var ok := await _hold_until(func() -> bool: return arena.boss != null, int(GochujangArena.ENTRANCE_DELAY * 60.0) + 30, _spot(arena))
	assert_true(ok, "초~고추장이 나타났다")
	var cho := arena.boss
	assert_eq(cho.data.level, 150)
	assert_false(cho.dormant, "곧바로 싸운다")
	assert_true(arena.contains(cho.global_position, 1.0), "같은 싸움터")
	assert_true(arena.is_gate_locked())
	await _hold(60, _spot(arena))
	assert_eq(String(sk.boss_bar_state().get("name", "")), "고추장고추장 초~고추장")
	# 초~고추장의 필살기 수치
	_hit(cho, cho.data.max_hp * 3.0)
	assert_near(cho.health_ratio(), 0.5, 0.001, "절반에서 멈춘다")
	ok = await _hold_until(func() -> bool: return cho.enraged, 900, _spot(arena))
	assert_true(ok, "초고추장을 들이켰다")
	assert_near(cho.attack_mult(), 2.25, 0.0001, "공격력 +125%")
	assert_near(cho.attack_speed_mult(), 1.5, 0.0001, "공격속도 +50%")
	assert_near(cho.move_mult(), 1.5, 0.0001, "이동속도 +50%")
	assert_near(cho.headbutt_mult(), 1.5, 0.0001, "박치기 +50%")
	# 쓰러뜨리면: 지역 보스 기록·보상·칭호·해골 표식은 진짜 보스 기준
	var silver0 := GameState.wallet.total()
	_hit(cho, cho.data.max_hp * 2.0)
	assert_false(cho.is_alive())
	assert_true(GameState.boss_defeated(&"cho_gochujang"), "처치 기록")
	assert_eq(sk.boss_marker(), Vector2.INF, "해골이 사라진다")
	assert_false(arena.is_gate_locked(), "문이 열린다")
	assert_true(GameState.titles.has(&"chapter6_diploma"), "칭호 「챕터 6 수료증」")
	assert_true(GameState.titles.has(&"cho_emptier"), "칭호 「초고추장을 비운 자」")
	assert_eq(GameState.item_count(&"cho_core"), 1, "초~고추장의 핵")
	assert_ge(GameState.wallet.total() - silver0, GochujangArena.FIRST_KILL_SILVER)
	var stored := 0
	for it in GameState.warehouse:
		if it.custom_name == "초~고추장의 고추 대검":
			stored += 1
			assert_true(it.rarity >= ItemRarity.Tier.LEGENDARY and it.rarity <= ItemRarity.Tier.UNIQUE, "보스 무기는 전설~유니크")
	assert_eq(stored, 1, "공방 창고로 고추 대검")
	assert_true(GameState.boss_loot_pending(&"cho_gochujang"), "그 자리에 산탄총이 떨어졌다")
	var dropped := false
	for n in runner.get_tree().root.find_children("*", "WeaponPickup", true, false):
		if (n as WeaponPickup).boss_loot == &"cho_gochujang":
			dropped = true
	assert_true(dropped, "바닥에 「고추장 항아리 산탄총」")
	# 7지역이 없어 다음 지역 포탈은 없다: 식시티의 포탈은 돌아가는 것 하나뿐.
	var portals := sk.find_children("*", "RegionPortal", true, false)
	assert_eq(portals.size(), 1)


func test_leaving_after_chief_restarts_from_chief() -> void:
	await _start()
	var arena := await _enter()
	var chief := arena.chief
	chief.feast_started = true
	_hit(chief, chief.data.max_hp * 2.0)
	arena.skip_entrance()
	assert_not_null(arena.boss, "초~고추장")
	await _hold(10, _spot(arena))
	# 쓰러지면 처음으로: 초~고추장은 사라지고 고~추장부터 다시
	game.player.stats.take_damage(99999.0)
	await wait_physics_frames(4)
	assert_false(arena.fighting, "싸움이 처음으로 돌아갔다")
	assert_eq(arena.stage, GochujangArena.Stage.CHIEF)
	assert_true(arena.boss == null, "초~고추장은 사라졌다")
	assert_not_null(arena.chief)
	assert_true(arena.chief.is_alive(), "고~추장이 다시 앉아 있다")
	assert_true(arena.chief.dormant)
	assert_near(arena.chief.health_ratio(), 1.0, 0.0001, "체력 가득")
	assert_false(arena.chief.enraged, "빨간 얼굴도 되돌아간다")
	assert_false(arena.is_gate_locked())
	assert_false(GameState.boss_defeated(&"cho_gochujang"))
	await wait_seconds(Game.RESPAWN_DELAY + 0.5)
	assert_true(game.player.alive)
