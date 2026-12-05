class_name DesertEncounters
extends Node3D
## 세디아의 야외 무리(기획서 §14.5, §19.3). FieldEncounters와 같은 규칙:
## - 휴식하면 모두 다시 나타나고, 쓰러지면 교전 중이던 무리만 처음으로 돌아간다(GameWorld).
## - 멀리 떨어진 무리는 멈춰 두고, 전멸한 무리는 플레이어가 멀리 있으면 시간이 지나 다시 나타난다.
## - 낮·밤이 바뀌면 시간을 타는 무리(밤의 미라)는 플레이어가 멀리 있을 때 새 구성으로 바뀐다.
## 내비게이션은 지역이 작아(320m) 네 칸으로 나눠 백그라운드에서 한 번에 굽는다.

const NAV_TILE := 160.0
const ACTIVE_DISTANCE := 110.0
const RESPAWN_TIME := 240.0
const RESPAWN_DISTANCE := 80.0
const CHECK_INTERVAL := 1.0

var groups: Array[EncounterGroup] = []
var regions: Array[NavigationRegion3D] = []
var focus: Node3D

var _desert: DesertWorld
var _cleared_at: Dictionary = {}
var _clock: float = 0.0
var _check: float = 0.0
var _baked: int = 0
var _baking: int = 0
var _was_night: bool = false
var _stale: Dictionary = {}


func build(desert: DesertWorld) -> void:
	_desert = desert
	_was_night = _is_night()
	var i := 0
	for spec: Array in DesertLayout.ENCOUNTERS:
		var opts: Dictionary = spec[3]
		var g := EncounterGroup.new()
		var mix: Array = spec[2]
		g.name = "Enc_%s_%d" % [String((mix[0] as Array)[0]), i]
		g.mix = mix
		g.ambush = bool(opts.get("ambush", false))
		g.condition = String(opts.get("cond", ""))
		g.is_night = _is_night
		var total := 0
		for m: Array in mix:
			total += int(m[1])
		g.spread = float(opts.get("spread", 3.0 if total > 1 else 0.0))
		g.position = desert.terrain.point_at(Vector2(float(spec[0]), float(spec[1])))
		g.rotation.y = randf() * TAU
		add_child(g)
		groups.append(g)
		i += 1
	_bake_navigation(desert)


func _is_night() -> bool:
	return _desert != null and _desert.day_night != null and _desert.day_night.is_night()


func _bake_navigation(desert: DesertWorld) -> void:
	var template := NavigationMesh.new()
	template.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	template.geometry_collision_mask = CombatLayers.WORLD
	template.agent_radius = 0.5
	template.agent_height = 1.5
	template.agent_max_climb = 0.5
	template.agent_max_slope = 42.0
	NavigationServer3D.map_set_edge_connection_margin(desert.get_world_3d().navigation_map, 1.3)
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(template, source, desert)
	for zi in 2:
		for xi in 2:
			var area := Rect2(-DesertLayout.HALF_SIZE + xi * NAV_TILE, -DesertLayout.HALF_SIZE + zi * NAV_TILE, NAV_TILE, NAV_TILE)
			var region := NavigationRegion3D.new()
			region.name = "Nav_%d_%d" % [xi, zi]
			add_child(region)
			NavigationServer3D.region_set_use_async_iterations(region.get_region_rid(), false)
			regions.append(region)
			var nm: NavigationMesh = template.duplicate()
			nm.filter_baking_aabb = AABB(Vector3(area.position.x, -20.0, area.position.y), Vector3(area.size.x, 100.0, area.size.y))
			_baking += 1
			NavigationServer3D.bake_from_source_geometry_data_async(nm, source, _on_baked.bind(region, nm))


func _on_baked(region: NavigationRegion3D, nm: NavigationMesh) -> void:
	if is_instance_valid(region):
		region.navigation_mesh = nm
	_baked += 1
	_baking -= 1


func is_baked() -> bool:
	return _baking <= 0 and _baked >= regions.size()


func _process(delta: float) -> void:
	_clock += delta
	_check -= delta
	if _check > 0.0 or focus == null or not is_instance_valid(focus):
		return
	_check = CHECK_INTERVAL
	var p := focus.global_position
	var night := _is_night()
	if night != _was_night:
		_was_night = night
		for g in groups:
			if g.has_time_condition():
				_stale[g] = true
	for g in groups:
		var d := Vector2(p.x - g.global_position.x, p.z - g.global_position.z).length()
		if _stale.has(g) and d > RESPAWN_DISTANCE and not g.is_engaged():
			_stale.erase(g)
			g.reset()
		var active := d < ACTIVE_DISTANCE or g.is_engaged()
		for e in g.members:
			if is_instance_valid(e):
				e.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
		if g.alive_count() == 0:
			if not _cleared_at.has(g):
				_cleared_at[g] = _clock
			elif _clock - float(_cleared_at[g]) >= RESPAWN_TIME and d > RESPAWN_DISTANCE:
				_cleared_at.erase(g)
				g.reset()
		else:
			_cleared_at.erase(g)
