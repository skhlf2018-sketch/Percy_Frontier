class_name PrisonSight
extends RefCounted
## 감옥(7지역)의 "교도관이 보는가" 규칙(화면 없이 테스트한다). 본부장 기본값(사장님 확인 필요):
##  - 교도관은 손전등 불빛(원뿔)으로 본다: 불빛 안(FLASH_RANGE m, 반각 FLASH_HALF_ANGLE도)이면 본다.
##  - 불빛 밖이라도 밝은 곳(식당·켜진 천장 등 밑)에 서 있으면 눈으로 본다(LIT_RANGE m, 시야각 안). 웅크리면 밝은 곳 거리가 반이다.
##  - 아주 가까우면(NEAR_SENSE m) 불빛 밖 어둠에서도 알아챈다(숨소리·발소리).
##  - 숨을 곳(환기구·은신처·사물함 안, 웅크린 그늘)에 있으면 보지 못한다. 감시견만 냄새로 SNIFF_RANGE m 안의 숨은 사람을 찾는다.
##  - 벽에 가리면 보지 못한다(시선 광선은 부르는 쪽이 따로 본다).

const FLASH_RANGE := 17.0
const FLASH_HALF_ANGLE := 24.0
const LIT_RANGE := 24.0
const LIT_FOV := 130.0
const NEAR_SENSE := 2.6
const SNIFF_RANGE := 6.0


## 점(x, z 높이 포함)이 손전등 원뿔 안인지. eye: 손전등 자리, fwd: 손전등이 비추는 쪽(수평 기준, 위아래는 따지지 않는다)
static func in_flashlight(eye: Vector3, fwd: Vector3, point: Vector3, flash_range: float = FLASH_RANGE,
		half_angle: float = FLASH_HALF_ANGLE) -> bool:
	var to := point - eye
	var flat := Vector2(to.x, to.z)
	var f := Vector2(fwd.x, fwd.z)
	if flat.length() > flash_range or f.length_squared() < 0.0001:
		return false
	if flat.length() < 0.5:
		return true
	return rad_to_deg(absf(f.angle_to(flat))) <= half_angle


## 시야 규칙 한 번에(시선 광선 제외). hide_kind: PrisonLayout.hide_kind_at 값, lit: 그 자리가 밝은지
static func can_spot(eye: Vector3, fwd: Vector3, point: Vector3, lit: bool, hide_kind: int, crouching: bool,
		sniffer: bool = false, flash_range: float = FLASH_RANGE) -> bool:
	var dist := Vector2(point.x - eye.x, point.z - eye.z).length()
	var hidden := hide_kind == 1 or (hide_kind == 2 and crouching)
	if hidden:
		return sniffer and dist <= SNIFF_RANGE
	if dist <= NEAR_SENSE:
		return true
	if in_flashlight(eye, fwd, point, flash_range):
		return true
	if lit:
		var reach := LIT_RANGE * (0.5 if crouching else 1.0)
		if dist <= reach:
			var to := Vector2(point.x - eye.x, point.z - eye.z)
			var f := Vector2(fwd.x, fwd.z)
			if f.length_squared() < 0.0001 or rad_to_deg(absf(f.angle_to(to))) <= LIT_FOV * 0.5:
				return true
	if sniffer and dist <= SNIFF_RANGE * 0.6:
		return true
	return false
