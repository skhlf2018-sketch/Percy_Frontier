class_name BossRoom
extends RefCounted
## 보스 방의 "방 안에서 한 공격인가" 판정(사장님 결정: 방 밖에서 쏜 공격은 무효).
## 스핑크스의 방(Sphinx)·기계성 왕좌의 방(RuinedRobot)·블록성 안뜰(GiantReko)이 함께 쓴다.
## 두 선을 나눈다(주임 검사: 방 안인데도 벽에서 0.9~1.2m 안쪽에 서서 쏘면 "밖에서 한 공격"으로 무효가 됐다):
##  - 싸움이 시작되는 선(entry = 싸움터의 rect.grow(-INSIDE_INSET)): 여기 들어서야 깨어나고 문이 잠긴다
##    (문턱의 철창과 몸이 겹치지 않는 거리). 문이 열려 있는 동안은 이 안에서 한 공격만 들어간다
##    — 문턱·문 밖 통로에서 쏘는 공격은 예전처럼 무효.
##  - 공격이 유효한 범위(sealed_area): 문이 잠긴 동안(싸우는 중)에는 잠긴 문 안쪽이면 어디든 들어간다
##    — 벽에 바짝 붙은 자리, 잠긴 철창 바로 앞(문 안쪽 통로)까지. 잠긴 문 바깥은 여전히 무효다.
## 화면 없이 테스트한다(is_outside는 순수 함수).


## at(x, z)에 선 플레이어가 "방 밖"인지. entry 크기가 0이면 방 규칙이 없다(어디서든 들어간다).
static func is_outside(at: Vector3, entry: Rect2, sealed_area: Array[Rect2], sealed: bool) -> bool:
	if entry.size == Vector2.ZERO:
		return false
	var p := Vector2(at.x, at.z)
	if entry.has_point(p):
		return false
	if sealed:
		for r in sealed_area:
			if r.has_point(p):
				return false
	return true


## 플레이어가 한 공격인데 방 밖에서 한 것인지(무효). 플레이어가 아닌 것(화상·폭발 같은 지속 피해 등)은 막지 않는다.
static func attack_from_outside(info: DamageInfo, entry: Rect2, sealed_area: Array[Rect2], sealed: bool) -> bool:
	if info == null or entry.size == Vector2.ZERO or not info.is_from_player():
		return false
	var who := info.attacker as Node3D
	if who == null or not is_instance_valid(who):
		return false
	return is_outside(who.global_position, entry, sealed_area, sealed)


## 문 안쪽 통로(x, z): 방 사각형 가장자리에서 문(창살) 줄까지, 문 너비만큼. 창살이 방 가장자리 위나 안쪽에 있으면
## (문이 벽 두께 가운데에 있고 방 사각형이 벽 가운데 줄인 경우) 빈 사각형. 문은 축에 나란한 벽에 있다(out_dir는 ±X·±Z).
static func inner_passage(room: Rect2, door_center: Vector3, out_dir: Vector3, width: float) -> Rect2:
	var c := Vector2(door_center.x, door_center.z)
	var n := Vector2(out_dir.x, out_dir.z).normalized()
	var depth := 0.0
	if n.y > 0.5:
		depth = c.y - room.end.y
	elif n.y < -0.5:
		depth = room.position.y - c.y
	elif n.x > 0.5:
		depth = c.x - room.end.x
	elif n.x < -0.5:
		depth = room.position.x - c.x
	if depth <= 0.0:
		return Rect2()
	var along := Vector2(-n.y, n.x)
	var a := c + along * width * 0.5
	var b := c - n * depth - along * width * 0.5
	return Rect2(a, Vector2.ZERO).expand(b)
