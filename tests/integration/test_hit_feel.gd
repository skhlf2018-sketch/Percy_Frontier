extends TestCase
## 타격감: 홀로그램 정육면체 조각(상한·설정으로 끄기·사라짐), 국소 히트스톱(게임 시간을 바꾸지 않음), 적의 맞는 반응.

const DUMMY := preload("res://src/enemies/training_dummy.tscn")
const RABBIT := preload("res://src/enemies/killer_rabbit.tscn")

var world: TestWorld
var feel: HitFeel


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_hit_feel_settings.cfg")
	world = TestWorld.create(runner)
	feel = HitFeel.new()
	runner.add_child(feel)


func after_each() -> void:
	if is_instance_valid(feel):
		feel.free()
	var hs := HoloShards.find_in(runner)
	if hs:
		hs.free()
	TimeFx.reset()
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_hit_feel_settings.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func test_burst_respects_cap_and_fades_out() -> void:
	Settings.set_value(&"graphics_quality", Settings.Quality.HIGH, false)
	for i in 200:
		HoloShards.burst(runner, Vector3(0, 1, 0), Vector3.FORWARD, 12)
	var hs := HoloShards.find_in(runner)
	assert_not_null(hs, "조각 노드가 생긴다")
	if hs == null:
		return
	assert_eq(hs.active_count(), HoloShards.CAP_BY_QUALITY[Settings.Quality.HIGH], "상한을 넘지 않는다")
	assert_le(hs.multimesh.instance_count, HoloShards.HARD_CAP)
	# 모두 2초 안에 사라진다(떨어지다 스르르).
	for i in 120:
		hs.simulate(1.0 / 60.0)
	assert_eq(hs.active_count(), 0, "조각은 잠시 뒤 모두 사라진다")


func test_low_quality_uses_fewer_shards() -> void:
	Settings.set_value(&"graphics_quality", Settings.Quality.LOW, false)
	var n := HoloShards.burst(runner, Vector3(0, 1, 0), Vector3.FORWARD, 10)
	assert_eq(n, 5, "낮음 화질은 개수를 절반으로")
	for i in 100:
		HoloShards.burst(runner, Vector3(0, 1, 0), Vector3.FORWARD, 10)
	var hs := HoloShards.find_in(runner)
	assert_eq(hs.active_count(), HoloShards.CAP_BY_QUALITY[Settings.Quality.LOW], "낮음 화질 상한")


func test_setting_off_spawns_nothing() -> void:
	Settings.set_value(&"hit_shards", false, false)
	assert_eq(HoloShards.burst(runner, Vector3(0, 1, 0), Vector3.FORWARD, 10), 0)
	assert_null(HoloShards.find_in(runner), "끄면 조각 노드도 만들지 않는다")


func test_shards_fall_and_land_on_floor() -> void:
	var hs := HoloShards.for_scene(runner)
	await wait_physics_frames(2)
	hs.emit_shards(Vector3(0, 1.5, 0), Vector3.FORWARD, 6, 0.08, 3.0, 0.5, HoloShards.SHARD_COLOR)
	var max_drop := 0.0
	for i in 40:
		hs.simulate(1.0 / 60.0)
	for i in hs.active_count():
		max_drop = maxf(max_drop, 1.5 - hs._pos[i].y)
		assert_ge(hs._pos[i].y, -0.05, "바닥 아래로 빠지지 않는다")
	assert_gt(max_drop, 0.3, "아래로 떨어진다")


func test_gun_hit_makes_shards_and_kill_bursts_bigger() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	feel.player = p
	var dummy := world.spawn(DUMMY, Vector3(0, 0, -8), PI)
	await wait_physics_frames(3)
	TestWorld.aim_at(p, dummy.global_position + Vector3.UP * 1.1)
	p.weapons.simulate_aim(true)
	await wait_seconds(0.7)
	p.weapons.press_trigger()
	await wait_physics_frames(1)
	p.weapons.release_trigger()
	await wait_physics_frames(1)
	var hs := HoloShards.find_in(runner)
	assert_not_null(hs, "총에 맞으면 조각이 나온다")
	if hs == null:
		return
	var after_hit := hs.spawned_total
	assert_ge(after_hit, 2, "약한 타격도 몇 개는 나온다(화질 배율 뒤)")
	# 처치: 한 번 크게 터진다.
	var r := HitResult.new()
	r.target = dummy
	r.position = dummy.global_position + Vector3.UP
	r.killed = true
	r.kind = DamageInfo.Kind.GUN
	GameEvents.hit_confirmed.emit(r)
	assert_gt(hs.spawned_total - after_hit, after_hit, "처치는 보통 명중보다 많이 터진다")


func test_heavy_melee_hitstop_keeps_game_time() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	feel.player = p
	var dummy := world.spawn(DUMMY, Vector3(0, 0, -2.0), PI)
	await wait_physics_frames(3)
	p.weapons.select_slot(WeaponManager.Slot.MELEE)
	TestWorld.aim_at(p, dummy.global_position + Vector3.UP * 1.3)
	await wait_seconds(0.5)
	var hits: Array[HitResult] = []
	var on_hit := func(res: HitResult) -> void: hits.append(res)
	GameEvents.hit_confirmed.connect(on_hit)
	var min_scale := 1.0
	p.weapons.simulate_hold(true)
	await wait_seconds(0.7)
	p.weapons.simulate_hold(false)
	for i in 24:
		await wait_physics_frames(1)
		min_scale = minf(min_scale, Engine.time_scale)
	GameEvents.hit_confirmed.disconnect(on_hit)
	assert_true(hits.size() >= 1, "강공격 명중")
	assert_near(min_scale, 1.0, 0.0001, "히트스톱은 게임 전체 시간을 늦추지 않는다")


func test_hit_react_is_visual_only() -> void:
	var rabbit := world.spawn(RABBIT, Vector3(0, 0, -5), PI)
	await wait_physics_frames(3)
	var body_before := rabbit.global_position
	var vis := rabbit.get_node(^"Visual") as Node3D
	var vis_before := vis.position
	rabbit.hit_react(Vector3.FORWARD, 1.0, 0.05, true)
	await wait_frames(3)
	assert_gt(vis.position.distance_to(vis_before), 0.01, "맞은 쪽으로 움찔한다")
	await wait_seconds(0.4)
	assert_lt(vis.position.distance_to(vis_before), 0.001, "곧 제자리로 돌아온다")
	assert_lt(rabbit.global_position.distance_to(body_before), 0.05, "몸(판정) 위치는 그대로")
