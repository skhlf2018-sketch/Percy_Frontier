class_name ScopeOverlay
extends Control
## 저격 조준경 화면. 원형 시야 바깥을 가리고 조준선을 그린다.
## amount(0~1)로 넘어간다: 눈을 조준경에 대는 동안 바깥 가림이 짙어지고, 가운데에서 잠깐 어두워졌다(눈 깜빡임) 밝아진다.

## 원형 시야 바깥을 나누는 조각 수
const SEGMENTS := 96

## 조준경 화면이 덮인 정도(0 없음 ~ 1 다 덮임)
var amount: float = 1.0


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


## 원형 시야의 반지름(픽셀)
func lens_radius() -> float:
	return minf(size.x, size.y) * 0.46


func _draw() -> void:
	var a := clampf(amount, 0.0, 1.0)
	if a <= 0.001:
		return
	var s := size
	var c := s * 0.5
	var radius := lens_radius()
	# 원 바깥: 원 둘레와 화면을 다 덮는 큰 원 사이를 겹치지 않는 사각 조각으로 채운다
	# (반투명 사각형을 겹쳐 그리면 겹친 곳만 짙어져 네모난 자국이 남는다).
	var dark := Color(0, 0, 0, a)
	var far := s.length()
	for i in SEGMENTS:
		var t0 := TAU * float(i) / SEGMENTS
		var t1 := TAU * float(i + 1) / SEGMENTS
		var d0 := Vector2(cos(t0), sin(t0))
		var d1 := Vector2(cos(t1), sin(t1))
		draw_colored_polygon(PackedVector2Array([c + d0 * radius, c + d0 * far, c + d1 * far, c + d1 * radius]), dark)
	# 렌즈 가장자리의 그늘(안쪽으로 옅어지는 띠)
	for k in 12:
		var w := radius * 0.012 * float(k + 1)
		draw_arc(c, radius - w * 0.5, 0.0, TAU, SEGMENTS, Color(0, 0, 0, 0.045 * a), w)
	# 넘어가는 도중의 눈 깜빡임: 화면이 잠깐 어두워진다.
	var blink := sin(a * PI) * 0.85
	if blink > 0.01:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, blink))
	draw_arc(c, radius, 0.0, TAU, SEGMENTS, Color(0.1, 0.1, 0.1, a), 3.0)
	var line := Color(0.05, 0.05, 0.05, 0.9 * a)
	draw_line(Vector2(c.x - radius, c.y), Vector2(c.x - 14.0, c.y), line, 2.0)
	draw_line(Vector2(c.x + 14.0, c.y), Vector2(c.x + radius, c.y), line, 2.0)
	draw_line(Vector2(c.x, c.y - radius), Vector2(c.x, c.y - 14.0), line, 2.0)
	draw_line(Vector2(c.x, c.y + 14.0), Vector2(c.x, c.y + radius), line, 2.0)
	for i in range(1, 5):
		var y := c.y + i * radius * 0.12
		draw_line(Vector2(c.x - 6.0, y), Vector2(c.x + 6.0, y), line, 1.5)
	draw_circle(c, 1.6, Color(0.9, 0.15, 0.1, a))
