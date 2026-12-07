class_name JungleWorld
extends RegionWorld
## 3지역 「써디 정글」(한 변 896m). 2지역 보스 스핑크스를 쓰러뜨린 캐릭터만 스핑크스의 방 포탈로 들어온다.
## 울창한 나무와 덩굴, 투숭이 바위, 천둥 폭포와 에메랄드 강, 거목의 뿌리, 고사리 골짜기, 안개 늪, 덩굴 신전,
## 북쪽 깊은 곳의 보스 전장 「짐승왕의 광장」(보스 「동물의 왕-국」).
## 도착 지점 「밀림 관문」에 거점(휴식·부활·저장)과 대피라미드 스핑크스의 방으로 돌아가는 포탈이 있다.
## 곳곳의 보급 비콘끼리 공명 이동으로 오갈 수 있다. 넓은 지역이라 나무·무리·내비게이션은 플레이어 둘레만 만든다.

const MAP_REVEAL_RADIUS := 52.0
## 수관 아래의 어둠(낮에도 빛이 줄고 초록 안개가 낀다): 빈터 0, 밀림 0.4, 늪 0.6
const CANOPY_SHADE := 0.4
const SWAMP_SHADE := 0.6

var layout: JungleLayout
var terrain: JungleTerrain
var scatter: JungleScatter
var decor: JungleDecor
var arena: BeastKingArena
var encounters_node: JungleEncounters
## 대피라미드(스핑크스의 방)로 돌아가는 포탈(스핑크스를 쓰러뜨린 캐릭터에게만 보인다)
var return_portal: RegionPortal
## 짐승왕의 광장의 포르스 시티 포탈(「동물의 왕-국」을 쓰러뜨린 캐릭터에게만 보인다, CityWorld.place_entry_portal)
var city_portal: RegionPortal
## 도착 거점
var gate_supply: SupplyPoint

var _current_area: StringName = &""
var _area_timer: float = 0.0
var _map_texture: ImageTexture


func _ready() -> void:
	layout = JungleLayout.new()
	terrain = JungleTerrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build(layout)
	scatter = JungleScatter.new()
	scatter.name = "Scatter"
	add_child(scatter)
	scatter.build(terrain, layout)
	day_night = JungleDayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	decor = JungleDecor.new()
	decor.name = "Decor"
	add_child(decor)
	decor.build(terrain, layout)
	_place_gate()
	_place_beacons()
	arena = BeastKingArena.new()
	arena.setup(self)
	add_child(arena)
	city_portal = CityWorld.place_entry_portal(self)
	# 내비게이션은 랜드마크·보스 전장의 충돌체만 읽는다(지형과 나무는 칸마다 따로 넣는다).
	for n: Node in [decor, arena]:
		n.add_to_group(RegionEncounters.NAV_SOURCE_GROUP)
	encounters_node = JungleEncounters.new()
	encounters_node.name = "Encounters"
	add_child(encounters_node)
	encounters_node.build(self)
	register_contents()


## 관문: 거점과 돌아가는 포탈
func _place_gate() -> void:
	var c := JungleLayout.GATE
	gate_supply = SupplyPoint.new()
	gate_supply.name = "Supply_jungle_gate"
	gate_supply.label_text = "밀림 관문"
	var to_path := JungleLayout.PATH[1] - c
	gate_supply.rotation.y = atan2(-to_path.x, -to_path.y)
	gate_supply.position = terrain.point_at(c + Vector2(4.0, 2.0))
	add_child(gate_supply)
	return_portal = RegionPortal.new()
	return_portal.name = "PyramidPortal"
	return_portal.required_boss = RegionDB.unlock_boss(RegionDB.JUNGLE)
	return_portal.destination = RegionDB.PYRAMID
	var at := c + Vector2(-9.0, 7.0)
	var face := JungleLayout.PATH[1] - at
	return_portal.rotation.y = atan2(face.x, face.y)
	return_portal.position = terrain.point_at(at)
	add_child(return_portal)


## 보급 비콘: 길 쪽을 바라보게 놓는다.
func _place_beacons() -> void:
	for id: StringName in JungleLayout.BEACONS:
		var at: Vector2 = JungleLayout.BEACONS[id]
		var sp := SupplyPoint.new()
		sp.name = "Supply_%s" % id
		sp.label_text = String(JungleLayout.BEACON_NAMES.get(id, "보급 거점"))
		var road := at
		var best := INF
		for line: Array[Vector2] in layout.path_lines():
			var cl := FieldLayout.closest_on_polyline(at, line)
			if cl.distance_to(at) < best:
				best = cl.distance_to(at)
				road = cl
		var look := road - at if best > 1.0 else Vector2(1, 0)
		sp.rotation.y = atan2(-look.x, -look.y) + PI
		sp.position = terrain.point_at(at)
		add_child(sp)


# --- 지역 공통(RegionWorld) ---

func region_id() -> StringName:
	return RegionDB.JUNGLE


func area_labels() -> Dictionary:
	return JungleLayout.AREA_LABELS


func half_extent() -> float:
	return JungleLayout.HALF_SIZE


func map_reveal_radius() -> float:
	return MAP_REVEAL_RADIUS


func ground_point(p: Vector2) -> Vector3:
	return terrain.point_at(p)


func is_spawnable(p: Vector2) -> bool:
	return terrain.height_at(p.x, p.y) > JungleLayout.WATER_LEVEL + 0.3


func boss_bar_state() -> Dictionary:
	return arena.boss_bar_state() if arena else {}


## 나침반 해골: 아직 「동물의 왕-국」을 쓰러뜨리지 않았으면 짐승왕의 광장(보스가 있는 곳)을 가리킨다.
func boss_marker() -> Vector2:
	if arena == null or GameState.boss_defeated(RegionDB.boss_of(RegionDB.JUNGLE)):
		return Vector2.INF
	if arena.is_boss_alive():
		var b := arena.boss.global_position
		return Vector2(b.x, b.z)
	return JungleLayout.PLAZA


func default_respawn() -> Transform3D:
	return return_portal.exit_transform() if return_portal else Transform3D(Basis(), terrain.point_at(JungleLayout.GATE))


## 대피라미드(스핑크스의 방)에서 오면 관문 포탈 앞에, 포르스 시티에서 돌아오면 짐승왕의 광장 포탈 앞에 선다.
func arrival_transform(from_region: StringName) -> Transform3D:
	if from_region == RegionDB.CITY and city_portal:
		return city_portal.exit_transform()
	return default_respawn()


func arrival_point(from_region: StringName) -> SupplyPoint:
	if from_region == RegionDB.CITY and arena and arena.supply:
		return arena.supply
	return gate_supply


func reset_all_encounters() -> void:
	if encounters_node:
		encounters_node.on_rest()
	super.reset_all_encounters()
	if arena:
		arena.reset_if_idle()


## 수관 아래의 어둠: 빈터·강·광장은 밝고, 밀림 속과 늪은 어둡다.
func shade_at(p: Vector2) -> float:
	var swamp := smoothstep(JungleLayout.SWAMP_RADIUS, JungleLayout.SWAMP_RADIUS * 0.5, p.distance_to(JungleLayout.SWAMP))
	var canopy := clampf(layout.tree_density(p) / 0.82, 0.0, 1.0) * CANOPY_SHADE
	return maxf(canopy, swamp * SWAMP_SHADE)


func track_player(player: Player) -> void:
	if player == null:
		return
	encounters_node.focus = player
	scatter.focus = player
	arena.player = player
	var p := Vector2(player.global_position.x, player.global_position.z)
	day_night.local_shade = lerpf(day_night.local_shade, shade_at(p), 1.0 - exp(-2.0 * get_process_delta_time()))
	_area_timer -= get_process_delta_time()
	if _area_timer <= 0.0:
		_area_timer = 0.5
		GameState.reveal_map(p, MAP_REVEAL_RADIUS)
		var area := area_at(p)
		if area != _current_area:
			_current_area = area
			area_entered.emit(area, String(JungleLayout.AREAS[area]))


func area_at(p: Vector2) -> StringName:
	return layout.area_at(p)


func current_area() -> StringName:
	return _current_area


## 지도 바탕 그림(1픽셀 = 2m): 지형 색과 음영, 물, 나무 자리는 짙게
func map_texture() -> ImageTexture:
	if _map_texture:
		return _map_texture
	var img := terrain.map_image()
	var n := terrain.cells
	var cell := terrain.cell
	var half := JungleLayout.HALF_SIZE
	for t in scatter.tree_positions:
		var px := int((t.x + half) / cell)
		var pz := int((t.z + half) / cell)
		if px >= 0 and pz >= 0 and px < n and pz < n:
			img.set_pixel(px, pz, img.get_pixel(px, pz).darkened(0.3))
	_map_texture = ImageTexture.create_from_image(img)
	return _map_texture


func fill_surroundings() -> void:
	scatter.fill_now()
	encounters_node.fill_now()


# --- 대피라미드 스핑크스의 방의 정글 포탈 ---

## 스핑크스의 방 북쪽 벽 앞(스핑크스가 엎드려 있던 자리 뒤)에 써디 정글로 가는 포탈을 세운다.
## 스핑크스를 쓰러뜨린 캐릭터에게만 보이고 그 캐릭터만 탄다(RegionPortal.is_open_for). 쓰러뜨리는 순간 알림을 띄운다.
static func place_entry_portal(pyramid: PyramidWorld) -> RegionPortal:
	var room := PyramidLayout.world_rect(PyramidLayout.CHAMBER)
	var portal := RegionPortal.new()
	portal.name = "JunglePortal"
	portal.required_boss = RegionDB.unlock_boss(RegionDB.JUNGLE)
	portal.destination = RegionDB.JUNGLE
	# 방 북서쪽 구석 가까이, 문(남쪽)을 바라본다.
	portal.position = Vector3(room.position.x + 7.0, 0.0, room.position.y + 4.5)
	portal.rotation.y = 0.0
	pyramid.add_child(portal)
	if pyramid.arena:
		pyramid.arena.boss_defeated.connect(func(_first: bool) -> void:
			var dest := RegionDB.region_name(RegionDB.JUNGLE)
			GameEvents.notify("스핑크스의 방 북쪽에 포탈이 열렸다 — %s%s 가는 길(E로 탄다)" % [dest, RegionPortal.ro_particle(dest)],
				GameEvents.NoticeKind.INFO))
	return portal
