class_name BossBar
extends Control
## 보스 체력바(화면 위 가운데, 기획서 §16·§22.1): 이름과 단계, 체력, 단계가 바뀌는 눈금, 방금 깎인 만큼 옅게 남는 자국,
## 약점이 드러났을 때의 알림. 보스와 싸우는 동안에만 보인다.

const FILL := Color(0.82, 0.2, 0.16)
const TRAIL := Color(1.0, 0.86, 0.7, 0.75)
const BACK := Color(0.05, 0.05, 0.06, 0.78)
const EDGE := Color(1.0, 1.0, 1.0, 0.18)
const HINT_COLOR := Color(1.0, 0.72, 0.3)
const BAR_HEIGHT := 14.0
## 8지역 보스 「오류」의 거짓 체력바: 정직한 순간은 또렷한 밝은 테두리와 「정직」 표, 거짓말하는 동안은 막대가 조각조각 어긋나 깨져 보인다.
## 깨진 모양은 거짓말 구간마다 한 번 정해지고 그 구간 안에서는 움직이지 않는다(깜빡임 없음).
const TRUTH_COLOR := Color(0.55, 1.0, 0.92)
const LIE_COLOR := Color(0.95, 0.35, 0.9)
const LIE_FILL := Color(0.62, 0.3, 0.5)
const LIE_SEGMENTS := 18

var boss_name: String = ""
var ratio: float = 1.0
var phase: int = 1
## 단계가 바뀌는 체력 비율(눈금)
var marks: Array[float] = []
var hint: String = ""
var hint_hot: bool = false

## 거짓 체력바 표시(오류 보스만): 켜져 있는지, 거짓말 중인지, 정직한 순간이 얼마나 남았는지(0..1), 거짓말 구간 번호
var lie_display: bool = false
var lying: bool = false
var truth_left: float = 0.0
var lie_cycle: int = 0

var _trail: float = 1.0
var _trail_hold: float = 0.0
var _pulse: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 매 프레임 상태를 넣는다.
func set_state(p_name: String, p_ratio: float, p_phase: int, p_marks: Array[float], p_hint: String, hot: bool) -> void:
	if p_name != boss_name:
		_trail = p_ratio
	boss_name = p_name
	if p_ratio < ratio:
		_trail_hold = 0.6
	elif p_ratio > _trail:
		_trail = p_ratio
	ratio = clampf(p_ratio, 0.0, 1.0)
	phase = p_phase
	marks = p_marks
	hint = p_hint
	hint_hot = hot
	queue_redraw()


## 거짓 체력바 정보(보스 상태 사전의 lying·truth_left·lie_cycle). 그 키가 없으면 보통 체력바로 그린다.
func set_lie_state(st: Dictionary) -> void:
	lie_display = st.has("lying")
	lying = bool(st.get("lying", false))
	truth_left = float(st.get("truth_left", 0.0))
	lie_cycle = int(st.get("lie_cycle", 0))


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse += delta
	if _trail_hold > 0.0:
		_trail_hold -= delta
	elif _trail > ratio:
		_trail = maxf(ratio, _trail - delta * 0.35)
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var w := size.x
	var title := "%s  ·  보스  ·  %d단계" % [boss_name, phase]
	draw_string_outline(font, Vector2(0, 24), title, HORIZONTAL_ALIGNMENT_CENTER, w, 24, 6, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(0, 24), title, HORIZONTAL_ALIGNMENT_CENTER, w, 24, Color(1.0, 0.9, 0.82))
	var bar := Rect2(Vector2(0, 34), Vector2(w, BAR_HEIGHT))
	if lie_display:
		_draw_lie_bar(font, bar)
	else:
		_draw_bar(bar)
	if hint != "":
		var a := 0.75 + 0.25 * sin(_pulse * 9.0) if hint_hot else 0.8
		var col := Color(HINT_COLOR, a) if hint_hot else Color(0.8, 0.84, 0.86, a)
		draw_string_outline(font, Vector2(0, bar.end.y + 24.0), hint, HORIZONTAL_ALIGNMENT_CENTER, w, 18, 5, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(0, bar.end.y + 24.0), hint, HORIZONTAL_ALIGNMENT_CENTER, w, 18, col)


func _draw_bar(bar: Rect2) -> void:
	var w := bar.size.x
	draw_rect(bar.grow(2.0), BACK)
	if _trail > ratio:
		draw_rect(Rect2(bar.position + Vector2(w * ratio, 0), Vector2(w * (_trail - ratio), BAR_HEIGHT)), TRAIL)
	draw_rect(Rect2(bar.position, Vector2(w * ratio, BAR_HEIGHT)), FILL)
	# 위쪽 반사광
	draw_rect(Rect2(bar.position, Vector2(w * ratio, BAR_HEIGHT * 0.35)), Color(1, 1, 1, 0.12))
	draw_rect(bar, EDGE, false, 1.0)
	_draw_marks(bar)


func _draw_marks(bar: Rect2) -> void:
	for m in marks:
		var x := bar.size.x * m
		draw_line(Vector2(x, bar.position.y - 4.0), Vector2(x, bar.end.y + 4.0), Color(1, 1, 1, 0.75), 2.0)


## 0..1 사이의 고정된 값(거짓말 구간 c, 조각 i마다 하나)
static func _jit(c: int, i: int) -> float:
	var h := (c * 73856093) ^ (i * 19349663) ^ 0x5bd1e995
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(absi(h) % 1000) / 1000.0


## 거짓 체력바(오류 보스): 정직한 순간은 또렷하게, 거짓말하는 동안은 깨져 보이게.
func _draw_lie_bar(font: Font, bar: Rect2) -> void:
	var w := bar.size.x
	var tag_size := Vector2(84, 24)
	var tag := Rect2(Vector2(0, bar.position.y - tag_size.y - 6.0), tag_size)
	if not lying:
		# 정직: 두껍고 밝은 테두리, 막대는 꽉 찬 한 덩이, 「정직」 표와 남은 시간 줄
		draw_rect(bar.grow(6.0), Color(TRUTH_COLOR, 0.16))
		draw_rect(bar.grow(2.0), BACK)
		if _trail > ratio:
			draw_rect(Rect2(bar.position + Vector2(w * ratio, 0), Vector2(w * (_trail - ratio), BAR_HEIGHT)), TRAIL)
		draw_rect(Rect2(bar.position, Vector2(w * ratio, BAR_HEIGHT)), FILL)
		draw_rect(Rect2(bar.position, Vector2(w * ratio, BAR_HEIGHT * 0.35)), Color(1, 1, 1, 0.16))
		draw_rect(bar.grow(3.0), TRUTH_COLOR, false, 3.0)
		draw_rect(tag, Color(TRUTH_COLOR, 0.9))
		draw_string(font, tag.position + Vector2(0, 19), "정직", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 18, Color(0.02, 0.08, 0.07))
		# 정직한 순간이 얼마나 남았는지(표 아래 줄이 줄어든다)
		draw_rect(Rect2(tag.position + Vector2(0, tag.size.y + 2.0), Vector2(tag.size.x * clampf(truth_left, 0.0, 1.0), 3.0)),
			TRUTH_COLOR)
		_draw_marks(bar)
		return
	# 거짓말: 막대가 LIE_SEGMENTS 조각으로 깨져 위아래로 어긋나 있고, 색이 바래 보이며, 테두리는 끊긴 점선
	draw_rect(bar.grow(2.0), Color(BACK, 0.55))
	var seg_w := w / float(LIE_SEGMENTS)
	for i in LIE_SEGMENTS:
		var x0 := seg_w * float(i)
		var x1 := minf(x0 + seg_w, w * ratio)
		if x1 <= x0:
			break
		var dy := (_jit(lie_cycle, i) - 0.5) * 7.0
		var dx := (_jit(lie_cycle, i + 40) - 0.5) * 3.0
		var r := Rect2(Vector2(x0 + dx + 1.5, bar.position.y + dy), Vector2(x1 - x0 - 3.0, BAR_HEIGHT))
		if r.size.x <= 0.5:
			continue
		var tint := LIE_FILL.lerp(FILL, _jit(lie_cycle, i + 80) * 0.5)
		draw_rect(r, tint)
		draw_rect(Rect2(r.position, Vector2(r.size.x, BAR_HEIGHT * 0.3)), Color(1, 1, 1, 0.08))
	# 금(갈라진 선) 몇 줄
	for k in 4:
		var x := w * (0.12 + 0.24 * float(k) + (_jit(lie_cycle, k + 120) - 0.5) * 0.1)
		var pts := PackedVector2Array([Vector2(x, bar.position.y - 5.0), Vector2(x + 6.0, bar.position.y + 4.0),
			Vector2(x - 3.0, bar.position.y + 9.0), Vector2(x + 4.0, bar.end.y + 5.0)])
		draw_polyline(pts, Color(0.02, 0.02, 0.03, 0.85), 2.0)
	# 끊긴 테두리
	var dash := 14.0
	var x := -2.0
	while x < w + 2.0:
		var x1 := minf(x + dash, w + 2.0)
		draw_line(Vector2(x, bar.position.y - 3.0), Vector2(x1, bar.position.y - 3.0), Color(LIE_COLOR, 0.55), 1.5)
		draw_line(Vector2(x, bar.end.y + 3.0), Vector2(x1, bar.end.y + 3.0), Color(LIE_COLOR, 0.55), 1.5)
		x += dash * 2.0
	draw_rect(tag, Color(0.05, 0.03, 0.06, 0.85))
	draw_rect(tag, Color(LIE_COLOR, 0.85), false, 1.5)
	draw_string(font, tag.position + Vector2(0, 19), "거짓?", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 18, LIE_COLOR)
	_draw_marks(bar)
