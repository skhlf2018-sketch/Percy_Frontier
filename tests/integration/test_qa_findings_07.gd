extends TestCase
## 주임 점검(0.7.0 묶음, 합친 뒤 실제 플레이)에서 찾은 고장을 못 박아 둔 테스트.
## 고쳐지기 전에는 실패하는 것(test_awake_mimic…, test_bird_killed_above…, test_jungle_boss_first_kill…, test_quest_marker…):
## - 보물상자 미믹: 깨어난 뒤·맞은 뒤에도 체력바가 보인다(사장님 결정: 이름표·체력바를 아예 보여 주지 않는다)
## - 밀림: 나무 위에서 쓰러진 새의 전리품(무기·은화·재료)이 나무 밑동 충돌체(6m) 윗면에 놓여 공중에 뜬다
## - 밀림 보스 첫 처치 알림이 은화를 새 화폐 표기(Money.text) 없이 "은화 3500"으로 적는다
## - 퍼시 외곽권 의뢰 표식이 다른 지역(밀림·세디아) 나침반에 엉뚱한 방향·거리(약 700m)로 뜬다
## 지금은 통과하지만 실제 총·실제 흐름으로 확인해 둔 것(되돌아가지 않게 지키는 테스트):
## - 스핑크스: 방 밖(통로·문턱)에서 실제 총으로 쏜 탄은 무효, 방 안에서는 맞고, 결계 중에도 앞발 할퀴기를 하며,
##   오답 벌은 일반 공격의 정확히 2배
## - 정글투숭이: 처음·한 마리 쓰러진 뒤·전멸 후 시간이 흘러 다시 생길 때·저장 불러오기 뒤에도 늘 서로 짝인 두 마리
## - 0.6.0 저장(경제 판 없음, 무기 희귀도 rarity 0~5)이 새 등급·은화로 옮겨지고 밀림에 다녀와 다시 저장해도 두 번 옮기지 않는다

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_qa07"

var game: Game
var world: TestWorld
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_qa07.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	world = null
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		n.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_qa07.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


## 보스 기록을 채운 저장 문서(region에서 시작)
func _doc(region: StringName, checkpoint: String, bosses: Array) -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "초록"
	for b in bosses:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(region),
		"state": GameState.to_dict(), "player": {}, "checkpoint": checkpoint, "time": 10.0}}
	GameState.reset_session()
	return doc


## 스핑크스까지 쓰러뜨린 캐릭터의 저장(밀림 관문에서 시작)
func _jungle_doc() -> Dictionary:
	return _doc(RegionDB.JUNGLE, "Supply_jungle_gate", [&"mire_maw", &"sphinx"])


func _start_doc(doc: Dictionary) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(6)


func _start_jungle() -> void:
	await _start_doc(_jungle_doc())


func _place(p: Player, at: Vector3, look_at := Vector3.INF) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	if look_at != Vector3.INF:
		TestWorld.aim_at(p, look_at)


func _hold(p: Player, frames: int) -> void:
	for i in frames:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp


# --- 미믹 ---

func test_awake_mimic_never_shows_a_health_bar() -> void:
	# CLAUDE.md(사장님 결정): 미믹은 이름표·체력바를 아예 보여 주지 않는다(진짜 상자처럼). 깨어난 뒤에도,
	# 맞은 뒤에도, 쫓아오는 동안에도 마찬가지다. 지금은 깨어나면 shows_overhead_health()가 true라
	# EnemyOverlay가 맞은 뒤·쫓는 동안 머리 위에 빨간 체력바를 그린다(스크린샷으로 확인).
	# 고칠 때: ChestMimic.shows_overhead_health()를 false로 하고, test_combat_fixes의
	# test_mimic_shows_nothing_on_hud_until_it_wakes_then_only_health(깨어나면 체력바)도 새 결정에 맞게 고친다.
	GameState.reset_session()
	world = TestWorld.create(runner, 120.0)
	var p := world.spawn_player(Vector3(0, 0, 10))
	var m := world.spawn_species(&"chest_mimic", Vector3(0, 0, 0), 0.0) as ChestMimic
	world.bake()
	await wait_physics_frames(6)
	assert_false(m.shows_overhead_health(), "상자인 척하는 동안 체력바 없음")
	m.wake(p)
	await wait_physics_frames(3)
	assert_false(m.shows_name_tag(), "깨어난 뒤 이름표 없음")
	assert_false(m.shows_overhead_health(), "깨어난 뒤에도 체력바 없음")
	m.receive_hit(DamageInfo.create(10.0, DamageInfo.Kind.GUN, p), null)
	await wait_physics_frames(3)
	assert_lt(m.health_ratio(), 1.0, "맞았다")
	assert_true(m.recently_damaged(), "맞은 직후(체력바가 뜨는 조건)")
	assert_false(m.shows_overhead_health(), "맞은 뒤에도 체력바 없음")
	assert_true(m.is_engaged(), "쫓아오는 중(체력바가 뜨는 조건)")


# --- 밀림에서 공중에서 쓰러진 새 ---

func test_bird_killed_above_a_jungle_tree_drops_loot_on_the_ground() -> void:
	# 밀림 나무 밑동의 충돌체(원기둥, 높이 JungleScatter.TRUNK_HEIGHT = 6m)가 WORLD 층이라, 나무 바로 위에서 쓰러진 새의
	# 전리품이 그 윗면(땅 위 약 5.8m)에 놓여 공중에 뜬다(Pickup.ground_below가 첫 충돌면을 땅으로 본다).
	# 새 자신도 그 윗면 위로 날아(Enemy._fly) 약 10~12m 높이에서 쓰러진다. 사막·퍼시 외곽권·맨땅 위에서는 땅에 놓인다.
	await _start_jungle()
	var j := game.jungle
	var p := game.player
	await wait_physics_frames(20)
	var rect := Rect2(JungleLayout.GATE - Vector2(70, 70), Vector2(140, 140))
	var trunk := Vector4.ZERO
	for o in j.scatter.obstacles_in(rect):
		if (o as Vector4).w < 1.0 and (o as Vector4).w > 0.2:
			trunk = o
			break
	assert_gt(trunk.w, 0.0, "관문 둘레에 나무가 있다")
	var gy := j.ground_point(Vector2(trunk.x, trunk.z)).y
	var bird := EnemyBody.create(&"great_beak")
	j.add_child(bird)
	bird.global_position = Vector3(trunk.x, gy + 6.0, trunk.z)
	bird.home_position = bird.global_position
	await wait_physics_frames(40)
	var air := bird.global_position
	var weapon := bird._drop_weapon(WeaponItem.create(&"hand_axe"), air)
	bird.receive_hit(DamageInfo.create(bird.hp * 5.0, DamageInfo.Kind.GUN, p), null)
	await wait_seconds(2.5)
	assert_not_null(weapon)
	var wy := weapon.global_position.y - j.ground_point(Vector2(weapon.global_position.x, weapon.global_position.z)).y
	assert_lt(wy, 1.0, "무기가 땅에 놓인다(땅 위 %.2fm, 새는 땅 위 %.1fm에서 쓰러졌다)" % [wy, air.y - gy])
	var worst := 0.0
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		var pk := n as Node3D
		if Vector2(pk.global_position.x, pk.global_position.z).distance_to(Vector2(air.x, air.z)) < 3.5:
			worst = maxf(worst, pk.global_position.y - j.ground_point(Vector2(pk.global_position.x, pk.global_position.z)).y)
	assert_lt(worst, 1.0, "은화·재료도 땅에 놓인다(땅 위 %.2fm)" % worst)


# --- 밀림 보스 첫 처치 알림의 화폐 표기 ---

func test_jungle_boss_first_kill_announcement_uses_currency_text() -> void:
	# 늪턱 구렁·스핑크스는 Money.text(FIRST_KILL_SILVER)로 적는데, 동물의 왕-국은 "은화 %d"로 적어 "은화 3500"이 뜬다
	# (등급·화폐 작업과 따로 만든 브랜치를 합치며 새 표기를 못 따랐다). beast_king_arena.gd _grant_first_kill의 알림 글.
	await _start_jungle()
	var arena := game.jungle.arena
	var subtitles: Array[String] = []
	GameEvents.announcement.connect(func(_title: String, subtitle: String, _kind: int) -> void: subtitles.append(subtitle))
	arena._grant_first_kill()
	await wait_frames(2)
	assert_eq(subtitles.size(), 1, "처치 알림이 한 번 뜬다")
	if not subtitles.is_empty():
		assert_true(subtitles[0].contains(Money.text(BeastKingArena.FIRST_KILL_SILVER)),
			"은화를 새 화폐 표기로 적는다(%s): %s" % [Money.text(BeastKingArena.FIRST_KILL_SILVER), subtitles[0]])


# --- 의뢰 표식이 지역을 넘어 엉뚱한 곳을 가리킴 ---

func test_quest_marker_does_not_point_across_regions() -> void:
	# 새 캐릭터는 퍼시 외곽권 의뢰 「main_signal」을 추적한다. 지역 구분 없이 의뢰 단계의 hint(퍼시 외곽권 좌표)를 나침반에
	# 그대로 쓰는 RegionWorld.quest_hint(src/world/region_world.gd 78줄)·HUD._update_field(src/ui/hud/hud.gd 570줄 근처) 때문에,
	# 밀림·세디아에서도 "동쪽 684 m" 같은 엉뚱한 표식과 거리가 뜬다. 다른 지역에서는 표식을 내지 않거나(또는 그 지역 안의
	# 위치로) 보여야 한다.
	await _start_doc(_doc(RegionDB.JUNGLE, "", []))
	await wait_physics_frames(20)
	var q := GameState.quests
	assert_true(q.tracked != &"" and q.is_active(q.tracked), "새 캐릭터는 의뢰를 추적 중(%s)" % q.tracked)
	var quest_markers := 0
	for m: Dictionary in game.hud._compass.markers:
		if m.get("kind", &"") == &"quest":
			quest_markers += 1
	assert_eq(quest_markers, 0, "밀림에서 퍼시 외곽권 의뢰 표식이 나침반에 뜬다(추적기 거리 글: '%s')" % game.hud._tracker_dist.text)


# --- 지금은 통과: 실제 총으로 확인한 스핑크스 방 규칙 ---

func test_sphinx_room_rules_hold_under_real_gunfire() -> void:
	await _start_doc(_doc(RegionDB.SEDIA, "Supply_sedia_gate", [&"mire_maw"]))
	game.change_region(RegionDB.PYRAMID)
	await wait_physics_frames(10)
	var arena := game.pyramid.arena
	var boss := arena.boss
	var p := game.player
	# 방 밖 통로(6m)와 문턱에서 실제 소총을 쏜다: 피해 0, 깨우지 않는다, 무효로 센다.
	for dist: float in [6.0, 0.0]:
		_place(p, arena.door_center + arena.door_normal * dist + Vector3.UP * 0.1, boss.global_position + Vector3.UP * 2.0)
		await _hold(p, 8)
		p.weapons.press_trigger()
		for i in 120:
			await wait_physics_frames(1)
			p.stats.hp = p.stats.max_hp
			p.weapons.press_trigger()
		p.weapons.release_trigger()
	assert_eq(boss.hp, boss.data.max_hp, "방 밖에서 쏜 탄은 피해 0")
	assert_true(boss.dormant, "방 밖에서 쏜 탄은 깨우지 않는다")
	assert_gt(boss.nullified_hits, 0, "무효로 처리했다(실제 탄이 스핑크스에 닿았다)")
	# 방 안으로 들어서면 깨어나고 문이 잠긴다. 결계 중에도 앞발 할퀴기를 한다.
	_place(p, arena.door_center - arena.door_normal * 2.0 + Vector3.UP * 0.1, boss.global_position)
	await _hold(p, 30)
	assert_true(arena.fighting and arena.is_gate_locked(), "들어서면 싸움이 시작되고 철창이 잠긴다")
	var used := {}
	boss.state_changed.connect(func(_s: int) -> void:
		if boss._attack:
			used[boss._attack.id] = true)
	_place(p, boss.global_position + Vector3(0, 0.1, 3.0), boss.global_position)
	for i in 600:
		await wait_physics_frames(1)
		p.stats.hp = maxf(p.stats.hp, p.stats.max_hp * 0.6)
		if used.has(&"claw_swipe"):
			break
	assert_true(used.has(&"claw_swipe"), "결계 중에도 일반 공격(앞발 할퀴기)을 한다")
	# 소환수를 다 쓰러뜨리면 방 안에서 쏜 실제 탄은 맞고, 오답 벌은 일반 공격의 정확히 2배다.
	for m in boss.minions:
		if is_instance_valid(m) and m.is_alive():
			m._apply_damage(m.hp + 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
	await _hold(p, 5)
	assert_false(boss.guarded, "소환수를 다 쓰러뜨리면 결계가 깨진다")
	boss._cancel_quiz()
	_place(p, boss.global_position + Vector3(0, 0.1, 2.5), boss.global_position)
	boss.state = Enemy.State.IDLE
	await _hold(p, 3)
	# 사장님 결정: 오답 벌은 돌진(100)의 2배 = 200, 보스 공격력 1.5배(EnemyPower)로 300. 벌을 맞고도 살아 있게 체력을 넉넉히 둔다.
	p.stats.max_hp = 2000.0
	p.stats.hp = 2000.0
	var before := p.stats.hp
	boss._riddle_penalty()
	assert_near(before - p.stats.hp, 200.0 * EnemyPower.BOSS_DAMAGE_MULT * float(Settings.difficulty_params().damage_taken), 0.5,
		"벌 피해는 돌진의 2배(200 × 1.5 = 300)")
	_place(p, boss.global_position + Vector3(0, 0.1, 9.0), boss.global_position + Vector3.UP * 1.8)
	await _hold(p, 10)
	var h1 := boss.hp
	p.weapons.press_trigger()
	for i in 120:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		p.weapons.press_trigger()
	p.weapons.release_trigger()
	assert_lt(boss.hp, h1, "방 안에서 쏜 탄은 맞는다")


# --- 지금은 통과: 정글투숭이 짝 규칙 ---

func test_jungle_monkey_pairs_hold_through_death_respawn_and_load() -> void:
	await _start_jungle()
	var p := game.player
	var enc := game.jungle.encounters_node
	var g: EncounterGroup = null
	var best := 1.0e9
	for gg in enc.groups:
		if gg.mix.size() == 1 and (gg.mix[0] as Array)[0] == &"jungle_monkey" and int((gg.mix[0] as Array)[1]) == 2:
			var d := gg.global_position.distance_to(p.global_position)
			if d < best:
				best = d
				g = gg
	assert_not_null(g, "정글투숭이 한 쌍 무리")
	var key := g.memory_key
	_place(p, g.global_position + Vector3(25, 3, 25))
	enc.fill_now()
	await wait_physics_frames(20)
	assert_true(g.spawned and _is_pair(g), "처음부터 서로 짝인 두 마리")
	var a := g.members[0] as JungleMonkey
	var b := g.members[1] as JungleMonkey
	a.receive_hit(DamageInfo.create(a.hp * 5.0, DamageInfo.Kind.GUN, p), null)
	await wait_physics_frames(5)
	assert_true(b.enraged and not b.has_partner(), "짝이 쓰러지면 남은 하나는 분노한다")
	b.receive_hit(DamageInfo.create(b.hp * 5.0, DamageInfo.Kind.GUN, p), null)
	await wait_seconds(1.2)
	assert_true(g.is_wiped(), "둘 다 쓰러지면 전멸 기록")
	assert_eq(g.respawn_seconds(), 600.0, "일반 몬스터 무리는 10분 뒤")
	# 5분: 아직 비어 있다. 10분: 눈앞이 아닌 곳에서 한 쌍으로 다시 생긴다.
	_place(p, g.global_position + Vector3(0, 3, 150))
	p.yaw = PI
	GameState.play_time += 300.0
	await wait_seconds(1.5)
	assert_true(g.is_wiped(), "5분 뒤에도 비어 있다")
	GameState.play_time += 310.0
	await wait_seconds(1.5)
	assert_true(g.spawned and _is_pair(g), "10분 뒤 서로 짝인 두 마리로 다시 생긴다")
	# 전멸한 채 저장 → 불러오기: 전멸이 이어지고, 시간이 지나면 한 쌍으로 생긴다.
	for m in g.members:
		m.receive_hit(DamageInfo.create(m.hp * 5.0, DamageInfo.Kind.GUN, p), null)
	await wait_seconds(1.2)
	assert_true(g.is_wiped())
	var doc := {"version": SaveSystem.VERSION, "game": game.collect_save()}
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start_doc(doc)
	var g2: EncounterGroup = null
	for gg in game.jungle.encounters_node.groups:
		if gg.memory_key == key:
			g2 = gg
	_place(game.player, g2.global_position + Vector3(0, 3, 150))
	game.jungle.encounters_node.fill_now()
	await wait_seconds(1.0)
	assert_true(g2.is_wiped(), "불러와도 전멸 상태가 이어진다")
	GameState.play_time += 700.0
	game.player.yaw = PI
	await wait_seconds(1.5)
	assert_true(g2.spawned and _is_pair(g2), "불러온 뒤 시간이 흐르면 한 쌍으로 다시 생긴다")


func _is_pair(g: EncounterGroup) -> bool:
	var alive: Array[JungleMonkey] = []
	for m in g.members:
		if is_instance_valid(m) and m.is_alive():
			alive.append(m as JungleMonkey)
	return alive.size() == 2 and alive[0].partner == alive[1] and alive[1].partner == alive[0]


# --- 지금은 통과: 0.6.0 저장 옮기기 ---

func test_old_060_save_migrates_once_and_survives_a_jungle_trip() -> void:
	GameState.reset_session()
	GameState.progress.character_name = "옛날"
	for b in [&"mire_maw", &"sphinx"]:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var state := GameState.to_dict()
	state.erase("economy")
	state["silver"] = 1234
	state["bag"] = [{"base": "twin_moon", "rarity": 5, "perks": ["counter_edge"], "upgrade": 1, "name": "모래왕의 발톱"},
		{"base": "bolt_rifle", "rarity": 3, "perks": ["steady"], "upgrade": 0, "name": ""}]
	state["warehouse"] = [{"base": "maw_fang", "rarity": 5, "perks": ["butcher"], "upgrade": 0, "name": "늪턱 이빨"}]
	state["equipped"] = {"0": {"base": "rifle_bfa3", "rarity": 4, "perks": ["keen"], "upgrade": 2, "name": ""}}
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(RegionDB.PYRAMID),
		"state": JSON.parse_string(JSON.stringify(state)), "player": {}, "checkpoint": "Supply_sphinx_door", "time": 10.0}}
	GameState.reset_session()
	await _start_doc(doc)
	await wait_physics_frames(10)
	assert_eq(GameState.silver, 1234 * Money.LEGACY_SILVER_SCALE, "옛 은화는 5배")
	assert_eq(GameState.bag[0].rarity, ItemRarity.Tier.UNIQUE, "예전 유니크 → 유니크")
	assert_eq(GameState.bag[1].rarity, ItemRarity.Tier.EPIC, "예전 에픽 → 에픽")
	assert_eq(GameState.warehouse[0].rarity, ItemRarity.Tier.UNIQUE)
	assert_eq(GameState.equipped_item(WeaponItem.Slot.PRIMARY).rarity, ItemRarity.Tier.LEGENDARY, "예전 전설 → 전설")
	game.change_region(RegionDB.JUNGLE)
	await wait_seconds(2.0)
	GameState.add_silver(500)
	var silver := GameState.silver
	assert_true(game.save_to("1"))
	var doc2 := SaveSystem.read("1")
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start_doc(doc2)
	await wait_physics_frames(10)
	assert_eq(GameState.silver, silver, "밀림에서 저장해 불러와도 두 번 옮기지 않는다")
	assert_eq(GameState.current_region, RegionDB.JUNGLE)
	assert_eq(GameState.bag[0].rarity, ItemRarity.Tier.UNIQUE)
