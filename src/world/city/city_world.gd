class_name CityWorld
extends RegionWorld
## 4지역 「포르스 시티」(한 변 896m, 미래도시). 3지역 보스 「동물의 왕-국」을 쓰러뜨린 캐릭터만 짐승왕의 광장 포탈로 들어온다.
## 바둑판 찻길과 고층 건물(창불·네온 간판), 홀로그램 마을(도착 지점·거점·대장간·금전점), 네온 거리, 중앙 광장의 홀로그램 탑,
## 고철 야적장, 발전소, 빛의 공원, 마천루 지구, 북쪽의 「기계성」(성문으로 실내 구역 CitadelWorld에 들어간다).
## 적은 모두 로봇이다(CitySpecies). 넓은 지역이라 무리·내비게이션은 플레이어 둘레만 만든다(CityEncounters).
## 곳곳의 보급 비콘끼리 공명 이동으로 오갈 수 있다. 나침반 해골은 안 잡은 보스가 있는 기계성 성문을 가리킨다.

const MAP_REVEAL_RADIUS := 56.0

var layout: CityLayout
var terrain: CityTerrain
var decor: CityDecor
var castle: CityCastle
var holo: HoloVillage
var encounters_node: CityEncounters
## 짐승왕의 광장으로 돌아가는 포탈(「동물의 왕-국」을 쓰러뜨린 캐릭터에게만 보인다)
var return_portal: RegionPortal
## 도착 거점(홀로그램 마을)
var gate_supply: SupplyPoint

var _current_area: StringName = &""
var _area_timer: float = 0.0
var _map_texture: ImageTexture
var _night_timer: float = 0.0


func _ready() -> void:
	layout = CityLayout.new()
	terrain = CityTerrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build(layout)
	day_night = CityDayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	decor = CityDecor.new()
	decor.name = "Decor"
	add_child(decor)
	decor.build(terrain, layout)
	castle = CityCastle.new()
	add_child(castle)
	castle.build(self)
	holo = HoloVillage.new()
	add_child(holo)
	holo.build(self)
	gate_supply = holo.supply
	_place_return_portal()
	_place_beacons()
	# 내비게이션은 건물·차·성·마을의 충돌체만 읽는다(땅은 칸마다 따로 넣는다).
	for n: Node in [decor, castle, holo]:
		n.add_to_group(RegionEncounters.NAV_SOURCE_GROUP)
	encounters_node = CityEncounters.new()
	encounters_node.name = "Encounters"
	add_child(encounters_node)
	encounters_node.build(self)
	_update_night()
	register_contents()


## 홀로그램 마을 남쪽 끝의 포탈(짐승왕의 광장으로 돌아간다). 마을 가운데(북쪽)를 본다.
func _place_return_portal() -> void:
	return_portal = RegionPortal.new()
	return_portal.name = "JunglePortal"
	return_portal.required_boss = RegionDB.unlock_boss(RegionDB.CITY)
	return_portal.destination = RegionDB.JUNGLE
	return_portal.frame_style = &"tech"
	var at := CityLayout.VILLAGE + Vector2(0, 26)
	return_portal.position = terrain.point_at(at)
	return_portal.rotation.y = PI
	add_child(return_portal)


## 보급 비콘: 가까운 찻길 쪽을 바라보게 놓는다.
func _place_beacons() -> void:
	for id: StringName in CityLayout.BEACONS:
		var at: Vector2 = CityLayout.BEACONS[id]
		var sp := SupplyPoint.new()
		sp.name = "Supply_%s" % id
		sp.label_text = String(CityLayout.BEACON_NAMES.get(id, "보급 거점"))
		var lx := CityLayout.nearest_line(at.x)
		var lz := CityLayout.nearest_line(at.y)
		var look := Vector2(lx - at.x, 0) if absf(lx - at.x) < absf(lz - at.y) else Vector2(0, lz - at.y)
		if id == &"castle_front":
			look = CityLayout.CASTLE_DOOR - at
		if look.length_squared() < 0.01:
			look = Vector2(0, -1)
		sp.rotation.y = atan2(-look.x, -look.y)
		sp.position = terrain.point_at(at)
		add_child(sp)


## 마을 시설(대장간·금전점 노점과 주인)을 세우고 홀로그램으로 보이게 한다(사장님 결정: 마을은 홀로그램).
func build_village() -> void:
	super.build_village()
	if village == null or holo == null:
		return
	for id: StringName in village.npcs:
		var npc: TownNpc = village.npcs[id]
		var tint := Color(1.0, 0.7, 0.35) if npc.service == &"forge" else Color(1.0, 0.85, 0.35)
		holo.make_hologram(npc, tint, 1.4)
	for stall in village.stalls:
		holo.make_hologram(stall, Color(0.35, 0.9, 1.0), 1.0)


# --- 지역 공통(RegionWorld) ---

func region_id() -> StringName:
	return RegionDB.CITY


func area_labels() -> Dictionary:
	return CityLayout.AREA_LABELS


func half_extent() -> float:
	return CityLayout.HALF_SIZE


func map_reveal_radius() -> float:
	return MAP_REVEAL_RADIUS


func ground_point(p: Vector2) -> Vector3:
	return terrain.point_at(p)


func is_spawnable(p: Vector2) -> bool:
	return layout.is_open_ground(p, 2.0)


## 나침반 해골: 아직 「파멸된 로봇」을 쓰러뜨리지 않았으면 기계성 성문을 가리킨다(보스는 성 안에 있다).
func boss_marker() -> Vector2:
	if GameState.boss_defeated(RegionDB.boss_of(RegionDB.CITY)):
		return Vector2.INF
	return CityLayout.CASTLE_DOOR


func default_respawn() -> Transform3D:
	return return_portal.exit_transform() if return_portal else Transform3D(Basis(), terrain.point_at(CityLayout.VILLAGE))


## 기계성에서 나오면 성문 앞에, 밀림에서 오면 홀로그램 마을의 포탈 앞에 선다.
func arrival_transform(from_region: StringName) -> Transform3D:
	if from_region == RegionDB.CITADEL and castle and castle.door:
		return castle.door.exit_transform()
	return default_respawn()


func arrival_point(from_region: StringName) -> SupplyPoint:
	if from_region == RegionDB.CITADEL:
		var sp := supply_point_by_name("Supply_castle_front")
		if sp:
			return sp
	return gate_supply


func reset_all_encounters() -> void:
	if encounters_node:
		encounters_node.on_rest()
	super.reset_all_encounters()


func track_player(player: Player) -> void:
	if player == null:
		return
	encounters_node.focus = player
	var dt := get_process_delta_time()
	decor.tick_plaza(dt)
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
			area_entered.emit(area, String(CityLayout.AREAS[area]))


## 창불·네온 밝기를 시각에 맞춘다.
func _update_night() -> void:
	if day_night is CityDayNight:
		CityKit.set_night((day_night as CityDayNight).night_amount())


func area_at(p: Vector2) -> StringName:
	return layout.area_at(p)


func current_area() -> StringName:
	return _current_area


## 지도 바탕 그림(1픽셀 = 2m): 땅 색과 찻길, 건물은 짙은 남색, 기계성은 검붉게
func map_texture() -> ImageTexture:
	if _map_texture:
		return _map_texture
	var img := terrain.map_image()
	var n := terrain.cells
	var cell := terrain.cell
	var half := CityLayout.HALF_SIZE
	for py in n:
		for px in n:
			var p := Vector2(-half + (px + 0.5) * cell, -half + (py + 0.5) * cell)
			if layout.is_road(p):
				img.set_pixel(px, py, Color(0.16, 0.17, 0.19))
	for row: Array in layout.buildings():
		var r: Rect2 = row[0]
		var x0 := clampi(int((r.position.x + half) / cell), 0, n - 1)
		var x1 := clampi(int((r.end.x + half) / cell), 0, n - 1)
		var z0 := clampi(int((r.position.y + half) / cell), 0, n - 1)
		var z1 := clampi(int((r.end.y + half) / cell), 0, n - 1)
		var shade := clampf(float(row[1]) / 160.0, 0.0, 1.0)
		var col := Color(0.32, 0.36, 0.46).lerp(Color(0.2, 0.22, 0.32), shade)
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				img.set_pixel(x, z, col)
	var cs := CityLayout.CASTLE_SIZE
	for z in range(int((CityLayout.CASTLE.y - cs.y * 0.5 + half) / cell), int((CityLayout.CASTLE.y + cs.y * 0.5 + half) / cell)):
		for x in range(int((CityLayout.CASTLE.x - cs.x * 0.5 + half) / cell), int((CityLayout.CASTLE.x + cs.x * 0.5 + half) / cell)):
			img.set_pixel(clampi(x, 0, n - 1), clampi(z, 0, n - 1), Color(0.3, 0.08, 0.08))
	_map_texture = ImageTexture.create_from_image(img)
	return _map_texture


func fill_surroundings() -> void:
	encounters_node.fill_now()


# --- 짐승왕의 광장의 포르스 시티 포탈 ---

## 짐승왕의 광장 동쪽(왕좌 오른쪽 앞)에 포르스 시티로 가는 포탈을 세운다. 광장 가운데를 바라본다.
## 「동물의 왕-국」을 쓰러뜨린 캐릭터에게만 보이고 그 캐릭터만 탄다(RegionPortal.is_open_for). 쓰러뜨리는 순간 알림을 띄운다.
static func place_entry_portal(jungle: JungleWorld) -> RegionPortal:
	var portal := RegionPortal.new()
	portal.name = "CityPortal"
	portal.required_boss = RegionDB.unlock_boss(RegionDB.CITY)
	portal.destination = RegionDB.CITY
	var at := JungleLayout.PLAZA + Vector2(11.5, -1.0)
	portal.position = jungle.terrain.point_at(at)
	# 앞(+Z)이 광장 가운데(서쪽)를 본다.
	portal.rotation.y = -PI * 0.5
	jungle.add_child(portal)
	if jungle.arena:
		jungle.arena.boss_defeated.connect(func(_first: bool) -> void:
			var dest := RegionDB.region_name(RegionDB.CITY)
			GameEvents.notify("짐승왕의 광장 동쪽에 포탈이 열렸다 — %s%s 가는 길(E로 탄다)" % [dest, RegionPortal.ro_particle(dest)],
				GameEvents.NoticeKind.INFO))
	return portal
