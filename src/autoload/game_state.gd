extends Node
## 한 번의 플레이 동안 유지되는 진행 상태: 성장(레벨·능력치), 도감·분석도, 스킬 해금과 장착, 장비 선택,
## 발견한 지역.

signal skills_changed
signal loadout_changed
signal inventory_changed
## 의뢰 상태가 바뀌었다(QuestLog가 새로 만들어져도 이 신호는 그대로 이어진다)
signal quests_changed
## 지도에 새 칸이 드러났다
signal map_revealed
## 칭호·보스 기록이 바뀌었다
signal exploration_changed
## 무기가 가방에 들어왔다(줍기·창고에서 꺼내기 등 어느 길이든 _bag_in 한 곳에서 낸다).
## 식시티의 고추장 무기가 들어오면 바닥이 꺼진다(Game → GochuGhostFall).
signal weapon_bagged(item: WeaponItem)

## 게임 이름(사장님 결정: 「Percy Frontier」에서 바꿈)과 영어 철자. project.godot의 config/name도 같은 이름이다.
## 저장 위치(user://)는 예전 이름의 폴더 그대로다(project.godot의 custom_user_dir_name: 예전 저장이 그대로 보이게).
const GAME_NAME := "퍼스트 라이팅"
const GAME_NAME_EN := "First Lighting"

## 공명 장치 기본 기록에 들어 있는 시작 스킬
const STARTER_SKILL := &"frost_pulse"
## 스킬 「패리」(사장님 결정): 공명 50. 처음부터 가지고 슬롯 2(키 5)에 들어 있다. 예전 저장을 열어도 생긴다.
const PARRY_SKILL := &"parry"
## 치유 스킬(사장님 결정: 「봉합」을 없애고 넣음). 모든 캐릭터가 처음부터 가지고, 따로 된 키 8 칸에서 쓴다.
## 진화 단계마다 이름이 바뀐다: 재생 → 회복 → 부활 → 완전회복(SkillEvolution.HEAL_STAGES). 예전 저장을 열어도 생긴다.
const HEAL_SKILL := &"healing"
## 처음부터 가진 기본 기록 스킬(분석으로 배우지 않는다)
const BASE_SKILLS: Array[StringName] = [STARTER_SKILL, PARRY_SKILL, HEAL_SKILL]
const SKILL_SLOT_COUNT := 4

var bestiary: Bestiary
var progress: PlayerProgress
## 발견한 지역 id(처음 들어가면 경험치와 알림)
var discovered_areas: Array[StringName] = []
var unlocked_skills: Array[StringName] = []
## 장착 슬롯(키 4~7). 빈 슬롯은 &""
var skill_slots: Array[StringName] = []
## 스킬 진화 단계(사장님 결정: 스킬을 쓸 때마다 굴려 0→3, SkillEvolution)
var skill_evolution := SkillEvolution.new()
## 든 무기(기획서 §9.1·§11.5): WeaponItem.Slot → WeaponItem. 칸마다 한 자루씩만 든다.
var equipped: Dictionary = {}
## 가방(인벤토리, VRMMO식 아이템 상자): 주운 무기가 들어간다. 어디서든 공명 장치(Tab)로 꺼내 들거나 버린다.
var bag: Array[WeaponItem] = []
## 퍼시 창고(§11.5, 지역 간 공유): 가방에 넘치는 무기를 맡겨 둔다.
var warehouse: Array[WeaponItem] = []
## 칸별 기본 무기 id(읽기 전용)
var primary_weapon: StringName:
	get:
		return _base_of(WeaponItem.Slot.PRIMARY)
var secondary_weapon: StringName:
	get:
		return _base_of(WeaponItem.Slot.SECONDARY)
var melee_weapon: StringName:
	get:
		return _base_of(WeaponItem.Slot.MELEE)
## 캐릭터 외형(HumanoidModel 사전)
var appearance: Dictionary = {}
## 누적 플레이 시간(초)
var play_time: float = 0.0
## 재료·의뢰 물품 보관함(아이템 id → 개수)
var inventory: Dictionary = {}
## 지갑: 은화·금화·플레탄화·다이화를 따로 센다(금전점에서 서로 바꾼다, Wallet).
## 은화 100 = 금화 1, 금화 10 = 플레탄화 1, 플레탄화 10 = 다이화 1. 값을 치를 때는 알아서 모아 내고 거슬러 받는다.
var wallet := Wallet.new()
## 가진 돈을 모두 은화로 센 값(값 비교용). 정하면 큰 돈부터 채운다(시험·예전 저장).
var silver: int:
	get:
		return wallet.total()
	set(value):
		wallet.set_total(value)
		inventory_changed.emit()
## 의뢰 진행
var quests: QuestLog
## 지금 있는 지역(RegionDB). 지역마다 지도가 따로 있다.
var current_region: StringName = RegionDB.PERCY
## 가 본 지역(처음 들어가면 큰 알림과 경험치)
var regions_visited: Array[StringName] = []
## 지금 지역의 지도에 드러난 칸(기획서 §13.3: 방문한 지형을 기록한다). MAP_CELLS×MAP_CELLS, 1이면 드러남.
var map_cells := PackedByteArray()
## 다른 지역의 지도 칸: 지역 id → PackedByteArray(지금 지역의 칸은 map_cells에 있다)
var _region_maps: Dictionary = {}
## 얻은 칭호(보스 처치 등)
var titles: Array[StringName] = []
## 보스 기록(기획서 §20.1 "보스 처치 기록"): id → {"seen", "defeated", "attempts", "loot"}
## loot: 처음 쓰러뜨릴 때 떨어뜨린 이름 있는 무기를 아직 줍지 않았다(다시 들어오면 그 자리에 다시 놓인다).
var bosses: Dictionary = {}
## 다 쓰러져 다시 생기기를 기다리는 야외 무리: "지역:무리 경로" → 다 쓰러진 시각(play_time).
## 지역을 떠났다 오거나 저장을 불러와도 이어진다(EncounterGroup). 휴식하면 모두 지운다.
var wiped_groups: Dictionary = {}
## 조작 튜토리얼 상태(TutorialFlow.PENDING·DONE·SKIPPED). 새 캐릭터만 PENDING으로 시작한다.
## 튜토리얼이 생기기 전의 옛 저장과 캐릭터 없는 시험 세션은 DONE이라 나오지 않는다.
var tutorial: StringName = TutorialFlow.DONE
## 튜토리얼 도중에 저장했으면 이어 할 단계
var tutorial_step: int = 0
## 이야기 진행 표시(본 연출 등): id → true. 저장에 남는다(예: 식시티 유령 연출 GochuGhostFall.FLAG).
var story_flags: Dictionary = {}

## 지도 칸: 8m 칸 180×180(1,440m). 가장 넓은 지역(퍼시 외곽권)을 덮고, 작은 지역은 가운데만 쓴다.
const MAP_CELLS := 180
const MAP_CELL_SIZE := 8.0
const MAP_HALF := MAP_CELLS * MAP_CELL_SIZE * 0.5
## 0.5까지의 저장(작은 지도)의 지도 칸: 8m 칸 64×64(512m)
const LEGACY_MAP_CELLS := 64


func _ready() -> void:
	reset_session()
	# 창 제목: 한글 이름과 영어 철자를 함께(config/name만으로는 한글 이름만 보인다)
	get_tree().root.title = window_title()


## 창 제목 「퍼스트 라이팅 (First Lighting)」
static func window_title() -> String:
	return "%s (%s)" % [GAME_NAME, GAME_NAME_EN]


func _exit_tree() -> void:
	# 정적 캐시에 든 생물 메시·재질은 렌더링 서버가 내려가기 전에 놓아야 종료가 멈추지 않는다.
	SpeciesModels.clear_cache()
	TerrainTextures.clear_cache()
	FoliageTextures.clear_cache()
	TreeKit.clear_cache()
	FieldScatter.clear_cache()
	WorldCache.clear_memory()
	MeshKit.clear_cache()
	GearTextures.clear_cache()
	HandModel.clear_cache()
	ViewmodelFactory.clear_cache()
	SkillZone.clear_cache()
	SilverLoot.clear_cache()
	LootMesh.clear_cache()


func reset_session() -> void:
	progress = PlayerProgress.new()
	progress.leveled_up.connect(_on_leveled_up)
	discovered_areas = []
	bestiary = Bestiary.new()
	bestiary.skill_unlocked.connect(_on_skill_unlocked)
	bestiary.analysis_changed.connect(_on_analysis_changed)
	bestiary.entry_discovered.connect(_on_entry_discovered)
	unlocked_skills = BASE_SKILLS.duplicate()
	skill_slots = [STARTER_SKILL, PARRY_SKILL, &"", &""]
	skill_evolution = SkillEvolution.new()
	skill_evolution.stage_raised.connect(_on_skill_evolved)
	equipped = {
		WeaponItem.Slot.PRIMARY: WeaponItem.create(&"rifle_bfa3"),
		WeaponItem.Slot.SECONDARY: WeaponItem.create(&"pistol_bf9"),
		WeaponItem.Slot.MELEE: WeaponItem.create(&"sword_survey"),
	}
	warehouse = []
	bag = []
	appearance = HumanoidModel.default_appearance()
	play_time = 0.0
	inventory = {}
	wallet = Wallet.new()
	quests = QuestLog.new()
	quests.item_counter = item_count
	quests.completed.connect(_on_quest_completed)
	quests.changed.connect(quests_changed.emit)
	current_region = RegionDB.PERCY
	regions_visited = []
	map_cells = _blank_map()
	_region_maps = {}
	titles = []
	bosses = {}
	wiped_groups = {}
	tutorial = TutorialFlow.DONE
	tutorial_step = 0
	story_flags = {}
	quests.boss_counter = func(boss_id: StringName) -> int: return 1 if boss_defeated(boss_id) else 0
	skills_changed.emit()
	loadout_changed.emit()
	inventory_changed.emit()
	quests_changed.emit()
	map_revealed.emit()
	exploration_changed.emit()


## 새 캐릭터로 시작한다(캐릭터 생성 결과).
func start_new_character(config: Dictionary) -> void:
	reset_session()
	progress.character_name = String(config.get("name", "탐사자"))
	progress.set_origin(StringName(config.get("origin", "")))
	appearance = HumanoidModel.default_appearance()
	appearance.merge(config.get("appearance", {}), true)
	# 새 캐릭터는 처음 한 번 조작 튜토리얼을 한다(사장님 결정).
	tutorial = TutorialFlow.PENDING
	tutorial_step = 0
	# 근접 탐사자는 쌍검을 들고 시작한다(다른 무기는 퍼시 공방에서 바꾼다).
	if progress.origin == &"blade":
		var sword := equip_item(WeaponItem.create(&"twin_moon"))
		if sword:
			warehouse.append(sword)


# --- 저장(기획서 §20.1) ---

func to_dict() -> Dictionary:
	var unlocked: Array[String] = []
	for s in unlocked_skills:
		unlocked.append(String(s))
	var slots: Array[String] = []
	for s in skill_slots:
		slots.append(String(s))
	var areas: Array[String] = []
	for a in discovered_areas:
		areas.append(String(a))
	return {
		"progress": progress.to_dict(),
		"appearance": appearance.duplicate(),
		"bestiary": bestiary.to_dict(),
		"unlocked_skills": unlocked,
		"skill_slots": slots,
		"skill_evolution": skill_evolution.to_dict(),
		"equipped": _equipped_dict(),
		"warehouse": warehouse.map(func(it: WeaponItem) -> Dictionary: return it.to_dict()),
		"bag": bag.map(func(it: WeaponItem) -> Dictionary: return it.to_dict()),
		"areas": areas,
		"play_time": play_time,
		"inventory": _string_keys(inventory),
		# 화폐별 개수(큰 단위부터 [다이화, 플레탄화, 금화, 은화]). silver는 모두 은화로 센 값(예전 판이 읽는다).
		"wallet": wallet.to_array(),
		"silver": silver,
		"economy": Money.ECONOMY_VERSION,
		"quests": quests.to_dict(),
		"map": _pack_bits(map_of(RegionDB.PERCY)),
		"maps": _other_maps_dict(),
		"map_grid": MAP_CELLS,
		"regions": regions_visited.map(func(x: StringName) -> String: return String(x)),
		"titles": titles.map(func(x: StringName) -> String: return String(x)),
		"bosses": _string_keys(bosses),
		"wiped_groups": _wiped_dict(),
		"tutorial": String(tutorial),
		"tutorial_step": tutorial_step,
		"story": story_flags.keys().map(func(x: Variant) -> String: return String(x)),
	}


## 0/1 배열을 비트로 묶어 base64 문자열로 만든다.
static func _pack_bits(cells: PackedByteArray) -> String:
	var packed := PackedByteArray()
	packed.resize((cells.size() + 7) >> 3)
	for i in cells.size():
		if cells[i] != 0:
			packed[i >> 3] |= 1 << (i & 7)
	return Marshalls.raw_to_base64(packed)


static func _unpack_bits(text: String, count: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(count)
	var packed := Marshalls.base64_to_raw(text) if text != "" else PackedByteArray()
	for i in mini(count, packed.size() * 8):
		out[i] = (packed[i >> 3] >> (i & 7)) & 1
	return out


static func _string_keys(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[String(k)] = d[k]
	return out


func from_dict(d: Dictionary) -> void:
	reset_session()
	progress.from_dict(d.get("progress", {}))
	appearance.merge(d.get("appearance", {}), true)
	bestiary.from_dict(d.get("bestiary", {}))
	unlocked_skills = BASE_SKILLS.duplicate()
	var knew_parry := false
	for s in d.get("unlocked_skills", []):
		var id := StringName(s)
		knew_parry = knew_parry or id == PARRY_SKILL
		if GameDB.skill(id) and not unlocked_skills.has(id):
			unlocked_skills.append(id)
	var slots: Array = d.get("skill_slots", [])
	for i in SKILL_SLOT_COUNT:
		var id := StringName(slots[i]) if i < slots.size() else &""
		skill_slots[i] = id if (id == &"" or unlocked_skills.has(id)) else &""
	# 패리 스킬이 생기기 전의 저장: 패리를 첫 빈 슬롯에 넣는다(빈 슬롯이 없으면 해금만 되고 공명 장치 → 스킬에서 넣는다).
	# 패리를 이미 알던 저장에서 플레이어가 슬롯에서 뺐다면 그대로 둔다.
	if not knew_parry and not skill_slots.has(PARRY_SKILL):
		var free := skill_slots.find(&"")
		if free >= 0:
			skill_slots[free] = PARRY_SKILL
	# 스킬 진화 단계(진화가 생기기 전의 저장은 기록이 없어 모두 0)
	skill_evolution.from_dict(d.get("skill_evolution", {}))
	_load_weapons(d)
	discovered_areas = []
	for a in d.get("areas", []):
		discovered_areas.append(StringName(a))
	play_time = maxf(float(d.get("play_time", 0.0)), 0.0)
	inventory = {}
	var inv: Dictionary = d.get("inventory", {})
	for k in inv:
		var id := StringName(k)
		if ItemDB.has_item(id) and int(inv[k]) > 0:
			inventory[id] = int(inv[k])
	# 지갑(화폐별 개수). 지갑이 없는 예전 저장은 은화 합만 있다: 예전 화면에 보이던 그대로 큰 돈부터 채운다.
	# 지갑의 합이 저장의 은화 합과 다르면(손으로 고친 저장 등) 은화 합을 믿는다.
	wallet = Wallet.new()
	var wallet_ok := wallet.from_array(d.get("wallet", null))
	if wallet_ok and d.has("silver") and wallet.total() != int(d.silver):
		wallet_ok = false
	if not wallet_ok:
		var total := maxi(int(d.get("silver", 0)), 0)
		# 경제 판이 없는 저장(0.6.0까지)은 은화 값이 지금의 1/5이던 때의 것이다: 가게 값·보상과 같은 비율로 옮긴다.
		# 무기 등급(예전 6단계 희귀도)은 무기마다 WeaponItem.from_dict가 옮긴다.
		if int(d.get("economy", 1)) < Money.ECONOMY_VERSION:
			total *= Money.LEGACY_SILVER_SCALE
		wallet.set_total(total)
	quests.from_dict(d.get("quests", {}))
	# 지도 칸 수가 다르면(0.5까지의 작은 지도) 지역이 넓어진 만큼 칸 자리를 옮겨 드러낸다.
	var grid := int(d.get("map_grid", LEGACY_MAP_CELLS))
	map_cells = _load_map(String(d.get("map", "")), grid, RegionDB.PERCY)
	var maps: Dictionary = d.get("maps", {})
	for k in maps:
		var rid := StringName(k)
		if RegionDB.has_region(rid) and rid != RegionDB.PERCY:
			_region_maps[rid] = _load_map(String(maps[k]), grid, rid)
	for r in d.get("regions", []):
		if RegionDB.has_region(StringName(r)) and not regions_visited.has(StringName(r)):
			regions_visited.append(StringName(r))
	# 예전 저장의 탐사 단서·유니크 기록·각인(clues, unique_log, marks)은 유니크 사건을 없앤 뒤로 읽지 않는다.
	# 없어진 칭호(「밤을 넘긴 자」 등)도 건너뛴다.
	for t in d.get("titles", []):
		if TitleDB.TITLES.has(StringName(t)) and not titles.has(StringName(t)):
			titles.append(StringName(t))
	var bl: Dictionary = d.get("bosses", {})
	for k in bl:
		var id := StringName(k)
		var data := GameDB.enemy(id)
		if data == null or data.threat_tier != EnemyData.ThreatTier.BOSS or not (bl[k] is Dictionary):
			continue
		var rec: Dictionary = bl[k]
		var defeated := bool(rec.get("defeated", false))
		var loot := bool(rec.get("loot", false))
		# 이름 있는 무기를 떨어뜨리기 전의 저장(전리품 제작 시절)에서 이미 쓰러뜨렸다면, 아직 그 무기가 없을 때 한 번 놓아 준다.
		if defeated and not rec.has("loot"):
			var named := WeaponDrops.boss_first_kill(id)
			loot = named != null and not owns_named(named.custom_name)
		bosses[id] = {"seen": bool(rec.get("seen", false)), "defeated": defeated,
			"attempts": maxi(int(rec.get("attempts", 0)), 0), "loot": loot}
	# 튜토리얼 기록이 없는 저장(튜토리얼이 생기기 전에 진행한 캐릭터)에는 튜토리얼을 보여 주지 않는다.
	var tut := StringName(String(d.get("tutorial", String(TutorialFlow.DONE))))
	tutorial = tut if tut in [TutorialFlow.PENDING, TutorialFlow.DONE, TutorialFlow.SKIPPED] else TutorialFlow.DONE
	tutorial_step = clampi(int(d.get("tutorial_step", 0)), 0, TutorialFlow.step_count() - 1)
	var st: Variant = d.get("story", [])
	if st is Array:
		for k: Variant in st:
			if String(k) != "":
				story_flags[StringName(String(k))] = true
	var wg: Variant = d.get("wiped_groups", {})
	if wg is Dictionary:
		for k in wg:
			var at := float(wg[k])
			if String(k) != "" and at >= 0.0 and at <= play_time:
				wiped_groups[String(k)] = at
	skills_changed.emit()
	loadout_changed.emit()
	inventory_changed.emit()
	quests_changed.emit()
	map_revealed.emit()
	exploration_changed.emit()


## 경험치를 준다(처치, 발견, 의뢰).
func grant_xp(amount: int, reason: String = "") -> void:
	if amount <= 0:
		return
	progress.add_xp(amount)
	GameEvents.xp_gained.emit(amount, reason)


## 장소·새 지역을 처음 발견할 때의 기본 경험치. 그 지역의 경험치 배수(RegionDB.xp_scale)를 곱해 준다.
const AREA_XP := 20
const REGION_XP := 120


## 지역 안의 장소에 처음 들어가면 기록하고 경험치를 준다. 처음이면 true.
## xp를 주지 않으면(-1) 기본 경험치 × 그 지역의 경험치 배수(1지역 108 … 5지역 1,240).
func discover_area(area_id: StringName, area_name: String, xp: int = -1) -> bool:
	if discovered_areas.has(area_id):
		return false
	discovered_areas.append(area_id)
	var region_id := RegionDB.region_of_area(area_id)
	var where := region_id if region_id != &"" else current_region
	GameEvents.announce("지역 발견 · %s" % area_name, RegionDB.region_name(where), GameEvents.AnnounceKind.DISCOVERY)
	grant_xp(xp if xp >= 0 else roundi(AREA_XP * RegionDB.xp_scale(where)), "지역 발견")
	return true


## 새 지역(포탈 너머)에 처음 들어가면 크게 알리고 경험치를 준다. 처음이면 true.
## xp를 주지 않으면(-1) 기본 경험치 × 그 지역의 경험치 배수.
func discover_region(region_id: StringName, subtitle: String = "", xp: int = -1) -> bool:
	if regions_visited.has(region_id) or not RegionDB.has_region(region_id):
		return false
	regions_visited.append(region_id)
	if region_id != RegionDB.PERCY:
		GameEvents.announce("새 지역 · %s" % RegionDB.region_name(region_id),
			subtitle if subtitle != "" else RegionDB.region_subtitle(region_id), GameEvents.AnnounceKind.DISCOVERY)
		grant_xp(xp if xp >= 0 else roundi(REGION_XP * RegionDB.xp_scale(region_id)), "새 지역 발견")
	return true


# --- 지역과 지역별 지도 ---

## 지역을 옮긴다: 지금 지역의 지도를 넣어 두고 그 지역의 지도를 꺼낸다.
func enter_region(region_id: StringName) -> void:
	if not RegionDB.has_region(region_id):
		return
	if region_id != current_region:
		_region_maps[current_region] = map_cells
		current_region = region_id
		map_cells = _region_maps.get(region_id, _blank_map())
		_region_maps.erase(region_id)
	map_revealed.emit()


## 그 지역의 지도 칸(복사본)
func map_of(region_id: StringName) -> PackedByteArray:
	if region_id == current_region:
		return map_cells
	return _region_maps.get(region_id, _blank_map())


func _other_maps_dict() -> Dictionary:
	var out := {}
	for id in RegionDB.ORDER:
		if id == RegionDB.PERCY:
			continue
		var cells := map_of(id)
		if cells.count(1) > 0:
			out[String(id)] = _pack_bits(cells)
	return out


## 저장된 지도 칸을 읽는다. grid가 지금 칸 수와 다르면 예전 지도(작은 지역)로 보고 지금 크기로 옮긴다.
static func _load_map(text: String, grid: int, region_id: StringName) -> PackedByteArray:
	if grid == MAP_CELLS:
		return _unpack_bits(text, MAP_CELLS * MAP_CELLS)
	return convert_legacy_map(_unpack_bits(text, grid * grid), grid, RegionDB.legacy_scale(region_id))


## 예전 지도 칸(grid×grid, 8m, 원점이 가운데)을 지금 지도로 옮긴다: 장소 사이 거리가 scale배가 되었으므로
## 예전에 드러난 칸이 덮던 땅(scale배로 넓어진 사각형)을 드러낸다.
static func convert_legacy_map(old: PackedByteArray, grid: int, scale: float) -> PackedByteArray:
	var out := _blank_map()
	var old_half := grid * MAP_CELL_SIZE * 0.5
	for iz in grid:
		for ix in grid:
			if old[iz * grid + ix] == 0:
				continue
			var lo := Vector2(ix * MAP_CELL_SIZE - old_half, iz * MAP_CELL_SIZE - old_half) * scale
			var hi := lo + Vector2(MAP_CELL_SIZE, MAP_CELL_SIZE) * scale
			var c0 := _map_cell(lo + Vector2(0.5, 0.5))
			var c1 := _map_cell(hi - Vector2(0.5, 0.5))
			for z in range(c0.y, c1.y + 1):
				for x in range(c0.x, c1.x + 1):
					out[z * MAP_CELLS + x] = 1
	return out


static func _blank_map() -> PackedByteArray:
	var cells := PackedByteArray()
	cells.resize(MAP_CELLS * MAP_CELLS)
	return cells


func _on_leveled_up(new_level: int, points: int) -> void:
	GameEvents.announce("레벨 업 · Lv %d" % new_level,
		"최대 HP·스태미나 증가 · 능력 포인트 +%d (Tab: 상태창)" % points, GameEvents.AnnounceKind.LEVEL_UP)


func is_skill_unlocked(skill_id: StringName) -> bool:
	return unlocked_skills.has(skill_id)


## 스킬을 해금하고 첫 빈 슬롯에 장착한다. 장착한 슬롯 번호(없으면 -1)를 돌려준다.
func unlock_skill(skill_id: StringName) -> int:
	if GameDB.skill(skill_id) == null:
		push_error("알 수 없는 스킬: %s" % skill_id)
		return -1
	if unlocked_skills.has(skill_id):
		return skill_slots.find(skill_id)
	unlocked_skills.append(skill_id)
	var slot := skill_slots.find(&"")
	if slot >= 0:
		skill_slots[slot] = skill_id
	skills_changed.emit()
	return slot


# --- 다 쓰러진 야외 무리(다시 생기기를 기다린다, EncounterGroup) ---

## 무리(key)가 at(play_time)에 다 쓰러졌다고 기억한다. key가 비었으면(지역 밖 무리) 기억하지 않는다.
func remember_wiped(key: String, at: float) -> void:
	if key != "":
		wiped_groups[key] = at


func forget_wiped(key: String) -> void:
	wiped_groups.erase(key)


## 무리(key)가 다 쓰러진 시각. 기록이 없으면 -1.
func wiped_time(key: String) -> float:
	return float(wiped_groups.get(key, -1.0)) if key != "" else -1.0


## 휴식: 모든 지역의 다 쓰러진 기록을 지운다(모든 무리가 다시 나타난다).
func forget_all_wiped() -> void:
	wiped_groups.clear()


## 저장할 기록: 가장 긴 리스폰 시간보다 오래된 기록은 버린다(어차피 다시 생길 때가 지났다).
func _wiped_dict() -> Dictionary:
	var longest := 0.0
	for t: float in EncounterGroup.RESPAWN_SECONDS.values():
		longest = maxf(longest, t)
	var out := {}
	for k: String in wiped_groups:
		var at := float(wiped_groups[k])
		if play_time - at < longest:
			out[k] = at
	return out


# --- 보스 기록(기획서 §16, §19.3: 이야기상 처치는 유지된다) ---

func boss_record(boss_id: StringName) -> Dictionary:
	return bosses.get(boss_id, {"seen": false, "defeated": false, "attempts": 0, "loot": false})


func boss_defeated(boss_id: StringName) -> bool:
	return bool(boss_record(boss_id).defeated)


## 보스 기록 항목(seen/defeated)을 채우거나 도전 횟수(attempts)를 센다. 처음 채웠으면 true.
func record_boss(boss_id: StringName, key: String) -> bool:
	var rec := boss_record(boss_id).duplicate()
	if key == "attempts":
		rec.attempts = int(rec.attempts) + 1
		bosses[boss_id] = rec
		return true
	if bool(rec.get(key, false)):
		return false
	rec[key] = true
	bosses[boss_id] = rec
	exploration_changed.emit()
	if key == "defeated":
		quests.notify(&"boss", boss_id)
	return true


## 보스가 처음 쓰러질 때 떨어뜨린 이름 있는 무기를 아직 줍지 않았는지
func boss_loot_pending(boss_id: StringName) -> bool:
	return bool(boss_record(boss_id).get("loot", false))


## 보스의 이름 있는 무기가 바닥에 놓였다(true) / 주웠다(false).
func set_boss_loot(boss_id: StringName, pending: bool) -> void:
	var rec := boss_record(boss_id).duplicate()
	rec["loot"] = pending
	bosses[boss_id] = rec


# --- 이야기 진행 ---

func story_flag(id: StringName) -> bool:
	return bool(story_flags.get(id, false))


func set_story_flag(id: StringName) -> void:
	if not story_flag(id):
		story_flags[id] = true
		exploration_changed.emit()


## 이 이름(고유 이름)의 무기를 들고 있거나 가방에 넣었거나 창고에 맡겼는지
func owns_named(item_name: String) -> bool:
	for s in equipped:
		var it: WeaponItem = equipped[s]
		if it and it.custom_name == item_name:
			return true
	for list: Array[WeaponItem] in [bag, warehouse]:
		for it in list:
			if it.custom_name == item_name:
				return true
	return false


func grant_title(id: StringName) -> bool:
	if titles.has(id) or not TitleDB.TITLES.has(id):
		return false
	titles.append(id)
	exploration_changed.emit()
	return true


# --- 지도 ---

## 위치(x, z) 둘레 radius 안의 칸을 드러낸다. 새로 드러난 칸이 있으면 true.
func reveal_map(p: Vector2, radius: float) -> bool:
	var changed := false
	var c0 := _map_cell(p - Vector2(radius, radius))
	var c1 := _map_cell(p + Vector2(radius, radius))
	for iz in range(c0.y, c1.y + 1):
		for ix in range(c0.x, c1.x + 1):
			var idx := iz * MAP_CELLS + ix
			if map_cells[idx] != 0:
				continue
			var cell_center := Vector2((ix + 0.5) * MAP_CELL_SIZE - MAP_HALF, (iz + 0.5) * MAP_CELL_SIZE - MAP_HALF)
			if cell_center.distance_to(p) <= radius:
				map_cells[idx] = 1
				changed = true
	if changed:
		map_revealed.emit()
	return changed


func is_map_revealed(p: Vector2) -> bool:
	var c := _map_cell(p)
	return map_cells[c.y * MAP_CELLS + c.x] != 0


## 지금 지역에서 드러난 칸의 비율(0..1). 지역 밖(작은 지역의 둘레) 칸은 세지 않는다.
func map_explored_ratio() -> float:
	var half := minf(RegionDB.half_extent(current_region), MAP_HALF)
	var c0 := _map_cell(Vector2(-half, -half) + Vector2(0.5, 0.5))
	var c1 := _map_cell(Vector2(half, half) - Vector2(0.5, 0.5))
	var n := 0
	var total := 0
	for iz in range(c0.y, c1.y + 1):
		for ix in range(c0.x, c1.x + 1):
			n += map_cells[iz * MAP_CELLS + ix]
			total += 1
	return float(n) / float(maxi(total, 1))


static func _map_cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(floor((p.x + MAP_HALF) / MAP_CELL_SIZE)), 0, MAP_CELLS - 1),
		clampi(int(floor((p.y + MAP_HALF) / MAP_CELL_SIZE)), 0, MAP_CELLS - 1))


# --- 보관함(기획서 §11.5) ---

func item_count(id: StringName) -> int:
	return int(inventory.get(id, 0))


func add_item(id: StringName, count: int = 1) -> void:
	if count <= 0 or not ItemDB.has_item(id):
		return
	inventory[id] = item_count(id) + count
	inventory_changed.emit()
	GameEvents.item_collected.emit(id, count)
	quests.notify(&"item", id)


## 개수만큼 있으면 빼고 true
func remove_item(id: StringName, count: int = 1) -> bool:
	if count <= 0 or item_count(id) < count:
		return false
	inventory[id] = item_count(id) - count
	if inventory[id] <= 0:
		inventory.erase(id)
	inventory_changed.emit()
	return true


## 은화(동전 그대로)를 받는다: 몬스터가 떨어뜨린 은화, 보스 첫 처치 은화.
func add_silver(amount: int) -> void:
	if amount <= 0:
		return
	wallet.add_coins(Money.SILVER_UNIT, amount)
	inventory_changed.emit()


## 은화 amount만큼의 돈을 큰 돈부터 받는다: 가게가 사 가는 값, 의뢰 보상.
func receive_money(amount: int) -> void:
	if amount <= 0:
		return
	wallet.receive(amount)
	inventory_changed.emit()


## 값(은화로 센 값)을 치른다. 작은 돈부터 알아서 모아 내고 거슬러 받는다. 모자라면 false.
func spend_silver(amount: int) -> bool:
	if not wallet.pay(amount):
		return false
	inventory_changed.emit()
	return true


## 가진 돈(화폐별): "금화 5 · 은화 1,350"
func money_text() -> String:
	return Money.wallet_text(wallet.coins)


# --- 금전점(화폐 바꾸기, 수수료 없음) ---

## 이 화폐를 한 단계 큰 화폐로 바꾼다(은화 100 → 금화 1, 금화 10 → 플레탄화 1, 플레탄화 10 → 다이화 1).
func exchange_up(unit: int, times: int = 1) -> bool:
	if not wallet.exchange_up(unit, times):
		return false
	inventory_changed.emit()
	return true


## 이 화폐를 한 단계 작은 화폐로 바꾼다(금화 1 → 은화 100 …).
func exchange_down(unit: int, times: int = 1) -> bool:
	if not wallet.exchange_down(unit, times):
		return false
	inventory_changed.emit()
	return true


## 모두 큰 돈으로 정리한다. 바뀐 것이 있으면 true.
func tidy_money() -> bool:
	if not wallet.tidy_up():
		return false
	inventory_changed.emit()
	return true


# --- 대장간 제작(Forge) ---

## 지역 대장간에서 무기를 만든다: 재료(id → 개수)를 모두 쓰고, 그 대장간 목록에서 무작위로 나온 무기를 가방에 넣는다.
## 만들 수 없으면(재료가 모자람·점수 부족·가방이 가득 참·대장간이 없는 곳) 아무것도 바꾸지 않고 null.
func forge(region_id: StringName, materials: Dictionary, rng: RandomNumberGenerator = null) -> WeaponItem:
	if Forge.block_reason(region_id, materials, inventory, bag_full()) != "":
		return null
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var item := Forge.make(region_id, materials, rng)
	if item == null:
		return null
	for id: StringName in materials:
		var n := int(materials[id])
		if n > 0:
			inventory[id] = item_count(id) - n
			if int(inventory[id]) <= 0:
				inventory.erase(id)
	inventory_changed.emit()
	_bag_in(item)
	return item


# --- 든 무기·창고·강화(기획서 §9.5, §11.5) ---

const MAX_UPGRADE := 3
const WAREHOUSE_SIZE := 12
## 가방 무기 칸 수
const BAG_SIZE := 30
## 확정 보상이 들어가는 여유 칸(창고가 가득 찼을 때)
const REWARD_OVERFLOW := 6


func _base_of(slot: int) -> StringName:
	var it: WeaponItem = equipped.get(slot)
	return it.base_id if it else &""


func equipped_item(slot: int) -> WeaponItem:
	return equipped.get(slot)


## 무기를 든다. 같은 칸에 들고 있던 무기를 돌려준다(부르는 쪽이 가방·창고에 넣는다).
func equip_item(item: WeaponItem) -> WeaponItem:
	if item == null or not item.is_valid():
		return null
	var s := item.slot()
	var old: WeaponItem = equipped.get(s)
	equipped[s] = item
	loadout_changed.emit()
	return old


## 칸에 든 무기의 강화 단계를 바꾼다.
func set_upgrade(slot: int, level: int) -> void:
	var it: WeaponItem = equipped.get(slot)
	if it:
		it.upgrade = clampi(level, 0, MAX_UPGRADE)
		loadout_changed.emit()


func warehouse_full() -> bool:
	return warehouse.size() >= WAREHOUSE_SIZE


## 보스 확정 보상: 창고가 가득 차 있어도 넣는다(기획서 §11.1: 중요한 보상은 사라지지 않는다).
## 넘친 칸은 보상 전용 여유 칸(REWARD_OVERFLOW)에 들어가며, 비울 때까지 창고에 새 무기를 맡길 수 없다.
func store_reward(item: WeaponItem) -> void:
	if item == null or warehouse.has(item):
		return
	warehouse.append(item)
	loadout_changed.emit()


## 창고에 넣는다. 자리가 없으면 false.
func store_item(item: WeaponItem) -> bool:
	if item == null or warehouse_full():
		return false
	warehouse.append(item)
	loadout_changed.emit()
	return true


## 창고의 무기를 가방으로 꺼낸다(가방이 가득 차면 false). 피의 단검은 들고 있거나 가방에 있는 짝과 합쳐진다.
func take_from_warehouse(index: int) -> bool:
	if index < 0 or index >= warehouse.size():
		return false
	var it := warehouse[index]
	var src := blood_merge_source(it)
	if src.is_empty() and bag_full():
		return false
	warehouse.remove_at(index)
	if merge_blood_dagger(it):
		return true
	_bag_in(it)
	return true


# --- 가방(인벤토리) ---

## 무기가 가방에 들어오는 한 곳: 넣고, 알리고(weapon_bagged), 장비가 바뀌었다고 알린다.
func _bag_in(item: WeaponItem) -> void:
	bag.append(item)
	loadout_changed.emit()
	weapon_bagged.emit(item)


## 가방에서 이 무기를 없앤다(유령이 가져간다 등). 있었으면 true.
func remove_from_bag(item: WeaponItem) -> bool:
	var i := bag.find(item)
	if i < 0:
		return false
	bag.remove_at(i)
	loadout_changed.emit()
	return true


## 시작 무기(칸마다). 손에 든 무기를 없앤 칸이 비지 않게 채울 때 쓴다.
const STARTER_WEAPONS := {
	WeaponItem.Slot.PRIMARY: &"rifle_bfa3",
	WeaponItem.Slot.SECONDARY: &"pistol_bf9",
	WeaponItem.Slot.MELEE: &"sword_survey",
}


## 손에 든 무기가 없어진 칸을 채운다(칸이 비면 무기 관리자가 멈춘다): 그 전에 들던 무기가 가방에 있으면 그것을,
## 아니면 가방의 같은 칸 무기 하나를, 그것도 없으면 시작 무기를 준다.
func _refill_slot(slot: int, previous: Dictionary) -> WeaponItem:
	var before: WeaponItem = previous.get(slot)
	if before != null and bag.has(before):
		bag.erase(before)
		return before
	for i in bag.size():
		if bag[i].slot() == slot:
			var it := bag[i]
			bag.remove_at(i)
			return it
	return WeaponItem.create(STARTER_WEAPONS[slot])


## 이 이름의 무기를 가방·손·창고 어디에 있든 모두 없앤다. 없앤 수를 돌려준다(식시티 유령이 고추장 무기를 가져간다).
## 손에 든 것을 없애면 그 칸은 previous(없앤 일이 있기 전의 손에 든 무기 칸→무기)나 가방·시작 무기로 채운다.
func remove_named_everywhere(item_name: String, previous: Dictionary = {}) -> int:
	var n := 0
	for i in range(bag.size() - 1, -1, -1):
		if bag[i].custom_name == item_name:
			bag.remove_at(i)
			n += 1
	for i in range(warehouse.size() - 1, -1, -1):
		if warehouse[i].custom_name == item_name:
			warehouse.remove_at(i)
			n += 1
	for slot: Variant in equipped.keys():
		var it: WeaponItem = equipped[slot]
		if it and it.custom_name == item_name:
			equipped[slot] = _refill_slot(int(slot), previous)
			n += 1
	if n > 0:
		loadout_changed.emit()
	return n

func bag_full() -> bool:
	return bag.size() >= BAG_SIZE


## 가방에 넣는다. 가득 차면 false.
func add_to_bag(item: WeaponItem) -> bool:
	if item == null or not item.is_valid() or bag_full() or bag.has(item):
		return false
	_bag_in(item)
	return true


## 가방의 무기를 든다: 같은 칸에 들던 무기는 그 가방 자리로 들어간다(맞바꾸기).
## 피의 단검을 피의 단검을 든 채로 들면 바꿔 들지 않고 둘이 합쳐진다.
func equip_from_bag(index: int) -> bool:
	if index < 0 or index >= bag.size():
		return false
	var it := bag[index]
	bag.remove_at(index)
	if merge_blood_dagger(it):
		return true
	var old := equip_item(it)
	if old:
		bag.insert(mini(index, bag.size()), old)
	loadout_changed.emit()
	return true


## 가방에서 꺼낸다(버리기: 부르는 쪽이 바닥에 내려놓는다).
func take_from_bag(index: int) -> WeaponItem:
	if index < 0 or index >= bag.size():
		return null
	var it := bag[index]
	bag.remove_at(index)
	loadout_changed.emit()
	return it


## 가방의 무기를 창고에 맡긴다(창고가 가득 차면 false).
func bag_to_warehouse(index: int) -> bool:
	if index < 0 or index >= bag.size() or warehouse_full():
		return false
	var it := bag[index]
	bag.remove_at(index)
	warehouse.append(it)
	loadout_changed.emit()
	return true


# --- 피의 단검 합치기 ---

const BLOOD_DAGGER := &"blood_dagger"
const BLOOD_TWIN := &"blood_dagger_twin"
## blood_merge_partner: 짝이 없다 / 들고 있는 단검이 짝이다(0 이상이면 창고의 그 칸)
const MERGE_NONE := -2
const MERGE_HELD := -1
const MERGE_IN_BAG := -3


## 새로 얻은 피의 단검과 합쳐질 짝을 찾는다. 들고 있는 근접 무기가 먼저, 그다음 가방, 그다음 창고.
## 돌려주는 값: MERGE_HELD(들고 있다) · MERGE_IN_BAG(가방, 자리는 blood_merge_source) · 0 이상(창고의 그 칸) · MERGE_NONE
func blood_merge_partner(picked: WeaponItem) -> int:
	var src := blood_merge_source(picked)
	if src.is_empty():
		return MERGE_NONE
	match src.place:
		&"held":
			return MERGE_HELD
		&"bag":
			return MERGE_IN_BAG
	return int(src.index)


## 피의 단검의 짝이 있는 곳: {"place": &"held"|&"bag"|&"warehouse", "index": 칸}. 없으면 빈 사전.
func blood_merge_source(picked: WeaponItem) -> Dictionary:
	if picked == null or picked.base_id != BLOOD_DAGGER:
		return {}
	var held := equipped_item(WeaponItem.Slot.MELEE)
	if held and held != picked and held.base_id == BLOOD_DAGGER:
		return {"place": &"held", "index": -1}
	for i in bag.size():
		if bag[i] != picked and bag[i].base_id == BLOOD_DAGGER:
			return {"place": &"bag", "index": i}
	for i in warehouse.size():
		if warehouse[i] != picked and warehouse[i].base_id == BLOOD_DAGGER:
			return {"place": &"warehouse", "index": i}
	return {}


## 피의 단검 두 자루가 모이면(들고 있는 것·가방에 있는 것·창고에 맡긴 것 + 새로 얻은 것) 하나로 합쳐져
## 「[양손] 많은 피의 단검」이 된다. 버리는 무기는 없다. 합쳐진 쌍검은 짝이 있던 곳에 남는다:
## 들고 있던 짝이면 근접 칸, 가방의 짝이면 그 가방 칸, 창고의 짝이면 가방(가방이 가득 차면 그 창고 칸).
## 합쳤으면 새 무기, 짝이 없으면 null.
func merge_blood_dagger(picked: WeaponItem) -> WeaponItem:
	var src := blood_merge_source(picked)
	if src.is_empty():
		return null
	var twin: WeaponItem
	var where := ""
	var i := int(src.index)
	match src.place:
		&"held":
			twin = make_blood_twin(picked, equipped_item(WeaponItem.Slot.MELEE))
			equipped[WeaponItem.Slot.MELEE] = twin
			where = "근접 무기 칸에 들었다"
		&"bag":
			twin = make_blood_twin(picked, bag[i])
			bag[i] = twin
			where = "가방에 들어 있다"
		_:
			var partner := warehouse[i]
			warehouse.remove_at(i)
			twin = make_blood_twin(picked, partner)
			if bag_full():
				warehouse.insert(i, twin)
				where = "퍼시 공방 창고에 있다(가방이 가득 찼다)"
			else:
				_bag_in(twin)
				where = "가방에 들어 있다"
	loadout_changed.emit()
	GameEvents.announce("무기 합성 · %s" % twin.display_name(),
		"피의 단검 두 자루가 서로를 알아보고 엉겨 붙었다 — %s" % where, GameEvents.AnnounceKind.DISCOVERY)
	return twin


## 두 피의 단검으로 쌍검을 만든다: 더 높은 등급, 두 자루의 특성(최대 셋, 등급이 높은 쪽 먼저), 더 높은 강화 단계.
static func make_blood_twin(a: WeaponItem, b: WeaponItem) -> WeaponItem:
	var first := a if a.rarity >= b.rarity else b
	var second := b if first == a else a
	var perks: Array[StringName] = []
	for src: WeaponItem in [first, second]:
		for p in src.perks:
			if not perks.has(p) and perks.size() < 3:
				perks.append(p)
	var twin := WeaponItem.create(BLOOD_TWIN, maxi(a.rarity, b.rarity), perks)
	twin.upgrade = maxi(a.upgrade, b.upgrade)
	return twin


func remove_from_warehouse(index: int) -> WeaponItem:
	if index < 0 or index >= warehouse.size():
		return null
	var it := warehouse[index]
	warehouse.remove_at(index)
	loadout_changed.emit()
	return it


func _equipped_dict() -> Dictionary:
	var out := {}
	for s in equipped:
		out[str(s)] = (equipped[s] as WeaponItem).to_dict()
	return out


## 저장 문서의 무기를 되살린다. 예전 형식(칸별 id·강화 사전·가진 무기 목록)도 읽는다.
func _load_weapons(d: Dictionary) -> void:
	var eq: Dictionary = d.get("equipped", {})
	if not eq.is_empty():
		for k in eq:
			var it := WeaponItem.from_dict(eq[k])
			if it and it.slot() == int(k):
				equipped[it.slot()] = it
		warehouse = []
		for w in d.get("warehouse", []):
			var it := WeaponItem.from_dict(w)
			if it and warehouse.size() < WAREHOUSE_SIZE + REWARD_OVERFLOW:
				warehouse.append(it)
		# 가방(인벤토리)이 생기기 전 저장에는 없다(빈 가방).
		bag = []
		for w in d.get("bag", []):
			var it := WeaponItem.from_dict(w)
			if it and bag.size() < BAG_SIZE:
				bag.append(it)
		return
	# v0.3 이전: 칸별 id와 강화 단계, 가진 무기 목록
	var up: Dictionary = d.get("upgrades", {})
	for key in ["primary", "secondary", "melee"]:
		var id := StringName(d.get(key, ""))
		var it := WeaponItem.from_dict({"base": String(id), "upgrade": int(up.get(String(id), 0))})
		if it:
			equipped[it.slot()] = it
	for w in d.get("owned_weapons", []):
		var id := StringName(w)
		if id in [primary_weapon, secondary_weapon, melee_weapon]:
			continue
		var it := WeaponItem.from_dict({"base": String(id), "upgrade": int(up.get(String(id), 0))})
		if it and warehouse.size() < WAREHOUSE_SIZE:
			warehouse.append(it)


# --- 의뢰 보상 ---

func _on_quest_completed(id: StringName) -> void:
	var q := QuestDB.get_quest(id)
	var reward: Dictionary = q.get("reward", {})
	if int(reward.get("silver", 0)) > 0:
		receive_money(int(reward.silver))
	GameEvents.announce("의뢰 완료 · %s" % QuestDB.title(id), QuestDB.reward_text(reward), GameEvents.AnnounceKind.QUEST)
	if q.has("done_text"):
		GameEvents.notify(String(q.done_text), GameEvents.NoticeKind.INFO)
	if int(reward.get("xp", 0)) > 0:
		grant_xp(int(reward.xp), "의뢰 완료")


## 해금한 스킬을 슬롯에 넣는다. 다른 슬롯에 있던 스킬이면 두 슬롯을 맞바꾼다.
func assign_skill(skill_id: StringName, slot: int) -> bool:
	if slot < 0 or slot >= SKILL_SLOT_COUNT or not unlocked_skills.has(skill_id):
		return false
	var from := skill_slots.find(skill_id)
	if from == slot:
		return true
	var previous := skill_slots[slot]
	skill_slots[slot] = skill_id
	if from >= 0:
		skill_slots[from] = previous
	skills_changed.emit()
	return true


## 시험장 무기 거치대·시험용: 그 칸을 표준 무기로 바꾼다(들고 있던 무기는 사라진다).
func set_primary_weapon(id: StringName) -> void:
	var w := GameDB.weapon(id)
	if w == null or w.slot != WeaponData.Slot.PRIMARY or primary_weapon == id:
		return
	equip_item(WeaponItem.create(id))


func set_melee_weapon(id: StringName) -> void:
	if GameDB.melee(id) == null or melee_weapon == id:
		return
	equip_item(WeaponItem.create(id))


## 시험장 전용: 모든 분석 대상의 분석을 완료한다.
func complete_all_analysis() -> void:
	for data in GameDB.analyzable_enemies():
		bestiary.complete(data)


func _on_skill_unlocked(skill_id: StringName, enemy_id: StringName, via_core: bool) -> void:
	var slot := unlock_skill(skill_id)
	var skill := GameDB.skill(skill_id)
	var enemy := GameDB.enemy(enemy_id)
	if skill == null or enemy == null:
		return
	var how := "스킬 핵 획득" if via_core else "분석 완료"
	var text := "%s %s — 스킬 해금: %s" % [enemy.display_name, how, skill.display_name]
	if slot >= 0:
		text += " (스킬 슬롯 %d)" % (slot + 1)
	GameEvents.notify(text, GameEvents.NoticeKind.UNLOCK)
	GameEvents.announce("스킬 습득 · %s" % skill.display_name,
		"%s %s%s" % [enemy.display_name, how, " · 슬롯 %d에 장착" % (slot + 1) if slot >= 0 else ""],
		GameEvents.AnnounceKind.SKILL)


## 스킬을 실제로 썼다(SkillCaster가 부른다): 진화할지 굴린다. 올랐으면 true.
func on_skill_used(skill_id: StringName) -> bool:
	return skill_evolution.roll(skill_id)


func skill_stage(skill_id: StringName) -> int:
	return skill_evolution.stage_of(skill_id)


## 진화 단계에 맞게 고친 스킬 자료(시전·HUD가 쓴다)
func evolved_skill(skill_id: StringName) -> SkillData:
	return SkillEvolution.evolved(GameDB.skill(skill_id), skill_stage(skill_id))


## 검사용: 스킬 진화 단계를 바로 정한다(0~3). 올랐으면 진화 알림도 띄운다.
func debug_set_skill_stage(skill_id: StringName, stage: int) -> void:
	if GameDB.skill(skill_id) == null:
		push_error("알 수 없는 스킬: %s" % skill_id)
		return
	skill_evolution.set_stage(skill_id, stage, true)
	skills_changed.emit()


## 스킬이 진화했다: 알림 띠(효과음은 띠가 낸다)와 알림 줄
func _on_skill_evolved(skill_id: StringName, stage: int) -> void:
	var skill := GameDB.skill(skill_id)
	if skill == null:
		return
	var before := skill.name_at(stage - 1)
	var now := skill.name_at(stage)
	var title := "「%s」이(가) 진화했다!" % before
	var sub := "진화 %d단계" % stage
	if now != before:
		sub = "「%s」 → 「%s」 · 진화 %d단계" % [before, now, stage]
	var effect := SkillEvolution.effect_text(skill, stage)
	if effect != "":
		sub += " · " + effect
	GameEvents.announce(title, sub, GameEvents.AnnounceKind.SKILL)
	GameEvents.notify("%s — 진화 %d단계 (%s)" % [title, stage, effect], GameEvents.NoticeKind.UNLOCK)
	GameEvents.skill_evolved.emit(skill_id, stage)
	skills_changed.emit()


func _on_analysis_changed(enemy_id: StringName, analysis: float, gained: float) -> void:
	if gained <= 0.0:
		return
	var enemy := GameDB.enemy(enemy_id)
	if enemy == null:
		return
	GameEvents.notify("%s 분석도 %d%%" % [enemy.display_name, int(floor(analysis))],
		GameEvents.NoticeKind.ANALYSIS)


func _on_entry_discovered(enemy_id: StringName) -> void:
	var enemy := GameDB.enemy(enemy_id)
	if enemy:
		GameEvents.notify("도감 등록: %s (%s)" % [enemy.display_name, enemy.tier_label()],
			GameEvents.NoticeKind.ANALYSIS)
