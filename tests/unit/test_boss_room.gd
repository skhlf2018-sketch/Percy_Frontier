extends TestCase
## 보스 방의 "방 안" 판정(BossRoom, 사장님 결정: 방 밖에서 쏜 공격은 무효).
## 주임 검사: 방 안인데도 벽에서 0.9~1.2m 안쪽에 서서 쏘면 "밖에서 한 공격"으로 무효가 됐다.
## 싸움이 시작되는 선(entry)과 공격이 유효한 범위(문이 잠긴 동안의 sealed_area)를 나눈다.

## 벽 가운데 줄이 방 사각형인 방(스핑크스의 방·왕좌의 방): 남쪽 벽 가운데에 문(철창)이 있다.
const ROOM := Rect2(-20, -15, 40, 30)
const INSET := 0.9


func _entry() -> Rect2:
	return ROOM.grow(-INSET)


func test_entry_line_rules_while_door_is_open() -> void:
	var sealed: Array[Rect2] = [ROOM]
	# 문이 열려 있는 동안: 싸움이 시작되는 선 안쪽만 방 안이다(문턱·문 밖 통로는 무효).
	assert_false(BossRoom.is_outside(Vector3(0, 0, 0), _entry(), sealed, false), "방 가운데")
	assert_true(BossRoom.is_outside(Vector3(0, 0, 15.0), _entry(), sealed, false), "문턱(벽 가운데 줄)")
	assert_true(BossRoom.is_outside(Vector3(0, 0, 14.5), _entry(), sealed, false), "문턱 바로 안쪽(아직 선을 넘지 않았다)")
	assert_true(BossRoom.is_outside(Vector3(0, 0, 18.0), _entry(), sealed, false), "문 밖 통로")
	assert_true(BossRoom.is_outside(Vector3(19.3, 0, 0), _entry(), sealed, false), "문이 열려 있으면 벽에 붙은 자리도 아직 싸움 밖")


func test_whole_room_counts_once_door_is_locked() -> void:
	var sealed: Array[Rect2] = [ROOM]
	# 벽(두께 0.8m)에 바짝 붙은 플레이어(반지름 0.35m)의 자리: 벽 가운데 줄에서 0.75m 안쪽. 예전에는 무효였다.
	for at: Vector3 in [Vector3(20.0 - 0.75, 0, 3), Vector3(-20.0 + 0.75, 0, -4), Vector3(6, 0, -15.0 + 0.75),
			Vector3(8, 0, 15.0 - 0.75), Vector3(0, 0, 15.0 - 0.525)]:
		assert_false(BossRoom.is_outside(at, _entry(), sealed, true), "문이 잠긴 뒤 벽에 붙은 자리는 방 안: %s" % at)
	assert_true(BossRoom.is_outside(Vector3(0, 0, 15.0 + 0.525), _entry(), sealed, true), "잠긴 철창 바깥은 여전히 무효")
	assert_true(BossRoom.is_outside(Vector3(0, 0, 25.0), _entry(), sealed, true), "문 밖 통로는 여전히 무효")
	# 방 규칙이 없으면(크기 0) 어디서든 들어간다.
	assert_false(BossRoom.is_outside(Vector3(500, 0, 500), Rect2(), sealed, false))


func test_attack_from_outside_ignores_non_player_damage() -> void:
	var sealed: Array[Rect2] = [ROOM]
	assert_false(BossRoom.attack_from_outside(null, _entry(), sealed, false), "info 없는 지속 피해")
	var info := DamageInfo.create(10.0, DamageInfo.Kind.GUN, null)
	assert_false(BossRoom.attack_from_outside(info, _entry(), sealed, false), "공격한 플레이어가 없으면 막지 않는다")


## 블록성처럼 방 사각형이 성벽 안쪽 면이고 창살이 두꺼운 벽(3.2m) 가운데에 있으면, 창살 안쪽 성문 통로도 방 안이다.
func test_inner_passage_of_thick_wall_gate() -> void:
	var court := Rect2(-36.8, -392.8, 73.6, 73.6)
	var gate := Vector3(0, 0, -317.6)
	var passage := BossRoom.inner_passage(court, gate, Vector3.BACK, 6.4)
	assert_true(passage.has_area(), "창살 안쪽 통로")
	assert_near(passage.position.y, court.end.y, 0.001, "안뜰 가장자리에서")
	assert_near(passage.end.y, gate.z, 0.001, "창살 줄까지")
	assert_near(passage.size.x, 6.4, 0.001, "문 너비만큼")
	var sealed: Array[Rect2] = [court, passage]
	var entry := court.grow(-1.2)
	# 잠긴 창살에 안쪽에서 바짝 붙은 자리(창살 두께 0.5m의 반 + 몸 반지름)
	var at_gate := Vector3(0.5, 0, gate.z - 0.25 - 0.35)
	assert_false(BossRoom.is_outside(at_gate, entry, sealed, true), "잠긴 창살 바로 안쪽은 방 안")
	assert_true(BossRoom.is_outside(at_gate, entry, sealed, false), "창살이 열려 있으면 성문 통로는 싸움 밖")
	assert_true(BossRoom.is_outside(Vector3(0.5, 0, gate.z + 0.6), entry, sealed, true), "창살 바깥은 무효")
	assert_true(BossRoom.is_outside(Vector3(5.0, 0, gate.z - 0.6), entry, sealed, true), "문 옆 성벽 속(통로 밖)은 방이 아니다")
	assert_false(BossRoom.is_outside(Vector3(-36.8 + 0.35, 0, -350), entry, sealed, true), "성벽 안쪽 면에 붙은 자리")
	# 창살이 방 가장자리 위에 있으면(벽 가운데 줄이 방 사각형) 따로 통로가 없다.
	assert_false(BossRoom.inner_passage(ROOM, Vector3(0, 0, 15.0), Vector3.BACK, 3.2).has_area())
	# 다른 방향의 문도 같은 규칙
	var east := BossRoom.inner_passage(Rect2(0, 0, 10, 10), Vector3(11.0, 0, 5.0), Vector3.RIGHT, 2.0)
	assert_true(east.has_point(Vector2(10.5, 5.0)), "동쪽 문 안쪽 통로")
	assert_false(east.has_point(Vector2(11.5, 5.0)), "동쪽 문 바깥")
