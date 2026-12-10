class_name ControlsHelp
extends MenuPanel
## 조작 안내. 현재 키 설정을 그대로 읽어 보여 준다(설정에서 바꾸면 여기에도 반영된다).

var _grid: GridContainer


func _init() -> void:
	super._init()
	panel.custom_minimum_size = Vector2(980, 0)
	set_title("조작 안내")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(940, 520)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 28)
	_grid.add_theme_constant_override("v_separation", 6)
	inner.add_child(_grid)
	var rules := Label.new()
	rules.theme_type_variation = &"MutedLabel"
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules.custom_minimum_size = Vector2(900, 0)
	rules.text = "\n".join([
		"· 공격 전조: 노란 마름모(◇)와 짧은 두 음은 패리로 받아칠 수 있는 공격, 빨간 삼각형(▲)과 낮은 울음은 보스의 공격이라 받아칠 수 없습니다.",
		"· 패리(스킬, 처음부터 스킬 슬롯 2): 공명 50을 쓰고 0.4초 동안 받아치기 자세를 잡습니다. 그 사이 들어온 공격(근접·탄·폭발)은 피해가 없고, 그 피해의 20%가 공격한 적에게 돌아갑니다. 보스의 공격과 함정에는 통하지 않습니다. 재사용 3초.",
		"· 방어: 근접 무기를 든 채 조준 키를 누르고 있으면 앞쪽에서 오는 공격의 피해를 줄입니다(강한 공격은 조금만 줄고, 스태미나를 씁니다).",
		"· 회피: 회피 직후 짧은 시간 동안 피해를 받지 않습니다. 보스의 공격은 회피하세요.",
		"· 간발의 회피: 공격이 닿기 직전에 회피하면 잠깐 시간이 느려지고 공명을 얻으며, 반격 기회가 열립니다. 반격은 근접 피해와 경직이 커집니다.",
		"· 공중 기동: 공중에서 점프하면 한 번 더 뛰고(공중 도약), 벽·나무·바위에 닿은 채 점프하면 박차고 튀어 오릅니다(벽 차기). 달리다 앉으면 미끄러집니다.",
		"· 근접 기술(근접 무기를 든 채): 회피 중·직후 공격 → 돌진 베기, 높은 곳에서 떨어지며 공격 → 낙하 베기, 달리거나 미끄러지며 공격 → 질주 찌르기.",
		"· 반달 단검(쌍검): 좌우를 번갈아 베고, 강공격(누르고 있기)은 몸을 돌려 주위를 모두 벱니다.",
		"· 공명: 약점 명중, 장갑 파괴, 간발의 회피, 처치로 모이고 스킬(패리 포함)에 쓰입니다.",
		"· 분석도: 몬스터를 관찰·처치하고 약점·부위 파괴·패리·회피를 하면 오릅니다. 100%가 되면 그 몬스터의 스킬이 확정 해금됩니다.",
		"· 장갑은 근접 공격과 에너지 무기에 약합니다. 장갑을 부수면 적의 행동이 바뀝니다.",
		"· 퍼시: 주민에게 말을 걸어(상호작용) 의뢰를 받고, 잡화점에서 사고팔고, 무기 공방에서 무기를 만들고·맡기고·팔고·강화합니다. 금전점에서는 돈을 바꿉니다.",
		"· 무기는 몬스터가 떨어뜨린 것을 줍거나, 마을 대장간에서 재료를 넣어 만듭니다(희귀한 재료일수록 좋은 등급). 가방(30칸)에 들어가고, 공명 장치(Tab) → 가방에서 바꿔 들거나 버립니다(전투 중에는 안 됨).",
		"· 퀴즈(습힝킁승·스핑크스): 숫자 키 1·2·3 또는 화면의 보기를 눌러 답합니다. 퀴즈 동안은 게임이 느려지고, 문제를 낸 몬스터는 공격하지 않습니다.",
		"· 치유 스킬(키 8): 공명 장치로 HP를 회복합니다(전투 밖에서는 공명 없이). 스킬은 쓸 때마다 아주 드물게 진화하고, 치유 스킬은 재생 → 회복 → 부활 → 완전회복으로 바뀝니다.",
		"· 출혈·독·화상: 걸려 있는 동안 HP가 꾸준히 줄어듭니다(이 피해로 쓰러질 수도 있습니다). 시간이 지나면 저절로 풀리고, 또 걸리면 겹쳐서 더 아픕니다. 거점에서 쉬어도 풀립니다.",
		"· 거점: 쉬면 회복·보급·자동 저장되고 그곳에서 다시 시작합니다. 원하는 시각까지 기다릴 수도 있습니다.",
		"· 튜토리얼: 처음 시작할 때 한 번 나옵니다. 건너뛰기 키를 길게 누르면 건너뛰고, 일시정지 메뉴 → 「튜토리얼 다시 하기」로 언제든 다시 할 수 있습니다.",
		"· 위쪽 나침반의 금색 마름모(◆)는 추적 중인 의뢰의 방향입니다. 의뢰 창(J)에서 추적할 의뢰를 고릅니다.",
	])
	inner.add_child(rules)
	add_button(body, "닫기", close)
	Settings.bindings_changed.connect(_refresh)


func open() -> void:
	_refresh()
	super.open()


func _refresh() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for entry in Settings.REBINDABLE:
		var name_label := Label.new()
		name_label.text = entry[1]
		_grid.add_child(name_label)
		var key_label := Label.new()
		key_label.text = Settings.binding_text(entry[0])
		key_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
		_grid.add_child(key_label)
	var esc_name := Label.new()
	esc_name.text = "메뉴"
	_grid.add_child(esc_name)
	var esc_key := Label.new()
	esc_key.text = "Esc (고정)"
	esc_key.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_grid.add_child(esc_key)
