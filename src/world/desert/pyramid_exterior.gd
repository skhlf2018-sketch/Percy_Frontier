class_name PyramidExterior
extends Node3D
## 세디아 북쪽 끝 「스핑크스의 뜰」에 선 대피라미드(바깥). 스핑크스는 이 안 미로 끝 방에 있다(PyramidWorld).
## - 기자의 대피라미드처럼 모래색 석회암 블록을 계단식으로 쌓은 사각뿔(옆면 기울기 약 52도). 꼭대기에 금빛 갓돌.
##   크기는 뜰 바닥 반경(DesertLayout.SPHINX_RADIUS)에 맞춘다(지역을 넓혀도 함께 커진다).
## - 남쪽 면 가운데에 돌 문루(입구). 입구의 문(RegionDoor)으로 들어가면 실내 구역 「대피라미드」로 옮긴다.
## - 입구 양옆에 오벨리스크와 화로, 남쪽 길 끝에 거점 「대피라미드 앞」(휴식·부활·저장).

## 옆면 기울기(기자의 대피라미드 약 51.8도)
const SLOPE_DEG := 51.8
## 층 높이(작은 피라미드)와 가장 큰 층 높이. 지역을 넓혀 피라미드가 커지면 층과 블록도 커져 블록 수가 비슷하게 유지된다.
const STEP_MIN := 1.2
const STEP_MAX := 3.2
## 블록 길이(층 높이에 대한 비)
const BLOCK_RATIO := 1.65
## 입구(문루) 크기
const OPENING := Vector2(3.4, 4.4)
const PORCH_DEPTH := 4.5
const PYLON_W := 2.4
const LIMESTONE := Color(0.87, 0.75, 0.55)
const SAND_STAIN := Color(0.78, 0.6, 0.4)

var desert: DesertWorld
var center := Vector3.ZERO
## 밑면 반쪽 너비, 높이, 층 수
var half_base: float = 22.0
var height: float = 28.0
var layers: int = 0
## 층 높이(m)
var step_height: float = STEP_MIN
var door: RegionDoor
var supply: SupplyPoint
## 입구 앞(밖으로 나온 사람이 서는 곳)
var porch_front := Vector3.ZERO

var _mat: ShaderMaterial
var _tunnel := AABB()


func setup(d: DesertWorld) -> void:
	desert = d
	name = "Pyramid"
	center = d.terrain.point_at(DesertLayout.SPHINX_CENTER)
	half_base = clampf(DesertLayout.SPHINX_RADIUS * 0.95, 16.0, 70.0)
	step_height = clampf(half_base / 19.0, STEP_MIN, STEP_MAX)
	var inset := step_height / tan(deg_to_rad(SLOPE_DEG))
	layers = int(floor(half_base / inset))
	height = layers * step_height


func _ready() -> void:
	if desert == null:
		return
	_mat = PyramidWorld._stone_material(2.4, 0.3)
	_mat.set_shader_parameter(&"detail", StructureTextures.get_texture(&"plaster"))
	_mat.set_shader_parameter(&"normal_depth", 1.1)
	_mat.set_shader_parameter(&"height_shade", 0.35)
	var face_z := center.z + half_base
	_tunnel = AABB(Vector3(center.x - OPENING.x * 0.5 - 0.3, center.y - 1.0, face_z - 2.4),
		Vector3(OPENING.x + 0.6, OPENING.y + 1.6, 2.6))
	_build_steps()
	_build_porch()
	_build_obelisks()
	_place_supply()


## 플레이어가 피라미드 밖(사막)에서 피라미드 쪽 방향을 찾을 때 쓰는 자리(x, z)
func marker_point() -> Vector2:
	return Vector2(center.x, center.z)


## 안에서 나오면 입구 앞에 선다(지형 높이에 맞춘다).
func arrival_transform() -> Transform3D:
	var p := porch_front + Vector3(0, 0, 3.0)
	var g := desert.terrain.point_at(Vector2(p.x, p.z))
	return Transform3D(Basis(), Vector3(p.x, maxf(g.y, center.y) + 0.15, p.z))


# --- 계단식 몸체 ---

func _build_steps() -> void:
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	b.default_bevel = 0.07
	var body := StaticBody3D.new()
	body.name = "PyramidColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5113
	var inset := half_base / float(layers)
	var depth := inset + 0.6
	# 밑동은 모래에 조금 묻힌다(지형이 고르지 않아도 틈이 보이지 않게 한 층 더 내린다).
	var base_y := center.y - step_height * 0.6
	for i in layers:
		var w := half_base - inset * i
		var y0 := base_y + step_height * i
		var cy := y0 + step_height * 0.5
		var weather := 1.0 - 0.18 * (1.0 - float(i) / float(layers))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(w * 2.0, step_height, w * 2.0)
		cs.shape = bs
		cs.position = Vector3(center.x, cy, center.z)
		body.add_child(cs)
		if w < 2.6:
			b.box(Vector3(center.x, cy, center.z), Vector3(w * 2.0, step_height, w * 2.0), _stone(rng, weather))
			continue
		# 네 면의 블록 띠: 남북 면은 모서리까지, 동서 면은 그 사이
		for side in 4:
			var along_len := w * 2.0 if side < 2 else (w - depth) * 2.0
			var n := maxi(1, int(round(along_len / (step_height * BLOCK_RATIO))))
			var bl := along_len / float(n)
			# 블록 경계: 홀수 층은 반 블록 어긋나게 쌓는다(줄눈이 위아래로 이어지지 않게).
			var cuts: Array[float] = [-along_len * 0.5]
			var first := bl * (0.5 if i % 2 == 1 and n > 1 else 1.0)
			var x := -along_len * 0.5 + first
			while x < along_len * 0.5 - 0.3:
				cuts.append(x)
				x += bl * rng.randf_range(0.85, 1.15)
			cuts.append(along_len * 0.5)
			for k in cuts.size() - 1:
				var t := (cuts[k] + cuts[k + 1]) * 0.5
				var blen := cuts[k + 1] - cuts[k]
				var jitter := rng.randf_range(-0.025, 0.04)
				var bh := step_height - rng.randf_range(0.0, 0.05)
				var pos := Vector3.ZERO
				var size := Vector3.ZERO
				match side:
					0:
						pos = Vector3(center.x + t, cy, center.z + w - depth * 0.5 + jitter)
						size = Vector3(blen - 0.03, bh, depth)
					1:
						pos = Vector3(center.x + t, cy, center.z - w + depth * 0.5 - jitter)
						size = Vector3(blen - 0.03, bh, depth)
					2:
						pos = Vector3(center.x + w - depth * 0.5 + jitter, cy, center.z + t)
						size = Vector3(depth, bh, blen - 0.03)
					_:
						pos = Vector3(center.x - w + depth * 0.5 - jitter, cy, center.z + t)
						size = Vector3(depth, bh, blen - 0.03)
				if _tunnel.intersects(AABB(pos - size * 0.5, size)):
					continue
				b.box(pos, size, _stone(rng, weather))
	var mi := MeshInstance3D.new()
	mi.name = "PyramidBody"
	mi.mesh = b.commit()
	mi.material_override = _mat
	mi.set_instance_shader_parameter(&"ground_y", center.y)
	add_child(mi)
	# 금빛 갓돌
	var cap := MeshInstance3D.new()
	cap.name = "Capstone"
	var cm := CylinderMesh.new()
	cm.radial_segments = 4
	cm.rings = 1
	cm.top_radius = 0.0
	cm.bottom_radius = 2.4
	cm.height = 2.6
	cap.mesh = cm
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.74, 0.34)
	gold.metallic = 0.85
	gold.roughness = 0.3
	cap.material_override = gold
	cap.rotation.y = PI * 0.25
	cap.position = Vector3(center.x, base_y + height + 1.3, center.z)
	add_child(cap)


static func _stone(rng: RandomNumberGenerator, weather: float) -> Color:
	var c := LIMESTONE.lerp(SAND_STAIN, rng.randf() * 0.35) * rng.randf_range(0.86, 1.06) * weather
	return Color(c.r, c.g, c.b, 1.0)


# --- 입구(문루) ---

func _build_porch() -> void:
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	b.default_bevel = 0.06
	var body := StaticBody3D.new()
	body.name = "PorchColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var face_z := center.z + half_base
	var front_z := face_z + PORCH_DEPTH
	var floor_y := desert.terrain.point_at(Vector2(center.x, front_z)).y
	floor_y = minf(floor_y, center.y + 0.6)
	var mid_z := face_z + PORCH_DEPTH * 0.5 - 1.0
	var depth := PORCH_DEPTH + 2.0
	var tall := OPENING.y + 2.6
	var col := LIMESTONE * 0.95
	for s: float in [-1.0, 1.0]:
		var px := center.x + s * (OPENING.x * 0.5 + PYLON_W * 0.5)
		var pos := Vector3(px, floor_y - 0.6 + tall * 0.5, mid_z)
		var size := Vector3(PYLON_W, tall + 1.2, depth)
		b.box(pos, size, Color(col, 1.0))
		PyramidWorld._add_box_shape(body, pos, size)
	# 상인방과 위의 처마
	var lintel_pos := Vector3(center.x, floor_y + OPENING.y + 0.9, mid_z)
	var lintel := Vector3(OPENING.x + 0.1, 1.8, depth)
	b.box(lintel_pos, lintel, Color(col * 0.97, 1.0))
	PyramidWorld._add_box_shape(body, lintel_pos, lintel)
	var cornice := Vector3(OPENING.x + PYLON_W * 2.0 + 0.8, 0.6, depth + 0.6)
	b.box(Vector3(center.x, floor_y + tall + 0.3 - 0.6 + 0.6, mid_z + 0.1), cornice, Color(col * 1.02, 1.0))
	# 통로 바닥과 안쪽 어둠
	b.box(Vector3(center.x, floor_y - 0.25, mid_z), Vector3(OPENING.x + 0.2, 0.5, depth), Color(0.7, 0.6, 0.45, 1.0))
	var mi := MeshInstance3D.new()
	mi.name = "Porch"
	mi.mesh = b.commit()
	mi.material_override = _mat
	mi.set_instance_shader_parameter(&"ground_y", floor_y)
	add_child(mi)
	var dark := MeshInstance3D.new()
	dark.name = "DoorDark"
	var qm := QuadMesh.new()
	qm.size = OPENING
	dark.mesh = qm
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.015, 0.01, 0.008)
	dark.material_override = dm
	dark.position = Vector3(center.x, floor_y + OPENING.y * 0.5, face_z - 1.2)
	add_child(dark)
	# 통로 안쪽 끝의 약한 횃불 빛
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.6, 0.3)
	glow.light_energy = 0.8
	glow.omni_range = 4.0
	glow.position = Vector3(center.x, floor_y + 2.4, face_z - 0.6)
	add_child(glow)
	porch_front = Vector3(center.x, floor_y, front_z)
	door = RegionDoor.new()
	door.name = "PyramidDoor"
	door.destination = RegionDB.PYRAMID
	door.door_prompt = "대피라미드 안으로 들어간다"
	door.door_label = "대피라미드"
	door.opening = Vector3(OPENING.x, OPENING.y, 2.4)
	door.position = Vector3(center.x, floor_y, face_z + 1.4)
	add_child(door)
	# 입구 양옆 화로(밤에 길잡이)
	for s: float in [-1.0, 1.0]:
		var at := Vector3(center.x + s * (OPENING.x * 0.5 + PYLON_W + 1.6), 0.0, front_z + 1.2)
		at.y = desert.terrain.point_at(Vector2(at.x, at.z)).y
		_brazier(at)


func _brazier(at: Vector3) -> void:
	var b := MeshKit.Builder.new()
	b.frustum(at, at + Vector3.UP * 1.1, 0.28, 0.2, 10, Color(0.55, 0.45, 0.33))
	b.frustum(at + Vector3.UP * 1.1, at + Vector3.UP * 1.45, 0.3, 0.55, 12, Color(0.3, 0.22, 0.16))
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	mi.material_override = MeshKit.solid_material()
	add_child(mi)
	var fire := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.6
	fire.mesh = sm
	fire.material_override = CombatFx.glow_material(Color(1.0, 0.55, 0.2), 3.0)
	fire.position = at + Vector3.UP * 1.6
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fire)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.3)
	l.light_energy = 2.2
	l.omni_range = 10.0
	l.position = at + Vector3.UP * 1.9
	add_child(l)


## 입구 양옆 오벨리스크
func _build_obelisks() -> void:
	var stone := DesertDecor.stone_material(Color(0.8, 0.68, 0.5))
	var body := StaticBody3D.new()
	body.name = "ObeliskColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	for s: float in [-1.0, 1.0]:
		var p2 := Vector2(center.x + s * (OPENING.x * 0.5 + PYLON_W + 5.0), center.z + half_base + PORCH_DEPTH + 4.0)
		var base := desert.terrain.point_at(p2)
		var h := 9.0
		var shaft := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.radial_segments = 4
		cm.rings = 1
		cm.top_radius = 0.6
		cm.bottom_radius = 1.0
		cm.height = h
		shaft.mesh = cm
		shaft.material_override = stone
		shaft.position = base + Vector3.UP * (h * 0.5 - 0.3)
		shaft.rotation.y = PI * 0.25
		add_child(shaft)
		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.radial_segments = 4
		tm.rings = 1
		tm.top_radius = 0.0
		tm.bottom_radius = 0.6
		tm.height = 1.0
		tip.mesh = tm
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(0.95, 0.75, 0.35)
		gold.metallic = 0.8
		gold.roughness = 0.35
		tip.material_override = gold
		tip.position = base + Vector3.UP * (h - 0.3 + 0.5)
		tip.rotation.y = PI * 0.25
		add_child(tip)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.6, h, 1.6)
		cs.shape = bs
		cs.position = shaft.position
		cs.rotation.y = PI * 0.25
		body.add_child(cs)


func _place_supply() -> void:
	supply = SupplyPoint.new()
	supply.name = "Supply_sphinx"
	supply.label_text = "대피라미드 앞"
	var at := DesertLayout.SPHINX_REST
	var to_center := DesertLayout.SPHINX_CENTER - at
	supply.rotation.y = atan2(to_center.x, to_center.y)
	supply.position = desert.terrain.point_at(at + Vector2(3.0, 0))
	add_child(supply)
