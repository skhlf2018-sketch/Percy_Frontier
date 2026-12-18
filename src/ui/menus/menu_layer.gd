class_name MenuLayer
extends CanvasLayer
## 게임 중 메뉴 묶음(일시정지, 설정, 조작 안내, 선택 메뉴).
## 메뉴가 열려 있는 동안 게임을 멈추고 마우스 커서를 보이게 한다.

signal title_requested
## 메뉴가 모두 닫혀 게임이 다시 돈다(멈춤이 풀린 바로 그때 — 다음 물리 프레임을 기다리지 않는다)
signal resumed

var pause_menu := PauseMenu.new()
var settings_menu := SettingsMenu.new()
var controls_help := ControlsHelp.new()
var choice_menu := ChoiceMenu.new()
var status_window := StatusWindow.new()
var save_menu := SaveSlotsMenu.new()


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	for m: MenuPanel in [pause_menu, settings_menu, controls_help, choice_menu, status_window, save_menu]:
		add_child(m)
		m.closed.connect(_on_menu_closed.bind(m))
	pause_menu.resume_requested.connect(close_all)
	pause_menu.settings_requested.connect(_open_sub.bind(settings_menu))
	pause_menu.controls_requested.connect(_open_sub.bind(controls_help))
	pause_menu.save_requested.connect(func() -> void:
		pause_menu.visible = false
		save_menu.open_mode(SaveSlotsMenu.Mode.SAVE))
	pause_menu.load_requested.connect(func() -> void:
		pause_menu.visible = false
		save_menu.open_mode(SaveSlotsMenu.Mode.LOAD))
	pause_menu.title_requested.connect(func() -> void:
		close_all()
		title_requested.emit())
	pause_menu.quit_requested.connect(func() -> void: get_tree().quit())


func is_open() -> bool:
	for m: MenuPanel in [pause_menu, settings_menu, controls_help, choice_menu, status_window, save_menu]:
		if m.visible:
			return true
	return false


func open_pause() -> void:
	_set_paused(true)
	pause_menu.open()


func open_choice(title: String, subtitle: String, entries: Array) -> void:
	_set_paused(true)
	choice_menu.show_choices(title, subtitle, entries)


## 공명 장치 창(Tab)
func open_status(tab: int = StatusWindow.TAB_STATUS) -> void:
	_set_paused(true)
	status_window.open_tab(tab)


func close_all() -> void:
	for m: MenuPanel in [pause_menu, settings_menu, controls_help, choice_menu, status_window, save_menu]:
		m.visible = false
	Settings.save_settings()
	_set_paused(false)


func _open_sub(menu: MenuPanel) -> void:
	pause_menu.visible = false
	menu.open()


func _on_menu_closed(menu: MenuPanel) -> void:
	if menu == settings_menu or menu == controls_help or menu == save_menu:
		pause_menu.open()
		return
	if not is_open():
		_set_paused(false)


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if not paused:
		resumed.emit()
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
