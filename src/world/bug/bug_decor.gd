class_name BugDecor
extends Node3D
## 8지역 「에#$이21^티*&!」의 세워 둔 것들(단순하지만 서로 구분되는 모양 — 보기 좋게 다듬는 일은 선임이 한다):
##  - 회색 상자 나무(그림이 안 입혀진 나무): 기둥 상자 + 잎 정육면체. 기둥에 충돌체.
##  - 늦게 그려지는 기둥: 가까이(LATE_DRAW m) 와야 그려진다(보이는 거리 한도). 단서: 바닥의 회색 점선 네모는 늘 보이고, 충돌체도 늘 있다.
##  - 깨진 글자판: 깨진 글자가 적힌 판(Label3D, 깜빡이지 않는다). 몇 줄은 이야기가 읽힌다.
##  - 뚫리는 벽 미로: 둘레 벽(남쪽 입구·북쪽 출구) + 안쪽 벽(BugLayout.MAZE_WALLS). 뚫리는 벽은 몸(충돌체)이 없고 그림자를
##    드리우지 않으며 이음매가 어긋나 있다(단서). 뚫리지 않는 벽만 따라가도 나갈 길이 있다.
##  - 좌표가 튀는 발판(HopPad)과 꼭대기 판.
##  - 오류의 방 벽(남쪽 문 자리만 비우고 문 위는 막는다). 기둥은 두지 않는다(보스방 규칙).

const LATE_DRAW := 11.0
const MAZE_WALL_H := 4.0
const MAZE_WALL_T := 0.8
const DOOR_W := PyramidLayout.DOOR_W
const DOOR_H := PyramidLayout.DOOR_H

## 고정 충돌체(나무·기둥·미로·방 벽). 내비게이션이 읽는다(nav_source).
var structures: StaticBody3D
var solid_walls: Array[CollisionShape3D] = []
var pass_walls: Array[MeshInstance3D] = []
var late_pillars: Array[MeshInstance3D] = []
## 늦게 그려지는 기둥의 바닥 점선(단서 — 글리치를 붙이지 않는다)
var pillar_marks: Array[Node] = []
## 미로 벽(뚫리는 벽·안 뚫리는 벽)과 그 이음매(뚫리는 벽 단서 — 글리치는 벽 윗부분에만, 이음매에는 안 붙인다)
var maze_walls: Array[Node] = []
var maze_seams: Array[Node] = []
var signs: Array[Label3D] = []
var hop_pads: Array[HopPad] = []
var hop_top: StaticBody3D
var tree_count: int = 0

var _terrain: BugTerrain
var _mat_wall: StandardMaterial3D
var _mat_trunk: StandardMaterial3D
var _mat_leaf: StandardMaterial3D
var _mat_outline: StandardMaterial3D


func build(terrain: BugTerrain, layout: BugLayout) -> void:
	_terrain = terrain
	structures = StaticBody3D.new()
	structures.name = "Structures"
	structures.collision_layer = CombatLayers.WORLD
	structures.collision_mask = 0
	add_child(structures)
	_mat_wall = _mat(Color(0.6, 0.6, 0.63), 0.9)
	_mat_trunk = _mat(Color(0.42, 0.42, 0.44), 0.9)
	_mat_leaf = _mat(Color(0.66, 0.67, 0.68), 0.95)
	_mat_outline = StandardMaterial3D.new()
	_mat_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_outline.albedo_color = Color(0.75, 0.75, 0.78)
	for item: Array in layout.decor():
		var kind: int = item[0]
		var p: Vector2 = item[1]
		var s: float = item[2]
		var ang: float = item[4]
		match kind:
			BugLayout.Deco.CUBE_TREE:
				_cube_tree(p, s, ang)
			BugLayout.Deco.PILLAR:
				_late_pillar(p, s, ang)
			BugLayout.Deco.SHARD:
				_shard(p, s, ang)
	for g: Array in BugLayout.GLYPH_SIGNS:
		_glyph_sign(g[0], String(g[1]))
	_build_maze()
	_build_hop_field()
	_build_arena_walls()


static func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _ground(p: Vector2) -> Vector3:
	return _terrain.point_at(p) if _terrain else Vector3(p.x, 0.0, p.y)


func _box(size: Vector3, xf: Transform3D, mat: Material, shadow: bool = true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.transform = xf
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


func _collider(size: Vector3, xf: Transform3D) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf
	structures.add_child(cs)
	return cs


# --- 나무·기둥·조각 ---

func _cube_tree(p: Vector2, s: float, ang: float) -> void:
	var g := _ground(p)
	var basis := Basis(Vector3.UP, ang)
	var trunk_h := 3.2 * s
	_box(Vector3(0.6, trunk_h, 0.6) * Vector3(s, 1.0, s), Transform3D(basis, g + Vector3.UP * trunk_h * 0.5), _mat_trunk)
	var leaf := 2.6 * s
	_box(Vector3.ONE * leaf, Transform3D(basis, g + Vector3.UP * (trunk_h + leaf * 0.35)), _mat_leaf)
	_collider(Vector3(0.7 * s, trunk_h, 0.7 * s), Transform3D(basis, g + Vector3.UP * trunk_h * 0.5))
	tree_count += 1


## 늦게 그려지는 기둥: LATE_DRAW m 안에 와야 보인다. 바닥 점선 네모(늘 보인다)와 충돌체(늘 있다).
func _late_pillar(p: Vector2, s: float, ang: float) -> void:
	var g := _ground(p)
	var basis := Basis(Vector3.UP, ang)
	var h := 5.0 * s
	var w := 1.6 * s
	var m := _box(Vector3(w, h, w), Transform3D(basis, g + Vector3.UP * h * 0.5), _mat_wall)
	m.visibility_range_end = LATE_DRAW
	m.visibility_range_end_margin = 0.5
	late_pillars.append(m)
	# 점선 윤곽: 네 변마다 짧은 조각 둘
	for side in 4:
		var along := basis * (Vector3.RIGHT if side % 2 == 0 else Vector3.BACK)
		var out := basis * (Vector3.BACK if side % 2 == 0 else Vector3.RIGHT) * (w * 0.5 + 0.12) * (1.0 if side < 2 else -1.0)
		for k in 2:
			var off := along * (w * (0.25 if k == 0 else -0.25))
			var yaw := ang + (0.0 if side % 2 == 0 else PI * 0.5)
			_box(Vector3(w * 0.3, 0.03, 0.08), Transform3D(Basis(Vector3.UP, yaw), g + out + off + Vector3.UP * 0.03), _mat_outline, false)
	_collider(Vector3(w, h, w), Transform3D(basis, g + Vector3.UP * h * 0.5))


func _shard(p: Vector2, s: float, ang: float) -> void:
	var g := _ground(p)
	var basis := Basis(Vector3(1, 0.3, 0.2).normalized(), ang)
	_box(Vector3(1.2, 1.2, 1.2) * s, Transform3D(basis, g + Vector3.UP * 0.9 * s), BugModels.material(BugModels.Look.CHECKER))
	_collider(Vector3(1.1, 1.6, 1.1) * s, Transform3D(Basis(), g + Vector3.UP * 0.8 * s))


func _glyph_sign(p: Vector2, text: String) -> void:
	var g := _ground(p)
	var to_village := BugLayout.VILLAGE - p
	var yaw := atan2(to_village.x, to_village.y)
	var basis := Basis(Vector3.UP, yaw)
	_box(Vector3(5.0, 3.0, 0.3), Transform3D(basis, g + Vector3.UP * 3.0), _mat(Color(0.12, 0.12, 0.15), 0.6))
	_box(Vector3(0.3, 1.6, 0.3), Transform3D(basis, g + Vector3.UP * 0.8), _mat_trunk)
	_collider(Vector3(5.0, 4.6, 0.4), Transform3D(basis, g + Vector3.UP * 2.3))
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = 0.006
	l.modulate = Color(0.85, 1.0, 0.88)
	l.outline_size = 0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.width = 760.0
	l.transform = Transform3D(basis, g + Vector3.UP * 3.0 + basis * Vector3(0, 0, 0.17))
	add_child(l)
	signs.append(l)


# --- 뚫리는 벽 미로 ---

func _build_maze() -> void:
	var r := BugLayout.CLIP_MAZE
	var gate_s := Vector2(-180.0, r.end.y)
	var gate_n := Vector2(-225.0, r.position.y)
	# 둘레: 남쪽(입구 4m)·북쪽(출구 4m)·서쪽·동쪽
	_wall_line(Vector2(r.position.x, r.end.y), Vector2(gate_s.x - 2.0, r.end.y), false)
	_wall_line(Vector2(gate_s.x + 2.0, r.end.y), Vector2(r.end.x, r.end.y), false)
	_wall_line(Vector2(r.position.x, r.position.y), Vector2(gate_n.x - 2.0, r.position.y), false)
	_wall_line(Vector2(gate_n.x + 2.0, r.position.y), Vector2(r.end.x, r.position.y), false)
	_wall_line(Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y), false)
	_wall_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), false)
	for w: Array in BugLayout.MAZE_WALLS:
		var c: Vector2 = w[0]
		var length: float = w[1]
		var horizontal: bool = w[2]
		var half := Vector2(length * 0.5, 0.0) if horizontal else Vector2(0.0, length * 0.5)
		_wall_line(c - half, c + half, bool(w[3]))


## 벽 한 줄. passable이면 몸(충돌체) 없이 그림만, 그림자 없이, 이음매(가운데 짙은 줄)가 어긋나 있다.
func _wall_line(a: Vector2, b: Vector2, passable: bool) -> void:
	var mid := (a + b) * 0.5
	var length := a.distance_to(b)
	if length < 0.1:
		return
	var dir := (b - a) / length
	var yaw := -atan2(dir.y, dir.x)
	var basis := Basis(Vector3.UP, yaw)
	var g := _ground(mid)
	var size := Vector3(length, MAZE_WALL_H, MAZE_WALL_T)
	var xf := Transform3D(basis, g + Vector3.UP * MAZE_WALL_H * 0.5)
	var m := _box(size, xf, _mat_wall, not passable)
	maze_walls.append(m)
	# 이음매: 뚫리는 벽은 가운데 줄이 위아래로 어긋나 있다(단서).
	var seam_off := 0.6 if passable else 0.0
	maze_seams.append(_box(Vector3(0.12, MAZE_WALL_H * 0.5, MAZE_WALL_T + 0.04), Transform3D(basis, g + Vector3.UP * (MAZE_WALL_H * 0.25 + seam_off)),
		_mat(Color(0.3, 0.3, 0.33), 0.9), not passable))
	if passable:
		pass_walls.append(m)
	else:
		solid_walls.append(_collider(size, xf))


## 막히지 않은(뚫리는 벽은 지나간다) 곧은 길인지: from에서 to로 가는 선이 뚫리지 않는 벽에 막히는지(시험·점검용)
func path_blocked(from: Vector3, to: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, CombatLayers.WORLD)
	return not space.intersect_ray(q).is_empty()


# --- 좌표가 튀는 발판 ---

func _build_hop_field() -> void:
	for i in BugLayout.HOP_COUNT:
		var spots := BugLayout.hop_spots(i)
		var ground_y := _ground(Vector2(spots[0].x, spots[0].z)).y
		var pad := HopPad.new().setup(spots[0] + Vector3.UP * ground_y, spots[1] + Vector3.UP * ground_y)
		pad.name = "HopPad%d" % i
		add_child(pad)
		hop_pads.append(pad)
	var top := BugLayout.hop_top()
	var gy := _ground(Vector2(top.x, top.z)).y
	hop_top = StaticBody3D.new()
	hop_top.name = "HopTop"
	hop_top.collision_layer = CombatLayers.WORLD
	hop_top.collision_mask = 0
	hop_top.position = top + Vector3.UP * gy
	var size := Vector3(BugLayout.HOP_TOP_SIZE, 0.5, BugLayout.HOP_TOP_SIZE)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = Vector3(0, -0.25, 0)
	hop_top.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = Vector3(0, -0.25, 0)
	mi.material_override = _mat(Color(0.85, 0.75, 0.3), 0.5)
	hop_top.add_child(mi)
	add_child(hop_top)


## 박자 시계로 모든 발판의 자리를 맞춘다. rider(플레이어)가 선 발판은 한 박자 더 기다려 준다(HopPad).
func update_hops(t: float, rider: Node3D = null) -> void:
	for pad in hop_pads:
		pad.update_clock(t, rider)


# --- 오류의 방 벽 ---

func _build_arena_walls() -> void:
	var r := BugLayout.ARENA
	var t := BugLayout.ARENA_WALL
	var h := BugLayout.ARENA_WALL_H
	var gate := BugLayout.ARENA_GATE
	var dark := _mat(Color(0.18, 0.17, 0.2), 0.8)
	var walls := [
		[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)],
		[Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y)],
		[Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y)],
		[Vector2(r.position.x, r.end.y), Vector2(gate.x - DOOR_W * 0.5, r.end.y)],
		[Vector2(gate.x + DOOR_W * 0.5, r.end.y), Vector2(r.end.x, r.end.y)],
	]
	for w: Array in walls:
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var mid := (a + b) * 0.5
		var horizontal := absf(a.y - b.y) < 0.01
		# 세로 벽이 귀퉁이를 덮는다(가로 벽은 문 자리를 좁히지 않게 늘리지 않는다).
		var size := Vector3(a.distance_to(b), h, t) if horizontal else Vector3(t, h, a.distance_to(b) + t)
		var xf := Transform3D(Basis(), Vector3(mid.x, _ground(mid).y + h * 0.5, mid.y))
		_box(size, xf, dark)
		_collider(size, xf)
	# 문 위를 막는다(문은 철창 IronGate가 맡는다).
	var lintel_h := h - DOOR_H
	var lxf := Transform3D(Basis(), Vector3(gate.x, _ground(gate).y + DOOR_H + lintel_h * 0.5, gate.y))
	_box(Vector3(DOOR_W + 0.2, lintel_h, t), lxf, dark)
	_collider(Vector3(DOOR_W + 0.2, lintel_h, t), lxf)
	# 문 위 깨진 글자 간판
	var l := Label3D.new()
	l.text = "오#류의 방 — 체@력바를 믿지 마"
	l.font_size = 72
	l.pixel_size = 0.007
	l.modulate = Color(1.0, 0.55, 1.0)
	l.transform = Transform3D(Basis(), Vector3(gate.x, _ground(gate).y + DOOR_H + 1.6, gate.y + t * 0.5 + 0.05))
	add_child(l)
	signs.append(l)
