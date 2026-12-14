extends RefCounted
## 그래픽 전/후 비교 화면(field_tour.gd --only=gfx, 몇 장만: --only=gfx:g01_,g20_).
## 1지역 퍼시 외곽권을 낮·해질녘·밤, 마을, 숲, 강, 늪 보스 싸움터에서 찍고,
## 다른 지역(세디아·대피라미드·써디 정글·포르스 시티·기계성·파레고·식시티·식싯티·세비)은 도착한 자리에서 한두 장씩 찍는다.
## 같은 자리·같은 시각으로 찍으므로 코드가 바뀌어도 그대로 비교할 수 있다.


static func run(tour: Variant) -> void:
	tour.only = String(tour.only).substr(4) if String(tour.only).begins_with("gfx:") else ""
	var game: Game = tour.game
	var t := game.field.landmarks.spots["new_game"] as Transform3D
	var start := Vector2(t.origin.x, t.origin.z)
	var c := FieldLayout.MAW_CENTER
	await tour._view("g01_start_morning", start, FieldLayout.DROP_SITE + Vector2(-2, -4), 8.5, -4.0)
	await tour._view("g02_road_noon", start, start + Vector2(30, 6), 12.0, -2.0)
	await tour._view("g03_river_bridge", FieldLayout.BRIDGE + Vector2(-26, 2), FieldLayout.BRIDGE + Vector2(10, -1), 11.0, -3.0)
	await tour._view("g04_town_plaza", FieldLayout.TOWN_CENTER + Vector2(-20, 3), FieldLayout.TOWN_CENTER + Vector2(10, -4), 13.0, 1.0)
	await tour._view("g05_town_night", FieldLayout.TOWN_CENTER + Vector2(-30, 2), FieldLayout.TOWN_CENTER + Vector2(5, 0), 22.0, 2.0)
	await tour._view("g06_shade_forest", FieldLayout.SHADE_CENTER + Vector2(20, 30), FieldLayout.SHADE_CENTER, 14.0, 0.0)
	await tour._view("g07_meadow_dusk", FieldLayout.MEADOW_CENTER + Vector2(-40, 20), FieldLayout.MEADOW_CENTER + Vector2(30, -10), 18.7, 1.0)
	await tour._view("g08_meadow_night", FieldLayout.MEADOW_CENTER + Vector2(-40, 20), FieldLayout.MEADOW_CENTER + Vector2(30, -10), 23.0, 1.0)
	await tour._view("g09_watchtower_vista", FieldLayout.WATCHTOWER, FieldLayout.TOWN_CENTER, 15.0, -6.0, 4.1)
	await tour._view("g10_pond", FieldLayout.POND_CENTER + Vector2(30, -12), FieldLayout.POND_CENTER, 10.0, -3.0)
	await tour._view("g11_maw_arena", c + Vector2(20, -12), c, 16.0, -4.0)
	await tour._view("g12_old_tree", FieldLayout.OLD_TREE + Vector2(0, 26), FieldLayout.OLD_TREE, 9.5, 12.0)
	await tour._view("g13_grass_close", start + Vector2(12, 4), start + Vector2(40, 10), 16.5, -12.0)
	await _vegetation_shots(tour)
	# 다른 지역: 도착한 자리에서 앞과 옆
	var regions: Array = [
		["g20_sedia", RegionDB.SEDIA, 11.0],
		["g22_pyramid", RegionDB.PYRAMID, 11.0],
		["g24_jungle", RegionDB.JUNGLE, 10.0],
		["g26_city", RegionDB.CITY, 21.0],
		["g28_citadel", RegionDB.CITADEL, 12.0],
		["g30_parego", RegionDB.PAREGO, 12.0],
		["g32_sikcity", RegionDB.SIKCITY, 15.0],
		["g34_sikdeep", RegionDB.SIK_DEEP, 12.0],
		["g36_prison", RegionDB.PRISON, 12.0],
	]
	for r: Array in regions:
		var prefix: String = r[0]
		if String(tour.only) != "" and not tour._matches(prefix.substr(0, 4)):
			continue
		game.change_region(r[1])
		await tour._frames(20)
		var pl := game.player
		var yaw := pl.yaw
		var p0 := pl.global_position
		for k in 2:
			game.region.day_night.advance_to(float(r[2]))
			pl.global_position = p0
			pl.velocity = Vector3.ZERO
			pl.yaw = yaw + (0.0 if k == 0 else 2.2)
			pl.pitch = deg_to_rad(-2.0)
			pl.reset_physics_interpolation()
			game.region.fill_surroundings()
			await tour._frames(14)
			await tour._shot("%s%s" % [prefix, "a" if k == 0 else "b"])


## 나무·풀·바위 가까이(같은 자리를 늘 같게 고른다: 정해 둔 곳에서 가장 가까운 그 종류의 나무·바위)
static func _vegetation_shots(tour: Variant) -> void:
	var game: Game = tour.game
	var sc := game.field.scatter
	var shade := FieldLayout.SHADE_CENTER
	var meadow := FieldLayout.MEADOW_CENTER
	# 활엽수 가까이: 들판 가장자리의 활엽수를 7m 앞에서 올려다본다.
	var bl := _nearest(sc, FieldScatter.Kind.BROADLEAF, FieldLayout.DROP_SITE + Vector2(60, -40))
	await tour._view("t01_broadleaf_close", bl + Vector2(6.0, 3.5), bl, 10.5, 14.0)
	var pn := _nearest(sc, FieldScatter.Kind.PINE, shade + Vector2(140, 60))
	await tour._view("t02_pine_close", pn + Vector2(5.5, 4.0), pn, 13.0, 16.0)
	await tour._view("t03_forest_inside", shade + Vector2(10, 12), shade + Vector2(-30, -10), 11.0, 3.0)
	await tour._view("t04_forest_far", meadow + Vector2(-150, -40), shade, 15.5, 0.0, 1.0)
	var dd := _nearest(sc, FieldScatter.Kind.DEAD, shade + Vector2(40, 20))
	await tour._view("t05_dead_close", dd + Vector2(6.0, 3.0), dd, 16.0, 8.0)
	var bu := _nearest(sc, FieldScatter.Kind.BUSH, FieldLayout.DROP_SITE + Vector2(40, 30))
	await tour._view("t06_bush_close", bu + Vector2(3.0, 2.0), bu, 10.0, -14.0)
	# 풀: 발밑과 들판
	await tour._view("p01_grass_feet", meadow + Vector2(-30, 40), meadow + Vector2(0, 20), 9.5, -24.0)
	await tour._view("p02_meadow_wide", meadow + Vector2(-60, 30), meadow + Vector2(20, 0), 16.0, -3.0)
	await tour._view("p03_grass_backlit", meadow + Vector2(-20, 10), meadow + Vector2(-60, 0), 18.3, -6.0)
	# 바위: 흰돌 구릉
	var rk := _nearest(sc, FieldScatter.Kind.ROCK, FieldLayout.STONE_HILLS + Vector2(-20, 10), 1.3)
	await tour._view("r01_rock_close", rk + Vector2(4.0, 2.5), rk, 11.0, -12.0)
	await tour._view("r02_rock_field", FieldLayout.STONE_HILLS + Vector2(-90, 20), FieldLayout.STONE_HILLS, 14.5, -4.0)
	await tour._view("r03_ground_close", start_ground(game), start_ground(game) + Vector2(10, 2), 12.0, -40.0)


static func start_ground(game: Game) -> Vector2:
	var t := game.field.landmarks.spots["new_game"] as Transform3D
	return Vector2(t.origin.x, t.origin.z) + Vector2(4, -6)


## kind 종류 가운데 p에 가장 가까운 것의 자리(x, z). min_scale보다 작은 것은 건너뛴다.
static func _nearest(sc: FieldScatter, kind: int, p: Vector2, min_scale: float = 0.0) -> Vector2:
	var best := p
	var best_d := INF
	for c: Dictionary in sc._chunks:
		for key: String in c:
			if not key.contains(":") or int(key.get_slice(":", 0)) != kind:
				continue
			var data: PackedFloat32Array = c[key]
			for i in data.size() / 12:
				var k := i * 12
				var q := Vector2(data[k + 3], data[k + 11])
				var s := Vector3(data[k], data[k + 4], data[k + 8]).length()
				var d := q.distance_squared_to(p)
				if s >= min_scale and d < best_d:
					best_d = d
					best = q
	return best
