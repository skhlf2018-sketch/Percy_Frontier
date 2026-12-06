class_name DesertWorld
extends RegionWorld
## 2지역 「세디아」(사막, 약 300m). 1지역 늪턱 구렁을 쓰러뜨린 캐릭터만 포탈로 들어온다.
## 모래 언덕과 바위 탁자, 무너진 신전, 선인장 골짜기, 북쪽 끝 「스핑크스의 뜰」에 선 대피라미드.
## 보스 스핑크스는 대피라미드 안(실내 구역 PyramidWorld) 미로 끝의 방에 있다. 피라미드 입구 문으로 드나든다.
## 도착 지점 「세디아 관문」에 거점(휴식·부활·저장)과 퍼시 외곽권으로 돌아가는 포탈이 있다.
## 사막에 서 있는 선인장은 장식이 아니라 모두 몬스터다(DesertLayout.ENCOUNTERS).

const MAP_REVEAL_RADIUS := 40.0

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
	pyramid = PyramidExterior.new()
	pyramid.setup(self)
	add_child(pyramid)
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


# --- 지역 공통(RegionWorld) ---

func region_id() -> StringName:
	return RegionDB.SEDIA


func area_labels() -> Dictionary:
	return DesertLayout.AREA_LABELS


func map_half_size() -> float:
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
	if p.distance_to(DesertLayout.RUINS) < 32.0:
		return &"sunken_temple"
	if p.distance_to(DesertLayout.CACTUS_VALLEY) < 46.0:
		return &"cactus_valley"
	if p.distance_to(DesertLayout.MESAS) < 56.0:
		return &"mesa_plateau"
	if p.distance_to(DesertLayout.WORM_FLATS) < 38.0:
		return &"singing_sands"
	return &"dune_sea"


func current_area() -> StringName:
	return _current_area


## 지도 바탕 그림(1픽셀 = 2m): 모래 색, 북서에서 드는 음영, 길, 바위 탁자, 신전, 뜰
func map_texture() -> ImageTexture:
	if _map_texture:
		return _map_texture
	var n := DesertTerrain.CELLS
	var side := DesertTerrain.SIDE
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for zi in n:
		for xi in n:
			var h := terrain.heights[zi * side + xi]
			var col := terrain.colors[zi * side + xi]
			var h_nw := terrain.heights[maxi(zi - 1, 0) * side + maxi(xi - 1, 0)]
			col = col * clampf(1.0 + (h - h_nw) * 0.2, 0.6, 1.3)
			img.set_pixel(xi, zi, Color(col.r, col.g, col.b))
	img.resize(n * 2, n * 2, Image.INTERPOLATE_BILINEAR)
	_map_texture = ImageTexture.create_from_image(img)
	return _map_texture
