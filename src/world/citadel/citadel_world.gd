class_name CitadelWorld
extends RegionWorld
## 포르스 시티의 실내 구역 「기계성」 안(RegionDB.CITADEL). 도시 북쪽 성문으로 들어온다. 설계는 CitadelLayout:
## 남쪽 입구 → 톱니 홀(로봇) → 화살 복도 1(발판·벽 발사기) → 꺼지는 바닥의 방 → 화살 복도 2(엇갈린 발사기·반쪽 함정)
## → 왕좌의 방 앞(거점) → 왕좌의 방(보스 「파멸된 로봇」, RuinedRobotArena). 왕좌 옆에 5지역 파레고로 가는 포탈이 있다
## (보스를 쓰러뜨린 캐릭터에게만 보인다).
## - 안은 어둡다. 벽의 빛줄(붉은 빛은 함정 구역, 푸른 빛은 그 밖)과 천장 등이 비춘다(CitadelDayNight는 시계만 이어 간다).
## - 거점 둘: 입구 「기계성 입구」(부활·저장), 왕좌의 방 문 앞 「왕좌의 방 앞」.
## - 바닥은 2.5m 쇠판을 깔았다. 그 가운데 몇 장은 꺼지는 바닥(FallTrap)이다 — 둘레 판과 똑같이 생겼고 색이 아주 미세하게 다르며,
##   1.5초마다 빨간 반짝임이 짧게 번쩍인다(사장님 결정 2026-12).
## - 지도는 방 그림(1픽셀 = 0.5m)이고 가 본 곳만 드러난다(함정은 지도에 나오지 않는다). 나침반의 보스 해골은 안에서는 보이지 않는다.

const MAP_REVEAL_RADIUS := 12.0
const MAP_PX := 0.5
const RESPAWN_DISTANCE := 30.0
const STEEL := Color(0.24, 0.25, 0.28)
const STEEL_DARK := Color(0.14, 0.15, 0.17)
const FLOOR_COL := Color(0.3, 0.31, 0.33)

var layout: CitadelLayout
var arena: RuinedRobotArena
var exit_door: RegionDoor
## 왕좌 옆의 파레고 포탈(「파멸된 로봇」을 쓰러뜨린 캐릭터에게만 보인다, ParegoWorld.place_entry_portal)
var parego_portal: RegionPortal
var gate_supply: SupplyPoint
var ante_supply: SupplyPoint
var groups: Array[EncounterGroup] = []
var fall_traps: Array[FallTrap] = []
var arrow_traps: Array[ArrowTrap] = []
var plates: Array[PressurePlate] = []
var nav_region: NavigationRegion3D

var _current_area: StringName = &""
var _area_timer: float = 0.0
var _map_texture: ImageTexture
var _check: float = 0.0
var _baking: int = 0
var _player: Player
var _floor_mat: StandardMaterial3D


func _ready() -> void:
	layout = CitadelLayout.new()
	day_night = CitadelDayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	_floor_mat = floor_material()
	_build_structure()
	_build_lights()
	_build_entrance()
	_build_traps()
	arena = RuinedRobotArena.new()
	var d: Array = CitadelLayout.DOORS[0]
	var dp := CitadelLayout.door_point(d[0], d[1])
	var dn := CitadelLayout.door_normal(d[0], d[1])
	arena.setup_chamber(self, CitadelLayout.world_rect(CitadelLayout.THRONE), Vector3(dp.x, 0.0, dp.y), Vector3(dn.x, 0.0, dn.y))
	add_child(arena)
	parego_portal = ParegoWorld.place_entry_portal(self)
	_place_ante_supply()
	_place_encounters()
	register_contents()
	_bake_navigation()


## 바닥 쇠판: 세계 좌표 삼면 투영의 판 이음 홈, 반쯤 반들한 쇳빛(꺼지는 바닥의 문짝도 같은 재질을 쓴다)
static func floor_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = Color.WHITE
	m.metallic = 0.55
	m.roughness = 0.5
	m.normal_enabled = true
	m.normal_texture = CreatureMaterials.normal_texture(&"panel")
	m.normal_scale = 0.6
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.4, 0.4, 0.4)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


# --- 벽·바닥·천장 ---

func _build_structure() -> void:
	var body := StaticBody3D.new()
	body.name = "Structure"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var walls := MeshKit.Builder.new()
	walls.tangents = true
	walls.grain = false
	walls.default_bevel = 0.04
	var floors := MeshKit.Builder.new()
	floors.tangents = true
	floors.grain = false
	floors.default_bevel = 0.03
	var rng := RandomNumberGenerator.new()
	rng.seed = CitadelLayout.SEED + 3
	# 바닥: 칸마다(함정 판이 있는 칸은 판마다) 충돌, 보이는 판은 모두 2.5m 쇠판
	for z in CitadelLayout.ROWS:
		for x in CitadelLayout.COLS:
			var c := Vector2i(x, z)
			if layout.kind(c) == CitadelLayout.Kind.SOLID:
				continue
			var cc := CitadelLayout.cell_center(c)
			if not layout.cell_has_trap(c):
				_add_box_shape(body, Vector3(cc.x, -0.3, cc.y), Vector3(CitadelLayout.CELL, 0.6, CitadelLayout.CELL))
			for dz in 2:
				for dx in 2:
					var t := Vector2i(x * 2 + dx, z * 2 + dz)
					if layout.is_trap(t):
						continue
					var tc := CitadelLayout.tile_center(t)
					var shade := FLOOR_COL * rng.randf_range(0.92, 1.06)
					floors.box(Vector3(tc.x, -0.2, tc.y), Vector3(CitadelLayout.TILE - 0.02, 0.4, CitadelLayout.TILE - 0.02),
						Color(shade, 1.0))
					if layout.cell_has_trap(c):
						_add_box_shape(body, Vector3(tc.x, -0.3, tc.y), Vector3(CitadelLayout.TILE, 0.6, CitadelLayout.TILE))
	# 벽
	for run: Array in layout.wall_runs():
		var c: Vector2 = run[0]
		var dir: Vector2 = run[1]
		var length: float = run[2]
		var h: float = run[3]
		var size := Vector3(length, h, CitadelLayout.WALL_T) if absf(dir.x) > 0.5 else Vector3(CitadelLayout.WALL_T, h, length)
		walls.box(Vector3(c.x, h * 0.5, c.y), size, Color(STEEL * rng.randf_range(0.9, 1.08), 1.0))
		_add_box_shape(body, Vector3(c.x, h * 0.5, c.y), size)
	# 문 둘레
	for d: Array in CitadelLayout.DOORS:
		for piece: Array in layout.door_pieces(d[0], d[1]):
			var pc: Vector3 = piece[0]
			var ps: Vector3 = piece[1]
			walls.box(pc, ps, Color(STEEL_DARK, 1.0))
			_add_box_shape(body, pc, ps)
	# 천장: 방마다 높이가 다르다.
	for spec: Array in [[CitadelLayout.THRONE, 14.0], [CitadelLayout.ANTE, 6.0], [CitadelLayout.GALLERY2, 6.0],
			[CitadelLayout.PIT_HALL, 8.0], [CitadelLayout.GALLERY1, 6.0], [CitadelLayout.GEAR_HALL, 8.0], [CitadelLayout.ENTRANCE, 8.0]]:
		var r := CitadelLayout.world_rect(spec[0])
		var y: float = spec[1]
		var center := Vector3(r.get_center().x, y + 0.4, r.get_center().y)
		var size := Vector3(r.size.x + 1.0, 0.8, r.size.y + 1.0)
		walls.box(center, size, Color(STEEL_DARK, 1.0))
		_add_box_shape(body, center, size)
		# 천장 들보(가로)
		var n := int(r.size.y / 5.0)
		for k in n:
			walls.box(Vector3(r.get_center().x, y - 0.3, r.position.y + 2.5 + k * 5.0), Vector3(r.size.x, 0.6, 0.5), Color(STEEL, 1.0))
	var wm := MeshInstance3D.new()
	wm.name = "Walls"
	wm.mesh = walls.commit()
	wm.material_override = CityKit.metal_material()
	add_child(wm)
	var fm := MeshInstance3D.new()
	fm.name = "Floor"
	fm.mesh = floors.commit()
	fm.material_override = _floor_mat
	add_child(fm)


static func _add_box_shape(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	body.add_child(cs)


## 벽의 빛줄(함정 구역은 붉게, 그 밖은 푸르게)과 천장 등
func _build_lights() -> void:
	var neon := MeshKit.Builder.new()
	var rooms: Array = [[CitadelLayout.ENTRANCE, Color(0.3, 0.8, 1.0)], [CitadelLayout.GEAR_HALL, Color(0.3, 0.8, 1.0)],
		[CitadelLayout.GALLERY1, Color(1.0, 0.18, 0.12)], [CitadelLayout.PIT_HALL, Color(1.0, 0.18, 0.12)],
		[CitadelLayout.GALLERY2, Color(1.0, 0.18, 0.12)], [CitadelLayout.ANTE, Color(0.3, 0.8, 1.0)],
		[CitadelLayout.THRONE, Color(1.0, 0.3, 0.2)]]
	for spec: Array in rooms:
		var r := CitadelLayout.world_rect(spec[0])
		var col: Color = spec[1]
		var inset := CitadelLayout.WALL_T * 0.5 + 0.03
		var y := 2.6
		neon.box(Vector3(r.get_center().x, y, r.position.y + inset), Vector3(r.size.x - 1.0, 0.08, 0.04), col)
		neon.box(Vector3(r.get_center().x, y, r.end.y - inset), Vector3(r.size.x - 1.0, 0.08, 0.04), col)
		neon.box(Vector3(r.position.x + inset, y, r.get_center().y), Vector3(0.04, 0.08, r.size.y - 1.0), col)
		neon.box(Vector3(r.end.x - inset, y, r.get_center().y), Vector3(0.04, 0.08, r.size.y - 1.0), col)
		# 천장 등: 10m마다 하나(어두우면 함정과 로봇이 안 보여 억울하다)
		var nx := maxi(1, int(r.size.x / 10.0))
		var nz := maxi(1, int(r.size.y / 10.0))
		for iz in nz:
			for ix in nx:
				var p := Vector3(r.position.x + (ix + 0.5) * r.size.x / nx, 5.2, r.position.y + (iz + 0.5) * r.size.y / nz)
				var l := OmniLight3D.new()
				l.light_color = Color(0.75, 0.82, 1.0).lerp(col, 0.35)
				l.light_energy = 2.0
				l.omni_range = 13.0
				l.omni_attenuation = 1.0
				l.shadow_enabled = false
				l.position = p
				add_child(l)
				neon.box(p + Vector3.UP * 0.6, Vector3(1.6, 0.06, 0.3), Color(0.85, 0.9, 1.0))
	var ni := MeshInstance3D.new()
	ni.name = "WallLights"
	ni.mesh = neon.commit()
	ni.material_override = CityKit.neon_material()
	ni.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ni)


# --- 입구 ---

func _build_entrance() -> void:
	var exit := CitadelLayout.exit_point()
	# 바깥 도시의 빛이 드는 성문
	var glow := MeshInstance3D.new()
	glow.name = "CityLight"
	var qm := QuadMesh.new()
	qm.size = Vector2(CitadelLayout.DOOR_W, CitadelLayout.DOOR_H)
	glow.mesh = qm
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(0.55, 0.7, 1.0)
	glow.material_override = gm
	glow.position = Vector3(exit.x, CitadelLayout.DOOR_H * 0.5, exit.y - CitadelLayout.WALL_T * 0.5 - 0.02)
	glow.rotation.y = PI
	add_child(glow)
	exit_door = RegionDoor.new()
	exit_door.name = "ExitDoor"
	exit_door.destination = RegionDB.CITY
	exit_door.door_prompt = "밖으로 나간다 · 포르스 시티"
	exit_door.door_label = "출구 · 포르스 시티"
	exit_door.position = Vector3(exit.x, 0.0, exit.y - 1.0)
	exit_door.rotation.y = PI
	add_child(exit_door)
	gate_supply = SupplyPoint.new()
	gate_supply.name = "Supply_citadel_gate"
	gate_supply.label_text = "기계성 입구"
	var hall := CitadelLayout.world_rect(CitadelLayout.ENTRANCE)
	gate_supply.position = Vector3(hall.position.x + 4.0, 0.0, hall.get_center().y + 1.0)
	gate_supply.rotation.y = 0.0
	add_child(gate_supply)


func _place_ante_supply() -> void:
	ante_supply = SupplyPoint.new()
	ante_supply.name = "Supply_throne_ante"
	ante_supply.label_text = "왕좌의 방 앞"
	var r := CitadelLayout.world_rect(CitadelLayout.ANTE)
	ante_supply.position = Vector3(r.position.x + 3.0, 0.0, r.get_center().y + 1.5)
	ante_supply.rotation.y = 0.0
	add_child(ante_supply)


# --- 함정 ---

func _build_traps() -> void:
	for t: Vector2i in layout.trap_tiles:
		var ft := FallTrap.new()
		ft.setup(t, _floor_mat, Color(FLOOR_COL, 1.0))
		add_child(ft)
		fall_traps.append(ft)
	var inner := CitadelLayout.CELL * 0.5 - CitadelLayout.WALL_T * 0.5
	# 화살 복도 1: 발판 셋(밟으면 바로 앞 옆벽에서 가로질러 쏜다) + 벽에서 주기적으로 쏘는 발사기 둘
	var g1 := CitadelLayout.world_rect(CitadelLayout.GALLERY1)
	var x0 := g1.get_center().x
	var plate_spots: Array[Vector2] = [Vector2(x0, g1.end.y - 3.5), Vector2(x0 - 1.2, g1.get_center().y + 0.5), Vector2(x0 + 1.2, g1.position.y + 4.0)]
	for i in plate_spots.size():
		var ps := plate_spots[i]
		var side := 1.0 if i % 2 == 0 else -1.0
		var trap := ArrowTrap.new().setup(Vector3(x0 + side * inner, 0.0, ps.y - 3.0), Vector3(-side, 0, 0), ArrowTrap.Mode.PLATE)
		trap.name = "PlateArrow%d" % i
		add_child(trap)
		arrow_traps.append(trap)
		var linked: Array[ArrowTrap] = [trap]
		var plate := PressurePlate.new().setup(Vector3(ps.x, 0.0, ps.y), linked)
		plate.name = "Plate%d" % i
		add_child(plate)
		plates.append(plate)
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		var z := g1.position.y + (14.0 if k == 0 else 7.0)
		var trap := ArrowTrap.new().setup(Vector3(x0 + side * inner, 0.0, z), Vector3(-side, 0, 0), ArrowTrap.Mode.PERIODIC, 2.6, 1.3 * k)
		trap.name = "Gallery1Arrow%d" % k
		add_child(trap)
		arrow_traps.append(trap)
	# 화살 복도 2: 양쪽 벽에서 엇갈려 쏘는 발사기 넷(물결처럼 차례로)
	var g2 := CitadelLayout.world_rect(CitadelLayout.GALLERY2)
	x0 = g2.get_center().x
	for k in 4:
		var side := 1.0 if k % 2 == 0 else -1.0
		var z := g2.end.y - 2.5 - k * 4.5
		var trap := ArrowTrap.new().setup(Vector3(x0 + side * inner, 0.0, z), Vector3(-side, 0, 0), ArrowTrap.Mode.PERIODIC, 2.4, 0.6 * k)
		trap.name = "Gallery2Arrow%d" % k
		add_child(trap)
		arrow_traps.append(trap)


# --- 방의 무리 ---

func _place_encounters() -> void:
	for spec: Array in CitadelLayout.ENCOUNTERS:
		var c := Vector2i(int(spec[0]), int(spec[1]))
		var mix: Array = spec[2]
		var g := EncounterGroup.new()
		g.name = "Enc_%d_%d" % [c.x, c.y]
		g.mix = mix
		var total := 0
		for m: Array in mix:
			total += int(m[1])
		g.spread = 1.8 if total > 1 else 0.0
		g.drop_height = 1.5
		var p := CitadelLayout.cell_center(c)
		g.position = Vector3(p.x, 0.0, p.y)
		g.rotation.y = float(c.x * 7 + c.y * 13) * 0.37
		add_child(g)
		groups.append(g)


func _process(delta: float) -> void:
	_respawn_cleared(delta)


## 다 쓰러진 무리는 한참 뒤, 플레이어가 멀리 있고 보고 있지 않을 때 다시 나타난다(느린 리스폰).
func _respawn_cleared(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or _player == null or not is_instance_valid(_player):
		return
	_check = 1.0
	var now := GameState.play_time
	for g in groups:
		g.update_wiped(now)
		if g.respawn_due(now) and not g.seen_by(_player, RESPAWN_DISTANCE):
			g.reset()


func _bake_navigation() -> void:
	nav_region = NavigationRegion3D.new()
	nav_region.name = "Navigation"
	add_child(nav_region)
	# 구운 메시를 지도에 넣는 계산을 주 스레드에서 한다(RegionEncounters와 같다). 백그라운드 갱신으로 두면 구운 영역이 지도에
	# 들어오지 않아 길이 비어 소환수·몬스터가 기둥·왕좌 뒤에서 곧장 걸어가다 걸려 멈춘다(주임 검사 0.10.0).
	NavigationServer3D.region_set_use_async_iterations(nav_region.get_region_rid(), RegionEncounters.ASYNC_REGIONS)
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = CombatLayers.WORLD
	nm.agent_radius = 0.5
	nm.agent_height = 1.6
	nm.agent_max_climb = 0.4
	var half := CitadelLayout.half_extent()
	nm.filter_baking_aabb = AABB(Vector3(-half.x - 1.0, -1.0, -half.y - 1.0), Vector3(half.x * 2.0 + 2.0, 5.0, half.y * 2.0 + 2.0))
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, source, self)
	_baking = 1
	NavigationServer3D.bake_from_source_geometry_data_async(nm, source, func() -> void:
		if is_instance_valid(nav_region):
			nav_region.navigation_mesh = nm
		_baking = 0)


func is_baked() -> bool:
	return _baking == 0 and nav_region != null and nav_region.navigation_mesh != null


# --- 지역 공통(RegionWorld) ---

func region_id() -> StringName:
	return RegionDB.CITADEL


func area_labels() -> Dictionary:
	return {
		&"citadel_gate": CitadelLayout.world_rect(CitadelLayout.ENTRANCE).get_center(),
		&"gear_hall": CitadelLayout.world_rect(CitadelLayout.GEAR_HALL).get_center(),
		&"arrow_gallery": CitadelLayout.world_rect(CitadelLayout.GALLERY1).get_center(),
		&"pit_hall": CitadelLayout.world_rect(CitadelLayout.PIT_HALL).get_center(),
		&"throne_ante": CitadelLayout.world_rect(CitadelLayout.ANTE).get_center(),
		&"throne_room": CitadelLayout.world_rect(CitadelLayout.THRONE).get_center(),
	}


func area_at(p: Vector2) -> StringName:
	return layout.area_at(p)


func current_area() -> StringName:
	return _current_area


func map_half_size() -> float:
	var h := CitadelLayout.half_extent()
	return ceilf(maxf(h.x, h.y) / 5.0) * 5.0


func map_reveal_radius() -> float:
	return MAP_REVEAL_RADIUS


func ground_point(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y)


func boss_bar_state() -> Dictionary:
	return arena.boss_bar_state() if arena else {}


func default_respawn() -> Transform3D:
	return gate_supply.respawn_transform() if gate_supply else Transform3D.IDENTITY


## 도시에서 오면 입구 성문 앞에, 파레고에서 돌아오면 왕좌 옆 파레고 포탈 앞에 선다.
func arrival_transform(from_region: StringName) -> Transform3D:
	if from_region == RegionDB.PAREGO and parego_portal:
		return parego_portal.exit_transform()
	return exit_door.exit_transform() if exit_door else default_respawn()


func arrival_point(from_region: StringName) -> SupplyPoint:
	if from_region == RegionDB.PAREGO and ante_supply:
		return ante_supply
	return gate_supply


func reset_all_encounters() -> void:
	super.reset_all_encounters()
	if arena:
		arena.reset_if_idle()
	for ft in fall_traps:
		ft.rearm()


func track_player(player: Player) -> void:
	if player == null:
		return
	_player = player
	arena.player = player
	var p := Vector2(player.global_position.x, player.global_position.z)
	_area_timer -= get_process_delta_time()
	if _area_timer <= 0.0:
		_area_timer = 0.4
		GameState.reveal_map(p, MAP_REVEAL_RADIUS)
		var area := area_at(p)
		if area != _current_area:
			_current_area = area
			area_entered.emit(area, String(CitadelLayout.AREAS[area]))


## 지도 바탕 그림: 바닥은 쇳빛, 벽은 짙게, 바깥은 어둡다(함정은 그리지 않는다).
func map_texture() -> ImageTexture:
	if _map_texture:
		return _map_texture
	var half := map_half_size()
	var n := int(half * 2.0 / MAP_PX)
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var outside := Color(0.03, 0.03, 0.04)
	var wall_col := Color(0.12, 0.12, 0.14)
	var cell := CitadelLayout.CELL
	var hw := CitadelLayout.WALL_T * 0.5
	for py in n:
		for px in n:
			var p := Vector2(-half + (px + 0.5) * MAP_PX, -half + (py + 0.5) * MAP_PX)
			var c := CitadelLayout.cell_at(p)
			var k := layout.kind(c)
			if k == CitadelLayout.Kind.SOLID:
				img.set_pixel(px, py, outside)
				continue
			var col := Color(0.42, 0.44, 0.48)
			match k:
				CitadelLayout.Kind.THRONE:
					col = Color(0.5, 0.3, 0.3)
				CitadelLayout.Kind.GALLERY, CitadelLayout.Kind.PIT_HALL:
					col = Color(0.46, 0.38, 0.38)
			var local := p - CitadelLayout.cell_center(c)
			var wall := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var edge_d := cell * 0.5 - (local.x * d.x + local.y * d.y)
				if edge_d > hw:
					continue
				var nb := c + d
				if not (layout.in_grid(nb) and layout.kind(nb) != CitadelLayout.Kind.SOLID and layout.is_open(c, nb)):
					wall = true
				elif layout.kind(nb) != k:
					var along := absf(local.y) if d.x != 0 else absf(local.x)
					if along > CitadelLayout.DOOR_W * 0.5:
						wall = true
			img.set_pixel(px, py, wall_col if wall else col)
	_map_texture = ImageTexture.create_from_image(img)
	return _map_texture
