class_name PrisonWorld
extends RegionWorld
## 7지역 「세비」(사장님이 지은 이름, RegionDB.PRISON). 사장님 말: 감옥 안에서 시작해 탈옥하고, 교도관 대표와 싸워 이겨야 나간다.
## 「특유의 무서움과 쫓긴다는 느낌」을 살린다(피·잔인한 장면 없이 어둠·소리·손전등·사이렌·발소리로):
##  - 포탈을 타면 붙잡혀 감방에서 눈을 뜬다(어두운 화면이 천천히 밝아지고 몇 줄의 글). 무기는 빼앗기지 않는다(본부장 기본값).
##  - 교도관은 손전등 불빛(원뿔)으로 본다(PrisonGuard·PrisonSight). 들키면 경보(PrisonAlarm: 사이렌·붉은 경광등·지원 교도관).
##  - 숨을 곳: 환기구(웅크려야 들어간다, 교도관이 못 들어온다)·사물함 안·웅크린 그늘·죄수 은신처.
##  - 소리 단서: 다가오는 발소리, 교도관이 가까우면 두근거리는 심장 소리, 멀리서 들리는 호루라기·철문 소리, 깜빡이는 천장 등.
##  - 마당은 감시탑 탐조등(Searchlight)이 훑는다. 정문 길에 들어서면 경보가 울린 채 정문까지 달려야 한다(마지막 달리기).
##  - 정문 앞 광장에서 보스 「교도관 대표」(WardenArena). 이기면 정문이 열리고 식시티로 돌아가는 포탈이 생긴다.
##  - 거점 셋: 「깨어난 감방」(처음 부활 지점), 「죄수 은신처」(대장간·금전점, 마을로 친다), 「배수구 그늘」(마당 북서쪽 구석).
##  - 모퉁이 추격(사장님 결정, PrisonChase): 쫓기는 동안 모퉁이를 지나면 0.5초 뒤 교도관 1명이 튀어나와 끝까지 쫓고,
##    뒤에서 쫓던 교도관은 넘어진다. 그 추격자에게 붙잡히면 「깨어난 감방」으로 끌려간다(on_player_caught: 죽음이 아니다).
##  - 정예 「열쇠 든 간수장」을 쓰러뜨리면 은신처와 작업장 사이의 지름길 철문이 열린다(GameState 이야기 기록).
## 설계는 PrisonLayout(6m 칸 격자). 풍경은 모두 상자·원기둥으로 만든 오리지널이다.

const MAP_REVEAL_RADIUS := 18.0
const MAP_PX := 0.5
const RESPAWN_DISTANCE := 30.0
const SHORTCUT_FLAG := &"prison_shortcut_open"
const INTRO_FLAG := &"prison_intro_seen"
## 넓힌 맵(8.4m 칸)을 본 캐릭터인지(이 기록이 없는 세비 안 저장은 예전 6m 칸 좌표다)
const MAP_WIDE_FLAG := &"prison_map_wide"
## 살아난(붙잡혀 감방으로 끌려온) 직후 교도관·탐조등에 들키지 않는 시간(사장님 결정: 배수구 그늘에서 살아나자마자 들키지 않게)
const RESPAWN_GRACE := 5.0
## 천장 등 밝기와 닿는 거리(사장님 말 "좀 밝게": 1.6·7.5m에서 올렸다). 들키는 밝은 곳(PrisonLayout.LAMP_POOL)은
## 눈에 환하게 보이는 둘레보다 좁다(보이는 것보다 판정이 불리하지 않게).
const LAMP_ENERGY := 3.2
const LAMP_RANGE := 13.0
const WALL_LOW := Color(0.2, 0.26, 0.25)
const WALL_HIGH := Color(0.5, 0.52, 0.5)
const OUTER_WALL := Color(0.36, 0.36, 0.37)
const FLOOR := Color(0.26, 0.27, 0.28)
const YARD := Color(0.3, 0.29, 0.27)
const TILE_A := Color(0.55, 0.56, 0.55)
const TILE_B := Color(0.32, 0.34, 0.34)
const IRON := Color(0.22, 0.23, 0.25)
const LOCKER := Color(0.24, 0.32, 0.3)
const WOOD := Color(0.42, 0.3, 0.2)

var alarm: PrisonAlarm
var chase: PrisonChase
var rush: PrisonRush
var hints: PrisonHints
var arena: WardenArena
## 8지역 「에#$이21^티*&!야」으로 가는 포탈(정문 앞 광장 북쪽, 교도관 대표를 쓰러뜨린 캐릭터에게만 보인다)
var bug_portal: RegionPortal
var cell_supply: SupplyPoint
var hideout_supply: SupplyPoint
var drain_supply: SupplyPoint
var groups: Array[EncounterGroup] = []
var searchlights: Array[Searchlight] = []
var nav_region: NavigationRegion3D
## 교도관만 막는 보이지 않는 벽(감방 창살 틈, 정문 앞 광장 철문 안쪽)
var guard_block: StaticBody3D
## 지름길 철문(잠겨 있으면 막는다)
var shortcut_door: StaticBody3D
## 천장 등: [OmniLight3D, 깜빡이는지, 켜져 있는지, 다음 바뀔 때까지]
var lamps: Array = []

var _current_area: StringName = &""
var _area_timer: float = 0.0
var _map_texture: ImageTexture
var _check: float = 0.0
var _baking: int = 0
var _player: Player
var _body: StaticBody3D
var _intro_pending: bool = false
var _intro_layer: CanvasLayer
var _intro_t: float = -1.0
var _heart: float = 0.0
var _was_hidden: bool = false
var _hide_notices: int = 0
var _ambient: float = 8.0
var _rng := RandomNumberGenerator.new()
var _was_alive: bool = true
## 살아난 직후 들키지 않는 남은 시간
var respawn_grace_left: float = 0.0
## 「쫓기는 중」(곧 들킴·경보·추격) 표시를 저장 칸에 적어 둔 상태인지(사장님 결정: 이때 끄면 불러온 직후 이어서 쫓긴다)
var pursuit_marked: bool = false
## 맵을 넓히기(6m 칸 → 8.4m 칸) 전에 세비 안에서 한 저장을 불러왔는지(그때 좌표를 새 맵으로 옮긴다)
var _legacy_map: bool = false


func _ready() -> void:
	add_to_group(&"prison_world")
	_legacy_map = not GameState.story_flag(MAP_WIDE_FLAG)
	GameState.set_story_flag(MAP_WIDE_FLAG)
	_rng.seed = 7707
	day_night = PrisonDayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	_body = StaticBody3D.new()
	_body.name = "Structure"
	_body.collision_layer = CombatLayers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	guard_block = StaticBody3D.new()
	guard_block.name = "GuardBlock"
	guard_block.collision_layer = CombatLayers.GUARD_BLOCK
	guard_block.collision_mask = 0
	add_child(guard_block)
	_build_floors_and_ceilings()
	_build_walls()
	_build_cells()
	_build_rooms()
	_build_lockers()
	_build_towers()
	_build_main_gate()
	_build_lamps()
	alarm = PrisonAlarm.new()
	alarm.name = "Alarm"
	alarm.spawn_parent = self
	add_child(alarm)
	alarm.raised.connect(_tint_lamps.bind(true))
	alarm.calmed.connect(_tint_lamps.bind(false))
	chase = PrisonChase.new()
	chase.name = "Chase"
	chase.alarm = alarm
	chase.spawn_parent = self
	add_child(chase)
	rush = PrisonRush.new()
	rush.name = "Rush"
	add_child(rush)
	hints = PrisonHints.new()
	hints.name = "Hints"
	hints.world = self
	add_child(hints)
	_place_beacons()
	_build_shortcut()
	_build_arena_gate_frame()
	arena = WardenArena.new()
	var g := PrisonLayout.gate_point()
	arena.setup(self, PrisonLayout.arena_rect(), Vector3(g.x, 0.0, g.y))
	arena.main_doors = arena_doors
	add_child(arena)
	bug_portal = BugWorld.place_entry_portal(arena)
	_place_supplies()
	_place_encounters()
	_place_searchlights()
	register_contents()
	_bake_navigation()


# --- 바닥·천장·벽 ---

static func _shape(body: StaticBody3D, center: Vector3, size: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	body.add_child(cs)
	return cs


func _mesh(b: MeshKit.Builder, node_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = b.commit()
	mi.material_override = MeshKit.solid_material()
	add_child(mi)
	return mi


func _build_floors_and_ceilings() -> void:
	var half := PrisonLayout.half_extent()
	var floors := MeshKit.Builder.new()
	var ceil := MeshKit.Builder.new()
	var cell := PrisonLayout.CELL
	for r in PrisonLayout.ROWS:
		for c in PrisonLayout.COLS:
			var cc := Vector2i(c, r)
			if not PrisonLayout.is_floor(cc):
				continue
			var p := PrisonLayout.cell_center(cc)
			var k := PrisonLayout.kind_at(cc)
			match k:
				"M":
					# 식당: 바둑판 타일(칸을 빈틈없이 채운다)
					var n := maxi(2, roundi(cell / 3.0))
					var tw := cell / float(n)
					for dz in n:
						for dx in n:
							var col := TILE_A if (c * n + dx + r * n + dz) % 2 == 0 else TILE_B
							floors.box(Vector3(p.x - cell * 0.5 + tw * (float(dx) + 0.5), -0.1, p.y - cell * 0.5 + tw * (float(dz) + 0.5)),
								Vector3(tw - 0.02, 0.2, tw - 0.02), col)
				"H":
					floors.box(Vector3(p.x, -0.1, p.y), Vector3(cell, 0.2, cell), WOOD.darkened(_rng.randf() * 0.2))
				"Y", "R", "A", "G":
					floors.box(Vector3(p.x, -0.1, p.y), Vector3(cell, 0.2, cell), YARD.darkened(_rng.randf() * 0.15))
				_:
					floors.box(Vector3(p.x, -0.1, p.y), Vector3(cell, 0.2, cell), FLOOR.darkened(_rng.randf() * 0.12))
			var ch := PrisonLayout.ceiling_at(cc)
			if ch > 0.0:
				var top := PrisonLayout.INDOOR_H + 0.4
				var thick := top - ch
				ceil.box(Vector3(p.x, ch + thick * 0.5, p.y), Vector3(cell, thick, cell), Color(0.16, 0.17, 0.18))
				_shape(_body, Vector3(p.x, ch + thick * 0.5, p.y), Vector3(cell, thick, cell))
	_shape(_body, Vector3(0, -0.5, 0), Vector3(half.x * 2.0 + 12.0, 1.0, half.y * 2.0 + 12.0))
	_mesh(floors, "Floor")
	var cm := _mesh(ceil, "Ceiling")
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# 환기구 천장 밑의 배관(웅크려 기어가는 통로)
	var pipes := MeshKit.Builder.new()
	for r in PrisonLayout.ROWS:
		for c in PrisonLayout.COLS:
			var cc := Vector2i(c, r)
			if PrisonLayout.kind_at(cc) != "V":
				continue
			var p := PrisonLayout.cell_center(cc)
			for k in 3:
				var off := -2.0 + 2.0 * k
				pipes.box(Vector3(p.x + off, PrisonLayout.VENT_H - 0.12, p.y), Vector3(0.22, 0.22, cell), IRON.lightened(0.1))
	_mesh(pipes, "VentPipes")


func _build_walls() -> void:
	var walls := MeshKit.Builder.new()
	var cell := PrisonLayout.CELL
	for wc in PrisonLayout.wall_cells():
		if wc == Vector2i(7, 0):
			continue
		var p := PrisonLayout.cell_center(wc)
		var h := PrisonLayout.wall_height(wc)
		_shape(_body, Vector3(p.x, h * 0.5, p.y), Vector3(cell, h, cell))
		if h >= PrisonLayout.OUTDOOR_H:
			walls.box(Vector3(p.x, h * 0.5, p.y), Vector3(cell, h, cell), OUTER_WALL.darkened(_rng.randf() * 0.12))
			# 담 위 철조망 받침
			walls.box(Vector3(p.x, h + 0.25, p.y), Vector3(cell, 0.5, cell * 0.3), IRON)
		else:
			# 아래는 짙은 칠, 위는 빛바랜 회벽
			walls.box(Vector3(p.x, 0.65, p.y), Vector3(cell, 1.3, cell), WALL_LOW.darkened(_rng.randf() * 0.1))
			walls.box(Vector3(p.x, 1.3 + (h - 1.3) * 0.5, p.y), Vector3(cell - 0.02, h - 1.3, cell - 0.02), WALL_HIGH.darkened(_rng.randf() * 0.15))
	# 문 칸 위 문틀(천장 높이와 실내 벽 사이)
	for r in PrisonLayout.ROWS:
		for c in PrisonLayout.COLS:
			var cc := Vector2i(c, r)
			if PrisonLayout.kind_at(cc) != "D":
				continue
			var p := PrisonLayout.cell_center(cc)
			walls.box(Vector3(p.x, PrisonLayout.DOOR_H - 0.1, p.y), Vector3(cell, 0.2, cell), IRON)
	_mesh(walls, "Walls")


## 감방 창살: 빈 감방(c)과 처음 감방(S)이 복도 쪽으로 낸 쪽마다. 빈 감방은 문이 열려 있고, 처음 감방은 창살 하나가 휘어 빠져나갈 틈이 있다.
func _build_cells() -> void:
	var bars := MeshKit.Builder.new()
	var cell := PrisonLayout.CELL
	for r in PrisonLayout.ROWS:
		for c in PrisonLayout.COLS:
			var cc := Vector2i(c, r)
			var k := PrisonLayout.kind_at(cc)
			if k != "c" and k != "S":
				continue
			var p := PrisonLayout.cell_center(cc)
			for d: Vector2i in [Vector2i(0, -1), Vector2i(0, 1)]:
				if PrisonLayout.kind_at(cc + d) != ".":
					continue
				var z := p.y + float(d.y) * cell * 0.5
				var gap_w := PrisonLayout.cell_gap_width(cc)
				var gap_x := p.x + PrisonLayout.cell_gap_offset(cc)
				var x := p.x - cell * 0.5 + 0.12
				while x < p.x + cell * 0.5:
					if absf(x - gap_x) > gap_w * 0.5:
						bars.box(Vector3(x, PrisonLayout.INDOOR_H * 0.5, z), Vector3(0.06, PrisonLayout.INDOOR_H, 0.06), IRON)
					x += 0.22
				bars.box(Vector3(p.x, 0.05, z), Vector3(cell, 0.1, 0.14), IRON)
				bars.box(Vector3(p.x, 2.4, z), Vector3(cell, 0.08, 0.1), IRON)
				# 충돌: 틈 양옆
				var left := (gap_x - gap_w * 0.5) - (p.x - cell * 0.5)
				var right := (p.x + cell * 0.5) - (gap_x + gap_w * 0.5)
				_shape(_body, Vector3(p.x - cell * 0.5 + left * 0.5, PrisonLayout.INDOOR_H * 0.5, z), Vector3(left, PrisonLayout.INDOOR_H, 0.2))
				_shape(_body, Vector3(p.x + cell * 0.5 - right * 0.5, PrisonLayout.INDOOR_H * 0.5, z), Vector3(right, PrisonLayout.INDOOR_H, 0.2))
				# 틈은 교도관만 막는다(사장님 결정: 교도관은 감방 안까지 못 들어온다. 플레이어는 지나간다).
				_shape(guard_block, Vector3(gap_x, PrisonLayout.INDOOR_H * 0.5, z), Vector3(gap_w + 0.1, PrisonLayout.INDOOR_H, 0.5))
				if k == "S":
					# 휘어진 창살 하나
					bars.box(Vector3(gap_x - 0.3, 1.2, z - 0.1), Vector3(0.06, 1.6, 0.06), IRON, Basis(Vector3.FORWARD, 0.35))
				else:
					# 열린 철창 문
					bars.box(Vector3(gap_x + gap_w * 0.5 + 0.1, PrisonLayout.INDOOR_H * 0.45, z + float(d.y) * 0.6),
						Vector3(0.08, PrisonLayout.INDOOR_H * 0.9, 1.2), IRON)
			# 감방 안: 철 침상과 얇은 매트
			var cot := p.x - 1.8 * PrisonLayout.SCALE
			bars.box(Vector3(cot, 0.45, p.y), Vector3(0.9, 0.08, 2.0), IRON)
			bars.box(Vector3(cot, 0.53, p.y), Vector3(0.8, 0.08, 1.9), Color(0.35, 0.34, 0.3))
			_shape(_body, Vector3(cot, 0.28, p.y), Vector3(0.9, 0.56, 2.0))
	_mesh(bars, "CellBars")


## 식당 탁자·배식대, 작업장 기계·상자, 마당 상자, 은신처 매트(엄폐물과 볼거리). 광장(보스방)에는 기둥을 두지 않는다.
func _build_rooms() -> void:
	var b := MeshKit.Builder.new()
	# 식당: 긴 탁자 셋과 긴 의자
	for i in 3:
		for j in 2:
			var a := PrisonLayout.cell_center(Vector2i(2 + j * 2, 13)) + Vector2(0, 2.0 + 4.0 * i) * PrisonLayout.SCALE
			b.box(Vector3(a.x, 0.76, a.y), Vector3(3.6, 0.08, 1.0), Color(0.5, 0.48, 0.44))
			b.box(Vector3(a.x, 0.38, a.y), Vector3(3.2, 0.72, 0.2), IRON)
			for s: float in [-0.85, 0.85]:
				b.box(Vector3(a.x, 0.45, a.y + s), Vector3(3.4, 0.06, 0.32), Color(0.4, 0.38, 0.35))
			_shape(_body, Vector3(a.x, 0.4, a.y), Vector3(3.6, 0.8, 1.0))
	# 배식대: 북쪽 벽 서쪽(식당 북쪽 문 (3, 12)의 너비 -27~-21을 막지 않는다).
	var counter := PrisonLayout.cell_center(Vector2i(1, 13)) + Vector2(2.0, -2.2) * PrisonLayout.SCALE
	var counter_w := 9.0 * PrisonLayout.SCALE
	b.box(Vector3(counter.x, 0.55, counter.y), Vector3(counter_w, 1.1, 0.9), Color(0.55, 0.56, 0.57))
	_shape(_body, Vector3(counter.x, 0.55, counter.y), Vector3(counter_w, 1.1, 0.9))
	# 작업장: 기계(프레스)와 쌓인 상자, 작업대
	var spots := [[Vector2i(8, 13), Vector2(0, 0), Vector3(2.2, 2.0, 1.6)], [Vector2i(10, 15), Vector2(0, 2.2), Vector3(2.4, 1.6, 1.4)],
		[Vector2i(12, 13), Vector2(-1.0, 1.0), Vector3(1.4, 1.4, 1.4)], [Vector2i(9, 15), Vector2(1.5, -1.0), Vector3(1.2, 2.4, 1.2)],
		[Vector2i(11, 15), Vector2(1.0, 1.0), Vector3(3.0, 0.9, 1.2)], [Vector2i(13, 14), Vector2(0.5, 0.0), Vector3(1.2, 1.2, 1.2)]]
	for s: Array in spots:
		var at: Vector2 = PrisonLayout.cell_center(s[0]) + (s[1] as Vector2) * PrisonLayout.SCALE
		var size: Vector3 = s[2]
		b.box(Vector3(at.x, size.y * 0.5, at.y), size, Color(0.3, 0.33, 0.3).darkened(_rng.randf() * 0.2))
		b.box(Vector3(at.x, size.y + 0.05, at.y), Vector3(size.x * 0.6, 0.1, size.z * 0.6), Color(0.65, 0.5, 0.15))
		_shape(_body, Vector3(at.x, size.y * 0.5, at.y), size)
	# 마당: 쌓인 나무 상자·낡은 수레(엄폐물)
	for s: Array in [[Vector2i(4, 10), Vector3(2.0, 1.4, 2.0)], [Vector2i(9, 9), Vector3(3.0, 1.2, 1.6)], [Vector2i(11, 11), Vector3(1.6, 1.8, 1.6)],
			[Vector2i(5, 8), Vector3(2.4, 1.0, 1.4)], [Vector2i(2, 11), Vector3(1.6, 1.6, 1.6)]]:
		var at := PrisonLayout.cell_center(s[0])
		var size: Vector3 = s[1]
		b.box(Vector3(at.x, size.y * 0.5, at.y), size, Color(0.4, 0.3, 0.2).darkened(_rng.randf() * 0.2))
		_shape(_body, Vector3(at.x, size.y * 0.5, at.y), size)
	# 광장(보스방)에는 기둥이 없다(사장님 결정 2026-12: 보스는 부딪혀서 기절하지 않고, 보스방의 기둥도 없앤다).
	# 예전의 콘크리트 기둥 넷(탐조등을 가리던 엄폐물)을 없앴다. 탐조등은 달리거나 굴러서 피한다(WardenBoss).
	# 은신처: 매트·상자·낡은 담요
	var hc := PrisonLayout.HIDEOUT_CENTER
	var k := PrisonLayout.SCALE
	b.box(Vector3(hc.x - 5.0 * k, 0.15, hc.y + 4.0 * k), Vector3(2.0, 0.3, 1.2), Color(0.45, 0.38, 0.3))
	b.box(Vector3(hc.x + 6.5 * k, 0.5, hc.y + 4.5 * k), Vector3(1.2, 1.0, 1.2), WOOD)
	_shape(_body, Vector3(hc.x + 6.5 * k, 0.5, hc.y + 4.5 * k), Vector3(1.2, 1.0, 1.2))
	_mesh(b, "Props")


## 광장 담에 붙인 투광등 자리: [담 안쪽 면 위의 점(높이 6.6m), 광장 안쪽을 보는 방향]. 북쪽 담 둘, 동서 담 하나씩.
static func arena_wall_lamps() -> Array:
	var r := PrisonLayout.arena_rect()
	var h := 6.6
	return [
		[Vector3(r.position.x + r.size.x * 0.25, h, r.position.y), Vector3.BACK],
		[Vector3(r.position.x + r.size.x * 0.75, h, r.position.y), Vector3.BACK],
		[Vector3(r.position.x, h, r.position.y + r.size.y * 0.7), Vector3.RIGHT],
		[Vector3(r.end.x, h, r.position.y + r.size.y * 0.7), Vector3.LEFT],
	]


## 사물함: 벽에 붙은 커다란 쇠 옷장(앞이 열려 있다). 등판·옆판·지붕만 충돌이 있어 안에 들어갈 수 있다.
func _build_lockers() -> void:
	var b := MeshKit.Builder.new()
	var h := 2.3
	for i in PrisonLayout.LOCKERS.size():
		var rect := PrisonLayout.locker_rect(i)
		var back := PrisonLayout.locker_back(i)
		var c := rect.get_center()
		var t := 0.08
		var parts: Array = []
		if absf(back.x) > 0.5:
			parts.append([Vector3(c.x + back.x * (rect.size.x * 0.5 + t * 0.5), h * 0.5, c.y), Vector3(t, h, rect.size.y + t * 2.0)])
			for s: float in [-1.0, 1.0]:
				parts.append([Vector3(c.x, h * 0.5, c.y + s * (rect.size.y * 0.5 + t * 0.5)), Vector3(rect.size.x, h, t)])
		else:
			parts.append([Vector3(c.x, h * 0.5, c.y + back.y * (rect.size.y * 0.5 + t * 0.5)), Vector3(rect.size.x + t * 2.0, h, t)])
			for s: float in [-1.0, 1.0]:
				parts.append([Vector3(c.x + s * (rect.size.x * 0.5 + t * 0.5), h * 0.5, c.y), Vector3(t, h, rect.size.y)])
		parts.append([Vector3(c.x, h + t * 0.5, c.y), Vector3(rect.size.x + t * 2.0, t, rect.size.y + t * 2.0)])
		for part: Array in parts:
			b.box(part[0], part[1], LOCKER.darkened(_rng.randf() * 0.15))
			_shape(_body, part[0], part[1])
		# 반쯤 열린 문짝(충돌 없음)과 숨구멍 줄
		var front := -back
		var hinge := Vector3(c.x + front.x * rect.size.x * 0.5, h * 0.5, c.y + front.y * rect.size.y * 0.5)
		b.box(hinge + Vector3(front.y, 0, front.x) * 0.55 + Vector3(front.x, 0, front.y) * 0.35, Vector3(0.05 if absf(back.x) < 0.5 else 0.6,
			h - 0.1, 0.6 if absf(back.x) < 0.5 else 0.05), LOCKER.lightened(0.05))
	_mesh(b, "Lockers")


## 감시탑: 마당 담 위의 작은 초소(기둥 넷·지붕·난간). 사수는 담 꼭대기(높이 10m)에 선다.
func _build_towers() -> void:
	var b := MeshKit.Builder.new()
	for t: Array in PrisonLayout.TOWERS:
		var p := PrisonLayout.cell_center(t[0])
		var y := PrisonLayout.OUTDOOR_H
		for dx: float in [-2.4, 2.4]:
			for dz: float in [-2.4, 2.4]:
				b.box(Vector3(p.x + dx, y + 1.6, p.y + dz), Vector3(0.25, 3.2, 0.25), IRON)
		b.box(Vector3(p.x, y + 3.35, p.y), Vector3(6.2, 0.3, 6.2), Color(0.18, 0.18, 0.2))
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(p.x + s * 2.9, y + 0.55, p.y), Vector3(0.12, 1.1, 6.0), IRON)
			b.box(Vector3(p.x, y + 0.55, p.y + s * 2.9), Vector3(6.0, 1.1, 0.12), IRON)
	_mesh(b, "Towers")


## 정문: 광장 북쪽 담 가운데의 커다란 쇠문 두 짝. 대표를 쓰러뜨리면 열리고 바깥 빛이 든다(뒤는 보이지 않는 벽).
func _build_main_gate() -> void:
	var p := PrisonLayout.cell_center(Vector2i(7, 0))
	var h := PrisonLayout.OUTDOOR_H
	var cell := PrisonLayout.CELL
	var opening := 4.4
	var b := MeshKit.Builder.new()
	var side := (cell - opening) * 0.5
	for s: float in [-1.0, 1.0]:
		var cx := p.x + s * (opening * 0.5 + side * 0.5)
		b.box(Vector3(cx, h * 0.5, p.y), Vector3(side, h, cell), OUTER_WALL)
		_shape(_body, Vector3(cx, h * 0.5, p.y), Vector3(side, h, cell))
	b.box(Vector3(p.x, 7.0 + (h - 7.0) * 0.5, p.y), Vector3(opening, h - 7.0, cell), OUTER_WALL)
	_shape(_body, Vector3(p.x, 3.5, p.y - 1.0), Vector3(opening, 7.0, 1.0))
	_mesh(b, "MainGateFrame")
	var glow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(opening, 7.0)
	glow.mesh = qm
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(0.75, 0.82, 0.95)
	glow.material_override = gm
	glow.position = Vector3(p.x, 3.5, p.y - 0.4)
	glow.name = "OutsideLight"
	add_child(glow)
	var doors := Node3D.new()
	doors.name = "MainDoors"
	add_child(doors)
	var db := MeshKit.Builder.new()
	for s: float in [-1.0, 1.0]:
		db.box(Vector3(p.x + s * opening * 0.25, 3.5, p.y + cell * 0.5 - 0.3), Vector3(opening * 0.5 - 0.05, 7.0, 0.4), IRON.darkened(0.2))
		for k in 5:
			db.box(Vector3(p.x + s * opening * 0.25, 0.8 + k * 1.4, p.y + cell * 0.5 - 0.08), Vector3(opening * 0.5 - 0.2, 0.12, 0.08), IRON.lightened(0.15))
	var dm := MeshInstance3D.new()
	dm.mesh = db.commit()
	dm.material_override = MeshKit.solid_material()
	doors.add_child(dm)
	arena_doors = doors


var arena_doors: Node3D


## 광장 철문 둘레: 정문 길 끝(6m 칸)을 철창 너비(PyramidLayout.DOOR_W)로 좁히는 두 기둥 벽과 문 위 담.
func _build_arena_gate_frame() -> void:
	var g := PrisonLayout.gate_point()
	var cell := PrisonLayout.CELL
	var hw := PyramidLayout.DOOR_W * 0.5
	var side := cell * 0.5 - hw
	var h := PrisonLayout.OUTDOOR_H
	var b := MeshKit.Builder.new()
	for s: float in [-1.0, 1.0]:
		var cx := g.x + s * (hw + side * 0.5)
		b.box(Vector3(cx, h * 0.5, g.y + 0.5), Vector3(side, h, 1.0), OUTER_WALL.darkened(0.1))
		_shape(_body, Vector3(cx, h * 0.5, g.y + 0.5), Vector3(side, h, 1.0))
	var top := PyramidLayout.DOOR_H
	b.box(Vector3(g.x, top + (h - top) * 0.5, g.y + 0.5), Vector3(hw * 2.0, h - top, 1.0), OUTER_WALL.darkened(0.1))
	_shape(_body, Vector3(g.x, top + (h - top) * 0.5, g.y + 0.5), Vector3(hw * 2.0, h - top, 1.0))
	# 문 위 붉은 표지등
	b.box(Vector3(g.x, top + 0.5, g.y + 1.02), Vector3(1.2, 0.3, 0.05), Color(0.8, 0.15, 0.1))
	_mesh(b, "ArenaGateFrame")
	# 철문 바로 안쪽: 교도관만 막는 보이지 않는 벽(사장님 말: 쫓아오는 교도관은 보스방에 못 들어온다. 문 중간까지만 온다).
	_shape(guard_block, Vector3(g.x, 2.0, g.y - 0.4), Vector3(hw * 2.0 + 0.4, 4.0, 0.5))


# --- 등·경광등 ---

func _build_lamps() -> void:
	var fixtures := MeshKit.Builder.new()
	for spec: Array in PrisonLayout.LAMPS:
		var c := Vector2i(int(spec[0]), int(spec[1]))
		var p := PrisonLayout.cell_center(c)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.92, 0.75)
		l.light_energy = LAMP_ENERGY
		l.omni_range = LAMP_RANGE
		l.shadow_enabled = false
		l.position = Vector3(p.x, PrisonLayout.INDOOR_H - 0.6, p.y)
		add_child(l)
		lamps.append([l, bool(spec[2]), true, _rng.randf_range(0.5, 4.0)])
		fixtures.box(Vector3(p.x, PrisonLayout.INDOOR_H - 0.35, p.y), Vector3(0.5, 0.12, 0.5), Color(1.0, 0.95, 0.8))
		fixtures.box(Vector3(p.x, PrisonLayout.INDOOR_H - 0.2, p.y), Vector3(0.03, 0.4, 0.03), IRON)
	# 식당: 환한 천장 등(밝은 곳)
	for r in range(13, 16):
		for c in [2, 4]:
			var p := PrisonLayout.cell_center(Vector2i(c, r))
			var l := OmniLight3D.new()
			l.light_color = Color(0.92, 0.96, 1.0)
			l.light_energy = 3.4
			l.omni_range = 14.0
			l.shadow_enabled = false
			l.position = Vector3(p.x, PrisonLayout.INDOOR_H - 0.5, p.y)
			add_child(l)
			fixtures.box(Vector3(p.x, PrisonLayout.INDOOR_H - 0.3, p.y), Vector3(1.6, 0.08, 0.3), Color(0.95, 0.98, 1.0))
	# 정문 앞 광장: 담에 붙인 투광등(보스전은 너무 어둡지 않게). 예전에는 광장 기둥 위에 있었다(기둥을 없앴다).
	for lamp: Array in arena_wall_lamps():
		var at: Vector3 = lamp[0]
		var out: Vector3 = lamp[1]
		var fl := OmniLight3D.new()
		fl.light_color = Color(0.85, 0.9, 1.0)
		fl.light_energy = 2.6
		fl.omni_range = 24.0
		fl.shadow_enabled = false
		fl.position = at + out * 0.6
		add_child(fl)
		fixtures.box(at + out * 0.35, Vector3(0.7, 0.3, 0.7), Color(0.95, 0.97, 1.0))
		fixtures.box(at + out * 0.1 + Vector3.UP * 0.25, Vector3(0.24, 0.24, 0.24) + out.abs() * 0.3, IRON)
	# 희미한 보조 등(들키는 밝은 곳은 아니다): 길과 물건이 보이게
	for fc: Vector2i in PrisonLayout.FILL_LAMPS:
		if not PrisonLayout.is_floor(fc):
			continue
		var fp := PrisonLayout.cell_center(fc)
		var fl := OmniLight3D.new()
		fl.light_color = Color(0.95, 0.88, 0.75)
		fl.light_energy = 1.1
		fl.omni_range = 11.0
		fl.shadow_enabled = false
		fl.position = Vector3(fp.x, PrisonLayout.INDOOR_H - 0.7, fp.y)
		add_child(fl)
		fixtures.box(Vector3(fp.x, PrisonLayout.INDOOR_H - 0.3, fp.y), Vector3(0.35, 0.1, 0.35), Color(0.9, 0.82, 0.65))
	# 환기구: 배관 틈으로 새는 희미한 푸른빛(기어가는 길이 보이게, 사장님 말 "좀 밝게")
	for r in PrisonLayout.ROWS:
		for c in PrisonLayout.COLS:
			var vc := Vector2i(c, r)
			if PrisonLayout.kind_at(vc) != "V":
				continue
			var vp := PrisonLayout.cell_center(vc)
			var vl := OmniLight3D.new()
			vl.light_color = Color(0.62, 0.74, 0.9)
			vl.light_energy = 0.9
			vl.omni_range = 5.5
			vl.shadow_enabled = false
			vl.position = Vector3(vp.x, PrisonLayout.VENT_H - 0.3, vp.y)
			add_child(vl)
			fixtures.box(Vector3(vp.x, PrisonLayout.VENT_H - 0.06, vp.y), Vector3(0.3, 0.04, 0.6), Color(0.7, 0.82, 1.0))
	# 곧은 정문 길: 담 위 투광등(마지막 달리기가 잘 보이게)
	for r in PrisonLayout.ROWS:
		var rc := Vector2i(PrisonLayout.ROAD_MOUTH.x, r)
		if not PrisonLayout.is_road(rc) or r % 2 == 0:
			continue
		var rp := PrisonLayout.cell_center(rc)
		var rl := OmniLight3D.new()
		rl.light_color = Color(1.0, 0.85, 0.65)
		rl.light_energy = 2.0
		rl.omni_range = 14.0
		rl.shadow_enabled = false
		rl.position = Vector3(rp.x, 7.0, rp.y)
		add_child(rl)
	# 은신처: 따뜻한 촛불빛
	var hc := PrisonLayout.HIDEOUT_CENTER
	var warm := OmniLight3D.new()
	warm.light_color = Color(1.0, 0.62, 0.3)
	warm.light_energy = 2.0
	warm.omni_range = 12.0
	warm.position = Vector3(hc.x, 2.2, hc.y)
	add_child(warm)
	fixtures.box(Vector3(hc.x, 0.9, hc.y + 1.0), Vector3(0.12, 0.25, 0.12), Color(1.0, 0.85, 0.5))
	var fm := MeshInstance3D.new()
	fm.name = "LampFixtures"
	fm.mesh = fixtures.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.emission_enabled = true
	m.emission = Color(0.6, 0.55, 0.45)
	m.emission_energy_multiplier = 1.2
	fm.material_override = m
	fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fm)


func _place_beacons() -> void:
	for c: Vector2i in [Vector2i(4, 17), Vector2i(4, 19), Vector2i(3, 14), Vector2i(10, 14), Vector2i(3, 9), Vector2i(11, 9),
			Vector2i(7, 8), Vector2i(7, 6)]:
		var p := PrisonLayout.cell_center(c)
		var y := PrisonLayout.INDOOR_H - 0.4 if not PrisonLayout.is_outdoor(c) else 6.0
		alarm.add_beacon(Vector3(p.x, y, p.y))


## 경보 중에는 천장 등이 붉게 어두워진다(경광등이 더 잘 보이게). 경보가 풀리면 되돌린다.
func _tint_lamps(on: bool) -> void:
	for n in get_children():
		var l := n as OmniLight3D
		if l == null or l.get_parent() != self:
			continue
		if not l.has_meta(&"base_color"):
			l.set_meta(&"base_color", l.light_color)
			l.set_meta(&"base_energy", l.light_energy)
		var base: Color = l.get_meta(&"base_color")
		var energy: float = l.get_meta(&"base_energy")
		l.light_color = base.lerp(Color(1.0, 0.25, 0.18), 0.65) if on else base
		l.light_energy = energy * (0.45 if on else 1.0)


## 밝은 곳인지(식당, 켜져 있는 천장 등 밑)
func is_lit(p: Vector3) -> bool:
	var at := Vector2(p.x, p.z)
	if PrisonLayout.in_lit_room(at):
		return true
	for l: Array in lamps:
		if not bool(l[2]):
			continue
		var light := l[0] as OmniLight3D
		if Vector2(light.position.x, light.position.z).distance_to(at) <= PrisonLayout.LAMP_POOL:
			return true
	return false


# --- 지름길 철문 ---

func _build_shortcut() -> void:
	var p := PrisonLayout.cell_center(PrisonLayout.SHORTCUT)
	shortcut_door = StaticBody3D.new()
	shortcut_door.name = "ShortcutDoor"
	shortcut_door.collision_layer = CombatLayers.WORLD
	shortcut_door.collision_mask = 0
	add_child(shortcut_door)
	_shape(shortcut_door, Vector3(p.x, PrisonLayout.DOOR_H * 0.5, p.y), Vector3(PrisonLayout.CELL, PrisonLayout.DOOR_H, 0.3))
	var b := MeshKit.Builder.new()
	var x := p.x - PrisonLayout.CELL * 0.5 + 0.15
	while x < p.x + PrisonLayout.CELL * 0.5:
		b.box(Vector3(x, PrisonLayout.DOOR_H * 0.5, p.y), Vector3(0.08, PrisonLayout.DOOR_H, 0.08), IRON)
		x += 0.24
	b.box(Vector3(p.x, 1.1, p.y), Vector3(0.4, 0.5, 0.2), Color(0.6, 0.5, 0.25))
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	mi.material_override = MeshKit.solid_material()
	shortcut_door.add_child(mi)
	if GameState.story_flag(SHORTCUT_FLAG):
		open_shortcut(true)


func is_shortcut_open() -> bool:
	return shortcut_door == null or shortcut_door.collision_layer == 0


func open_shortcut(quiet: bool = false) -> void:
	GameState.set_story_flag(SHORTCUT_FLAG)
	if shortcut_door:
		shortcut_door.collision_layer = 0
		shortcut_door.visible = false
	if not quiet:
		Sfx.play_at(&"cell_clang", PrisonLayout.cell_point(PrisonLayout.SHORTCUT) + Vector3.UP * 1.5, 4.0, 0.7)
		GameEvents.notify("간수장의 열쇠꾸러미로 죄수 은신처와 작업장 사이의 철문이 열렸다 — 지름길이 생겼다", GameEvents.NoticeKind.INFO)


## 교도관이 쓰러졌다(PrisonGuard가 부른다). 간수장이면 지름길 철문이 열린다.
func on_guard_down(g: Enemy) -> void:
	if g and g.data and g.data.id == &"head_jailer" and not is_shortcut_open():
		open_shortcut()


# --- 거점 ---

func _supply(id: String, label: String, at: Vector2, look: Vector2) -> SupplyPoint:
	var sp := SupplyPoint.new()
	sp.name = "Supply_%s" % id
	sp.label_text = label
	sp.position = Vector3(at.x, 0.0, at.y)
	var d := look - at
	sp.rotation.y = atan2(-d.x, -d.y) if d.length_squared() > 0.01 else 0.0
	add_child(sp)
	return sp


func _place_supplies() -> void:
	var s := PrisonLayout.cell_center(PrisonLayout.START)
	var k := PrisonLayout.SCALE
	cell_supply = _supply("prison_cell", "깨어난 감방", s + Vector2(1.6, 1.4) * k, s + Vector2(0, -6))
	var hc := PrisonLayout.HIDEOUT_CENTER
	hideout_supply = _supply("prison_hideout", "죄수 은신처", hc + Vector2(0, 3.0) * k, hc)
	var d := PrisonLayout.cell_center(Vector2i(1, 8))
	drain_supply = _supply("prison_drain", "배수구 그늘", d + Vector2(-1.4, -1.4) * k, d + Vector2(6, 0))


# --- 교도관 ---

func _place_encounters() -> void:
	for spec: Array in PrisonLayout.PATROLS:
		var id: StringName = spec[0]
		var cells: Array = spec[1]
		var g := PrisonPatrol.new()
		var first: Vector2i = cells[0]
		g.name = "Guard_%s_%d_%d" % [id, first.x, first.y]
		g.mix = [[id, 1]]
		g.spread = 0.0
		g.drop_height = 2.0
		var route: Array[Vector3] = []
		for c: Vector2i in cells:
			route.append(PrisonLayout.cell_point(c))
		g.route = route
		g.position = route[0]
		add_child(g)
		groups.append(g)
	for t: Array in PrisonLayout.TOWERS:
		if not bool(t[3]):
			continue
		var wc: Vector2i = t[0]
		var g := EncounterGroup.new()
		g.name = "Tower_%d_%d" % [wc.x, wc.y]
		g.mix = [[&"tower_gunner", 1]]
		g.spread = 0.0
		g.drop_height = 4.0
		var p := PrisonLayout.cell_center(wc)
		g.position = Vector3(p.x, PrisonLayout.OUTDOOR_H + 0.2, p.y)
		var yard := PrisonLayout.cell_center(t[1])
		g.rotation.y = atan2(-(yard.x - p.x), -(yard.y - p.y))
		add_child(g)
		groups.append(g)


func _place_searchlights() -> void:
	var i := 0
	for t: Array in PrisonLayout.TOWERS:
		var p := PrisonLayout.cell_center(t[0])
		var sl := Searchlight.new()
		sl.name = "Searchlight_%d" % i
		var a := PrisonLayout.cell_point(t[1])
		var b := PrisonLayout.cell_point(t[2])
		sl.setup(Vector3(p.x, PrisonLayout.OUTDOOR_H + 3.0, p.y), a, b, 0.5 * float(i))
		sl.alarm = alarm
		add_child(sl)
		searchlights.append(sl)
		i += 1


## 탑 무리의 사수를 그 탑의 탐조등에 잇는다(사수는 무리가 생길 때마다 새로 생긴다).
func _link_gunners() -> void:
	for i in searchlights.size():
		var sl := searchlights[i]
		if sl.gunner and is_instance_valid(sl.gunner) and sl.gunner.is_alive():
			continue
		var wc: Vector2i = PrisonLayout.TOWERS[i][0]
		for g in groups:
			if g.name != "Tower_%d_%d" % [wc.x, wc.y]:
				continue
			for e in g.members:
				if is_instance_valid(e) and e.is_alive():
					sl.gunner = e
					if e is PrisonGuard:
						(e as PrisonGuard).searchlight = sl


func _process(delta: float) -> void:
	_respawn_cleared(delta)
	_flicker(delta)
	_link_gunners()
	_tension(delta)
	_run_intro(delta)
	_run_caught_fade(delta)


## 깜빡이는 등: 가끔 꺼졌다 켜진다(꺼진 동안 그 밑은 어둡다).
func _flicker(delta: float) -> void:
	for l: Array in lamps:
		if not bool(l[1]):
			continue
		l[3] = float(l[3]) - delta
		if float(l[3]) > 0.0:
			continue
		var on := not bool(l[2])
		l[2] = on
		l[3] = _rng.randf_range(1.5, 5.0) if on else _rng.randf_range(0.08, 1.2)
		var light := l[0] as OmniLight3D
		light.light_energy = LAMP_ENERGY if on else 0.0


## 긴장감: 교도관이 가까우면 심장 소리, 가끔 멀리서 호루라기·철문 소리.
func _tension(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or not _player.alive:
		return
	var nearest := INF
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var g := e as PrisonGuard
		if g == null or not g.is_alive() or g.is_tower():
			continue
		nearest = minf(nearest, g.global_position.distance_to(_player.global_position))
	var chased := alarm != null and alarm.is_active()
	var beat := 0.0
	if chased:
		beat = 0.55
	elif nearest < 12.0:
		beat = lerpf(0.6, 1.2, clampf((nearest - 3.0) / 9.0, 0.0, 1.0))
	if beat > 0.0:
		_heart -= delta
		if _heart <= 0.0:
			_heart = beat
			Sfx.play(&"heartbeat", -10.0 if not chased else -7.0, 1.0)
	_ambient -= delta
	if _ambient <= 0.0:
		_ambient = _rng.randf_range(14.0, 30.0)
		var far := _player.global_position + Vector3(_rng.randf_range(-30, 30), 2.0, _rng.randf_range(-30, 30))
		if _rng.randf() < 0.5:
			Sfx.play_at(&"goblin_whistle", far, -10.0, 0.7)
		else:
			Sfx.play_at(&"cell_clang", far, -8.0, _rng.randf_range(0.6, 0.9))


## 다 쓰러진 무리는 한참 뒤, 플레이어가 멀리 있고 보고 있지 않을 때 다시 나타난다(느린 리스폰).
func _respawn_cleared(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or _player == null or not is_instance_valid(_player):
		return
	_check = 1.0
	var now := GameState.play_time
	for g in groups:
		g.update_wiped(now)
		if g.respawn_due(now) and not g.seen_by(_player, RESPAWN_DISTANCE):
			g.reset()


func _bake_navigation() -> void:
	nav_region = NavigationRegion3D.new()
	nav_region.name = "Navigation"
	add_child(nav_region)
	NavigationServer3D.region_set_use_async_iterations(nav_region.get_region_rid(), RegionEncounters.ASYNC_REGIONS)
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = CombatLayers.WORLD
	nm.agent_radius = 0.6
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.4
	var half := PrisonLayout.half_extent()
	nm.filter_baking_aabb = AABB(Vector3(-half.x - 1.0, -1.0, -half.y - 1.0), Vector3(half.x * 2.0 + 2.0, 5.0, half.y * 2.0 + 2.0))
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, source, self)
	_baking = 1
	# 넓은 맵은 굽는 데 오래 걸린다: 다 굽기 전에 지역이 사라져도(다른 지역으로 옮김·시험 끝) 안전하게 정적 함수로 받는다.
	NavigationServer3D.bake_from_source_geometry_data_async(nm, source, PrisonWorld._on_baked.bind(weakref(self), nm))


static func _on_baked(me: WeakRef, nm: NavigationMesh) -> void:
	var w := me.get_ref() as PrisonWorld
	if w == null:
		return
	if is_instance_valid(w.nav_region):
		w.nav_region.navigation_mesh = nm
	w._baking = 0


func is_baked() -> bool:
	return _baking == 0 and nav_region != null and nav_region.navigation_mesh != null


# --- 처음 들어올 때: 붙잡혀 감방에서 눈을 뜬다 ---

const INTRO_LINES := [
	[0.6, "포탈을 지나자마자 누군가 등 뒤에서 덮쳤다… 눈앞이 캄캄해진다."],
	[3.2, "…차가운 감방 바닥에서 눈을 떴다. 멀리서 철문 닫히는 소리와 발소리가 울린다."],
	[6.0, "무기는 그대로 있다. 창살 하나가 휘어 있다 — 빠져나갈 수 있겠다."],
	[8.8, "탈옥하라! 교도관의 손전등 불빛을 피하고(어둠·사물함·환기구에 숨는다), 정문 앞의 「교도관 대표」를 쓰러뜨려야 밖으로 나간다."],
]
const INTRO_FADE := 4.0


func _start_intro() -> void:
	_intro_t = 0.0
	GameState.set_story_flag(INTRO_FLAG)
	_intro_layer = CanvasLayer.new()
	_intro_layer.layer = 50
	var rect := ColorRect.new()
	rect.color = Color(0, 0, 0, 1)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_layer.add_child(rect)
	add_child(_intro_layer)
	Sfx.play(&"cell_clang", -2.0, 0.6)


func _run_intro(delta: float) -> void:
	if _intro_t < 0.0:
		return
	var before := _intro_t
	_intro_t += delta
	for l: Array in INTRO_LINES:
		var at := float(l[0])
		if before < at and _intro_t >= at:
			GameEvents.notify(String(l[1]), GameEvents.NoticeKind.WARNING if at > 8.0 else GameEvents.NoticeKind.INFO)
			if at > 3.0 and at < 4.0:
				Sfx.play(&"heartbeat", -4.0, 0.9)
	if _intro_layer:
		var a := clampf(1.0 - (_intro_t - 1.8) / INTRO_FADE, 0.0, 1.0)
		var rect := _intro_layer.get_child(0) as ColorRect
		rect.color = Color(0, 0, 0, a)
		if a <= 0.0:
			_intro_layer.queue_free()
			_intro_layer = null
	if _intro_t > 10.0 and _intro_layer == null:
		_intro_t = -1.0


func is_intro_playing() -> bool:
	return _intro_t >= 0.0


# --- 지역 공통(RegionWorld) ---

func region_id() -> StringName:
	return RegionDB.PRISON


func area_labels() -> Dictionary:
	return {
		&"cell_block": PrisonLayout.cell_center(Vector2i(4, 18)),
		&"vent_crawl": PrisonLayout.cell_center(Vector2i(9, 18)),
		&"hideout": PrisonLayout.HIDEOUT_CENTER,
		&"mess_hall": PrisonLayout.cell_center(Vector2i(3, 14)),
		&"workshop": PrisonLayout.cell_center(Vector2i(10, 14)),
		&"yard": PrisonLayout.cell_center(Vector2i(7, 10)),
		&"gate_road": PrisonLayout.cell_center(Vector2i(7, 8)),
		&"warden_court": PrisonLayout.arena_rect().get_center(),
	}


func area_at(p: Vector2) -> StringName:
	return PrisonLayout.area_at(p)


func current_area() -> StringName:
	return _current_area


func half_extent() -> float:
	var h := PrisonLayout.half_extent()
	return maxf(h.x, h.y)


func map_half_size() -> float:
	return ceilf(half_extent() / 5.0) * 5.0


func map_reveal_radius() -> float:
	return MAP_REVEAL_RADIUS


func ground_point(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y)


func is_spawnable(p: Vector2) -> bool:
	return PrisonLayout.is_floor(PrisonLayout.cell_at(p))


## 나침반 해골: 아직 교도관 대표를 쓰러뜨리지 않았으면 정문 앞 광장(싸우는 중이면 대표)을 가리킨다.
func boss_marker() -> Vector2:
	if arena == null or GameState.boss_defeated(RegionDB.boss_of(RegionDB.PRISON)):
		return Vector2.INF
	var b := arena.active_boss()
	if b and b.is_alive():
		return Vector2(b.global_position.x, b.global_position.z)
	return PrisonLayout.arena_rect().get_center()


func boss_bar_state() -> Dictionary:
	return arena.boss_bar_state() if arena else {}


func default_respawn() -> Transform3D:
	return cell_supply.respawn_transform() if cell_supply else Transform3D(Basis(), Vector3(0, 0.2, 57))


## 다른 지역(포탈)에서 오면: 처음 감방 가운데에서 북쪽(창살)을 보고 깨어난다. 처음이면 붙잡혀 깨어나는 도입을 보여 준다.
func arrival_transform(from_region: StringName) -> Transform3D:
	# 「에#$이21^티*&!야」(8지역)에서 돌아오면 정문 앞 광장의 「에#$이21^티*&!야」 포탈 앞에 선다(이미 탈옥한 캐릭터다).
	if from_region == RegionDB.BUG and bug_portal:
		return bug_portal.exit_transform()
	if from_region != RegionDB.PRISON and not GameState.story_flag(INTRO_FLAG):
		_intro_pending = true
	var s := PrisonLayout.cell_center(PrisonLayout.START)
	return Transform3D(Basis(), Vector3(s.x, 0.15, s.y + 1.0))


func arrival_point(from_region: StringName) -> SupplyPoint:
	if from_region == RegionDB.BUG and arena:
		var sp := nearest_supply_point(Vector2(arena.center.x, arena.center.z))
		if sp:
			return sp
	return cell_supply


func reset_all_encounters() -> void:
	super.reset_all_encounters()
	if chase:
		chase.reset()
	if rush:
		rush.reset()
	if alarm:
		alarm.clear_reinforcements()
		alarm.calm(true)
	if arena:
		arena.reset_if_idle()


func on_leave() -> void:
	_mark_pursuit(false)
	respawn_grace_left = 0.0
	if _player and is_instance_valid(_player) and _player.death_rescue == Callable(self, &"_rescue_from_death"):
		_player.death_rescue = Callable()
	if _player and is_instance_valid(_player) and _player.has_meta(PrisonGuard.RESPAWN_GRACE_META):
		_player.remove_meta(PrisonGuard.RESPAWN_GRACE_META)
	if chase:
		chase.reset()
	if alarm:
		alarm.calm(true)


# --- 모퉁이 추격: 붙잡히면 처음(깨어난 감방)부터 ---

const CAUGHT_FADE := 1.8
## 붙잡힌 횟수(시험용)
var caught_count: int = 0
## 그 가운데 교도관에게 쓰러질 뻔해서 끌려온 횟수(시험용)
var knocked_down_count: int = 0
var _rescuing: bool = false
var _caught_layer: CanvasLayer
var _caught_t: float = -1.0


## 모퉁이 추격자에게 붙잡혔다(PrisonGuard가 부른다). 죽음이 아니라 되돌려 보내기:
## 가방·경험치·HP는 그대로, 경보와 교도관 자리는 처음으로 돌리고 「깨어난 감방」에서 다시 시작한다(짧은 암전과 알림).
func on_player_caught(_by: Enemy, knocked_down: bool = false) -> void:
	_rescuing = false
	if _player == null or not is_instance_valid(_player) or not _player.alive:
		return
	caught_count += 1
	if knocked_down:
		# 교도관에게 쓰러질 뻔했다: 죽지 않고 붙잡혀 끌려온다(체력은 채워 준다).
		knocked_down_count += 1
		_player.stats.hp = _player.stats.max_hp
		_player.stats.changed.emit()
		_player.status.clear_all()
	reset_all_encounters()
	_mark_pursuit(false)
	var t := arrival_transform(RegionDB.PRISON)
	_player.global_position = t.origin
	_player.yaw = 0.0
	_player.pitch = 0.0
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	_was_hidden = false
	_start_respawn_grace()
	_start_caught_fade()
	Sfx.play(&"cell_clang", -2.0, 0.6)
	GameEvents.announce("붙잡혔다", ("교도관에게 쓰러져 " if knocked_down else "") + "감방으로 끌려왔다 — 가방과 경험치는 그대로다. 다시 빠져나가라",
		GameEvents.AnnounceKind.SYSTEM)
	if hints:
		hints.on_caught()


## 세비에서 교도관 때문에 체력이 0이 될 뻔했다(Player.death_rescue가 부른다): 죽지 않고 붙잡혀 「깨어난 감방」으로 끌려간다
## (사장님 말: "경비원들 한테 잡히면 죽지 않고 처음에 시작했던데 부터 다시 시작해"). 정문 앞 광장 안(교도관 대표와의 싸움)에서는
## 평소처럼 쓰러진다(가까운 거점에서 부활). 살렸으면 true.
func _rescue_from_death(attacker: Node) -> bool:
	if _player == null or not is_instance_valid(_player) or not _player.alive:
		return false
	if PrisonLayout.in_arena(Vector2(_player.global_position.x, _player.global_position.z), 1.0):
		return false
	if attacker is WardenBoss or (attacker is Enemy and (attacker as Enemy).summoned):
		return false
	if not _rescuing:
		_rescuing = true
		on_player_caught.call_deferred(attacker as Enemy, true)
	return true


## 살아난 직후 몇 초 동안 들키지 않게 한다(PrisonGuard.in_respawn_grace).
func _start_respawn_grace() -> void:
	respawn_grace_left = RESPAWN_GRACE
	if _player and is_instance_valid(_player):
		_player.set_meta(PrisonGuard.RESPAWN_GRACE_META, true)


func _tick_respawn_grace(delta: float) -> void:
	if respawn_grace_left <= 0.0:
		return
	respawn_grace_left = maxf(0.0, respawn_grace_left - delta)
	if respawn_grace_left <= 0.0 and _player and is_instance_valid(_player):
		_player.remove_meta(PrisonGuard.RESPAWN_GRACE_META)


# --- 저장을 불러온 직후(사장님 결정) ---
# 평소에는 5초 동안 들키지 않는다(살아났을 때와 같다). 들키기 직전(교도관의 「?」)·경보 중·쫓기는 중에 게임을 껐다면
# 보호 없이 경보가 울린 채 시작하고, 0.5초 뒤 플레이어 뒤에 추격자 1명이 나타난다(껐다 켜서 도망치는 꼼수를 막는다).

## 「쫓기는 중」인지: 경보 중, 모퉁이 추격자가 쫓는 중, 교도관에게 어그로가 끌렸거나 교도관이 수상해하는 중(「?」 — 들키기까지 3초 안쪽).
## 쓰러졌거나 보스방(정문 앞 광장)에 들어갔으면 아니다.
func is_pursuit_state() -> bool:
	if _player == null or not is_instance_valid(_player) or not _player.alive:
		return false
	if PrisonLayout.in_arena(Vector2(_player.global_position.x, _player.global_position.z), -1.0):
		return false
	if (alarm and alarm.is_active()) or (chase and chase.is_active()):
		return true
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var g := e as PrisonGuard
		if g == null or not g.is_alive() or g.is_queued_for_deletion() or g.summoned:
			continue
		if (g.is_engaged() and g.target == _player) or g.is_suspicious():
			return true
	return false


## 「쫓기던 중」 표시를 저장 칸에 적거나 지운다(바뀔 때만 파일을 건드린다).
func _mark_pursuit(on: bool) -> void:
	if on == pursuit_marked:
		return
	pursuit_marked = on
	SaveSystem.set_pursuit(on, GameState.progress.character_name)


## 저장을 불러왔다(Game이 부른다). pursuit: 쫓기던 중에 꺼서 표시가 남아 있던 저장인지
func on_loaded(player: Player, pursuit: bool) -> void:
	if _legacy_map:
		_move_from_legacy_map(player)
	track_player(player)
	if not pursuit:
		_start_respawn_grace()
		return
	respawn_grace_left = 0.0
	if player.has_meta(PrisonGuard.RESPAWN_GRACE_META):
		player.remove_meta(PrisonGuard.RESPAWN_GRACE_META)
	alarm.raise(player.global_position, "쫓기던 중에 게임을 꺼서 추격이 그대로 이어진다! 달려라")
	chase.resume_behind()
	pursuit_marked = false
	_mark_pursuit(true)
	GameEvents.notify("쫓기던 중에 게임을 꺼서, 그대로 이어서 쫓긴다", GameEvents.NoticeKind.WARNING)


## 예전(6m 칸) 좌표의 저장: 같은 칸 자리(× SCALE)로 옮기고, 그 자리가 벽·바뀐 곳(곧은 길·환기구)이면 가장 가까운 거점에서 시작한다.
func _move_from_legacy_map(player: Player) -> void:
	_legacy_map = false
	var p := Vector2(player.global_position.x, player.global_position.z) * PrisonLayout.SCALE
	var k := PrisonLayout.kind_at(PrisonLayout.cell_at(p))
	if k in ["#", "R", "G", "V"]:
		var near := nearest_supply_point(p)
		var t := near.respawn_transform() if near else default_respawn()
		player.global_position = t.origin + Vector3.UP * 0.1
		player.yaw = t.basis.get_euler().y
	else:
		player.global_position = Vector3(p.x, player.global_position.y + 0.1, p.y)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	GameEvents.notify("세비가 넓어져 예전에 있던 곳과 같은 자리(또는 가장 가까운 거점)에서 시작합니다.", GameEvents.NoticeKind.INFO)


func _start_caught_fade() -> void:
	if _caught_layer == null:
		_caught_layer = CanvasLayer.new()
		_caught_layer.layer = 50
		var rect := ColorRect.new()
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_caught_layer.add_child(rect)
		add_child(_caught_layer)
	(_caught_layer.get_child(0) as ColorRect).color = Color(0, 0, 0, 1)
	_caught_layer.visible = true
	_caught_t = 0.0


func _run_caught_fade(delta: float) -> void:
	if _caught_t < 0.0 or _caught_layer == null:
		return
	_caught_t += delta
	var a := clampf(1.0 - (_caught_t - 0.5) / CAUGHT_FADE, 0.0, 1.0)
	(_caught_layer.get_child(0) as ColorRect).color = Color(0, 0, 0, a)
	if a <= 0.0:
		_caught_layer.visible = false
		_caught_t = -1.0


func track_player(player: Player) -> void:
	if player == null:
		return
	_player = player
	arena.player = player
	alarm.player = player
	chase.player = player
	rush.player = player
	hints.player = player
	if not player.death_rescue.is_valid():
		player.death_rescue = _rescue_from_death
	for sl in searchlights:
		sl.player = player
	if _intro_pending:
		_intro_pending = false
		_start_intro()
	# 죽었다가 살아났다: 몇 초 동안 들키지 않는다.
	if player.alive and not _was_alive:
		_start_respawn_grace()
	_was_alive = player.alive
	_tick_respawn_grace(get_process_delta_time())
	_mark_pursuit(is_pursuit_state())
	var p := Vector2(player.global_position.x, player.global_position.z)
	# 마지막 달리기: 정문 길에서는 경보가 울린 채 풀리지 않는다(대표를 쓰러뜨리기 전).
	var on_road := PrisonLayout.kind_at(PrisonLayout.cell_at(p)) == "R" and player.alive \
		and not GameState.boss_defeated(RegionDB.boss_of(RegionDB.PRISON))
	if on_road != alarm.forced:
		alarm.set_forced(on_road)
	# 숨을 곳에 들어가면 짧게 알려 준다(처음 몇 번만).
	var hidden := player.alive and PrisonGuard.player_hidden(player)
	if hidden and not _was_hidden and _hide_notices < 4:
		_hide_notices += 1
		var k := PrisonLayout.hide_kind_at(p)
		GameEvents.notify("숨었다 — 교도관의 손전등에 보이지 않는다%s" % (" (웅크리고 있는 동안)" if k == 2 else ""),
			GameEvents.NoticeKind.INFO)
	_was_hidden = hidden
	_area_timer -= get_process_delta_time()
	if _area_timer <= 0.0:
		_area_timer = 0.4
		GameState.reveal_map(p, MAP_REVEAL_RADIUS)
		var area := area_at(p)
		if area != _current_area:
			_current_area = area
			area_entered.emit(area, String(PrisonLayout.AREAS.get(area, "")))


## 지도 바탕 그림(1픽셀 = 0.5m): 실내는 회색, 마당은 흙빛, 환기구는 짙게, 은신처는 따뜻하게, 광장은 붉게.
func map_texture() -> ImageTexture:
	if _map_texture:
		return _map_texture
	var half := map_half_size()
	var n := int(half * 2.0 / MAP_PX)
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for py in n:
		for px in n:
			var p := Vector2(-half + (px + 0.5) * MAP_PX, -half + (py + 0.5) * MAP_PX)
			var col := Color(0.08, 0.08, 0.09)
			match PrisonLayout.kind_at(PrisonLayout.cell_at(p)):
				".", "c", "S", "D", "M", "W":
					col = Color(0.46, 0.47, 0.48)
				"V":
					col = Color(0.26, 0.28, 0.3)
				"H", "K":
					col = Color(0.55, 0.42, 0.3)
				"Y", "R":
					col = Color(0.42, 0.38, 0.32)
				"A", "G":
					col = Color(0.5, 0.3, 0.28)
			img.set_pixel(px, py, col)
	_map_texture = ImageTexture.create_from_image(img)
	return _map_texture
