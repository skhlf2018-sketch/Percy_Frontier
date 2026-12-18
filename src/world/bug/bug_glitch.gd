class_name BugGlitch
extends Node
## 8지역 「에#$이21^티*&!」의 글리치(사장님 결정: 이 지역의 모든 것에 화면·물체가 어긋나고 깨지는 효과를 조금씩).
## 한 곳(이 노드)에서 같은 방식으로 낸다 — 세기는 설정 「글리치 효과(8지역)」와 화질에 따라 줄어든다(0이면 끈다).
##  - 물체: 가까이 보이는 건물·집·나무·벽·글자판·몬스터·보스·전리품 가운데 하나의 가로 한 조각이 잠깐(0.12~0.26초) 옆으로
##    어긋나 보인다(같은 모양의 겹을 붙였다 뗀다 — bug_glitch_ghost 셰이더). 가끔은 그 조각만 보라·검정 체크무늬(그림 빠짐).
##    글자판(Label3D)은 잠깐 옆으로 몇 cm 밀린다.
##  - 화면: 몇 초에 한 번, 화면 위쪽이나 아래쪽의 가로 띠 하나가 아주 잠깐 옆으로 밀리고 색이 몇 픽셀 어긋난다(가운데 조준 자리는 비운다).
##  - 땅(bug_ground)·하늘(bug_sky)은 셰이더 안에서 느리게 어긋난다 — 여기서는 세기(glitch)만 넣는다.
## 눈 보호(사장님 규칙: 빠른 번쩍임 없음): 밝기를 더하지 않고(옮겨 그리거나 섞기만), 한 번 붙은 글리치는 사라질 때까지 모양이 그대로다.
## 새로 생기는 물체 글리치는 세기 1에서 1초에 평균 1.7번쯤(한 물체는 MIN_REPEAT초 안에 다시 안 걸린다), 화면 띠는 4~9초에 한 번.
## 지키는 것(또렷해야 하는 단서·표시는 건드리지 않는다): 전조 중인 몬스터, 보스의 진짜 체력 조각·좌표 오류 네모, 튀는 발판과
## 다음 자리 윤곽, 미로 벽의 이음매(뚫리는 벽 단서) — 미로 벽은 이음매 위쪽(윗부분)만 어긋난다, 늦게 그려지는 기둥의 바닥 점선,
## 전리품 빛기둥·이름표, 내 몸·무기, HUD(화면 띠는 HUD 아래 층이라 조준점·체력바·버튼 표시는 늘 또렷하다).

const GHOST_SHADER := preload("res://assets/shaders/bug_glitch_ghost.gdshader")
const SCREEN_SHADER := preload("res://assets/shaders/bug_screen_glitch.gdshader")
const SETTING := &"bug_glitch"
## 화질(낮음·보통·높음·최고)별 세기 배율
const QUALITY_MULT: Array[float] = [0.5, 0.75, 1.0, 1.0]
## 고정 물체를 담는 칸(m)
const GRID := 32.0
## 이 거리 안(카메라에서)의 보이는 물체만 글리치한다
const RANGE := 55.0
const MIN_RANGE := 2.5
## 새 물체 글리치 사이 간격(초, 세기 1) — 세기가 낮으면 길어진다
const OBJECT_GAP := Vector2(0.5, 1.0)
## 한 글리치가 붙어 있는 시간(초)
const OBJECT_TIME := Vector2(0.12, 0.26)
## 한꺼번에 붙어 있는 물체 글리치 수 상한
const MAX_ACTIVE := 3
## 같은 물체가 다시 걸리기까지(초)
const MIN_REPEAT := 2.0
## 몬스터·전리품을 고를 확률(나머지는 건물·나무·벽·글자판)
const DYNAMIC_CHANCE := 0.4
## 그림 빠짐(보라·검정 체크무늬) 확률
const CHECKER_CHANCE := 0.25
## 화면 띠: 간격·길이(초), 높이(화면 비율), 미는 양·색 어긋남(화면 너비 비율)
const SCREEN_GAP := Vector2(4.0, 9.0)
const SCREEN_TIME := Vector2(0.08, 0.16)
const SCREEN_BAND_H := Vector2(0.012, 0.035)
const SCREEN_SHIFT := Vector2(0.004, 0.012)
const SCREEN_SPLIT := 0.0018
## 화면 띠는 이 세로 범위(가운데 조준 자리) 밖에만 생긴다
const SCREEN_CLEAR := Vector2(0.3, 0.72)
## 미로 벽처럼 윗부분만 어긋나게 하는 물체의 표시(이 높이 비율 위쪽만)
const META_TOP_ONLY := &"glitch_top_only"
const TOP_ONLY_FROM := 0.72

var world: BugWorld
## 시험·확인용 셈
var objects_started: int = 0
var screen_started: int = 0
var labels_started: int = 0

var _grid: Dictionary = {}
var _material: ShaderMaterial
var _active: Array[Dictionary] = []
var _last_hit: Dictionary = {}
var _object_timer: float = 0.6
var _screen_timer: float = 3.0
var _screen_left: float = 0.0
var _screen_layer: CanvasLayer
var _screen_rect: ColorRect
var _screen_mat: ShaderMaterial
var _clock: float = 0.0
var _rng := RandomNumberGenerator.new()


func setup(p_world: BugWorld) -> void:
	world = p_world
	name = "Glitch"
	_material = ShaderMaterial.new()
	_material.shader = GHOST_SHADER
	_screen_layer = CanvasLayer.new()
	_screen_layer.name = "ScreenGlitch"
	# 3D 위, 화면 마무리(-5) 위, HUD(1층) 아래
	_screen_layer.layer = -4
	_screen_rect = ColorRect.new()
	_screen_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = SCREEN_SHADER
	_screen_rect.material = _screen_mat
	_screen_rect.visible = false
	_screen_layer.add_child(_screen_rect)
	add_child(_screen_layer)
	_rng.randomize()


## 고정 물체를 칸에 담는다. root 아래의 MeshInstance3D·Label3D 가운데 skip(노드나 그 조상)에 든 것은 뺀다.
## top_only에 든 물체는 윗부분만 어긋난다(미로 벽 — 이음매 단서를 가리지 않게).
func register_static(root: Node, skip: Array[Node] = [], top_only: Array[Node] = []) -> int:
	if root == null:
		return 0
	for n: Node in top_only:
		if is_instance_valid(n):
			n.set_meta(META_TOP_ONLY, true)
	var added := 0
	for n: Node in root.find_children("*", "", true, false):
		if not (n is MeshInstance3D or n is Label3D):
			continue
		if _skipped(n, skip):
			continue
		var n3 := n as Node3D
		if n3.top_level:
			continue
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var ab := mi.get_aabb()
			# 아주 작은 조각(점선·틈)은 뺀다.
			if ab.size.y < 0.25 and maxf(ab.size.x, ab.size.z) < 0.6:
				continue
		var key := _cell_of(n3.global_position)
		if not _grid.has(key):
			_grid[key] = []
		(_grid[key] as Array).append(n3)
		added += 1
	return added


static func _skipped(n: Node, skip: Array[Node]) -> bool:
	for s: Node in skip:
		if is_instance_valid(s) and (s == n or s.is_ancestor_of(n)):
			return true
	return false


static func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / GRID), floori(p.z / GRID))


## 지금 세기(0 끔 .. 1): 설정 × 화질
static func strength() -> float:
	var s := clampf(float(Settings.get_value(SETTING)), 0.0, 1.0)
	var q := clampi(RenderQuality.level(), 0, QUALITY_MULT.size() - 1)
	return s * QUALITY_MULT[q]


func active_count() -> int:
	return _active.size()


func screen_band_visible() -> bool:
	return _screen_rect != null and _screen_rect.visible


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _screen_rect:
		_screen_rect.visible = false
		_screen_left = 0.0


func _exit_tree() -> void:
	clear_all()


## 붙어 있는 글리치를 모두 떼고 화면 띠를 끈다.
func clear_all() -> void:
	for a: Dictionary in _active:
		_end(a)
	_active.clear()
	if _screen_rect:
		_screen_rect.visible = false
	_screen_left = 0.0


func _process(delta: float) -> void:
	step(delta)


## 화면 확인용(tools/bug_tour.gd): 물체 글리치 count개와 화면 띠 하나를 hold초 동안 한꺼번에 띄운다(평소 박자와 상관없이).
func debug_force(count: int, hold: float = 999.0) -> int:
	var n := 0
	for i in count * 3:
		if n >= count:
			break
		if _start_object():
			_active[_active.size() - 1].left = hold
			n += 1
	_screen_timer = 0.0
	_step_screen(0.0, maxf(strength(), 0.01))
	_screen_left = hold
	return n


## delta초 진행한다(시험에서 직접 부른다).
func step(delta: float) -> void:
	_clock += delta
	var s := strength()
	_push_shader_strength(s)
	# 끝난 글리치를 뗀다.
	var i := 0
	while i < _active.size():
		var a: Dictionary = _active[i]
		a.left = float(a.left) - delta
		if float(a.left) <= 0.0 or not is_instance_valid(a.src):
			_end(a)
			_active.remove_at(i)
			continue
		i += 1
	if s <= 0.01:
		clear_all()
		return
	_object_timer -= delta
	if _object_timer <= 0.0:
		_object_timer = _rng.randf_range(OBJECT_GAP.x, OBJECT_GAP.y) / s
		if _active.size() < MAX_ACTIVE:
			_start_object()
	_step_screen(delta, s)


func _push_shader_strength(s: float) -> void:
	if world == null:
		return
	if world.terrain and world.terrain.material:
		world.terrain.material.set_shader_parameter(&"glitch", s)
	if world.day_night and world.day_night.sky_material:
		world.day_night.sky_material.set_shader_parameter(&"glitch", s)


func _camera() -> Camera3D:
	var vp := get_viewport()
	return vp.get_camera_3d() if vp else null


## 빛을 받지 않는 겹이 그늘진 물체보다 밝게 튀지 않게 곱하는 값(낮 0.8 .. 밤 0.2)
func _light() -> float:
	if world and world.day_night is BugDayNight:
		return lerpf(0.8, 0.2, (world.day_night as BugDayNight).night_amount())
	return 0.8


# --- 물체 글리치 ---

func _start_object() -> bool:
	var cam := _camera()
	if cam == null:
		return false
	var target: Node3D = null
	if _rng.randf() < DYNAMIC_CHANCE:
		target = _pick_dynamic(cam)
	if target == null:
		target = _pick_static(cam)
	if target == null:
		return false
	_last_hit[target.get_instance_id()] = _clock
	if target is Label3D:
		_start_label(target as Label3D, cam)
	else:
		_start_ghost(target as MeshInstance3D, cam)
	return true


func _usable(n: Node3D, cam: Camera3D) -> bool:
	if not is_instance_valid(n) or not n.is_inside_tree() or not n.is_visible_in_tree():
		return false
	if _clock - float(_last_hit.get(n.get_instance_id(), -100.0)) < MIN_REPEAT:
		return false
	for a: Dictionary in _active:
		if a.src == n:
			return false
	var p := n.global_position
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		p = mi.global_transform * mi.get_aabb().get_center()
		# 늦게 그려지는 기둥처럼 보이는 거리 한도가 있으면 그 안에서만
		if mi.visibility_range_end > 0.0 and cam.global_position.distance_to(p) > mi.visibility_range_end:
			return false
	var d := cam.global_position.distance_to(p)
	if d > RANGE or d < MIN_RANGE:
		return false
	return cam.is_position_in_frustum(p)


func _pick_static(cam: Camera3D) -> Node3D:
	var c := _cell_of(cam.global_position)
	var near: Array[Node3D] = []
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var list: Array = _grid.get(c + Vector2i(dx, dz), [])
			for n: Variant in list:
				if is_instance_valid(n) and _usable(n as Node3D, cam):
					near.append(n as Node3D)
	if near.is_empty():
		return null
	return near[_rng.randi_range(0, near.size() - 1)]


## 몬스터(전조 중이 아닌)나 전리품의 몸 메시 하나
func _pick_dynamic(cam: Camera3D) -> Node3D:
	var pool: Array[Node3D] = []
	for e: Node in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var en := e as Enemy
		if en == null or not en.is_alive() or not en.is_visible_in_tree():
			continue
		if en.global_position.distance_to(cam.global_position) > RANGE or not en.telegraph_info().is_empty():
			continue
		if en is ErrorBoss and ((en as ErrorBoss).is_reaching() or (en as ErrorBoss).is_warp_warning()):
			continue
		pool.append(en)
	for pk: Node in get_tree().get_nodes_in_group(&"pickups"):
		var p3 := pk as Node3D
		if p3 and p3.global_position.distance_to(cam.global_position) <= RANGE:
			pool.append(p3)
	for _k in 6:
		if pool.is_empty():
			return null
		var idx := _rng.randi_range(0, pool.size() - 1)
		var owner_node := pool[idx]
		pool.remove_at(idx)
		var meshes := body_meshes(owner_node)
		while not meshes.is_empty():
			var j := _rng.randi_range(0, meshes.size() - 1)
			if _usable(meshes[j], cam):
				return meshes[j]
			meshes.remove_at(j)
	return null


## 글리치를 붙여도 되는 몸 메시(전조·단서·빛기둥은 뺀다): 위로 따로 떠 있는 것(top_level — 좌표 오류 네모 등),
## 보스의 진짜 체력 조각(「Shards」 아래), 전리품 빛기둥(「Beam」)은 뺀다.
static func body_meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.top_level or mi.name == &"Beam":
			continue
		var skip := false
		var p := mi.get_parent()
		while p and p != root:
			if p.name == &"Shards" or (p is Node3D and (p as Node3D).top_level):
				skip = true
				break
			p = p.get_parent()
		if not skip:
			out.append(mi)
	return out


func _start_ghost(src: MeshInstance3D, cam: Camera3D) -> void:
	var parent := src.get_parent()
	if parent == null:
		return
	var ab := src.global_transform * src.get_aabb()
	var h := maxf(ab.size.y, 0.05)
	var lo := ab.position.y
	var hi := ab.end.y
	if src.has_meta(META_TOP_ONLY):
		lo = ab.position.y + h * TOP_ONLY_FROM
	var band_h := clampf(h * _rng.randf_range(0.12, 0.3), 0.12, maxf(hi - lo, 0.12))
	var y0 := _rng.randf_range(lo, maxf(lo, hi - band_h))
	var right := cam.global_transform.basis.x
	var big := maxf(ab.size.x, ab.size.z)
	var amount := clampf(big * 0.06, 0.05, 0.32) * _rng.randf_range(0.7, 1.0)
	var shift := right * amount * (1.0 if _rng.randf() < 0.5 else -1.0)
	var mode := 1.0 if _rng.randf() < CHECKER_CHANCE else 0.0
	var g := MeshInstance3D.new()
	g.name = "GlitchGhost"
	g.mesh = src.mesh
	g.skin = src.skin
	g.skeleton = src.skeleton
	g.transform = src.transform
	g.material_override = _material
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	g.visibility_range_end = src.visibility_range_end
	g.visibility_range_end_margin = src.visibility_range_end_margin
	parent.add_child(g)
	g.set_instance_shader_parameter(&"glitch_shift", shift)
	g.set_instance_shader_parameter(&"glitch_band", Vector2(y0, y0 + band_h))
	g.set_instance_shader_parameter(&"glitch_mode", mode)
	g.set_instance_shader_parameter(&"glitch_base", _base_color(src))
	g.set_instance_shader_parameter(&"glitch_tint", Color(0.62, 0.2, 0.85) if _rng.randf() < 0.6 else Color(0.2, 0.75, 0.85))
	# 그림 빠짐(보라·검정)은 대비가 커서 더 옅게 덮는다(밝기 변화를 줄인다).
	g.set_instance_shader_parameter(&"glitch_alpha", 0.6 if mode > 0.5 else 0.85)
	g.set_instance_shader_parameter(&"glitch_light", _light())
	_active.append({"src": src, "ghost": g, "left": _rng.randf_range(OBJECT_TIME.x, OBJECT_TIME.y)})
	objects_started += 1


static func _base_color(src: MeshInstance3D) -> Color:
	var m: Material = src.material_override
	if m == null and src.mesh and src.mesh.get_surface_count() > 0:
		m = src.get_active_material(0)
	if m is BaseMaterial3D:
		var c := (m as BaseMaterial3D).albedo_color
		return Color(c.r, c.g, c.b, 1.0)
	return Color(0.55, 0.55, 0.58)


func _start_label(l: Label3D, cam: Camera3D) -> void:
	var off := cam.global_transform.basis.x * _rng.randf_range(0.05, 0.1) * (1.0 if _rng.randf() < 0.5 else -1.0)
	l.global_position += off
	_active.append({"src": l, "offset": off, "left": _rng.randf_range(OBJECT_TIME.x, OBJECT_TIME.y)})
	labels_started += 1


func _end(a: Dictionary) -> void:
	var g: Variant = a.get("ghost")
	if g != null and is_instance_valid(g):
		(g as Node).queue_free()
	if a.has("offset") and is_instance_valid(a.src):
		(a.src as Node3D).global_position -= a.offset as Vector3


# --- 화면 띠 ---

func _step_screen(delta: float, s: float) -> void:
	if _screen_rect == null:
		return
	if _screen_left > 0.0:
		_screen_left -= delta
		if _screen_left <= 0.0:
			_screen_rect.visible = false
		return
	# 낮은 화질에서는 화면 띠를 내지 않는다(화면을 한 번 더 읽어 무겁다).
	if RenderQuality.level() <= Settings.Quality.LOW:
		return
	_screen_timer -= delta
	if _screen_timer > 0.0:
		return
	_screen_timer = _rng.randf_range(SCREEN_GAP.x, SCREEN_GAP.y) / maxf(s, 0.25)
	var vp := get_viewport()
	if vp == null:
		return
	var size := vp.get_visible_rect().size
	var band_h := _rng.randf_range(SCREEN_BAND_H.x, SCREEN_BAND_H.y)
	var top := _rng.randf() < 0.5
	var y0 := _rng.randf_range(0.04, SCREEN_CLEAR.x - band_h) if top else _rng.randf_range(SCREEN_CLEAR.y, 0.96 - band_h)
	_screen_rect.position = Vector2(0.0, y0 * size.y)
	_screen_rect.size = Vector2(size.x, band_h * size.y)
	_screen_mat.set_shader_parameter(&"shift", _rng.randf_range(SCREEN_SHIFT.x, SCREEN_SHIFT.y) * s * (1.0 if _rng.randf() < 0.5 else -1.0))
	_screen_mat.set_shader_parameter(&"split", SCREEN_SPLIT * s)
	_screen_rect.visible = true
	_screen_left = _rng.randf_range(SCREEN_TIME.x, SCREEN_TIME.y)
	screen_started += 1
