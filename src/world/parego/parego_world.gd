class_name ParegoWorld
extends RegionWorld
## 5지역 「파레고」(한 변 896m, 블록 장난감 세상 — 지역 이름은 사장님이 지었다).
## 4지역 보스 「파멸된 로봇」을 쓰러뜨린 캐릭터만 기계성 왕좌의 방 포탈로 들어온다(RegionPortal.is_open_for).
## 땅·나무·집·바위가 모두 돌기 달린 알록달록한 블록이다: 돌기 바닥 판과 계단 언덕(ParegoTerrain), 블록 나무·바위·꽃·탑·
## 무지개 다리·공사장·가장자리 산(ParegoDecor), 블록 마을(도착 지점·거점·대장간·금전점, ParegoVillage).
## 적은 모두 블록을 조립해 만든 몬스터다(ParegoSpecies). 넓은 지역이라 무리·내비게이션은 플레이어 둘레만 만든다(ParegoEncounters).
## 곳곳의 보급 비콘끼리 공명 이동으로 오갈 수 있다.
## 보스 「거대 렉오」(사장님이 지은 이름)는 북쪽 「블록성」(ParegoCastle) 안뜰 왕좌에 앉아 있다(GiantRekoArena: 성문 잠김·
## 성 밖 공격 무효·보스전 시작 때 안뜰 몬스터 없애기). 아직 쓰러뜨리지 않았으면 나침반에 해골 표식이 보인다.
## 「거대 렉오」를 쓰러뜨린 캐릭터에게는 안뜰 왕좌 옆에 6지역 「식시티」로 가는 포탈이 보인다(SikWorld.place_entry_portal).

const MAP_REVEAL_RADIUS := 56.0

var layout: ParegoLayout
var terrain: ParegoTerrain
var decor: ParegoDecor
var brick_village: ParegoVillage
var encounters_node: ParegoEncounters
## 블록성과 보스 전장(안뜰)
var castle: ParegoCastle
var arena: GiantRekoArena
## 기계성 왕좌의 방으로 돌아가는 포탈(「파멸된 로봇」을 쓰러뜨린 캐릭터에게만 보인다)
var return_portal: RegionPortal
## 블록성 안뜰 왕좌 옆의 식시티 포탈(「거대 렉오」를 쓰러뜨린 캐릭터에게만 보인다)
var sik_portal: RegionPortal
## 도착 거점(블록 마을)
var gate_supply: SupplyPoint

var _current_area: StringName = &""
var _area_timer: float = 0.0
var _map_texture: ImageTexture
var _night_timer: float = 0.0


func _ready() -> void:
	layout = ParegoLayout.new()
	terrain = ParegoTerrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build(layout)
	day_night = ParegoDayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	decor = ParegoDecor.new()
	decor.name = "Decor"
	add_child(decor)
	decor.build(terrain, layout)
	brick_village = ParegoVillage.new()
	add_child(brick_village)
	brick_village.build(self)
	gate_supply = brick_village.supply
	castle = ParegoCastle.new()
	add_child(castle)
	castle.build(self)
	arena = GiantRekoArena.new()
	arena.setup(self, castle)
	add_child(arena)
	_place_return_portal()
	sik_portal = SikWorld.place_entry_portal(self)
	_place_beacons()
	# 내비게이션은 마을·블록성의 충돌체만 한 번 읽는다(땅은 칸마다, 나무·바위·탑은 칸마다 장애물 상자로 넣는다).
	for n: Node in [brick_village, castle]:
		n.add_to_group(RegionEncounters.NAV_SOURCE_GROUP)
	encounters_node = ParegoEncounters.new()
	encounters_node.name = "Encounters"
	add_child(encounters_node)
	encounters_node.build(self)
	_update_night()
	register_contents()


## 블록 마을 남쪽 끝의 포탈(기계성 왕좌의 방으로 돌아간다). 마을 가운데(북쪽)를 본다.
func _place_return_portal() -> void:
	return_portal = RegionPortal.new()
	return_portal.name = "CitadelPortal"
	return_portal.required_boss = RegionDB.unlock_boss(RegionDB.PAREGO)
	return_portal.destination = RegionDB.CITADEL
	return_portal.frame_style = &"brick"
	var at := ParegoLayout.VILLAGE + Vector2(0, 26)
	return_portal.position = terrain.point_at(at)
	return_portal.rotation.y = PI
	add_child(return_portal)


## 보급 비콘: 가까운 길 쪽을 바라보게 놓는다.
func _place_beacons() -> void:
	for id: StringName in ParegoLayout.BEACONS:
		var at: Vector2 = ParegoLayout.BEACONS[id]
		var sp := SupplyPoint.new()
		sp.name = "Supply_%s" % id
		sp.label_text = String(ParegoLayout.BEACON_NAMES.get(id, "보급 거점"))
		var look := ParegoLayout.VILLAGE - at
		if id == &"castle_site":
			look = ParegoLayout.CASTLE_SITE.get_center() - at
		if look.length_squared() < 0.01:
			look = Vector2(0, -1)
		sp.rotation.y = atan2(-look.x, -look.y)
		sp.position = terrain.point_at(at)
		add_child(sp)


## 마을 시설(대장간·금전점 노점과 주인)을 세우고, 노점을 장난감 플라스틱으로 바꾼다(블록 세상의 가게).
func build_village() -> void:
	super.build_village()
	if village == null:
		return
	for stall in village.stalls:
		ParegoKit.make_plastic_toy(stall)


# --- 지역 공통(RegionWorld) ---

func region_id() -> StringName:
	return RegionDB.PAREGO


func area_labels() -> Dictionary:
	return ParegoLayout.AREA_LABELS


func half_extent() -> float:
	return ParegoLayout.HALF_SIZE


func map_reveal_radius() -> float:
	return MAP_REVEAL_RADIUS


func ground_point(p: Vector2) -> Vector3:
	return terrain.point_at(p)


func is_spawnable(p: Vector2) -> bool:
	return layout.is_open_ground(p, 2.0)


## 나침반 해골: 아직 「거대 렉오」를 쓰러뜨리지 않았으면 보스가 있는 곳(블록성 안뜰)을 가리킨다.
func boss_marker() -> Vector2:
	if arena == null or GameState.boss_defeated(RegionDB.boss_of(RegionDB.PAREGO)):
		return Vector2.INF
	if arena.is_boss_alive():
		var b := arena.boss.global_position
		return Vector2(b.x, b.z)
	return ParegoLayout.THRONE


func boss_bar_state() -> Dictionary:
	return arena.boss_bar_state() if arena else {}


func default_respawn() -> Transform3D:
	return return_portal.exit_transform() if return_portal else Transform3D(Basis(), terrain.point_at(ParegoLayout.VILLAGE))


## 기계성에서 오면 블록 마을의 포탈 앞에, 식시티에서 오면 블록성 안뜰의 식시티 포탈 앞에 선다.
func arrival_transform(from_region: StringName) -> Transform3D:
	if from_region == RegionDB.SIKCITY and sik_portal:
		return sik_portal.exit_transform()
	return default_respawn()


func arrival_point(from_region: StringName) -> SupplyPoint:
	if from_region == RegionDB.SIKCITY:
		var sp := nearest_supply_point(ParegoLayout.CASTLE_FRONT)
		if sp:
			return sp
	return gate_supply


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
			area_entered.emit(area, String(ParegoLayout.AREAS[area]))


## 마을 등불을 시각에 맞춘다.
func _update_night() -> void:
	if day_night is ParegoDayNight and brick_village:
		brick_village.set_night((day_night as ParegoDayNight).night_amount())


func area_at(p: Vector2) -> StringName:
	return layout.area_at(p)


func current_area() -> StringName:
	return _current_area


## 지도 바탕 그림(1픽셀 = 2m): 바닥 판 색과 길·호수, 나무·바위·탑은 짙은 점, 마을 집은 붉게, 블록성 성벽은 짙은 회색
func map_texture() -> ImageTexture:
	if _map_texture:
		return _map_texture
	var img := terrain.map_image()
	var n := terrain.cells
	var cell := terrain.cell
	var half := ParegoLayout.HALF_SIZE
	for item: Array in layout.decor():
		var kind: int = item[0]
		if kind == ParegoLayout.Deco.FLOWER:
			continue
		var p: Vector2 = item[1]
		var px := clampi(int((p.x + half) / cell), 0, n - 1)
		var pz := clampi(int((p.y + half) / cell), 0, n - 1)
		var col := Color(0.08, 0.3, 0.12)
		match kind:
			ParegoLayout.Deco.ROCK:
				col = Color(0.45, 0.46, 0.48)
			ParegoLayout.Deco.TOWER:
				col = Color(0.9, 0.35, 0.5)
			ParegoLayout.Deco.LOOSE:
				col = Color(0.85, 0.75, 0.2)
		img.set_pixel(px, pz, col)
	for spec: Array in ParegoVillage.HOUSES:
		var at: Vector2 = ParegoLayout.VILLAGE + (spec[0] as Vector2)
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				img.set_pixel(clampi(int((at.x + half) / cell) + dx, 0, n - 1), clampi(int((at.y + half) / cell) + dz, 0, n - 1),
					Color(0.75, 0.2, 0.15))
	# 블록성 성벽(성문 자리는 비운다)
	var c := ParegoLayout.CASTLE
	var wall := Color(0.22, 0.23, 0.27)
	var x0 := int((c.position.x + half) / cell)
	var x1 := int((c.end.x + half) / cell) - 1
	var z0 := int((c.position.y + half) / cell)
	var z1 := int((c.end.y + half) / cell) - 1
	var gate_px := int((ParegoLayout.CASTLE_GATE.x + half) / cell)
	for px in range(x0, x1 + 1):
		for t in 2:
			img.set_pixel(clampi(px, 0, n - 1), clampi(z0 + t, 0, n - 1), wall)
			if absi(px - gate_px) > 1:
				img.set_pixel(clampi(px, 0, n - 1), clampi(z1 - t, 0, n - 1), wall)
	for pz in range(z0, z1 + 1):
		for t in 2:
			img.set_pixel(clampi(x0 + t, 0, n - 1), clampi(pz, 0, n - 1), wall)
			img.set_pixel(clampi(x1 - t, 0, n - 1), clampi(pz, 0, n - 1), wall)
	_map_texture = ImageTexture.create_from_image(img)
	return _map_texture


func fill_surroundings() -> void:
	encounters_node.fill_now()


# --- 기계성 왕좌의 방의 파레고 포탈 ---

## 왕좌의 방 북쪽(왕좌 오른쪽)의 다음 지역 포탈 자리에 파레고로 가는 포탈을 세운다. 방 가운데(남쪽)를 바라본다.
## 「파멸된 로봇」을 쓰러뜨린 캐릭터에게만 보이고 그 캐릭터만 탄다(RegionPortal.is_open_for). 쓰러뜨리는 순간 알림을 띄운다.
static func place_entry_portal(citadel: CitadelWorld) -> RegionPortal:
	var portal := RegionPortal.new()
	portal.name = "ParegoPortal"
	portal.required_boss = RegionDB.unlock_boss(RegionDB.PAREGO)
	portal.destination = RegionDB.PAREGO
	portal.frame_style = &"tech"
	var arena := citadel.arena
	portal.position = arena.next_portal_spot if arena else Vector3.ZERO
	# 앞(+Z)이 방 가운데(남쪽)를 본다.
	portal.rotation.y = 0.0
	citadel.add_child(portal)
	if arena:
		arena.boss_defeated.connect(func(_first: bool) -> void:
			var dest := RegionDB.region_name(RegionDB.PAREGO)
			GameEvents.notify("왕좌 옆에 포탈이 열렸다 — %s%s 가는 길(E로 탄다)" % [dest, RegionPortal.ro_particle(dest)],
				GameEvents.NoticeKind.INFO))
	return portal
