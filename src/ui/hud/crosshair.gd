class_name Crosshair
extends Control
## 조준선. 총기는 현재 탄퍼짐만큼 벌어지고, 근접 무기는 원형으로 바뀐다.
## 정조준하면 총의 조준기(가늠자·가늠쇠)가 조준선 노릇을 하므로 흐려져 사라진다(둘이 겹쳐 어긋나 보이지 않게).

enum Mode { GUN, MELEE, HIDDEN }

var mode: int = Mode.GUN
## 화면상 탄퍼짐 반지름(픽셀)
var spread_px: float = 8.0
var color := Color(1, 1, 1, 0.92)
## 정조준 정도에 따른 흐림(0 그대로 ~ 1 안 보임). 총기 조준선에만 쓴다.
var aim_fade: float = 0.0

var _shown_spread: float = 8.0


func _process(delta: float) -> void:
	_shown_spread = lerpf(_shown_spread, spread_px, 1.0 - exp(-20.0 * delta))
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var outline := Color(0, 0, 0, 0.7)
	match mode:
		Mode.GUN:
			var keep := 1.0 - clampf(aim_fade, 0.0, 1.0)
			if keep <= 0.01:
				return
			outline.a *= keep
			var col := color
			col.a *= keep
			var gap := 3.0 + _shown_spread
			var length := 9.0
			for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var a: Vector2 = c + dir * gap
				var b: Vector2 = c + dir * (gap + length)
				draw_line(a, b, outline, 3.5)
				draw_line(a, b, col, 1.6)
			draw_circle(c, 2.2, outline)
			draw_circle(c, 1.3, col)
		Mode.MELEE:
			draw_arc(c, 11.0, 0.0, TAU, 32, outline, 3.5)
			draw_arc(c, 11.0, 0.0, TAU, 32, color, 1.6)
			draw_circle(c, 2.0, color)
