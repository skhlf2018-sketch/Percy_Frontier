class_name BugWorld
extends RegionWorld
## 8지역 「에#$이21^티*&!」(한 변 640m, 이름은 임시 — RegionDB의 name 한 곳만 바꾸면 된다). 사장님 결정: 고장 난 게임처럼 생긴 세상.
## 7지역 보스 「교도관 대표」를 쓰러뜨린 캐릭터만 세비 정문 앞 광장의 포탈로 들어온다(RegionPortal.is_open_for).
## 땅이 네모 판으로 깨진 들판(BugTerrain), 회색 상자 나무·늦게 그려지는 기둥·깨진 글자판·뚫리는 벽 미로·좌표가 튀는 발판(BugDecor),
## 저장 마을(도착 지점·거점·대장간·금전점, BugVillage). 적은 그림이 안 입혀진 회색 몬스터와 이름이 깨진 몬스터(BugSpecies, Lv 185~215).
## 넓은 지역이라 무리·내비게이션은 플레이어 둘레만 만든다(BugEncounters). 곳곳의 보급 비콘끼리 공명 이동으로 오갈 수 있다.
## 보스 「오류」(이름 임시)는 북쪽 「오류의 방」(ErrorArena)에 있다. 아직 쓰러뜨리지 않았으면 나침반에 해골 표식이 보인다.
## 고장 장치의 보상(한 번만): 뚫리는 벽 미로 북쪽 출구와 튀는 발판 꼭대기에 닿으면 재료·은화를 받는다(이야기 깃발로 한 번).

const MAP_REVEAL_RADIUS := 56.0
## 고장 장치 보상(한 번만 받는다): 이야기 깃발
const MAZE_FLAG := &"bug_maze_reward"
const HOP_FLAG := &"bug_hop_reward"
const MAZE_SILVER := 900
const HOP_SILVER := 1200
## 미로 북쪽 출구 자리(여기 닿으면 보상)
const MAZE_EXIT := Vector2(-225.0, -246.0)

var layout: BugLayout
var terrain: BugTerrain
var decor: BugDecor
var save_village: BugVillage
var encounters_node: BugEncounters
var arena: ErrorArena
## 이 지역의 글리치(물체·화면 — 땅·하늘은 셰이더가 같은 세기로)
var glitch: BugGlitch
## 세비로 돌아가는 포탈(「교도관 대표」를 쓰러뜨린 캐릭터에게만 보인다)
var return_portal: RegionPortal
var gate_supply: SupplyPoint
## 좌표가 튀는 발판의 박자 시계
var hop_clock: float = 0.0
## 튀는 발판 위에 서는 사람(플레이어 — 서 있는 발판은 한 박자 더 기다려 준다)
var _hop_rider: Player = null

var _current_area: StringName = &""
var _area_timer: float = 0.0
var _map_texture: ImageTexture
var _night_timer: float = 0.0


func _enter_tree() -> void:
	HoloShards.checker_region = true


func _exit_tree() -> void:
	HoloShards.checker_region = false


func _ready() -> void:
	layout = BugLayout.new()
	terrain = BugTerrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build(layout)
	day_night = BugDayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	decor = BugDecor.new()
	decor.name = "Decor"
	add_child(decor)
	decor.build(terrain, layout)
	save_village = BugVillage.new()
	add_child(save_village)
	save_village.build(self)
	gate_supply = save_village.supply
	arena = ErrorArena.new()
	arena.setup(self)
	add_child(arena)
	_place_return_portal()
	_place_beacons()
	# 내비게이션은 마을 집·미로·방 벽·나무 기둥의 충돌체를 한 번 읽는다(땅은 칸마다).
	for n: Node in [save_village, decor.structures]:
		n.add_to_group(RegionEncounters.NAV_SOURCE_GROUP)
	encounters_node = BugEncounters.new()
	encounters_node.name = "Encounters"
	add_child(encounters_node)
	encounters_node.build(self)
	_update_night()
	_build_glitch()
	register_contents()


## 글리치(사장님 결정: 이 지역의 모든 것에 조금씩). 단서·전조는 빼고 담는다(BugGlitch 머리말).
func _build_glitch() -> void:
	glitch = BugGlitch.new()
	glitch.setup(self)
	add_child(glitch)
	var skip: Array[Node] = []
	skip.append_array(decor.hop_pads)
	skip.append_array(decor.maze_seams)
	skip.append_array(decor.pillar_marks)
	skip.append(save_village.supply)
	glitch.register_static(decor, skip, decor.maze_walls)
	glitch.register_static(save_village, skip)


## 저장 마을 남쪽 끝의 포탈(세비 정문 앞 광장으로 돌아간다). 마을 가운데(북쪽)를 본다.
func _place_return_portal() -> void:
	return_portal = RegionPortal.new()
	return_portal.name = "PrisonPortal"
	return_portal.required_boss = RegionDB.unlock_boss(RegionDB.BUG)
	return_portal.destination = RegionDB.PRISON
	var at := BugLayout.VILLAGE + Vector2(0, 24)
	return_portal.position = terrain.point_at(at)
	return_portal.rotation.y = PI
	add_child(return_portal)


func _place_beacons() -> void:
	for id: StringName in BugLayout.BEACONS:
		var at: Vector2 = BugLayout.BEACONS[id]
		var sp := SupplyPoint.new()
		sp.name = "Supply_%s" % id
		sp.label_text = String(BugLayout.BEACON_NAMES.get(id, "보급 거점"))
		var look := BugLayout.VILLAGE - at
		if id == &"error_front":
			look = BugLayout.ARENA.get_center() - at
		if look.length_squared() < 0.01:
			look = Vector2(0, -1)
		sp.rotation.y = atan2(-look.x, -look.y)
		sp.position = terrain.point_at(at)
		add_child(sp)


# --- 지역 공통(RegionWorld) ---

func region_id() -> StringName:
	return RegionDB.BUG


func area_labels() -> Dictionary:
	return BugLayout.AREA_LABELS


func half_extent() -> float:
	return BugLayout.HALF_SIZE


func map_reveal_radius() -> float:
	return MAP_REVEAL_RADIUS


func ground_point(p: Vector2) -> Vector3:
	return terrain.point_at(p)


func is_spawnable(p: Vector2) -> bool:
	return layout.is_open_ground(p, 2.0)


## 나침반 해골: 아직 「오류」를 쓰러뜨리지 않았으면 오류의 방(싸우는 중이면 보스)을 가리킨다.
func boss_marker() -> Vector2:
	if arena == null or GameState.boss_defeated(RegionDB.boss_of(RegionDB.BUG)):
		return Vector2.INF
	var b := arena.active_boss()
	if b and b.is_alive() and not b.dormant:
		return Vector2(b.global_position.x, b.global_position.z)
	return BugLayout.ARENA.get_center()


func boss_bar_state() -> Dictionary:
	return arena.boss_bar_state() if arena else {}


func default_respawn() -> Transform3D:
	return return_portal.exit_transform() if return_portal else Transform3D(Basis(), terrain.point_at(BugLayout.VILLAGE))


func arrival_transform(_from_region: StringName) -> Transform3D:
	return default_respawn()


func arrival_point(_from_region: StringName) -> SupplyPoint:
	return gate_supply


func reset_all_encounters() -> void:
	if encounters_node:
		encounters_node.on_rest()
	super.reset_all_encounters()
	if arena:
		arena.reset_if_idle()


func _physics_process(delta: float) -> void:
	hop_clock += delta
	if decor:
		decor.update_hops(hop_clock, _hop_rider)


func track_player(player: Player) -> void:
	if player == null:
		return
	encounters_node.focus = player
	arena.player = player
	_hop_rider = player
	var dt := get_process_delta_time()
	_night_timer -= dt
	if _night_timer <= 0.0:
		_night_timer = 0.5
		_update_night()
	var p := Vector2(player.global_position.x, player.global_position.z)
	_area_timer -= dt
	if _area_timer <= 0.0:
		_area_timer = 0.5
		GameState.reveal_map(p, MAP_REVEAL_RADIUS)
		var area := area_at(p)
		if area != _current_area:
			_current_area = area
			area_entered.emit(area, String(BugLayout.AREAS[area]))
		check_device_rewards(player)


## 고장 장치 보상(한 번만): 미로 북쪽 출구, 튀는 발판 꼭대기. 받은 보상 수를 돌려준다.
func check_device_rewards(player: Player) -> int:
	if player == null or not player.alive:
		return 0
	var n := 0
	var p := Vector2(player.global_position.x, player.global_position.z)
	if not GameState.story_flag(MAZE_FLAG) and p.distance_to(MAZE_EXIT) < 5.0:
		GameState.set_story_flag(MAZE_FLAG)
		GameState.add_item(&"broken_glyph", 3)
		GameState.add_silver(MAZE_SILVER)
		GameEvents.notify("미로를 빠져나왔다! 깨진 글자 3 · %s" % Money.text(MAZE_SILVER), GameEvents.NoticeKind.PICKUP)
		n += 1
	var top := BugLayout.hop_top()
	var on_top := Vector2(player.global_position.x - top.x, player.global_position.z - top.z).length() < BugLayout.HOP_TOP_SIZE * 0.6 \
		and player.global_position.y > top.y - 0.5
	if not GameState.story_flag(HOP_FLAG) and on_top:
		GameState.set_story_flag(HOP_FLAG)
		GameState.add_item(&"frame_shard", 2)
		GameState.add_silver(HOP_SILVER)
		GameEvents.notify("튀는 발판 꼭대기! 멈춘 화면 조각 2 · %s" % Money.text(HOP_SILVER), GameEvents.NoticeKind.PICKUP)
		n += 1
	return n


func _update_night() -> void:
	if day_night is BugDayNight and save_village:
		save_village.set_night((day_night as BugDayNight).night_amount())
	if day_night is BugDayNight and terrain:
		terrain.set_night((day_night as BugDayNight).night_amount())


func area_at(p: Vector2) -> StringName:
	return layout.area_at(p)


func current_area() -> StringName:
	return _current_area


## 지도 바탕 그림(1픽셀 = 2m): 땅 색 그대로(텅 빈 판은 검게), 나무는 짙은 회색 점, 미로·방 벽은 짙은 선, 마을 집은 하얗게
func map_texture() -> ImageTexture:
	if _map_texture:
		return _map_texture
	var img := terrain.map_image()
	var n := terrain.cells
	var cell := terrain.cell
	var half := BugLayout.HALF_SIZE
	var dot := func(p: Vector2, col: Color, r: int) -> void:
		var px := int((p.x + half) / cell)
		var pz := int((p.y + half) / cell)
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				img.set_pixel(clampi(px + dx, 0, n - 1), clampi(pz + dz, 0, n - 1), col)
	for item: Array in layout.decor():
		dot.call(item[1], Color(0.3, 0.3, 0.32), 0)
	for h: Vector2 in BugVillage.HOUSES:
		dot.call(BugLayout.VILLAGE + h, Color(0.9, 0.9, 0.88), 1)
	var line := func(a: Vector2, b: Vector2, col: Color) -> void:
		var steps := int(a.distance_to(b) / cell) + 1
		for i in steps + 1:
			dot.call(a.lerp(b, float(i) / float(steps)), col, 0)
	var r := BugLayout.ARENA
	var wall := Color(0.15, 0.12, 0.18)
	line.call(r.position, Vector2(r.end.x, r.position.y), wall)
	line.call(r.position, Vector2(r.position.x, r.end.y), wall)
	line.call(Vector2(r.end.x, r.position.y), r.end, wall)
	line.call(Vector2(r.position.x, r.end.y), Vector2(BugLayout.ARENA_GATE.x - 2.0, r.end.y), wall)
	line.call(Vector2(BugLayout.ARENA_GATE.x + 2.0, r.end.y), r.end, wall)
	var m := BugLayout.CLIP_MAZE
	line.call(m.position, Vector2(m.end.x, m.position.y), wall)
	line.call(Vector2(m.position.x, m.end.y), m.end, wall)
	line.call(m.position, Vector2(m.position.x, m.end.y), wall)
	line.call(Vector2(m.end.x, m.position.y), m.end, wall)
	_map_texture = ImageTexture.create_from_image(img)
	return _map_texture


func fill_surroundings() -> void:
	encounters_node.fill_now()


# --- 세비 정문 앞 광장의 「에#$이21^티*&!」 포탈 ---

## 세비 정문 앞 광장(교도관 대표의 광장) 북쪽, 식시티로 돌아가는 탈출 포탈 옆에 「에#$이21^티*&!」으로 가는 포탈을 세운다.
## 「교도관 대표」를 쓰러뜨린 캐릭터에게만 보이고 그 캐릭터만 탄다(RegionPortal.is_open_for). 쓰러뜨리는 순간 알림을 띄운다.
static func place_entry_portal(arena: WardenArena) -> RegionPortal:
	var portal := RegionPortal.new()
	portal.name = "BugWorldPortal"
	portal.required_boss = RegionDB.unlock_boss(RegionDB.BUG)
	portal.destination = RegionDB.BUG
	portal.position = Vector3(arena.center.x + 9.0, 0.0, arena.rect.position.y + 4.5)
	portal.rotation.y = 0.0
	arena.add_child(portal)
	arena.boss_defeated.connect(func(_first: bool) -> void:
		var dest := RegionDB.region_name(RegionDB.BUG)
		GameEvents.notify("광장 북쪽에 포탈이 하나 더 열렸다 — %s%s 가는 길(E로 탄다)" % [dest, RegionPortal.ro_particle(dest)],
			GameEvents.NoticeKind.INFO))
	return portal
