class_name PyramidWorld
extends RegionWorld
## 세디아의 실내 구역 「대피라미드」 안(RegionDB.PYRAMID). 사막의 피라미드 입구 문으로 들어온다.
## 설계는 PyramidLayout: 남쪽 입구 큰방 → 모래 미로(미라·사막 고블린·전갈·풍뎅이·석상 수호자) → 북쪽 스핑크스의 방.
## - 안은 어둡다. 벽의 횃불과 방의 화로가 빛을 낸다(PyramidDayNight는 해·달 없이 시계만 이어 간다).
## - 거점 둘: 입구 큰방 「피라미드 입구」(부활·저장), 스핑크스의 방 문 앞 「스핑크스의 방 앞」.
## - 보물상자 방 셋: 보물상자는 미믹이고, 깨어나면 들어온 문이 철창으로 잠긴다(TreasureRoom).
## - 지도는 미로 그림(1픽셀 = 0.5m)이고, 가 본 곳만 드러난다. 나침반의 보스 해골은 안에서는 보이지 않는다.

const MAP_REVEAL_RADIUS := 12.0
const MAP_PX := 0.5
## 다 쓰러진 미로 무리·미믹은 EncounterGroup.RESPAWN_SECONDS(등급별 10~30분)가 지나고, 플레이어가 이 거리보다 멀며
## 그 자리를 보고 있지 않을 때(미로 벽에 가리면 안 보인다) 다시 생긴다.
const RESPAWN_DISTANCE := 30.0
const TORCH_COLOR := Color(1.0, 0.6, 0.28)
const SANDSTONE := Color(0.8, 0.68, 0.5)
const STONE_DARK := Color(0.5, 0.42, 0.32)
## 문틀 둘레의 칠한 띠(옛 안료: 청금석 파랑·황토 빨강)
const PAINT_BLUE := Color(0.2, 0.34, 0.52)
const PAINT_RED := Color(0.6, 0.26, 0.16)
## 스핑크스의 방 문 앞 거점이 서는 칸
const ANTE_CELL := Vector2i(5, 6)

var layout: PyramidLayout
var arena: SphinxArena
## 사막으로 나가는 문
var exit_door: RegionDoor
var gate_supply: SupplyPoint
var ante_supply: SupplyPoint
var rooms: Array[TreasureRoom] = []
var maze_groups: Array[EncounterGroup] = []
var nav_region: NavigationRegion3D
## 스핑크스의 방 북쪽의 써디 정글 포탈(스핑크스를 쓰러뜨린 캐릭터에게만 보인다, JungleWorld.place_entry_portal)
var jungle_portal: RegionPortal

var _current_area: StringName = &""
var _area_timer: float = 0.0
var _map_texture: ImageTexture
var _lights: Array[OmniLight3D] = []
var _light_base: Array[float] = []
var _flames: Array[Node3D] = []
var _clock: float = 0.0
var _check: float = 0.0
var _baking: int = 0
var _player: Player
var _wall_mat: ShaderMaterial
var _floor_mat: ShaderMaterial
var _flame_mat: StandardMaterial3D


func _ready() -> void:
	layout = PyramidLayout.new()
	day_night = PyramidDayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	_wall_mat = ashlar_material(DesertTextures.ASHLAR_M, 0.45)
	_floor_mat = ashlar_material(3.2, 0.8)
	_build_structure()
	_build_hall()
	_build_torches()
	_build_rooms()
	arena = SphinxArena.new()
	var cd := PyramidLayout.door_point(PyramidLayout.CHAMBER_DOOR[0], PyramidLayout.CHAMBER_DOOR[1])
	var cn := PyramidLayout.door_normal(PyramidLayout.CHAMBER_DOOR[0], PyramidLayout.CHAMBER_DOOR[1])
	arena.setup_chamber(self, PyramidLayout.world_rect(PyramidLayout.CHAMBER), Vector3(cd.x, 0.0, cd.y), Vector3(cn.x, 0.0, cn.y))
	add_child(arena)
	jungle_portal = JungleWorld.place_entry_portal(self)
	_place_ante_supply()
	_place_encounters()
	register_contents()
	_bake_navigation()


# --- 재질 ---

## 다듬은 사암 돌 쌓기(벽·바닥·천장): 큰 돌 줄과 가는 줄눈, 이 빠진 모서리, 돌마다 다른 빛(DesertTextures.ashlar).
## 바닥 줄눈과 벽 밑동에는 바람에 날려 들어온 모래가 쌓인다(structure.gdshader의 sand, ground_y = 0).
static func ashlar_material(tile: float, sand: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = StructureKit.SHADER
	m.set_shader_parameter(&"detail", DesertTextures.get_texture(&"ashlar"))
	m.set_shader_parameter(&"tone", DesertTextures.get_texture(&"ashlar_tone"))
	m.set_shader_parameter(&"tile_m", tile)
	m.set_shader_parameter(&"normal_depth", 1.25)
	m.set_shader_parameter(&"height_shade", 0.5)
	m.set_shader_parameter(&"roughness_base", 0.9)
	m.set_shader_parameter(&"grime", 0.3)
	m.set_shader_parameter(&"moss", 0.0)
	m.set_shader_parameter(&"grime_color", Color(0.42, 0.32, 0.22))
	m.set_shader_parameter(&"sand", sand)
	m.set_shader_parameter(&"sand_color", DesertProps.SAND)
	return m


# --- 벽·바닥·천장 ---

func _build_structure() -> void:
	var body := StaticBody3D.new()
	body.name = "Structure"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var walls := MeshKit.Builder.new()
	walls.tangents = true
	walls.grain = false
	walls.default_bevel = 0.04
	var floors := MeshKit.Builder.new()
	floors.tangents = true
	floors.grain = false
	var rng := RandomNumberGenerator.new()
	rng.seed = PyramidLayout.SEED + 3
	var half := PyramidLayout.half_extent()
	# 바닥(한 판)
	var fsize := Vector3(half.x * 2.0 + 2.0, 0.6, half.y * 2.0 + 2.0)
	floors.box(Vector3(0, -0.3, 0), fsize, Color(0.6, 0.5, 0.37))
	_add_box_shape(body, Vector3(0, -0.3, 0), fsize)
	# 벽
	for run: Array in layout.wall_runs():
		var c: Vector2 = run[0]
		var dir: Vector2 = run[1]
		var length: float = run[2]
		var h: float = run[3]
		var size := Vector3(length, h, PyramidLayout.WALL_T) if absf(dir.x) > 0.5 else Vector3(PyramidLayout.WALL_T, h, length)
		var col := SANDSTONE * rng.randf_range(0.9, 1.06)
		walls.box(Vector3(c.x, h * 0.5, c.y), size, Color(col, 1.0))
		_add_box_shape(body, Vector3(c.x, h * 0.5, c.y), size)
	# 문 둘레(문설주·상인방)와 그 앞뒤의 돌 문틀(충돌 없음)
	var trims := DesertProps._builder()
	trims.default_bevel = 0.025
	for d: Array in layout.doors():
		var inner: Vector2i = d[0]
		var outer: Vector2i = d[1]
		for piece: Array in layout.door_pieces(inner, outer):
			var pc: Vector3 = piece[0]
			var ps: Vector3 = piece[1]
			walls.box(pc, ps, Color(STONE_DARK.lerp(SANDSTONE, 0.6), 1.0))
			_add_box_shape(body, pc, ps)
		_door_trim(trims, PyramidLayout.door_point(inner, outer), PyramidLayout.door_normal(inner, outer))
	# 천장: 구역마다 높이가 다르다(미로 5m, 입구 큰방 7m, 스핑크스의 방 12m).
	var maze_rect := PyramidLayout.world_rect(Rect2i(0, PyramidLayout.MAZE_ROWS.x, PyramidLayout.COLS,
		PyramidLayout.MAZE_ROWS.y - PyramidLayout.MAZE_ROWS.x + 1))
	for spec: Array in [[maze_rect, 5.0], [PyramidLayout.world_rect(PyramidLayout.HALL), 7.0],
			[PyramidLayout.world_rect(PyramidLayout.CHAMBER), 12.0]]:
		var r: Rect2 = spec[0]
		var y: float = spec[1]
		var center := Vector3(r.get_center().x, y + 0.4, r.get_center().y)
		var size := Vector3(r.size.x + 1.0, 0.8, r.size.y + 1.0)
		walls.box(center, size, Color(0.42, 0.35, 0.27, 1.0))
		_add_box_shape(body, center, size)
	_emit(walls, "Walls", _wall_mat)
	_emit(floors, "Floor", _floor_mat)
	DesertProps.emit(trims, &"carved", self, Transform3D.IDENTITY, 0.0, "DoorTrims")
	_build_sand_drifts(rng)


## 문 앞뒤 면의 돌 문틀: 도드라진 문설주 띠 둘과 상인방 띠(칠한 띠 두 줄), 위의 오목한 처마돌.
## c: 문 가운데(벽 두께의 가운데), n: 문을 지나는 방향(x, z)
static func _door_trim(b: MeshKit.Builder, c: Vector2, n: Vector2) -> void:
	var nn := Vector3(n.x, 0.0, n.y)
	var along := Vector3(-n.y, 0.0, n.x)
	var basis := Basis(along, Vector3.UP, nn)
	var w := PyramidLayout.DOOR_W
	var dh := PyramidLayout.DOOR_H
	var frame := Color(0.86, 0.74, 0.56)
	for f: float in [-1.0, 1.0]:
		var face := Vector3(c.x, 0.0, c.y) + nn * f * (PyramidLayout.WALL_T * 0.5 + 0.035)
		for s: float in [-1.0, 1.0]:
			b.box(face + along * s * (w * 0.5 + 0.16) + Vector3.UP * ((dh + 0.3) * 0.5), Vector3(0.32, dh + 0.3, 0.07), frame, basis)
			# 문설주의 칠한 세로 띠
			b.box(face + along * s * (w * 0.5 + 0.16) + nn * f * 0.04 + Vector3.UP * (dh * 0.5),
				Vector3(0.1, dh * 0.8, 0.012), PAINT_BLUE if s < 0.0 else PAINT_RED, basis, Color(0, 0, 0, 0), 0.0)
		b.box(face + Vector3.UP * (dh + 0.32), Vector3(w + 0.64, 0.5, 0.08), frame, basis)
		for k in 2:
			b.box(face + Vector3.UP * (dh + 0.2 + k * 0.22) + nn * f * 0.045, Vector3(w + 0.4, 0.07, 0.012),
				PAINT_BLUE if k == 0 else PAINT_RED, basis, Color(0, 0, 0, 0), 0.0)
		# 오목한 처마돌(위로 갈수록 앞으로 나온다)
		b.box(face + Vector3.UP * (dh + 0.66) + nn * f * 0.06, Vector3(w + 0.8, 0.18, 0.16), frame.darkened(0.05), basis)
		b.box(face + Vector3.UP * (dh + 0.8) + nn * f * 0.1, Vector3(w + 0.9, 0.1, 0.22), frame, basis)


func _emit(b: MeshKit.Builder, node_name: String, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = b.commit()
	mi.material_override = mat
	mi.set_instance_shader_parameter(&"ground_y", 0.0)
	add_child(mi)
	return mi


static func _add_box_shape(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	body.add_child(cs)


## 벽 밑에 쌓인 모래(장식, 충돌 없음)
func _build_sand_drifts(rng: RandomNumberGenerator) -> void:
	var b := MeshKit.Builder.new()
	for i in 40:
		var c := Vector2i(rng.randi_range(0, PyramidLayout.COLS - 1), rng.randi_range(0, PyramidLayout.ROWS - 1))
		if layout.kind(c) == PyramidLayout.Kind.SOLID:
			continue
		var p := PyramidLayout.cell_center(c) + Vector2(rng.randf_range(-1.8, 1.8), rng.randf_range(-1.8, 1.8))
		b.blob(Vector3(p.x, 0.0, p.y), rng.randf_range(0.6, 1.3), Color(0.78, 0.64, 0.44), 0.0, rng, 0.15,
			Vector3(1.6, 0.22, 1.2), 0.0, 0.05, 0.1)
	var mi := MeshInstance3D.new()
	mi.name = "SandDrifts"
	mi.mesh = b.commit()
	mi.material_override = MeshKit.solid_material()
	add_child(mi)


# --- 입구 큰방 ---

func _build_hall() -> void:
	var exit := PyramidLayout.exit_point()
	# 바깥 햇빛이 드는 문: 밝은 판과 빛
	var glow := MeshInstance3D.new()
	glow.name = "Daylight"
	var qm := QuadMesh.new()
	qm.size = Vector2(PyramidLayout.DOOR_W, PyramidLayout.DOOR_H)
	glow.mesh = qm
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(1.0, 0.9, 0.7)
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.88, 0.66)
	gm.emission_energy_multiplier = 2.5
	glow.material_override = gm
	glow.position = Vector3(exit.x, PyramidLayout.DOOR_H * 0.5, exit.y - PyramidLayout.WALL_T * 0.5 - 0.02)
	# 앞면(+Z)이 큰방 안쪽(북쪽, -Z)을 보게 돌린다.
	glow.rotation.y = PI
	add_child(glow)
	var frame := MeshKit.Builder.new()
	frame.tangents = true
	frame.grain = false
	frame.default_bevel = 0.05
	for s: float in [-1.0, 1.0]:
		frame.box(Vector3(exit.x + s * (PyramidLayout.DOOR_W * 0.5 + 0.35), 2.1, exit.y - 0.6), Vector3(0.7, 4.2, 0.6),
			Color(0.66, 0.55, 0.4))
	frame.box(Vector3(exit.x, 4.45, exit.y - 0.6), Vector3(PyramidLayout.DOOR_W + 1.6, 0.7, 0.7), Color(0.62, 0.52, 0.38))
	_emit(frame, "ExitFrame", _wall_mat)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.9, 0.72)
	light.light_energy = 2.4
	light.omni_range = 11.0
	light.position = Vector3(exit.x, 2.6, exit.y - 2.0)
	add_child(light)
	exit_door = RegionDoor.new()
	exit_door.name = "ExitDoor"
	exit_door.destination = RegionDB.SEDIA
	exit_door.door_prompt = "밖으로 나간다 · 세디아"
	exit_door.door_label = "출구 · 세디아"
	exit_door.position = Vector3(exit.x, 0.0, exit.y - 1.0)
	# 문 앞(+Z)이 큰방 안쪽(북쪽)을 본다.
	exit_door.rotation.y = PI
	add_child(exit_door)
	gate_supply = SupplyPoint.new()
	gate_supply.name = "Supply_pyramid_gate"
	gate_supply.label_text = "피라미드 입구"
	var hall := PyramidLayout.world_rect(PyramidLayout.HALL)
	gate_supply.position = Vector3(hall.position.x + 4.0, 0.0, hall.get_center().y + 1.0)
	gate_supply.rotation.y = 0.0
	add_child(gate_supply)


func _place_ante_supply() -> void:
	ante_supply = SupplyPoint.new()
	ante_supply.name = "Supply_sphinx_door"
	ante_supply.label_text = "스핑크스의 방 앞"
	var c := PyramidLayout.cell_center(ANTE_CELL)
	ante_supply.position = Vector3(c.x + 1.6, 0.0, c.y + 1.2)
	# 부활하면 남쪽(미로)을 본다.
	ante_supply.rotation.y = 0.0
	add_child(ante_supply)


# --- 횃불 ---

func _build_torches() -> void:
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flame_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	_flame_mat.albedo_texture = _flame_texture()
	_flame_mat.albedo_color = Color(1.0, 0.72, 0.4)
	var parts := MeshKit.Builder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = PyramidLayout.SEED + 7
	for z in PyramidLayout.ROWS:
		for x in PyramidLayout.COLS:
			var c := Vector2i(x, z)
			var k := layout.kind(c)
			if k == PyramidLayout.Kind.SOLID or k == PyramidLayout.Kind.CHAMBER:
				continue
			if k == PyramidLayout.Kind.MAZE and (x + z) % 2 != 0:
				continue
			if k == PyramidLayout.Kind.ROOM and layout.chest_point(layout.room_index(c)).distance_to(PyramidLayout.cell_center(c)) > 4.5:
				continue
			# 막힌 벽 쪽 하나에 건다.
			var dirs: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
			var start := rng.randi() % 4
			for i in 4:
				var d := dirs[(start + i) % 4]
				var n := c + d
				if layout.in_grid(n) and layout.kind(n) != PyramidLayout.Kind.SOLID and layout.is_open(c, n):
					continue
				var cc := PyramidLayout.cell_center(c)
				var wall := cc + Vector2(d) * (PyramidLayout.CELL * 0.5 - PyramidLayout.WALL_T * 0.5)
				_torch(parts, Vector3(wall.x, 2.7, wall.y), -Vector3(d.x, 0, d.y))
				break
	_emit_parts(parts, "TorchParts")


## 벽 횃불: 벽에 박은 쇠 받침판(징 둘)과 비스듬히 뻗은 팔, 쇠 고리 받침 잔에 꽂은 나무 자루와 송진 먹인 천 뭉치,
## 그 위의 불꽃(빛).
func _torch(parts: MeshKit.Builder, at: Vector3, out: Vector3) -> void:
	var side := out.cross(Vector3.UP).normalized()
	var basis := Basis(side, Vector3.UP, out)
	var iron := Color(0.16, 0.14, 0.13)
	# 받침판과 징
	parts.box(at + out * 0.015, Vector3(0.14, 0.34, 0.03), iron, basis, Color(0, 0, 0, 0), 0.01)
	for y: float in [-0.11, 0.11]:
		parts.box(at + out * 0.035 + Vector3.UP * y, Vector3(0.03, 0.03, 0.015), iron.lightened(0.15), basis, Color(0, 0, 0, 0), 0.006)
	# 팔(아래에서 비스듬히 받친다)과 잔
	var cup := at + out * 0.3 + Vector3.UP * 0.12
	parts.frustum(at + out * 0.03 - Vector3.UP * 0.1, cup - Vector3.UP * 0.05, 0.018, 0.018, 5, iron)
	parts.frustum(at + out * 0.03 + Vector3.UP * 0.08, cup - Vector3.UP * 0.02, 0.014, 0.014, 5, iron)
	parts.frustum(cup - Vector3.UP * 0.07, cup + Vector3.UP * 0.03, 0.035, 0.07, 8, iron, 0.0, 0.0, false)
	# 자루와 천 뭉치(불이 붙은 끝은 숯처럼 검다)
	var top := cup + Vector3.UP * 0.2 + out * 0.03
	parts.frustum(cup - Vector3.UP * 0.12, top, 0.028, 0.034, 7, Color(0.36, 0.24, 0.14))
	parts.frustum(top - Vector3.UP * 0.07, top + Vector3.UP * 0.05, 0.05, 0.042, 8, Color(0.08, 0.06, 0.05))
	_flame(top + Vector3.UP * 0.24, 0.46, 7.5, 2.1)


func _flame(at: Vector3, size: float, light_range: float, energy: float) -> void:
	var f := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size * 0.55, size)
	f.mesh = qm
	f.material_override = _flame_mat
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.position = at
	add_child(f)
	_flames.append(f)
	var l := OmniLight3D.new()
	l.light_color = TORCH_COLOR
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	l.position = at + Vector3.UP * 0.1
	add_child(l)
	_lights.append(l)
	_light_base.append(energy)


func _emit_parts(b: MeshKit.Builder, node_name: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = b.commit()
	mi.material_override = MeshKit.solid_material()
	add_child(mi)


static func _flame_texture() -> Texture2D:
	var img := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 32:
			# 물방울꼴 불꽃: 위(v = 0)는 뾰족하게 사라지고, 가운데 아래가 가장 넓고, 밑은 둥글게 사라진다.
			var u := (float(x) - 15.5) / 16.0
			var v := float(y) / 63.0
			var width := 0.9 * pow(sin(clampf(v, 0.0, 1.0) * PI * 0.94), 0.75) + 0.02
			var a := clampf(1.0 - absf(u) / maxf(width, 0.01), 0.0, 1.0)
			a *= smoothstep(0.0, 0.3, v) * (1.0 - smoothstep(0.8, 1.0, v))
			var core := clampf(1.0 - absf(u) / maxf(width * 0.5, 0.01), 0.0, 1.0) * smoothstep(0.45, 0.75, v) * (1.0 - smoothstep(0.85, 1.0, v))
			var col := Color(1.0, 0.45, 0.12).lerp(Color(1.0, 0.92, 0.7), core)
			img.set_pixel(x, y, Color(col, a * a))
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	_clock += delta
	for i in _lights.size():
		var n := sin(_clock * 9.0 + float(i) * 1.7) * 0.5 + sin(_clock * 23.0 + float(i) * 3.1) * 0.3
		_lights[i].light_energy = _light_base[i] * (0.9 + 0.1 * n)
	for i in _flames.size():
		_flames[i].scale = Vector3(1.0, 1.0 + 0.12 * sin(_clock * 14.0 + float(i)), 1.0)
	_respawn_cleared(delta)


# --- 보물상자 방 ---

func _build_rooms() -> void:
	for i in PyramidLayout.ROOMS.size():
		var door: Array = layout.room_doors[i]
		var inner: Vector2i = door[0]
		var outer: Vector2i = door[1]
		var dp := PyramidLayout.door_point(inner, outer)
		var dn := PyramidLayout.door_normal(inner, outer)
		var chest := layout.chest_point(i)
		var room := TreasureRoom.new()
		room.setup(i, PyramidLayout.world_rect(PyramidLayout.ROOMS[i]), Vector3(dp.x, 0.0, dp.y), Vector3(dn.x, 0.0, dn.y),
			Vector3(chest.x, 0.0, chest.y))
		add_child(room)
		rooms.append(room)
		_room_decor(i)


## 보물 방 장식: 금화 더미와 항아리(진짜 보물은 미믹을 쓰러뜨려야 나온다)
func _room_decor(i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = PyramidLayout.SEED + 31 * (i + 1)
	var r := PyramidLayout.world_rect(PyramidLayout.ROOMS[i])
	var b := MeshKit.Builder.new()
	var chest := layout.chest_point(i)
	for k in 6:
		var p := Vector2(rng.randf_range(r.position.x + 1.2, r.end.x - 1.2), rng.randf_range(r.position.y + 1.2, r.end.y - 1.2))
		if p.distance_to(chest) < 2.0:
			continue
		_jar(b, Vector3(p.x, 0.0, p.y), rng.randf_range(0.75, 1.15), rng)
	var mi := MeshInstance3D.new()
	mi.name = "RoomPots%d" % i
	mi.mesh = b.commit()
	mi.material_override = MeshKit.solid_material()
	add_child(mi)
	# 상자 둘레에 흘러넘친 금화 더미(작은 둔덕 몇 개)
	var heap := MeshKit.Builder.new()
	for k in 4:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.7, 1.3)
		heap.blob(Vector3(chest.x + cos(a) * d, 0.0, chest.y + sin(a) * d), rng.randf_range(0.18, 0.3), Color(0.95, 0.74, 0.32), 0.0, rng,
			0.25, Vector3(1.4, 0.35, 1.2), 0.0, 0.12, 0.3)
	# 상자 위에 금빛이 어린다(보물이 있는 것처럼 보여 다가가게 한다).
	var glint := OmniLight3D.new()
	glint.light_color = Color(1.0, 0.8, 0.45)
	glint.light_energy = 2.0
	glint.omni_range = 7.0
	glint.position = Vector3(chest.x, 2.4, chest.y)
	add_child(glint)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.72, 0.28)
	gold.metallic = 0.9
	gold.roughness = 0.3
	var hm := MeshInstance3D.new()
	hm.name = "GoldHeaps%d" % i
	hm.mesh = heap.commit()
	var heap_mat := gold.duplicate() as StandardMaterial3D
	heap_mat.metallic = 0.65
	heap_mat.roughness = 0.35
	heap_mat.vertex_color_use_as_albedo = true
	heap_mat.vertex_color_is_srgb = true
	heap_mat.albedo_color = Color.WHITE
	heap_mat.normal_enabled = true
	heap_mat.normal_texture = CreatureMaterials.normal_texture(&"scale")
	heap_mat.normal_scale = 0.8
	heap_mat.uv1_triplanar = true
	heap_mat.uv1_world_triplanar = true
	heap_mat.uv1_scale = Vector3(6, 6, 6)
	hm.material_override = heap_mat
	add_child(hm)
	for k in 14:
		var coin := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.07
		cm.bottom_radius = 0.07
		cm.height = 0.02
		cm.radial_segments = 10
		coin.mesh = cm
		coin.material_override = gold
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.6, 1.4)
		coin.position = Vector3(chest.x + cos(a) * d, 0.01 + rng.randf() * 0.02, chest.y + sin(a) * d)
		coin.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))
		add_child(coin)


## 토기 항아리(원점 = 바닥 가운데): 좁은 굽 → 불룩한 몸통 → 목 → 벌어진 입술, 어깨의 칠한 띠(검은 띠·붉은 띠)
static func _jar(b: MeshKit.Builder, at: Vector3, k: float, rng: RandomNumberGenerator) -> void:
	var clay := Color(0.66, 0.42, 0.26) * rng.randf_range(0.9, 1.08)
	var prof: Array[Vector2] = [Vector2(0.0, 0.1), Vector2(0.05, 0.13), Vector2(0.18, 0.22), Vector2(0.42, 0.27), Vector2(0.62, 0.25),
		Vector2(0.74, 0.17), Vector2(0.82, 0.1), Vector2(0.9, 0.11), Vector2(0.94, 0.14)]
	for j in prof.size() - 1:
		var y0 := prof[j].x * k
		var y1 := prof[j + 1].x * k
		var col := clay
		if j == 4:
			col = Color(0.14, 0.1, 0.08)
		elif j == 3:
			col = clay.lerp(Color(0.55, 0.2, 0.12), 0.6)
		b.frustum(at + Vector3.UP * y0, at + Vector3.UP * y1, prof[j].y * k, prof[j + 1].y * k, 14, col, 0.0, 0.0, false)
	b.disc(at + Vector3.UP * 0.9 * k, 0.1 * k, 12, Color(0.08, 0.05, 0.04), Vector3.UP)


# --- 미로의 무리 ---

func _place_encounters() -> void:
	for spec: Array in PyramidLayout.ENCOUNTERS:
		var c := Vector2i(int(spec[0]), int(spec[1]))
		var mix: Array = spec[2]
		var g := EncounterGroup.new()
		g.name = "Enc_%d_%d" % [c.x, c.y]
		g.mix = mix
		var total := 0
		for m: Array in mix:
			total += int(m[1])
		g.spread = 1.6 if total > 1 else 0.0
		g.drop_height = 1.5
		var p := PyramidLayout.cell_center(c)
		g.position = Vector3(p.x, 0.0, p.y)
		g.rotation.y = float(c.x * 7 + c.y * 13) * 0.37
		add_child(g)
		maze_groups.append(g)


## 다 쓰러진 무리(미로·보물상자 방)는 한참 뒤, 플레이어가 멀리 있고 보고 있지 않을 때 다시 나타난다.
func _respawn_cleared(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or _player == null or not is_instance_valid(_player):
		return
	_check = 1.0
	var now := GameState.play_time
	for g in respawn_groups():
		g.update_wiped(now)
		if g.respawn_due(now) and not g.seen_by(_player, RESPAWN_DISTANCE):
			g.reset()


## 시간이 지나 다시 생기는 무리: 미로의 무리와 보물상자 방의 미믹
func respawn_groups() -> Array[EncounterGroup]:
	var out: Array[EncounterGroup] = maze_groups.duplicate()
	for r in rooms:
		if r.group:
			out.append(r.group)
	return out


func _bake_navigation() -> void:
	nav_region = NavigationRegion3D.new()
	nav_region.name = "Navigation"
	add_child(nav_region)
	# 구운 메시를 지도에 넣는 계산을 주 스레드에서 한다(RegionEncounters와 같다). 백그라운드 갱신으로 두면 구운 영역이 지도에
	# 들어오지 않아 길이 비어 소환수·몬스터가 기둥·왕좌 뒤에서 곧장 걸어가다 걸려 멈춘다(주임 검사 0.10.0).
	NavigationServer3D.region_set_use_async_iterations(nav_region.get_region_rid(), RegionEncounters.ASYNC_REGIONS)
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = CombatLayers.WORLD
	nm.agent_radius = 0.5
	nm.agent_height = 1.6
	nm.agent_max_climb = 0.4
	var half := PyramidLayout.half_extent()
	nm.filter_baking_aabb = AABB(Vector3(-half.x - 1.0, -2.0, -half.y - 1.0), Vector3(half.x * 2.0 + 2.0, 6.0, half.y * 2.0 + 2.0))
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, source, self)
	_baking = 1
	NavigationServer3D.bake_from_source_geometry_data_async(nm, source, func() -> void:
		if is_instance_valid(nav_region):
			nav_region.navigation_mesh = nm
		_baking = 0)


func is_baked() -> bool:
	return _baking == 0 and nav_region != null and nav_region.navigation_mesh != null


# --- 지역 공통(RegionWorld) ---

func region_id() -> StringName:
	return RegionDB.PYRAMID


func area_labels() -> Dictionary:
	var out := {
		&"pyramid_gate": PyramidLayout.world_rect(PyramidLayout.HALL).get_center(),
		&"pyramid_maze": PyramidLayout.cell_center(Vector2i(5, 10)),
		&"sphinx_chamber": PyramidLayout.world_rect(PyramidLayout.CHAMBER).get_center(),
		&"treasure_room": PyramidLayout.world_rect(PyramidLayout.ROOMS[0]).get_center(),
	}
	return out


func area_at(p: Vector2) -> StringName:
	var c := PyramidLayout.cell_at(p)
	match layout.kind(c):
		PyramidLayout.Kind.HALL:
			return &"pyramid_gate"
		PyramidLayout.Kind.CHAMBER:
			return &"sphinx_chamber"
		PyramidLayout.Kind.ROOM:
			return &"treasure_room"
	return &"pyramid_maze"


func current_area() -> StringName:
	return _current_area


func map_half_size() -> float:
	var h := PyramidLayout.half_extent()
	return ceilf(maxf(h.x, h.y) / 5.0) * 5.0


func map_reveal_radius() -> float:
	return MAP_REVEAL_RADIUS


func ground_point(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y)


func boss_bar_state() -> Dictionary:
	return arena.boss_bar_state() if arena else {}


func default_respawn() -> Transform3D:
	return gate_supply.respawn_transform() if gate_supply else Transform3D.IDENTITY


## 사막에서 들어오면 출구 문 앞(큰방 안쪽)에, 밀림에서 돌아오면 스핑크스의 방 포탈 앞에 선다.
func arrival_transform(from_region: StringName) -> Transform3D:
	if from_region == RegionDB.JUNGLE and jungle_portal:
		return jungle_portal.exit_transform()
	return exit_door.exit_transform() if exit_door else default_respawn()


func arrival_point(from_region: StringName) -> SupplyPoint:
	if from_region == RegionDB.JUNGLE and ante_supply:
		return ante_supply
	return gate_supply


func reset_all_encounters() -> void:
	super.reset_all_encounters()
	if arena:
		arena.reset_if_idle()


func track_player(player: Player) -> void:
	if player == null:
		return
	_player = player
	arena.player = player
	var p := Vector2(player.global_position.x, player.global_position.z)
	_area_timer -= get_process_delta_time()
	if _area_timer <= 0.0:
		_area_timer = 0.4
		GameState.reveal_map(p, MAP_REVEAL_RADIUS)
		var area := area_at(p)
		if area != _current_area:
			_current_area = area
			area_entered.emit(area, String(PyramidLayout.AREAS[area]))


## 지도 바탕 그림: 바닥은 모래빛 돌, 벽은 짙게, 문은 금빛, 바깥은 어둡다.
func map_texture() -> ImageTexture:
	if _map_texture:
		return _map_texture
	var half := map_half_size()
	var n := int(half * 2.0 / MAP_PX)
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var outside := Color(0.07, 0.055, 0.04)
	var floor_col := Color(0.66, 0.55, 0.38)
	var wall_col := Color(0.24, 0.18, 0.12)
	var cell := PyramidLayout.CELL
	var hw := PyramidLayout.WALL_T * 0.5
	for py in n:
		for px in n:
			var p := Vector2(-half + (px + 0.5) * MAP_PX, -half + (py + 0.5) * MAP_PX)
			var c := PyramidLayout.cell_at(p)
			var k := layout.kind(c)
			if k == PyramidLayout.Kind.SOLID:
				img.set_pixel(px, py, outside)
				continue
			var col := floor_col
			match k:
				PyramidLayout.Kind.CHAMBER:
					col = Color(0.72, 0.6, 0.38)
				PyramidLayout.Kind.ROOM:
					col = Color(0.74, 0.62, 0.36)
				PyramidLayout.Kind.HALL:
					col = Color(0.7, 0.6, 0.44)
			var cc := PyramidLayout.cell_center(c)
			var local := p - cc
			var wall := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var edge_d := cell * 0.5 - (local.x * d.x + local.y * d.y)
				if edge_d > hw:
					continue
				var nb := c + d
				if not (layout.in_grid(nb) and layout.kind(nb) != PyramidLayout.Kind.SOLID and layout.is_open(c, nb)):
					wall = true
				elif layout.kind(nb) != k:
					# 문: 문 폭 밖은 벽
					var along := absf(local.y) if d.x != 0 else absf(local.x)
					if along > PyramidLayout.DOOR_W * 0.5:
						wall = true
			img.set_pixel(px, py, wall_col if wall else col)
	_map_texture = ImageTexture.create_from_image(img)
	return _map_texture
