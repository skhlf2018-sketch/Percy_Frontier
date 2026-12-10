extends RefCounted
## 1인칭 몸 화면 확인(field_tour.gd --only=body, 몇 장만: --only=body:b01_,b06_).
## 아래를 본 화면(서 있기·걷기·달리기·웅크림·점프·옆걸음·미끄러지기), 달릴 때 팔(근접 무기·쌍검·소총),
## 캐릭터 겉모습 두 가지, 밤을 찍는다. 움직임은 실제 입력(Input.action_press)으로 만든다.
## 프레임 단위로 맞춰 찍으므로 --fixed-fps 60을 함께 준다.


static func run(tour: Variant) -> void:
	tour.only = String(tour.only).substr(5) if String(tour.only).begins_with("body:") else ""
	var game: Game = tour.game
	var pl := game.player
	var t := game.field.landmarks.spots["new_game"] as Transform3D
	var start := Vector2(t.origin.x, t.origin.z)
	var look := start + Vector2(30, 6)
	# 무기: 소총(주무기)
	pl.weapons.select_slot(WeaponManager.Slot.PRIMARY)
	await _place(tour, start, look, 10.0, -76.0)
	await _still(tour, "b01_stand_down", -76.0)
	await _move(tour, "b02_walk_down", start, look, -72.0, [&"move_forward"], 50)
	await _move(tour, "b03_run_down", start, look, -70.0, [&"move_forward", &"sprint"], 50)
	await _move(tour, "b04_strafe_down", start, look, -72.0, [&"move_right"], 50)
	await _move(tour, "b05_back_down", start, look, -72.0, [&"move_back"], 50)
	if _want(tour, "b06_"):
		await _place(tour, start, look, 10.0, -74.0)
		Input.action_press(&"crouch")
		await tour._frames(40)
		await tour._shot("b06_crouch_down")
		Input.action_release(&"crouch")
		await tour._frames(20)
	if _want(tour, "b07_"):
		await _place(tour, start, look, 10.0, -66.0)
		Input.action_press(&"move_forward")
		await tour._frames(20)
		Input.action_press(&"jump")
		await tour._frames(2)
		Input.action_release(&"jump")
		await tour._frames(14)
		await tour._shot("b07_jump_down")
		Input.action_release(&"move_forward")
		await tour._frames(40)
	if _want(tour, "b08_"):
		await _place(tour, start, look, 10.0, -62.0)
		Input.action_press(&"move_forward")
		Input.action_press(&"sprint")
		await tour._frames(40)
		# 미끄러지기는 앉기 키를 "누르는 순간"에만 시작하므로(입력 이벤트) 여기서는 바로 부른다.
		pl.try_slide()
		Input.action_press(&"crouch")
		await tour._frames(14)
		await tour._shot("b08_slide_down")
		Input.action_release(&"crouch")
		Input.action_release(&"sprint")
		Input.action_release(&"move_forward")
		await tour._frames(40)
	# 달릴 때 팔: 소총·근접 무기(갈고리 단검)·쌍검(반달 단검)
	await _move(tour, "b10_run_arms_rifle", start, look, -4.0, [&"move_forward", &"sprint"], 46)
	await _move(tour, "b10b_run_arms_rifle", start, look, -4.0, [&"move_forward", &"sprint"], 62)
	GameState.equip_item(WeaponItem.create(&"karambit_hook"))
	await tour._frames(3)
	pl.weapons.select_slot(WeaponManager.Slot.MELEE)
	await tour._frames(30)
	await _move(tour, "b11_run_arms_karambit", start, look, -4.0, [&"move_forward", &"sprint"], 46)
	await _move(tour, "b11b_run_arms_karambit", start, look, -4.0, [&"move_forward", &"sprint"], 62)
	GameState.equip_item(WeaponItem.create(&"twin_moon"))
	await tour._frames(3)
	pl.weapons.select_slot(WeaponManager.Slot.MELEE)
	await tour._frames(30)
	await _move(tour, "b12_run_arms_twin", start, look, -4.0, [&"move_forward", &"sprint"], 46)
	await _move(tour, "b12b_run_arms_twin", start, look, -4.0, [&"move_forward", &"sprint"], 62)
	await _move(tour, "b13_run_down_twin", start, look, -70.0, [&"move_forward", &"sprint"], 50)
	# 캐릭터 겉모습 두 가지(옷 색·체형·피부색)
	var saved: Dictionary = GameState.appearance.duplicate()
	if _want(tour, "b14_"):
		GameState.appearance.merge({"build": 2, "skin": 3, "outfit": 3, "accent": 1}, true)
		GameState.loadout_changed.emit()
		await tour._frames(4)
		await _move(tour, "b14_look_sturdy_red", start, look, -72.0, [&"move_forward"], 44)
	if _want(tour, "b15_"):
		GameState.appearance.merge({"build": 1, "skin": 4, "outfit": 5, "accent": 4}, true)
		GameState.loadout_changed.emit()
		await tour._frames(4)
		await _move(tour, "b15_look_slim_beige", start, look, -72.0, [&"move_forward"], 44)
	GameState.appearance = saved
	GameState.loadout_changed.emit()
	await tour._frames(4)
	# 밤
	if _want(tour, "b16_"):
		await _place(tour, start, look, 22.5, -72.0)
		await _move(tour, "b16_night_walk_down", start, look, -72.0, [&"move_forward"], 44, 22.5)


static func _want(tour: Variant, prefix: String) -> bool:
	return String(tour.only) == "" or tour._matches(prefix)


static func _place(tour: Variant, p: Vector2, target: Vector2, hour: float, pitch_deg: float) -> void:
	var f: FieldWorld = tour.game.field
	f.day_night.advance_to(hour)
	var pl: Player = tour.game.player
	pl.global_position = f.terrain.point_at(p) + Vector3.UP * 0.05
	pl.velocity = Vector3.ZERO
	var d := Vector3(target.x, 0, target.y) - Vector3(p.x, 0, p.y)
	pl.yaw = atan2(-d.x, -d.z)
	pl.pitch = deg_to_rad(pitch_deg)
	pl.reset_physics_interpolation()
	f.fill_surroundings()
	await tour._frames(10)


static func _still(tour: Variant, shot_name: String, pitch_deg: float) -> void:
	if not _want(tour, shot_name.substr(0, 4)):
		return
	tour.game.player.pitch = deg_to_rad(pitch_deg)
	await tour._frames(30)
	await tour._shot(shot_name)


## 제자리에서 actions를 누른 채 frames만큼 움직이고 찍는다.
static func _move(tour: Variant, shot_name: String, p: Vector2, target: Vector2, pitch_deg: float, actions: Array,
		frames: int, hour: float = 10.0) -> void:
	if not _want(tour, shot_name.substr(0, shot_name.find("_") + 1)):
		return
	await _place(tour, p, target, hour, pitch_deg)
	for a: StringName in actions:
		Input.action_press(a)
	await tour._frames(frames)
	tour.game.player.pitch = deg_to_rad(pitch_deg)
	await tour._shot(shot_name)
	for a: StringName in actions:
		Input.action_release(a)
	await tour._frames(20)
