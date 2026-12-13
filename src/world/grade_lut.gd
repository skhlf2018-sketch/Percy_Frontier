class_name GradeLut
extends RefCounted
## 화면 색 보정표(3D LUT, 기획서 §23.1 "스타일화된 리얼리즘"). 외부 파일 없이 코드로 한 번 만든다.
## 영화 색보정처럼 아주 약하게만 바꾼다(지역 고유 색과 등급 색·빛기둥 구분은 그대로 읽히게):
##  - 가운데를 축으로 한 약한 S자 대비(어두운 곳은 조금 더 깊게, 밝은 곳은 조금 더 또렷하게)
##  - 그늘은 아주 조금 푸르게, 밝은 곳은 아주 조금 따뜻하게(햇빛과 하늘빛의 대비)
##  - 채도가 낮은 색만 조금 더 선명하게(이미 진한 색은 그대로 — 등급 색이 번지지 않게)
## 입력·출력은 화면에 나가는 색(0~1)이다.

const SIZE := 17
## S자 대비 세기(0 = 그대로)
const CONTRAST := 0.22
## 그늘·밝은 곳 색조
const SHADOW_TINT := Vector3(-0.006, 0.0, 0.01)
const HIGHLIGHT_TINT := Vector3(0.018, 0.008, -0.014)
## 옅은 색 선명하게
const VIBRANCE := 0.14

static var _tex: ImageTexture3D


static func texture() -> ImageTexture3D:
	if _tex == null:
		_tex = _build()
	return _tex


static func clear_cache() -> void:
	_tex = null


## 한 색에 보정을 적용한다(시험에서도 쓴다).
static func grade(c: Vector3) -> Vector3:
	# 어두운 쪽(0.35 아래)은 S자를 줄여 그늘 속이 뭉개지지 않게 한다(숲·밤·세비에서 길과 물건이 보이게).
	var out := Vector3(_contrast(c.x), _contrast(c.y), _contrast(c.z))
	var l := out.dot(Vector3(0.2126, 0.7152, 0.0722))
	out += SHADOW_TINT * pow(1.0 - l, 2.0) + HIGHLIGHT_TINT * l * l
	# 채도: 가장 진한 채널과 가장 옅은 채널의 차이로 잰다.
	var mx := maxf(out.x, maxf(out.y, out.z))
	var mn := minf(out.x, minf(out.y, out.z))
	var sat := (mx - mn) / maxf(mx, 0.0001)
	var gain := VIBRANCE * (1.0 - smoothstep(0.15, 0.6, sat))
	var gray := Vector3(l, l, l)
	out = gray + (out - gray) * (1.0 + gain)
	return out.clamp(Vector3.ZERO, Vector3.ONE)


static func _contrast(x: float) -> float:
	var k := CONTRAST * smoothstep(0.0, 0.35, x)
	return lerpf(x, _curve(x), k)


static func _curve(x: float) -> float:
	# 가운데(0.5)에서 기울기가 가장 큰 부드러운 S자, 0과 1은 그대로
	return x * x * (3.0 - 2.0 * x)


static func _build() -> ImageTexture3D:
	var images: Array[Image] = []
	for b in SIZE:
		var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
		for g in SIZE:
			for r in SIZE:
				var c := Vector3(r, g, b) / float(SIZE - 1)
				var o := grade(c)
				img.set_pixel(r, g, Color(o.x, o.y, o.z))
		images.append(img)
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, SIZE, SIZE, SIZE, false, images)
	return tex
