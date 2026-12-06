class_name RegionWorld
extends GameWorld
## 이어진 세계의 한 지역(기획서 §12): 퍼시 외곽권(FieldWorld)과 세디아(DesertWorld)가 이어받는다.
## Game·HUD·공명 장치 창은 이 공통 모양만 보고 지역을 다룬다: 지역 발견, 지도, 낮밤, 의뢰 목표, 보스 체력바, 포탈.

## 플레이어가 지역 안의 다른 장소로 들어섰다(발견 알림과 의뢰 진행)
signal area_entered(area_id: StringName, area_name: String)

## 시간과 조명(지역마다 하나). 지역을 옮겨도 시각은 이어진다(Game이 넘긴다).
var day_night: DayNight
## 새 종의 야외 무리(ExtraSpawns의 비율 좌표로 만든다). 표가 없는 지역이면 null.
var extra_spawns: ExtraSpawns
## 마을 시설(대장간·금전점 노점과 주인). 마을이 따로 있는 지역(퍼시)이나 실내 구역이면 null.
var village: RegionVillage


## 하위 클래스(_ready)가 지형과 기존 무리를 다 만든 뒤에 불린다(부모의 알림은 자식 _ready 다음에 온다).
## 새 종의 야외 무리는 지역 크기에 대한 비율 좌표로 적혀 있어, 지역 크기가 바뀌어도 같은 자리 비율에 생긴다.
func _notification(what: int) -> void:
	if what == NOTIFICATION_READY and not Engine.is_editor_hint():
		spawn_extra_encounters()
		build_village()


## 마을 표(RegionVillage.VILLAGES)에 있는 지역이면 대장간·금전점 노점과 주인을 세운다. 이미 세웠으면 다시 세우지 않는다.
func build_village() -> void:
	if village != null or not RegionVillage.has_village(region_id()):
		return
	village = RegionVillage.new()
	village.name = "Village"
	add_child(village)
	village.build(self)
	register_contents(village)


## 비율 좌표 표(ExtraSpawns.SPAWNS)대로 새 종의 무리를 만든다. 이미 만들었으면 다시 만들지 않는다.
func spawn_extra_encounters() -> void:
	if extra_spawns != null or not ExtraSpawns.has_spawns(region_id()):
		return
	extra_spawns = ExtraSpawns.new()
	extra_spawns.name = "ExtraEncounters"
	add_child(extra_spawns)
	extra_spawns.build(self)
	register_contents(extra_spawns)


## 무리를 세워도 되는 자리인지(물속이 아닌 땅). 기본은 지면이 높이 0.3m보다 높은 곳.
func is_spawnable(p: Vector2) -> bool:
	return ground_point(p).y > 0.3


## 나침반의 지역 보스 해골 표식이 가리킬 곳(x, z). 보이지 않으면 Vector2.INF.
## 아직 쓰러뜨리지 않은 이 지역 보스가 있는 곳을 가리킨다(실내 구역 안에서는 보이지 않는다).
func boss_marker() -> Vector2:
	return Vector2.INF


## 지역 id(RegionDB)
func region_id() -> StringName:
	return &""


func region_name() -> String:
	return RegionDB.region_name(region_id())


## 지역 안의 장소: id → 이름
func areas() -> Dictionary:
	return RegionDB.areas(region_id())


## 지도에 장소 이름을 적을 자리: id → (x, z)
func area_labels() -> Dictionary:
	return {}


func area_name(area_id: StringName) -> String:
	return String(areas().get(area_id, ""))


## 지금 플레이어가 있는 장소
func current_area() -> StringName:
	return &""


## 위치(x, z)의 장소 id
func area_at(_p: Vector2) -> StringName:
	return &""


## 의뢰 단계의 목표 지점(x, z). 없으면 Vector2.INF.
## 의뢰의 hint는 퍼시 외곽권 좌표라서 그 지역(FieldWorld)만 돌려준다. 다른 지역에서는 표식을 내지 않는다.
func quest_hint(_step: Dictionary) -> Vector2:
	return Vector2.INF


## 지도 바탕 그림
func map_texture() -> ImageTexture:
	return null


## 지역의 반쪽 크기(m): 지역은 원점을 가운데로 한 변 2 × half_extent()인 정사각형이다.
## 지역 크기에 대한 비율 좌표(-1..1)를 월드 좌표로 바꿀 때 쓴다: from_unit(u) = u × half_extent().
func half_extent() -> float:
	return 256.0


## 지역 크기 비율 좌표(-1..1, -Y가 북쪽) → 월드 좌표(x, z)
func from_unit(u: Vector2) -> Vector2:
	return u * half_extent()


## 월드 좌표(x, z) → 지역 크기 비율 좌표(-1..1)
func to_unit(p: Vector2) -> Vector2:
	return p / half_extent()


## 지도가 그리는 범위의 절반(지도 가운데가 원점, m)
func map_half_size() -> float:
	return half_extent()


## 지도가 드러나는 반경(m)
func map_reveal_radius() -> float:
	return 44.0


## 위치(x, z)의 지면
func ground_point(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y)


## HUD 보스 체력바 정보. 보스와 싸우는 중이 아니면 빈 사전.
## {name, ratio, phase, thresholds: Array[float], hint, hot}
func boss_bar_state() -> Dictionary:
	return {}


## 다른 지역에서 포탈을 타고 왔을 때 서는 곳
func arrival_transform(_from_region: StringName) -> Transform3D:
	return default_respawn()


## 다른 지역에서 왔을 때 부활 지점이 되는 거점(없으면 null)
func arrival_point(_from_region: StringName) -> SupplyPoint:
	return null


## 위치(x, z)에서 가장 가까운 거점
func nearest_supply_point(p: Vector2) -> SupplyPoint:
	var best: SupplyPoint = null
	var best_d := INF
	for sp in supply_points:
		var d := Vector2(sp.global_position.x, sp.global_position.z).distance_to(p)
		if d < best_d:
			best_d = d
			best = sp
	return best


## 순간이동한 뒤 둘레(풀밭 등)를 곧바로 채운다.
func fill_surroundings() -> void:
	pass


## 지역을 떠날 때(저장 등) 부른다. 기본은 없음.
func on_leave() -> void:
	pass
