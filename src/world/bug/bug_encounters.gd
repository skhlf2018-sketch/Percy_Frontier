class_name BugEncounters
extends RegionEncounters
## 8지역 「버그 세상」(이름은 임시)의 야외 무리(기획서 §14.5, §19.3). 규칙은 RegionEncounters에 있다(다른 지역과 같다):
## 무리는 플레이어 가까이에서만 만들고, 전멸한 무리는 한참 뒤(일반 10분, 정예 15분, 희귀 30분) 다시 나타난다(느린 리스폰).
## 밤에만 나오는 희귀 「와이어프레임」은 낮·밤이 바뀌면 플레이어가 멀리 있을 때 구성이 바뀐다.
## 내비게이션은 플레이어 둘레 칸만 굽는다. 상자 나무·기둥·조각은 칸마다 장애물 상자로, 미로·방 벽은 고정 충돌체로 읽는다.

var _bug: BugWorld


func build(world: BugWorld) -> void:
	_bug = world
	build_groups(world, world.layout.encounter_specs())


func _terrain() -> TerrainGrid:
	return _bug.terrain if _bug else null


func _obstacles_in(rect: Rect2) -> PackedVector4Array:
	return _bug.layout.obstacles_in(rect) if _bug else PackedVector4Array()


func _default_drop() -> float:
	return 4.0


func _default_origin() -> Vector2:
	return BugLayout.VILLAGE
