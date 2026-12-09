class_name SikDeepWorld
extends RegionWorld
## 식시티 고인돌 제단 밑의 더 옛날 세상(RegionDB.SIK_DEEP). 지역 이름은 사장님이 지은 그대로 깨진 글자 「식#@싯2347..?티」.
## 고~추장을 잡고 고추장 무기를 가방에 넣으면 바닥이 꺼져 이곳 들머리(떨어진 자리)로 떨어진다(GochuGhostFall).
## 높은 바위 벼랑 사이의 골짜기 미로(SikDeepLayout, 12m 칸): 갈림길과 막다른 길을 지나 북쪽 끝 「초~고추장의 둥지」(ChoArena)로 간다.
## - 공룡이 산다(전부 Lv 130~135): 세뿔 방패룡(돌진), 곤봉꼬리 갑옷룡(꼬리 곤봉 돌려 치기), 긴목 땅울림룡(땅 구르기).
## - 거점 둘: 「떨어진 자리」(부활 지점, 처음 떨어진 곳), 「둥지 앞」. 죽으면 마지막으로 쉰 거점(처음에는 떨어진 자리)에서 다시 시작한다.
## - 떨어진 자리의 벼랑에 늘어진 덩굴을 타면 식시티 고인돌 제단으로 올라간다(갇히지 않게, 수석 기본값 — 사장님 확인 필요).
## - 초~고추장을 쓰러뜨리면 둥지 북쪽에 식시티 고인돌 제단으로 돌아가는 포탈이 생긴다(쓰러뜨린 캐릭터에게만 보인다).
## - 나침반 해골은 이곳에서도 초~고추장을 가리킨다(쓰러뜨리기 전).
## - 풍경은 식시티 도구(SikKit 바위·고인돌·상아 아치, TreeKit 나무·덤불, SikDayNight 빛)를 그대로 쓴다.

const MAP_REVEAL_RADIUS := 20.0
const MAP_PX := 1.0
const RESPAWN_DISTANCE := 30.0
const GROUND := Color(0.52, 0.42, 0.29)
const GROUND_DARK := Color(0.3, 0.24, 0.16)
const CLIFF := Color(0.5, 0.47, 0.42)

var arena: ChoArena
var landing_supply: SupplyPoint
var den_supply: SupplyPoint
## 떨어진 자리의 덩굴(식시티 고인돌 제단으로 올라간다)
var vine_exit: RegionDoor
var groups: Array[EncounterGroup] = []
var nav_region: NavigationRegion3D
var decor: SikDecor

var _current_area: StringName = &""
var _area_timer: float = 0.0
var _map_texture: ImageTexture
var _check: float = 0.0
var _baking: int = 0
var _player: Player


func _ready() -> void:
	day_night = SikDayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	decor = SikDecor.new()
	decor.name = "Decor"
	add_child(decor)
	decor.body = StaticBody3D.new()
	decor.body.name = "SikColliders"
	decor.body.collision_layer = CombatLayers.WORLD
	decor.body.collision_mask = 0
	decor.add_child(decor.body)
	decor.structures = StaticBody3D.new()
	decor.structures.name = "SikStructures"
	decor.structures.collision_layer = CombatLayers.WORLD
	decor.structures.collision_mask = 0
	decor.add_child(decor.structures)
	_build_ground()
	_build_cliffs()
	_build_plants()
	_build_den()
	decor.finish()
	_build_landing()
	_place_encounters()
	register_contents()
	_bake_navigation()


# --- 땅과 벼랑 ---

func _build_ground() -> void:
	var half := SikDeepLayout.half_extent()
	var b := MeshKit.Builder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6061
	for r in SikDeepLayout.ROWS:
		for c in SikDeepLayout.COLS:
			var cc := Vector2i(c, r)
			if not SikDeepLayout.is_floor(cc):
				continue
			var p := SikDeepLayout.cell_center(cc)
			var col := GROUND.lerp(GROUND_DARK, rng.randf() * 0.6)
			if SikDeepLayout.kind_at(cc) == "A":
				col = col.lerp(Color(0.38, 0.22, 0.14), 0.35)
			b.box(Vector3(p.x, -0.25, p.y), Vector3(SikDeepLayout.CELL, 0.5, SikDeepLayout.CELL), col)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = b.commit()
	mi.material_override = MeshKit.solid_material()
	add_child(mi)
	decor._box(Vector3(0, -0.5, 0), Vector3(half.x * 2.0 + 24.0, 1.0, half.y * 2.0 + 24.0))


## 벼랑: 벽 칸마다 상자 충돌체 하나와 짙은 돌 덩이, 그 둘레에 큰 바위 덩이를 쌓아 거친 바위 벼랑으로 보이게 한다.
func _build_cliffs() -> void:
	var core := MeshKit.Builder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6062
	var h := SikDeepLayout.WALL_H
	var cell := SikDeepLayout.CELL
	var k := 0
	for wc in SikDeepLayout.wall_cells():
		var p := SikDeepLayout.cell_center(wc)
		decor._box(Vector3(p.x, h * 0.5 - 0.5, p.y), Vector3(cell, h + 1.0, cell))
		# 짙은 돌 덩이는 바위 덩이보다 낮게(하늘에 닿는 윤곽은 바위 덩이가 만든다). 충돌체는 벼랑 높이 그대로.
		core.box(Vector3(p.x, (h - 5.0) * 0.5 - 1.0, p.y), Vector3(cell - 2.6, h - 5.0, cell - 2.6), CLIFF.darkened(rng.randf_range(0.0, 0.15)))
		# 바위 덩이: 바닥 칸 쪽 면마다 아래 셋·가운데 둘, 위에 하나
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not SikDeepLayout.is_floor(wc + d):
				continue
			var n := Vector2(d.x, d.y)
			var side := Vector2(-n.y, n.x)
			for s: float in [-0.34, 0.0, 0.34]:
				var at := p + n * (cell * 0.3) + side * (cell * s)
				var sc := Vector3(rng.randf_range(3.0, 3.8), rng.randf_range(4.5, 7.0), rng.randf_range(2.6, 3.2))
				decor._add("rock:%d" % (k % 4), SikKit.rock(k % 4),
					Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(at.x, -0.6, at.y)).scaled_local(sc), null, 400.0)
				k += 1
			for s: float in [-0.2, 0.2]:
				var at := p + n * (cell * 0.22) + side * (cell * s)
				decor._add("rock:%d" % (k % 4), SikKit.rock(k % 4),
					Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(at.x, h * 0.32, at.y))
						.scaled_local(Vector3(rng.randf_range(3.6, 4.4), rng.randf_range(4.0, 5.5), 3.2)), null, 400.0)
				k += 1
			for s: float in [-0.22, 0.22]:
				var top := p + n * (cell * 0.12) + side * (cell * s)
				decor._add("rock:%d" % (k % 4), SikKit.rock(k % 4),
					Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(top.x, h * 0.55, top.y))
						.scaled_local(Vector3(4.2, rng.randf_range(4.0, 6.0), 4.6)), null, 400.0)
				k += 1
	var mi := MeshInstance3D.new()
	mi.name = "CliffCore"
	mi.mesh = core.commit()
	mi.material_override = MeshKit.solid_material()
	add_child(mi)


## 골짜기 바닥: 큰 활엽수(고사리 숲처럼)·덤불·마른 나무, 뼈 무덤 골짜기의 상아 아치와 흩어진 바위.
func _build_plants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6063
	for r in SikDeepLayout.ROWS:
		for c in SikDeepLayout.COLS:
			var cc := Vector2i(c, r)
			var k := SikDeepLayout.kind_at(cc)
			if k != ".":
				continue
			var p := SikDeepLayout.cell_center(cc)
			var area := SikDeepLayout.area_at(p)
			# 칸 가장자리(벼랑 밑)에만 심어 길을 막지 않는다.
			for i in 3:
				var corner := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
				corner = corner.normalized() * SikDeepLayout.CELL * 0.42
				var at := p + corner
				if _near_open_edge(at):
					continue
				var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(at.x, 0.0, at.y))
				var roll := rng.randf()
				if area == &"bone_gully" and roll < 0.35:
					decor._add("dead:%d" % (i % 2), SikDecor._m("dead:%d" % (i % 2), func() -> Mesh: return TreeKit.dead(51 + i % 2)),
						xf.scaled_local(Vector3.ONE * 0.9), TreeKit.material(), 300.0)
				elif roll < 0.55:
					decor._add("broad:%d" % (i % 3), SikDecor._m("broad:%d" % (i % 3), func() -> Mesh: return TreeKit.broadleaf(11 + i % 3)),
						xf.scaled_local(Vector3.ONE * rng.randf_range(1.0, 1.4)), TreeKit.material(), 300.0)
					decor._cyl(Vector3(at.x, 2.0, at.y), 0.45, 4.0)
				else:
					decor._add("bush:%d" % (i % 3), SikDecor._m("bush:%d" % (i % 3), func() -> Mesh: return TreeKit.bush(71 + i % 3)),
						xf.scaled_local(Vector3.ONE * rng.randf_range(1.2, 1.8)), TreeKit.material(), 260.0)
			if area == &"bone_gully" and rng.randf() < 0.5:
				var a := p + Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0))
				decor._add("tusk_arch", SikKit.tusk_arch(), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(a.x, 0.0, a.y))
					.scaled_local(Vector3.ONE * 1.3), null, 300.0)


## 칸 가장자리 자리가 다른 바닥 칸으로 이어지는 쪽(길목)인지: 길목에는 나무를 심지 않는다.
func _near_open_edge(at: Vector2) -> bool:
	var c := SikDeepLayout.cell_at(at)
	var local := at - SikDeepLayout.cell_center(c)
	var lim := SikDeepLayout.CELL * 0.3
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var along := local.x * d.x + local.y * d.y
		if along > lim and SikDeepLayout.is_floor(c + d):
			return true
	return false


# --- 둥지(보스 싸움터) ---

func _build_den() -> void:
	var r := SikDeepLayout.arena_rect()
	var g := SikDeepLayout.gate_point()
	# 둥지 문 양옆을 좁힌다(복도 12m → 문 5m).
	var hw := SikDeepLayout.GATE_W * 0.5
	var cell_half := SikDeepLayout.CELL * 0.5
	for sx: float in [-1.0, 1.0]:
		var w := cell_half - hw
		var cx := g.x + sx * (hw + w * 0.5)
		decor._box(Vector3(cx, 4.0, g.y + 0.6), Vector3(w, 8.0, 1.2))
		decor._add("menhir:%d" % (2 + int(sx > 0.0)), SikKit.menhir(2 + int(sx > 0.0)),
			Transform3D(Basis(), Vector3(cx, -0.3, g.y + 0.6)).scaled_local(Vector3(2.2, 2.4, 1.4)), null, 400.0)
	decor._add("dolmen:0:2", SikKit.dolmen(0, 2), Transform3D(Basis(), Vector3(g.x, SikDeepLayout.GATE_H + 0.9, g.y + 0.6))
		.scaled_local(Vector3(2.6, 0.9, 0.9)), null, 400.0)
	# 둥지 안: 거대한 뼈 아치와 둥근 알 자리(바위 고리), 네 귀퉁이 모닥불
	var c := r.get_center()
	decor._add("tusk_arch", SikKit.tusk_arch(), Transform3D(Basis(), Vector3(c.x, 0.0, r.position.y + 8.0)).scaled_local(Vector3.ONE * 3.0),
		null, 400.0)
	for i in 9:
		var a := TAU * float(i) / 9.0
		decor._add("rock:%d" % (i % 4), SikKit.rock(i % 4), Transform3D(Basis(Vector3.UP, a),
			Vector3(c.x + cos(a) * 9.0, -0.2, c.y + sin(a) * 6.0 - 6.0)).scaled_local(Vector3(1.2, 0.8, 1.2)), null, 400.0)
	for cp: Vector2 in [Vector2(r.position.x + 5, r.position.y + 5), Vector2(r.end.x - 5, r.position.y + 5),
			Vector2(r.position.x + 5, r.end.y - 5), Vector2(r.end.x - 5, r.end.y - 5)]:
		decor._add("fire_pit", SikKit.fire_pit(), Transform3D(Basis(), Vector3(cp.x, 0.0, cp.y)), MeshKit.solid_material(), 400.0)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.22)
		l.light_energy = 1.6
		l.omni_range = 14.0
		l.position = Vector3(cp.x, 1.2, cp.y)
		add_child(l)
	arena = ChoArena.new()
	arena.setup(self, r, Vector3(g.x, 0.0, g.y), SikDeepLayout.GATE_W, SikDeepLayout.GATE_H)
	add_child(arena)


# --- 들머리 ---

func _build_landing() -> void:
	var s := SikDeepLayout.cell_center(SikDeepLayout.START)
	landing_supply = SupplyPoint.new()
	landing_supply.name = "Supply_deep_landing"
	landing_supply.label_text = String(SikDeepLayout.AREAS[&"deep_landing"])
	landing_supply.position = Vector3(s.x + 3.0, 0.0, s.y + 1.0)
	landing_supply.rotation.y = 0.0
	add_child(landing_supply)
	var d := SikDeepLayout.cell_center(SikDeepLayout.DEN_FRONT)
	den_supply = SupplyPoint.new()
	den_supply.name = "Supply_deep_den"
	den_supply.label_text = "둥지 앞"
	den_supply.position = Vector3(d.x + 3.5, 0.0, d.y + 2.0)
	den_supply.rotation.y = 0.0
	add_child(den_supply)
	# 떨어진 자리: 위에서 떨어진 흙더미와 남쪽 벼랑에 늘어진 덩굴(타면 식시티 고인돌 제단으로 올라간다)
	for i in 6:
		var a := TAU * float(i) / 6.0
		decor.add_child(_rock_at(Vector3(s.x + cos(a) * 2.6, -0.3, s.y + sin(a) * 2.6), i, 0.45))
	var vine_at := Vector3(s.x - 3.0, 0.0, s.y + SikDeepLayout.CELL * 0.5 - 1.2)
	var vines := MeshKit.Builder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6064
	for i in 7:
		var x := vine_at.x - 1.5 + float(i) * 0.5
		var top := Vector3(x, SikDeepLayout.WALL_H, vine_at.z + 0.6)
		var bottom := Vector3(x + rng.randf_range(-0.2, 0.2), 0.0, vine_at.z + 0.3)
		vines.frustum(bottom, top, 0.06, 0.05, 5, Color(0.22, 0.35, 0.12))
		for k in 6:
			var leaf := bottom.lerp(top, rng.randf())
			vines.blob(leaf, 0.25, Color(0.2, 0.42, 0.14), 0.3, rng)
	var vm := MeshInstance3D.new()
	vm.name = "Vines"
	vm.mesh = vines.commit()
	vm.material_override = MeshKit.solid_material()
	add_child(vm)
	vine_exit = RegionDoor.new()
	vine_exit.name = "VineExit"
	vine_exit.destination = RegionDB.SIKCITY
	vine_exit.door_prompt = "덩굴을 타고 올라간다 · 식시티 고인돌 제단"
	vine_exit.door_label = "덩굴 · 식시티 고인돌 제단"
	vine_exit.opening = Vector3(3.6, 3.0, 2.4)
	vine_exit.position = Vector3(vine_at.x, 0.0, vine_at.z - 0.8)
	vine_exit.rotation.y = PI
	add_child(vine_exit)


func _rock_at(at: Vector3, v: int, s: float) -> MeshInstance3D:
	var r := MeshInstance3D.new()
	r.mesh = SikKit.rock(v % 4)
	r.position = at
	r.rotation.y = float(v) * 1.3
	r.scale = Vector3.ONE * s
	return r


# --- 공룡 무리 ---

func _place_encounters() -> void:
	for spec: Array in SikDeepLayout.ENCOUNTERS:
		var c := Vector2i(int(spec[0]), int(spec[1]))
		var mix: Array = spec[2]
		var g := EncounterGroup.new()
		g.name = "Dino_%d_%d" % [c.x, c.y]
		g.mix = mix
		var total := 0
		for m: Array in mix:
			total += int(m[1])
		g.spread = 3.5 if total > 1 else 0.0
		g.drop_height = 3.0
		var p := SikDeepLayout.cell_center(c)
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
	NavigationServer3D.region_set_use_async_iterations(nav_region.get_region_rid(), RegionEncounters.ASYNC_REGIONS)
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = CombatLayers.WORLD
	nm.agent_radius = 0.75
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.5
	var half := SikDeepLayout.half_extent()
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
	return RegionDB.SIK_DEEP


func area_labels() -> Dictionary:
	return {
		&"deep_landing": SikDeepLayout.cell_center(SikDeepLayout.START),
		&"fern_maze": SikDeepLayout.cell_center(Vector2i(2, 8)),
		&"bone_gully": SikDeepLayout.cell_center(Vector2i(8, 9)),
		&"cho_den": SikDeepLayout.arena_rect().get_center(),
	}


func area_at(p: Vector2) -> StringName:
	return SikDeepLayout.area_at(p)


func current_area() -> StringName:
	return _current_area


func half_extent() -> float:
	var h := SikDeepLayout.half_extent()
	return maxf(h.x, h.y)


func map_half_size() -> float:
	return ceilf(half_extent() / 5.0) * 5.0


func map_reveal_radius() -> float:
	return MAP_REVEAL_RADIUS


func ground_point(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y)


func is_spawnable(p: Vector2) -> bool:
	return SikDeepLayout.is_floor(SikDeepLayout.cell_at(p))


## 나침반 해골: 아직 초~고추장을 쓰러뜨리지 않았으면 둥지(싸우는 중이면 초~고추장)를 가리킨다.
func boss_marker() -> Vector2:
	if arena == null or GameState.boss_defeated(RegionDB.boss_of(RegionDB.SIK_DEEP)):
		return Vector2.INF
	var b := arena.active_boss()
	if b and b.is_alive():
		return Vector2(b.global_position.x, b.global_position.z)
	return SikDeepLayout.arena_rect().get_center()


func boss_bar_state() -> Dictionary:
	return arena.boss_bar_state() if arena else {}


func default_respawn() -> Transform3D:
	return landing_supply.respawn_transform() if landing_supply else Transform3D(Basis(), Vector3(0, 0.2, 72))


## 식시티에서 오면(떨어지거나 구멍으로 뛰어내리면) 떨어진 자리 가운데에 북쪽(둥지 쪽)을 보고 선다.
func arrival_transform(_from_region: StringName) -> Transform3D:
	var s := SikDeepLayout.cell_center(SikDeepLayout.START)
	return Transform3D(Basis(), Vector3(s.x, 0.15, s.y))


func arrival_point(_from_region: StringName) -> SupplyPoint:
	return landing_supply


func reset_all_encounters() -> void:
	super.reset_all_encounters()
	if arena:
		arena.reset_if_idle()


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
			area_entered.emit(area, String(SikDeepLayout.AREAS[area]))


## 지도 바탕 그림(1픽셀 = 1m): 골짜기 바닥은 흙빛, 벼랑은 짙게, 둥지는 붉은 흙빛.
func map_texture() -> ImageTexture:
	if _map_texture:
		return _map_texture
	var half := map_half_size()
	var n := int(half * 2.0 / MAP_PX)
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for py in n:
		for px in n:
			var p := Vector2(-half + (px + 0.5) * MAP_PX, -half + (py + 0.5) * MAP_PX)
			var k := SikDeepLayout.kind_at(SikDeepLayout.cell_at(p))
			var col := Color(0.12, 0.1, 0.09)
			if k == "A":
				col = Color(0.5, 0.32, 0.24)
			elif k != "#":
				col = Color(0.55, 0.46, 0.34)
			img.set_pixel(px, py, col)
	_map_texture = ImageTexture.create_from_image(img)
	return _map_texture
