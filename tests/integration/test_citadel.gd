extends TestCase
## 포르스 시티 「기계성」 안: 꺼지는 바닥(땅처럼 보이다 꺼져 구덩이에 갇혀 즉사), 화살 함정(여러 발, 피해, 피할 수 있다),
## 왕좌의 방 규칙(들어가면 철창이 잠겨 밖의 몬스터는 못 들어오고, 안에 남은 몬스터는 보스전이 시작되자마자 사라진다,
## 방 밖에서 쏜 공격은 무효), 보스 「파멸된 로봇」(공격하지 않고 로봇 15마리를 부른다, 다 잡으면 정예 하나, 남아 있으면 방벽,
## 정예까지 잡으면 방벽이 꺼지고 더 부르지 않는다, 그 뒤 처치).

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_citadel"
const FOUR: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_citadel.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_citadel.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(checkpoint: String = "Supply_citadel_gate") -> void:
	var doc := preload("res://tests/integration/test_city.gd").doc_with(FOUR, RegionDB.CITADEL, checkpoint)
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(6)


func _place(p: Player, at: Vector3, look := Vector3.INF) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	if look != Vector3.INF:
		p.yaw = atan2(-(look.x - at.x), -(look.z - at.z))
	p.reset_physics_interpolation()


func _hold(frames: int) -> void:
	for i in frames:
		await wait_physics_frames(1)
		if game.player.alive:
			game.player.stats.hp = game.player.stats.max_hp


func _hold_until(cond: Callable, frames: int) -> bool:
	for i in frames:
		if cond.call():
			return true
		await wait_physics_frames(1)
		if game.player.alive:
			game.player.stats.hp = game.player.stats.max_hp
	return bool(cond.call())


# --- 구성 ---

func test_citadel_layout_and_path_to_boss() -> void:
	var l := CitadelLayout.new()
	# 입구에서 왕좌의 방까지 한 줄로 이어진다(문을 따라 칸이 이어진다).
	var from := CitadelLayout.EXIT_CELL
	var to := Vector2i(4, 2)
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for n in l.neighbors(c):
			if not seen.has(n):
				seen[n] = true
				queue.append(n)
	assert_true(seen.has(to), "입구에서 왕좌의 방까지 갈 수 있다")
	# 꺼지는 바닥: 여러 곳(꺼지는 바닥의 방에 많이, 화살 복도 2와 톱니 홀에도)
	var in_pit := 0
	var elsewhere := 0
	var pit_tiles := CitadelLayout.tiles_of(CitadelLayout.PIT_HALL)
	for t: Vector2i in l.trap_tiles:
		if pit_tiles.has_point(t):
			in_pit += 1
		else:
			elsewhere += 1
	assert_gt(in_pit, 15, "꺼지는 바닥의 방에 함정이 많다(%d)" % in_pit)
	assert_ge(elsewhere, 3, "다른 곳에도 함정이 있다")
	# 안전한 길이 있다(밟아도 되는 판만으로 지나갈 수 있다).
	var e := CitadelLayout.pit_entry_tiles()
	assert_true(l.safe_path_exists(e[0], e[1], pit_tiles), "꺼지는 바닥의 방에 안전한 길이 있다")
	assert_false(l.is_trap(e[0]))
	assert_false(l.is_trap(e[1]))
	# 화살 복도 2에서도 반쪽은 늘 지나갈 수 있다.
	var g2 := CitadelLayout.tiles_of(CitadelLayout.GALLERY2)
	for z in range(g2.position.y, g2.end.y):
		assert_false(l.is_trap(Vector2i(8, z)) and l.is_trap(Vector2i(9, z)), "복도의 한 줄을 다 막지 않는다")


func test_citadel_world_builds() -> void:
	await _start()
	var cd := game.citadel
	assert_not_null(cd, "기계성 안")
	assert_eq(cd.region_name(), "기계성")
	assert_eq(cd.fall_traps.size(), cd.layout.trap_tiles.size(), "함정 판마다 꺼지는 바닥")
	assert_ge(cd.arrow_traps.size(), 8, "화살 함정 여럿")
	assert_eq(cd.plates.size(), 3, "발판 셋")
	assert_not_null(cd.supply_point_by_name("Supply_citadel_gate"))
	assert_not_null(cd.supply_point_by_name("Supply_throne_ante"))
	assert_true(cd.arena.is_boss_alive(), "왕좌의 방에 보스가 잠들어 있다")
	assert_true(cd.arena.boss.dormant)
	assert_not_null(cd.map_texture())
	for id: StringName in CitadelLayout.AREAS:
		var at: Vector2 = cd.area_labels()[id]
		assert_eq(cd.area_at(at), id, "장소 %s" % id)
	for i in 240:
		await wait_physics_frames(1)
		if cd.is_baked():
			break
	assert_true(cd.is_baked(), "길찾기")


# --- 꺼지는 바닥 ---

func test_collapsing_floor_traps_and_kills() -> void:
	await _start()
	var cd := game.citadel
	var p := game.player
	var trap: FallTrap = cd.fall_traps[0]
	var at := trap.global_position
	# 땅처럼 보인다: 서 있을 수 있고, 둘레 판과 같은 재질이다.
	assert_true(trap.armed)
	assert_false(trap.is_open())
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 2.0, CombatLayers.WORLD)
	var hit := cd.get_world_3d().direct_space_state.intersect_ray(q)
	assert_false(hit.is_empty(), "밟기 전에는 바닥이 있다")
	assert_near((hit.position as Vector3).y, 0.0, 0.05, "둘레 바닥과 같은 높이")
	# 밟으면 꺼지고 구덩이에 떨어져 갇혀 즉사한다.
	var died := [false]
	p.died.connect(func() -> void: died[0] = true)
	_place(p, at + Vector3.UP * 0.3)
	# 떨어지는 동안 플레이어의 벽 끼임·허공 보호(마지막 안전한 자리로 되돌리기)에 걸려 위로 돌아가면 안 된다.
	var lowest := INF
	var bounced := false
	var saw_doors := false
	for i in 120:
		await wait_physics_frames(1)
		if not trap.shows_closed_slab():
			saw_doors = true
		var y := p.global_position.y
		if y > lowest + 0.3 and lowest < -0.2:
			bounced = true
		lowest = minf(lowest, y)
		if died[0]:
			break
	assert_false(bounced, "떨어지는 중에 바닥 위로 되돌려지지 않는다")
	assert_eq(trap.trigger_count, 1, "밟자 꺼졌다")
	assert_true(died[0], "구덩이에 갇혀 즉사")
	assert_true(saw_doors, "꺼지는 동안은 두 쪽 문이 벌어진다")
	assert_false(p.alive)
	assert_eq(trap.catch_count, 1)
	assert_lt(p.global_position.y, 0.0, "구덩이 속")
	assert_false(trap.is_open(), "위가 닫혀 갇혔다")
	# 쓰러진 채로 구덩이에 남는다(보호 장치가 꺼내 올리지 않는다).
	await wait_physics_frames(40)
	assert_true(trap.shows_closed_slab(), "위가 닫히면 다시 한 장짜리 판으로 보인다")
	assert_lt(p.global_position.y, -0.5, "구덩이에 갇힌 그대로")
	assert_lt(Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length(), FallTrap.SIZE, "구덩이 안")
	# 부활(기존 사망·부활 흐름)하면 함정은 다시 바닥처럼 닫힌다.
	await wait_seconds(Game.RESPAWN_DELAY + 0.5)
	assert_true(p.alive, "거점에서 부활")
	await _hold(10)
	assert_true(trap.armed, "다시 함정이 된다")
	hit = cd.get_world_3d().direct_space_state.intersect_ray(q)
	assert_false(hit.is_empty(), "다시 바닥이 있다")


## 꺼지는 바닥의 판 자체는 둘레 바닥과 색이 아주 미세하게 다를 뿐이다(짙은 틈·불빛 없음).
## 단서로는 그 위에 1.5초마다 빨간 반짝임이 있다(test_fall_trap_sparkles_red_every_1_5_seconds).
func test_fall_trap_slab_differs_only_by_a_tiny_color() -> void:
	await _start()
	var cd := game.citadel
	var floor_col := Color(CitadelWorld.FLOOR_COL, 1.0)
	for trap: FallTrap in cd.fall_traps:
		# 틈·불빛이 없다: 판은 바닥과 같은 재질이다(구덩이는 판 아래, 반짝임은 따로).
		assert_eq(trap.find_children("*", "Light3D", true, false).size(), 0, "불빛 없음")
		assert_null(trap.find_child("Seam", true, false), "짙은 틈 없음")
		for n in trap.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.get_parent().name == "FallSparkle":
				continue
			if mi.name == "Pit":
				var top := mi.get_aabb().end.y + mi.position.y
				assert_lt(top, -0.3, "구덩이는 판 아래에 숨어 있다")
				continue
			assert_eq(mi.material_override, cd._floor_mat, "%s: 둘레 바닥과 같은 재질" % mi.name)
		# 닫혀 있을 때는 한 장짜리 판(둘레 판과 같은 크기, 가운데 이음 없음)
		assert_true(trap.shows_closed_slab(), "닫힌 판")
		for h in trap._halves:
			assert_false(h.visible, "두 쪽 문(가운데 이음)은 꺼질 때만 보인다")
	# 색: 아주 미세하게 다르다(채널마다 0.015 안쪽, 하지만 같지는 않다). 밝기는 둘레 판이 서로 다른 폭 안이다.
	var trap0: FallTrap = cd.fall_traps[0]
	var c := trap0.look_color
	var max_diff := maxf(absf(c.r - floor_col.r), maxf(absf(c.g - floor_col.g), absf(c.b - floor_col.b)))
	assert_gt(max_diff, 0.004, "둘레 바닥과 아주 조금은 다르다(주의 깊게 보면 보인다)")
	assert_lt(max_diff, 0.015, "눈에 띄게 다르지 않다(%.4f)" % max_diff)
	var luma := func(col: Color) -> float: return 0.2126 * col.r + 0.7152 * col.g + 0.0722 * col.b
	var lum_ratio := float(luma.call(c)) / float(luma.call(floor_col))
	assert_true(lum_ratio > 0.92 and lum_ratio < 1.06, "밝기는 둘레 판끼리의 차이(0.92~1.06배) 안: %.3f" % lum_ratio)
	assert_true(absf(lum_ratio - 1.0) < 0.01, "밝기는 거의 같다(빛깔만 아주 조금 다르다): %.4f" % lum_ratio)
	# 판 윗면의 정점 색이 그 색이다(정점 색은 8비트로 저장된다: 1/255 안쪽).
	var slab := trap0.find_child("Slab", true, false) as MeshInstance3D
	assert_not_null(slab)
	var arrays := slab.mesh.surface_get_arrays(0)
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var top := -1
	for i in normals.size():
		if normals[i].y > 0.99:
			top = i
			break
	assert_ge(top, 0, "윗면")
	var tc := cols[top]
	assert_true(absf(tc.r - c.r) < 0.005 and absf(tc.g - c.g) < 0.005 and absf(tc.b - c.b) < 0.005, "판 윗면의 색 %s" % tc)
	# 8비트로 저장해도 둘레 바닥의 기본색과는 다르다(사라지지 않는다).
	assert_true(roundi(tc.r * 255.0) != roundi(floor_col.r * 255.0) or roundi(tc.b * 255.0) != roundi(floor_col.b * 255.0),
		"8비트에서도 아주 조금 다르다")
	var size := slab.get_aabb().size
	assert_near(size.x, FallTrap.SIZE - 0.02, 0.01, "둘레 판과 같은 크기")
	assert_near(size.z, FallTrap.SIZE - 0.02, 0.01)


## 사장님 결정(2026-12, "진짜 1도 안 보여서"): 꺼지는 바닥마다 1.5초에 한 번씩 빨간 반짝임이 짧게 번쩍인다.
## 안전한 바닥에는 반짝임이 없다. 빛을 받지 않는 재질이라 어두운 곳·밤·화질 낮음에서도 보인다.
func test_fall_trap_sparkles_red_every_1_5_seconds() -> void:
	await _start()
	var cd := game.citadel
	assert_eq(FallTrap.SPARKLE_PERIOD, 1.5, "주기는 1.5초(상수)")
	assert_true(FallTrap.SPARKLE_TIME >= 0.2 and FallTrap.SPARKLE_TIME <= 0.3, "0.2~0.3초 동안 반짝인다")
	# 반짝임은 꺼지는 바닥에만, 판마다 하나씩 있다(안전한 바닥에는 없다).
	var sparkles := cd.find_children("FallSparkle", "", true, false)
	assert_eq(sparkles.size(), cd.fall_traps.size(), "꺼지는 바닥마다 반짝임 하나")
	for n in sparkles:
		assert_true(n.get_parent() is FallTrap, "반짝임은 꺼지는 바닥에만 있다(안전한 바닥에는 없다)")
	# 박자는 판마다 조금씩 어긋난다.
	var offsets := {}
	for trap: FallTrap in cd.fall_traps:
		offsets[snappedf(trap.sparkle_offset, 0.01)] = true
	assert_gt(offsets.size(), 1, "판마다 박자가 조금씩 다르다")
	# 빛을 받지 않는 붉은 재질(어두운 성 안·밤·화질 낮음에서도 같다)
	var trap: FallTrap = cd.fall_traps[0]
	var meshes := trap.find_child("FallSparkle", false, false).find_children("*", "MeshInstance3D", true, false)
	assert_gt(meshes.size(), 1, "붉은 빛무리와 빛알")
	for n in meshes:
		var m := (n as MeshInstance3D).material_override as StandardMaterial3D
		assert_not_null(m)
		assert_eq(m.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED, "빛을 받지 않는다")
		assert_true(m.albedo_color.r > 0.9 and m.albedo_color.g < 0.3 and m.albedo_color.b < 0.3, "빨간색 %s" % m.albedo_color)
	# 주기: 켜지는 순간 사이가 정확히 1.5초, 한 번 켜져 있는 시간은 SPARKLE_TIME.
	var rises: Array[float] = []
	var ons: Array[float] = []
	var was := trap.is_sparkling()
	var rose_at := -1.0
	for i in 60 * 5:
		await wait_frames(1)
		var now := trap.is_sparkling()
		if now and not was:
			rises.append(trap._sparkle_clock)
			rose_at = trap._sparkle_clock
		elif was and not now and rose_at >= 0.0:
			ons.append(trap._sparkle_clock - rose_at)
		was = now
	assert_ge(rises.size(), 3, "5초 동안 세 번 넘게 반짝인다(%d번)" % rises.size())
	for i in range(1, rises.size()):
		assert_near(rises[i] - rises[i - 1], FallTrap.SPARKLE_PERIOD, 0.04, "반짝임 사이 %.3f초" % (rises[i] - rises[i - 1]))
	assert_gt(ons.size(), 0)
	for d in ons:
		assert_near(d, FallTrap.SPARKLE_TIME, 0.04, "한 번 반짝이는 시간 %.3f초" % d)
	# 꺼진(열린) 판은 반짝이지 않는다.
	trap.collapse()
	for i in 100:
		await wait_frames(1)
		assert_false(trap.is_sparkling(), "꺼진 동안은 반짝이지 않는다")
		if trap.is_sparkling():
			break


## 몬스터는 밟아도 꺼지지 않는다(플레이어만).
func test_fall_trap_ignores_monsters() -> void:
	await _start()
	var cd := game.citadel
	var trap: FallTrap = cd.fall_traps[0]
	var e := EnemyBody.create(&"glitch_robot")
	cd.add_child(e)
	e.global_position = trap.global_position + Vector3.UP * 0.3
	e.reset_physics_interpolation()
	await _hold(30)
	assert_eq(trap.trigger_count, 0, "몬스터는 밟아도 그대로")
	assert_true(e.global_position.y > -0.5, "몬스터는 서 있다")
	e.queue_free()


# --- 화살 함정 ---

func test_arrow_traps_damage_and_can_be_dodged() -> void:
	await _start()
	var cd := game.citadel
	var p := game.player
	var trap: ArrowTrap = null
	for t in cd.arrow_traps:
		if t.mode == ArrowTrap.Mode.PERIODIC:
			trap = t
			break
	assert_not_null(trap)
	# 화살이 날아가는 줄 위에 서면 맞는다(여러 발).
	var front := trap.global_position + trap.fire_dir * 2.5
	_place(p, front, trap.global_position)
	await _hold(3)
	var hp0 := p.stats.hp
	assert_eq(trap.fire(), ArrowTrap.HOLES.size(), "한 번에 여러 발")
	assert_ge(ArrowTrap.HOLES.size(), 3)
	await wait_physics_frames(20)
	assert_lt(p.stats.hp, hp0, "화살에 맞으면 피해")
	var lost := hp0 - p.stats.hp
	assert_lt(lost, p.stats.max_hp * 0.5, "한 번에 쓰러질 만큼 세지는 않다(%.0f)" % lost)
	# 회피(무적 시간)로 피한다.
	p.stats.hp = p.stats.max_hp
	await wait_physics_frames(30)
	hp0 = p.stats.hp
	p._iframes = 1.0
	trap.fire()
	await wait_physics_frames(15)
	assert_near(p.stats.hp, hp0, 0.01, "회피 중에는 맞지 않는다")
	# 줄에서 비키면 맞지 않는다(전조가 있다).
	_place(p, front + trap.fire_dir.cross(Vector3.UP) * 6.0)
	await wait_physics_frames(3)
	hp0 = p.stats.hp
	trap.warn()
	assert_true(trap._warn > 0.0, "쏘기 전에 전조(붉은 눈·딸깍)")
	await wait_seconds(ArrowTrap.WARN_TIME + 0.6)
	assert_near(p.stats.hp, hp0, 0.01, "줄 밖은 안전하다")


func test_pressure_plate_fires_linked_trap() -> void:
	await _start()
	var cd := game.citadel
	var plate: PressurePlate = cd.plates[0]
	var linked: ArrowTrap = plate.traps[0]
	var shots0 := linked.shots
	_place(game.player, plate.global_position + Vector3.UP * 0.2)
	await _hold(6)
	assert_eq(plate.press_count, 1, "발판을 밟았다")
	await _hold(int((ArrowTrap.WARN_TIME + 0.3) * 60.0))
	assert_gt(linked.shots, shots0, "이어진 발사기가 쐈다")


# --- 왕좌의 방과 보스 ---

func _enter_throne_room() -> RuinedRobotArena:
	var arena := game.citadel.arena
	var p := game.player
	_place(p, arena.center + Vector3(0, 0.3, 8.0), arena.boss.global_position)
	await _hold_until(func() -> bool: return arena.fighting, 120)
	return arena


func _kill(e: Enemy) -> void:
	e._apply_damage(e.hp * 100.0 + 100.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)


func test_throne_room_locks_and_clears_monsters() -> void:
	await _start("Supply_throne_ante")
	var cd := game.citadel
	var arena := cd.arena
	await _hold(20)
	# 왕좌를 지키던 로봇이 방 안에 있다.
	assert_not_null(arena.guards)
	assert_gt(arena.guards.members.size(), 0, "방 안에 로봇이 있다")
	var guards := arena.guards.members.duplicate()
	# 방 밖(앞 방)의 몬스터
	var outside := EnemyBody.create(&"glitch_robot")
	cd.add_child(outside)
	var ante := CitadelLayout.world_rect(CitadelLayout.ANTE)
	outside.global_position = Vector3(ante.get_center().x + 3.0, 0.2, ante.get_center().y)
	outside.reset_physics_interpolation()
	await _hold(3)
	arena = await _enter_throne_room()
	assert_true(arena.fighting, "들어서자 보스전이 시작된다")
	assert_true(arena.is_gate_locked(), "들어온 문이 철창으로 잠긴다")
	await wait_frames(2)
	assert_ge(arena.cleared_at_start, guards.size(), "방 안의 몬스터가 사라졌다")
	for g in guards:
		assert_false(is_instance_valid(g) and not (g as Node).is_queued_for_deletion(), "지킴이가 꺼졌다")
	assert_true(is_instance_valid(outside) and not outside.is_queued_for_deletion(), "방 밖의 몬스터는 그대로")
	# 밖의 몬스터는 들어오지 못한다: 철창이 막고, 어떻게든 들어오면 곧 꺼진다.
	outside.alert(game.player)
	var q := PhysicsRayQueryParameters3D.create(Vector3(arena.door_center.x, 1.5, arena.door_center.z + 2.0),
		Vector3(arena.door_center.x, 1.5, arena.door_center.z - 2.0), CombatLayers.WORLD)
	var hit := cd.get_world_3d().direct_space_state.intersect_ray(q)
	assert_false(hit.is_empty(), "철창이 문을 막는다")
	outside.global_position = arena.center + Vector3(5, 0.2, 5)
	outside.reset_physics_interpolation()
	await _hold(40)
	assert_false(is_instance_valid(outside) and not outside.is_queued_for_deletion(), "싸우는 중 들어온 몬스터는 꺼진다")
	# 방 밖에서 쏜 공격은 무효
	var boss := arena.boss
	boss.break_barrier()
	var at_door := Vector3(arena.door_center.x, 0.3, arena.door_center.z + 2.5)
	var ghost := Node3D.new()
	cd.add_child(ghost)
	ghost.global_position = at_door
	var info := DamageInfo.create(200.0, DamageInfo.Kind.GUN, game.player)
	var hp0 := boss.hp
	_place(game.player, at_door)
	assert_true(boss.attack_from_outside(info), "방 밖에 서 있으면")
	assert_null(boss.receive_hit(info, null), "공격이 닿지 않는다")
	assert_eq(boss.hp, hp0, "피해 0(무효)")
	assert_gt(boss.nullified_hits, 0)
	ghost.queue_free()


## from에 서서 dir 쪽(수평)으로 seconds초 걸어가 벽·철창에 바짝 붙는다.
func _hug(p: Player, from: Vector3, dir: Vector3, seconds: float = 1.2) -> void:
	_place(p, from + Vector3.UP * 0.3)
	p.yaw = atan2(-dir.x, -dir.z)
	p.pitch = 0.0
	Input.action_press(&"move_forward")
	await _hold(int(seconds * 60.0))
	Input.action_release(&"move_forward")
	await _hold(2)


## 주임 검사: 왕좌의 방 안인데도 벽에서 0.9m 안쪽(싸움이 시작되는 선 밖)에 바짝 붙어 쏘면 무효였다.
## 철창이 잠긴 뒤에는 잠긴 문 안쪽 어디서든(옆벽·문 옆 벽, 잠긴 철창 바로 앞) 공격이 들어가고, 철창 밖은 여전히 무효다.
func test_throne_room_hits_count_when_hugging_walls() -> void:
	await _start("Supply_throne_ante")
	var arena := await _enter_throne_room()
	assert_true(arena.fighting and arena.is_gate_locked(), "들어서면 싸움이 시작되고 철창이 잠긴다")
	var boss := arena.boss
	assert_true(boss.room_sealed, "보스도 문이 잠긴 것을 안다")
	# 부른 로봇을 치우고 방벽을 끈다(맞는 것만 본다).
	boss.set_physics_process(false)
	boss.despawn_minions(false)
	boss.break_barrier()
	assert_false(boss.guarded)
	var p := game.player
	var r := arena.rect
	var z_side := r.position.y + r.size.y * 0.55
	var spots: Array = [
		["서쪽 벽", Vector3(r.position.x + 2.0, 0.0, z_side), Vector3.LEFT],
		["동쪽 벽", Vector3(r.end.x - 2.0, 0.0, z_side), Vector3.RIGHT],
		["문 옆 남쪽 벽", Vector3(arena.door_center.x + 5.0, 0.0, r.end.y - 2.0), arena.door_normal],
		["잠긴 철창 바로 앞", arena.door_center - arena.door_normal * 2.0, arena.door_normal],
	]
	for s: Array in spots:
		await _hug(p, s[1], s[2])
		var at := Vector2(p.global_position.x, p.global_position.z)
		var gap := minf(minf(at.x - r.position.x, r.end.x - at.x), minf(at.y - r.position.y, r.end.y - at.y))
		assert_lt(gap, RuinedRobotArena.INSIDE_INSET, "%s에 바짝 붙었다(벽 가운데 줄에서 %.2fm, 예전에는 무효였던 자리)" % [s[0], gap])
		assert_false(arena.player_inside(p), "%s: 싸움이 시작되는 선 밖" % s[0])
		var hp := boss.hp
		var info := DamageInfo.create(60.0, DamageInfo.Kind.GUN, p)
		assert_false(boss.attack_from_outside(info), "%s: 방 안에서 한 공격" % s[0])
		assert_not_null(boss.receive_hit(info, null), "%s에서 쏜 공격이 들어간다" % s[0])
		assert_lt(boss.hp, hp, "%s: 피해가 들어간다" % s[0])
	# 잠긴 철창 바깥은 여전히 무효
	_place(p, arena.door_center + arena.door_normal * 1.0 + Vector3.UP * 0.3)
	await _hold(2)
	var hp_out := boss.hp
	assert_true(boss.attack_from_outside(DamageInfo.create(60.0, DamageInfo.Kind.GUN, p)), "철창 밖")
	assert_null(boss.receive_hit(DamageInfo.create(60.0, DamageInfo.Kind.GUN, p), null), "철창 밖에서 쏜 공격은 무효")
	assert_eq(boss.hp, hp_out)
	boss.set_physics_process(true)


func test_boss_never_attacks_and_summons_fifteen_then_elite() -> void:
	await _start("Supply_throne_ante")
	var arena := await _enter_throne_room()
	var boss := arena.boss
	assert_eq(boss.data.attacks.size(), 0, "공격 패턴이 없다")
	assert_eq(RuinedRobot.total_to_summon(), 15, "모두 15마리")
	assert_true(boss.guarded, "깨어나자 방벽")
	var hp_player := game.player.stats.max_hp
	var species := {}
	var total := 0
	for wave in RuinedRobot.WAVES.size():
		assert_true(await _hold_until(func() -> bool: return boss.waves > wave and boss.minions_alive() > 0, 600),
			"%d번째 무리를 부른다" % (wave + 1))
		var made := boss.alive_minions()
		assert_eq(made.size(), RuinedRobot.WAVES[wave].x + RuinedRobot.WAVES[wave].y, "무리 크기")
		for m in made:
			species[m.data.id] = int(species.get(m.data.id, 0)) + 1
			assert_true(m.data.id == CitySpecies.GLITCH or m.data.id == CitySpecies.SPIDER, "오류 로봇이나 로봇 거미")
			assert_eq(m.data.level, RuinedRobot.FIXED_LEVEL, "Lv 80")
			assert_true(m.summoned, "소환수(경험치만)")
			assert_true(arena.contains(m.global_position), "방 안에 나온다")
		total += made.size()
		# 방벽: 부른 것이 남아 있으면 피해 0
		var hp0 := boss.hp
		assert_null(boss.receive_hit(DamageInfo.create(300.0, DamageInfo.Kind.GUN, game.player), null), "방벽이 막는다")
		boss._apply_damage(300.0, DamageInfo.create(300.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)
		assert_eq(boss.hp, hp0, "피해 0")
		# 가장 센 무기(meme 무지개 뿅망치 강공격, 등급 ×34)도, 화상·감전 같은 지속 피해(info 없음)도 방벽을 못 뚫는다.
		var mallet := WeaponDrops.named_item(&"rainbow_mallet")
		var smash := mallet.melee_data().heavy_damage * mallet.damage_mult()
		assert_gt(smash, 3000.0)
		var melee := DamageInfo.create(smash, DamageInfo.Kind.MELEE, game.player)
		assert_null(boss.receive_hit(melee, null), "meme 강공격도 막는다")
		boss._apply_damage(smash, melee, Hurtbox.Zone.WEAK_POINT)
		boss._apply_damage(99999.0, null, Hurtbox.Zone.NORMAL)
		assert_eq(boss.hp, hp0, "어떤 피해도 0")
		assert_true(String(arena.boss_bar_state().hint).contains("남은"), "몇 마리 남았는지 안내")
		assert_false(boss.heart_exposed())
		for m in made.slice(0, made.size() - 1):
			_kill(m)
		await wait_physics_frames(3)
		assert_true(boss.guarded, "하나라도 남으면 방벽")
		_kill(made[made.size() - 1])
		await wait_physics_frames(3)
	assert_eq(total, 15, "15마리")
	assert_eq(int(species.get(CitySpecies.GLITCH, 0)) + int(species.get(CitySpecies.SPIDER, 0)), 15)
	assert_gt(int(species.get(CitySpecies.GLITCH, 0)), 0, "오류 로봇이 섞여 있다")
	assert_gt(int(species.get(CitySpecies.SPIDER, 0)), 0, "로봇 거미가 섞여 있다")
	# 15마리를 다 잡아도 방벽은 그대로: 정예 몬스터 하나가 나온다(사장님 결정).
	await _hold(5)
	assert_true(boss.guarded, "15마리를 잡아도 아직 방벽(정예가 남았다)")
	assert_false(boss.heart_exposed())
	assert_eq(boss.guard_stage(), 1, "정예 차례")
	assert_true(String(arena.boss_bar_state().hint).contains("정예"), "정예를 쓰러뜨리라고 안내: %s" % arena.boss_bar_state().hint)
	assert_true(await _hold_until(func() -> bool: return boss.elite_alive(), 600), "정예가 나온다")
	var elite := boss.elite
	assert_eq(elite.data.id, RuinedRobot.ELITE_ID, "도시의 정예 「고철 거인」")
	assert_eq(elite.data.id, &"scrap_golem")
	assert_eq(elite.data.threat_tier, EnemyData.ThreatTier.ELITE, "정예 등급")
	assert_eq(elite.data.level, RuinedRobot.FIXED_LEVEL, "Lv 80")
	assert_true(elite.summoned, "소환수(경험치만)")
	assert_true(arena.contains(elite.global_position), "방 안에 나온다")
	assert_eq(boss.minions_alive(), 1, "정예 하나만")
	assert_eq(boss.robots_left(), 1)
	assert_gt(elite.data.max_hp, GameDB.enemy(CitySpecies.GLITCH).max_hp * 2.0, "로봇보다 훨씬 질기다")
	# 정예가 살아 있으면 방벽이 모든 피해를 막는다.
	var hp1 := boss.hp
	assert_null(boss.receive_hit(DamageInfo.create(300.0, DamageInfo.Kind.GUN, game.player), null), "정예가 있으면 방벽이 막는다")
	boss._apply_damage(99999.0, DamageInfo.create(99999.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.WEAK_POINT)
	assert_eq(boss.hp, hp1, "피해 0")
	# 정예는 한 번만 나온다.
	assert_null(boss.summon_elite(), "정예를 두 번 부르지 않는다")
	_kill(elite)
	await _hold(5)
	assert_false(boss.guarded, "정예까지 쓰러뜨리면 방벽이 꺼진다")
	assert_eq(boss.guard_stage(), 2)
	assert_eq(boss.robots_left(), 0)
	assert_true(boss.heart_exposed(), "「멈춘 심장」이 드러난다")
	assert_true(String(arena.boss_bar_state().hint).contains("멈춘 심장"))
	# 방벽이 꺼진 뒤에는 소환이 더 없다(직접 불러도 나오지 않는다).
	assert_true(boss.summon_next_wave().is_empty(), "더 부르지 않는다(무리)")
	assert_null(boss.summon_elite(), "더 부르지 않는다(정예)")
	assert_false(boss.guarded, "방벽이 다시 켜지지 않는다")
	# 보스는 공격하지 않는다: 곁에 오래 서 있어도 피해가 없다.
	_place(game.player, boss.global_position + Vector3(0, 0.3, 5.0), boss.global_position)
	game.player.stats.hp = hp_player
	for i in 240:
		await wait_physics_frames(1)
	assert_near(game.player.stats.hp, hp_player, 0.01, "보스는 공격하지 않는다")
	assert_eq(boss.waves, RuinedRobot.WAVES.size(), "더 부르지 않는다")
	assert_eq(boss.minions_alive(), 0, "방벽이 꺼진 뒤 4초 동안 아무것도 나오지 않았다")
	assert_false(boss.guarded)
	var hit := boss.receive_hit(DamageInfo.create(40.0, DamageInfo.Kind.GUN, game.player), null)
	assert_not_null(hit, "이제 맞는다")
	boss._apply_damage(boss.hp + 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)
	await wait_physics_frames(3)
	assert_false(boss.is_alive(), "쓰러뜨렸다")
	assert_true(GameState.boss_defeated(&"ruined_robot"))
	assert_false(arena.is_gate_locked(), "철창이 열린다")


func test_first_kill_rewards_and_reset() -> void:
	await _start("Supply_throne_ante")
	var arena := await _enter_throne_room()
	var boss := arena.boss
	await _hold_until(func() -> bool: return boss.minions_alive() > 0, 300)
	# 정예까지 나온 상태에서 쓰러져도 처음으로 돌아간다(무리를 건너뛰고 정예를 바로 부른다).
	for m in boss.alive_minions():
		m.queue_free()
	boss.summoned_total = RuinedRobot.total_to_summon()
	boss.waves = RuinedRobot.WAVES.size()
	await wait_physics_frames(2)
	assert_not_null(boss.summon_elite(), "정예")
	var kept := boss.alive_minions()
	assert_gt(kept.size(), 0)
	# 쓰러지면 싸움이 처음으로: 부른 로봇·정예가 사라지고 다시 잠들며 철창이 열리고 지킴이가 다시 선다.
	game.player.stats.take_damage(99999.0)
	await wait_physics_frames(4)
	for m in kept:
		assert_false(is_instance_valid(m) and not m.is_queued_for_deletion(), "부른 로봇·정예가 사라진다")
	assert_true(boss.dormant, "다시 잠든다")
	assert_false(arena.is_gate_locked(), "철창이 열린다")
	assert_eq(boss.summoned_total, 0)
	assert_false(boss.elite_summoned, "정예도 처음부터")
	assert_null(boss.elite)
	await wait_seconds(Game.RESPAWN_DELAY + 0.5)
	await _hold(10)
	assert_gt(arena.guards.members.size(), 0, "왕좌 지킴이가 다시 선다")
	# 첫 처치 보상
	arena = await _enter_throne_room()
	boss = arena.boss
	boss.despawn_minions(false)
	boss.summoned_total = RuinedRobot.total_to_summon()
	boss.waves = RuinedRobot.WAVES.size()
	boss.break_barrier()
	boss._apply_damage(boss.hp + 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)
	await wait_physics_frames(3)
	assert_true(GameState.boss_defeated(&"ruined_robot"), "처치 기록")
	assert_true(GameState.titles.has(&"ruin_stopper"), "칭호")
	assert_eq(TitleDB.title_name(&"ruin_stopper"), "파멸을 멈춘 자")
	assert_eq(GameState.item_count(&"ruin_core"), 1, "파멸된 핵")
	var stored := false
	for it in GameState.warehouse:
		if it.custom_name == "멈춘 심장의 칼날":
			stored = true
	assert_true(stored, "유니크 도검이 창고로")
	assert_true(GameState.boss_loot_pending(&"ruined_robot"), "바닥에 「파멸의 레일건」")
	var loot := 0
	for n in runner.get_tree().root.find_children("*", "WeaponPickup", true, false):
		if (n as WeaponPickup).boss_loot == &"ruined_robot":
			loot += 1
	assert_eq(loot, 1, "쓰러진 자리에 무기 하나")
	assert_ne(arena.next_portal_spot, Vector3.ZERO, "다음 지역 포탈 자리(아직 닫힘)")
