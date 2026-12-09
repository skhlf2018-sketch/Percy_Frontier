class_name SikWorld
extends RegionWorld
## 6지역 「식시티」(한 변 896m, 과거·옛날 형식의 세상 — 지역 이름은 사장님이 지었다).
## 5지역 보스 「거대 렉오」를 쓰러뜨린 캐릭터만 블록성 안뜰 포탈로 들어온다(RegionPortal.is_open_for).
## 볕에 마른 풀이 덮인 완만한 구릉(SikTerrain, 둘레의 풀숲 SikGrass), 고인돌·선돌·바늘잎 숲·바위·부족 야영지·옛 사당·동굴 벼랑(SikDecor),
## 움집 마을(도착 지점·거점·대장간·금전점, SikVillage). 적은 원시 부족 전사들과 옛날 짐승이다(SikSpecies, Lv 100~136).
## 넓은 지역이라 무리·내비게이션은 플레이어 둘레만 만든다(SikEncounters). 곳곳의 보급 비콘끼리 공명 이동으로 오갈 수 있다.
## 보스: 북쪽 「고인돌 제단」(GochujangArena)의 부하 보스 「추장추장 고~추장」을 쓰러뜨리면 고추장 무기가 떨어지고, 그것을 가방에
## 넣으면 바닥이 꺼져 제단 밑 더 옛날 세상 「식#@싯2347..?티」(SikDeepWorld)로 떨어진다(GochuGhostFall). 진짜 보스
## 「고추장고추장 초~고추장」은 그 끝의 둥지에 있다. 아직 초~고추장을 쓰러뜨리지 않았으면 나침반 해골 표식이 제단을 가리킨다.
## 7지역이 아직 없어 다음 지역 포탈은 없다.

const MAP_REVEAL_RADIUS := 56.0

var layout: SikLayout
var terrain: SikTerrain
var decor: SikDecor
## 플레이어 둘레의 마른 풀숲
var grass: SikGrass
var hut_village: SikVillage
var encounters_node: SikEncounters
var arena: GochujangArena
## 블록성 안뜰로 돌아가는 포탈(「거대 렉오」를 쓰러뜨린 캐릭터에게만 보인다)
var return_portal: RegionPortal
## 7지역 「세비(감옥)」으로 가는 포탈(고인돌 제단 앞, 초~고추장을 쓰러뜨린 캐릭터에게만 보인다)
var prison_portal: RegionPortal
var gate_supply: SupplyPoint

var _current_area: StringName = &""
var _area_timer: float = 0.0
var _map_texture: ImageTexture
var _night_timer: float = 0.0


func _ready() -> void:
	layout = SikLayout.new()
	terrain = SikTerrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build(layout)
	day_night = SikDayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	decor = SikDecor.new()
	decor.name = "Decor"
	add_child(decor)
	decor.build(terrain, layout)
	grass = SikGrass.new()
	grass.name = "Grass"
	add_child(grass)
	grass.setup(terrain, layout)
	hut_village = SikVillage.new()
	add_child(hut_village)
	hut_village.build(self)
	gate_supply = hut_village.supply
	arena = GochujangArena.new()
	arena.setup(self)
	add_child(arena)
	decor.finish()
	_place_return_portal()
	_place_beacons()
	_place_prison_portal()
	decor.structures.add_to_group(RegionEncounters.NAV_SOURCE_GROUP)
	encounters_node = SikEncounters.new()
	encounters_node.name = "Encounters"
	add_child(encounters_node)
	encounters_node.build(self)
	_update_night()
	register_contents()


## 움집 마을 남쪽 입구 밖의 포탈(블록성 안뜰로 돌아간다). 마을 가운데(북쪽)를 본다.
func _place_return_portal() -> void:
	return_portal = RegionPortal.new()
	return_portal.name = "ParegoPortal"
	return_portal.required_boss = RegionDB.unlock_boss(RegionDB.SIKCITY)
	return_portal.destination = RegionDB.PAREGO
	return_portal.frame_style = &"brick"
	var at := SikLayout.VILLAGE + Vector2(0, 28)
	return_portal.position = terrain.point_at(at)
	return_portal.rotation.y = PI
	add_child(return_portal)


## 7지역 「세비(감옥)」으로 가는 포탈: 고인돌 제단 앞 거점 옆. 「초~고추장」을 쓰러뜨린 캐릭터에게만 보이고 그 캐릭터만 탄다.
## 앞(+Z)이 거점 쪽을 본다. 감옥에서 탈옥해 돌아오면 이 포탈 앞에 선다.
func _place_prison_portal() -> void:
	prison_portal = RegionPortal.new()
	prison_portal.name = "PrisonPortal"
	prison_portal.required_boss = RegionDB.unlock_boss(RegionDB.PRISON)
	prison_portal.destination = RegionDB.PRISON
	var front: Vector2 = SikLayout.BEACONS[&"altar_front"]
	var at := front + Vector2(10, 4)
	prison_portal.position = terrain.point_at(at)
	var look := front - at
	prison_portal.rotation.y = atan2(look.x, look.y)
	add_child(prison_portal)


func _place_beacons() -> void:
	for id: StringName in SikLayout.BEACONS:
		var at: Vector2 = SikLayout.BEACONS[id]
		var sp := SupplyPoint.new()
		sp.name = "Supply_%s" % id
		sp.label_text = String(SikLayout.BEACON_NAMES.get(id, "보급 거점"))
		var look := SikLayout.VILLAGE - at
		if id == &"altar_front":
			look = SikLayout.ARENA.get_center() - at
		if look.length_squared() < 0.01:
			look = Vector2(0, -1)
		sp.rotation.y = atan2(-look.x, -look.y)
		sp.position = terrain.point_at(at)
		add_child(sp)


# --- 지역 공통(RegionWorld) ---

func region_id() -> StringName:
	return RegionDB.SIKCITY


func area_labels() -> Dictionary:
	return SikLayout.AREA_LABELS


func half_extent() -> float:
	return SikLayout.HALF_SIZE


func map_reveal_radius() -> float:
	return MAP_REVEAL_RADIUS


func ground_point(p: Vector2) -> Vector3:
	return terrain.point_at(p)


func is_spawnable(p: Vector2) -> bool:
	return layout.is_open_ground(p, 2.0)


## 나침반 해골: 아직 진짜 보스 「고추장고추장 초~고추장」을 쓰러뜨리지 않았으면 고인돌 제단(또는 싸우는 고~추장)을 가리킨다.
## 진짜 보스는 제단 밑(꺼진 구멍 아래)에 있으므로 위에서는 제단을 가리킨다.
func boss_marker() -> Vector2:
	if arena == null or GameState.boss_defeated(RegionDB.boss_of(RegionDB.SIKCITY)):
		return Vector2.INF
	var b := arena.active_boss()
	if b and b.is_alive():
		return Vector2(b.global_position.x, b.global_position.z)
	return SikLayout.ALTAR


func boss_bar_state() -> Dictionary:
	return arena.boss_bar_state() if arena else {}


func default_respawn() -> Transform3D:
	return return_portal.exit_transform() if return_portal else Transform3D(Basis(), terrain.point_at(SikLayout.VILLAGE))


## 파레고에서 오면 움집 마을의 포탈 앞에, 제단 밑(식#@싯2347..?티)에서 올라오면 고인돌 제단 앞 거점에,
## 세비(감옥)에서 탈옥해 오면 제단 앞의 감옥 포탈 앞에 선다.
func arrival_transform(from_region: StringName) -> Transform3D:
	if from_region == RegionDB.PRISON and prison_portal:
		return prison_portal.exit_transform()
	if from_region == RegionDB.SIK_DEEP:
		var sp := altar_supply()
		if sp:
			return sp.respawn_transform()
	return default_respawn()


func arrival_point(from_region: StringName) -> SupplyPoint:
	if (from_region == RegionDB.SIK_DEEP or from_region == RegionDB.PRISON) and altar_supply():
		return altar_supply()
	return gate_supply


## 고인돌 제단 앞 거점
func altar_supply() -> SupplyPoint:
	return supply_point_by_name("Supply_altar_front")


func reset_all_encounters() -> void:
	if encounters_node:
		encounters_node.on_rest()
	super.reset_all_encounters()
	if arena:
		arena.reset_if_idle()


func track_player(player: Player) -> void:
	if player == null:
		return
	encounters_node.focus = player
	grass.focus = player
	arena.player = player
	var dt := get_process_delta_time()
	_night_timer -= dt
	if _night_timer <= 0.0:
		_night_timer = 0.5
		_update_night()
	var p := Vector2(player.global_position.x, player.global_position.z)
	_area_timer -= dt
	if _area_timer <= 0.0:
		_area_timer = 0.5
		GameState.reveal_map(p, MAP_REVEAL_RADIUS)
		var area := area_at(p)
		if area != _current_area:
			_current_area = area
			area_entered.emit(area, String(SikLayout.AREAS[area]))


func _update_night() -> void:
	if day_night is SikDayNight and hut_village:
		hut_village.set_night((day_night as SikDayNight).night_amount())


func area_at(p: Vector2) -> StringName:
	return layout.area_at(p)


func current_area() -> StringName:
	return _current_area


## 지도 바탕 그림(1픽셀 = 2m): 땅 색 그대로, 고인돌·선돌은 회색 점, 나무는 짙은 초록, 움집은 누렇게, 제단 울은 짙은 회색
func map_texture() -> ImageTexture:
	if _map_texture:
		return _map_texture
	var img := terrain.map_image()
	var n := terrain.cells
	var cell := terrain.cell
	var half := SikLayout.HALF_SIZE
	var dot := func(p: Vector2, col: Color, r: int) -> void:
		var px := int((p.x + half) / cell)
		var pz := int((p.y + half) / cell)
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				img.set_pixel(clampi(px + dx, 0, n - 1), clampi(pz + dz, 0, n - 1), col)
	for item: Array in layout.decor():
		var kind: int = item[0]
		match kind:
			SikLayout.Deco.PINE, SikLayout.Deco.BROADLEAF:
				dot.call(item[1], Color(0.12, 0.22, 0.1), 0)
			SikLayout.Deco.DOLMEN:
				dot.call(item[1], Color(0.62, 0.6, 0.55), 1)
			SikLayout.Deco.MENHIR, SikLayout.Deco.ROCK:
				dot.call(item[1], Color(0.45, 0.44, 0.42), 0)
	for h: Vector2 in SikVillage.HUTS:
		dot.call(SikLayout.VILLAGE + h, Color(0.78, 0.62, 0.32), 1)
	var r := SikLayout.ARENA
	var wall := Color(0.3, 0.3, 0.32)
	var steps := int(r.size.x / cell)
	for i in steps + 1:
		var t := float(i) / float(steps)
		dot.call(Vector2(lerpf(r.position.x, r.end.x, t), r.position.y), wall, 0)
		dot.call(Vector2(r.position.x, lerpf(r.position.y, r.end.y, t)), wall, 0)
		dot.call(Vector2(r.end.x, lerpf(r.position.y, r.end.y, t)), wall, 0)
		var x := lerpf(r.position.x, r.end.x, t)
		if absf(x - SikLayout.ARENA_GATE.x) > SikLayout.ARENA_GATE_W * 0.5:
			dot.call(Vector2(x, r.end.y), wall, 0)
	_map_texture = ImageTexture.create_from_image(img)
	return _map_texture


func fill_surroundings() -> void:
	grass.fill_now()
	encounters_node.fill_now()


# --- 블록성 안뜰의 식시티 포탈 ---

## 블록성 안뜰 북쪽(왕좌 옆)에 식시티로 가는 포탈을 세운다. 안뜰 가운데(남쪽)를 바라본다.
## 「거대 렉오」를 쓰러뜨린 캐릭터에게만 보이고 그 캐릭터만 탄다(RegionPortal.is_open_for). 쓰러뜨리는 순간 알림을 띄운다.
static func place_entry_portal(parego: ParegoWorld) -> RegionPortal:
	var portal := RegionPortal.new()
	portal.name = "SikCityPortal"
	portal.required_boss = RegionDB.unlock_boss(RegionDB.SIKCITY)
	portal.destination = RegionDB.SIKCITY
	portal.frame_style = &"brick"
	var arena := parego.arena
	var at := Vector2(ParegoLayout.THRONE.x + 12.0, ParegoLayout.THRONE.y + 6.0)
	portal.position = parego.ground_point(at)
	# 앞(+Z)이 안뜰 가운데(남쪽)를 본다.
	portal.rotation.y = 0.0
	parego.add_child(portal)
	if arena:
		arena.boss_defeated.connect(func(_first: bool) -> void:
			var dest := RegionDB.region_name(RegionDB.SIKCITY)
			GameEvents.notify("왕좌 옆에 포탈이 열렸다 — %s%s 가는 길(E로 탄다)" % [dest, RegionPortal.ro_particle(dest)],
				GameEvents.NoticeKind.INFO))
	return portal
