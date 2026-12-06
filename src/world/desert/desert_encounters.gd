class_name DesertEncounters
extends RegionEncounters
## 세디아의 야외 무리(기획서 §14.5, §19.3). 규칙은 RegionEncounters에 있다(FieldEncounters와 같다):
## - 휴식하면 모두 다시 나타나고, 쓰러지면 교전 중이던 무리만 처음으로 돌아간다(GameWorld).
## - 무리는 플레이어 가까이에서만 만들고, 멀리 떨어진 무리는 멈춰 둔다. 전멸한 무리는 시간이 지나 다시 나타난다.
## - 낮·밤이 바뀌면 시간을 타는 무리(밤의 미라)는 플레이어가 멀리 있을 때 새 구성으로 바뀐다.
## - 내비게이션은 플레이어 둘레 칸만 굽는다(지역이 넓어져 한 번에 다 굽지 않는다).

var _desert: DesertWorld


func build(desert: DesertWorld) -> void:
	_desert = desert
	build_groups(desert, desert.layout.encounter_specs())


func _terrain() -> TerrainGrid:
	return _desert.terrain if _desert else null


func _default_origin() -> Vector2:
	return DesertLayout.GATE
