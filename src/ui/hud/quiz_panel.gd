class_name QuizPanel
extends Control
## 퀴즈 창(습힝킁승의 쉬운 퀴즈, 스핑크스의 「퀴즈타임」). 문제와 보기 셋, 남은 시간을 보여 준다.
## 보기는 키(1·2·3, 무기 교체 키)로도, 화면의 버튼을 마우스 클릭·터치로도 고를 수 있다(나중에 모바일).
## 답하면 잠깐 정답·오답을 보여 주고 사라진다. 시간은 게임 속도와 무관한 실제 시간으로 흐른다.

const GOOD := Color(0.45, 1.0, 0.55)
const BAD := Color(1.0, 0.42, 0.35)
const ACCENT := Color(1.0, 0.82, 0.4)
const RESULT_TIME := 1.6

var session: QuizSession
var player: Player

var _panel: PanelContainer
var _title: Label
var _question: Label
var _buttons: Array[Button] = []
var _time_bar: ProgressBar
var _time_label: Label
var _hint: Label
var _result: Label
var _result_left: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _style())
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(820, 0)
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(v)
	_title = _label("퀴즈", 30, ACCENT)
	v.add_child(_title)
	_question = _label("", 64, Color(1, 1, 1))
	v.add_child(_question)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	for i in MathQuiz.CHOICES:
		var b := Button.new()
		b.custom_minimum_size = Vector2(230, 120)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.add_theme_font_size_override("font_size", 46)
		var idx := i
		b.pressed.connect(func() -> void: choose(idx))
		row.add_child(b)
		_buttons.append(b)
	_time_bar = ProgressBar.new()
	_time_bar.show_percentage = false
	_time_bar.max_value = 1.0
	_time_bar.custom_minimum_size = Vector2(0, 14)
	_time_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_time_bar)
	_time_label = _label("", 20, Color(0.85, 0.9, 0.92))
	v.add_child(_time_label)
	_hint = _label("숫자 키 1 · 2 · 3 또는 보기를 눌러 고르세요", 19, Color(0.7, 0.78, 0.82))
	v.add_child(_hint)
	_result = _label("", 40, GOOD)
	_result.visible = false
	v.add_child(_result)


func _ready() -> void:
	_center()
	resized.connect(_center)


func _center() -> void:
	_panel.reset_size()
	var sz := _panel.get_combined_minimum_size()
	_panel.position = Vector2((size.x - sz.x) * 0.5, size.y * 0.5 - sz.y * 0.5 - 40.0)


static func _style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.03, 0.9)
	sb.border_color = Color(1.0, 0.8, 0.4, 0.9)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(1.0, 0.75, 0.3, 0.25)
	sb.shadow_size = 18
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	return sb


func _label(text: String, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 새 퀴즈를 보인다.
func show_quiz(s: QuizSession, p: Player) -> void:
	session = s
	player = p
	_result_left = 0.0
	_result.visible = false
	_hint.visible = true
	_title.text = s.title
	_question.text = s.problem.text()
	for i in _buttons.size():
		var b := _buttons[i]
		b.text = "%d   %d" % [i + 1, s.problem.choices[i]]
		b.disabled = false
		b.modulate = Color(1, 1, 1)
	visible = true
	_center()
	_update_time()


## 답한 결과를 잠깐 보여 주고 닫는다(취소면 바로 닫는다).
func show_result(s: QuizSession) -> void:
	if s != session:
		return
	if s.outcome == QuizSession.Outcome.CANCELLED:
		visible = false
		session = null
		return
	var right := s.problem.answer_index
	for i in _buttons.size():
		_buttons[i].disabled = true
		if i == right:
			_buttons[i].modulate = GOOD
		elif i == s.chosen:
			_buttons[i].modulate = BAD
		else:
			_buttons[i].modulate = Color(1, 1, 1, 0.45)
	_hint.visible = false
	_result.visible = true
	match s.outcome:
		QuizSession.Outcome.CORRECT:
			_result.text = "정답!"
			_result.add_theme_color_override("font_color", GOOD)
			Sfx.play_ui(&"unlock")
		QuizSession.Outcome.WRONG:
			_result.text = "땡! 정답은 %d" % s.problem.answer
			_result.add_theme_color_override("font_color", BAD)
			Sfx.play_ui(&"dry_fire")
		QuizSession.Outcome.TIMEOUT:
			_result.text = "시간 초과! 정답은 %d" % s.problem.answer
			_result.add_theme_color_override("font_color", BAD)
			Sfx.play_ui(&"dry_fire")
	_result_left = RESULT_TIME
	_center()


## 보기 버튼(클릭·터치)
func choose(index: int) -> void:
	if session == null or not session.is_open():
		return
	if player and is_instance_valid(player):
		player.answer_quiz(index)
	else:
		session.answer(index)


func _process(delta: float) -> void:
	if not visible:
		return
	var real := delta / maxf(Engine.time_scale, 0.01)
	if _result_left > 0.0:
		_result_left -= real
		if _result_left <= 0.0:
			visible = false
			session = null
		return
	_update_time()


func _update_time() -> void:
	if session == null:
		return
	_time_bar.value = session.time_ratio()
	_time_label.text = "남은 시간 %.1f초" % session.time_left
	var low := session.time_ratio() < 0.3
	_time_label.add_theme_color_override("font_color", BAD if low else Color(0.85, 0.9, 0.92))
