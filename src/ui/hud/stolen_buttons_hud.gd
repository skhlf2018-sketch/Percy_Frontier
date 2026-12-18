class_name StolenButtonsHud
extends Control
## 8지역 보스 「오류」가 훔쳐 간 버튼을 한눈에 보여 주는 화면(오른쪽 아래 무기 칸 바로 위 — 쏘기·정조준이 무기와 이어지는 자리).
##  - 오류와 싸우는 동안(또는 버튼을 하나라도 도둑맞았으면) 훔칠 수 있는 버튼 셋(총 쏘기·정조준·가방 열기)을 늘 보여 준다.
##    멀쩡한 버튼은 옅은 버튼 모양, 도둑맞은 버튼은 금 간 버튼 모양 + 줄어드는 둘레 + 남은 초.
##  - 버튼 훔치기 전조(1.1초)에는 화면 가운데 조준점 아래에 「구르면 지킨다」 막대가 차오른다(깜빡이지 않고 차오르기만 한다).
##    전조 중에 구르면 그 순간 막대가 초록 「지켰다!」로 바뀌고, 전조가 끝난 뒤에도 GUARD_HOLD초 남는다(ErrorBoss.rolled_since_reach).
##  - ESC 메뉴가 열려 있으면(그동안은 전부 된다) 「ESC 중 — 된다」로 보여 준다.
## 화면 전체를 덮는 컨트롤이고 마우스는 막지 않는다. 그리는 것만 하고 규칙은 StolenButtons가 맡는다.

const KEY_SIZE := Vector2(80, 66)
const GAP := 18.0
## 버튼 줄의 오른쪽 끝(화면 오른쪽에서)과 아래쪽 끝(화면 아래에서) — 무기 이름(아래에서 206px) 위
const ROW_RIGHT_FROM_SCREEN := 34.0
const ROW_BOTTOM_FROM_SCREEN := 236.0
const STOLEN := Color(0.95, 0.32, 0.88)
const SAFE := Color(0.82, 0.88, 0.9)
const WARN := Color(1.0, 0.78, 0.3)
const GUARD := Color(0.45, 1.0, 0.55)
## 「지켰다!」를 전조가 끝난 뒤에도 보여 주는 시간(초)
const GUARD_HOLD := 0.8
## 새로 도둑맞은 버튼이 살짝 커졌다 돌아오는 시간(번쩍임 없이 크기만)
const POP_TIME := 0.35

var stolen: StolenButtons
## 지금 오류와 싸우는 중인지(버튼 줄을 늘 보여 준다)
var in_fight: bool = false
## 훔치기 전조가 얼마나 찼는지(0..1, 없으면 -1)
var reach: float = -1.0
## 이번 훔치기 전조가 시작된 뒤 굴러서 지켰는지
var guarded: bool = false

var _guard_left: float = 0.0

## 버튼마다 도둑맞았을 때의 처음 시간(둘레가 줄어드는 비율의 기준)
var _total: Dictionary = {}
var _pop: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_state(p_stolen: StolenButtons, p_in_fight: bool, p_reach: float, p_guarded: bool = false) -> void:
	stolen = p_stolen
	in_fight = p_in_fight
	reach = p_reach
	guarded = p_guarded and reach >= 0.0
	if guarded:
		_guard_left = GUARD_HOLD
	var any := stolen != null and not stolen.stolen().is_empty()
	visible = in_fight or any or reach >= 0.0 or _guard_left > 0.0
	if stolen:
		for b: StringName in StolenButtons.STEALABLE:
			if stolen.is_stolen(b):
				var t := stolen.time_left(b)
				if not _total.has(b) or t > float(_total[b]):
					_total[b] = t
					_pop[b] = POP_TIME
			else:
				_total.erase(b)
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	if _guard_left > 0.0 and not guarded:
		_guard_left -= delta
	for b: StringName in _pop.keys():
		_pop[b] = float(_pop[b]) - delta
		if float(_pop[b]) <= 0.0:
			_pop.erase(b)


static func short_name(button: StringName) -> String:
	match button:
		StolenButtons.SHOOT:
			return "총 쏘기"
		StolenButtons.AIM:
			return "정조준"
		StolenButtons.BAG:
			return "가방 열기"
	return StolenButtons.button_name(button)


func _draw() -> void:
	if stolen == null:
		return
	var font := get_theme_default_font()
	var buttons: Array = StolenButtons.STEALABLE.keys()
	var row_w := KEY_SIZE.x * buttons.size() + GAP * (buttons.size() - 1)
	var origin := Vector2(size.x - ROW_RIGHT_FROM_SCREEN - row_w, size.y - ROW_BOTTOM_FROM_SCREEN - KEY_SIZE.y - 22.0)
	var any := false
	for i in buttons.size():
		var b: StringName = buttons[i]
		var r := Rect2(origin + Vector2((KEY_SIZE.x + GAP) * float(i), 0), KEY_SIZE)
		if stolen.is_stolen(b):
			any = true
			_draw_stolen(font, r, b)
		else:
			_draw_safe(font, r, b)
	# 줄 머리말
	var head := "도둑맞은 버튼" if any else "오류가 노리는 버튼"
	if any and stolen.menu_open:
		head = "ESC 메뉴 — 지금은 다 된다"
	draw_string_outline(font, origin + Vector2(0, -8), head, HORIZONTAL_ALIGNMENT_CENTER, row_w, 18, 4, Color(0, 0, 0, 0.8))
	draw_string(font, origin + Vector2(0, -8), head, HORIZONTAL_ALIGNMENT_CENTER, row_w, 18,
		Color(STOLEN, 0.95) if any else Color(SAFE, 0.7))
	if guarded or (reach < 0.0 and _guard_left > 0.0):
		_draw_guarded(font)
	elif reach >= 0.0:
		_draw_reach(font)


func _keycap(r: Rect2, fill: Color, edge: Color, edge_w: float) -> void:
	draw_rect(r, fill)
	# 위쪽 면(키 윗면)과 아래 그늘로 버튼처럼 보이게
	draw_rect(Rect2(r.position + Vector2(4, 4), Vector2(r.size.x - 8, r.size.y - 14)), Color(1, 1, 1, 0.05))
	draw_rect(Rect2(Vector2(r.position.x, r.end.y - 6), Vector2(r.size.x, 6)), Color(0, 0, 0, 0.3))
	draw_rect(r, edge, false, edge_w)


## 버튼 그림: 쏘기는 마우스 왼쪽, 정조준은 마우스 오른쪽, 가방은 가방 모양
func _glyph(r: Rect2, b: StringName, col: Color) -> void:
	var c := r.position + Vector2(r.size.x * 0.5, r.size.y * 0.42)
	match b:
		StolenButtons.SHOOT, StolenButtons.AIM:
			var m := Rect2(c - Vector2(11, 15), Vector2(22, 30))
			draw_rect(m, col, false, 2.0)
			draw_line(Vector2(c.x, m.position.y), Vector2(c.x, m.position.y + 12), col, 2.0)
			draw_line(Vector2(m.position.x, m.position.y + 12), Vector2(m.end.x, m.position.y + 12), col, 2.0)
			var half := Rect2(m.position + Vector2(2, 2), Vector2(9, 9)) if b == StolenButtons.SHOOT \
				else Rect2(Vector2(c.x + 1, m.position.y + 2), Vector2(9, 9))
			draw_rect(half, col)
		StolenButtons.BAG:
			var bag := Rect2(c - Vector2(15, 9), Vector2(30, 24))
			draw_rect(bag, col, false, 2.0)
			draw_arc(Vector2(c.x, bag.position.y), 8.0, PI, TAU, 10, col, 2.0)
			draw_line(Vector2(bag.position.x, bag.position.y + 8), Vector2(bag.end.x, bag.position.y + 8), col, 1.5)


func _draw_safe(font: Font, r: Rect2, b: StringName) -> void:
	_keycap(r, Color(0.04, 0.06, 0.08, 0.55), Color(SAFE, 0.45), 1.5)
	_glyph(r, b, Color(SAFE, 0.6))
	draw_string(font, Vector2(r.position.x, r.end.y + 16), short_name(b), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14,
		Color(SAFE, 0.6))


func _draw_stolen(font: Font, r: Rect2, b: StringName) -> void:
	var pop := float(_pop.get(b, 0.0)) / POP_TIME
	var rr := r.grow(6.0 * pop)
	_keycap(rr, Color(0.1, 0.02, 0.1, 0.88), STOLEN, 2.5)
	_glyph(rr, b, Color(0.55, 0.5, 0.56, 0.75))
	# 금: 버튼을 가로지르는 갈라진 선(고정된 모양)
	var p := rr.position
	var crack := PackedVector2Array([p + Vector2(rr.size.x * 0.18, 0), p + Vector2(rr.size.x * 0.42, rr.size.y * 0.3),
		p + Vector2(rr.size.x * 0.33, rr.size.y * 0.52), p + Vector2(rr.size.x * 0.66, rr.size.y * 0.72),
		p + Vector2(rr.size.x * 0.58, rr.size.y)])
	draw_polyline(crack, Color(0.02, 0.0, 0.02), 4.0)
	draw_polyline(crack, Color(STOLEN, 0.9), 1.5)
	draw_line(p + Vector2(rr.size.x * 0.33, rr.size.y * 0.52), p + Vector2(rr.size.x * 0.08, rr.size.y * 0.66), Color(STOLEN, 0.8), 1.5)
	# 남은 시간: 버튼 위쪽 가장자리를 따라 줄어드는 막대와 큰 숫자
	var left := stolen.time_left(b)
	var total := maxf(float(_total.get(b, left)), 0.01)
	var k := clampf(left / total, 0.0, 1.0)
	draw_rect(Rect2(Vector2(rr.position.x, rr.end.y + 3), Vector2(rr.size.x, 5)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(Vector2(rr.position.x, rr.end.y + 3), Vector2(rr.size.x * k, 5)), STOLEN)
	var secs := "%d" % ceili(left)
	var num_pos := Vector2(rr.end.x - 30, rr.position.y + 26)
	draw_string_outline(font, num_pos, secs, HORIZONTAL_ALIGNMENT_RIGHT, 26, 24, 5, Color(0, 0, 0, 0.9))
	draw_string(font, num_pos, secs, HORIZONTAL_ALIGNMENT_RIGHT, 26, 24, Color(1.0, 0.92, 1.0))
	draw_string_outline(font, Vector2(rr.position.x - 10, rr.end.y + 24), short_name(b), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x + 20,
		15, 4, Color(0, 0, 0, 0.85))
	draw_string(font, Vector2(rr.position.x - 10, rr.end.y + 24), short_name(b), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x + 20, 15,
		STOLEN)


## 훔치기 전조: 조준점 아래 가운데에 경고 띠와 차오르는 막대(끝까지 차기 전에 구르면 지킨다)
func _draw_reach(font: Font) -> void:
	var w := 470.0
	var box := Rect2(Vector2((size.x - w) * 0.5, size.y * 0.5 + 92.0), Vector2(w, 58))
	draw_rect(box, Color(0.08, 0.05, 0.02, 0.7))
	draw_rect(box, WARN, false, 2.5)
	var dodge := Settings.binding_text(&"dodge")
	var text := "오류가 버튼을 노린다 — 구르면 지킨다 [%s]" % dodge
	draw_string_outline(font, box.position + Vector2(0, 26), text, HORIZONTAL_ALIGNMENT_CENTER, w, 20, 5, Color(0, 0, 0, 0.9))
	draw_string(font, box.position + Vector2(0, 26), text, HORIZONTAL_ALIGNMENT_CENTER, w, 20, WARN)
	var bar := Rect2(box.position + Vector2(16, 38), Vector2(w - 32, 10))
	draw_rect(bar, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(reach, 0.0, 1.0), bar.size.y)), WARN)
	draw_rect(bar, Color(WARN, 0.7), false, 1.0)


## 전조 중에 굴러 지켰다: 같은 자리의 띠가 초록으로 바뀌고 막대가 꽉 찬다(번쩍이지 않고 색만 바뀐다).
func _draw_guarded(font: Font) -> void:
	var w := 470.0
	var box := Rect2(Vector2((size.x - w) * 0.5, size.y * 0.5 + 92.0), Vector2(w, 58))
	draw_rect(box, Color(0.02, 0.08, 0.03, 0.7))
	draw_rect(box, GUARD, false, 2.5)
	var text := "지켰다! — 이번에는 버튼을 못 훔친다"
	draw_string_outline(font, box.position + Vector2(0, 26), text, HORIZONTAL_ALIGNMENT_CENTER, w, 20, 5, Color(0, 0, 0, 0.9))
	draw_string(font, box.position + Vector2(0, 26), text, HORIZONTAL_ALIGNMENT_CENTER, w, 20, GUARD)
	var bar := Rect2(box.position + Vector2(16, 38), Vector2(w - 32, 10))
	draw_rect(bar, Color(GUARD, 0.85))
	draw_rect(bar, Color(GUARD, 0.7), false, 1.0)
