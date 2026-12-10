class_name ScopeOverlay
extends Control
## 저격 조준경 화면(조준경이 달린 총의 정조준). 화면 전체가 검게 가려지고 가운데 둥근 렌즈 안으로만 보인다.
## 렌즈 가장자리는 안쪽으로 부드럽게 어두워진다. 십자선은 위·아래·왼쪽·오른쪽에서 들어오는 굵은 검은 막대가
## 가운데 가까이에서 가는 선으로 바뀌고, 가는 선 위에는 일정 간격의 작은 점(밀닷), 정가운데에는 빨간 점과
## 그 아래 작은 반원, 아래쪽에는 거리 눈금(300·400·500·600)이 있다. 모두 코드로 직접 그린다(오리지널).
## 숨에 따라 렌즈가 아주 살짝 흔들리고, 쏘면 반동으로 위로 크게 튀었다가 돌아온다(보이는 것만: 탄은 화면 정중앙으로 간다).
## 어두울 때(night)는 야간투시 조준경: 렌즈 안은 NightVision이 초록빛으로 밝히고, 테두리 두 겹·막대·십자선·눈금·가운데 점이
## 모두 초록으로 은은하게 빛난다(넓고 옅은 빛 한 겹 위에 밝은 선).
## amount(0~1)로 넘어간다: 눈을 조준경에 대는 동안 바깥 가림이 짙어지고, 가운데에서 잠깐 어두워졌다(눈 깜빡임) 밝아진다.

## 원형 시야 바깥을 나누는 조각 수
const SEGMENTS := 96
const RETICLE := Color(0.02, 0.02, 0.02)
const RED_DOT := Color(1.0, 0.12, 0.08)
## 야간투시 조준경의 빛나는 초록(sRGB)
const NV_GREEN := Color(0.45, 1.0, 0.42)
## 거리 눈금(위에서 아래로): [반지름 비율 높이, 줄 반폭 비율, 숫자]
const RANGE_MARKS := [[0.16, 0.13, "300"], [0.24, 0.1, "400"], [0.32, 0.075, "500"], [0.40, 0.055, "600"]]

## 조준경 화면이 덮인 정도(0 없음 ~ 1 다 덮임)
var amount: float = 1.0
## 야간투시 조준경으로 그릴지(HUD가 지역·시각을 보고 정한다)
var night: bool = false
var _time: float = 0.0
## 렌즈 안쪽 가장자리 그늘(가운데 투명 → 테두리 검정, 부드러운 방사 그라데이션)
var _edge_tex: GradientTexture2D
var _kick: float = 0.0
var _kick_side: float = 0.0


func _ready() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 1))
	g.add_point(0.72, Color(0, 0, 0, 0))
	g.add_point(0.9, Color(0, 0, 0, 0.35))
	_edge_tex = GradientTexture2D.new()
	_edge_tex.gradient = g
	_edge_tex.fill = GradientTexture2D.FILL_RADIAL
	_edge_tex.fill_from = Vector2(0.5, 0.5)
	_edge_tex.fill_to = Vector2(1.0, 0.5)
	_edge_tex.width = 512
	_edge_tex.height = 512


## 쏠 때 HUD가 부른다: 렌즈가 반동으로 위로 튄다.
func on_fired() -> void:
	_kick = minf(_kick + 1.0, 1.4)
	_kick_side = randf_range(-0.35, 0.35)


func _process(delta: float) -> void:
	_time += delta
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-7.0 * delta))
	if visible:
		queue_redraw()


## 원형 시야의 반지름(픽셀)
func lens_radius() -> float:
	return minf(size.x, size.y) * 0.46


## 렌즈 가운데가 화면 가운데에서 벗어난 양(숨·반동)
func lens_offset() -> Vector2:
	var u := minf(size.x, size.y) / 900.0
	var breath := Vector2(sin(_time * 0.83) * 2.2 + sin(_time * 1.9) * 0.6, sin(_time * 1.21 + 0.7) * 1.6) * u
	var k := _kick * _kick
	return breath + Vector2(_kick_side * 40.0 * k, -70.0 * k) * u


func _draw() -> void:
	var a := clampf(amount, 0.0, 1.0)
	if a <= 0.001:
		return
	var s := size
	var c := s * 0.5 + lens_offset()
	var radius := lens_radius()
	# 원 바깥: 원 둘레와 화면을 다 덮는 큰 원 사이를 겹치지 않는 사각 조각으로 채운다
	# (반투명 사각형을 겹쳐 그리면 겹친 곳만 짙어져 네모난 자국이 남는다).
	var dark := Color(0, 0, 0, a)
	var far := s.length() + 200.0
	for i in SEGMENTS:
		var t0 := TAU * float(i) / SEGMENTS
		var t1 := TAU * float(i + 1) / SEGMENTS
		var d0 := Vector2(cos(t0), sin(t0))
		var d1 := Vector2(cos(t1), sin(t1))
		draw_colored_polygon(PackedVector2Array([c + d0 * radius, c + d0 * far, c + d1 * far, c + d1 * radius]), dark)
	# 렌즈 가장자리의 그늘: 안쪽으로 갈수록 옅어지는 띠(부드럽게 어두워짐)
	if _edge_tex:
		draw_texture_rect(_edge_tex, Rect2(c - Vector2.ONE * (radius + 1.0), Vector2.ONE * (radius + 1.0) * 2.0), false,
			Color(1, 1, 1, a * (0.7 if night else 1.0)))
	if night:
		# 빛나는 테두리 두 겹(넓고 옅은 빛 위에 밝은 선)
		for ring: float in [0.985, 0.93]:
			draw_arc(c, radius * ring, 0.0, TAU, SEGMENTS, Color(NV_GREEN, 0.16 * a), 9.0)
			draw_arc(c, radius * ring, 0.0, TAU, SEGMENTS, Color(NV_GREEN, 0.85 * a), 2.0)
		# 빛 번짐 한 겹 → 밝은 선 한 겹
		_draw_reticle(c, radius, a, Color(NV_GREEN, 0.14 * a), 6.0, Color(NV_GREEN, 0.2 * a))
		_draw_reticle(c, radius, a, Color(NV_GREEN.lightened(0.2), 0.95 * a), 0.0, Color(NV_GREEN.lightened(0.4), a))
	else:
		_draw_reticle(c, radius, a, Color(RETICLE, 0.95 * a), 0.0, Color(RED_DOT, a))
	# 넘어가는 도중의 눈 깜빡임: 화면이 잠깐 어두워진다.
	var blink := sin(a * PI) * 0.85
	if blink > 0.01:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, blink))


## col: 선 색, grow: 선을 더 굵게(빛 번짐 한 겹을 그릴 때), center_col: 가운데 점 색
func _draw_reticle(c: Vector2, radius: float, a: float, col: Color, grow: float, center_col: Color) -> void:
	var u := radius / 414.0
	var thick := maxf(radius * 0.032, 5.0) + grow
	var thin := maxf(1.6 * u, 1.2) + grow
	var inner := radius * 0.5
	# 굵은 막대(바깥 → 렌즈 반지름의 절반까지). 아래 막대는 거리 눈금 아래에서 시작한다.
	for d in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(c + d * (radius + 4.0), c + d * inner, col, thick)
		# 굵은 막대 끝을 살짝 뾰족하게
		var side := Vector2(-d.y, d.x) * thick * 0.5
		draw_colored_polygon(PackedVector2Array([c + d * inner + side, c + d * inner - side, c + d * (inner - thick * 0.8)]), col)
	draw_line(c + Vector2.DOWN * (radius + 4.0), c + Vector2.DOWN * (radius * 0.55), col, thick)
	# 가는 선(가운데를 지나는 십자)
	draw_line(c + Vector2.LEFT * inner, c + Vector2.RIGHT * inner, col, thin)
	draw_line(c + Vector2.UP * inner, c + Vector2.DOWN * radius * 0.55, col, thin)
	# 밀닷: 가는 선 위에 일정 간격으로
	var dot_r := maxf(2.6 * u, 1.6) + grow * 0.5
	for i in range(1, 5):
		var off := radius * 0.1 * i
		for d in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
			draw_circle(c + d * off, dot_r, col)
	# 아래쪽 거리 눈금(가로 줄과 숫자)
	var font := ThemeDB.fallback_font
	var fsize := maxi(11, int(15.0 * u))
	for m: Array in RANGE_MARKS:
		var y := c.y + radius * float(m[0])
		var hw := radius * float(m[1])
		draw_line(Vector2(c.x - hw, y), Vector2(c.x + hw, y), col, maxf(2.0 * u, 1.4) + grow)
		draw_circle(Vector2(c.x, y), dot_r * 0.8, col)
		var label: String = m[2]
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		draw_string(font, Vector2(c.x - hw - tw - 6.0 * u, y + fsize * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1,
			fsize, col)
	# 정가운데 빨간 점과 그 아래 작은 반원
	draw_arc(c + Vector2(0, radius * 0.018), radius * 0.045, 0.15, PI - 0.15, 24, col, maxf(1.8 * u, 1.3) + grow)
	if grow <= 0.0 and not night:
		draw_circle(c, maxf(3.2 * u, 2.2) + 1.0, Color(0, 0, 0, 0.6 * a))
	draw_circle(c, maxf(3.2 * u, 2.2) + grow, center_col)
