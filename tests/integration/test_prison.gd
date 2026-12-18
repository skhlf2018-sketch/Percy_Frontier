extends TestCase
## 7지역 「세비」(사장님이 지은 이름, 감옥): 감방에서 눈을 뜨고 탈옥한다. 교도관은 전부 Lv 145~180, 보스 「교도관 대표」를 이겨야 나간다.
## 손전등 시야(불빛 안/밖, 밝은 곳, 숨을 곳), 경보(울림·풀림·지원 상한·마지막 달리기), 포탈(초~고추장을 깬 캐릭터만),
## 저장·불러오기, 보스 흐름(문 잠김·처치·보상·정문·탈출 포탈), 간수장 지름길을 본다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_prison"
const SIX: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang"]
const FIVE: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_prison.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_prison.cfg"))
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
	p.global_position = Vector3(at.x, 0.1, at.y)
	if p is Player:
		(p as Player).yaw = yaw
		(p as Player).velocity = Vector3.ZERO
	else:
		p.rotation.y = yaw
	p.reset_physics_interpolation()


## 감옥 안의 교도관을 모두 치운다(시험이 조용한 곳에서 돌게).
func _quiet() -> void:
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if is_instance_valid(n) and n is PrisonGuard:
			(n as Node).queue_free()
	await wait_frames(2)


# --- 지역 등록·설계 ---

func test_region_registered() -> void:
	assert_true(RegionDB.has_region(RegionDB.PRISON))
	assert_eq(RegionDB.region_number(RegionDB.PRISON), 7)
	assert_eq(RegionDB.region_name(RegionDB.PRISON), "세비", "사장님이 지은 이름")
	assert_eq(RegionDB.unlock_boss(RegionDB.PRISON), &"cho_gochujang", "열쇠는 초~고추장")
	assert_eq(RegionDB.boss_of(RegionDB.PRISON), &"warden_chief")
	assert_false(RegionDB.is_interior(RegionDB.PRISON))
	assert_eq(RegionDB.region_of_area(&"hideout"), RegionDB.PRISON)
	assert_gt(RegionDB.xp_scale(RegionDB.PRISON), RegionDB.xp_scale(RegionDB.SIKCITY), "경험치 배수가 6지역보다 크다")
	assert_eq(TitleDB.title_name(&"chapter7_diploma"), "챕터 7 수료증")


func test_layout_routes() -> void:
	var all := PrisonLayout.reachable_from(PrisonLayout.START)
	assert_true(all.has(PrisonLayout.GATE), "감방에서 정문 앞 광장까지 걸어서 닿는다")
	assert_true(all.has(PrisonLayout.HIDEOUT), "은신처에 닿는다")
	var no_vent := PrisonLayout.reachable_from(PrisonLayout.START, "VK")
	assert_true(no_vent.has(PrisonLayout.GATE), "큰길(식당)로도 간다")
	assert_false(no_vent.has(PrisonLayout.HIDEOUT), "은신처는 환기구(또는 지름길 철문)로만 간다")
	var no_mess := PrisonLayout.reachable_from(PrisonLayout.START, "MK")
	assert_true(no_mess.has(PrisonLayout.GATE), "돌아가는 길(환기구 → 작업장)로도 간다 — 길이 하나가 아니다")
	assert_eq(PrisonLayout.kind_at(PrisonLayout.START), "S")
	assert_eq(PrisonLayout.hide_kind_at(PrisonLayout.cell_center(Vector2i(9, 17))), 1, "환기구는 늘 숨는 곳")
	assert_eq(PrisonLayout.hide_kind_at(PrisonLayout.locker_rect(0).get_center()), 1, "사물함 안")
	assert_eq(PrisonLayout.hide_kind_at(PrisonLayout.cell_center(Vector2i(3, 18))), 1, "빈 감방 안은 늘 안전하다(교도관이 못 들어온다)")
	assert_true(PrisonLayout.guard_keep_out(PrisonLayout.cell_center(PrisonLayout.START)), "깨어난 감방도 교도관이 못 들어온다")
	# 사장님 말 "보스방까지 일자로 쭉달리는 구간": 마당 가운데에서 광장 철문까지 곧은 길
	var straight := 0
	for r in range(PrisonLayout.ROAD_MOUTH.y, PrisonLayout.GATE.y, -1):
		assert_true(PrisonLayout.is_road(Vector2i(PrisonLayout.GATE.x, r)), "곧은 길 칸 (%d, %d)" % [PrisonLayout.GATE.x, r])
		straight += 1
	assert_ge(float(straight) * PrisonLayout.CELL, 50.0, "곧은 길은 50m 넘게 쭉 뻗는다")
	# 사장님 말 "맵좀 넓혀": 처음 90×132m의 약 2배 넓이
	var ext := PrisonLayout.half_extent() * 2.0
	assert_gt(ext.x * ext.y, 90.0 * 132.0 * 1.9, "넓이 약 2배 (%.0f×%.0fm)" % [ext.x, ext.y])
	assert_eq(PrisonLayout.hide_kind_at(PrisonLayout.cell_center(Vector2i(3, 14))), 0, "식당 한가운데는 숨을 곳이 아니다")
	assert_true(PrisonLayout.in_lit_room(PrisonLayout.cell_center(Vector2i(3, 14))), "식당은 밝다")
	assert_lt(PrisonLayout.VENT_H, 1.75, "환기구는 교도관 키보다 낮다")
	assert_gt(PrisonLayout.VENT_H, Player.CROUCH_HEIGHT, "웅크리면 들어간다")


## 사장님 결정: 교도관은 전부 Lv 145~180, 보스는 교도관 대표(체력 500,000, 공격력 350~500).
func test_levels_and_boss_numbers() -> void:
	var lo := 999
	var hi := 0
	for id in PrisonSpecies.ALL:
		var d := GameDB.enemy(id)
		assert_not_null(d, String(id))
		assert_true(d.level >= 145 and d.level <= 180, "%s Lv %d" % [id, d.level])
		lo = mini(lo, d.level)
		hi = maxi(hi, d.level)
		assert_eq(MonsterCatalog.SPECIES_REGION.get(id, &""), RegionDB.PRISON)
		assert_true(EnemyBody.has_plan(id))
	assert_eq(lo, 145)
	assert_eq(hi, 180)
	assert_ge(PrisonSpecies.ALL.size(), 5, "교도관 5종 이상")
	var boss := GameDB.enemy(&"warden_chief")
	assert_eq(boss.threat_tier, EnemyData.ThreatTier.BOSS)
	assert_eq(int(boss.max_hp), int(500000 * EnemyPower.HP_MULT), "사장님 결정: 체력 500,000 × 체력 2배")
	assert_eq(boss.level, 190)
	var dmg: Array[float] = []
	for a in boss.attacks:
		if a.damage > 0.0:
			dmg.append(a.damage)
	assert_eq(dmg.min(), 350.0 * EnemyPower.BOSS_DAMAGE_MULT, "약한 공격 350 × 1.5")
	assert_eq(dmg.max(), 500.0 * EnemyPower.BOSS_DAMAGE_MULT, "센 공격 500 × 1.5")


# --- 손전등 시야(화면 없이) ---

func test_flashlight_sight_rules() -> void:
	var eye := Vector3(0, 1.6, 0)
	var fwd := Vector3(0, 0, -1)
	var ahead := Vector3(0, 1.2, -10)
	var beside := Vector3(6, 1.2, -6)
	var behind := Vector3(0, 1.2, 8)
	assert_true(PrisonSight.can_spot(eye, fwd, ahead, false, 0, false), "어두워도 손전등 불빛 안이면 본다")
	assert_false(PrisonSight.can_spot(eye, fwd, beside, false, 0, false), "불빛 밖 어둠은 못 본다")
	assert_false(PrisonSight.can_spot(eye, fwd, behind, false, 0, false), "등 뒤 어둠은 못 본다")
	assert_true(PrisonSight.can_spot(eye, fwd, beside, true, 0, false), "불빛 밖이라도 밝은 곳이면 본다")
	assert_false(PrisonSight.can_spot(eye, fwd, Vector3(0, 1.2, -30), false, 0, false), "손전등이 닿지 않는 먼 곳")
	assert_false(PrisonSight.can_spot(eye, fwd, ahead, true, 1, false), "사물함·환기구에 숨으면 불빛 안이어도 못 본다")
	assert_true(PrisonSight.can_spot(eye, fwd, ahead, false, 2, false), "그늘이라도 서 있으면 보인다")
	assert_false(PrisonSight.can_spot(eye, fwd, ahead, false, 2, true), "그늘에 웅크리면 숨는다")
	assert_true(PrisonSight.can_spot(eye, fwd, Vector3(0, 1.2, 2.0), false, 0, false), "아주 가까우면 어둠에서도 알아챈다")
	assert_true(PrisonSight.can_spot(eye, fwd, Vector3(0, 1.2, -4.0), false, 1, false, true), "감시견은 냄새로 숨은 사람을 찾는다")
	assert_false(PrisonSight.can_spot(eye, fwd, Vector3(0, 1.2, -9.0), false, 1, false, true), "냄새도 멀면 못 맡는다")


# --- 감옥 안에서 ---

func test_guard_sees_in_flashlight_not_in_dark_or_locker() -> void:
	await _start(doc_with(SIX, RegionDB.PRISON, "Supply_prison_cell"))
	var pr := game.prison
	assert_not_null(pr, "감옥에서 시작")
	await _quiet()
	var g := EnemyBody.create(&"patrol_guard") as PrisonGuard
	pr.add_child(g)
	# 작업장 북쪽(어둡다, 등 없음): 교도관은 북쪽을 본다.
	var at := PrisonLayout.cell_center(Vector2i(11, 15))
	_put(g, at, 0.0)
	await wait_physics_frames(3)
	var p := game.player
	_put(p, at + Vector2(0, -8), 0.0)
	await wait_physics_frames(2)
	assert_false(pr.is_lit(p.global_position), "여기는 어둡다")
	assert_true(g.can_see(p), "손전등 불빛 안(앞 8m)이면 본다")
	_put(p, at + Vector2(0, 7), 0.0)
	await wait_physics_frames(2)
	assert_false(g.can_see(p), "등 뒤 어둠은 못 본다")
	# 사물함 안
	var lr := PrisonLayout.locker_rect(3)
	var lp := lr.get_center()
	var front := -PrisonLayout.locker_back(3)
	_put(g, lp + front * 6.0, atan2(front.x, front.y))
	_put(p, lp)
	await wait_physics_frames(2)
	assert_true(PrisonGuard.player_hidden(p), "사물함 안에 숨었다")
	assert_false(g.can_see(p), "사물함 안은 못 본다")
	_put(p, lp + front * 2.5)
	await wait_physics_frames(2)
	assert_true(g.can_see(p), "사물함 밖으로 나오면 불빛에 걸린다")


func test_alarm_raise_reinforce_cap_and_calm() -> void:
	await _start(doc_with(SIX, RegionDB.PRISON, "Supply_prison_cell"))
	var pr := game.prison
	await _quiet()
	var al := pr.alarm
	assert_false(al.is_active())
	_put(game.player, PrisonLayout.cell_center(Vector2i(4, 10)))
	await wait_physics_frames(2)
	al.raise(game.player.global_position, "시험")
	assert_true(al.is_active(), "들키면 경보가 울린다")
	var made := 0
	for i in 20:
		if al.reinforce() != null:
			made += 1
	assert_eq(made, PrisonAlarm.MAX_ALIVE, "한 번에 살아 있는 지원은 상한까지만")
	# 지원을 쓰러뜨려도 한 번의 경보에서 모두 MAX_PER_ALARM까지만 들어온다.
	for round in 5:
		for e in al.reinforcements.duplicate():
			if is_instance_valid(e):
				e.queue_free()
		await wait_frames(2)
		for i in 5:
			if al.reinforce() != null:
				made += 1
	assert_eq(made, PrisonAlarm.MAX_PER_ALARM, "한 경보에 지원은 모두 상한까지만(끝없이 나오지 않는다)")
	for e in al.reinforcements.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	await wait_frames(2)
	# 아무도 못 본 채 시간이 지나면 풀린다.
	al.calm_left = 0.3
	await wait_seconds(0.6)
	assert_false(al.is_active(), "안 들키고 시간이 지나면 경보가 풀린다")


func test_guard_alert_raises_alarm_and_road_forces_it() -> void:
	await _start(doc_with(SIX, RegionDB.PRISON, "Supply_prison_cell"))
	var pr := game.prison
	await _quiet()
	var g := EnemyBody.create(&"shock_guard") as PrisonGuard
	pr.add_child(g)
	_put(g, PrisonLayout.cell_center(Vector2i(10, 14)))
	await wait_physics_frames(3)
	_put(game.player, PrisonLayout.cell_center(Vector2i(10, 13)))
	g.alert(game.player)
	assert_true(pr.alarm.is_active(), "교도관이 알아채면 경보가 울린다")
	pr.alarm.calm(true)
	g.queue_free()
	await wait_frames(2)
	# 정문 길: 경보가 울린 채 풀리지 않는다(마지막 달리기)
	_put(game.player, PrisonLayout.cell_center(Vector2i(7, 8)))
	await wait_physics_frames(4)
	assert_true(pr.alarm.forced, "정문 길에서는 경보가 풀리지 않는다")
	assert_true(pr.alarm.is_active())
	pr.alarm.calm_left = 0.1
	await wait_seconds(0.4)
	assert_true(pr.alarm.is_active(), "정문 길에 있는 동안 계속 울린다")
	_put(game.player, PrisonLayout.cell_center(Vector2i(4, 10)))
	await wait_physics_frames(4)
	assert_false(pr.alarm.forced, "마당으로 돌아오면 다시 숨을 수 있다")


func test_searchlight_spots_player_in_yard() -> void:
	await _start(doc_with(SIX, RegionDB.PRISON, "Supply_prison_cell"))
	var pr := game.prison
	await _quiet()
	assert_eq(pr.searchlights.size(), PrisonLayout.TOWERS.size(), "감시탑마다 탐조등")
	var sl := pr.searchlights[0]
	var a := sl.beam_point(0.0)
	var b := sl.beam_point(Searchlight.PERIOD * 0.5)
	assert_gt(a.distance_to(b), 10.0, "탐조등은 마당을 훑는다")
	_put(game.player, Vector2(sl.beam_at.x, sl.beam_at.z))
	await wait_physics_frames(3)
	assert_true(sl.covers(game.player) or pr.alarm.is_active(), "빛 안에 서면 걸린다")
	await wait_physics_frames(6)
	assert_true(pr.alarm.is_active(), "탐조등에 걸리면 경보가 울린다")


func test_head_jailer_opens_shortcut() -> void:
	await _start(doc_with(SIX, RegionDB.PRISON, "Supply_prison_hideout"))
	var pr := game.prison
	assert_false(pr.is_shortcut_open(), "처음에는 지름길 철문이 잠겨 있다")
	var jailer: PrisonGuard = null
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if n is PrisonGuard and (n as PrisonGuard).data.id == &"head_jailer":
			jailer = n
	assert_not_null(jailer, "작업장에 간수장이 있다")
	pr.on_guard_down(jailer)
	assert_true(pr.is_shortcut_open(), "간수장을 쓰러뜨리면 열린다")
	assert_true(GameState.story_flag(PrisonWorld.SHORTCUT_FLAG), "저장에 남는다")


# --- 포탈·이동·저장 ---

func test_portal_only_after_cho_and_arrive_in_cell() -> void:
	await _start(doc_with(FIVE, RegionDB.SIKCITY, "Supply_altar_front"))
	var portal := game.sikcity.prison_portal
	assert_not_null(portal)
	assert_eq(portal.destination, RegionDB.PRISON)
	await wait_frames(3)
	assert_false(portal.is_open_for(game.player), "초~고추장을 깨지 않았으면 안 보인다")
	assert_false(game.use_portal(game.player, portal))
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc_with(SIX, RegionDB.SIKCITY, "Supply_altar_front"))
	portal = game.sikcity.prison_portal
	await wait_frames(3)
	assert_true(portal.is_open_for(game.player), "초~고추장을 깬 캐릭터에게는 보인다")
	assert_true(game.use_portal(game.player, portal))
	await wait_physics_frames(10)
	var pr := game.prison
	assert_not_null(pr, "감옥으로 옮겼다")
	assert_eq(GameState.current_region, RegionDB.PRISON)
	assert_eq(PrisonLayout.kind_at(PrisonLayout.cell_at(Vector2(game.player.global_position.x, game.player.global_position.z))), "S",
		"처음 감방 안에서 눈을 뜬다")
	assert_eq(game.checkpoint_point, pr.cell_supply, "깨어난 감방이 부활 지점")
	assert_true(pr.is_intro_playing(), "붙잡혀 깨어나는 도입")
	assert_true(GameState.story_flag(PrisonWorld.INTRO_FLAG))
	assert_true(GameState.regions_visited.has(RegionDB.PRISON))
	assert_ne(pr.boss_marker(), Vector2.INF, "나침반 해골이 보스를 가리킨다")
	await _quiet()
	await wait_seconds(Player.COMBAT_LINGER + 0.5)
	assert_true(game.save_to("1"), "감옥에서 저장 (%s)" % game.save_block_reason())
	var doc := SaveSystem.read("1")
	assert_eq(String(doc.game.region), String(RegionDB.PRISON))
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc)
	assert_not_null(game.prison, "불러오면 감옥에서 이어서 시작")
	assert_false(game.prison.is_intro_playing(), "도입은 한 번만")
	assert_eq(game.checkpoint_point, game.prison.cell_supply)


# --- 보스 흐름 ---

## 광장에 들어가 철문이 쾅 닫히고 대표가 나타날 때까지 기다린다.
func _enter_arena(ar: WardenArena) -> void:
	_put(game.player, PrisonLayout.arena_rect().get_center() + Vector2(0, 6), PI)
	var t := 0.0
	while not ar.fighting and t < WardenArena.CLOSE_TIME + WardenArena.BOSS_DELAY + 2.0:
		await wait_physics_frames(6)
		t += 0.1


func test_warden_fight_flow_rewards_and_escape() -> void:
	await _start(doc_with(SIX, RegionDB.PRISON, "Supply_prison_drain"))
	var pr := game.prison
	await _quiet()
	var ar := pr.arena
	assert_null(ar.active_boss(), "처음엔 광장에 교도관 대표가 없다(사장님 말: 보스방 들어가면 일단 보스 없고)")
	assert_false(ar.portal.is_open_for(game.player), "이기기 전에는 탈출 포탈이 없다")
	# 들어가면 철문이 천천히 내려오다 쾅 닫히고, 그 뒤 대표가 나타나 싸움이 시작된다
	await _enter_arena(ar)
	var boss := ar.active_boss()
	assert_not_null(boss, "철문이 닫힌 뒤 대표가 나타난다")
	assert_true(ar.fighting, "싸움이 시작된다")
	assert_true(ar.is_gate_locked(), "들어온 철문이 잠긴다")
	# 광장 밖에서 한 공격은 무효
	var info := DamageInfo.create(1000.0, DamageInfo.Kind.GUN, game.player)
	var inside_at := game.player.global_position
	_put(game.player, PrisonLayout.cell_center(Vector2i(7, 6)))
	await wait_physics_frames(2)
	assert_true(boss.attack_from_outside(info), "광장 밖에서 한 공격은 무효")
	_put(game.player, Vector2(inside_at.x, inside_at.z), PI)
	await wait_physics_frames(2)
	assert_false(pr.alarm.is_active(), "광장에서는 경보가 그친다")
	assert_false(ar.boss_bar_state().is_empty(), "보스 체력바")
	# 호루라기: 교도관을 부르되 상한이 있다
	for i in 5:
		boss._blow_whistle()
	assert_le(boss.summons_alive(), WardenBoss.MAX_SUMMONS, "부르는 교도관은 상한까지만")
	# 절반이 되면 비상 사태
	boss._apply_damage(boss.data.max_hp * 0.55, null, Hurtbox.Zone.NORMAL)
	assert_true(boss.enraged, "체력 절반에 비상 사태")
	# 쓰러뜨린다
	boss._apply_damage(boss.hp + 10.0, null, Hurtbox.Zone.NORMAL)
	await wait_physics_frames(6)
	assert_true(GameState.boss_defeated(&"warden_chief"), "처치 기록")
	assert_false(ar.is_gate_locked(), "쓰러지면 철문이 열린다")
	assert_eq(boss.summons_alive(), 0, "부른 교도관은 사라진다")
	assert_true(GameState.titles.has(&"chapter7_diploma"), "칭호 「챕터 7 수료증」")
	assert_true(GameState.titles.has(&"prison_breaker"), "칭호 「세비를 탈출한 자」")
	assert_eq(GameState.item_count(&"warden_core"), 1, "보스 핵")
	assert_eq(GameState.warehouse.size(), 1, "두 번째 무기는 무기 공방 창고로")
	var stored: WeaponItem = GameState.warehouse[0]
	assert_true(stored.rarity >= ItemRarity.Tier.LEGENDARY and stored.rarity <= ItemRarity.Tier.UNIQUE, "보스 무기는 전설~유니크")
	var drops := 0
	for n in tree().root.find_children("*", "WeaponPickup", true, false):
		if (n as WeaponPickup).boss_loot == &"warden_chief":
			drops += 1
	assert_eq(drops, 1, "그 자리에 무기 하나")
	await wait_frames(3)
	assert_true(ar.portal.is_open_for(game.player), "정문 앞에 탈출 포탈")
	assert_false(pr.arena_doors.visible, "정문이 열린다")
	assert_eq(pr.boss_marker(), Vector2.INF, "쓰러뜨리면 해골 표식이 사라진다")
	assert_true(game.use_portal(game.player, ar.portal))
	await wait_physics_frames(10)
	assert_not_null(game.sikcity, "탈옥해서 식시티로 나왔다")


## 수갑 던지기: 겨눈 줄 위에 있으면 맞아 끌려오고, 옆으로 비키면 안 맞는다. 탐조등 빛 안에 머물면 붙잡힌다.
func test_warden_cuffs_and_searchlight() -> void:
	await _start(doc_with(SIX, RegionDB.PRISON, "Supply_prison_drain"))
	var pr := game.prison
	await _quiet()
	var ar := pr.arena
	var rc := PrisonLayout.arena_rect().get_center()
	await _enter_arena(ar)
	var boss := ar.active_boss()
	assert_true(ar.fighting)
	var cuff: EnemyAttackData = null
	var light: EnemyAttackData = null
	for a in boss.data.attacks:
		if a.id == WardenBoss.CUFF_ID:
			cuff = a
		elif a.id == WardenBoss.LIGHT_ID:
			light = a
	assert_not_null(cuff)
	assert_not_null(light)
	# 대표의 스스로 하는 공격은 멈춰 두고 패턴 함수만 부른다(맞아도 쓰러지지 않게 체력을 넉넉히).
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	game.player.stats.max_hp = 100000.0
	game.player.stats.hp = 100000.0
	boss.target = game.player
	_put(boss, rc, PI)
	boss._attack_dir = Vector3(0, 0, 1)
	# 옆으로 비킨 자리(줄에서 6m)
	_put(game.player, rc + Vector2(6, 7), PI)
	await wait_physics_frames(1)
	assert_false(boss._throw_cuffs(cuff, false), "옆으로 비키면 수갑이 빗나간다")
	_put(boss, rc, PI)
	_put(game.player, rc + Vector2(0, 8), PI)
	await wait_physics_frames(1)
	game.player.stats.hp = game.player.stats.max_hp
	assert_true(boss._throw_cuffs(cuff, false), "겨눈 줄 위에 있으면 맞는다")
	assert_eq(boss.pulls, 1, "끌려간다")
	assert_true(game.player.is_in_forced_motion(), "대표 쪽으로 끌려가는 중")
	# 탐조등: 빛 안에 CAUGHT_TIME 넘게 머물면 붙잡힌다
	await wait_seconds(1.0)
	game.player.stats.hp = game.player.stats.max_hp
	assert_true(game.player.alive)
	_put(boss, rc, PI)
	_put(game.player, rc + Vector2(0, 8), PI)
	await wait_physics_frames(1)
	boss.light_at = Vector3(game.player.global_position.x, 0.0, game.player.global_position.z)
	boss._update_light(0.5)
	boss._update_light(0.5)
	assert_eq(boss.light_catches, 1, "탐조등에 붙잡혔다")
