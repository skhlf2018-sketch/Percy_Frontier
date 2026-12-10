class_name StatusWindow
extends MenuPanel
## 공명 장치 창(기본 키 Tab·M·J): 사용자 정보·능력치 분배, 장비, 가방(무기·재료·소모품), 스킬 배치, 몬스터 도감,
## 의뢰와 탐사 기록, 지도. VRMMO식 상태창을 세계관 안의 탐사 장비(공명 장치) 화면으로 보여 준다.

const ACCENT := Color(0.45, 0.88, 0.98)
const MUTED := Color(0.66, 0.74, 0.78)
const GOLD := Color(1.0, 0.82, 0.35)
const TAB_STATUS := 0
const TAB_GEAR := 1
const TAB_ITEMS := 2
const TAB_SKILLS := 3
const TAB_BESTIARY := 4
const TAB_QUESTS := 5
const TAB_MAP := 6

var player: Player
## 필드(지역)일 때만 있다(지도).
var field: RegionWorld

var _tabs: TabContainer
var _pending: Array[int] = [0, 0, 0, 0, 0, 0, 0]
var _status_box: VBoxContainer
var _gear_box: VBoxContainer
var _items_box: VBoxContainer
var _skills_box: VBoxContainer
var _bestiary_box: VBoxContainer
var _quests_box: VBoxContainer
var _map_box: VBoxContainer
var _map_view: FieldMapView
var _hint: Label
## 능력치 칸(다시 만들지 않고 글자만 바꾼다: 누르고 있는 동안 버튼이 사라지면 계속 오르지 않는다)
var _remaining_label: Label
var _value_labels: Array[Label] = []
var _plus_buttons: Array[Button] = []
var _minus_buttons: Array[Button] = []
var _undo_button: Button
var _confirm_button: Button
## 누르고 있는 + / − 버튼(능력치, 방향 +1·−1). 없으면 _hold_stat = -1
var _hold_stat: int = -1
var _hold_dir: int = 0
var _hold_button: Button
var _hold_timer: float = 0.0

## +·− 버튼: 처음 누르면 한 번, HOLD_DELAY 넘게 누르고 있으면 HOLD_REPEAT마다 계속. Shift를 누른 채면 SHIFT_STEP씩.
const HOLD_DELAY := 0.35
const HOLD_REPEAT := 0.07
const SHIFT_STEP := 10


func _init() -> void:
	super._init()
	panel.custom_minimum_size = Vector2(1260, 0)
	panel.add_theme_stylebox_override("panel", holo_style())
	set_title("공명 장치 · 사용자 정보")
	_title_label.add_theme_color_override("font_color", ACCENT)
	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(1220, 640)
	body.add_child(_tabs)
	_status_box = _tab("상태")
	_gear_box = _tab("장비")
	_items_box = _tab("가방")
	_skills_box = _tab("스킬")
	_bestiary_box = _tab("도감")
	_quests_box = _tab("의뢰 · 탐사")
	_map_box = _tab("지도")
	_tabs.tab_changed.connect(func(_t: int) -> void: _refresh())
	_hint = Label.new()
	_hint.theme_type_variation = &"MutedLabel"
	_hint.text = "Tab · M · J · Esc: 닫기"
	body.add_child(_hint)


static func holo_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.07, 0.1, 0.94)
	sb.border_color = Color(0.45, 0.88, 0.98, 0.85)
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	sb.shadow_color = Color(0.3, 0.8, 1.0, 0.18)
	sb.shadow_size = 14
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 22
	sb.content_margin_bottom = 20
	return sb


func setup(p: Player, f: RegionWorld = null) -> void:
	player = p
	field = f


func open_tab(tab: int) -> void:
	_tabs.current_tab = clampi(tab, 0, _tabs.get_tab_count() - 1)
	open()


func open() -> void:
	_pending = [0, 0, 0, 0, 0, 0, 0]
	_refresh()
	super.open()


func _unhandled_input(event: InputEvent) -> void:
	if visible:
		# 연 키를 다시 누르면 닫고, 다른 창 키를 누르면 그 탭으로 옮긴다.
		for pair in [[&"status_window", TAB_STATUS], [&"map", TAB_MAP], [&"journal", TAB_QUESTS]]:
			if event.is_action_pressed(pair[0]):
				get_viewport().set_input_as_handled()
				Sfx.play_ui(&"ui_click")
				if _tabs.current_tab == pair[1] or pair[0] == &"status_window":
					close()
				else:
					_tabs.current_tab = pair[1]
				return
	super._unhandled_input(event)


func _tab(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	scroll.add_child(v)
	_tabs.add_child(scroll)
	_tabs.set_tab_title(_tabs.get_tab_count() - 1, title)
	return v


func _refresh() -> void:
	match _tabs.current_tab:
		TAB_STATUS:
			_build_status()
		TAB_GEAR:
			_build_gear()
		TAB_ITEMS:
			_build_items()
		TAB_SKILLS:
			_build_skills()
		TAB_BESTIARY:
			_build_bestiary()
		TAB_QUESTS:
			_build_quests()
		TAB_MAP:
			_build_map()


static func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


## 글자 한 줄. 세로 목록(VBox)에 넣는 긴 설명만 줄바꿈한다(표 안에서 줄바꿈하면 글자가 한 자씩 세로로 선다).
func _text(parent: Node, text: String, size_px: int = 20, color := Color(0.92, 0.95, 0.96)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	if parent is VBoxContainer:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l


func _section(parent: Node, title: String) -> void:
	var l := _text(parent, title, 22, ACCENT)
	l.add_theme_constant_override("outline_size", 0)
	var line := ColorRect.new()
	line.color = Color(ACCENT, 0.35)
	line.custom_minimum_size = Vector2(0, 1)
	parent.add_child(line)


# --- 상태·능력치 ---

func _pending_total() -> int:
	var n := 0
	for v in _pending:
		n += v
	return n


func _build_status() -> void:
	_clear(_status_box)
	var pr := GameState.progress
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 36)
	_status_box.add_child(row)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(430, 0)
	left.add_theme_constant_override("separation", 8)
	row.add_child(left)
	_text(left, pr.character_name, 36)
	if not GameState.titles.is_empty():
		var names: Array[String] = []
		for t in GameState.titles:
			names.append("「%s」" % TitleDB.title_name(t))
		_text(left, "칭호 " + " ".join(names), 19, Color(0.62, 0.9, 1.0))
	var origin_name := pr.origin_name()
	_text(left, "Lv %d%s" % [pr.level, "  ·  " + origin_name if origin_name != "" else ""], 22, MUTED)
	var need := PlayerProgress.xp_to_next(pr.level)
	var xp := ProgressBar.new()
	xp.custom_minimum_size = Vector2(0, 14)
	xp.show_percentage = false
	xp.max_value = need
	# 최고 레벨은 없다(사장님 결정): 늘 다음 레벨까지 모은 만큼 채운다(HUD와 같다).
	xp.value = mini(pr.xp, need)
	left.add_child(xp)
	_text(left, xp_line(pr), 18, MUTED)
	_section(left, "자원")
	var derived := [
		["최대 HP", "%d" % int(pr.max_hp())],
		["최대 스태미나", "%d" % int(pr.max_stamina())],
		["최대 공명", "%d" % int(pr.max_resonance())],
		["이동 속도", "×%.3f" % pr.move_speed_mult()],
		["회피 거리", "×%.2f" % pr.dodge_distance_mult()],
		["반동", "×%.2f" % pr.recoil_mult()],
		["재장전 속도", "×%.2f" % pr.reload_speed_mult()],
		["근접 피해", "×%.3f" % pr.melee_damage_mult()],
		["총 피해", "×%.3f" % pr.gun_damage_mult()],
		["스킬 위력", "×%.3f" % pr.skill_power_mult()],
		["드롭 확률", "×%.2f" % pr.drop_chance_mult()],
	]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	left.add_child(grid)
	for d in derived:
		_text(grid, d[0], 18, MUTED)
		_text(grid, d[1], 18)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	row.add_child(right)
	_hold_end()
	_section(right, "능력치")
	_remaining_label = _text(right, "", 22, MUTED)
	var stats := GridContainer.new()
	stats.columns = 5
	stats.add_theme_constant_override("h_separation", 16)
	stats.add_theme_constant_override("v_separation", 6)
	right.add_child(stats)
	var desc := Label.new()
	desc.custom_minimum_size = Vector2(0, 56)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_color_override("font_color", MUTED)
	desc.text = "능력치에 마우스를 올리면 설명이 나옵니다. 레벨이 오를 때마다 포인트 %d개를 얻습니다." % PlayerProgress.POINTS_PER_LEVEL
	_value_labels.clear()
	_plus_buttons.clear()
	_minus_buttons.clear()
	for i in PlayerProgress.STAT_COUNT:
		var name_l := _text(stats, "%s  %s" % [PlayerProgress.STAT_NAMES[i], PlayerProgress.STAT_KEYS[i]], 20)
		name_l.custom_minimum_size = Vector2(150, 0)
		name_l.mouse_filter = Control.MOUSE_FILTER_PASS
		var idx := i
		name_l.mouse_entered.connect(func() -> void: desc.text = PlayerProgress.STAT_DESCRIPTIONS[idx])
		var value_l := _text(stats, "", 20)
		value_l.custom_minimum_size = Vector2(90, 0)
		_value_labels.append(value_l)
		_minus_buttons.append(_stat_button(stats, "−", idx, -1))
		_plus_buttons.append(_stat_button(stats, "+", idx, 1))
		_text(stats, pr.stat_effect_text(i), 17, MUTED)
	right.add_child(desc)
	# 여러 개를 한꺼번에 올리는 법(레벨마다 3포인트라 누를 일이 많다)
	_text(right, "+ 한 번에 1 · Shift를 누른 채 +는 %d씩 · 누르고 있으면 계속 오른다 (−도 같다)" % SHIFT_STEP, 16, ACCENT)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(buttons)
	_undo_button = add_button(buttons, "되돌리기", func() -> void:
		_hold_end()
		_pending = [0, 0, 0, 0, 0, 0, 0]
		_build_status())
	_confirm_button = add_button(buttons, "확정", func() -> void:
		_hold_end()
		if GameState.progress.apply_allocation(_pending):
			Sfx.play_ui(&"ui_confirm")
		_pending = [0, 0, 0, 0, 0, 0, 0]
		_build_status())
	_update_stat_rows()


## 경험치 한 줄. 최고 레벨은 없으므로(사장님 결정) 늘 다음 레벨까지의 경험치를 적는다. 누적이 크면 자릿수를 끊어 적는다.
static func xp_line(pr: PlayerProgress) -> String:
	if pr.total_xp >= 1_000_000:
		return "경험치 %d / %d   (누적 %s)" % [pr.xp, PlayerProgress.xp_to_next(pr.level), Money.grouped(pr.total_xp)]
	return "경험치 %d / %d   (누적 %d)" % [pr.xp, PlayerProgress.xp_to_next(pr.level), pr.total_xp]


## 능력치 +·− 버튼: 누르는 순간 한 번 바꾸고, 누르고 있으면 계속 바꾼다(_process). 놓으면 멈춘다.
func _stat_button(parent: Node, text: String, idx: int, dir: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(44, 0)
	b.tooltip_text = "Shift를 누른 채 누르면 %d씩, 누르고 있으면 계속" % SHIFT_STEP
	b.button_down.connect(func() -> void: _hold_begin(idx, dir, b))
	b.button_up.connect(_hold_end)
	parent.add_child(b)
	return b


func _hold_begin(idx: int, dir: int, b: Button) -> void:
	_hold_stat = idx
	_hold_dir = dir
	_hold_button = b
	_hold_timer = HOLD_DELAY
	if step_stat(idx, dir * (SHIFT_STEP if Input.is_key_pressed(KEY_SHIFT) else 1)) != 0:
		Sfx.play_ui(&"ui_click")
	else:
		_hold_end()


func _hold_end() -> void:
	_hold_stat = -1
	_hold_dir = 0
	_hold_button = null


func _process(delta: float) -> void:
	if _hold_stat < 0:
		return
	if not visible or _hold_button == null or not is_instance_valid(_hold_button) or not _hold_button.is_pressed():
		_hold_end()
		return
	_hold_timer -= delta
	while _hold_timer <= 0.0 and _hold_stat >= 0:
		_hold_timer += HOLD_REPEAT
		if step_stat(_hold_stat, _hold_dir * (SHIFT_STEP if Input.is_key_pressed(KEY_SHIFT) else 1)) == 0:
			_hold_end()
			return
		Sfx.play_ui(&"ui_click")


## 능력치 idx에 아직 확정하지 않은 포인트를 n만큼 더한다(음수면 뺀다). 남은 포인트·능력치 상한까지만(PlayerProgress.room_for),
## 빼는 것은 이번에 더한 만큼까지만. 실제로 바뀐 수를 돌려주고 칸의 글자를 고친다.
func step_stat(idx: int, n: int) -> int:
	if idx < 0 or idx >= PlayerProgress.STAT_COUNT or n == 0:
		return 0
	var change := 0
	if n > 0:
		change = mini(n, GameState.progress.room_for(idx, _pending))
	else:
		change = -mini(-n, _pending[idx])
	if change != 0:
		_pending[idx] += change
		_update_stat_rows()
	return change


## 남은 포인트·능력치 값·버튼 상태를 지금 계획(_pending)에 맞춘다.
func _update_stat_rows() -> void:
	if _remaining_label == null or not is_instance_valid(_remaining_label):
		return
	var pr := GameState.progress
	var remaining := pr.unspent_points - _pending_total()
	_remaining_label.text = "남은 능력 포인트: %d" % remaining
	_remaining_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.4) if remaining > 0 else MUTED)
	for i in mini(_value_labels.size(), PlayerProgress.STAT_COUNT):
		var value_text := "%d" % pr.stat(i)
		if _pending[i] > 0:
			value_text += "  (+%d)" % _pending[i]
		_value_labels[i].text = value_text
		_value_labels[i].add_theme_color_override("font_color", Color(1.0, 0.84, 0.4) if _pending[i] > 0 else Color(1, 1, 1))
		_minus_buttons[i].disabled = _pending[i] <= 0
		_plus_buttons[i].disabled = pr.room_for(i, _pending) <= 0
	if _undo_button:
		_undo_button.disabled = _pending_total() == 0
	if _confirm_button:
		_confirm_button.disabled = _pending_total() == 0


# --- 장비 ---

func _build_gear() -> void:
	_clear(_gear_box)
	for s in [WeaponItem.Slot.PRIMARY, WeaponItem.Slot.SECONDARY, WeaponItem.Slot.MELEE]:
		_section(_gear_box, WeaponItem.SLOT_NAMES[s])
		var it := GameState.equipped_item(s)
		if it == null:
			_text(_gear_box, "없음", 19, MUTED)
			continue
		_weapon_rows(_gear_box, it, true)
	_text(_gear_box, "가방의 무기 %d/%d — 「가방」 탭에서 바꿔 들거나 버립니다." % [GameState.bag.size(), GameState.BAG_SIZE], 18, GOLD)
	_section(_gear_box, "퍼시 공방 창고 (%d/%d)" % [GameState.warehouse.size(), GameState.WAREHOUSE_SIZE])
	if GameState.warehouse.is_empty():
		_text(_gear_box, "맡긴 무기가 없습니다.", 18, MUTED)
	for it: WeaponItem in GameState.warehouse:
		_weapon_rows(_gear_box, it, false)
	_build_grade_table(_gear_box)
	_text(_gear_box, "무기는 몬스터가 떨어뜨린 것을 줍거나, 마을 대장간에서 재료를 넣어 만듭니다. 무기는 가방(%d칸)에 들어가고, 가방에서 골라 "
		% GameState.BAG_SIZE + "주무기·보조 총기·근접 무기 칸에 바꿔 듭니다(피의 단검 두 자루는 합쳐집니다). 가방이 넘치면 퍼시 무기 공방 "
		+ "창고에 맡기고, 공방에서 팔고 강화합니다(단계마다 피해 +8%, 최대 +3). 공방은 시장가치의 절반에 사 갑니다. "
		+ "같은 무기라도 등급이 높을수록 피해가 훨씬 셉니다(위 표의 피해 배수: 일반 ×1 · 전설 ×3).", 17, MUTED)


## 등급 14단계 표: 등급 이름(등급 색, 위 등급은 움직인다), 무기 피해 배수, 강화 전 무기의 시장가치 범위(화폐 · 원)
func _build_grade_table(box: VBoxContainer) -> void:
	_section(box, "등급 (낮은 것부터 · 피해 배수 · 무기 시장가치 범위)")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)
	for t in ItemRarity.COUNT:
		var name_l := RichTextLabel.new()
		name_l.bbcode_enabled = true
		name_l.fit_content = true
		name_l.scroll_active = false
		name_l.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_l.custom_minimum_size = Vector2(150, 0)
		name_l.add_theme_font_size_override("normal_font_size", 18)
		name_l.text = "%d. %s" % [t + 1, ItemRarity.bbcode(t, ItemRarity.tier_name(t))]
		grid.add_child(name_l)
		_text(grid, "피해 %s" % ItemRarity.damage_text(t), 17, Color(1.0, 0.72, 0.6))
		var r := ItemRarity.value_range(t)
		_text(grid, "%s부터" % Money.short_text(r[0]), 17, MUTED)
		# 원은 원 범위로 적는다(GOD 꼭대기 1조 2003억 8226만 7344원은 은화로 나누어떨어지지 않는다).
		var rw := ItemRarity.value_range_won(t)
		_text(grid, "%s ~ %s" % [Money.korean_won(rw[0]), Money.korean_won(rw[1])], 17, Color(0.9, 0.85, 0.66))
	_text(box, "돈: 은화 100 = 금화 1 · 금화 10 = 플레탄화 1 · 플레탄화 10 = 다이화 1. 시장가치는 은화 1을 100원으로 셉니다(게임 속 돈입니다).",
		16, MUTED)


## 무기 한 자루: 등급 색 테두리 안에 등급 색 이름, 핵심 수치, 특성, 시장가치. 테두리 안의 칸을 돌려준다.
func _weapon_rows(parent: Node, it: WeaponItem, full: bool) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", ItemRarity.frame_style(it.rarity))
	parent.add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	frame.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var chip := ColorRect.new()
	chip.color = it.color()
	chip.custom_minimum_size = Vector2(6, 26)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chip)
	_text(row, it.display_name(), 22 if full else 20, it.color())
	_text(row, "%s · %s" % [it.rarity_name(), it.class_label()], 17, MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_text(box, "   " + it.stat_line(), 18 if full else 17, MUTED)
	for pl in it.perk_lines():
		_text(box, "   ◆ " + pl, 17, Color(0.86, 0.88, 0.8))
	_text(box, "   %s · 팔면 %s" % [it.value_line(), Money.text(it.sell_value())], 17, Color(0.9, 0.85, 0.66))
	if full:
		var g := it.gun_data()
		var m := it.melee_data()
		var desc := g.description if g else (m.description if m else "")
		if desc != "":
			_text(box, "   " + desc, 16, MUTED)
	return box


# --- 가방(인벤토리) ---

## 가방의 무기: 등급 색 이름·특성·시장가치·지금 든 같은 칸 무기와의 비교, 장착·버리기 버튼.
## 전투 중에는 바꿔 들거나 버릴 수 없다(창을 열면 게임이 멈추므로, 싸우다 멈춘 채 무기를 바꾸는 일을 막는다).
func _build_bag_weapons() -> void:
	_section(_items_box, "무기 (%d/%d)" % [GameState.bag.size(), GameState.BAG_SIZE])
	var locked := player != null and player.is_in_combat()
	if locked:
		_text(_items_box, "전투 중에는 가방의 무기를 바꿔 들거나 버릴 수 없습니다.", 18, Color(1.0, 0.6, 0.45))
	if GameState.bag.is_empty():
		_text(_items_box, "가방에 무기가 없습니다. 몬스터가 떨어뜨린 무기를 주우면(E) 여기에 들어갑니다.", 18, MUTED)
	for i in GameState.bag.size():
		var it: WeaponItem = GameState.bag[i]
		var idx := i
		var frame_box := _weapon_rows(_items_box, it, false)
		var cur := GameState.equipped_item(it.slot())
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		frame_box.add_child(row)
		var cmp := RichTextLabel.new()
		cmp.bbcode_enabled = true
		cmp.fit_content = true
		cmp.scroll_active = false
		cmp.custom_minimum_size = Vector2(760, 0)
		cmp.add_theme_font_size_override("normal_font_size", 16)
		cmp.text = "[color=#9fb6bf]%s 칸 · 지금 든 「%s」 대비:[/color] %s" % [WeaponItem.SLOT_NAMES[it.slot()],
			cur.display_name() if cur else "없음", Hud.compare_deltas(it, cur)]
		row.add_child(cmp)
		var eq := add_button(row, "장착", func() -> void: equip_bag_item(idx))
		eq.disabled = locked
		var dr := add_button(row, "버리기", func() -> void: drop_bag_item(idx))
		dr.disabled = locked


## 가방의 무기를 든다(같은 칸에 들던 무기는 그 가방 자리로).
func equip_bag_item(index: int) -> bool:
	if player and player.is_in_combat():
		GameEvents.notify("전투 중에는 무기를 바꿔 들 수 없습니다.", GameEvents.NoticeKind.WARNING)
		return false
	if index < 0 or index >= GameState.bag.size():
		return false
	var it: WeaponItem = GameState.bag[index]
	if not GameState.equip_from_bag(index):
		return false
	Sfx.play_ui(&"unlock")
	if player:
		match it.slot():
			WeaponItem.Slot.PRIMARY:
				player.weapons.select_slot(WeaponManager.Slot.PRIMARY)
			WeaponItem.Slot.SECONDARY:
				player.weapons.select_slot(WeaponManager.Slot.SECONDARY)
			WeaponItem.Slot.MELEE:
				player.weapons.select_slot(WeaponManager.Slot.MELEE)
	GameEvents.notify("%s [%s]을(를) 들었다." % [it.display_name(), it.rarity_name()], GameEvents.NoticeKind.PICKUP)
	_build_items()
	return true


## 가방의 무기를 버린다: 플레이어 앞 바닥에 떨어진다(다시 주울 수 있다).
func drop_bag_item(index: int) -> WeaponPickup:
	if player and player.is_in_combat():
		GameEvents.notify("전투 중에는 무기를 버릴 수 없습니다.", GameEvents.NoticeKind.WARNING)
		return null
	var it := GameState.take_from_bag(index)
	if it == null:
		return null
	var pickup: WeaponPickup = null
	if player and player.is_inside_tree():
		var fwd := player.look_basis() * Vector3(0.0, 0.0, -1.3)
		fwd.y = 0.0
		pickup = WeaponPickup.drop(player, it, player.global_position + fwd)
	GameEvents.notify("%s을(를) 버렸다(그 자리에 떨어졌다)." % it.display_name(), GameEvents.NoticeKind.INFO)
	_build_items()
	return pickup


# --- 소지품 ---

func _build_items() -> void:
	_clear(_items_box)
	_build_bag_weapons()
	_section(_items_box, "돈")
	_text(_items_box, GameState.money_text(), 26, Color(0.88, 0.9, 0.97))
	_text(_items_box, "모두 합치면 은화 %s (%s) · 은화 100 = 금화 1 · 금화 10 = 플레탄화 1 · 플레탄화 10 = 다이화 1 · 마을 금전점에서 바꿉니다"
		% [Money.grouped(GameState.silver), Money.won_text(GameState.silver)], 17, MUTED)
	_section(_items_box, "재료 (보관함에는 무게 제한이 없습니다 · 이름 색은 등급)")
	var materials := 0
	var quest_items: Array[StringName] = []
	for id: StringName in GameState.inventory:
		if ItemDB.is_quest_item(id):
			quest_items.append(id)
			continue
		materials += 1
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		_items_box.add_child(row)
		var chip := ColorRect.new()
		chip.color = ItemDB.color_of(id)
		chip.custom_minimum_size = Vector2(14, 14)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(chip)
		var name_l := _text(row, "%s  ×%d" % [ItemDB.name_of(id), GameState.item_count(id)], 20, ItemDB.tier_color_of(id))
		name_l.custom_minimum_size = Vector2(260, 0)
		var tier_l := _text(row, ItemDB.tier_name_of(id), 17, ItemDB.tier_color_of(id))
		tier_l.custom_minimum_size = Vector2(64, 0)
		_text(row, String(ItemDB.ITEMS[id].desc), 17, MUTED)
		# 값은 다음 줄에: 시장가치(화폐 · 원)와 잡화점이 하나에 쳐 주는 값
		_text(_items_box, "      " + ItemDB.value_line(id), 16, Color(0.9, 0.85, 0.66))
	if materials == 0:
		_text(_items_box, "아직 모은 재료가 없습니다. 몬스터를 쓰러뜨리면 재료와 은화가 떨어집니다.", 18, MUTED)
	if not quest_items.is_empty():
		_section(_items_box, "의뢰 물품")
		for id in quest_items:
			_text(_items_box, "%s — %s" % [ItemDB.name_of(id), String(ItemDB.ITEMS[id].desc)], 19, GOLD)
	if player == null:
		return
	_section(_items_box, "탄약")
	var ammo: Array[String] = []
	for t in AmmoInventory.TYPES:
		ammo.append("%s %d/%d" % [AmmoInventory.type_name(t), player.ammo.get_count(t), player.ammo.get_max(t)])
	_text(_items_box, "  ·  ".join(ammo), 19, MUTED)
	_text(_items_box, "재료는 퍼시 잡화점에서 팔거나 무기 공방에서 강화에 씁니다. 탄약은 거점에서 쉬면 보급됩니다. 회복은 치유 스킬(키 8)로 합니다.", 17, MUTED)


# --- 스킬 ---

func _build_skills() -> void:
	_clear(_skills_box)
	_section(_skills_box, "스킬 슬롯 (키 4 · 5 · 6 · 7)")
	var slots: Array[String] = []
	for i in GameState.SKILL_SLOT_COUNT:
		var sid: StringName = GameState.skill_slots[i]
		var sk := GameDB.skill(sid) if sid != &"" else null
		slots.append("%d: %s" % [i + 1, sk.display_name if sk else "비어 있음"])
	_text(_skills_box, "   ".join(slots), 20)
	var heal := GameState.evolved_skill(GameState.HEAL_SKILL)
	if heal:
		_text(_skills_box, "치유 스킬 (키 8): %s  %s" % [heal.display_name, _stage_mark(GameState.skill_stage(GameState.HEAL_SKILL))], 20)
	_section(_skills_box, "습득한 스킬")
	for sid in GameState.unlocked_skills:
		var base := GameDB.skill(sid)
		if base == null:
			continue
		var stage := GameState.skill_stage(sid)
		var sk := SkillEvolution.evolved(base, stage)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_skills_box.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var slot := GameState.skill_slots.find(sid)
		_text(info, "%s  %s  ·  %s%s" % [sk.display_name, _stage_mark(stage), sk.role_label(), "  ·  슬롯 %d" % (slot + 1) if slot >= 0 else ""], 21)
		var effect := SkillEvolution.effect_text(base, stage)
		if effect != "":
			_text(info, "진화 %d단계 효과: %s" % [stage, effect], 17, GOLD)
		_text(info, "공명 %d · 재사용 %.1f초 — %s" % [int(sk.resonance_cost), sk.cooldown, sk.description], 17, MUTED)
		for i in GameState.SKILL_SLOT_COUNT:
			var idx := i
			var skill_id := sid
			var b := add_button(row, "%d" % (i + 1), func() -> void:
				GameState.assign_skill(skill_id, idx)
				_build_skills())
			b.custom_minimum_size = Vector2(48, 0)
			b.disabled = slot == i
			b.tooltip_text = "슬롯 %d에 넣기" % (i + 1)
	_text(_skills_box, "몬스터를 관찰·처치·약점 공격·패리·회피하면 분석도가 오르고, 100%가 되면 그 몬스터의 스킬을 얻습니다. 서리 파동·패리·치유 스킬은 공명 장치 기본 기록이라 처음부터 가지고 있습니다.", 17, MUTED)
	_text(_skills_box, "스킬 진화: 스킬을 쓸 때마다 아주 드물게 진화합니다(진화 0→1 1%, 1→2 0.3%, 2→3 0.1%, 모든 스킬 같은 확률). 진화할수록 세지고, 치유 스킬은 재생 → 회복 → 부활 → 완전회복으로 바뀝니다.", 17, MUTED)


## 진화 단계 표시 「[진화 2]」(글꼴에 별 글자가 없을 수 있어 글로 적는다. HUD 칸에는 별을 그린다)
func _stage_mark(stage: int) -> String:
	return "[진화 %d]" % stage


# --- 도감 ---

func _build_bestiary() -> void:
	_clear(_bestiary_box)
	_section(_bestiary_box, "수집 현황 (목표: 일반 250 · 희귀 50 · 보스 12)")
	var prog := MonsterCatalog.progress()
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 20)
	_bestiary_box.add_child(grid)
	for c in MonsterCatalog.CATEGORIES:
		var p: Dictionary = prog[c]
		_text(grid, MonsterCatalog.NAMES[c], 19).custom_minimum_size = Vector2(90, 0)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(520, 12)
		bar.show_percentage = false
		bar.max_value = int(p.target)
		bar.value = int(p.found)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(bar)
		_text(grid, "%d / %d   (이 빌드에 %d종)" % [int(p.found), int(p.target), int(p.made)], 17, MUTED)
	var hidden := 0
	for data: EnemyData in GameDB.ENEMIES:
		if not data.is_analyzable() or not data.in_catalog:
			continue
		if not GameState.bestiary.is_discovered(data.id):
			hidden += 1
			continue
		_section(_bestiary_box, "%s  ·  %s  ·  Lv %d" % [data.display_name, data.tier_label(), data.level])
		var analysis := GameState.bestiary.analysis_of(data.id)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 12)
		bar.show_percentage = false
		bar.max_value = Bestiary.MAX_ANALYSIS
		bar.value = analysis
		_bestiary_box.add_child(bar)
		var sk := GameDB.skill(data.analysis_skill)
		var unlocked := sk != null and GameState.is_skill_unlocked(sk.id)
		_text(_bestiary_box, "분석도 %d%%  ·  %s" % [int(analysis),
			("스킬 습득: " + sk.display_name) if unlocked else ("분석 완료 시 스킬: " + (sk.display_name if sk else "없음"))], 18,
			Color(0.7, 1.0, 0.8) if unlocked else MUTED)
		_text(_bestiary_box, "%s · %s" % [data.family, data.combat_role], 17, MUTED)
		_text(_bestiary_box, data.description, 17)
	if hidden > 0:
		_text(_bestiary_box, "아직 만나지 못한 기록 %d건" % hidden, 18, MUTED)


# --- 의뢰·탐사 기록 ---

func _build_quests() -> void:
	_clear(_quests_box)
	var q := GameState.quests
	_section(_quests_box, "진행 중인 의뢰")
	var active := q.active_ids()
	if active.is_empty():
		_text(_quests_box, "진행 중인 의뢰가 없습니다. 퍼시 주민들에게 말을 걸어 보세요.", 18, MUTED)
	for id in active:
		var quest := QuestDB.get_quest(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		_quests_box.add_child(row)
		var tracked := q.tracked == id
		var title := _text(row, "%s%s  ·  %s" % ["◆ " if tracked else "", QuestDB.title(id), quest.get("type", "")], 22,
			GOLD if tracked else Color(0.92, 0.95, 0.96))
		title.custom_minimum_size = Vector2(700, 0)
		var qid := id
		var b := add_button(row, "추적 중" if tracked else "추적하기", func() -> void:
			GameState.quests.tracked = qid
			GameState.quests.changed.emit()
			_build_quests())
		b.disabled = tracked
		var steps := QuestDB.steps(id)
		for i in q.step_of(id):
			_text(_quests_box, "   ✓ " + String(steps[i].text), 17, MUTED)
		_text(_quests_box, "   ▶ " + q.step_progress_text(id), 19)
		_text(_quests_box, "   보상: " + _reward_text(quest.get("reward", {})), 17, MUTED)
	var done := q.done_ids()
	if not done.is_empty():
		_section(_quests_box, "완료한 의뢰")
		for id in done:
			var quest := QuestDB.get_quest(id)
			_text(_quests_box, "✓ %s  ·  %s" % [QuestDB.title(id), quest.get("type", "")], 19, Color(0.7, 1.0, 0.8))
			if quest.has("done_text"):
				_text(_quests_box, "   " + String(quest.done_text), 17, MUTED)
	_section(_quests_box, "탐사 기록")
	var names: Array[String] = []
	for a in GameState.discovered_areas:
		names.append(RegionDB.area_name(a))
	_text(_quests_box, "발견한 지역 %d / %d  ·  지도 탐사율 %d%%" % [GameState.discovered_areas.size(), RegionDB.area_count(),
		int(GameState.map_explored_ratio() * 100.0)], 19)
	if not names.is_empty():
		_text(_quests_box, "  ·  ".join(names), 17, MUTED)



static func _reward_text(reward: Dictionary) -> String:
	return QuestDB.reward_text(reward)


# --- 지도 ---

func _build_map() -> void:
	if _map_view == null:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		_map_box.add_child(row)
		_map_view = FieldMapView.new()
		row.add_child(_map_view)
		var side := VBoxContainer.new()
		side.name = "Side"
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.add_theme_constant_override("separation", 8)
		row.add_child(side)
	_map_view.field = field
	_map_view.player = player
	_map_view.refresh()
	var side: VBoxContainer = _map_view.get_parent().get_node("Side")
	_clear(side)
	if field == null:
		return
	_section(side, "현재 위치")
	var area := field.area_name(field.current_area())
	if area == "":
		area = field.region_name()
	elif field.region_id() != RegionDB.PERCY:
		area = "%s · %s" % [field.region_name(), area]
	_text(side, "%s  ·  %s %s" % [area, field.day_night.phase_name(), field.day_night.clock_text()], 20)
	var here := 0
	for a in GameState.discovered_areas:
		if field.areas().has(a):
			here += 1
	_text(side, "%s 지도 탐사율 %d%%  ·  발견한 장소 %d / %d" % [field.region_name(), int(GameState.map_explored_ratio() * 100.0),
		here, field.areas().size()], 17, MUTED)
	_section(side, "범례")
	_text(side, "▲ 현재 위치 (빨강)", 17)
	_text(side, "● 안전 거점 — 휴식·저장·기다리기", 17, Color(0.35, 0.95, 0.9))
	_text(side, "◆ 추적 중인 의뢰 · 원은 탐색 범위", 17, GOLD)
	_text(side, "가 본 곳만 지도에 드러납니다. 비밀 장소는 표시되지 않습니다.", 16, MUTED)
	var q := GameState.quests
	if q.tracked != &"" and q.is_active(q.tracked):
		_section(side, "추적 중")
		_text(side, QuestDB.title(q.tracked), 19, GOLD)
		_text(side, q.step_progress_text(q.tracked), 17)
