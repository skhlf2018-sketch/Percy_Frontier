extends TestCase
## 3지역 써디 정글과 정글 포탈: 스핑크스를 쓰러뜨린 캐릭터에게만 스핑크스의 방에 포탈이 보이고 탈 수 있다.
## 포탈을 타면 밀림 관문에 도착하고(돌아가는 포탈도 있다), 어느 지역에 있었는지 저장되며, 나침반 해골은 보스가 있는
## 짐승왕의 광장을 가리킨다. 보스 「동물의 왕-국」(Lv 50, 부르는 것도 모두 Lv 50)은 1단계에 밀림의 생물을 종류마다 한 마리씩
## (정글투숭이는 한 쌍), 2단계에 정예 다섯, 3단계에 분신 셋 → 정글 고블린 열을 부르고, 부른 것이 남아 있으면 방벽으로 피해 0.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_jungle"

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_jungle.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_jungle.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(doc := {}) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)


## 보스 기록을 채운 저장 문서. region에서 시작한다.
func _doc(bosses: Array[StringName], region: StringName, checkpoint: String) -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "초록"
	for b in bosses:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(region), "state": GameState.to_dict(),
		"player": {}, "checkpoint": checkpoint, "time": 10.0}}
	GameState.reset_session()
	return doc


func _stand_before(p: Player, portal: RegionPortal) -> void:
	var t := portal.exit_transform()
	p.global_position = t.origin + Vector3.UP * 0.1
	p.yaw = atan2(-(portal.global_position.x - t.origin.x), -(portal.global_position.z - t.origin.z))
	p.pitch = 0.0
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func _travel_by_portal(portal: RegionPortal) -> void:
	_stand_before(game.player, portal)
	await wait_physics_frames(6)
	assert_eq(game.player.interaction_target, portal, "포탈 앞에서 E 안내가 뜬다")
	game.player.try_interact()
	await wait_physics_frames(8)


# --- 포탈 자격 ---

func test_jungle_portal_hidden_without_sphinx_kill() -> void:
	await _start(_doc([&"mire_maw"] as Array[StringName], RegionDB.PYRAMID, "Supply_sphinx_door"))
	var portal := game.pyramid.jungle_portal
	assert_not_null(portal, "스핑크스의 방에 포탈 자리가 있다")
	assert_eq(portal.destination, RegionDB.JUNGLE)
	assert_eq(portal.required_boss, &"sphinx", "열쇠는 스핑크스")
	await wait_frames(3)
	assert_false(GameState.boss_defeated(&"sphinx"))
	assert_false(portal.is_open_for(game.player), "스핑크스를 쓰러뜨리지 않았으면 볼 수도 탈 수도 없다")
	assert_false(portal.is_shown(), "보이지 않는다")
	assert_eq(portal.collision_layer, 0, "상호작용 판정이 없다")
	assert_false(game.use_portal(game.player, portal), "억지로 타도 안 된다")
	await wait_physics_frames(4)
	assert_not_null(game.pyramid, "피라미드 안에 그대로 있다")
	assert_null(game.jungle)
	assert_true(RegionPortal.can_pass(game.player, &""), "열쇠 없는 문(출구)은 누구나 지난다")
	assert_eq(RegionDB.unlock_boss(RegionDB.JUNGLE), &"sphinx")
	assert_eq(RegionDB.region_number(RegionDB.JUNGLE), 3)
	# 지역 이름(사장님 결정: 「써디 정글」). 포탈 이름표도 같은 이름을 쓴다.
	assert_eq(RegionDB.region_name(RegionDB.JUNGLE), "써디 정글")
	assert_eq(portal.label_text, "써디 정글 포탈")


func test_portal_opens_when_sphinx_dies() -> void:
	await _start(_doc([&"mire_maw"] as Array[StringName], RegionDB.PYRAMID, "Supply_sphinx_door"))
	var portal := game.pyramid.jungle_portal
	game.pyramid.arena._on_boss_died(null)
	await wait_frames(3)
	assert_true(GameState.boss_defeated(&"sphinx"))
	assert_true(portal.is_open_for(game.player), "쓰러뜨리면 그 캐릭터는 탈 수 있다")
	assert_true(portal.is_shown(), "보인다")
	assert_true(game.pyramid.arena.contains(portal.global_position), "포탈은 스핑크스의 방 안에 있다")


# --- 지역 이동·저장 ---

func test_travel_to_jungle_save_load_and_back() -> void:
	await _start(_doc([&"mire_maw", &"sphinx"] as Array[StringName], RegionDB.PYRAMID, "Supply_sphinx_door"))
	var portal := game.pyramid.jungle_portal
	await wait_frames(2)
	assert_true(portal.is_shown(), "스핑크스를 쓰러뜨린 저장에는 포탈이 보인다")
	var changed: Array[StringName] = []
	game.region_changed.connect(func(id: StringName) -> void: changed.append(id))
	await _travel_by_portal(portal)
	assert_eq(changed, [RegionDB.JUNGLE] as Array[StringName], "정글로 옮겼다")
	var j := game.jungle
	assert_not_null(j, "써디 정글")
	assert_null(game.pyramid)
	assert_eq(GameState.current_region, RegionDB.JUNGLE)
	assert_true(GameState.regions_visited.has(RegionDB.JUNGLE), "새 지역 발견 기록")
	assert_eq(game.checkpoint_point, j.gate_supply, "도착 거점이 부활 지점")
	assert_lt(game.player.global_position.distance_to(j.return_portal.global_position), 6.0, "돌아가는 포탈 앞에 선다")
	await wait_physics_frames(40)
	assert_eq(j.current_area(), &"jungle_gate", "관문에 도착")
	assert_true(GameState.discovered_areas.has(&"jungle_gate"), "장소 발견")
	assert_true(game.player.global_position.y > j.terrain.height_at(game.player.global_position.x, game.player.global_position.z) - 0.5,
		"땅 위에 서 있다")
	# 저장하고 다시 불러오면 밀림에서 시작한다.
	j.day_night.advance_to(21.0)
	var spot := j.terrain.point_at(JungleLayout.GATE + Vector2(8, -6))
	game.player.global_position = spot + Vector3.UP * 0.2
	game.player.reset_physics_interpolation()
	await wait_physics_frames(20)
	GameState.reveal_map(Vector2(spot.x, spot.z), 40.0)
	assert_true(game.save_to("1"), "밀림에서 저장")
	var doc := SaveSystem.read("1")
	assert_eq(String(doc.game.region), String(RegionDB.JUNGLE), "어느 지역인지 저장된다")
	var saved_pos := game.player.global_position
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc)
	await wait_physics_frames(10)
	j = game.jungle
	assert_not_null(j, "불러오면 밀림에서 시작한다")
	assert_near(game.player.global_position.distance_to(saved_pos), 0.0, 0.6, "저장한 곳")
	assert_near(j.day_night.hour, 21.0, 0.2, "시각")
	assert_eq(String(game.checkpoint_point.name), "Supply_jungle_gate")
	assert_true(GameState.is_map_revealed(Vector2(spot.x, spot.z)), "밀림 지도가 남는다")
	# 쓰러지면 밀림 관문에서 부활
	game.player.stats.take_damage(99999.0)
	await wait_seconds(Game.RESPAWN_DELAY + 0.5)
	assert_true(game.player.alive, "부활했다")
	assert_lt(game.player.global_position.distance_to(j.gate_supply.respawn_transform().origin), 1.5, "밀림 관문 거점에서 다시 시작")
	# 돌아가는 포탈: 스핑크스의 방 포탈 앞에 서고, 방 앞 거점이 부활 지점이 된다.
	await _travel_by_portal(j.return_portal)
	assert_not_null(game.pyramid, "대피라미드로 돌아왔다")
	assert_eq(GameState.current_region, RegionDB.PYRAMID)
	assert_lt(game.player.global_position.distance_to(game.pyramid.jungle_portal.global_position), 6.0, "스핑크스의 방 포탈 앞")
	assert_eq(String(game.checkpoint_point.name), "Supply_sphinx_door", "방 앞 거점이 부활 지점")


# --- 지역 구성 ---

func test_jungle_places_and_layout() -> void:
	await _start(_doc([&"mire_maw", &"sphinx"] as Array[StringName], RegionDB.JUNGLE, "Supply_jungle_gate"))
	var j := game.jungle
	assert_not_null(j)
	assert_eq(j.region_name(), "써디 정글")
	assert_near(j.half_extent() * 2.0, 896.0, 1.0, "세디아와 같은 크기(한 변 896m)")
	assert_ge(JungleLayout.AREAS.size(), 8, "알아볼 수 있는 장소가 여럿")
	var places := {&"monkey_rocks": JungleLayout.MONKEY_ROCKS, &"great_roots": JungleLayout.GREAT_TREE,
		&"fern_valley": JungleLayout.FERN_VALLEY, &"mist_swamp": JungleLayout.SWAMP, &"vine_temple": JungleLayout.RUINS,
		&"beast_plaza": JungleLayout.PLAZA, &"thunder_falls": JungleLayout.falls_pool(), &"jungle_gate": JungleLayout.GATE}
	for id: StringName in places:
		assert_eq(j.area_at(places[id]), id, "장소 %s" % id)
	assert_eq(j.area_at(Vector2(100, 92) + Vector2(4, -6)), &"emerald_river", "강")
	# 폭포: 대지 위는 높고 웅덩이는 물에 잠긴다, 여울은 얕다.
	var pool := JungleLayout.falls_pool()
	assert_gt(j.terrain.height_at(JungleLayout.PLATEAU.x, JungleLayout.PLATEAU.y), 11.0, "폭포 대지")
	assert_lt(j.terrain.height_at(pool.x, pool.y), JungleLayout.WATER_LEVEL - 0.5, "폭포 웅덩이")
	var ford := j.terrain.height_at(JungleLayout.FORD.x, JungleLayout.FORD.y)
	assert_true(ford < JungleLayout.WATER_LEVEL and ford > -0.9, "여울은 얕은 물: %.2f" % ford)
	assert_not_null(j.terrain.waterfall, "폭포 물줄기")
	assert_not_null(j.decor.great_tree, "거목")
	# 돌아가는 포탈 둘레와 앞(내리는 자리와 포탈 사이)은 야영지 물건(천막·상자)에 막히거나 겹치지 않는다.
	await wait_physics_frames(2)
	var exit := j.return_portal.exit_transform()
	var portal_at := j.return_portal.global_position
	var checks: Array[Array] = [[portal_at, 2.6], [exit.origin.lerp(portal_at, 0.4), 1.2], [exit.origin, 1.2]]
	for chk: Array in checks:
		var probe := SphereShape3D.new()
		probe.radius = float(chk[1])
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = probe
		q.collision_mask = CombatLayers.WORLD
		q.transform = Transform3D(Basis(), (chk[0] as Vector3) + Vector3.UP * 1.8)
		var hits := j.get_world_3d().direct_space_state.intersect_shape(q, 4)
		var names: Array[String] = []
		for h: Dictionary in hits:
			var c: Object = h.collider
			if c is Node and c != j.terrain and not j.terrain.is_ancestor_of(c as Node) \
					and not j.return_portal.is_ancestor_of(c as Node):
				names.append(String((c as Node).name))
		assert_true(names.is_empty(), "포탈 앞이 막혔다: %s" % [names])
	# 거점·비콘·보스 전장
	for name: String in ["Supply_jungle_gate", "Supply_beast_plaza", "Supply_great_roots", "Supply_river_ford",
			"Supply_temple_steps", "Supply_swamp_edge", "Supply_falls_pool"]:
		assert_not_null(j.supply_point_by_name(name), name)
	assert_true(j.arena.is_boss_alive(), "광장에 보스가 잠들어 있다")
	assert_true(j.arena.boss.dormant)
	assert_not_null(j.map_texture(), "지도 그림")
	assert_gt(j.scatter.tree_positions.size(), 5000, "울창한 나무")
	# 공명 이동: 가 본 비콘끼리
	GameState.reveal_map(JungleLayout.BEACONS[&"great_roots"], 20.0)
	var targets := game.travel_targets(j.gate_supply)
	assert_true(targets.has(j.supply_point_by_name("Supply_great_roots")), "가 본 비콘으로 공명 이동")
	# 지연 생성 무리와 길찾기 칸
	assert_gt(j.encounters_node.groups.size(), 60, "넓은 밀림의 무리")
	assert_lt(j.encounters_node.spawned_count(), j.encounters_node.groups.size() / 2, "멀리 있는 무리는 아직 만들지 않는다")
	for i in 240:
		await wait_physics_frames(1)
		if j.encounters_node.is_baked():
			break
	assert_true(j.encounters_node.is_baked(), "플레이어 둘레 길찾기 칸을 구웠다")
	game.menus.open_status(StatusWindow.TAB_MAP)
	await wait_frames(3)
	assert_eq(game.menus.status_window._map_view.field, j, "지도가 밀림을 보인다")
	game.menus.close_all()
	await wait_frames(2)
	assert_true(game.hud._area_label.text.begins_with("써디 정글"), "지역 이름: %s" % game.hud._area_label.text)


# --- 나침반 해골 ---

func test_skull_marker_points_to_beast_plaza() -> void:
	await _start(_doc([&"mire_maw", &"sphinx"] as Array[StringName], RegionDB.JUNGLE, "Supply_jungle_gate"))
	var j := game.jungle
	var m := j.boss_marker()
	assert_ne(m, Vector2.INF, "안 잡은 보스의 해골 표식")
	assert_lt(m.distance_to(JungleLayout.PLAZA), JungleLayout.PLAZA_RADIUS, "짐승왕의 광장을 가리킨다")
	await wait_frames(3)
	var skulls := 0
	for mk: Dictionary in game.hud._compass.markers:
		if mk.get("kind", &"") == &"boss":
			skulls += 1
			assert_true(String(mk.text).ends_with("m"), "거리(m)를 보인다")
	assert_eq(skulls, 1, "나침반에 해골 하나")
	# 쓰러뜨리면 사라진다.
	_kill_boss(j.arena.boss)
	await wait_frames(3)
	assert_true(GameState.boss_defeated(&"beast_kingdom"))
	assert_eq(j.boss_marker(), Vector2.INF, "잡았으면 해골이 없다")


# --- 보스 「동물의 왕-국」 ---

func _wake_boss() -> BeastKingArena:
	var arena := game.jungle.arena
	var p := game.player
	p.global_position = arena.center + Vector3(0, 0.5, 12.0)
	p.reset_physics_interpolation()
	for i in 300:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if arena.boss.minions_alive() > 0:
			break
	return arena


## 플레이어를 살려 둔 채 조건이 맞을 때까지(최대 frames) 기다린다.
func _hold_until(cond: Callable, frames: int) -> bool:
	for i in frames:
		if cond.call():
			return true
		await wait_physics_frames(1)
		game.player.stats.hp = game.player.stats.max_hp
	return bool(cond.call())


func _kill(e: Enemy) -> void:
	e._apply_damage(e.hp * 100.0 + 100.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)


func _kill_all(boss: BeastKingdom) -> void:
	for m in boss.minions.duplicate():
		if is_instance_valid(m) and m.is_alive():
			_kill(m)
	await wait_physics_frames(3)


## 방벽: 어떤 피해도 들어가지 않는다(총알·칼은 receive_hit, 화상·폭발은 _apply_damage).
func _assert_barrier(boss: BeastKingdom, label: String) -> void:
	assert_true(boss.guarded, "%s: 방벽" % label)
	var before := boss.hp
	var hit := boss.receive_hit(DamageInfo.create(500.0, DamageInfo.Kind.GUN, game.player), null)
	assert_null(hit, "%s: 맞지 않는다" % label)
	boss._apply_damage(500.0, DamageInfo.create(500.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)
	assert_eq(boss.hp, before, "%s: 피해 0" % label)
	assert_false(boss.heart_exposed(), "%s: 방벽 안에서는 심장이 드러나지 않는다" % label)
	assert_true(String(game.jungle.arena.boss_bar_state().hint).begins_with("백성의 방패"),
		"%s: 방벽 안내 — %s" % [label, game.jungle.arena.boss_bar_state().hint])


## 레벨 고정(사장님 결정: 처음 Lv 20, 지금 Lv 50): 왕과 왕이 부른 모든 것
func _assert_level20(boss: BeastKingdom, label: String) -> void:
	assert_eq(BeastKingdom.FIXED_LEVEL, 50)
	assert_eq(boss.data.level, BeastKingdom.FIXED_LEVEL, "왕은 Lv 50")
	for m in boss.alive_minions():
		assert_eq(m.data.level, 50, "%s: %s Lv 50" % [label, m.data.id])
		assert_true(m.display_label().contains("Lv 50"), "%s: 이름표 %s" % [label, m.display_label()])
		assert_true(m.summoned, "%s: 소환수 표시(경험치만)" % label)


func test_boss_summons_each_jungle_species_once() -> void:
	await _start(_doc([&"mire_maw", &"sphinx"] as Array[StringName], RegionDB.JUNGLE, "Supply_jungle_gate"))
	var arena := await _wake_boss()
	var boss := arena.boss
	assert_true(arena.fighting, "광장에 들어서면 깨어난다")
	await wait_frames(2)
	assert_true(game.hud._boss_bar.visible, "보스 체력바")
	assert_eq(boss.waves, 1, "왕국의 부름 한 번")
	assert_eq(boss.stage, BeastKingdom.Stage.SUBJECTS)
	var by_species := {}
	for m in boss.minions:
		by_species[m.data.id] = int(by_species.get(m.data.id, 0)) + 1
	assert_eq(by_species.size(), JungleSpecies.SUBJECTS.size(), "밀림의 종을 모두 부른다(%d종)" % by_species.size())
	assert_eq(JungleSpecies.SUBJECTS.size(), 8, "정글투숭이 + 7종")
	assert_false(JungleSpecies.SUBJECTS.has(JungleSpecies.GOBLIN), "정글 고블린은 야외 종이 아니다(3단계에만)")
	for id: StringName in JungleSpecies.SUBJECTS:
		var want := 2 if id == &"jungle_monkey" else 1
		assert_eq(int(by_species.get(id, 0)), want, "%s: 종류마다 하나(투숭이는 한 쌍)" % id)
	assert_eq(boss.minions.size(), 9)
	_assert_level20(boss, "1단계")
	# 약하게 부른다: Lv 50 체력의 60%로 꽉 찬 채 나온다(체력바가 처음부터 비어 보이지 않게).
	for m in boss.alive_minions():
		var src := GameDB.enemy(m.data.id)
		var want_hp := roundf(src.max_hp * EnemyLevel.hp_scale(src.level, BeastKingdom.FIXED_LEVEL) * BeastKingdom.SUMMON_HP_MULT)
		assert_near(m.data.max_hp, want_hp, 1.0, "%s: Lv 50 체력 × 60%%" % m.data.id)
		assert_near(m.hp, m.data.max_hp, 0.01, "%s: 꽉 찬 체력" % m.data.id)
		assert_eq(src.level < BeastKingdom.FIXED_LEVEL, m.data.max_hp > src.max_hp * BeastKingdom.SUMMON_HP_MULT,
			"%s: 레벨만큼 세진다" % m.data.id)
	assert_ne(GameDB.enemy(&"jungle_monkey").level, BeastKingdom.FIXED_LEVEL, "종의 데이터는 그대로다(불려 온 개체만 Lv 50)")
	# 투숭이 한 쌍은 서로 짝이다.
	var monkeys: Array[JungleMonkey] = []
	for m in boss.minions:
		if m is JungleMonkey:
			monkeys.append(m)
	assert_eq(monkeys[0].partner, monkeys[1], "소환된 투숭이 짝")
	assert_eq(monkeys[1].partner, monkeys[0])
	# 방벽(스핑크스와 같다): 부른 것이 남아 있으면 피해 0
	_assert_barrier(boss, "1단계")
	assert_true(arena.boss_bar_state().hint.contains("밀림의 생물"), "무엇을 잡아야 하는지 안내")
	# 소환수는 경험치만 준다(재료·은화·무기 없음).
	var silver := GameState.silver
	var items := GameState.inventory.duplicate()
	await _kill_all(boss)
	for n in runner.get_tree().root.find_children("*", "Pickup", true, false):
		var pk := n as Pickup
		assert_true(pk.kind != Pickup.Kind.SILVER and pk.kind != Pickup.Kind.MATERIAL, "소환수는 은화·재료를 떨어뜨리지 않는다")
	assert_eq(runner.get_tree().root.find_children("*", "WeaponPickup", true, false).size(), 0, "무기도 없다")
	assert_eq(GameState.silver, silver, "은화를 떨어뜨리지 않는다")
	assert_eq(GameState.inventory, items, "재료를 주지 않는다")
	# 다 쓰러뜨리면 방벽이 풀리고 왕국이 흔들려 심장이 드러난다. 이제 맞는다.
	assert_false(boss.guarded, "방벽이 풀렸다")
	assert_true(boss.heart_exposed(), "「왕국의 심장」이 드러났다")
	assert_true(String(arena.boss_bar_state().hint).contains("왕국의 심장"))
	var before := boss.hp
	boss._apply_damage(100.0, null, Hurtbox.Zone.NORMAL)
	assert_near(before - boss.hp, 100.0, 0.01, "방벽이 없으면 피해가 그대로 들어간다")
	# 싸움이 처음으로 돌아가면 소환수가 사라진다(플레이어가 광장을 떠났을 때처럼 멀리 옮겨 둔다).
	boss.summon_subjects()
	var kept := boss.minions.duplicate()
	assert_eq(kept.size(), 9)
	game.player.global_position = arena.center + Vector3(0, 0.5, BeastKingArena.LEAVE_RADIUS + 6.0)
	game.player.reset_physics_interpolation()
	arena.reset_fight()
	await wait_frames(3)
	for m in kept:
		assert_false(is_instance_valid(m) and not m.is_queued_for_deletion(), "소환수가 사라진다")
	assert_true(boss.dormant, "다시 잠든다")
	assert_false(boss.guarded)
	assert_eq(boss.phase, 1)


## 2단계 정예 다섯, 3단계 분신 셋 → 정글 고블린 열 → 그제야 본체를 칠 수 있다. 큰 한 방으로 단계를 건너뛰지 못한다.
func test_boss_phases_elites_clones_goblins() -> void:
	await _start(_doc([&"mire_maw", &"sphinx"] as Array[StringName], RegionDB.JUNGLE, "Supply_jungle_gate"))
	var arena := await _wake_boss()
	var boss := arena.boss
	await _kill_all(boss)
	assert_false(boss.guarded)
	# --- 2단계: 아주 큰 한 방도 65%에서 멈추고 곧바로 방벽이 올라간다.
	boss._apply_damage(boss.data.max_hp * 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)
	assert_eq(boss.phase, 2, "2단계")
	assert_true(boss.is_alive())
	assert_near(boss.health_ratio(), BeastKingdom.PHASE2_RATIO, 0.002, "65%에서 멈춘다(정예 단계를 건너뛰지 못한다)")
	assert_true(boss.guarded, "단계가 바뀌는 순간 방벽")
	assert_eq(boss.stage, BeastKingdom.Stage.ELITES)
	assert_true(await _hold_until(func() -> bool: return boss.waves >= 2, 900), "포효하며 정예 근위대를 부른다")
	var elites := boss.alive_minions()
	assert_eq(elites.size(), 5, "정예 다섯")
	var ids: Array[StringName] = []
	for m in elites:
		ids.append(m.data.id)
		assert_eq(m.data.threat_tier, EnemyData.ThreatTier.ELITE, "%s: 정예 등급" % m.data.id)
		assert_true(m.display_label().contains("정예"), "이름표에 정예: %s" % m.display_label())
		assert_true(JungleSpecies.SUBJECTS.has(m.data.id), "정글 종 가운데서 고른다")
	ids.sort()
	var want := BeastKingdom.ELITE_SQUAD.duplicate()
	want.sort()
	assert_eq(ids, want, "표범·철갑충·투숭이 한 쌍·왕부리새")
	for m in elites:
		if m is JungleMonkey:
			assert_not_null((m as JungleMonkey).partner, "정예 투숭이도 짝이다")
	var beetle: Enemy = null
	for m in elites:
		if m.data.id == &"rhino_beetle":
			beetle = m
	var src := GameDB.enemy(&"rhino_beetle")
	assert_near(beetle.data.max_hp, roundf(src.max_hp * EnemyLevel.hp_scale(src.level, BeastKingdom.FIXED_LEVEL) * EnemyLevel.ELITE_HP),
		1.0, "정예 철갑충: Lv 50 체력 × 정예 1.6")
	_assert_level20(boss, "2단계")
	_assert_barrier(boss, "2단계")
	assert_true(arena.boss_bar_state().hint.contains("정예 근위대"))
	await _kill_all(boss)
	assert_false(boss.guarded, "정예를 다 쓰러뜨리면 방벽이 풀린다")
	assert_true(boss.heart_exposed())
	# --- 3단계: 30%에서 멈추고 분신 셋
	boss._apply_damage(boss.data.max_hp * 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)
	assert_eq(boss.phase, 3, "3단계")
	assert_near(boss.health_ratio(), BeastKingdom.PHASE3_RATIO, 0.002, "30%에서 멈춘다")
	assert_eq(boss.stage, BeastKingdom.Stage.CLONES)
	assert_true(await _hold_until(func() -> bool: return boss.waves >= 3, 900), "분신을 만든다")
	var clones := boss.alive_minions()
	assert_eq(clones.size(), BeastKingdom.CLONE_COUNT, "분신 셋")
	for c in clones:
		assert_true(c is BeastKingClone, "분신")
		assert_eq(c.data.model_id, &"beast_kingdom_clone", "본체를 닮은 분신 모델")
		assert_lt(c.data.max_hp, boss.data.max_hp * 0.2, "분신은 체력이 낮다")
		assert_true(c.is_engaged(), "분신도 덤빈다")
	_assert_level20(boss, "분신")
	_assert_barrier(boss, "분신")
	assert_true(arena.boss_bar_state().hint.contains("분신"))
	# 분신을 다 쓰러뜨려도 방벽은 그대로이고, 왕이 정글 고블린 열을 부른다.
	await _kill_all(boss)
	assert_true(boss.guarded, "분신이 쓰러져도 아직 방벽")
	assert_eq(boss.stage, BeastKingdom.Stage.GOBLINS)
	_assert_barrier(boss, "고블린을 부르기 전")
	assert_true(await _hold_until(func() -> bool: return boss.waves >= 4, 900), "정글 고블린을 부른다")
	var goblins := boss.alive_minions()
	assert_eq(goblins.size(), BeastKingdom.GOBLIN_COUNT, "정글 고블린 열")
	for g in goblins:
		assert_true(g is JungleGoblin, "정글 고블린")
	_assert_level20(boss, "정글 고블린")
	_assert_barrier(boss, "정글 고블린")
	assert_true(arena.boss_bar_state().hint.contains("정글 고블린"))
	# 하나만 남아도 방벽은 그대로
	for g in goblins.slice(0, goblins.size() - 1):
		_kill(g)
	await wait_physics_frames(3)
	assert_eq(boss.minions_alive(), 1)
	_assert_barrier(boss, "고블린 하나 남음")
	await _kill_all(boss)
	# 고블린을 전부 잡아야 본체를 칠 수 있다.
	assert_false(boss.guarded, "고블린을 다 잡으면 방벽이 풀린다")
	assert_eq(boss.stage, BeastKingdom.Stage.NONE)
	var hit := boss.receive_hit(DamageInfo.create(40.0, DamageInfo.Kind.GUN, game.player), null)
	assert_not_null(hit, "본체가 맞는다")
	assert_gt(hit.damage, 0.0, "피해가 들어간다")
	boss._apply_damage(boss.hp + 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)
	await wait_physics_frames(3)
	assert_false(boss.is_alive(), "3단계에서는 쓰러뜨릴 수 있다")
	assert_true(GameState.boss_defeated(&"beast_kingdom"))


## 시험용: 싸움 중인 보스를 곧바로 쓰러뜨린다(마지막 단계·방벽 없이).
func _kill_boss(boss: BeastKingdom) -> void:
	boss.despawn_minions(false)
	boss.phase = 3
	boss.guarded = false
	boss.stage = BeastKingdom.Stage.NONE
	boss._apply_damage(boss.hp * 10.0 + 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)


func test_first_kill_rewards() -> void:
	await _start(_doc([&"mire_maw", &"sphinx"] as Array[StringName], RegionDB.JUNGLE, "Supply_jungle_gate"))
	var arena := await _wake_boss()
	_kill_boss(arena.boss)
	await wait_physics_frames(3)
	assert_true(GameState.boss_defeated(&"beast_kingdom"), "처치 기록")
	assert_true(GameState.titles.has(&"kingdom_breaker"), "칭호 「왕국을 무너뜨린 자」")
	assert_eq(TitleDB.title_name(&"kingdom_breaker"), "왕국을 무너뜨린 자")
	assert_eq(GameState.item_count(&"kingdom_core"), 1, "왕국의 핵")
	var stored := false
	for it in GameState.warehouse:
		if it.custom_name == "짐승왕의 송곳니":
			stored = true
	assert_true(stored, "유니크 대도가 창고로")
	assert_true(GameState.boss_loot_pending(&"beast_kingdom"), "바닥에 「만물의 포효」")
	var floor_item := JungleDrops.boss_first_kill(&"beast_kingdom")
	assert_eq(floor_item.custom_name, "만물의 포효")
	assert_true(floor_item.is_valid(), "실제 무기")
	assert_eq(WeaponDrops.boss_first_kill(&"beast_kingdom").custom_name, "만물의 포효", "무기 드롭 표에서도 찾는다")
	assert_true(WeaponDrops.sources_of(&"shotgun_logger").has(&"beast_kingdom"), "얻는 곳에 보스가 적힌다")
	# 다시 와도 보스는 없고 무기는 광장 가운데에 놓여 있다(바닥의 무기는 지역을 떠나면 치워진다: 게임에서는 Game의 자식).
	var loot_nodes := runner.get_tree().root.find_children("*", "WeaponPickup", true, false)
	assert_eq(loot_nodes.size(), 1, "쓰러진 자리에 무기 하나")
	for n in loot_nodes:
		n.queue_free()
	game.change_region(RegionDB.PYRAMID)
	await wait_physics_frames(6)
	game.change_region(RegionDB.JUNGLE)
	await wait_physics_frames(6)
	assert_false(game.jungle.arena.is_boss_alive(), "쓰러뜨린 보스는 다시 나타나지 않는다")
	var loot := 0
	for n in runner.get_tree().root.find_children("*", "WeaponPickup", true, false):
		if (n as WeaponPickup).boss_loot == &"beast_kingdom" and not n.is_queued_for_deletion():
			loot += 1
			var at := Vector2((n as Node3D).global_position.x, (n as Node3D).global_position.z)
			assert_lt(at.distance_to(JungleLayout.PLAZA), 3.0, "광장 가운데")
	assert_eq(loot, 1, "줍지 않은 무기가 광장에 있다")
