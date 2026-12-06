extends TestCase
## 넓이 8배로 넓힌 두 지역(퍼시 외곽권 1,440m, 세디아 896m): 크기와 배치, 반쪽 크기 함수, 무리를 가까이에서만 만들기,
## 나무 구역 스트리밍, 새 장소와 비콘, 예전 저장(작은 지도)의 위치·지도 옮기기.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_wide"
## 0.5까지의 지도 한 변(m)
const OLD_FIELD_SIDE := 512.0
const OLD_DESERT_SIDE := 320.0

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_wide.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	GameState.reset_session()


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_wide.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(doc := {}) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)


## 늪턱 구렁을 쓰러뜨린 캐릭터(세디아로 갈 수 있다)
func _defeated_doc() -> Dictionary:
	GameState.reset_session()
	GameState.record_boss(&"mire_maw", "seen")
	GameState.record_boss(&"mire_maw", "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "state": GameState.to_dict(),
		"player": {}, "checkpoint": "Supply_maw", "time": 10.0, "layout": RegionDB.LAYOUT_VERSION}}
	GameState.reset_session()
	return doc


func test_regions_are_eight_times_wider() -> void:
	var field_ratio := pow(FieldLayout.HALF_SIZE * 2.0 / OLD_FIELD_SIDE, 2.0)
	var desert_ratio := pow(DesertLayout.HALF_SIZE * 2.0 / OLD_DESERT_SIDE, 2.0)
	assert_gt(field_ratio, 7.5, "퍼시 외곽권 넓이 %.2f배" % field_ratio)
	assert_lt(field_ratio, 8.5)
	assert_gt(desert_ratio, 7.5, "세디아 넓이 %.2f배" % desert_ratio)
	assert_lt(desert_ratio, 8.5)
	# 장소 사이 거리는 배율만큼 늘고, 마을 크기는 그대로다.
	var old_drop_to_town := Vector2(-182, 28).distance_to(Vector2(150, 136))
	assert_near(FieldLayout.DROP_SITE.distance_to(FieldLayout.TOWN_CENTER), old_drop_to_town * FieldLayout.SCALE, 0.5)
	assert_eq(FieldLayout.TOWN_RADIUS, 46.0, "마을 크기는 그대로")
	assert_eq(FieldLayout.TOWN_GATE, FieldLayout.TOWN_CENTER + Vector2(-46, 0), "정문은 마을 가장자리")
	assert_lt(DesertLayout.SPHINX_REST.distance_to(DesertLayout.SPHINX_CENTER), 60.0, "보스전 직전 거점은 뜰 바로 앞")
	# 모든 주요 장소는 가장자리 산 안쪽에 있다.
	for id: StringName in FieldWorld.AREAS:
		var p := FieldLayout.place(id)
		if p == Vector2.INF:
			continue
		assert_lt(maxf(absf(p.x), absf(p.y)), FieldLayout.HALF_SIZE - FieldLayout.EDGE_BAND * 0.5, "%s는 지도 안쪽" % id)
	assert_eq(RegionDB.half_extent(RegionDB.PERCY), FieldLayout.HALF_SIZE)
	assert_eq(RegionDB.half_extent(RegionDB.SEDIA), DesertLayout.HALF_SIZE)


func test_generated_encounters_use_existing_species_and_stay_inside() -> void:
	var layout := FieldLayout.new()
	var specs := layout.encounter_specs()
	var generated := layout.generated_encounters()
	assert_gt(specs.size(), FieldLayout.ENCOUNTERS.size() * 4, "넓이에 맞게 무리가 늘었다: %d" % specs.size())
	for spec: Array in specs:
		var p := Vector2(float(spec[0]), float(spec[1]))
		assert_lt(maxf(absf(p.x), absf(p.y)), FieldLayout.HALF_SIZE, "지도 안")
		assert_false(layout.in_town(p, 20.0), "마을 안에는 없다")
		for m: Array in spec[2]:
			assert_not_null(GameDB.enemy(StringName(m[0])), "있는 종: %s" % m[0])
	# 희귀 종은 손으로 둔 자리에만 산다.
	for spec: Array in generated:
		for m: Array in spec[2]:
			var data := GameDB.enemy(StringName(m[0]))
			assert_ne(data.threat_tier, EnemyData.ThreatTier.RARE, "만든 무리에 희귀 종(%s)이 없다" % m[0])
	# 시작 지점에서 멀수록 위험하다: 먼 무리의 평균 레벨이 가까운 무리보다 높다.
	var near_lv := [0.0, 0]
	var far_lv := [0.0, 0]
	for spec: Array in specs:
		var d := Vector2(float(spec[0]), float(spec[1])).distance_to(FieldLayout.DROP_SITE)
		var lv := 0.0
		for m: Array in spec[2]:
			lv = maxf(lv, float(GameDB.enemy(StringName(m[0])).level))
		var bucket: Array = near_lv if d < 400.0 else (far_lv if d > 800.0 else [])
		if not bucket.is_empty():
			bucket[0] += lv
			bucket[1] += 1
	assert_gt(far_lv[0] / far_lv[1], near_lv[0] / near_lv[1], "멀수록 위험하다")
	var desert := DesertLayout.new()
	var dspecs := desert.encounter_specs()
	assert_gt(dspecs.size(), DesertLayout.ENCOUNTERS.size() * 4, "세디아 무리: %d" % dspecs.size())
	for spec: Array in dspecs:
		for m: Array in spec[2]:
			assert_not_null(GameDB.enemy(StringName(m[0])), "있는 종: %s" % m[0])


func test_half_extent_and_unit_coordinates() -> void:
	await _start()
	var f := game.field
	assert_eq(f.half_extent(), FieldLayout.HALF_SIZE, "지역 반쪽 크기")
	assert_eq(f.map_half_size(), f.half_extent())
	var p := Vector2(320.0, -180.0)
	assert_true(f.from_unit(f.to_unit(p)).is_equal_approx(p), "비율 좌표 왕복")
	assert_true(f.from_unit(Vector2(1, -1)).is_equal_approx(Vector2(FieldLayout.HALF_SIZE, -FieldLayout.HALF_SIZE)))


func test_groups_spawn_near_player_and_far_ones_are_released() -> void:
	await _start()
	var enc := game.field.encounters_node
	await wait_physics_frames(10)
	var p := game.player.global_position
	var spawned := 0
	for g in enc.groups:
		if g.spawned:
			spawned += 1
			assert_lt(Vector2(g.global_position.x - p.x, g.global_position.z - p.z).length(), RegionEncounters.DESPAWN_DISTANCE,
				"만든 무리는 플레이어 둘레에 있다")
	assert_gt(spawned, 0, "시작 지점 둘레에 무리가 있다")
	assert_lt(spawned, enc.groups.size() / 3, "지도 전체의 무리를 한꺼번에 만들지 않는다(%d/%d)" % [spawned, enc.groups.size()])
	# 멀리 순간이동하면 그 둘레의 무리가 생기고, 다치지 않은 예전 둘레의 무리는 치운다.
	var before: Array[EncounterGroup] = []
	for g in enc.groups:
		if g.spawned:
			before.append(g)
	var dest := FieldLayout.STONE_HILLS + Vector2(-40, 60)
	game.player.global_position = game.field.terrain.point_at(dest) + Vector3.UP * 0.2
	game.player.reset_physics_interpolation()
	# 바로 곁은 곧바로, 나머지는 한 프레임에 한 무리씩 생긴다.
	await wait_physics_frames(3)
	for g in enc.groups:
		if Vector2(g.global_position.x, g.global_position.z).distance_to(dest) < RegionEncounters.IMMEDIATE_DISTANCE - 5.0:
			assert_true(g.spawned, "순간이동하면 바로 곁의 무리는 곧바로 생긴다")
	await wait_physics_frames(90)
	var near_new := 0
	for g in enc.groups:
		var d := Vector2(g.global_position.x, g.global_position.z).distance_to(dest)
		if d < RegionEncounters.SPAWN_DISTANCE - 5.0:
			assert_true(g.spawned, "새 자리 둘레 무리가 생긴다")
			near_new += 1
	assert_gt(near_new, 0)
	for g in before:
		assert_false(g.spawned, "멀어진 무리는 치운다")


func test_cleared_group_stays_cleared_until_rest() -> void:
	await _start()
	var enc := game.field.encounters_node
	await wait_physics_frames(6)
	var g: EncounterGroup = null
	for x in enc.groups:
		if x.spawned and x.alive_count() > 0:
			g = x
			break
	assert_not_null(g)
	for e in g.members:
		if is_instance_valid(e) and e.is_alive():
			e._hurtboxes[0].hit(DamageInfo.create(99999.0, DamageInfo.Kind.MELEE, game.player))
	await wait_physics_frames(3)
	assert_eq(g.alive_count(), 0, "전멸")
	# 멀리 갔다 와도(시간이 지나지 않았으면) 다시 나타나지 않는다.
	var start := game.player.global_position
	game.player.global_position = game.field.terrain.point_at(FieldLayout.CAMP) + Vector3.UP * 0.2
	game.player.reset_physics_interpolation()
	await wait_physics_frames(4)
	game.player.global_position = start
	game.player.reset_physics_interpolation()
	await wait_physics_frames(4)
	assert_eq(g.alive_count(), 0, "멀리 갔다 와도 전멸한 무리는 그대로")
	game.field.reset_all_encounters()
	await wait_physics_frames(3)
	assert_gt(g.alive_count(), 0, "휴식하면 다시 나타난다")


func test_trees_stream_around_player_with_colliders() -> void:
	await _start()
	var s := game.field.scatter
	await wait_physics_frames(3)
	var c := s.streamed_counts()
	assert_gt(c.x, 0, "가까운 나무 구역")
	assert_gt(c.y, c.x, "먼 나무 구역은 더 넓게")
	assert_gt(s.tree_positions.size(), 15000, "넓어진 땅의 숲: %d그루" % s.tree_positions.size())
	# 나무 밑동 충돌체: 아무 나무 옆에서 옆으로 쏜 광선이 맞는다.
	var t := s.tree_positions[0]
	for cand in s.tree_positions:
		if game.field.terrain.normal_at(cand.x, cand.z).y > 0.97:
			t = cand
			break
	var space := game.field.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(t + Vector3(3.0, 1.2, 0.0), t + Vector3(-3.0, 1.2, 0.0), CombatLayers.WORLD)
	var hit := space.intersect_ray(q)
	assert_false(hit.is_empty(), "나무 밑동에 부딪힌다")
	if not hit.is_empty():
		assert_eq(hit.collider, s, "충돌체는 물리 서버에 직접 넣었다(산포 노드가 주인)")
	assert_false(s.obstacles_in(Rect2(t.x - 5.0, t.z - 5.0, 10.0, 10.0)).is_empty(), "내비게이션 장애물")
	# 순간이동하면 새 자리 둘레가 곧바로 채워지고 먼 구역은 치운다.
	game.player.global_position = game.field.terrain.point_at(FieldLayout.REED_LAKE + Vector2(-80, -60)) + Vector3.UP * 0.2
	game.player.reset_physics_interpolation()
	game.field.fill_surroundings()
	await wait_frames(2)
	var c2 := s.streamed_counts()
	assert_gt(c2.x, 0)
	assert_lt(c2.y, 200, "먼 모델 구역은 둘레에만 있다")


func test_new_places_beacons_and_areas() -> void:
	await _start()
	var f := game.field
	for id: StringName in FieldLayout.BEACONS:
		var sp := f.supply_point_by_name("Supply_%s" % id)
		assert_not_null(sp, "비콘 %s" % id)
		if sp:
			var ground := f.terrain.height_at(sp.global_position.x, sp.global_position.z)
			assert_near(sp.global_position.y, ground, 0.3, "%s 비콘은 땅 위에" % id)
	assert_gt(f.supply_points.size(), 8, "거점이 넓이에 맞게 늘었다")
	assert_eq(f.area_at(FieldLayout.STONE_HILLS), &"stone_hills")
	assert_eq(f.area_at(FieldLayout.REED_LAKE), &"reed_lake")
	assert_eq(f.area_at(FieldLayout.WIND_HILL), &"wind_hill")
	assert_eq(f.area_at(FieldLayout.GOBLIN_CAMP), &"goblin_camp")
	assert_lt(f.terrain.height_at(FieldLayout.REED_LAKE.x, FieldLayout.REED_LAKE.y), FieldLayout.WATER_LEVEL, "갈대 호수에 물이 있다")
	for p: Array in FieldLayout.PONDS:
		var c: Vector2 = p[0]
		assert_lt(f.terrain.height_at(c.x, c.y), FieldLayout.WATER_LEVEL, "작은 연못 %s" % str(c))
	# 길은 물에 잠기지 않는다(다리 구간 제외).
	for line: Array[Vector2] in f.layout.path_lines():
		for i in range(0, line.size(), 4):
			var q := line[i]
			if q.distance_to(FieldLayout.BRIDGE) < 25.0 or f.layout.in_town(q):
				continue
			assert_gt(f.terrain.height_at(q.x, q.y), FieldLayout.WATER_LEVEL, "길 %s는 물 위" % str(q))
	# 의뢰 목표도 새 좌표를 따른다.
	var step: Dictionary = QuestDB.steps(&"mire_maw_hunt")[1]
	assert_eq(step.hint, FieldLayout.MAW_CENTER)


func test_legacy_save_starts_at_nearest_beacon_with_scaled_map() -> void:
	# 0.5 저장처럼: 배치 판 표시가 없고, 지도는 64×64 칸, 위치는 작은 지도의 좌표(북쪽 야영지 옆)
	GameState.reset_session()
	var state := GameState.to_dict()
	state.erase("map_grid")
	var old := PackedByteArray()
	old.resize(64 * 64)
	var old_camp := Vector2(46, -138)
	var cell := Vector2i(int((old_camp.x + 256.0) / 8.0), int((old_camp.y + 256.0) / 8.0))
	old[cell.y * 64 + cell.x] = 1
	state["map"] = GameState._pack_bits(old)
	var doc := {"version": 1, "game": {"mode": "field", "state": state, "player": {"pos": [old_camp.x + 3.0, 9.0, old_camp.y + 2.0],
		"yaw": 0.0}, "checkpoint": "Supply_camp", "time": 12.0}}
	await _start(doc)
	await wait_physics_frames(4)
	var camp := game.field.supply_point_by_name("Supply_camp")
	assert_lt(game.player.global_position.distance_to(camp.respawn_transform().origin), 1.5, "가장 가까운 거점(북쪽 야영지)에서 시작")
	assert_true(GameState.is_map_revealed(FieldLayout.CAMP), "예전에 드러난 곳은 넓어진 자리에서도 드러나 있다")
	assert_false(GameState.is_map_revealed(FieldLayout.REED_LAKE), "가 보지 않은 곳은 가려져 있다")
	# 새로 저장하면 판 표시와 새 지도 칸이 남는다.
	var saved := game.collect_save()
	assert_eq(int(saved.layout), RegionDB.LAYOUT_VERSION)
	assert_eq(int(saved.state.map_grid), GameState.MAP_CELLS)


func test_map_ratio_counts_only_region_cells() -> void:
	GameState.reset_session()
	GameState.enter_region(RegionDB.SEDIA)
	var half := DesertLayout.HALF_SIZE
	var step := 6.0
	var y := -half + 3.0
	while y < half:
		var x := -half + 3.0
		while x < half:
			GameState.reveal_map(Vector2(x, y), 8.0)
			x += step
		y += step
	assert_gt(GameState.map_explored_ratio(), 0.97, "세디아를 다 돌면 100%%에 가깝다")
	GameState.enter_region(RegionDB.PERCY)


func test_sedia_is_wide_with_oasis_and_beacons() -> void:
	await _start(_defeated_doc())
	game.change_region(RegionDB.SEDIA)
	await wait_physics_frames(6)
	var d := game.desert
	assert_not_null(d)
	assert_eq(d.half_extent(), DesertLayout.HALF_SIZE)
	for id: StringName in DesertLayout.BEACONS:
		assert_not_null(d.supply_point_by_name("Supply_%s" % id), "비콘 %s" % id)
	assert_lt(d.terrain.height_at(DesertLayout.OASIS.x, DesertLayout.OASIS.y), DesertLayout.OASIS_WATER, "푸른 샘에 물이 고였다")
	assert_eq(d.area_at(DesertLayout.OASIS), &"oasis")
	assert_eq(d.area_at(DesertLayout.BONE_VALLEY), &"bone_valley")
	var enc := d.encounters_node
	assert_gt(enc.groups.size(), DesertLayout.ENCOUNTERS.size() * 4)
	assert_lt(enc.spawned_count(), enc.groups.size() / 3, "가까운 무리만 만든다")
	assert_eq(d.map_texture().get_width(), DesertTerrain.CELLS)
