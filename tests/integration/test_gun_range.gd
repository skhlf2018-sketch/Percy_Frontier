extends TestCase
## 총의 사거리: 사거리(WeaponData.max_range) 안의 적은 맞고, 그보다 멀면 맞지 않는다. 「너무 멀다」 판정과 무기 설명의 사거리.

const DUMMY := preload("res://src/enemies/training_dummy.tscn")

var world: TestWorld
var hits: Array[HitResult] = []


func before_each() -> void:
	GameState.reset_session()
	world = TestWorld.create(runner, 700.0)
	hits.clear()
	GameEvents.hit_confirmed.connect(_on_hit)


func after_each() -> void:
	GameEvents.hit_confirmed.disconnect(_on_hit)
	TimeFx.reset()
	GameState.reset_session()


func _on_hit(result: HitResult) -> void:
	hits.append(result)


## 플레이어 눈에서 dummy 가슴으로 정확히 한 발(퍼짐 없이) 쏜다.
func _shoot_at(p: Player, data: WeaponData, dummy: Enemy) -> void:
	var eye := p.get_eye_position()
	var target := dummy.global_position + Vector3.UP * 1.1
	p.weapons._hitscan(data, eye, (target - eye).normalized(), eye)


func _check_range(id: StringName) -> void:
	var data: WeaponData = load("res://data/weapons/%s.tres" % id)
	var p := world.spawn_player(Vector3(0, 0, 0))
	var inside := world.spawn(DUMMY, Vector3(0, 0, -(data.max_range - 8.0)), PI)
	var outside := world.spawn(DUMMY, Vector3(3.0, 0, -(data.max_range + 10.0)), PI)
	await wait_physics_frames(3)
	_shoot_at(p, data, inside)
	assert_eq(hits.size(), 1, "%s: 사거리 %dm 안(%dm)은 맞는다" % [id, int(data.max_range), int(data.max_range - 8.0)])
	hits.clear()
	_shoot_at(p, data, outside)
	assert_eq(hits.size(), 0, "%s: 사거리 밖(%dm)은 맞지 않는다" % [id, int(data.max_range + 10.0)])
	assert_near(outside.hp, outside.data.max_hp, 0.001, "사거리 밖 적은 피해가 없다")
	p.queue_free()
	inside.queue_free()
	outside.queue_free()
	await wait_physics_frames(1)


func test_rifle_range() -> void:
	await _check_range(&"rifle_bfa3")


func test_shotgun_range() -> void:
	await _check_range(&"shotgun_logger")


func test_sniper_range() -> void:
	await _check_range(&"sniper_l14")


func test_too_far_hint() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var dummy := world.spawn(DUMMY, Vector3(0, 0, -60.0), PI)
	await wait_physics_frames(3)
	TestWorld.aim_at(p, dummy.global_position + Vector3.UP * 1.1)
	await wait_physics_frames(2)
	assert_true(HitFeel.target_beyond_range(p, 45.0), "45m 총으로 60m 적을 겨누면 「너무 멀다」")
	assert_false(HitFeel.target_beyond_range(p, 120.0), "120m 총이면 사거리 안")


func test_stat_line_shows_range() -> void:
	var it := WeaponItem.create(&"sniper_l14")
	assert_true(it.stat_line().contains("사거리 300m"), it.stat_line())
