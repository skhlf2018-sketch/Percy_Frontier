class_name RegionEncounters
extends Node3D
## 지역의 야외 무리(기획서 §14.5, §19.3)와 내비게이션: 퍼시 외곽권(FieldEncounters)과 세디아(DesertEncounters)가 이어받는다.
## 넓은 지역(수백 개 무리)에서도 불러오는 시간과 프레임당 CPU가 늘지 않게:
## - 무리는 처음부터 만들지 않는다(lazy). 플레이어가 SPAWN_DISTANCE 안으로 오면 만들고, 다치지 않은 무리는
##   DESPAWN_DISTANCE 밖으로 멀어지면 치운다(다시 와도 같은 모습). 싸웠거나 다친 무리는 멈춘 채로 남긴다.
## - 플레이어에게서 ACTIVE_DISTANCE보다 먼 무리는 멈춰 두어 계산을 아낀다.
## - 전멸한 무리는 휴식하면 다시 나타나고, 시간(EncounterGroup.RESPAWN_SECONDS: 등급별 10~30분)이 지나면
##   플레이어가 RESPAWN_DISTANCE보다 멀고 그 자리를 바라보고 있지 않을 때 저절로 다시 나타난다.
## - 낮과 밤이 바뀌면 시간을 타는 무리는 플레이어가 멀리 있고 보고 있지 않을 때 새 구성으로 바뀐다.
##   처음 그대로인 무리만 바꾼다(쓰러뜨린 무리를 바꾸면 쓰러뜨린 것이 곧바로 다시 생긴다).
## - 내비게이션 메시는 지도를 NAV_TILE 칸으로 나눠 무리가 있는 칸 가운데 플레이어 둘레의 것만 백그라운드에서 굽는다.
##   지역 전체를 읽지 않고 칸마다 지형 면·나무 밑동·건물만 모아 굽고, 멀어진 칸은 내려놓는다.

const NAV_TILE := 96.0
const NAV_REACH := 40.0
## 플레이어 둘레 이 거리 안의 칸만 굽는다(멀리 있는 무리는 멈춰 있으니 길이 필요 없다).
const STREAM_RADIUS := 200.0
## 이보다 먼 칸은 내려놓는다.
const UNLOAD_RADIUS := 340.0
const MAX_CONCURRENT_BAKES := 2
const EDGE_LINK_MARGIN := 1.3
const ACTIVE_DISTANCE := 120.0
## 무리를 만드는 거리와 (다치지 않은 무리를) 치우는 거리
const SPAWN_DISTANCE := 210.0
const DESPAWN_DISTANCE := 260.0
## 다시 생기는 시간은 EncounterGroup.RESPAWN_SECONDS 한 곳에서 정한다. 이 거리 안이면 다시 생기지 않는다.
const RESPAWN_DISTANCE := 90.0
const CHECK_INTERVAL := 0.5
## 걸어서 다가갈 때는 한 프레임에 무리 하나씩만 만든다(끊김 없이). 순간이동한 뒤에는 이 거리 안을 곧바로 만든다.
const IMMEDIATE_DISTANCE := ACTIVE_DISTANCE
const TELEPORT_DISTANCE := 40.0
## 내비게이션 원본으로 읽을 건물·장치 노드의 그룹
const NAV_SOURCE_GROUP := &"nav_source"
## 구운 칸을 내비게이션 지도에 넣는 계산을 백그라운드에서 한다(주 스레드가 멈추지 않게).
static var ASYNC_REGIONS := false

var groups: Array[EncounterGroup] = []
var regions: Array[NavigationRegion3D] = []
var focus: Node3D

var _world: RegionWorld
var _clock: float = 0.0
var _check: float = 0.0
var _baked: int = 0
var _was_night: bool = false
var _stale: Dictionary = {}
var _template: NavigationMesh
var _static_source: NavigationMeshSourceGeometryData3D
var _pending_tiles: Array[Rect2] = []
var _tiles: Dictionary = {}          # Rect2 → NavigationRegion3D(구웠거나 굽는 중)
var _baking: int = 0
var _last_check_pos := Vector2.INF
var _tasks: Array[int] = []
## 만들 차례를 기다리는 무리(가까운 것부터)
var _spawn_queue: Array[EncounterGroup] = []


# --- 하위 클래스가 정하는 것 ---

## 지역의 지형(내비게이션 지형 면)
func _terrain() -> TerrainGrid:
	return null


## rect 안의 나무 밑동·바위(내비게이션 장애물): (x, y, z, 반지름)
func _obstacles_in(_rect: Rect2) -> PackedVector4Array:
	return PackedVector4Array()


## 무리를 둘 때의 기본 설정(spread 등은 spec이 정한다)
func _default_drop() -> float:
	return 4.0


# --- 만들기 ---

## specs: [x, z, 구성, 설정] 목록(FieldLayout.ENCOUNTERS와 같은 형식, m 좌표)
func build_groups(world: RegionWorld, specs: Array) -> void:
	_world = world
	_was_night = _is_night()
	for spec: Array in specs:
		add_group(spec)
	_warm_species(specs)
	_setup_navigation()


## 이 지역에 사는 종의 모델 틀을 미리 만들어 둔다(걸어가다 처음 만나는 종을 그 자리에서 만들면 화면이 끊긴다).
static func _warm_species(specs: Array) -> void:
	var seen := {}
	for spec: Array in specs:
		for m: Array in spec[2]:
			var id := StringName(m[0])
			if seen.has(id):
				continue
			seen[id] = true
			var data := GameDB.enemy(id)
			if data:
				SpeciesModels.template(data.model_id)


## 무리 하나를 더한다(다른 시스템이 지역 크기 비율 좌표로 새 무리를 놓을 때도 쓴다). 플레이어가 가까이 오면 생긴다.
func add_group(spec: Array) -> EncounterGroup:
	var opts: Dictionary = spec[3]
	var g := EncounterGroup.new()
	var mix: Array = spec[2]
	g.name = "Enc_%s_%d" % [String((mix[0] as Array)[0]), groups.size()]
	g.mix = mix
	g.ambush = bool(opts.get("ambush", false))
	g.condition = String(opts.get("cond", ""))
	g.is_night = _is_night
	var total := 0
	for m: Array in mix:
		total += int(m[1])
	g.spread = float(opts.get("spread", 3.0 if total > 1 else 0.0))
	g.drop_height = float(opts.get("drop", _default_drop()))
	g.perch = float(opts.get("perch", 0.0))
	g.lazy = true
	g.spawn_gate = _near_enough
	var t := _terrain()
	var p := Vector2(float(spec[0]), float(spec[1]))
	g.position = t.point_at(p) if t else Vector3(p.x, 0.0, p.y)
	g.rotation.y = randf() * TAU
	add_child(g)
	groups.append(g)
	if _world and _world.is_node_ready():
		_world.register_contents(g)
	return g


func _is_night() -> bool:
	return _world != null and _world.day_night != null and _world.day_night.is_night()


func _focus_2d() -> Vector2:
	if focus and is_instance_valid(focus):
		return Vector2(focus.global_position.x, focus.global_position.z)
	return Vector2.INF


func _near_enough(g: EncounterGroup) -> bool:
	var p := _focus_2d()
	if p == Vector2.INF:
		return false
	return Vector2(g.global_position.x, g.global_position.z).distance_to(p) < SPAWN_DISTANCE


# --- 내비게이션 ---

## 건물·장치 같은 고정 충돌체는 한 번만 읽어 두고, 칸은 플레이어 가까운 것부터 필요할 때 굽는다.
func _setup_navigation() -> void:
	_template = NavigationMesh.new()
	_template.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	_template.geometry_collision_mask = CombatLayers.WORLD
	_template.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	_template.geometry_source_group_name = NAV_SOURCE_GROUP
	_template.agent_radius = 0.5
	_template.agent_height = 1.5
	_template.agent_max_climb = 0.5
	_template.agent_max_slope = 42.0
	# 칸은 가장자리가 에이전트 반지름만큼 깎여 이웃 칸과 1m 벌어진다. 지도의 가장자리 잇기 여유를 넓혀 이어 준다.
	NavigationServer3D.map_set_edge_connection_margin(_world.get_world_3d().navigation_map, EDGE_LINK_MARGIN)
	_static_source = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(_template, _static_source, _world)
	for area: Rect2 in nav_areas():
		_pending_tiles.append(area)
	_stream_tiles()


## 무리 둘레 NAV_REACH 안에 걸치는 지도 칸들(서로 겹치지 않고 가장자리로 맞닿는다).
func nav_areas() -> Array[Rect2]:
	var cells := {}
	for g in groups:
		var c := g.global_position
		var x0 := floori((c.x - NAV_REACH) / NAV_TILE)
		var x1 := floori((c.x + NAV_REACH) / NAV_TILE)
		var z0 := floori((c.z - NAV_REACH) / NAV_TILE)
		var z1 := floori((c.z + NAV_REACH) / NAV_TILE)
		for x in range(x0, x1 + 1):
			for z in range(z0, z1 + 1):
				cells[Vector2i(x, z)] = true
	var areas: Array[Rect2] = []
	var keys := cells.keys()
	keys.sort()
	for k: Vector2i in keys:
		areas.append(Rect2(k.x * NAV_TILE, k.y * NAV_TILE, NAV_TILE, NAV_TILE))
	return areas


func _stream_origin() -> Vector2:
	var p := _focus_2d()
	return p if p != Vector2.INF else _default_origin()


## 플레이어가 아직 없을 때 먼저 굽는 자리
func _default_origin() -> Vector2:
	return Vector2.ZERO


## 플레이어 둘레 STREAM_RADIUS 안의 칸을 가까운 것부터 굽는다(한 번에 둘까지). 먼 칸은 내려놓는다.
func _stream_tiles() -> void:
	# 지역을 떠난 뒤(트리 밖)에는 새 굽기 작업을 시작하지 않는다: _exit_tree가 이미 끝나 그 작업을 기다려 주지 않으므로
	# 작업 스레드가 지워진 지역 노드를 읽게 된다(지역 이동 중 에러·엔진 죽음, 주임이 찾음).
	if _template == null or not is_inside_tree():
		return
	var origin := _stream_origin()
	for area: Rect2 in _tiles.keys():
		if area.get_center().distance_to(origin) > UNLOAD_RADIUS:
			var region: NavigationRegion3D = _tiles[area]
			_tiles.erase(area)
			if is_instance_valid(region):
				regions.erase(region)
				region.queue_free()
			_pending_tiles.append(area)
	if _pending_tiles.is_empty():
		return
	_pending_tiles.sort_custom(func(a: Rect2, b: Rect2) -> bool:
		return a.get_center().distance_squared_to(origin) < b.get_center().distance_squared_to(origin))
	while _baking < MAX_CONCURRENT_BAKES and not _pending_tiles.is_empty():
		var area: Rect2 = _pending_tiles[0]
		if area.get_center().distance_to(origin) > STREAM_RADIUS:
			break
		_pending_tiles.remove_at(0)
		var region := NavigationRegion3D.new()
		region.name = "Nav_%d_%d" % [int(area.position.x), int(area.position.y)]
		add_child(region)
		# 칸이 많아도 구운 결과가 곧바로 지도에 들어가도록 구역 갱신을 주 스레드에서 한다.
		NavigationServer3D.region_set_use_async_iterations(region.get_region_rid(), ASYNC_REGIONS)
		regions.append(region)
		_tiles[area] = region
		_baking += 1
		var obstacles := _obstacles_in(area.grow(4.0))
		_tasks.append(WorkerThreadPool.add_task(_prepare_tile.bind(area, region.get_instance_id(), obstacles, _terrain()), false, "내비게이션 칸"))


## (작업 스레드) 칸 하나의 원본: 고정 충돌체 + 지형 면 + 나무 밑동·바위 상자
## 지형은 주 스레드에서 미리 꺼내 넘긴다(작업 스레드가 지역 노드를 건드리면 지역을 떠나는 순간 엔진이 죽을 수 있다).
func _prepare_tile(area: Rect2, region_id: int, obstacles: PackedVector4Array, t: TerrainGrid) -> void:
	var nm: NavigationMesh = _template.duplicate()
	nm.filter_baking_aabb = AABB(Vector3(area.position.x, -40.0, area.position.y), Vector3(area.size.x, 160.0, area.size.y))
	var source := NavigationMeshSourceGeometryData3D.new()
	source.merge(_static_source)
	if t:
		t.add_nav_faces(source, area.grow(4.0))
	if not obstacles.is_empty():
		source.add_faces(_obstacle_faces(obstacles), Transform3D.IDENTITY)
	_start_bake.call_deferred(region_id, nm, source)


## 장애물을 세로로 선 상자(옆면과 윗면)로 바꾼다.
static func _obstacle_faces(obstacles: PackedVector4Array) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for o in obstacles:
		var r := o.w
		var y0 := o.y - 0.5
		var y1 := o.y + 3.0
		var c := [Vector2(o.x - r, o.z - r), Vector2(o.x + r, o.z - r), Vector2(o.x + r, o.z + r), Vector2(o.x - r, o.z + r)]
		for i in 4:
			var a: Vector2 = c[i]
			var b: Vector2 = c[(i + 1) % 4]
			faces.append_array([Vector3(a.x, y0, a.y), Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y),
				Vector3(a.x, y0, a.y), Vector3(b.x, y1, b.y), Vector3(b.x, y0, b.y)])
		var p0: Vector2 = c[0]
		var p1: Vector2 = c[1]
		var p2: Vector2 = c[2]
		var p3: Vector2 = c[3]
		faces.append_array([Vector3(p0.x, y1, p0.y), Vector3(p1.x, y1, p1.y), Vector3(p2.x, y1, p2.y),
			Vector3(p0.x, y1, p0.y), Vector3(p2.x, y1, p2.y), Vector3(p3.x, y1, p3.y)])
	return faces


## 지역을 떠나는 사이 칸이 지워졌을 수 있어 노드 대신 인스턴스 번호로 받는다.
func _start_bake(region_id: int, nm: NavigationMesh, source: NavigationMeshSourceGeometryData3D) -> void:
	_finish_done_tasks()
	var region := instance_from_id(region_id) as NavigationRegion3D
	if region == null or not is_inside_tree():
		_baking -= 1
		return
	NavigationServer3D.bake_from_source_geometry_data_async(nm, source, _on_baked.bind(region_id, nm))


## 끝난 작업을 정리한다(작업 스레드에 맡긴 일은 끝을 확인해야 자원이 풀린다).
func _finish_done_tasks() -> void:
	for id in _tasks.duplicate():
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			_tasks.erase(id)


func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()


## 굽는 사이 칸이 지워졌을 수 있어 인스턴스 번호로 받는다(지워진 노드를 묶으면 이 함수가 불리지 않아 굽기가 영영 멈춘다).
func _on_baked(region_id: int, nm: NavigationMesh) -> void:
	var region := instance_from_id(region_id) as NavigationRegion3D
	if region != null:
		region.navigation_mesh = nm
	_baked += 1
	_baking -= 1
	if is_inside_tree():
		_stream_tiles.call_deferred()


func baked_count() -> int:
	return _baked


## 플레이어 둘레의 칸을 모두 구웠는지
func is_baked() -> bool:
	if _baking > 0:
		return false
	var origin := _stream_origin()
	for area in _pending_tiles:
		if area.get_center().distance_to(origin) <= STREAM_RADIUS:
			return false
	return true


# --- 무리 살피기 ---

## 지금 만들어 둔 무리 수
func spawned_count() -> int:
	var n := 0
	for g in groups:
		if g.spawned:
			n += 1
	return n


## 플레이어 둘레의 무리를 곧바로 모두 만든다(지역에 들어올 때·공명 이동한 뒤처럼 화면이 바뀌는 때).
func fill_now() -> void:
	_check = 0.0
	_update(SPAWN_DISTANCE)


func _process(delta: float) -> void:
	_clock += delta
	_check -= delta
	if focus == null or not is_instance_valid(focus):
		return
	_spawn_next()
	var p := _focus_2d()
	var first := _last_check_pos == Vector2.INF
	var jumped := not first and p.distance_to(_last_check_pos) > TELEPORT_DISTANCE
	if _check > 0.0 and not jumped and not first:
		return
	# 처음(불러올 때)에는 둘레 전부를, 순간이동하면 바로 곁을 곧바로 만든다. 나머지는 한 프레임에 하나씩.
	_update(SPAWN_DISTANCE if first else (IMMEDIATE_DISTANCE if jumped else 0.0))


## immediate: 이 거리 안의 새 무리는 곧바로 만든다(0이면 모두 한 프레임에 하나씩).
func _update(immediate: float) -> void:
	_check = CHECK_INTERVAL
	_stream_tiles()
	var p := _focus_2d()
	if p == Vector2.INF:
		return
	_last_check_pos = p
	var night := _is_night()
	if night != _was_night:
		_was_night = night
		for g in groups:
			if g.has_time_condition():
				_stale[g] = true
	var to_spawn: Array = []
	var now := GameState.play_time
	for g in groups:
		var d := Vector2(g.global_position.x, g.global_position.z).distance_to(p)
		if not g.spawned:
			_stale.erase(g)
			if d < SPAWN_DISTANCE:
				to_spawn.append([d, g])
			continue
		# 낮·밤이 바뀐 무리는 플레이어가 멀리 있고 보고 있지 않을 때 새 구성으로 바꾼다(처음 그대로인 무리만).
		if _stale.has(g) and not g.is_engaged():
			if not g.is_pristine():
				_stale.erase(g)
			elif d > RESPAWN_DISTANCE and not g.seen_by(focus, RESPAWN_DISTANCE):
				_stale.erase(g)
				g.reset()
				continue
		# 다치지 않은 먼 무리는 치운다(다시 오면 그대로 다시 만든다).
		if d > DESPAWN_DISTANCE and g.is_pristine():
			g.despawn_all()
			continue
		# 멀리 있는 무리는 멈춰 둔다(교전 중인 무리는 그대로).
		var active := d < ACTIVE_DISTANCE or g.is_engaged()
		for e in g.members:
			if is_instance_valid(e):
				e.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
		# 전멸한 무리는 시간이 지나고 플레이어가 멀리 있고 보고 있지 않으면 다시 나타난다.
		g.update_wiped(now)
		if g.respawn_due(now) and not g.seen_by(focus, RESPAWN_DISTANCE):
			g.reset()
	to_spawn.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	_spawn_queue.clear()
	for item: Array in to_spawn:
		var g: EncounterGroup = item[1]
		if float(item[0]) < immediate:
			_spawn_group(g, p)
		else:
			_spawn_queue.append(g)


func _spawn_next() -> void:
	var p := _focus_2d()
	while not _spawn_queue.is_empty():
		var g: EncounterGroup = _spawn_queue.pop_front()
		if not is_instance_valid(g) or g.spawned:
			continue
		if Vector2(g.global_position.x, g.global_position.z).distance_to(p) >= SPAWN_DISTANCE:
			continue
		_spawn_group(g, p)
		return


func _spawn_group(g: EncounterGroup, p: Vector2) -> void:
	g.spawn_all()
	var active := Vector2(g.global_position.x, g.global_position.z).distance_to(p) < ACTIVE_DISTANCE
	for e in g.members:
		if is_instance_valid(e):
			e.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


## 휴식: 낮·밤 바뀜 기록을 지운다(무리와 전멸 기록은 GameWorld.reset_all_encounters가 다시 놓고 지운다).
func on_rest() -> void:
	_stale.clear()
