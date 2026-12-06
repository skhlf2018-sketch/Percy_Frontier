class_name RegionDB
extends RefCounted
## 이어진 세계의 지역 목록(기획서 §12). 지역 id·이름·보스와 지역 안의 장소 이름을 한곳에서 찾는다.
## 지역 사이는 보스 포탈로 오간다: 앞 지역의 보스를 쓰러뜨린 캐릭터에게만 포탈이 보이고 탈 수 있다(RegionPortal).

const PERCY := &"percy_outskirts"
const SEDIA := &"sedia"

## id → {name, number(지역 번호), boss, unlock_boss(이 지역으로 가는 포탈을 여는 보스)}
const REGIONS := {
	PERCY: {"name": "퍼시 외곽권", "number": 1, "boss": &"mire_maw", "unlock_boss": &""},
	SEDIA: {"name": "세디아", "number": 2, "boss": &"sphinx", "unlock_boss": &"mire_maw"},
}
## 지역 순서
const ORDER: Array[StringName] = [PERCY, SEDIA]
## 지역 배치의 판: 1 = 0.5까지(작은 지도), 2 = 넓이 8배로 넓힌 지도. 저장에 남겨 예전 저장을 옮길 때 쓴다.
const LAYOUT_VERSION := 2


## 지역의 반쪽 크기(m). 지역은 원점을 가운데로 한 변 2 × half_extent인 정사각형이다.
static func half_extent(id: StringName) -> float:
	match id:
		PERCY:
			return FieldLayout.HALF_SIZE
		SEDIA:
			return DesertLayout.HALF_SIZE
	return 256.0


## 예전 판(LAYOUT_VERSION 1)의 좌표를 지금 지도로 옮기는 배율(장소 사이 거리가 이만큼 늘었다)
static func legacy_scale(id: StringName) -> float:
	match id:
		PERCY:
			return FieldLayout.SCALE
		SEDIA:
			return DesertLayout.SCALE
	return 1.0


static func has_region(id: StringName) -> bool:
	return REGIONS.has(id)


static func region_name(id: StringName) -> String:
	return String(REGIONS[id].name) if REGIONS.has(id) else "?"


static func region_number(id: StringName) -> int:
	return int(REGIONS[id].number) if REGIONS.has(id) else 0


## 이 지역으로 가는 포탈을 여는 보스(첫 지역은 없음)
static func unlock_boss(id: StringName) -> StringName:
	return REGIONS[id].unlock_boss if REGIONS.has(id) else &""


## 지역 안의 장소: id → 이름
static func areas(id: StringName) -> Dictionary:
	match id:
		PERCY:
			return FieldWorld.AREAS
		SEDIA:
			return DesertLayout.AREAS
	return {}


## 모든 지역의 장소 수(탐사 기록의 "발견한 지역 n / 전체")
static func area_count() -> int:
	var n := 0
	for id in ORDER:
		n += areas(id).size()
	return n


## 장소 이름(어느 지역이든). 모르면 id 그대로.
static func area_name(area_id: StringName) -> String:
	for id in ORDER:
		var a := areas(id)
		if a.has(area_id):
			return String(a[area_id])
	return String(area_id)


## 장소가 속한 지역(모르면 &"")
static func region_of_area(area_id: StringName) -> StringName:
	for id in ORDER:
		if areas(id).has(area_id):
			return id
	return &""
