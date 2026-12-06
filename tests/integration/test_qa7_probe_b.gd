extends TestCase
## (임시 점검, 커밋하지 않음) 실제 정글·사막에서 공중에서 쓰러진 새의 전리품 높이

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_qa7b"

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_qa7b.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		n.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_qa7b.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _doc(region: StringName, checkpoint: String) -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "초록"
	for b in [&"mire_maw", &"sphinx"]:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(region), "state": GameState.to_dict(),
		"player": {}, "checkpoint": checkpoint, "time": 10.0}}
	GameState.reset_session()
	return doc


func _start(doc: Dictionary) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(6)


func _ground_y(world: RegionWorld, x: float, z: float) -> float:
	return world.ground_point(Vector2(x, z)).y


## 새를 (x, z) 위에서 쓰러뜨리고 전리품의 땅 위 높이를 모아 돌려준다.
func _kill_bird_at(world: RegionWorld, species: StringName, x: float, z: float, p: Player) -> Dictionary:
	var gy := _ground_y(world, x, z)
	var bird := EnemyBody.create(species)
	world.add_child(bird)
	bird.global_position = Vector3(x, gy + 6.0, z)
	bird.home_position = bird.global_position
	for i in 40:
		await wait_physics_frames(1)
	var air := bird.global_position
	var wp := bird._drop_weapon(WeaponItem.create(&"hand_axe"), air)
	var before := runner.get_tree().get_nodes_in_group(&"pickups").size()
	bird.receive_hit(DamageInfo.create(bird.hp * 5.0, DamageInfo.Kind.GUN, p), null)
	for i in 150:
		await wait_physics_frames(1)
	var worst := 0.0
	var count := 0
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		var pk := n as Node3D
		if pk.global_position.distance_to(air) < 5.0 or Vector2(pk.global_position.x, pk.global_position.z).distance_to(Vector2(air.x, air.z)) < 3.5:
			var g := _ground_y(world, pk.global_position.x, pk.global_position.z)
			worst = maxf(worst, pk.global_position.y - g)
			count += 1
	var wy := 0.0
	if wp and is_instance_valid(wp):
		wy = wp.global_position.y - _ground_y(world, wp.global_position.x, wp.global_position.z)
		worst = maxf(worst, wy)
	return {"air_y": air.y - gy, "worst": worst, "count": count, "weapon_above": wy}


func test_jungle_bird_loot_over_trees() -> void:
	await _start(_doc(RegionDB.JUNGLE, "Supply_jungle_gate"))
	var j := game.jungle
	var p := game.player
	await wait_physics_frames(20)
	# 관문 둘레의 나무 밑동 위에서 쓰러뜨린다.
	var origin := JungleLayout.GATE
	var rect := Rect2(origin - Vector2(70, 70), Vector2(140, 140))
	var obs := j.scatter.obstacles_in(rect)
	print("QA obstacles near gate: ", obs.size())
	var tested := 0
	var bad := 0
	var worst_all := 0.0
	for o in obs:
		if tested >= 6:
			break
		var v := o as Vector4
		if v.w > 1.5:
			continue
		var r := await _kill_bird_at(j, &"great_beak", v.x, v.z, p)
		tested += 1
		worst_all = maxf(worst_all, float(r.worst))
		if float(r.worst) > 0.7:
			bad += 1
		print("QA beak above trunk (%.1f, %.1f) r=%.2f : bird air height=%.1f loot worst above ground=%.2f weapon=%.2f n=%d" % [v.x, v.z, v.w, r.air_y, r.worst, r.weapon_above, r.count])
	# 빈 땅 위에서(대조)
	for off in [Vector2(3, 3)]:
		var pt := origin + Vector2(-20, 10)
		var r2 := await _kill_bird_at(j, &"great_beak", pt.x, pt.y, p)
		print("QA beak above bare ground: air=%.1f worst=%.2f weapon=%.2f n=%d" % [r2.air_y, r2.worst, r2.weapon_above, r2.count])
	assert_eq(bad, 0, "나무 위에서 쓰러진 새의 전리품이 공중(나무 꼭대기 충돌체)에 놓였다: %d/%d (최고 %.1fm)" % [bad, tested, worst_all])


func _scan_region(doc: Dictionary, world_of: Callable, species: StringName, center: Vector2, radius: float, n: int) -> void:
	await _start(doc)
	var world: RegionWorld = world_of.call(game)
	var p := game.player
	await wait_physics_frames(20)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var bad := 0
	var worst_all := 0.0
	var space := world.get_world_3d().direct_space_state
	for i in n:
		var pt := center + Vector2(rng.randf_range(-radius, radius), rng.randf_range(-radius, radius))
		# 그 자리의 첫 충돌면이 지형보다 높으면(건물·나무 윗면) 후보로 센다
		var gy := _ground_y(world, pt.x, pt.y)
		var q := PhysicsRayQueryParameters3D.create(Vector3(pt.x, gy + 60.0, pt.y), Vector3(pt.x, gy - 5.0, pt.y), CombatLayers.WORLD)
		var hit := space.intersect_ray(q)
		var top: float = (float(hit.position.y) - gy) if not hit.is_empty() else 0.0
		var r := await _kill_bird_at(world, species, pt.x, pt.y, p)
		worst_all = maxf(worst_all, float(r.worst))
		if float(r.worst) > 0.7:
			bad += 1
		print("QA %s spot %d (%.0f,%.0f) first_surface_above_ground=%.2f bird_air=%.1f loot_worst=%.2f" % [species, i, pt.x, pt.y, top, r.air_y, r.worst])
	print("QA %s summary: %d/%d spots with floating loot, worst %.2f m" % [species, bad, n, worst_all])
	assert_eq(bad, 0, "%s: 공중에 뜬 전리품 %d/%d (최고 %.1fm)" % [species, bad, n, worst_all])


func test_desert_bird_loot_scan() -> void:
	var doc := _doc(RegionDB.SEDIA, "Supply_sedia_gate")
	await _scan_region(doc, func(g: Game) -> RegionWorld: return g.desert, &"dune_vulture", DesertLayout.SPHINX_REST, 120.0, 25)


func test_field_bird_loot_scan() -> void:
	var doc := _doc(RegionDB.PERCY, "")
	await _scan_region(doc, func(g: Game) -> RegionWorld: return g.field, &"gloom_owl", Vector2(0, 0), 120.0, 25)


func test_jungle_bird_loot_scan() -> void:
	var doc := _doc(RegionDB.JUNGLE, "Supply_jungle_gate")
	await _scan_region(doc, func(g: Game) -> RegionWorld: return g.jungle, &"great_beak", JungleLayout.GATE + Vector2(-60, 40), 110.0, 40)
