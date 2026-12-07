extends TestCase
## 벽 끼임과 무적(사장님이 0.7.0에서 찾은 버그: "피라미드나 나무에 붙어서 도약 하면 벽에 끼고 무적모드 되고").
## 원인: 적은 플레이어와 부딪치지 않고 플레이어만 적과 부딪친다. 등 뒤에 적 몸통이 붙거나 겹친 채 벽·나무 쪽으로
## 「습격 도약」을 쓰면 물리 엔진이 적과 벽 사이에 낀 몸을 벽 속으로 0.3~0.5m 밀어 넣었고, 멈춘 뒤에는 꺼내 주지 않았다.
## 몸(가슴)이 벽 속에 들어가면 적의 공격은 벽에 막혀(기획서 §8.7 벽 너머 공격 금지) 맞지 않았다.
## - 도약·회피로 벽·나무에 부딪쳐도 몸이 벽 속으로 들어가지 않는다(등 뒤에 적이 붙어 있어도).
## - 겹쳐 들어온 적이 몸을 벽 속으로 밀어 넣지 못한다.
## - 어떤 이유로든 벽 속·땅(높이 지도) 밑에 끼면 가까운 빈자리로 빠져나온다.
## - 도약·회피의 무적은 정해진 시간 뒤 반드시 끝난다(미끄러지다 도약해도).

const DUMMY := preload("res://src/enemies/training_dummy.tscn")
const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_wall_clip"
## 벽 면(z = WALL_FACE)에 붙어 선 플레이어의 z
const WALL_FACE := -1.0
const AGAINST_WALL := WALL_FACE + Player.RADIUS + 0.01

var world: TestWorld
var game: Game
var _prev_dir := ""


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_wall_clip.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	world = TestWorld.create(runner, 120.0)


func after_each() -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	if is_instance_valid(game):
		game.queue_free()
	await wait_frames(2)
	TimeFx.reset()
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_wall_clip.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


## 스킬을 슬롯 2(인덱스 1)에 넣고 공명을 채워 쓴다.
func _cast(p: Player, id: StringName) -> bool:
	GameState.unlock_skill(id)
	GameState.assign_skill(id, 1)
	p.stats.add_resonance(100.0)
	p.skills.reset_cooldowns()
	return p.skills.cast_slot(1)


func _cylinder(parent: Node, axis_bottom: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	body.global_position = axis_bottom + Vector3(0, height * 0.5 - 0.2, 0)


## 플레이어 몸 축과 나무 축 사이의 수평 거리
static func _axis_gap(p: Player, axis: Vector3) -> float:
	return Vector2(p.global_position.x - axis.x, p.global_position.z - axis.z).length()


# --- 벽 속으로 들어가지 않는다 ---

func test_leap_into_wall_with_enemy_behind_stays_outside() -> void:
	# 피라미드 계단처럼 두꺼운 벽(면은 z = -1)
	world.add_box(Vector3(0, 3, -3.0), Vector3(8, 6, 4.0))
	for gap: float in [0.3, 0.5, 0.72]:
		var p := world.spawn_player(Vector3(0, 0.02, AGAINST_WALL), 0.0)
		# 등 뒤에 붙은(겹친) 적 몸통
		var dm := world.spawn(DUMMY, Vector3(0, 0, AGAINST_WALL + gap), 0.0)
		await wait_physics_frames(3)
		var deepest := 0.0
		for leap in 2:
			# 적은 계속 등에 붙어 따라온다.
			dm.global_position = Vector3(p.global_position.x, 0, p.global_position.z + gap)
			assert_true(_cast(p, &"ambush_leap"), "벽을 보고 도약")
			for i in 40:
				await wait_physics_frames(1)
				deepest = maxf(deepest, (WALL_FACE + Player.RADIUS) - p.global_position.z)
		assert_lt(deepest, Player.EMBED_TOLERANCE,
			"등 뒤 적과 %.2fm: 도약해도 몸이 벽 속으로 들어가지 않는다(가장 깊이 %.2fm)" % [gap, deepest])
		assert_false(p.is_embedded_in_world(), "끝나고도 벽 밖에 서 있다")
		# 무적이 아니다: 옆에서 노리는 적의 눈에 가슴이 보인다.
		var eye := Vector3(1.4, 1.2, p.global_position.z - 0.1)
		assert_true(CombatQuery.has_line_of_sight(p.get_world_3d(), eye, p.get_chest_position()), "적의 공격이 벽에 막히지 않는다")
		p.queue_free()
		dm.queue_free()
		await wait_physics_frames(2)


func test_leap_into_tree_trunks_with_enemy_behind_stays_outside() -> void:
	# 야자(0.2·0.3), 1지역·정글 나무(0.34), 정글 큰 나무(0.75) 밑동. 정글 밑동은 6m 원기둥.
	var x := 0.0
	for r: float in [0.2, 0.3, 0.34, 0.75]:
		x += 12.0
		var axis := Vector3(x, 0, WALL_FACE - r)
		_cylinder(world.root, axis, r, JungleScatter.TRUNK_HEIGHT)
		var p := world.spawn_player(Vector3(x, 0.02, AGAINST_WALL), 0.0)
		var dm := world.spawn(DUMMY, Vector3(x, 0, AGAINST_WALL + 0.45), 0.0)
		await wait_physics_frames(3)
		var closest := 99.0
		var hidden := 0
		for leap in 2:
			dm.global_position = Vector3(p.global_position.x, 0, p.global_position.z + 0.45)
			assert_true(_cast(p, &"ambush_leap"), "밑동을 보고 도약")
			for i in 40:
				await wait_physics_frames(1)
				closest = minf(closest, _axis_gap(p, axis))
				# 등 뒤 적의 눈에서 가슴이 밑동에 가려지면 그 적의 공격은 맞지 않는다(무적).
				if not CombatQuery.has_line_of_sight(p.get_world_3d(), dm.global_position + Vector3.UP * dm.eye_height,
						p.get_chest_position()):
					hidden += 1
		assert_gt(closest, r + Player.RADIUS - Player.EMBED_TOLERANCE,
			"반지름 %.2f 밑동: 몸이 밑동 속으로 들어가지 않는다(축과 가장 가까이 %.2fm)" % [r, closest])
		assert_eq(hidden, 0, "반지름 %.2f 밑동: 가슴이 밑동 속에 숨지 않는다(무적 아님)" % r)
		assert_false(p.is_embedded_in_world())
		p.queue_free()
		dm.queue_free()
		await wait_physics_frames(2)


func test_dodge_into_wall_with_enemy_behind_stays_outside() -> void:
	world.add_box(Vector3(0, 3, -3.0), Vector3(8, 6, 4.0))
	var p := world.spawn_player(Vector3(0, 0.02, AGAINST_WALL), 0.0)
	var dm := world.spawn(DUMMY, Vector3(0, 0, AGAINST_WALL + 0.4), 0.0)
	await wait_physics_frames(3)
	var deepest := 0.0
	Input.action_press(&"move_forward")
	for dodge in 3:
		dm.global_position = Vector3(p.global_position.x, 0, p.global_position.z + 0.4)
		await wait_physics_frames(2)
		p.stats.stamina = p.stats.max_stamina
		assert_true(p.try_dodge(), "벽 쪽으로 회피")
		for i in 40:
			await wait_physics_frames(1)
			deepest = maxf(deepest, (WALL_FACE + Player.RADIUS) - p.global_position.z)
	Input.action_release(&"move_forward")
	assert_lt(deepest, Player.EMBED_TOLERANCE, "회피도 벽 속으로 들어가지 않는다(가장 깊이 %.2fm)" % deepest)


func test_enemy_body_walking_into_player_cannot_push_into_wall() -> void:
	world.add_box(Vector3(0, 3, -3.0), Vector3(8, 6, 4.0))
	var p := world.spawn_player(Vector3(0, 0.02, AGAINST_WALL), 0.0)
	var dm := world.spawn(DUMMY, Vector3(0, 0, AGAINST_WALL + 1.2), 0.0)
	await wait_physics_frames(3)
	var deepest := 0.0
	# 적은 플레이어와 부딪치지 않으므로 몸을 그대로 밀고 들어온다(달려드는 늑대·돌진하는 멧돼지).
	for i in 30:
		dm.global_position.z = maxf(dm.global_position.z - 0.06, AGAINST_WALL + 0.05)
		await wait_physics_frames(1)
		deepest = maxf(deepest, (WALL_FACE + Player.RADIUS) - p.global_position.z)
	for i in 30:
		await wait_physics_frames(1)
		deepest = maxf(deepest, (WALL_FACE + Player.RADIUS) - p.global_position.z)
	assert_lt(deepest, Player.EMBED_TOLERANCE, "겹쳐 든 적이 몸을 벽 속으로 밀어 넣지 못한다(가장 깊이 %.2fm)" % deepest)
	# 겹친 적과 부딪치지 않을 뿐, 떨어진 적과는 그대로 부딪친다.
	dm.global_position = Vector3(0, 0, AGAINST_WALL + 3.0)
	await wait_physics_frames(3)
	p.yaw = PI
	Input.action_press(&"move_forward")
	await wait_seconds(1.0)
	Input.action_release(&"move_forward")
	assert_lt(p.global_position.z, dm.global_position.z - 0.5, "떨어져 있던 적 몸통은 여전히 길을 막는다")


# --- 끼면 빠져나온다 ---

func test_gate_closing_on_player_pushes_out_to_free_spot() -> void:
	# 문틀에 선 채 철창(두께 0.35 상자)이 내려와 몸과 겹쳤다. 가만히 있어도 빠져나와야 한다.
	world.add_box(Vector3(-3.0, 2.0, 0), Vector3(4.0, 4.0, 1.4))
	world.add_box(Vector3(3.0, 2.0, 0), Vector3(4.0, 4.0, 1.4))
	var p := world.spawn_player(Vector3(0, 0.02, 0.08), 0.0)
	var freed: Array = []
	p.unstuck.connect(func(from: Vector3, to: Vector3) -> void: freed.append([from, to]))
	await wait_physics_frames(5)
	var gate := world.add_box(Vector3(0, 2.0, 0), Vector3(2.0, 4.0, 0.35))
	assert_not_null(gate)
	await wait_physics_frames(12)
	assert_false(p.is_embedded_in_world(), "철창 속에 끼어 있지 않다")
	assert_gt(p.global_position.z, 0.17 + Player.RADIUS - Player.EMBED_TOLERANCE, "몸이 더 들어가 있던 쪽(+z)으로 나온다")
	assert_lt(p.global_position.distance_to(Vector3(0, 0, 0.08)), 1.5, "가까운 빈자리")


func test_buried_under_terrain_escapes_and_can_be_hit() -> void:
	# 피라미드 밑단처럼 모래(높이 지도) 밑에 묻힌 계단 위에 빠졌다: 적의 눈에서 가슴이 땅에 가려 무적이 되던 자리.
	var body := StaticBody3D.new()
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	var hm := HeightMapShape3D.new()
	hm.map_width = 21
	hm.map_depth = 21
	var data := PackedFloat32Array()
	data.resize(21 * 21)
	data.fill(2.4)
	hm.map_data = data
	var cs := CollisionShape3D.new()
	cs.shape = hm
	body.add_child(cs)
	world.root.add_child(body)
	body.global_position = Vector3(40, 0, 0)
	var p := world.spawn_player(Vector3(40, 0.02, 0), 0.0)
	var freed: Array = []
	p.unstuck.connect(func(from: Vector3, to: Vector3) -> void: freed.append([from, to]))
	await wait_physics_frames(10)
	assert_false(p.is_under_terrain(), "땅 밑에 머물지 않는다")
	assert_gt(p.global_position.y, 2.3, "땅 위로 올라왔다")
	assert_eq(freed.size(), 1, "한 번 꺼냈다")
	var eye := Vector3(43, 3.6, 0)
	assert_true(CombatQuery.has_line_of_sight(p.get_world_3d(), eye, p.get_chest_position()), "적의 공격이 땅에 막히지 않는다")


func test_falling_out_of_world_returns_to_last_safe_spot() -> void:
	# 땅 밑·세계 가장자리 밖으로 빠져 발밑에 아무것도 없이 떨어지면(1지역 가장자리 산을 벽 차기로 넘었을 때 등)
	# 끝없이 떨어지지 않고 마지막으로 서 있던 자리로 돌아온다.
	var p := world.spawn_player(Vector3(58.5, 0.02, 0), 0.0)
	var freed: Array = []
	p.unstuck.connect(func(from: Vector3, to: Vector3) -> void: freed.append([from, to]))
	await wait_physics_frames(5)
	p.yaw = -PI * 0.5
	Input.action_press(&"move_forward")
	await wait_seconds(0.4)
	Input.action_release(&"move_forward")
	await wait_seconds(2.0)
	assert_eq(freed.size(), 1, "한 번 되돌렸다(모서리에 걸친 자리로 되돌려 다시 떨어지지 않는다)")
	assert_gt(p.global_position.y, -0.5, "떨어지지 않고 땅 위에 있다")
	assert_lt(p.global_position.x, 60.0, "바닥 가장자리 안쪽")
	assert_true(p.is_on_floor())


# --- 무적은 정해진 시간 뒤 끝난다 ---

func test_leap_iframes_end_on_time_even_when_blocked_or_sliding() -> void:
	world.add_box(Vector3(0, 3, -3.0), Vector3(8, 6, 4.0))
	var p := world.spawn_player(Vector3(0, 0.02, AGAINST_WALL), 0.0)
	var dm := world.spawn(DUMMY, Vector3(0, 0, AGAINST_WALL + 0.45), 0.0)
	await wait_physics_frames(3)
	var leap: SkillData = GameDB.skill(&"ambush_leap")
	assert_true(_cast(p, &"ambush_leap"))
	await wait_physics_frames(2)
	assert_true(p.is_invulnerable(), "도약 중에는 무적")
	await wait_seconds(leap.duration + 0.08 + 0.05)
	assert_false(p.is_invulnerable(), "벽에 막혀도 무적은 정해진 시간 뒤 끝난다")
	assert_false(p.is_in_forced_motion())
	var hit := p.receive_enemy_attack(DamageInfo.create(10.0, DamageInfo.Kind.ENEMY_MELEE, dm))
	assert_false(hit.evaded, "끝난 뒤에는 맞는다")
	dm.queue_free()
	# 미끄러지다 도약: 예전에는 미끄러짐이 끝날 때까지 도약이 멈춰 있다가, 무적이 끝난 뒤에야 날아갔다.
	p.global_position = Vector3(20, 0.02, 20)
	p.reset_physics_interpolation()
	await wait_physics_frames(5)
	p.sprinting = true
	p.velocity = Vector3(0, 0, -8.0)
	assert_true(p.try_slide())
	await wait_physics_frames(2)
	var start := p.global_position
	assert_true(_cast(p, &"ambush_leap"))
	await wait_physics_frames(2)
	assert_false(p.is_sliding(), "도약하면 미끄러짐이 끝난다")
	await wait_seconds(leap.duration + 0.05)
	assert_false(p.is_in_forced_motion(), "도약은 정해진 시간 안에 끝난다")
	assert_gt(start.distance_to(p.global_position), leap.distance * 0.6, "미끄러지다 쓴 도약도 바로 날아간다")
	await wait_seconds(0.1)
	assert_false(p.is_invulnerable(), "무적도 끝났다")


# --- 실제 지역: 피라미드 겉면·정글 나무 밑동 ---

func _region_doc(region: StringName, checkpoint: String) -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "벽"
	for b: StringName in [&"mire_maw", &"sphinx"]:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(region),
		"state": GameState.to_dict(), "player": {}, "checkpoint": checkpoint, "time": 10.0}}
	GameState.reset_session()
	return doc


func _start(doc: Dictionary) -> void:
	world.root.queue_free()
	world = null
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(16)


## 플레이어를 at에 세우고 dir(수평)을 보게 한 뒤, 등 뒤에 적 몸통을 붙이고 두 번 도약한다. 가장 깊이 들어간 정도를 돌려준다.
func _leap_at(parent: Node, at: Vector3, dir: Vector3, depth_of: Callable) -> float:
	var p := game.player
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.yaw = atan2(-dir.x, -dir.z)
	p.pitch = 0.0
	p.reset_physics_interpolation()
	await wait_physics_frames(6)
	var dm: Enemy = DUMMY.instantiate()
	parent.add_child(dm)
	var deepest := 0.0
	for leap in 2:
		dm.global_position = p.global_position - dir * 0.45 + Vector3.DOWN * 0.02
		assert_true(_cast(p, &"ambush_leap"))
		for i in 40:
			await wait_physics_frames(1)
			deepest = maxf(deepest, float(depth_of.call(p)))
	dm.queue_free()
	await wait_physics_frames(2)
	assert_false(p.is_embedded_in_world(), "끝나고 벽 밖에 서 있다")
	assert_false(p.is_under_terrain(), "땅 밑에 빠지지 않았다")
	return deepest


func test_real_pyramid_face_leap_with_enemy_behind() -> void:
	await _start(_region_doc(RegionDB.SEDIA, "Supply_sedia_gate"))
	var d := game.desert
	assert_not_null(d)
	var py := d.pyramid
	var face_z := py.center.z + py.half_base
	# 남쪽 면(입구 문루는 피한다)과 동쪽 면. 모래에 묻힌 계단 쪽도 지나간다.
	for spot: Array in [[Vector3(py.center.x + 9.0, 0, face_z + Player.RADIUS + 0.01), Vector3(0, 0, -1)],
			[Vector3(py.center.x - 14.0, 0, face_z + Player.RADIUS + 0.01), Vector3(0, 0, -1)],
			[Vector3(py.center.x + py.half_base + Player.RADIUS + 0.01, 0, py.center.z + 10.0), Vector3(-1, 0, 0)]]:
		var at: Vector3 = spot[0]
		var dir: Vector3 = spot[1]
		var hit := game.player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(at.x, 80.0, at.z), Vector3(at.x, -20.0, at.z), CombatLayers.WORLD, [game.player.get_rid()]))
		assert_false(hit.is_empty())
		at.y = float((hit.position as Vector3).y) + 0.03
		# 도약하는 동안 한 번이라도 몸이 계단 상자·모래 속으로 EMBED_TOLERANCE 넘게 들어가면 1
		var embedded := await _leap_at(d, at, dir, func(p: Player) -> float:
			return 1.0 if p.is_embedded_in_world() or p.is_under_terrain() else 0.0)
		assert_lt(embedded, 0.5, "피라미드 면 %s: 도약해도 벽 속에 박히지 않는다" % at)


func test_real_jungle_trunk_leap_with_enemy_behind() -> void:
	await _start(_region_doc(RegionDB.JUNGLE, "Supply_jungle_gate"))
	var j := game.jungle
	assert_not_null(j)
	var c := game.player.global_position
	var tried := 0
	for chunk: Dictionary in j.scatter._chunks:
		for t: Vector4 in (chunk.trees as PackedVector4Array):
			if tried >= 4 or Vector2(t.x - c.x, t.z - c.z).length() > 200.0:
				continue
			var axis := Vector3(t.x, t.y, t.z)
			var dir := Vector3(c.x - t.x, 0, c.z - t.z).normalized()
			var at := axis - dir * -(t.w + Player.RADIUS + 0.01)
			var hit := game.player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
				Vector3(at.x, t.y + 4.0, at.z), Vector3(at.x, t.y - 6.0, at.z), CombatLayers.WORLD, [game.player.get_rid()]))
			if hit.is_empty():
				continue
			at.y = float((hit.position as Vector3).y) + 0.03
			tried += 1
			var r := t.w
			var deepest := await _leap_at(j, at, -dir, func(p: Player) -> float:
				return maxf(0.0, (r + Player.RADIUS) - _axis_gap(p, axis)))
			assert_lt(deepest, Player.EMBED_TOLERANCE, "정글 나무(반지름 %.2f): 밑동 속으로 들어가지 않는다(%.2fm)" % [r, deepest])
	assert_eq(tried, 4, "정글 나무 넷에서 시험했다")
