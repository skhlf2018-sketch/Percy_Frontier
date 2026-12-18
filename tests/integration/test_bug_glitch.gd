extends TestCase
## 8지역 「에#$이21^티*&!」의 글리치(BugGlitch)와 보라·검정 조각, 기다려 주는 발판 표시, 「지켰다!」 화면.
## 눈 보호(사장님 규칙: 빠른 번쩍임 없음): 새 물체 글리치는 1초에 평균 2번 아래, 한꺼번에 MAX_ACTIVE개 아래,
## 화면 띠는 4초에 한 번 아래이고 한 번에 SCREEN_TIME 안에 꺼진다. 단서(발판·미로 이음매·기둥 점선)에는 붙지 않는다.

const GAME := preload("res://src/main/game.tscn")
const SEVEN: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang",
	&"warden_chief"]

var game: Game


func before_each() -> void:
	Settings.load_settings("user://test_bug_glitch.cfg")
	GameState.reset_session()


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	await wait_frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_bug_glitch.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(checkpoint: String = "Supply_save_village") -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = preload("res://tests/integration/test_city.gd").doc_with(SEVEN, RegionDB.BUG, checkpoint)
	runner.add_child(game)
	await wait_physics_frames(4)


## 미로 남쪽 입구 앞에서 미로를 바라본다(벽·이음매·나무가 많이 보이는 자리).
func _face_maze() -> void:
	var bw := game.bugworld
	var pl := game.player
	var at := Vector2(-174, -146)
	pl.global_position = bw.ground_point(at) + Vector3.UP * 0.05
	var dir := Vector2(-178, -200) - at
	pl.yaw = atan2(-dir.x, -dir.y)
	pl.pitch = 0.0
	pl.reset_physics_interpolation()
	await wait_frames(3)


func test_glitch_rates_stay_gentle_and_skip_clues() -> void:
	await _start()
	await _face_maze()
	var g := game.bugworld.glitch
	assert_true(g != null, "8지역에 글리치가 있다")
	var clues: Array[Node] = []
	var decor := game.bugworld.decor
	for pad in decor.hop_pads:
		clues.append(pad)
	clues.append_array(decor.maze_seams)
	clues.append_array(decor.pillar_marks)
	var seconds := 60.0
	var dt := 1.0 / 60.0
	var max_active := 0
	var band_frames := 0
	var longest_band := 0
	var bad_clue := 0
	var top_only_low := 0
	var steps := int(seconds / dt)
	for i in steps:
		g.step(dt)
		max_active = maxi(max_active, g.active_count())
		if g.screen_band_visible():
			band_frames += 1
			longest_band = maxi(longest_band, band_frames)
		else:
			band_frames = 0
		for a: Dictionary in g._active:
			var src: Node = a.src
			for c: Node in clues:
				if c == src or c.is_ancestor_of(src):
					bad_clue += 1
			var ghost: Variant = a.get("ghost")
			if ghost != null and src.has_meta(BugGlitch.META_TOP_ONLY):
				var band: Vector2 = (ghost as MeshInstance3D).get_instance_shader_parameter(&"glitch_band")
				var ab := (src as MeshInstance3D).global_transform * (src as MeshInstance3D).get_aabb()
				if band.x < ab.position.y + ab.size.y * BugGlitch.TOP_ONLY_FROM - 0.01:
					top_only_low += 1
	var per_sec := float(g.objects_started + g.labels_started) / seconds
	print("[글리치] 세기 %.2f · 화질 %d" % [BugGlitch.strength(), RenderQuality.level()])
	print("[글리치] 60초: 물체 %d · 글자판 %d · 화면 띠 %d · 최대 동시 %d · 가장 긴 띠 %d프레임" % [g.objects_started,
		g.labels_started, g.screen_started, max_active, longest_band])
	assert_true(g.objects_started + g.labels_started > 10, "미로 앞에서 물체 글리치가 일어난다 (%d)" % (g.objects_started + g.labels_started))
	assert_true(per_sec <= 2.0, "새 물체 글리치는 1초에 2번 아래 (%.2f)" % per_sec)
	assert_true(max_active <= BugGlitch.MAX_ACTIVE, "한꺼번에 %d개 아래 (%d)" % [BugGlitch.MAX_ACTIVE, max_active])
	assert_true(g.screen_started >= 1 and g.screen_started <= int(seconds / BugGlitch.SCREEN_GAP.x) + 1,
		"화면 띠는 4초에 한 번 아래 (%d)" % g.screen_started)
	assert_true(longest_band <= int(ceil(BugGlitch.SCREEN_TIME.y * 60.0)) + 1, "화면 띠는 잠깐만 (%d프레임)" % longest_band)
	assert_eq(bad_clue, 0, "단서(발판·이음매·기둥 점선)에는 글리치가 안 붙는다")
	assert_eq(top_only_low, 0, "미로 벽은 윗부분만 어긋난다(이음매를 가리지 않는다)")


func test_glitch_setting_zero_turns_everything_off() -> void:
	await _start()
	await _face_maze()
	var g := game.bugworld.glitch
	for i in 120:
		g.step(1.0 / 60.0)
	Settings.set_value(&"bug_glitch", 0.0)
	g.step(1.0 / 60.0)
	assert_eq(g.active_count(), 0, "0%면 붙어 있던 글리치도 바로 뗀다")
	assert_false(g.screen_band_visible(), "0%면 화면 띠도 없다")
	var before := g.objects_started
	for i in 600:
		g.step(1.0 / 60.0)
	assert_eq(g.objects_started, before, "0%면 새 글리치가 없다")
	assert_eq(float(game.bugworld.terrain.material.get_shader_parameter(&"glitch")), 0.0, "땅 글리치도 끈다")


func test_ghosts_are_removed_and_checker_shards_reset_on_leave() -> void:
	await _start()
	await _face_maze()
	assert_true(HoloShards.checker_region, "8지역에서는 조각이 보라·검정")
	var g := game.bugworld.glitch
	for i in 300:
		g.step(1.0 / 60.0)
	g.clear_all()
	await wait_frames(2)
	assert_eq(game.bugworld.find_children("GlitchGhost", "MeshInstance3D", true, false).size(), 0, "뗀 겹은 남지 않는다")
	game.queue_free()
	await wait_frames(2)
	assert_false(HoloShards.checker_region, "8지역을 떠나면 다시 빨간 홀로그램")


func test_waiting_pad_shows_mark_only_while_it_waits() -> void:
	var pad := HopPad.new().setup(Vector3(0, 0, 0), Vector3(6, 0, 0))
	runner.add_child(pad)
	var rider := Node3D.new()
	runner.add_child(rider)
	rider.global_position = Vector3(0, 0.1, 0)
	var p := BugLayout.HOP_PERIOD
	pad.update_clock(p * 0.5, rider)
	assert_false(pad.wait_mark_shown(), "그냥 서 있을 때는 표시가 없다")
	pad.update_clock(p * 1.01, rider)
	assert_true(pad.held, "박자가 바뀌는 순간 서 있으면 기다린다")
	assert_true(pad.wait_mark_shown(), "기다려 주는 동안 표시가 보인다")
	rider.global_position = Vector3(20, 0.1, 0)
	pad.update_clock(p * 1.2, rider)
	assert_false(pad.wait_mark_shown(), "내려서면 표시가 꺼진다")
	pad.queue_free()
	rider.queue_free()


func test_steal_hud_switches_to_guarded() -> void:
	var hud := StolenButtonsHud.new()
	runner.add_child(hud)
	var sb := StolenButtons.new()
	hud.set_state(sb, true, 0.4, false)
	assert_false(hud.guarded, "구르기 전에는 경고")
	hud.set_state(sb, true, 0.6, true)
	assert_true(hud.guarded, "구르면 그 순간 「지켰다!」")
	hud.set_state(sb, false, -1.0, false)
	assert_true(hud.visible, "전조가 끝난 뒤에도 잠깐 「지켰다!」가 남는다")
	hud.queue_free()
