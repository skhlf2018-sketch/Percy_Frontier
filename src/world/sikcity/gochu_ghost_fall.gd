class_name GochuGhostFall
extends Node
## 식시티 이야기 연출(사장님 결정): 「추장추장 고~추장」이 떨어뜨린 고추장 무기(「고추장 항아리 산탄총」)가 어떤 식으로든 가방에
## 들어오면(GameState.weapon_bagged — 가방에 들어오는 한 곳) 그 자리에서 바닥이 꺼져 아래 「식#@싯2347..?티」로 떨어진다.
## 떨어지는 동안 유령이 나타나 그 무기를 가져가 버린다(가방에서 사라진다). 이 연출을 본 것(FLAG)이 저장에 남아야 이야기가 진행된다.
##  - 초~고추장을 이미 쓰러뜨린 캐릭터에게는 바닥이 꺼지지 않는다(그래도 고추장 무기는 가질 수 없다: 유령이 곧바로 가져간다).
##  - 연출 약 4.2초: 땅울림·금(0~0.6초) → 구멍으로 떨어진다(바위 굴 벽이 위로 스친다) → 유령이 나타나 무기를 낚아채
##    위로 날아가 사라진다(TAKE_AT) → 어두워지며 아래 지역에 떨어진다(MOVE_AT, Game.change_region) → 밝아진다.
##    그동안 조작을 막고 다치지 않는다. 건너뛰기는 없다. 저장도 막는다(Game.save_block_reason).
##  - 유령은 코드로 만든 오리지널 모양: 반투명한 푸르스름한 천을 뒤집어쓴 머리와 길게 끌리는 옷자락, 까만 눈 둘, 가는 팔 둘.

signal finished

## 이야기 표시(GameState.story_flags): 유령이 고추장 무기를 가져가는 연출을 봤다
const FLAG := &"gochu_ghost_seen"
const BOSS_ID := &"cho_gochujang"
const DURATION := 4.2
const FALL_AT := 0.6
const GHOST_AT := 1.3
const TAKE_AT := 2.3
const DARK_AT := 3.3
const MOVE_AT := 3.9
const FADE_IN := 0.8
const GRAVITY := 11.0
const SHAFT_DEPTH := 90.0
const SHAFT_RADIUS := 2.6

var game: Game
var item: WeaponItem
var t: float = 0.0
var taken: bool = false
var moved: bool = false
var _loadout_before: Dictionary = {}
var origin := Vector3.ZERO

var _cam: Camera3D
var _cam_start := Transform3D()
var _ghost: Node3D
var _ghost_mats: Array[StandardMaterial3D] = []
var _ghost_alpha: Array[float] = []
var _gun: Node3D
var _overlay: ColorRect
var _layer: CanvasLayer
var _debris: Array[Node3D] = []
var _after: float = 0.0
var _hud_was_visible: bool = true


# --- 규칙(화면 없이 쓴다) ---

## 유령 연출을 본 캐릭터인지(이야기가 진행됐는지)
static func seen() -> bool:
	return GameState.story_flag(FLAG)


## 고~추장이 고추장 무기를 떨어뜨려도 되는지: 초~고추장을 이미 쓰러뜨린 캐릭터에게는 떨어지지 않는다(본부장 해석, 사장님 확인 필요).
static func lure_allowed() -> bool:
	return not GameState.boss_defeated(BOSS_ID)


static func make_lure() -> WeaponItem:
	return SikDrops.named_item(SikDrops.CHIEF_LURE)


static func is_lure(it: WeaponItem) -> bool:
	return it != null and it.custom_name != "" and it.custom_name == SikDrops.lure_name()


## 이 무기가 가방에 들어오면 바닥이 꺼지는지
static func should_fall(it: WeaponItem) -> bool:
	return is_lure(it) and not GameState.boss_defeated(BOSS_ID)


## 유령이 고추장 무기를 가져간다: 가방·손·창고 어디에 있든 없애고, 연출을 본 것으로 남긴다.
## previous: 연출이 시작될 때 손에 들던 무기(칸→무기). 그 사이에 가방에서 고추장 무기를 손에 들었다면 그 칸을 원래 무기로 되돌린다.
static func take_lure(previous: Dictionary = {}) -> int:
	var n := GameState.remove_named_everywhere(SikDrops.lure_name(), previous)
	GameState.set_story_flag(FLAG)
	return n


# --- 연출 ---

func start(g: Game, it: WeaponItem) -> void:
	game = g
	item = it
	name = "GochuGhostFall"
	# 유령이 오기 전에 가방에서 고추장 무기를 손에 들어도 그 칸이 비지 않게, 지금 손에 든 무기를 기억해 둔다.
	_loadout_before = GameState.equipped.duplicate()
	var p := game.player
	origin = p.global_position
	p.input_enabled = false
	p.story_lock = true
	if game.menus:
		game.menus.close_all()
	p.camera_rig.add_trauma(0.5)
	_hud_was_visible = game.hud.visible if game.hud else false
	if game.hud:
		game.hud.visible = false
	Sfx.play_ui(&"boss_sting")
	GameEvents.notify("발밑의 땅이 우르르 울린다…!", GameEvents.NoticeKind.WARNING)
	_layer = CanvasLayer.new()
	_layer.layer = 90
	add_child(_layer)
	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_overlay)
	_build_crack()


func is_playing() -> bool:
	return not moved or _after < FADE_IN


func _process(delta: float) -> void:
	if game == null or not is_instance_valid(game):
		queue_free()
		return
	if moved:
		_after += delta
		_overlay.color.a = clampf(1.0 - _after / FADE_IN, 0.0, 1.0)
		if _after >= FADE_IN:
			_finish()
		return
	t += delta
	var p := game.player
	if t < FALL_AT:
		p.camera_rig.add_trauma(delta * 1.5)
	elif _cam == null:
		_begin_fall()
	if _cam:
		_update_fall()
	if _ghost == null and t >= GHOST_AT:
		_build_ghost()
	if _ghost:
		_update_ghost()
	if not taken and t >= TAKE_AT:
		_take()
	if t >= DARK_AT:
		_overlay.color.a = clampf((t - DARK_AT) / (MOVE_AT - DARK_AT), 0.0, 1.0)
	if t >= MOVE_AT:
		_land()


## 발밑의 금과 깨지는 흙: 깜깜한 구멍이 넓어지고 둘레의 흙 덩이가 튀어 오른다.
func _build_crack() -> void:
	var w := game.world
	var hole := MeshInstance3D.new()
	hole.name = "GhostFallHole"
	var cm := CylinderMesh.new()
	cm.top_radius = SHAFT_RADIUS
	cm.bottom_radius = SHAFT_RADIUS
	cm.height = 0.06
	hole.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.01, 0.008, 0.006)
	m.roughness = 1.0
	hole.material_override = m
	hole.position = origin + Vector3(0, 0.03, 0)
	hole.scale = Vector3(0.05, 1.0, 0.05)
	w.add_child(hole)
	var tw := hole.create_tween()
	tw.tween_property(hole, "scale", Vector3.ONE, FALL_AT)
	for i in 10:
		var a := TAU * float(i) / 10.0
		var r := MeshInstance3D.new()
		r.mesh = SikKit.rock(i % 4)
		r.scale = Vector3.ONE * (0.25 + 0.08 * float(i % 3))
		r.position = origin + Vector3(cos(a) * SHAFT_RADIUS * 0.8, 0.1, sin(a) * SHAFT_RADIUS * 0.8)
		w.add_child(r)
		_debris.append(r)


## 구멍으로 떨어지기 시작: 연출 카메라가 플레이어 눈에서 아래로 떨어진다. 둘레에 바위 굴 벽(안쪽 면)을 세운다.
func _begin_fall() -> void:
	var w := game.world
	var shaft := MeshInstance3D.new()
	shaft.name = "GhostFallShaft"
	var cm := CylinderMesh.new()
	cm.top_radius = SHAFT_RADIUS + 0.2
	cm.bottom_radius = SHAFT_RADIUS + 1.2
	cm.height = SHAFT_DEPTH
	cm.radial_segments = 24
	cm.rings = 12
	cm.cap_top = false
	cm.cap_bottom = true
	cm.flip_faces = true
	shaft.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.4, 0.33, 0.26)
	m.roughness = 1.0
	m.normal_enabled = true
	m.normal_texture = CreatureMaterials.normal_texture(&"stone")
	m.normal_scale = 1.4
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.6, 0.6)
	shaft.material_override = m
	shaft.position = origin + Vector3(0, -SHAFT_DEPTH * 0.5 - 0.05, 0)
	w.add_child(shaft)
	# 굴 벽의 횃불 같은 빛 대신 아래에서 올라오는 희미한 붉은 빛(땅 밑의 더 옛날 세상)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.55, 0.3)
	glow.light_energy = 1.2
	glow.omni_range = 40.0
	glow.position = origin + Vector3(0, -SHAFT_DEPTH + 6.0, 0)
	w.add_child(glow)
	var p := game.player
	_cam = Camera3D.new()
	_cam.name = "GhostFallCamera"
	_cam.fov = p.camera.fov
	_cam.near = 0.05
	w.add_child(_cam)
	_cam_start = p.camera.global_transform
	_cam.global_transform = _cam_start
	_cam.make_current()
	GameEvents.notify("바닥이 꺼졌다!", GameEvents.NoticeKind.WARNING)


func _fall_depth(at: float) -> float:
	var f := maxf(at - FALL_AT, 0.0)
	return 0.5 * GRAVITY * f * f


func _update_fall() -> void:
	var d := _fall_depth(t)
	var eye := Vector3(origin.x, _cam_start.origin.y - d, origin.z)
	# 떨어지면서 고개가 조금 숙여지다 유령 쪽(앞)을 본다.
	var yaw := game.player.yaw
	var pitch := lerpf(-0.6, -0.15, clampf((t - FALL_AT) / 1.0, 0.0, 1.0))
	_cam.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, sin(t * 7.0) * 0.03)), eye)
	for i in _debris.size():
		var r := _debris[i]
		if is_instance_valid(r):
			var k := 0.85 + 0.05 * float(i % 4)
			r.global_position.y = origin.y - _fall_depth(t) * k + 0.6 * float(i % 3) - 0.8


## 유령: 반투명한 푸르스름한 천(머리와 길게 끌리는 옷자락), 까만 눈 둘, 가는 팔 둘. 코드로 만든 오리지널 모양.
func _build_ghost() -> void:
	_ghost = make_ghost(_ghost_mats, _ghost_alpha)
	game.world.add_child(_ghost)
	_ghost.scale = Vector3.ONE * 0.75
	GameEvents.notify("…누군가 함께 떨어지고 있다?!", GameEvents.NoticeKind.WARNING)


## 유령 모양을 만든다(초~고추장을 되살리는 연출 ChoRevive도 같은 유령을 쓴다). 재질과 원래 투명도를 mats·alphas에 모아 준다
## (서서히 사라지게 할 때 쓴다). 크기는 부르는 쪽이 정한다.
static func make_ghost(mats: Array[StandardMaterial3D], alphas: Array[float]) -> Node3D:
	var g := Node3D.new()
	g.name = "Ghost"
	var cloth := Color(0.78, 0.9, 1.0)
	var head := _ghost_part(g, mats, alphas, SphereMesh.new(), cloth, 0.55)
	(head.mesh as SphereMesh).radius = 0.42
	(head.mesh as SphereMesh).height = 0.84
	head.position = Vector3(0, 0.55, 0)
	var robe := _ghost_part(g, mats, alphas, CylinderMesh.new(), cloth, 0.4)
	var rc := robe.mesh as CylinderMesh
	rc.top_radius = 0.4
	rc.bottom_radius = 0.75
	rc.height = 1.5
	robe.position = Vector3(0, -0.2, 0)
	for s: float in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.07
		em.height = 0.14
		eye.mesh = em
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.02, 0.02, 0.05)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		eye.material_override = mat
		mats.append(mat)
		alphas.append(1.0)
		eye.position = Vector3(s * 0.14, 0.62, 0.36)
		eye.scale = Vector3(1.0, 1.4, 0.6)
		g.add_child(eye)
		var arm := _ghost_part(g, mats, alphas, CapsuleMesh.new(), cloth, 0.45)
		(arm.mesh as CapsuleMesh).radius = 0.07
		(arm.mesh as CapsuleMesh).height = 0.8
		arm.position = Vector3(s * 0.45, 0.15, 0.25)
		arm.rotation = Vector3(-1.1, 0, s * 0.5)
	var light := OmniLight3D.new()
	light.name = "GhostLight"
	light.light_color = Color(0.6, 0.85, 1.0)
	light.light_energy = 1.4
	light.omni_range = 6.0
	g.add_child(light)
	return g


static func _ghost_part(g: Node3D, mats: Array[StandardMaterial3D], alphas: Array[float], mesh: PrimitiveMesh, col: Color,
		alpha: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.6
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mats.append(m)
	alphas.append(alpha)
	g.add_child(mi)
	return mi


func _update_ghost() -> void:
	var cam := _cam.global_transform if _cam else game.player.camera.global_transform
	var fwd := -cam.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP)
	var rise := 0.0
	var fade := 1.0
	if t < TAKE_AT:
		# 아래에서 솟아올라 눈앞으로 다가온다.
		var k := clampf((t - GHOST_AT) / (TAKE_AT - GHOST_AT), 0.0, 1.0)
		rise = lerpf(-4.0, -0.6, k)
		_ghost.global_position = cam.origin + fwd * lerpf(4.6, 3.0, k) + right * sin(t * 3.0) * 0.3 + Vector3.UP * rise
	else:
		# 무기를 낚아채고 위로 날아가며 사라진다.
		var k := clampf((t - TAKE_AT) / (DARK_AT - TAKE_AT + 0.4), 0.0, 1.0)
		rise = -0.6 + k * k * 14.0
		fade = 1.0 - k
		_ghost.global_position = cam.origin + fwd * (3.0 + k * 1.5) + Vector3.UP * rise
	_ghost.look_at(cam.origin, Vector3.UP, true)
	for i in _ghost_mats.size():
		_ghost_mats[i].albedo_color.a = _ghost_alpha[i] * fade
	if _gun and is_instance_valid(_gun):
		_gun.global_position = _ghost.global_position + Vector3(0, 0.05, 0) + fwd * -0.45
		_gun.rotation.z = t * 5.0


## 유령이 고추장 무기를 낚아챈다: 가방에서 사라지고, 이야기가 진행된 것으로 남긴다.
func _take() -> void:
	taken = true
	var n := take_lure(_loadout_before)
	_gun = _make_gun_visual()
	game.world.add_child(_gun)
	Sfx.play_ui(&"pickup")
	GameEvents.announce("유령이 「%s」을(를) 가져가 버렸다!" % SikDrops.lure_name(),
		"떨어지는 바닥 밑에서 나타난 유령이 무기를 낚아채 위로 사라졌다…", GameEvents.AnnounceKind.SYSTEM)
	if n == 0:
		push_warning("유령이 가져갈 고추장 무기가 가방에 없었다")


## 유령이 들고 가는 산탄총 모양(빨간 항아리가 달린 굵은 총열과 나무 개머리)
func _make_gun_visual() -> Node3D:
	var root := Node3D.new()
	root.name = "StolenLure"
	var parts := [
		[Vector3(0, 0, -0.35), Vector3(0.09, 0.09, 0.8), Color(0.2, 0.2, 0.22)],
		[Vector3(0, -0.04, 0.25), Vector3(0.1, 0.16, 0.45), Color(0.42, 0.28, 0.16)],
		[Vector3(0, 0.1, -0.1), Vector3(0.22, 0.22, 0.22), Color(0.62, 0.05, 0.03)],
	]
	for pr: Array in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = pr[1]
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = pr[2]
		m.emission_enabled = true
		m.emission = (pr[2] as Color) * 0.4
		mi.material_override = m
		mi.position = pr[0]
		root.add_child(mi)
	return root


## 아래 지역에 떨어진다(지역을 옮긴다). 연출 카메라는 옛 지역과 함께 사라지고 플레이어 카메라로 돌아온다.
func _land() -> void:
	moved = true
	_overlay.color.a = 1.0
	var p := game.player
	if not taken:
		_take()
	game.change_region(RegionDB.SIK_DEEP)
	p.camera.make_current()
	p.camera_rig.add_trauma(0.6)
	Sfx.play_ui(&"discover")
	GameEvents.notify("쿵! 아주 깊은 곳에 떨어졌다 — 길을 찾아 「고추장고추장 초~고추장」에게 가자", GameEvents.NoticeKind.INFO)


func _finish() -> void:
	var p := game.player
	if p and is_instance_valid(p):
		p.input_enabled = true
		p.story_lock = false
		p.camera.make_current()
	if game.hud and _hud_was_visible:
		game.hud.visible = true
	finished.emit()
	queue_free()
