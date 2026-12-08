class_name TutorialPanel
extends Control
## 조작 튜토리얼 화면(TutorialGuide가 띄운다). 왼쪽 가운데에 지금 할 일 한 줄, 누를 키, 진행(예: 3 / 14)을 보이고,
## 단계를 통과하면 화면 가운데 위에 짧게 「좋아요!」를 띄운다. 연습 허수아비 머리 위에는 ▼ 표시를 단다.
## 키 이름은 지금 키 설정(InputMap)에서 읽는다(설정에서 키를 바꾸면 여기도 바뀐다).

const ACCENT := Color(0.55, 0.92, 1.0)
const KEY_COLOR := Color(1.0, 0.85, 0.45)
const GOOD_COLOR := Color(0.55, 1.0, 0.6)
const MUTED := Color(0.72, 0.78, 0.8)
const PANEL_WIDTH := 680.0

var _box: PanelContainer
var _title: Label
var _counter: Label
var _text: Label
var _keys: HFlowContainer
var _bar: _Bar
var _count: Label
var _skip: Label
var _skip_bar: _Bar
var _cheer: Label
var _cheer_time: float = 0.0
var _marker: Label
var _keys_sig: String = ""


## 가로 막대(진행·건너뛰기)
class _Bar:
	extends Control
	var ratio: float = 0.0
	var fill := Color(0.55, 0.92, 1.0)

	func set_ratio(r: float) -> void:
		if not is_equal_approx(r, ratio):
			ratio = r
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.12))
		if ratio > 0.0:
			draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(ratio, 0.0, 1.0), size.y)), fill)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = PanelContainer.new()
	var sb := StatusWindow.holo_style()
	sb.bg_color = Color(0.02, 0.07, 0.1, 0.82)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	sb.shadow_size = 8
	_box.add_theme_stylebox_override("panel", sb)
	# 왼쪽 가운데(위 왼쪽의 의뢰 추적, 아래 왼쪽의 HP 막대와 겹치지 않는 자리)
	_box.anchor_left = 0.0
	_box.anchor_right = 0.0
	_box.anchor_top = 0.5
	_box.anchor_bottom = 0.5
	_box.offset_left = 40.0
	_box.offset_right = 40.0 + PANEL_WIDTH
	_box.offset_top = -190.0
	_box.offset_bottom = -190.0
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(v)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	_title = _label("튜토리얼", 20, ACCENT)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_counter = _label("", 20, ACCENT)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_counter)
	_text = _label("", 27, Color(1, 1, 1))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_text.custom_minimum_size = Vector2(PANEL_WIDTH - 44.0, 0)
	v.add_child(_text)
	_keys = HFlowContainer.new()
	_keys.add_theme_constant_override("h_separation", 8)
	_keys.add_theme_constant_override("v_separation", 6)
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_keys)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	_bar = _Bar.new()
	_bar.custom_minimum_size = Vector2(0, 10)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_bar)
	_count = _label("", 20, ACCENT)
	_count.custom_minimum_size = Vector2(54, 0)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_count)
	var skip_row := HBoxContainer.new()
	skip_row.add_theme_constant_override("separation", 12)
	skip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(skip_row)
	_skip = _label("", 16, MUTED)
	_skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skip_row.add_child(_skip)
	_skip_bar = _Bar.new()
	_skip_bar.fill = Color(1.0, 0.6, 0.4)
	_skip_bar.custom_minimum_size = Vector2(120, 6)
	_skip_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_skip_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip_row.add_child(_skip_bar)

	_cheer = _label("", 40, GOOD_COLOR)
	_cheer.theme_type_variation = &"HudLabel"
	_cheer.add_theme_font_size_override("font_size", 40)
	_cheer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cheer.anchor_left = 0.5
	_cheer.anchor_right = 0.5
	_cheer.anchor_top = 0.5
	_cheer.anchor_bottom = 0.5
	_cheer.offset_left = -400.0
	_cheer.offset_right = 400.0
	_cheer.offset_top = -190.0
	_cheer.offset_bottom = -140.0
	_cheer.visible = false
	add_child(_cheer)

	_marker = _label("", 20, KEY_COLOR)
	_marker.theme_type_variation = &"HudLabel"
	_marker.add_theme_font_size_override("font_size", 20)
	_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_marker.visible = false
	add_child(_marker)
	Settings.bindings_changed.connect(func() -> void: _keys_sig = "")


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"HudSmallLabel"
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 지금 할 일을 보인다. keys: 키 칸에 넣을 글(이미 키 이름으로 바꾼 것).
func show_step(counter: String, text: String, keys: Array[String], ratio: float, count: String, skip_text: String,
		skip_ratio: float) -> void:
	_box.visible = true
	_title.text = "튜토리얼"
	_counter.text = counter
	_text.text = text
	_text.add_theme_color_override("font_color", Color(1, 1, 1))
	var sig := "|".join(keys)
	if sig != _keys_sig:
		_keys_sig = sig
		_rebuild_keys(keys)
	_keys.visible = not keys.is_empty()
	_bar.get_parent().visible = true
	_bar.set_ratio(ratio)
	_count.text = count
	_skip.text = skip_text
	_skip.get_parent().visible = skip_text != ""
	_skip_bar.set_ratio(skip_ratio)


## 마무리 화면(할 일 대신 마무리 한 줄)
func show_finish(text: String) -> void:
	_box.visible = true
	_title.text = "튜토리얼 끝"
	_counter.text = ""
	_text.text = text
	_text.add_theme_color_override("font_color", GOOD_COLOR)
	_keys_sig = ""
	_rebuild_keys([])
	_keys.visible = false
	_bar.get_parent().visible = false
	_skip.get_parent().visible = false
	_marker.visible = false


func _rebuild_keys(keys: Array[String]) -> void:
	for c in _keys.get_children():
		_keys.remove_child(c)
		c.queue_free()
	for k in keys:
		var chip := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.0, 0.0, 0.0, 0.45)
		sb.border_color = KEY_COLOR
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		chip.add_theme_stylebox_override("panel", sb)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := _label(k, 20, KEY_COLOR)
		chip.add_child(l)
		_keys.add_child(chip)


## 단계를 통과했을 때 짧게 띄운다.
func cheer(text: String) -> void:
	_cheer.text = text
	_cheer.visible = true
	_cheer_time = 1.1
	# 방금 끝낸 단계는 막대를 채우고 글을 초록으로(다음 단계는 잠시 뒤에 바뀐다)
	_bar.set_ratio(1.0)
	_count.text = ""
	_text.add_theme_color_override("font_color", GOOD_COLOR)


## 연습 허수아비·은화 위 표시(▼ 글). 글이 비었거나 화면 밖이면 숨긴다.
func set_marker(camera: Camera3D, world_pos: Vector3, text: String) -> void:
	if text == "" or camera == null or camera.is_position_behind(world_pos):
		_marker.visible = false
		return
	var p := camera.unproject_position(world_pos)
	_marker.visible = Rect2(Vector2.ZERO, get_viewport_rect().size).has_point(p)
	_marker.text = text
	_marker.size = Vector2(360, 30)
	var view := get_viewport_rect().size
	var at := p - Vector2(_marker.size.x * 0.5, _marker.size.y)
	# 화면 가장자리에서 글이 잘리지 않게 안쪽으로 당긴다.
	at.x = clampf(at.x, 8.0, view.x - _marker.size.x - 8.0)
	_marker.position = at


func marker_text() -> String:
	return _marker.text if _marker.visible else ""


func _process(delta: float) -> void:
	if _cheer_time > 0.0:
		_cheer_time -= delta
		_cheer.modulate.a = clampf(_cheer_time / 0.3, 0.0, 1.0)
		if _cheer_time <= 0.0:
			_cheer.visible = false


func cheer_text() -> String:
	return _cheer.text if _cheer.visible else ""


func step_text() -> String:
	return _text.text


func key_texts() -> Array[String]:
	var out: Array[String] = []
	for c in _keys.get_children():
		if c.is_queued_for_deletion():
			continue
		out.append((c.get_child(0) as Label).text)
	return out
