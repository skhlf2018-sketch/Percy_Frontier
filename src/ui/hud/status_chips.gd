class_name StatusChips
extends Control
## 플레이어 상태이상 표시. 발동 중이면 남은 시간(겹쳤으면 ×겹친 수), 쌓이는 중이면 축적도를 보여 준다.
## 색 외에 글자로 상태 이름을 항상 표시한다(기획서 §21.3).
## 지속 피해가 들어올 때마다 그 상태 칸 위에 작은 숫자(-3)가 떠올랐다 사라진다(GameEvents.status_damage).

const COLORS := {
	StatusEffects.Type.BURN: Color(1.0, 0.5, 0.15),
	StatusEffects.Type.CHILL: Color(0.55, 0.85, 1.0),
	StatusEffects.Type.SHOCK: Color(0.55, 0.95, 1.0),
	StatusEffects.Type.BLEED: Color(0.9, 0.2, 0.3),
	StatusEffects.Type.POISON: Color(0.5, 0.92, 0.3),
}
const CHIP_SIZE := Vector2(118, 28)

## 떠오르는 피해 숫자의 시간(초)과 올라가는 높이(칸 오른쪽 끝에서 칸 위쪽까지만 올라가 위의 글과 겹치지 않게)
const POP_TIME := 0.9
const POP_RISE := 18.0
const POP_GAP := 36.0

var status: StatusEffects
## 떠오르는 피해 숫자: {"type", "amount", "t"}
var _pops: Array[Dictionary] = []


func _ready() -> void:
	GameEvents.status_damage.connect(_on_status_damage)


func _on_status_damage(type: int, amount: float) -> void:
	_pops.append({"type": type, "amount": amount, "t": 0.0})
	if _pops.size() > 12:
		_pops.pop_front()


func _process(delta: float) -> void:
	for p in _pops:
		p.t = float(p.t) + delta
	_pops = _pops.filter(func(p: Dictionary) -> bool: return float(p.t) < POP_TIME)
	queue_redraw()


func _draw() -> void:
	if status == null:
		return
	var font := get_theme_default_font()
	var x := 0.0
	var list := status.describe()
	var chip_x := {}
	for s in list:
		var col: Color = COLORS.get(s.type, Color.WHITE)
		var name := StatusEffects.type_name(s.type)
		chip_x[s.type] = x
		if s.active:
			var total: float = maxf(float(s.duration), 0.01)
			var n := int(s.stacks)
			var label := "%s ×%d" % [name, n] if n > 1 else name
			_chip(font, x, "%s %.1f초" % [label, s.remaining], col, s.remaining / total, true)
		else:
			var label := "냉각" if s.type == StatusEffects.Type.CHILL else name
			_chip(font, x, "%s %d%%" % [label, int(s.buildup)], col, s.buildup / StatusEffects.THRESHOLD, false)
		x += CHIP_SIZE.x + 6.0
		# 지속 피해 상태는 칸 오른쪽에 피해 숫자가 뜰 자리를 비워 둔다.
		if s.active and StatusEffects.PLAYER_DOT.has(s.type):
			x += POP_GAP
	for p in _pops:
		var px: float = chip_x.get(p.type, 0.0)
		var k := float(p.t) / POP_TIME
		var col: Color = COLORS.get(p.type, Color.WHITE)
		var pos := Vector2(px + CHIP_SIZE.x + 4.0, 20.0 - POP_RISE * k)
		var text := "-%d" % maxi(1, roundi(float(p.amount)))
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 3, Color(0, 0, 0, 0.8 * (1.0 - k)))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(col.lerp(Color.WHITE, 0.35), 1.0 - k))


func _chip(font: Font, x: float, text: String, col: Color, ratio: float, active: bool) -> void:
	var r := Rect2(Vector2(x, 0), CHIP_SIZE)
	draw_rect(r, Color(0.03, 0.05, 0.07, 0.75))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)), Color(col, 0.55 if active else 0.25))
	draw_rect(r, Color(col, 0.9 if active else 0.5), false, 1.5)
	draw_string_outline(font, r.position + Vector2(8, 20), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 3, Color(0, 0, 0, 0.75))
	draw_string(font, r.position + Vector2(8, 20), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1))
