class_name PrisonPatrol
extends EncounterGroup
## 감옥 교도관 한 무리(보통 한 명): 생길 때마다 순찰 길(route)을 넘겨준다. 다시 생기기·휴식·사망 규칙은 EncounterGroup과 같다.

## 순찰 길(월드 좌표, 첫 점에서 생긴다)
var route: Array[Vector3] = []


func spawn_all() -> void:
	super.spawn_all()
	for e in members:
		if is_instance_valid(e) and e is PrisonGuard:
			(e as PrisonGuard).set_patrol(route)
