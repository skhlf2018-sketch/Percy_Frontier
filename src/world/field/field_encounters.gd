class_name FieldEncounters
extends RegionEncounters
## 퍼시 외곽권의 야외 무리(기획서 §14.5, §19.3). 규칙은 RegionEncounters에 있다.
## - 지역마다 어울리는 종이 무리를 이룬다: 손으로 둔 무리(FieldLayout.ENCOUNTERS)와 넓어진 땅을 채우는
##   구역별 무리(FieldLayout.generated_encounters). 밤·낮에만 나오는 종도 있다.
## - 무리는 플레이어 가까이에서만 만들고, 내비게이션은 둘레 칸만 굽는다.

var _field: FieldWorld


func build(field: FieldWorld) -> void:
	_field = field
	build_groups(field, field.layout.encounter_specs())


func _terrain() -> TerrainGrid:
	return _field.terrain if _field else null


func _obstacles_in(rect: Rect2) -> PackedVector4Array:
	return _field.scatter.obstacles_in(rect) if _field and _field.scatter else PackedVector4Array()


func _default_origin() -> Vector2:
	return FieldLayout.DROP_SITE
