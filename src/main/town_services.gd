class_name TownServices
extends RefCounted
## 마을 주민과의 대화와 시설(기획서 §18.1): 퍼시의 의뢰 담당자·여관·잡화점·무기 공방·공명 연구소·경비·사냥꾼·금전점,
## 다른 지역 마을의 대장간과 금전점(TownNpc.VILLAGE_NPCS).
## 대화는 선택 메뉴로 보여 준다. 의뢰의 대화 단계는 말을 거는 순간 넘어간다.
## 대장간 제작 규칙은 Forge, 지갑과 돈 바꾸기는 Wallet(GameState.wallet)에 있다. 여기는 메뉴만 만든다.

## 잡화점이 파는 소모품. 값은 소모품의 시장가치(ConsumableData.value). 무기는 팔지 않는다.
## 돈 표기는 Money(은화 100 = 금화 1 …), 값 표: docs/design/아이템_등급_화폐_시장가치.md
const SHOP_CONSUMABLES: Array[StringName] = [&"field_suture", &"purge_ampoule"]
## 탄약 묶음: [종류, 양, 값(은화)]
const SHOP_AMMO := [[&"pistol", 36, 60], [&"rifle", 60, 100], [&"shell", 12, 90], [&"sniper", 10, 125]]
## 강화 단계별 은화(+1·+2·+3). 무기를 팔 때 이 은화의 절반을 더 쳐 준다(WeaponItem.sell_value).
const UPGRADE_SILVER := WeaponItem.UPGRADE_SILVER
const UPGRADE_GUN_ITEMS := [{&"stone_scale": 2}, {&"stone_scale": 3, &"spore_sac": 1}, {&"stone_scale": 3, &"charger_horn": 1}]
const UPGRADE_MELEE_ITEMS := [{&"rabbit_fang": 3}, {&"rabbit_fang": 3, &"stone_scale": 2}, {&"charger_horn": 1, &"stone_scale": 2}]
const RESET_COST_PER_LEVEL := 200
## 거점에서 기다릴 수 있는 시각(기획서 §13.4)
const WAIT_TIMES := [["아침 (06:00)", 6.0], ["한낮 (12:00)", 12.0], ["해 질 녘 (18:30)", 18.5], ["한밤 (23:00)", 23.0]]

var game: Game
## 대장간에 넣어 둔 재료(메뉴를 닫았다 열어도 남는다. 만들면 비운다. 다른 지역 대장간에 가면 비운다)
var forge_materials: Dictionary = {}
var _forge_region: StringName = &""


func _init(g: Game) -> void:
	game = g


func _menus() -> MenuLayer:
	return game.menus


func _say(npc: TownNpc, text: String, entries: Array) -> void:
	_menus().open_choice("%s · %s" % [npc.display_name, npc.role], text, entries)


# --- 입구 ---

func talk(npc: TownNpc) -> void:
	var quests := GameState.quests
	# 대화 단계가 걸린 의뢰는 말을 거는 순간 넘어간다.
	var progressed: Array[StringName] = []
	for id in quests.active_ids():
		if quests.try_talk_step(id, npc.npc_id):
			progressed.append(id)
	GameEvents.npc_talked.emit(npc.npc_id)
	match npc.npc_id:
		&"clerk":
			_clerk(npc, progressed)
		&"innkeeper":
			_innkeeper(npc, progressed)
		&"merchant":
			_merchant(npc)
		&"smith":
			_smith(npc, progressed)
		&"researcher":
			_researcher(npc)
		&"guard":
			_guard(npc)
		&"hunter":
			_hunter(npc, progressed)
		_:
			match npc.service:
				&"forge":
					_village_smith(npc)
				&"changer":
					_changer(npc)


func _quest_offer(entries: Array, quest_id: StringName, pitch: String) -> void:
	if GameState.quests.state_of(quest_id) != QuestLog.State.INACTIVE:
		return
	entries.append({"text": "의뢰: %s" % QuestDB.title(quest_id), "detail": pitch,
		"action": func() -> void: GameState.quests.start(quest_id)})


# --- 주민별 대화 ---

func _clerk(npc: TownNpc, progressed: Array[StringName]) -> void:
	var q := GameState.quests
	var text := "퍼시의 의뢰는 제가 맡고 있습니다. 게시판에 붙은 일이 있으면 말씀드리죠."
	if progressed.has(&"main_signal"):
		text = "살아 계셨군요! 신호는 받았는데 구조대를 보낼 수가 없었습니다. 통신탑이 고장 나서요. " \
			+ "북동 초원의 바위등 돌격수 등껍질, 돌비늘 조각이면 고칠 수 있습니다. 세 개만 구해다 주세요. 대장장이 도르가가 손볼 겁니다."
	elif progressed.has(&"rabbit_trouble"):
		text = "토끼들이 좀 잠잠해졌다고 하더군요. 수고하셨습니다. 약속한 은화입니다."
	elif progressed.has(&"mire_maw_hunt"):
		text = "늪턱 구렁을… 정말로요? 늪길 탐사대의 흔적도 거기서 찾으셨다니. 이제 남서쪽 늪길로 짐마차가 다닐 수 있겠군요. " \
			+ "탐사대가 남긴 장비가 늪 어딘가에 아직 있을지도 모릅니다."
	elif q.is_active(&"mire_maw_hunt") and q.step_of(&"mire_maw_hunt") == 0:
		text = "통신탑을 고치자마자 나쁜 소식입니다. 남서쪽 늪길로 오던 탐사대의 신호가 끊겼어요. 늪이라면 사냥꾼 노라가 잘 압니다."
	elif q.is_active(&"main_signal") and q.step_of(&"main_signal") == 2:
		text = "돌비늘 조각은 북동 초원의 바위등 돌격수에게서 나옵니다. 정면 장갑이 단단하니 등 뒤의 배기공이나 돌진 뒤 벽에 부딪혀 기절한 틈을 노리세요."
	var entries: Array = []
	if q.state_of(&"main_signal") != QuestLog.State.INACTIVE:
		_quest_offer(entries, &"rabbit_trouble",
			"강하 지점과 다리 사이 풀숲에서 살인토끼가 길손을 덮칩니다. 여섯 마리만 쫓아 주세요. (보상: %s)"
				% QuestDB.reward_text_of(&"rabbit_trouble"))
	entries.append({"text": "퍼시에 대해 묻는다", "keep_open": true, "action": func() -> void:
		_say(npc, "퍼시는 프론티어에서 가장 오래된 안전 지대에 세운 정착지입니다. 숲이 주는 것으로 먹고살지만, 숲이 언제 등을 돌릴지 모르죠. "
			+ "그래서 우리 같은 사람들이 필요한 겁니다.", [])})
	_say(npc, text, entries)


func _innkeeper(npc: TownNpc, progressed: Array[StringName]) -> void:
	var text := "어서 와요, 첫 등불에. 여기서 쉬고 가면 다음에 쓰러져도 여기서 눈을 뜨게 될 거예요."
	if progressed.has(&"herb_basket"):
		text = "어머, 내 바구니! 연못가 그 버섯 녀석들 때문에 다시는 못 찾을 줄 알았어요. 이걸로 봉합제를 만들어 뒀으니 가져가요."
	elif GameState.quests.is_active(&"herb_basket"):
		text = "바구니는 남서쪽 늪 연못가에 두고 왔어요. 불붙는 포자를 쏘는 녀석들이 있으니 조심해요."
	var entries: Array = []
	var inn := game.field.supply_point_by_name("Supply_inn") if game.field else null
	if inn:
		entries.append({"text": "휴식하고 저장한다", "detail": "HP·스태미나 회복, 탄약 보급, 이곳이 부활 지점이 됩니다. 야외 무리가 다시 나타납니다.",
			"keep_open": true, "action": func() -> void: game.open_rest_menu(game.player, inn)})
	_quest_offer(entries, &"herb_basket",
		"약초를 캐러 갔다가 남서쪽 늪 연못가에 바구니를 두고 왔어요. 찾아 주면 약초로 만든 봉합제를 드릴게요. (보상: %s)"
			% QuestDB.reward_text_of(&"herb_basket"))
	_say(npc, text, entries)


func _merchant(npc: TownNpc) -> void:
	var entries: Array = [
		{"text": "물건을 산다", "keep_open": true, "action": func() -> void: open_shop(npc)},
		{"text": "재료를 판다", "keep_open": true, "action": func() -> void: open_sell(npc)},
	]
	_say(npc, "필요한 건 다 있어. 돈만 있다면 말이지. 쓸 만한 재료를 가져오면 시장가치의 절반을 쳐 주고. (가진 돈: %s)"
		% GameState.money_text(), entries)


func _smith(npc: TownNpc, progressed: Array[StringName]) -> void:
	var text := "무기는 가게에서 파는 물건이 아니야. 들판에서 구해 오거나, 재료를 가져와. 털이든 뿔이든 넣으면 내가 한 자루 두드려 주지. " \
		+ "뭐가 나올지는 나도 몰라! 희귀한 재료일수록 좋은 무기가 나와. 구해 온 무기는 맡아 주고, 팔아 주고, 벼려 주고."
	if progressed.has(&"main_signal"):
		text = "돌비늘 조각이군. 이 정도면 통신탑 받침을 새로 댈 수 있지. …됐다. 봐, 탑 꼭대기 불빛이 다시 들어왔어."
		if game.field:
			game.field.town.fix_tower()
	var entries: Array = [
		{"text": "무기를 만든다 (대장간)", "detail": FORGE_ENTRY_DETAIL, "keep_open": true, "action": func() -> void: open_forge(npc)},
		{"text": "창고를 연다", "detail": "가방의 무기를 맡기거나, 맡긴 무기를 가방으로 꺼냅니다.", "keep_open": true,
			"action": func() -> void: open_warehouse(npc)},
		{"text": "무기를 판다", "detail": "가방에 넣었거나 창고에 맡긴 무기를 팝니다.", "keep_open": true,
			"action": func() -> void: open_sell_weapons(npc)},
		{"text": "무기를 강화한다", "keep_open": true, "action": func() -> void: open_upgrade(npc)},
		{"text": "무기를 어디서 구하나", "detail": "무기를 떨어뜨리는 몬스터를 묻습니다.", "keep_open": true,
			"action": func() -> void: _say(npc, WEAPON_SOURCES_TALK, [])},
	]
	_say(npc, text, entries)


func _researcher(npc: TownNpc) -> void:
	var cost := RESET_COST_PER_LEVEL * GameState.progress.level
	var entries: Array = [
		{"text": "분석 기록을 본다", "action": func() -> void: game.menus.open_status(StatusWindow.TAB_BESTIARY)},
		{"text": "스킬 슬롯을 정리한다", "action": func() -> void: game.menus.open_status(StatusWindow.TAB_SKILLS)},
		{"text": "능력치를 재설정한다 (%s)" % Money.text(cost),
			"detail": "분배한 능력 포인트를 모두 돌려받습니다. 시작 성향 보너스는 그대로입니다(기획서 §9.6).",
			"enabled": GameState.silver >= cost and _allocated_total() > 0,
			"keep_open": true, "action": func() -> void:
				if GameState.spend_silver(cost):
					var n := GameState.progress.reset_allocation()
					_say(npc, "공명 장치의 성장 기록을 되돌렸어요. 포인트 %d개를 다시 나눌 수 있어요." % n, [])},
	]
	_say(npc, "공명 장치는 몬스터가 남긴 법칙의 기록을 읽어요. 많이 보고, 많이 싸울수록 더 많이 읽죠.", entries)


func _allocated_total() -> int:
	var n := 0
	for v in GameState.progress.allocated:
		n += v
	return n


func _guard(npc: TownNpc) -> void:
	var text := "밤에는 정문 밖으로 멀리 나가지 마. 그늘 숲 쪽은 특히. 밤이면 은빛 갈기의 늑대가 돈다더군. 사냥꾼 노라한테 물어봐."
	if GameState.boss_defeated(&"mire_maw"):
		text = "늪턱 구렁을 쓰러뜨렸다며? 덕분에 늪길 짐마차가 다시 다녀. 경비대도 한숨 돌렸지."
	_say(npc, text, [])


func _hunter(npc: TownNpc, progressed: Array[StringName]) -> void:
	var q := GameState.quests
	var text := "숲에서 먹고사는 사람이야. 요즘 숲이 이상해. 밤이면 그늘 숲에 은갈기 늑대가 내려오고, 경계 숲 토끼 무리엔 검은 놈이 섞이지."
	if progressed.has(&"mire_maw_hunt"):
		text = "늪길 탐사대 말이군. …늪턱 구렁 짓이야. 남서쪽 연못 너머, 늪이 끝나는 곳에 물이 고인 구렁이 있어. " \
			+ "악어 머리에 뱀 같은 몸통을 가진 놈이지. 멀리 있으면 크게 뛰어들어 무는데, 그때 옆으로 비켜서 돌기둥에 처박히게 해. " \
			+ "한참 정신을 못 차려. 그 틈에 목 아래 붉은 턱살을 노려. 옆이나 뒤로 돌면 꼬리가 날아오니 머리 쪽에 붙고. " \
			+ "다치면 진흙 속으로 숨는데, 발밑에 붉은 고리가 보이면 바로 뛰어. 구렁 동쪽 둔덕에 쉬어 갈 자리가 있어."
	elif q.is_active(&"mire_maw_hunt") and q.step_of(&"mire_maw_hunt") == 1:
		text = "늪턱 구렁은 머리로 들이받는 놈이야. 돌기둥 앞에 서 있다가 뛰어들 때 비켜. 붉은 턱살이 드러나면 그때가 기회야."
	var entries: Array = []
	entries.append({"text": "희귀한 짐승에 대해 묻는다", "keep_open": true, "action": func() -> void:
		_say(npc, "희귀한 놈들은 저마다 아끼는 걸 지니고 다녀. 연쇄살인범토끼는 탐사대한테서 뺏은 갈고리 칼을, " \
			+ "은갈기 늑대는 굴에 쌓아 둔 쌍검을 물고 다니지. 처음 잡으면 반드시 떨어뜨리고, 그 뒤로는 운이야.", [])})
	_say(npc, text, entries)


# --- 잡화점 ---

func open_shop(npc: TownNpc) -> void:
	var p := game.player
	var entries: Array = [{"header": true, "text": "소모품"}]
	for id in SHOP_CONSUMABLES:
		var c := GameDB.consumable(id)
		var price := c.value
		var have := int(p.consumable_counts.get(id, 0))
		var full := have >= c.max_carry
		entries.append({"text": "%s  ·  %s  (가진 수 %d/%d)" % [c.display_name, Money.text(price), have, c.max_carry],
			"detail": ("%s\n%s" % [c.description, Money.market_text(price)]) if not full else "더 들 수 없습니다.",
			"enabled": not full and GameState.silver >= price, "keep_open": true,
			"action": func() -> void:
				if GameState.spend_silver(price):
					p.add_consumable(id, 1)
					Sfx.play_ui(&"pickup")
				open_shop(npc)})
	entries.append({"header": true, "text": "탄약"})
	for item in SHOP_AMMO:
		var type: StringName = item[0]
		var amount: int = item[1]
		var price: int = item[2]
		var full := p.ammo.get_count(type) >= p.ammo.get_max(type)
		entries.append({"text": "%s %d발  ·  %s  (%d/%d)" % [AmmoInventory.type_name(type), amount, Money.text(price),
				p.ammo.get_count(type), p.ammo.get_max(type)],
			"detail": "더 들 수 없습니다." if full else "한 묶음 %s" % Money.won_text(price),
			"enabled": not full and GameState.silver >= price, "keep_open": true,
			"action": func() -> void:
				if GameState.spend_silver(price):
					p.ammo.add(type, amount)
					p.weapons.ammo_changed.emit()
					Sfx.play_ui(&"pickup")
				open_shop(npc)})
	_menus().open_choice("잡화점 · 사기", "가진 돈: %s (%s)" % [GameState.money_text(), Money.won_text(GameState.silver)], entries)


func open_sell(npc: TownNpc) -> void:
	var entries: Array = []
	var total := 0
	for id: StringName in GameState.inventory:
		if ItemDB.is_quest_item(id):
			continue
		var count := GameState.item_count(id)
		var value := ItemDB.sell_price_of(id)
		if not ItemDB.is_keepsake(id):
			total += count * value
		entries.append({"text": "%s ×%d  ·  %s  ·  하나에 %s" % [ItemDB.name_of(id), count, ItemDB.tier_name_of(id), Money.text(value)],
			"detail": "%s\n%s\n누르면 하나 팝니다. 의뢰나 강화, 대장간 제작에 쓸 재료는 남겨 두세요." % [String(ItemDB.ITEMS[id].desc),
				ItemDB.value_line(id)],
			"color": ItemDB.tier_color_of(id), "keep_open": true, "action": func() -> void:
				if GameState.remove_item(id, 1):
					GameState.receive_money(value)
				open_sell(npc)})
	if entries.is_empty():
		_menus().open_choice("잡화점 · 팔기", "팔 만한 재료가 없습니다. 몬스터를 쓰러뜨리면 재료가 떨어집니다.", [])
		return
	entries.append({"text": "모두 판다 (%s)" % Money.text(total), "detail": "희귀 전리품과 핵은 빼고 팝니다(하나씩은 팔 수 있습니다).",
		"keep_open": true, "action": func() -> void:
		for id: StringName in GameState.inventory.keys():
			if not ItemDB.is_keepsake(id):
				var n := GameState.item_count(id)
				if GameState.remove_item(id, n):
					GameState.receive_money(n * ItemDB.sell_price_of(id))
		open_sell(npc)})
	_menus().open_choice("잡화점 · 팔기", "가진 돈: %s · 재료는 시장가치의 절반에 팝니다." % GameState.money_text(), entries)


# --- 무기 공방 ---
# 무기는 칸마다 한 자루씩 든다(기획서 §11.5). 주운 무기는 가방(30칸)에 들어가고, 넘치는 무기는 공방 창고에 맡긴다.
# 창고는 모든 지역이 함께 쓴다. 가방 ↔ 창고는 여기서 옮긴다.
# 무기는 가게에서 팔지 않는다. 몬스터가 떨어뜨린 것을 줍거나(WeaponDrops) 대장간에서 재료로 만든다(Forge).
# 공방은 만들기·맡기기·팔기·강화를 한다.

## 대장장이가 들려주는 무기 출처(드롭 표 WeaponDrops·Goblin.WEAPONS와 맞춘다)
const WEAPON_SOURCES_TALK := "고블린은 쥐고 있던 걸 떨어뜨려. 척후병은 식칼, 도끼잡이는 손도끼, 사수는 파이프 산탄총이나 고철 기관단총, " \
	+ "투척병은 뼈창, 두목은 대도. 외눈 저격수는 볼트 소총이나 L-14를 쥐고 있고, 처음 잡으면 아끼던 「외눈의 L-14」도 내놓지. " \
	+ "짐승들 쪽은 탐사대 유품이야. 가시등 멧돼지 등에 박힌 탐사 도검, 늪 두꺼비가 삼킨 BF-9 권총, 동굴 거미 고치 속의 RE-2, " \
	+ "잿빛 늑대가 물어 간 반달 단검, 사마귀 낫 사이에 걸린 갈고리 단검. 늑대 우두머리 굴에선 BF-A3 소총, 바위등 돌격수한테선 벌목꾼 산탄총이 나와. " \
	+ "희귀한 놈들, 그러니까 연쇄살인범토끼·은갈기 늑대·황금뿔 돌격수는 저마다 이름 있는 무기를 지녔고, 늪턱 구렁은 「늪턱의 송곳」을 품고 있지. " \
	+ "아, 살인토끼가 가끔 피에 젖은 단검을 물고 있는데… 두 자루를 모으면 이상하게도 하나로 붙어 버린다더군. " \
	+ "구렁 너머 사막 세디아에선 독전갈이 갈고리 단검을, 선인장 거인이 몸에 박힌 손도끼를, 모래굴 벌레가 삼킨 BF-A3를 내놓는다지. " \
	+ "스핑크스는 「수수께끼의 눈」과 「모래왕의 발톱」을 지켰다고 하고. " \
	+ "…그리고 이건 믿거나 말거나인데, 살인토끼 수천 마리 중 한 마리가 무지개빛 장난감 망치를 물고 다닌대. 세상에서 제일 비싼 무기라더군."


## 선택 메뉴 한 줄: 이름(등급 색) · 분류 · 등급
static func item_label(it: WeaponItem) -> String:
	return "%s  ·  %s  ·  %s" % [it.display_name(), it.class_label(), it.rarity_name()]


## 무기 설명: 핵심 수치, 특성, 시장가치, 같은 칸에 든 무기와의 차이
static func item_detail(it: WeaponItem, compare_to: WeaponItem = null) -> String:
	var lines: Array[String] = [it.stat_line()]
	for pl in it.perk_lines():
		lines.append("◆ " + pl)
	lines.append("%s · 공방이 사 가는 값 %s" % [it.value_line(), Money.text(it.sell_value())])
	if compare_to and compare_to != it:
		lines.append("지금 든 무기: %s [%s] — %s" % [compare_to.display_name(), compare_to.rarity_name(), compare_to.stat_line()])
	return "\n".join(lines)


func open_warehouse(npc: TownNpc) -> void:
	var entries: Array = [{"header": true, "text": "들고 있는 무기"}]
	for s in [WeaponItem.Slot.PRIMARY, WeaponItem.Slot.SECONDARY, WeaponItem.Slot.MELEE]:
		var cur := GameState.equipped_item(s)
		if cur:
			entries.append({"text": "%s — %s" % [WeaponItem.SLOT_NAMES[s], item_label(cur)], "detail": item_detail(cur),
				"color": cur.color(), "enabled": false})
	entries.append({"header": true, "text": "창고 (%d/%d) — 누르면 가방으로 꺼낸다" % [GameState.warehouse.size(), GameState.WAREHOUSE_SIZE]})
	if GameState.warehouse.is_empty():
		entries.append({"text": "맡긴 무기가 없습니다.", "enabled": false})
	for i in GameState.warehouse.size():
		var it: WeaponItem = GameState.warehouse[i]
		var idx := i
		entries.append({"text": "%s  ·  %s" % [item_label(it), WeaponItem.SLOT_NAMES[it.slot()]],
			"detail": item_detail(it, GameState.equipped_item(it.slot())) + "\n누르면 가방으로 꺼냅니다(가방 %d/%d)." % [
				GameState.bag.size(), GameState.BAG_SIZE],
			"color": it.color(), "keep_open": true,
			"action": func() -> void:
				if GameState.take_from_warehouse(idx):
					Sfx.play_ui(&"pickup")
				else:
					game.hud.notify("가방이 가득 찼습니다.", GameEvents.NoticeKind.WARNING)
				open_warehouse(npc)})
	entries.append({"header": true, "text": "가방 (%d/%d) — 누르면 창고에 맡긴다" % [GameState.bag.size(), GameState.BAG_SIZE]})
	if GameState.bag.is_empty():
		entries.append({"text": "가방에 무기가 없습니다.", "enabled": false})
	for i in GameState.bag.size():
		var it: WeaponItem = GameState.bag[i]
		var idx := i
		entries.append({"text": "%s  ·  %s" % [item_label(it), WeaponItem.SLOT_NAMES[it.slot()]],
			"detail": item_detail(it, GameState.equipped_item(it.slot())) + "\n누르면 창고에 맡깁니다.",
			"color": it.color(), "keep_open": true, "enabled": not GameState.warehouse_full(),
			"action": func() -> void:
				if GameState.bag_to_warehouse(idx):
					Sfx.play_ui(&"pickup")
				open_warehouse(npc)})
	_menus().open_choice("무기 공방 · 창고",
		"주운 무기는 가방에 들어갑니다. 넘치는 무기는 여기 맡기고, 창고는 모든 거점·지역이 함께 씁니다. 바꿔 들기는 공명 장치(Tab) → 가방.",
		entries)


func open_sell_weapons(npc: TownNpc) -> void:
	var entries: Array = []
	for pair in [["가방", GameState.bag], ["창고", GameState.warehouse]]:
		var list: Array[WeaponItem] = pair[1]
		if list.is_empty():
			continue
		entries.append({"header": true, "text": String(pair[0])})
		var in_bag: bool = pair[0] == "가방"
		for i in list.size():
			var it: WeaponItem = list[i]
			var idx := i
			var value := it.sell_value()
			entries.append({"text": "%s  ·  %s" % [item_label(it), Money.text(value)], "detail": item_detail(it) + "\n누르면 팝니다.",
				"color": it.color(), "keep_open": true,
				"action": func() -> void:
					var sold := GameState.take_from_bag(idx) if in_bag else GameState.remove_from_warehouse(idx)
					if sold:
						GameState.receive_money(value)
						Sfx.play_ui(&"pickup")
					open_sell_weapons(npc)})
	if entries.is_empty():
		_menus().open_choice("무기 공방 · 팔기", "가방이나 창고에 있는 무기만 팔 수 있습니다. 들고 있는 무기는 가방에서 다른 무기로 바꿔 든 뒤 파세요.", [])
		return
	_menus().open_choice("무기 공방 · 팔기", "가진 돈: %s. 공방은 시장가치의 절반에 사 가고, 강화에 쓴 은화도 절반을 더 쳐 줍니다."
		% GameState.money_text(), entries)


func upgrade_cost(it: WeaponItem) -> Dictionary:
	if it == null or it.upgrade >= GameState.MAX_UPGRADE:
		return {}
	var lv := it.upgrade
	var items: Dictionary = (UPGRADE_GUN_ITEMS if it.is_gun() else UPGRADE_MELEE_ITEMS)[lv]
	return {"silver": UPGRADE_SILVER[lv], "items": items}


static func can_afford(cost: Dictionary) -> bool:
	if cost.is_empty() or GameState.silver < int(cost.silver):
		return false
	for item in cost.items:
		if GameState.item_count(item) < int(cost.items[item]):
			return false
	return true


## 칸에 든 무기를 한 단계 벼린다.
func apply_upgrade(slot: int) -> bool:
	var it := GameState.equipped_item(slot)
	var cost := upgrade_cost(it)
	if not can_afford(cost):
		return false
	GameState.spend_silver(int(cost.silver))
	for item in cost.items:
		GameState.remove_item(item, int(cost.items[item]))
	GameState.set_upgrade(slot, it.upgrade + 1)
	return true


func open_upgrade(npc: TownNpc) -> void:
	var entries: Array = []
	for s in [WeaponItem.Slot.PRIMARY, WeaponItem.Slot.SECONDARY, WeaponItem.Slot.MELEE]:
		var it := GameState.equipped_item(s)
		if it == null:
			continue
		var cost := upgrade_cost(it)
		if cost.is_empty():
			entries.append({"text": "%s (최대)" % it.display_name(), "color": it.color(), "enabled": false})
			continue
		var need: Array[String] = [Money.text(int(cost.silver))]
		for item in cost.items:
			need.append("%s %d (가진 %d)" % [ItemDB.name_of(item), int(cost.items[item]), GameState.item_count(item)])
		var slot: int = s
		entries.append({"text": "%s  →  +%d  (피해 +8%%)" % [it.display_name(), it.upgrade + 1],
			"detail": "필요: " + ", ".join(need), "color": it.color(), "enabled": can_afford(cost), "keep_open": true,
			"action": func() -> void:
				if apply_upgrade(slot):
					Sfx.play_ui(&"unlock")
					GameEvents.notify("%s 강화" % GameState.equipped_item(slot).display_name(), GameEvents.NoticeKind.UNLOCK)
				open_upgrade(npc)})
	_menus().open_choice("무기 공방 · 강화", "들고 있는 무기를 벼립니다. 단계마다 피해가 8%씩 오릅니다(최대 +3).", entries)


# --- 다른 지역 마을의 대장간 ---

func _village_smith(npc: TownNpc) -> void:
	var entries: Array = [
		{"text": "무기를 만든다 (대장간)", "detail": FORGE_ENTRY_DETAIL, "keep_open": true, "action": func() -> void: open_forge(npc)},
		{"text": "무기를 강화한다", "keep_open": true, "action": func() -> void: open_upgrade(npc)},
		{"text": "무기를 판다", "detail": "가방에 넣었거나 창고에 맡긴 무기를 팝니다.", "keep_open": true,
			"action": func() -> void: open_sell_weapons(npc)},
	]
	_say(npc, "여기까지 오느라 고생했군. 이 땅 짐승들한테서 나온 재료를 가져와. 이 동네 무기 가운데 하나로 두드려 주지. 뭐가 나올지는 나도 몰라! " \
		+ "희귀한 재료일수록 좋은 무기가 나와. 창고는 퍼시 공방에 있으니 넘치는 무기는 거기 맡기고.", entries)


# --- 대장간 제작(Forge) ---
# 무기는 고르지 않는다(사장님 결정): 재료를 넣고 「만들기!」를 누르면 그 대장간 무기 가운데 하나가 무작위로 나온다.
# 가진 재료를 넣으면 나올 등급의 확률이 바로 보인다. 「만들기」를 누르면 재료가 없어지고 무기가 가방에 들어간다.
# 보스 핵·희귀 전리품은 목록 아래쪽에 따로 두고, 넣기 전에 한 번 더 묻는다(실수로 넣지 않게).

## 대장장이 대화의 "무기를 만든다" 설명
const FORGE_ENTRY_DETAIL := "가진 재료를 넣으면 이 대장간 무기 가운데 하나가 무작위로 나와요. 희귀한 재료일수록 좋은 등급이 잘 나와요."


## 대장간 화면: 나올 등급 확률, 만들기, 넣은 재료, 가진 재료(보통 → 아껴 둔 재료), 나올 수 있는 무기 목록
func open_forge(npc: TownNpc) -> void:
	var region := Forge.forge_region(npc.region)
	var pool := Forge.weapons_for(region)
	if region != _forge_region:
		_forge_region = region
		forge_materials = {}
	_trim_forge_materials()
	var odds := Forge.odds(region, forge_materials)
	var score := Forge.score_of(forge_materials)
	var need := Forge.need_score(region)
	var reason := Forge.block_reason(region, forge_materials, GameState.inventory, GameState.bag_full())
	var w := Forge.tier_values(region)
	var entries: Array = [{"header": true, "text": "나올 등급 (점수 %s / 필요 %s)" % [_grouped(score), _grouped(need)]}]
	var any := false
	for t in odds.size():
		var high := t > Forge.MAX_TIER
		if odds[t] <= 0.0 or (not high and odds[t] < Forge.SHOWN_MIN):
			continue
		any = true
		var rare := Forge.one_in_text(odds[t]) if high else ""
		entries.append({"text": "%s  %s%s   ·  시장가치 약 %s" % [ItemRarity.tier_name(t), Forge.percent_text(odds[t]),
				"  (%s)" % rare if rare != "" else "", Money.short_text(int(round(w[t])))],
			"detail": _tier_note(t), "color": ItemRarity.tier_color(t), "enabled": false})
	if not any:
		entries.append({"text": "아직 만들 수 없어요: %s" % reason, "enabled": false})
	elif Forge.is_saturated(region, forge_materials):
		var full := "점수가 넘쳐요! 더 희귀한 재료를 넣어야 더 높은 등급이 나와요."
		if Forge.tier_cap(forge_materials) >= Forge.MAX_TIER:
			full = "전설까지 꽉 찼어요! 이제는 보스 핵만 더 높은 등급(신화~슈퍼) 확률을 올려요(%d개까지)." % Forge.CORE_MAX_COUNT
		entries.append({"text": full, "enabled": false, "color": Color(1.0, 0.85, 0.45)})
	entries.append({"text": "만들기!  (재료 %d개를 넣는다)" % Forge.piece_count(forge_materials),
		"detail": reason if reason != "" else "넣은 재료는 모두 없어지고, %d가지 무기 가운데 하나가 나와 가방에 들어가요(가방 %d/%d)." % [
			pool.size(), GameState.bag.size(), GameState.BAG_SIZE],
		"enabled": reason == "", "keep_open": true, "action": func() -> void: _do_forge(npc)})
	entries.append({"header": true, "text": "넣은 재료 — 누르면 하나 뺀다 (Shift: 모두)"})
	if forge_materials.is_empty():
		entries.append({"text": "아직 넣은 재료가 없어요. 아래 가진 재료를 눌러 넣어요.", "enabled": false})
	for id: StringName in forge_materials:
		var mid := id
		entries.append({"text": "빼기:  %s ×%d  ·  %s  ·  점수 %s" % [ItemDB.name_of(id), int(forge_materials[id]), ItemDB.tier_name_of(id),
				_grouped(Forge.piece_score(id) * int(forge_materials[id]))],
			"detail": "누르면 하나 뺍니다. Shift를 누른 채 누르면 모두 뺍니다.",
			"color": ItemDB.tier_color_of(id), "keep_open": true, "action": func() -> void:
				remove_forge_material(mid, int(forge_materials.get(mid, 0)) if Input.is_key_pressed(KEY_SHIFT) else 1)
				open_forge(npc)})
	if not forge_materials.is_empty():
		entries.append({"text": "모두 뺀다", "keep_open": true, "action": func() -> void:
			forge_materials = {}
			open_forge(npc)})
	entries.append({"header": true, "text": "가진 재료 — 누르면 하나 넣는다 (Shift: 넣을 수 있는 만큼)"})
	var normal := _forge_materials_list(false)
	for id in normal:
		var mid := id
		var left := GameState.item_count(id) - int(forge_materials.get(id, 0))
		var helps := Forge.helps(region, forge_materials, id)
		entries.append({"text": "넣기:  %s  ·  남은 %d개  ·  %s  ·  하나에 점수 %s" % [ItemDB.name_of(id), left, ItemDB.tier_name_of(id),
				_grouped(Forge.piece_score(id))],
			"detail": ("%s\n누르면 하나 넣습니다. Shift를 누른 채 누르면 넣을 수 있는 만큼 모두 넣습니다." % ItemDB.value_line(id)) if helps
				else "점수가 넘쳐서 이 재료는 더 넣어도 좋아지지 않아요. 더 희귀한 재료를 넣어 보세요.",
			"color": ItemDB.tier_color_of(id), "enabled": left > 0 and helps, "keep_open": true, "action": func() -> void:
				add_forge_material(mid, GameState.item_count(mid) if Input.is_key_pressed(KEY_SHIFT) else 1)
				open_forge(npc)})
	var precious := _forge_materials_list(true)
	if normal.is_empty() and precious.is_empty():
		entries.append({"text": "재료가 없어요. 몬스터를 쓰러뜨리면 재료가 떨어져요.", "enabled": false})
	elif normal.is_empty():
		entries.append({"text": "보통 재료가 없어요. 몬스터를 쓰러뜨리면 재료가 떨어져요.", "enabled": false})
	if not precious.is_empty():
		entries.append({"header": true, "text": "아껴 둔 재료 (보스 핵·희귀 전리품) — 넣기 전에 한 번 더 물어봐요"})
		for id in precious:
			var mid := id
			var left := GameState.item_count(id) - int(forge_materials.get(id, 0))
			var helps := Forge.helps(region, forge_materials, id)
			var core := ItemDB.is_core(id)
			var note := "보스 핵: 넣으면 아주 드물게 신화~슈퍼 등급이 나와요." if core else "희귀한 몬스터를 쓰러뜨린 증표예요."
			entries.append({"text": "넣기(한 번 더 물어봐요):  %s  ·  남은 %d개  ·  %s  ·  하나에 점수 %s" % [ItemDB.name_of(id), left,
					ItemDB.tier_name_of(id), _grouped(Forge.piece_score(id))],
				"detail": ("%s\n%s 누르면 정말 넣을지 한 번 더 물어봐요." % [ItemDB.value_line(id), note]) if helps
					else "더 넣어도 좋아지지 않아요(보스 핵은 %d개까지 쳐 줘요)." % Forge.CORE_MAX_COUNT,
				"color": ItemDB.tier_color_of(id), "enabled": left > 0 and helps, "keep_open": true, "action": func() -> void:
					_confirm_precious(npc, mid)})
	entries.append({"header": true, "text": "나올 수 있는 무기 %d가지 — 이 가운데 하나가 무작위로 나와요" % pool.size()})
	for base in pool:
		var it := WeaponItem.create(base)
		entries.append({"text": "%s  ·  %s  ·  %s" % [it.base_name(), it.class_label(), WeaponItem.SLOT_NAMES[it.slot()]],
			"detail": "%s\n일반 %s · 전설 %s" % [it.stat_line(), Money.short_text(Forge.tier_value(base, ItemRarity.Tier.STANDARD)),
				Money.short_text(Forge.tier_value(base, Forge.MAX_TIER))],
			"enabled": false})
	_menus().open_choice("대장간 · 무기 만들기",
		("재료를 넣고 「만들기!」를 누르면 이 대장간 무기 %d가지 가운데 하나가 나와요. 어떤 무기가 나올지는 몰라요! " \
			+ "희귀한 재료일수록 좋은 등급이 잘 나와요(보통은 전설까지, 보스 핵을 넣으면 아주 드물게 슈퍼까지).\n나올 등급: %s")
			% [pool.size(), Forge.odds_text(odds) if any else "—"],
		entries)


## 보스 핵·희귀 전리품을 넣기 전에 한 번 더 묻는다.
func _confirm_precious(npc: TownNpc, id: StringName) -> void:
	var core := ItemDB.is_core(id)
	var text := "「%s」은(는) %s 다시 구하기 어려운 귀한 재료예요.\n「만들기!」를 누르면 없어져요(그 전에는 다시 뺄 수 있어요). 정말 넣을까요?" % [
		ItemDB.name_of(id), "보스를 쓰러뜨려야 얻는 보스 핵이에요." if core else "희귀한 몬스터를 쓰러뜨린 증표예요."]
	if core:
		var one := {id: 1}
		var p := Forge.core_odds(_forge_region, one)
		text += "\n(이 핵 하나만 넣으면: 신화 %s · 유니크 %s · 울트라 %s · 슈퍼 %s)" % [Forge.percent_text(p[ItemRarity.Tier.MYTHIC]),
			Forge.percent_text(p[ItemRarity.Tier.UNIQUE]), Forge.percent_text(p[ItemRarity.Tier.ULTRA]),
			Forge.percent_text(p[ItemRarity.Tier.SUPER])]
	_menus().open_choice("대장간 · 정말 넣을까요?", text, [
		{"text": "네, 하나 넣을게요", "color": ItemDB.tier_color_of(id), "keep_open": true, "action": func() -> void:
			add_forge_material(id, 1)
			open_forge(npc)},
		{"text": "아니요, 안 넣을래요", "keep_open": true, "action": func() -> void: open_forge(npc)},
	])


## 대장간에 재료를 넣는다(가진 만큼, 점수가 넘치면 그만 넣는다). 넣은 개수를 돌려준다.
## 대장간 화면을 연 지역(_forge_region)의 확률로 따진다.
func add_forge_material(id: StringName, count: int = 1) -> int:
	if _forge_region == &"" or not Forge.is_material(id):
		return 0
	var added := 0
	while added < count:
		var have := GameState.item_count(id) - int(forge_materials.get(id, 0))
		if have <= 0 or not Forge.helps(_forge_region, forge_materials, id):
			break
		forge_materials[id] = int(forge_materials.get(id, 0)) + 1
		added += 1
	return added


## 넣은 재료를 뺀다.
func remove_forge_material(id: StringName, count: int = 1) -> void:
	var n := int(forge_materials.get(id, 0)) - maxi(count, 0)
	if n <= 0:
		forge_materials.erase(id)
	else:
		forge_materials[id] = n


## 넣어 둔 재료가 가진 것보다 많으면(그새 팔았으면) 줄인다.
func _trim_forge_materials() -> void:
	for id: StringName in forge_materials.keys():
		var n := mini(int(forge_materials[id]), GameState.item_count(id))
		if n <= 0 or not Forge.is_material(id):
			forge_materials.erase(id)
		else:
			forge_materials[id] = n


## 가진 재료: 등급이 높은 것부터, 같은 등급은 이름 순. precious가 true면 아껴 둘 재료(보스 핵·희귀 전리품)만,
## false면 그 밖의 재료만(아껴 둘 재료는 목록 아래쪽에 따로 두어 실수로 넣지 않게 한다).
func _forge_materials_list(precious: bool) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in GameState.inventory:
		if Forge.is_material(id) and Forge.is_precious(id) == precious:
			out.append(id)
	out.sort_custom(func(a: StringName, b: StringName) -> bool:
		if ItemDB.tier_of(a) != ItemDB.tier_of(b):
			return ItemDB.tier_of(a) > ItemDB.tier_of(b)
		return ItemDB.name_of(a) < ItemDB.name_of(b))
	return out


func _do_forge(npc: TownNpc) -> void:
	var region := Forge.forge_region(npc.region)
	var it := GameState.forge(region, forge_materials)
	if it == null:
		game.hud.notify(Forge.block_reason(region, forge_materials, GameState.inventory, GameState.bag_full()),
			GameEvents.NoticeKind.WARNING)
		open_forge(npc)
		return
	forge_materials = {}
	Sfx.play_ui(&"unlock")
	GameEvents.announce("무기 제작 · %s" % it.display_name(), "%s 등급 · 가방에 들어갔다" % it.rarity_name(),
		GameEvents.AnnounceKind.DISCOVERY)
	game.request_autosave()
	var cheer := "와아! 아주 드문 %s 등급이에요!\n" % it.rarity_name() if it.rarity > Forge.MAX_TIER else ""
	_menus().open_choice("대장간 · 완성!", "%s땅! 땅! 땅! … %s이(가) 나왔어요! 가방에 넣었어요(가방 %d/%d)." % [
			cheer, it.display_name(), GameState.bag.size(), GameState.BAG_SIZE], [
		{"text": item_label(it), "detail": item_detail(it, GameState.equipped_item(it.slot())), "color": it.color(), "enabled": false},
		{"text": "하나 더 만든다", "keep_open": true, "action": func() -> void: open_forge(npc)},
		{"text": "바꿔 들기: 공명 장치(Tab) → 가방", "enabled": false},
	])


static func _tier_note(tier: int) -> String:
	match tier:
		ItemRarity.Tier.STANDARD:
			return "특성이 없는 기본 무기"
		ItemRarity.Tier.IMPROVED:
			return "작은 특성 1개"
		ItemRarity.Tier.RARE:
			return "특성 2개"
		ItemRarity.Tier.EPIC:
			return "특성 3개(특수 작동 포함)"
		ItemRarity.Tier.LEGENDARY:
			return "고유 특성이 붙는 전설 무기"
		ItemRarity.Tier.MYTHIC:
			return "보스 핵을 넣어야 나와요. 특성 3개(고유 특성이 있는 무기는 하나 더)"
		ItemRarity.Tier.UNIQUE:
			return "보스 핵을 넣어야 나와요. 특성 4개(고유 특성이 있는 무기는 하나 더)"
		ItemRarity.Tier.ULTRA:
			return "보스 핵을 넣어야 나와요. 특성 5개(고유 특성이 있는 무기는 하나 더)"
		ItemRarity.Tier.SUPER:
			return "보스 핵을 넣어야 나와요. 특성 최대 6개(고유 특성이 있는 무기는 하나 더). 대장간에서 나오는 가장 높은 등급"
	return ""


static func _grouped(n: int) -> String:
	return Money.grouped(n)


# --- 금전점(화폐 바꾸기, 수수료 없음) ---

func _changer(npc: TownNpc) -> void:
	var entries: Array = [
		{"text": "돈을 바꾼다", "detail": "은화 ↔ 금화 ↔ 플레탄화 ↔ 다이화. 수수료는 없습니다.", "keep_open": true,
			"action": func() -> void: open_changer(npc)},
		{"text": "돈에 대해 묻는다", "keep_open": true, "action": func() -> void:
			_say(npc, "은화 100개는 금화 1개, 금화 10개는 플레탄화 1개, 플레탄화 10개는 다이화 1개야. " \
				+ "물건값을 낼 때는 지갑에서 알아서 모아 내고 거스름돈도 받으니까 꼭 바꿀 필요는 없어. " \
				+ "그래도 은화가 잔뜩 쌓이면 무겁잖아? 그럴 땐 여기 와서 큰 돈으로 바꿔. 잔돈으로도 바꿔 주고, 수수료는 안 받아!", [])},
	]
	_say(npc, "어서 와! 돈 바꾸러 왔니? 지금 가진 돈은 %s야." % GameState.money_text(), entries)


func open_changer(npc: TownNpc) -> void:
	var w := GameState.wallet
	var entries: Array = [{"header": true, "text": "지갑"}]
	for unit in Money.UNIT_COUNT:
		entries.append({"text": "%s  %s개" % [Money.unit_name(unit), _grouped(w.count(unit))], "color": Money.UNIT_COLORS[unit],
			"enabled": false})
	entries.append({"header": true, "text": "큰 돈으로 바꾸기"})
	for unit: int in [Money.SILVER_UNIT, Money.GOLD_UNIT, Money.PLETAN_UNIT]:
		var u := unit
		var ratio := Money.up_ratio(unit)
		entries.append({"text": "%s %d개  →  %s 1개" % [Money.unit_name(unit), ratio, Money.unit_name(unit - 1)],
			"detail": "%s이(가) %d개 있어야 해요(지금 %s개)." % [Money.unit_name(unit), ratio, _grouped(w.count(unit))],
			"color": Money.UNIT_COLORS[unit - 1], "enabled": w.can_exchange_up(unit), "keep_open": true,
			"action": func() -> void:
				if GameState.exchange_up(u):
					Sfx.play_ui(&"pickup")
				open_changer(npc)})
	entries.append({"text": "모두 큰 돈으로 정리한다", "detail": "합은 그대로 두고, 가장 적은 개수의 돈으로 바꿉니다.",
		"enabled": w.coins != Money.split(w.total()), "keep_open": true, "action": func() -> void:
			if GameState.tidy_money():
				Sfx.play_ui(&"pickup")
			open_changer(npc)})
	entries.append({"header": true, "text": "작은 돈으로 바꾸기"})
	for unit: int in [Money.DAI_UNIT, Money.PLETAN_UNIT, Money.GOLD_UNIT]:
		var u := unit
		var ratio := Money.up_ratio(unit + 1)
		entries.append({"text": "%s 1개  →  %s %d개" % [Money.unit_name(unit), Money.unit_name(unit + 1), ratio],
			"detail": "%s이(가) 1개 있어야 해요(지금 %s개)." % [Money.unit_name(unit), _grouped(w.count(unit))],
			"color": Money.UNIT_COLORS[unit + 1], "enabled": w.can_exchange_down(unit), "keep_open": true,
			"action": func() -> void:
				if GameState.exchange_down(u):
					Sfx.play_ui(&"pickup")
				open_changer(npc)})
	_menus().open_choice("금전점 · 돈 바꾸기", "가진 돈: %s\n모두 합치면 은화 %s (%s). 바꿀 때 수수료는 없어요." % [
			GameState.money_text(), _grouped(w.total()), Money.won_text(w.total())], entries)
