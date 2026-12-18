extends TestCase
## 8지역 「에#$이21^티*&!」(사장님이 지은 이름): 고장 난 게임처럼 생긴 세상. 몬스터 Lv 185~215, 보스 「오류」(이름 임시, Lv 230).
## 사장님 결정(모든 지역, EnemyPower): 체력 2배(보스도), 몬스터 공격력 2배, 보스 공격력 1.5배 → 보스 체력 1,400,000 · 공격력 600~900. 「교도관 대표」를 쓰러뜨린 캐릭터에게만 세비 정문 앞 광장의 포탈이 열린다.
## 지역 등록·레벨, 포탈 조건, 저장·불러오기, 보스 흐름(문 잠김·방 밖 무효·거짓 체력바·버튼 훔치기·ESC 두 방식·처치 보상),
## 실제 입력 길(총 쏘기·정조준·가방 열기만 막히고 근접·구르기는 된다), 고장 장치(뚫리는 벽·튀는 발판·늦게 그려지는 기둥),
## 몬스터 고장(건너뛰기·복제·렉·늦게 그려짐)을 본다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_bugworld"
const SEVEN: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang",
	&"warden_chief"]
const SIX: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_bugworld.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_bugworld.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(doc := {}) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)


static func doc_with(bosses: Array[StringName], region: StringName, checkpoint: String) -> Dictionary:
	return preload("res://tests/integration/test_city.gd").doc_with(bosses, region, checkpoint)


func _put(p: Node3D, at: Vector2, yaw: float = 0.0) -> void:
	var y := 0.1
	if game and game.bugworld:
		y = game.bugworld.ground_point(at).y + 0.1
	p.global_position = Vector3(at.x, y, at.y)
	if p is Player:
		(p as Player).yaw = yaw
		(p as Player).velocity = Vector3.ZERO
	else:
		p.rotation.y = yaw
	p.reset_physics_interpolation()


## 둘레 몬스터를 치운다(시험이 조용한 곳에서 돌게). 보스는 남긴다.
func _quiet() -> void:
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if is_instance_valid(n) and not (n is ErrorBoss):
			(n as Node).queue_free()
	await wait_frames(2)


# --- 지역 등록·데이터 ---

func test_region_registered_and_numbers() -> void:
	assert_true(RegionDB.has_region(RegionDB.BUG))
	assert_eq(RegionDB.region_number(RegionDB.BUG), 8)
	assert_eq(RegionDB.region_name(RegionDB.BUG), "에#$이21^티*&!", "사장님이 지은 이름(깨진 글자 그대로)")
	assert_eq(RegionDB.unlock_boss(RegionDB.BUG), &"warden_chief", "열쇠는 교도관 대표")
	assert_eq(RegionDB.boss_of(RegionDB.BUG), &"glitch_error")
	assert_false(RegionDB.is_interior(RegionDB.BUG))
	assert_eq(RegionDB.region_of_area(&"error_room"), RegionDB.BUG)
	assert_gt(RegionDB.xp_scale(RegionDB.BUG), RegionDB.xp_scale(RegionDB.PRISON), "경험치 배수가 7지역보다 크다")
	assert_eq(TitleDB.title_name(&"chapter8_diploma"), "챕터 8 수료증")
	assert_eq(TitleDB.title_name(&"bug_catcher"), "버그를 잡은 자")
	assert_true(RegionVillage.has_village(RegionDB.BUG), "지역마다 마을 하나(대장간)")
	assert_false(Forge.weapons_for(RegionDB.BUG).is_empty(), "저장 마을 대장간이 이 지역 무기를 만든다")
	# 몬스터: Lv 185~215, 보스 Lv 230 · 체력 1,400,000 · 공격력 600~900(피해 없는 버튼 훔치기는 뺀다)
	var lo := 999
	var hi := 0
	for id: StringName in BugSpecies.ALL:
		var d := GameDB.enemy(id)
		assert_not_null(d, "%s 데이터" % id)
		assert_eq(MonsterCatalog.SPECIES_REGION.get(id, &""), RegionDB.BUG)
		lo = mini(lo, d.level)
		hi = maxi(hi, d.level)
		assert_true(EnemyBody.has_plan(id), "%s 몸 설계" % id)
		assert_not_null(SpeciesModels.template(d.model_id), "%s 모델" % id)
	assert_eq(lo, 185)
	assert_eq(hi, 215)
	var boss := GameDB.enemy(&"glitch_error")
	assert_eq(boss.level, 230)
	assert_eq(boss.max_hp, 1400000.0, "보스 체력 2배(700,000 → 1,400,000)")
	assert_eq(boss.threat_tier, EnemyData.ThreatTier.BOSS)
	var dmg_lo := INF
	var dmg_hi := 0.0
	for a in boss.attacks:
		assert_eq(a.wall_stun, 0.0, "보스는 벽에 부딪혀 기절하지 않는다")
		if a.damage <= 0.0:
			continue
		dmg_lo = minf(dmg_lo, a.damage)
		dmg_hi = maxf(dmg_hi, a.damage)
	assert_eq(dmg_lo, 600.0, "보스 공격력 1.5배(400 → 600)")
	assert_eq(dmg_hi, 900.0, "보스 공격력 1.5배(600 → 900)")
	# 일반·정예 몬스터는 앞 챕터 곡선 값의 체력 2배·공격력 2배(예: 회색 늑#대 3,000 → 6,000, 물기 54 → 108)
	var wolf := GameDB.enemy(&"grey_wolf")
	assert_eq(wolf.max_hp, 6000.0)
	assert_eq(wolf.attacks[0].damage, 108.0)
	assert_eq(GameDB.enemy(&"lod_mammoth").max_hp, 25000.0, "정예 12,500 → 25,000")
	assert_eq(GameDB.enemy(&"warden_chief").max_hp, 1000000.0, "모든 지역 같은 배율(교도관 대표 500,000 → 1,000,000)")
	assert_not_null(SpeciesModels.template(boss.model_id))
	# 희귀는 밤에만
	var night_only := false
	for spec: Array in BugLayout.ENCOUNTERS:
		for m: Array in spec[2]:
			if m[0] == &"wire_ghost":
				night_only = String((spec[3] as Dictionary).get("cond", "")) == "night"
	assert_true(night_only, "와이어프레임은 밤에만")
	assert_eq(GameDB.enemy(&"wire_ghost").threat_tier, EnemyData.ThreatTier.RARE)
	assert_eq(GameDB.enemy(&"lod_mammoth").threat_tier, EnemyData.ThreatTier.ELITE)
	# 보스 보상 무기는 전설~유니크(사장님 결정)
	for id: StringName in [&"error_scope_rifle", &"null_pointer_dagger"]:
		assert_true(WeaponDrops.BOSS_REWARDS.has(id))
		var it := WeaponDrops.named_item(id)
		assert_not_null(it)
		assert_true(it.rarity >= ItemRarity.Tier.LEGENDARY and it.rarity <= ItemRarity.Tier.UNIQUE)
	# 실제 게임·상표 이름을 쓰지 않는다(깨진 글자 안에도)
	for g: Array in BugLayout.GLYPH_SIGNS:
		for bad: String in preload("res://tests/integration/test_parego.gd").brand_words():
			assert_false(String(g[1]).contains(bad))


## 「교도관 대표」를 깬 캐릭터에게만 세비 광장의 포탈이 보이고, 타면 저장 마을 앞에 선다. 거기서 저장·불러오기.
func test_portal_only_after_warden_and_save_load() -> void:
	await _start(doc_with(SIX, RegionDB.PRISON, "Supply_prison_drain"))
	var portal: RegionPortal = game.prison.bug_portal
	assert_not_null(portal)
	assert_eq(portal.destination, RegionDB.BUG)
	await wait_frames(3)
	assert_false(portal.is_open_for(game.player), "교도관 대표를 깨지 않았으면 안 보인다")
	assert_false(game.use_portal(game.player, portal))
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc_with(SEVEN, RegionDB.PRISON, "Supply_prison_drain"))
	portal = game.prison.bug_portal
	await wait_frames(3)
	assert_true(portal.is_open_for(game.player), "교도관 대표를 깬 캐릭터에게는 보인다")
	assert_true(game.use_portal(game.player, portal))
	await wait_physics_frames(10)
	var bw := game.bugworld
	assert_not_null(bw, "「에#$이21^티*&!」으로 옮겼다")
	assert_eq(GameState.current_region, RegionDB.BUG)
	var at := Vector2(game.player.global_position.x, game.player.global_position.z)
	assert_lt(at.distance_to(BugLayout.VILLAGE), 40.0, "저장 마을 앞에 선다")
	assert_eq(game.checkpoint_point, bw.gate_supply, "저장 마을 거점이 부활 지점")
	assert_true(GameState.regions_visited.has(RegionDB.BUG))
	assert_ne(bw.boss_marker(), Vector2.INF, "나침반 해골이 오류의 방을 가리킨다")
	assert_not_null(bw.village, "대장간·금전점")
	assert_not_null(bw.village.npc_for(&"forge"))
	assert_not_null(bw.village.npc_for(&"changer"))
	assert_true(bw.return_portal.is_open_for(game.player), "세비로 돌아가는 포탈")
	await _quiet()
	await wait_seconds(Player.COMBAT_LINGER + 0.5)
	_put(game.player, BugLayout.BEACONS[&"broken_plain"] + Vector2(3, 3))
	await wait_physics_frames(4)
	assert_true(game.save_to("1"), "「에#$이21^티*&!」에서 저장 (%s)" % game.save_block_reason())
	var doc := SaveSystem.read("1")
	assert_eq(String(doc.game.region), String(RegionDB.BUG))
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc)
	assert_not_null(game.bugworld, "불러오면 「에#$이21^티*&!」에서 이어서 시작")
	var p2 := Vector2(game.player.global_position.x, game.player.global_position.z)
	assert_lt(p2.distance_to(BugLayout.BEACONS[&"broken_plain"]), 12.0, "저장한 자리 둘레에서")
	# 돌아가는 포탈: 세비 광장의 「에#$이21^티*&!」 포탈 앞에 선다
	assert_true(game.use_portal(game.player, game.bugworld.return_portal))
	await wait_physics_frames(10)
	assert_not_null(game.prison, "세비로 돌아왔다")
	var back := Vector2(game.player.global_position.x, game.player.global_position.z)
	var bp := game.prison.bug_portal.global_position
	assert_lt(back.distance_to(Vector2(bp.x, bp.z)), 6.0, "광장의 「에#$이21^티*&!」 포탈 앞(감방이 아니다)")


# --- 보스 흐름 ---

func _enter_arena(ar: ErrorArena) -> void:
	_put(game.player, Vector2(ar.center.x, ar.center.z) + Vector2(0, 12), PI)
	var t := 0.0
	while not ar.fighting and t < 3.0:
		await wait_physics_frames(6)
		t += 0.1


func test_error_fight_flow_lying_bar_and_rewards() -> void:
	await _start(doc_with(SEVEN, RegionDB.BUG, "Supply_error_front"))
	var bw := game.bugworld
	await _quiet()
	var ar := bw.arena
	var boss := ar.active_boss()
	assert_not_null(boss, "오류가 방에서 기다린다")
	assert_true(boss.dormant)
	assert_true(ar.boss_bar_state().is_empty(), "싸우기 전에는 체력바가 없다")
	await _enter_arena(ar)
	assert_true(ar.fighting, "방에 들어서면 싸움이 시작된다")
	assert_true(ar.is_gate_locked(), "남쪽 문이 철창으로 잠긴다")
	# 방 밖에서 한 공격은 무효
	var info := DamageInfo.create(1000.0, DamageInfo.Kind.GUN, game.player)
	var inside_at := game.player.global_position
	_put(game.player, BugLayout.ARENA_FRONT + Vector2(0, 6))
	await wait_physics_frames(2)
	assert_true(boss.attack_from_outside(info), "방 밖에서 한 공격은 무효")
	_put(game.player, Vector2(inside_at.x, inside_at.z), PI)
	await wait_physics_frames(2)
	assert_false(boss.attack_from_outside(info))
	# 거짓 체력바: 실제 체력은 정직하게 깎이고, 보이는 값은 거짓말 구간에서 틀린다
	boss._apply_damage(boss.data.max_hp * 0.3, null, Hurtbox.Zone.NORMAL)
	assert_near(boss.health_ratio(), 0.7, 0.001, "실제 체력은 정직하게 깎인다")
	boss.fight_time = LyingBar.TRUTH_TIME + 1.0
	var st := ar.boss_bar_state()
	assert_true(bool(st.lying), "거짓말하는 중")
	assert_near(float(st.true_ratio), 0.7, 0.001)
	assert_ne(snappedf(float(st.ratio), 0.01), 0.7, "보이는 값은 틀린다")
	assert_ne(String(st.name), boss.data.display_name, "거짓말하는 동안 이름이 깨진다")
	assert_true(String(st.hint).contains("조각"), "단서: 몸 둘레 조각을 세라")
	boss.fight_time = LyingBar.PERIOD + 0.3
	await wait_physics_frames(1)
	st = ar.boss_bar_state()
	assert_false(bool(st.lying), "정직한 순간")
	assert_near(float(st.ratio), boss.health_ratio(), 0.002, "정직한 순간에는 진짜")
	assert_eq(String(st.name), boss.data.display_name)
	assert_true(String(st.hint).contains("정직"))
	assert_eq(boss.shards_shown(), LyingBar.shards_left(boss.health_ratio()), "몸 둘레 조각 = 진짜 체력")
	# 단계 문턱은 진짜 체력으로(50%)
	assert_false(boss.enraged)
	boss._apply_damage(boss.data.max_hp * 0.25, null, Hurtbox.Zone.NORMAL)
	assert_true(boss.enraged, "진짜 체력 절반 아래에서 단계가 바뀐다")
	assert_eq(int(ar.boss_bar_state().phase), 2)
	# 버튼 훔치기: 구르는 중이면 피하고, 아니면 덜 중요한 버튼 하나를 훔친다
	var p := game.player
	var b := boss.try_steal(p, StolenButtons.SHOOT)
	assert_eq(b, StolenButtons.SHOOT)
	assert_true(p.stolen_buttons.is_blocked(StolenButtons.SHOOT))
	assert_near(p.stolen_buttons.time_left(StolenButtons.SHOOT), ErrorBoss.STEAL_SECONDS_ENRAGED, 0.1, "단계 2는 더 오래 훔친다")
	assert_eq(boss.try_steal(p, &"dodge"), &"", "구르기는 못 훔친다")
	assert_eq(boss.try_steal(p, &"move"), &"", "움직이기는 못 훔친다")
	assert_true(String(ar.boss_bar_state().hint).contains("총 쏘기"), "도둑맞은 버튼이 안내 줄에 보인다")
	# 쓰러뜨리면 버튼을 돌려주고 보상
	boss._apply_damage(boss.hp + 10.0, null, Hurtbox.Zone.NORMAL)
	await wait_physics_frames(6)
	assert_true(p.stolen_buttons.stolen().is_empty(), "쓰러뜨리면 훔친 버튼을 모두 돌려준다")
	assert_true(GameState.boss_defeated(&"glitch_error"), "처치 기록")
	assert_false(ar.is_gate_locked(), "쓰러지면 철창이 열린다")
	assert_true(GameState.titles.has(&"chapter8_diploma"))
	assert_true(GameState.titles.has(&"bug_catcher"))
	assert_eq(GameState.item_count(&"error_core"), 1, "보스 핵")
	assert_eq(GameState.item_count(&"stolen_button"), 1)
	assert_eq(GameState.warehouse.size(), 1, "두 번째 무기는 무기 공방 창고로")
	var drops := 0
	for n in tree().root.find_children("*", "WeaponPickup", true, false):
		if (n as WeaponPickup).boss_loot == &"glitch_error":
			drops += 1
	assert_eq(drops, 1, "그 자리에 무기 하나")
	assert_eq(bw.boss_marker(), Vector2.INF, "쓰러뜨리면 해골 표식이 사라진다")
	assert_true(ar.boss_bar_state().is_empty())


## 플레이어가 쓰러지거나 방을 떠나면 싸움이 처음으로 돌아가고, 훔친 버튼은 돌려준다.
func test_reset_returns_buttons_and_restores_boss() -> void:
	await _start(doc_with(SEVEN, RegionDB.BUG, "Supply_error_front"))
	var ar := game.bugworld.arena
	await _quiet()
	await _enter_arena(ar)
	var boss := ar.active_boss()
	assert_true(ar.fighting)
	boss._apply_damage(boss.data.max_hp * 0.2, null, Hurtbox.Zone.NORMAL)
	boss.try_steal(game.player, StolenButtons.BAG)
	assert_true(game.player.stolen_buttons.is_blocked(StolenButtons.BAG))
	# 방을 떠난 채로(LEAVE_TIME이 지나 — 여기서는 바로) 처음으로 돌아간다.
	_put(game.player, BugLayout.ARENA_FRONT + Vector2(0, 10))
	await wait_physics_frames(2)
	ar.reset_fight()
	await wait_physics_frames(2)
	assert_false(ar.fighting)
	assert_true(boss.dormant)
	assert_near(boss.health_ratio(), 1.0, 0.0001, "체력이 처음으로")
	assert_eq(boss.fight_time, 0.0, "거짓 체력바 시계도 처음으로")
	assert_true(game.player.stolen_buttons.stolen().is_empty(), "처음으로 돌아가면 버튼을 돌려준다")
	assert_false(ar.is_gate_locked())


## 실제 입력 길: 총 쏘기를 뺏기면 총은 안 나가지만 빠른 근접은 된다. 정조준을 뺏기면 겨누지 못한다. 가방을 뺏기면 창이 안 열린다.
## ESC 방식 1(기본): 메뉴가 열린 동안 되고, 돌아가면 남은 시간만큼 다시 막힌다(메뉴 동안 시간이 줄지 않는다).
func test_stolen_buttons_block_real_inputs_and_esc_keeps() -> void:
	await _start(doc_with(SEVEN, RegionDB.BUG, "Supply_broken_plain"))
	await _quiet()
	var p := game.player
	p.weapons.select_slot(WeaponManager.Slot.PRIMARY)
	await wait_seconds(0.8)
	var gun := p.weapons.current_gun()
	assert_not_null(gun)
	p.stolen_buttons.resume_keeps = true
	p.stolen_buttons.steal(StolenButtons.SHOOT, 6.0)
	p.stolen_buttons.steal(StolenButtons.AIM, 6.0)
	p.stolen_buttons.steal(StolenButtons.BAG, 6.0)
	var mag := gun.mag
	p.weapons.simulate_hold(true)
	await wait_physics_frames(20)
	p.weapons.simulate_hold(false)
	assert_eq(gun.mag, mag, "총 쏘기를 뺏기면 총알이 나가지 않는다")
	p.weapons.simulate_aim(true)
	await wait_physics_frames(20)
	assert_lt(p.weapons.ads_blend, 0.01, "정조준을 뺏기면 겨누지 못한다")
	p.weapons.simulate_aim(false)
	p.weapons.try_quick_melee()
	await wait_physics_frames(2)
	assert_true(p.weapons.is_quick_meleeing(), "빠른 근접은 그대로 된다")
	await wait_seconds(0.8)
	var ev := InputEventAction.new()
	ev.action = &"status_window"
	ev.pressed = true
	game._unhandled_input(ev)
	await wait_frames(1)
	assert_false(game.menus.is_open(), "가방(공명 장치 창)이 열리지 않는다")
	# ESC: 메뉴가 열린 동안은 전부 되고, 그동안 시간은 줄지 않는다
	var left := p.stolen_buttons.time_left(StolenButtons.SHOOT)
	game.open_pause()
	assert_true(tree().paused)
	assert_false(p.stolen_buttons.is_blocked(StolenButtons.SHOOT), "ESC를 누르면 다시 된다")
	assert_false(p.stolen_buttons.is_action_blocked(&"status_window"))
	await wait_frames(20)
	assert_near(p.stolen_buttons.time_left(StolenButtons.SHOOT), left, 0.001, "메뉴가 열린 동안 시간이 줄지 않는다")
	game.menus.close_all()
	await wait_physics_frames(3)
	assert_true(p.stolen_buttons.is_blocked(StolenButtons.SHOOT), "돌아가면 남은 시간만큼 다시 막힌다")
	assert_true(p.stolen_buttons.is_blocked(StolenButtons.BAG))
	mag = gun.mag
	p.weapons.simulate_hold(true)
	await wait_physics_frames(10)
	p.weapons.simulate_hold(false)
	assert_eq(gun.mag, mag, "돌아간 뒤에도 총은 막혀 있다")
	# 시간이 다 되면 돌아온다
	p.stolen_buttons.tick(10.0)
	await wait_physics_frames(2)
	game._unhandled_input(ev)
	await wait_frames(1)
	assert_true(game.menus.is_open(), "가방이 돌아오면 창이 열린다")
	game.menus.close_all()
	await wait_physics_frames(2)


## ESC 방식 2(RESUME_KEEPS_STEAL = false로 바꾸면): ESC를 누르면 풀린 채로 계속, 보스가 다음에 훔칠 때 다시 막힌다.
func test_esc_mode_clear_keeps_buttons_free_until_next_steal() -> void:
	await _start(doc_with(SEVEN, RegionDB.BUG, "Supply_error_front"))
	await _quiet()
	var p := game.player
	p.stolen_buttons.resume_keeps = false
	p.stolen_buttons.steal(StolenButtons.SHOOT, 6.0)
	game.open_pause()
	assert_false(p.stolen_buttons.is_blocked(StolenButtons.SHOOT))
	game.menus.close_all()
	await wait_physics_frames(3)
	assert_false(p.stolen_buttons.is_blocked(StolenButtons.SHOOT), "돌아가도 풀린 채로")
	var ar := game.bugworld.arena
	await _enter_arena(ar)
	var boss := ar.active_boss()
	assert_eq(boss.try_steal(p, StolenButtons.SHOOT), StolenButtons.SHOOT, "보스가 다음에 훔치면")
	assert_true(p.stolen_buttons.is_blocked(StolenButtons.SHOOT), "그때부터 다시 막힌다")


## 보스의 버튼 훔치기 공격: 전조 동안 구르면(무적) 지킨다. 다 훔쳤으면 더 훔치려 하지 않는다.
func test_steal_attack_dodged_by_roll() -> void:
	await _start(doc_with(SEVEN, RegionDB.BUG, "Supply_error_front"))
	await _quiet()
	var ar := game.bugworld.arena
	await _enter_arena(ar)
	var boss := ar.active_boss()
	var p := game.player
	p._iframes = 1.0
	assert_true(p.is_invulnerable())
	assert_eq(boss.try_steal(p), &"", "구르는 중이면 못 훔친다")
	assert_eq(boss.steal_dodged, 1)
	p._iframes = 0.0
	for i in 3:
		assert_ne(boss.try_steal(p), &"", "아직 안 훔친 버튼을 훔친다")
	assert_eq(p.stolen_buttons.stolen().size(), 3)
	var steal_attack: EnemyAttackData = null
	for a in boss.data.attacks:
		if a.id == ErrorBoss.STEAL_ID:
			steal_attack = a
	boss.target = p
	assert_false(boss._attack_allowed(steal_attack), "다 훔쳤으면 버튼 훔치기를 쓰지 않는다")
	# 좌표 오류: 회색 네모 안이면 맞고, 밖이면 안 맞는다
	var warp: EnemyAttackData = null
	for a in boss.data.attacks:
		if a.id == ErrorBoss.WARP_ID:
			warp = a
	boss.warp_at = Vector3(p.global_position.x + ErrorBoss.WARP_RADIUS + 2.0, boss.global_position.y, p.global_position.z)
	assert_false(boss.warp_slam(warp), "네모 밖이면 안 맞는다")
	boss.warp_at = Vector3(p.global_position.x + 1.0, boss.global_position.y, p.global_position.z)
	var hp := p.stats.hp
	assert_true(boss.warp_slam(warp), "네모 안이면 맞는다")
	assert_lt(p.stats.hp, hp)


# --- 고장 장치 ---

func test_glitch_devices_are_fair() -> void:
	await _start(doc_with(SEVEN, RegionDB.BUG, "Supply_clip_maze"))
	var bw := game.bugworld
	var d := bw.decor
	assert_gt(d.pass_walls.size(), 0, "뚫리는 벽이 있다")
	assert_gt(d.solid_walls.size(), 0)
	for w in d.pass_walls:
		assert_eq(w.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "단서: 뚫리는 벽은 그림자가 없다")
	await wait_physics_frames(3)
	# 뚫리는 벽(4번: x -200..-160, z -200)은 몸이 없어 지나가고, 뚫리지 않는 벽(6번)은 막는다
	assert_false(d.path_blocked(Vector3(-174, 1.5, -195), Vector3(-174, 1.5, -205)), "뚫리는 벽은 지나간다")
	assert_true(d.path_blocked(Vector3(-196, 1.5, -173), Vector3(-196, 1.5, -183)), "뚫리지 않는 벽은 막는다")
	# 뚫리는 벽을 모두 막힌 것으로 쳐도 나갈 길이 있다(남쪽 입구 → 북쪽 출구, 손으로 정한 길)
	var path: Array[Vector3] = [Vector3(-180, 1.5, -150), Vector3(-180, 1.5, -158), Vector3(-174, 1.5, -158), Vector3(-174, 1.5, -186),
		Vector3(-155, 1.5, -186), Vector3(-155, 1.5, -215), Vector3(-176, 1.5, -215), Vector3(-176, 1.5, -240),
		Vector3(-225, 1.5, -240), Vector3(-225, 1.5, -254)]
	for i in path.size() - 1:
		assert_false(d.path_blocked(path[i], path[i + 1]), "안전한 길 %d 구간" % i)
	var walls_only := path.duplicate()
	for i in walls_only.size() - 1:
		var a: Vector3 = walls_only[i]
		var b: Vector3 = walls_only[i + 1]
		for w: Array in BugLayout.MAZE_WALLS:
			if not bool(w[3]):
				continue
			assert_false(_segment_hits_wall(Vector2(a.x, a.z), Vector2(b.x, b.z), w), "안전한 길은 뚫리는 벽을 지나지 않는다")
	# 미로 출구 보상(한 번만)
	_put(game.player, BugWorld.MAZE_EXIT)
	await wait_physics_frames(2)
	assert_eq(bw.check_device_rewards(game.player), 1)
	assert_eq(bw.check_device_rewards(game.player), 0, "한 번만")
	assert_eq(GameState.item_count(&"broken_glyph"), 3)
	# 좌표가 튀는 발판: 같은 박자로 A ↔ B, 튀기 전에 다음 자리 윤곽이 보인다
	var pad := d.hop_pads[0]
	d.update_hops(0.1)
	assert_false(pad.at_b)
	assert_false(pad.preview_shown(), "튀기 한참 전에는 윤곽이 없다")
	d.update_hops(BugLayout.HOP_PERIOD - BugLayout.HOP_PREVIEW * 0.5)
	assert_true(pad.preview_shown(), "튀기 전에 다음 자리 윤곽이 보인다")
	d.update_hops(BugLayout.HOP_PERIOD + 0.05)
	assert_true(pad.at_b, "좌표가 튄다")
	for other in d.hop_pads:
		assert_true(other.at_b, "모든 발판이 같은 박자")
	# 한 칸 오르는 높이는 점프·매달려 오르기로 오를 수 있다
	assert_le(BugLayout.HOP_STEP.y, Player.MANTLE_MAX_HEIGHT)
	# 발판 꼭대기 보상
	var top := BugLayout.hop_top() + Vector3.UP * bw.ground_point(Vector2(BugLayout.hop_top().x, BugLayout.hop_top().z)).y
	game.player.global_position = top + Vector3.UP * 0.2
	game.player.reset_physics_interpolation()
	await wait_physics_frames(2)
	assert_eq(bw.check_device_rewards(game.player), 1, "꼭대기 보상")
	assert_eq(GameState.item_count(&"frame_shard"), 2)
	# 늦게 그려지는 기둥: 보이는 거리 한도가 있고(가까이 와야 그려진다), 충돌체는 늘 있다
	assert_gt(d.late_pillars.size(), 0)
	for m in d.late_pillars:
		assert_near(m.visibility_range_end, BugDecor.LATE_DRAW, 0.01)
	assert_gt(d.signs.size(), BugLayout.GLYPH_SIGNS.size() - 1, "깨진 글자판")


static func _segment_hits_wall(a: Vector2, b: Vector2, w: Array) -> bool:
	var c: Vector2 = w[0]
	var half := float(w[1]) * 0.5
	var horizontal: bool = w[2]
	var p0 := c - (Vector2(half, 0) if horizontal else Vector2(0, half))
	var p1 := c + (Vector2(half, 0) if horizontal else Vector2(0, half))
	return Geometry2D.segment_intersects_segment(a, b, p0, p1) != null


# --- 몬스터 고장 ---

func _spawn(id: StringName, at: Vector2) -> BugMonster:
	var e := EnemyBody.create(id) as BugMonster
	game.bugworld.add_child(e)
	e.global_position = game.bugworld.ground_point(at) + Vector3.UP * 0.2
	e.home_position = e.global_position
	e.reset_physics_interpolation()
	return e


func test_monster_glitches() -> void:
	await _start(doc_with(SEVEN, RegionDB.BUG, "Supply_broken_plain"))
	await _quiet()
	var p := game.player
	var base := BugLayout.BEACONS[&"broken_plain"]
	_put(p, base)
	# 회색 늑대: 앞으로 건너뛰고 잔상을 남긴다
	var wolf := _spawn(&"grey_wolf", base + Vector2(0, -14))
	await wait_physics_frames(3)
	wolf.target = p
	var before := wolf.global_position
	var step := wolf.skip_forward()
	assert_gt(step, 1.0, "건너뛴다")
	assert_lt(wolf.global_position.distance_to(p.global_position), before.distance_to(p.global_position), "상대 쪽으로")
	assert_eq(wolf.skips, 1)
	# 복제된 고블린: 절반 아래에서 한 번 갈라진다(복제본은 전리품 없음, 다시 안 갈라진다)
	var gob := _spawn(&"clone_goblin", base + Vector2(6, -6))
	await wait_physics_frames(3)
	gob._spawn_grace = 0.0
	gob._apply_damage(gob.data.max_hp * 0.6, null, Hurtbox.Zone.NORMAL)
	await wait_physics_frames(2)
	assert_true(gob.split_done)
	var copies := 0
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if n is BugMonster and (n as BugMonster).is_copy:
			copies += 1
			assert_true((n as BugMonster).summoned, "복제본은 전리품이 없다")
			assert_true((n as BugMonster).display_label().contains("(3)"))
	assert_eq(copies, 1, "복제본 하나")
	gob._apply_damage(gob.data.max_hp * 0.2, null, Hurtbox.Zone.NORMAL)
	await wait_physics_frames(2)
	copies = 0
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if n is BugMonster and (n as BugMonster).is_copy:
			copies += 1
	assert_eq(copies, 1, "한 번만 갈라진다")
	# 와이어프레임: 멀면 그려지지 않고, 가까이 오면 그려진다(가장 먼 공격 사거리보다 넓게)
	var ghost := _spawn(&"wire_ghost", base + Vector2(-40, 0))
	await wait_physics_frames(3)
	assert_false(ghost.is_drawn(), "멀면 안 보인다")
	var reach := 0.0
	for a in ghost.data.attacks:
		reach = maxf(reach, a.max_range)
	assert_gt(BugMonster.REVEAL_RANGE, reach, "안 보이는 채로 맞는 일은 없다")
	ghost.global_position = p.global_position + Vector3(8, 0, 0)
	ghost.reset_physics_interpolation()
	await wait_physics_frames(2)
	assert_true(ghost.is_drawn(), "가까이 오면 그려진다")
	# 렉 걸린 거미: 멈췄다 움직였다 한다
	var spider := _spawn(&"lag_spider", base + Vector2(-8, 8))
	await wait_physics_frames(3)
	spider.alert(p)
	var frozen_seen := false
	var moving_seen := false
	for i in 90:
		await wait_physics_frames(1)
		if spider.state == Enemy.State.CHASE:
			if spider.lag_frozen:
				frozen_seen = true
			else:
				moving_seen = true
	assert_true(frozen_seen and moving_seen, "걸음이 끊긴다(멈춤 %s, 움직임 %s)" % [frozen_seen, moving_seen])
	# T자 사람은 늘 두 팔을 옆으로 편다
	var dummy := _spawn(&"tpose_dummy", base + Vector2(-12, -4))
	await wait_physics_frames(6)
	var rig := dummy.rig()
	var arm := rig.bone_idx(&"arm_upper_l")
	assert_ge(arm, 0)
	assert_gt(rig.skeleton.get_bone_pose_rotation(arm).get_angle(), 1.2, "T자 자세(팔을 옆으로 편다)")
	# 모든 종이 앞 지역 모델과 다른 모양이고, 체크무늬 상자는 상자 모양이다
	var cube := _spawn(&"missing_cube", base + Vector2(10, 10))
	await wait_physics_frames(3)
	assert_not_null(cube.rig())
	assert_ne(GameDB.enemy(&"grey_wolf").model_id, GameDB.enemy(&"ash_wolf").model_id)


## 실전: 오류가 깨어나 20초 동안 실제로 싸운다(플레이어는 버티게 체력을 채운다). 여러 공격이 오류 없이 돌고,
## 버튼을 훔치면 덜 중요한 것만 막히며, 움직이기·구르기는 늘 된다.
func test_error_boss_live_attacks_run() -> void:
	await _start(doc_with(SEVEN, RegionDB.BUG, "Supply_error_front"))
	await _quiet()
	var ar := game.bugworld.arena
	await _enter_arena(ar)
	var boss := ar.active_boss()
	assert_true(ar.fighting)
	var p := game.player
	# 처음 캐릭터는 한 방에 쓰러지므로 버티게 한다(쓰러지면 싸움이 처음으로 돌아간다).
	p.stats.max_hp = 1000000.0
	p.stats.hp = p.stats.max_hp
	var seen := {}
	var t := 0.0
	while t < 20.0:
		await wait_physics_frames(6)
		t += 0.1
		p.stats.max_hp = 1000000.0
		p.stats.hp = p.stats.max_hp
		if boss._attack:
			seen[boss._attack.id] = true
		# 늘 방 안에, 보스에게서 조금 떨어져 선다(좌표 오류·상자 던지기도 나오게)
		if not ar.player_inside(p):
			_put(p, Vector2(ar.center.x, ar.center.z) + Vector2(0, 10), PI)
		for b in p.stolen_buttons.stolen():
			assert_true(StolenButtons.can_steal(b), "훔친 것은 덜 중요한 버튼뿐")
	print("    오류가 쓴 공격: %s, 훔친 횟수 %d, 좌표 오류 명중 %d" % [seen.keys(), boss.steals, boss.warp_hits])
	assert_ge(seen.size(), 3, "여러 공격을 썼다: %s" % [seen.keys()])
	assert_true(boss.is_alive(), "오류는 살아 있다")
	assert_true(ar.fighting, "싸움이 이어진다(쓰러진 적 %s, 자리 %s, 방 안 %s)" % [not p.alive, p.global_position,
		ar.player_inside(p)])
