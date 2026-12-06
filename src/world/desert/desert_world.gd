class_name DesertWorld
extends RegionWorld
## 2지역 「세디아」(사막, 한 변 896m). 1지역 늪턱 구렁을 쓰러뜨린 캐릭터만 포탈로 들어온다.
## 모래 언덕과 바위 탁자, 무너진 신전, 선인장 골짜기, 북쪽 끝 「스핑크스의 뜰」에 선 대피라미드.
## 보스 스핑크스는 대피라미드 안(실내 구역 PyramidWorld) 미로 끝의 방에 있다. 피라미드 입구 문으로 드나든다.
## 푸른 샘, 거인의 뼈 골짜기, 마른 물길이 있고, 곳곳의 보급 비콘끼리 공명 이동으로 오갈 수 있다.
## 도착 지점 「세디아 관문」에 거점(휴식·부활·저장)과 퍼시 외곽권으로 돌아가는 포탈이 있다.
## 사막에 서 있는 선인장은 장식이 아니라 모두 몬스터다(DesertLayout.ENCOUNTERS).

const MAP_REVEAL_RADIUS := 52.0
## 보급 비콘 이름
const BEACON_NAMES := {
	&"oasis": "푸른 샘", &"mesa_shade": "바위 탁자 그늘", &"temple_steps": "신전 앞", &"bone_valley": "뼈 골짜기 어귀",
}

var layout: DesertLayout
var terrain: DesertTerrain
var decor: DesertDecor
## 스핑크스의 뜰에 선 대피라미드(바깥)와 입구 문
var pyramid: PyramidExterior
var encounters_node: DesertEncounters
## 퍼시 외곽권으로 돌아가는 포탈(늪턱 구렁을 쓰러뜨린 캐릭터에게만 보인다)
var return_portal: RegionPortal
## 도착 거점
var gate_supply: SupplyPoint

var _current_area: StringName = &""
var _area_timer: float = 0.0
var _map_texture: ImageTexture


func _ready() -> void:
	layout = DesertLayout.new()
	terrain = DesertTerrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build(layout)
	day_night = DesertDayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	decor = DesertDecor.new()
	decor.name = "Decor"
	add_child(decor)
	decor.build(terrain, layout)
	_place_gate()
	_place_beacons()
	pyramid = PyramidExterior.new()
	pyramid.setup(self)
	add_child(pyramid)
	# 내비게이션은 장식·관문·피라미드의 충돌체만 읽는다(지형은 칸마다 따로 넣는다).
	for n: Node in [decor, pyramid]:
		n.add_to_group(RegionEncounters.NAV_SOURCE_GROUP)
	encounters_node = DesertEncounters.new()
	encounters_node.name = "Encounters"
	add_child(encounters_node)
	encounters_node.build(self)
	register_contents()


## 관문: 거점과 돌아가는 포탈
func _place_gate() -> void:
	var c := DesertLayout.GATE
	gate_supply = SupplyPoint.new()
	gate_supply.name = "Supply_sedia_gate"
	gate_supply.label_text = "세디아 관문"
	var to_dunes := DesertLayout.DUNE_SEA - c
	gate_supply.rotation.y = atan2(-to_dunes.x, -to_dunes.y)
	gate_supply.position = terrain.point_at(c + Vector2(3.0, 1.0))
	add_child(gate_supply)
	return_portal = RegionPortal.new()
	return_portal.name = "PercyPortal"
	return_portal.required_boss = RegionDB.unlock_boss(RegionDB.SEDIA)
	return_portal.destination = RegionDB.PERCY
	var at := c + Vector2(-8.0, 8.0)
	var face := DesertLayout.DUNE_SEA - at
	return_portal.rotation.y = atan2(face.x, face.y)
	return_portal.position = terrain.point_at(at)
	add_child(return_portal)


## 넓어진 땅의 보급 비콘: 길 쪽을 바라보게 놓는다.
func _place_beacons() -> void:
	for id: StringName in DesertLayout.BEACONS:
		var at: Vector2 = DesertLayout.BEACONS[id]
		var sp := SupplyPoint.new()
		sp.name = "Supply_%s" % id
		sp.label_text = String(BEACON_NAMES.get(id, "보급 거점"))
		var road := at
		var best := INF
		for line: Array[Vector2] in layout.path_lines():
			var c := FieldLayout.closest_on_polyline(at, line)
			if c.distance_to(at) < best:
				best = c.distance_to(at)
				road = c
		var look := road - at if best > 1.0 else Vector2(1, 0)
		sp.rotation.y = atan2(-look.x, -look.y) + PI
		sp.position = terrain.point_at(at)
		add_child(sp)


# --- 지역 공통(RegionWorld) ---

func region_id() -> StringName:
	return RegionDB.SEDIA


func area_labels() -> Dictionary:
	return DesertLayout.AREA_LABELS


func half_extent() -> float:
	return DesertLayout.HALF_SIZE


func map_reveal_radius() -> float:
	return MAP_REVEAL_RADIUS


func ground_point(p: Vector2) -> Vector3:
	return terrain.point_at(p)


## 보스 싸움은 피라미드 안에서 한다(바깥에는 보스 체력바가 없다).
func boss_bar_state() -> Dictionary:
	return {}


## 나침반 해골: 아직 스핑크스를 쓰러뜨리지 않았으면 스핑크스가 있는 대피라미드를 가리킨다.
func boss_marker() -> Vector2:
	if pyramid == null or GameState.boss_defeated(RegionDB.boss_of(RegionDB.SEDIA)):
		return Vector2.INF
	return pyramid.marker_point()


func default_respawn() -> Transform3D:
	return return_portal.exit_transform() if return_portal else Transform3D(Basis(), terrain.point_at(DesertLayout.GATE))


## 피라미드 안에서 나오면 입구 앞, 다른 지역에서 오면 관문 포탈 앞
func arrival_transform(from_region: StringName) -> Transform3D:
	if from_region == RegionDB.PYRAMID and pyramid:
		return pyramid.arrival_transform()
	return default_respawn()


func arrival_point(from_region: StringName) -> SupplyPoint:
	if from_region == RegionDB.PYRAMID and pyramid:
		return pyramid.supply
	return gate_supply


## 휴식하면 야외 무리가 제자리로 돌아간다.
func reset_all_encounters() -> void:
	if encounters_node:
		encounters_node.on_rest()
	super.reset_all_encounters()


func track_player(player: Player) -> void:
	if player == null:
		return
	encounters_node.focus = player
	var p := Vector2(player.global_position.x, player.global_position.z)
	_area_timer -= get_process_delta_time()
	if _area_timer <= 0.0:
		_area_timer = 0.5
		GameState.reveal_map(p, MAP_REVEAL_RADIUS)
		var area := area_at(p)
		if area != _current_area:
			_current_area = area
			area_entered.emit(area, String(DesertLayout.AREAS[area]))


func area_at(p: Vector2) -> StringName:
	if p.distance_to(DesertLayout.SPHINX_CENTER) < DesertLayout.SPHINX_RADIUS + 14.0:
		return &"sphinx_court"
	if p.distance_to(DesertLayout.GATE) < 30.0:
		return &"sedia_gate"
	if p.distance_to(DesertLayout.RUINS) < 40.0:
		return &"sunken_temple"
	if p.distance_to(DesertLayout.CACTUS_VALLEY) < 46.0 * DesertLayout.SCALE * 0.7:
		return &"cactus_valley"
	if p.distance_to(DesertLayout.MESAS) < 56.0 * DesertLayout.SCALE * 0.7:
		return &"mesa_plateau"
	if p.distance_to(DesertLayout.WORM_FLATS) < 38.0 * DesertLayout.SCALE * 0.7:
		return &"singing_sands"
	if p.distance_to(DesertLayout.OASIS) < DesertLayout.OASIS_RADIUS + 40.0:
		return &"oasis"
	if p.distance_to(DesertLayout.BONE_VALLEY) < DesertLayout.BONE_RADIUS + 20.0:
		return &"bone_valley"
	if layout.distance_to_wadi(p) < DesertLayout.WADI_HALF_WIDTH + 8.0:
		return &"dry_wadi"
	return &"dune_sea"


func current_area() -> StringName:
	return _current_area


## 지도 바탕 그림(1픽셀 = 2m): 모래 색, 북서에서 드는 음영, 길, 바위 탁자, 신전, 뜰, 샘
## (지형을 계산할 때 함께 구해 둔 것을 쓴다: TerrainGrid.map_rgb)
func map_texture() -> ImageTexture:
	if _map_texture:
		return _map_texture
	_map_texture = ImageTexture.create_from_image(terrain.map_image())
	return _map_texture


func fill_surroundings() -> void:
	encounters_node.fill_now()
