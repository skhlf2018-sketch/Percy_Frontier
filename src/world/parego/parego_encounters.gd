class_name ParegoEncounters
extends RegionEncounters
## 파레고의 야외 무리(기획서 §14.5, §19.3). 규칙은 RegionEncounters에 있다(다른 지역과 같다):
## - 무리는 플레이어 가까이에서만 만들고(지연 생성), 멀리 떨어진 무리는 멈춰 둔다. 전멸한 무리는 한참 뒤(일반 10분,
##   강화·정예 15분, 희귀 30분) 플레이어가 멀리 있고 보고 있지 않을 때 다시 나타난다(느린 리스폰).
## - 낮·밤이 바뀌면 시간을 타는 무리(낮의 무지개 블록 용)는 플레이어가 멀리 있을 때 새 구성으로 바뀐다.
## - 내비게이션은 플레이어 둘레 칸만 굽는다. 블록 나무·바위·탑은 칸마다 장애물 상자로 넣고, 마을·산·공사장은
##   고정 충돌체(nav_source)로 한 번만 읽는다.

var _parego: ParegoWorld


func build(world: ParegoWorld) -> void:
	_parego = world
	build_groups(world, world.layout.encounter_specs())


func _terrain() -> TerrainGrid:
	return _parego.terrain if _parego else null


func _obstacles_in(rect: Rect2) -> PackedVector4Array:
	return _parego.layout.obstacles_in(rect) if _parego else PackedVector4Array()


func _default_drop() -> float:
	return 6.0


func _default_origin() -> Vector2:
	return ParegoLayout.VILLAGE
