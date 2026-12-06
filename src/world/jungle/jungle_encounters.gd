class_name JungleEncounters
extends RegionEncounters
## 베르데온 밀림의 야외 무리(기획서 §14.5, §19.3). 규칙은 RegionEncounters에 있다(세디아·퍼시 외곽권과 같다):
## - 무리는 플레이어 가까이에서만 만들고(지연 생성), 멀리 떨어진 무리는 멈춰 둔다. 전멸한 무리는 시간이 지나 다시 나타난다.
## - 낮·밤이 바뀌면 시간을 타는 무리(밤의 표범, 낮의 독개구리·왕부리새)는 플레이어가 멀리 있을 때 새 구성으로 바뀐다.
## - 내비게이션은 플레이어 둘레 칸만 굽는다. 칸마다 지형 면과 나무 밑동·바위(JungleScatter)를 장애물로 넣는다.
## - 정글투숭이는 언제나 둘씩 짝을 지어 다닌다(무리의 투숭이 수는 늘 짝수다, JungleLayout).

var _jungle: JungleWorld


func build(jungle: JungleWorld) -> void:
	_jungle = jungle
	build_groups(jungle, jungle.layout.encounter_specs())


func _terrain() -> TerrainGrid:
	return _jungle.terrain if _jungle else null


func _obstacles_in(rect: Rect2) -> PackedVector4Array:
	return _jungle.scatter.obstacles_in(rect) if _jungle and _jungle.scatter else PackedVector4Array()


func _default_origin() -> Vector2:
	return JungleLayout.GATE
