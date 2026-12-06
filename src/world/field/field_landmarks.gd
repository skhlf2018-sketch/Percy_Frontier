class_name FieldLandmarks
extends Node3D
## 멀리서도 알아볼 수 있는 장소(기획서 §4.1, §23.2): 강하선 잔해(시작 지점), 북쪽 야영지, 고목,
## 무너진 감시탑(오를 수 있는 전망 지점), 강을 건너는 나무다리, 넓어진 땅의 새 장소(흰돌 구릉의 선돌,
## 바람 언덕의 돌무더기, 동굴 어귀, 갈대 호수의 나루, 남쪽 고블린 야영지), 갈림길 이정표.
## 안전 거점 비콘(공명 이동 거점)도 여기서 놓는다.

## 비콘 이름
const BEACON_NAMES := {
	&"bridge": "다리 어귀", &"meadow": "북동 초원", &"stone_hills": "흰돌 구릉", &"reed_lake": "갈대 호숫가",
	&"wind_hill": "바람 언덕",
}

var terrain: FieldTerrain
var layout: FieldLayout
## 안전 거점(이름 → SupplyPoint)
var supply_points: Dictionary = {}
var spots: Dictionary = {}

var _solid := MeshKit.Builder.new()
## 재질별 조립기(나무·돌·금속판·쇠붙이)
var _set := StructureKit.Set.new()
var _wood: MeshKit.Builder = _set.of(&"wood")
var _stone: MeshKit.Builder = _set.of(&"stone")
var _panel: MeshKit.Builder = _set.of(&"panel")
var _iron: MeshKit.Builder = _set.of(&"iron")
var _body: StaticBody3D
var _fire_lights: Array[OmniLight3D] = []
var _time: float = 0.0


func build(field_terrain: FieldTerrain, field_layout: FieldLayout) -> void:
	terrain = field_terrain
	layout = field_layout
	_body = StaticBody3D.new()
	_body.name = "LandmarkColliders"
	_body.collision_layer = CombatLayers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	_build_drop_site()
	_build_camp()
	_build_old_tree()
	_build_watchtower()
	_build_bridge()
	_build_beacons()
	_build_signposts()
	_build_stone_circle()
	_build_wind_cairn()
	_build_cave_mouth()
	_build_reed_lake()
	_build_goblin_camp()
	var mi := MeshInstance3D.new()
	mi.name = "LandmarkMesh"
	mi.mesh = _solid.commit()
	mi.material_override = MeshKit.solid_material()
	add_child(mi)
	_set.emit(self, "Landmark")


func _process(delta: float) -> void:
	_time += delta
	for i in _fire_lights.size():
		_fire_lights[i].light_energy = 1.5 + sin(_time * 11.0 + i) * 0.25 + sin(_time * 27.0 + i * 2.0) * 0.12


func _ground(p: Vector2) -> Vector3:
	return terrain.point_at(p)


func _collider(shape: Shape3D, xform: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xform
	_body.add_child(cs)


func _box_collider(size: Vector3, xform: Transform3D) -> void:
	var b := BoxShape3D.new()
	b.size = size
	_collider(b, xform)


func _label(text: String, pos: Vector3, size: int = 56) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color(0.95, 0.95, 0.9)
	l.position = pos
	add_child(l)


func _supply(id: String, label: String, pos: Vector3, yaw: float) -> SupplyPoint:
	var sp := SupplyPoint.new()
	sp.name = "Supply_" + id
	sp.label_text = label
	sp.position = pos
	sp.rotation.y = yaw
	add_child(sp)
	supply_points[id] = sp
	return sp


func _fire(pos: Vector3, scale: float = 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 3.0 + pos.z)
	for i in 5:
		var a := TAU * float(i) / 5.0
		var from := pos + Vector3(cos(a), 0.05, sin(a)) * 0.55 * scale
		_wood.frustum(from, pos + Vector3.UP * 0.15, 0.07 * scale, 0.05 * scale, 6, Color(0.3, 0.2, 0.12, 0.0))
	for i in 7:
		var a := TAU * float(i) / 7.0
		_stone.blob(pos + Vector3(cos(a), 0.0, sin(a)) * 0.75 * scale, 0.17 * scale, Color(0.4, 0.39, 0.37, 0.0), 0.0, rng, 0.2)
	var flame := MeshInstance3D.new()
	var b := MeshKit.Builder.new()
	b.blob(pos + Vector3.UP * 0.3 * scale, 0.32 * scale, Color(1.0, 0.55, 0.18, 0.0), 0.0, rng, 0.3, Vector3(0.8, 1.4, 0.8))
	flame.mesh = b.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.6, 0.2)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.5, 0.15)
	m.emission_energy_multiplier = 4.0
	flame.material_override = m
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.28)
	l.omni_range = 9.0 * scale
	l.position = pos + Vector3.UP * 0.8
	add_child(l)
	_fire_lights.append(l)
	var smoke := CPUParticles3D.new()
	smoke.amount = 14
	smoke.lifetime = 4.0
	smoke.position = pos + Vector3.UP * 0.6 * scale
	smoke.direction = Vector3.UP
	smoke.spread = 12.0
	smoke.gravity = Vector3(0.25, 0.4, 0.0)
	smoke.initial_velocity_min = 0.6
	smoke.initial_velocity_max = 1.0
	smoke.scale_amount_min = 0.5 * scale
	smoke.scale_amount_max = 1.2 * scale
	var sm := SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	sm.radial_segments = 6
	sm.rings = 3
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.35, 0.35, 0.35, 0.25)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = smat
	smoke.mesh = sm
	add_child(smoke)


# --- 강하선 잔해: 새 게임 시작 지점 ---

func _build_drop_site() -> void:
	var c := _ground(FieldLayout.DROP_SITE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var hull := Color(0.78, 0.8, 0.82)
	var stripe := Color(0.92, 0.5, 0.18)
	# 동체: 땅에 비스듬히 박힌 원통
	var yaw := 0.5
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.22) * Basis(Vector3.FORWARD, 0.15)
	var nose := c + basis * Vector3(0, 1.2, -5.0)
	var tail := c + basis * Vector3(0, 1.6, 4.5)
	# 금속판 동체(판 이음매·리벳 결), 꼬리 쪽은 그을려 어둡다.
	var scorch := hull.lerp(Color(0.22, 0.2, 0.19), 0.55)
	var segs := 6
	for i in segs:
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var col := scorch.lerp(hull, smoothstep(0.0, 0.7, t0))
		_panel.frustum(tail.lerp(nose, t0), tail.lerp(nose, t1), lerpf(1.7, 1.2, t0), lerpf(1.7, 1.2, t1), 20,
			Color(col, 0.0), 0.0, 0.0, false)
	_panel.disc(tail, 1.7, 20, Color(scorch * 0.8, 0.0), basis.z)
	_panel.frustum(nose, nose + basis * Vector3(0, -0.2, -1.6), 1.2, 0.3, 20, Color(hull * 0.9, 0.0), 0.0, 0.0, true)
	_panel.frustum(tail + basis * Vector3(0, 0, 0.1), tail + basis * Vector3(0, 0, -0.9), 1.75, 1.75, 20, Color(stripe, 0.0), 0.0, 0.0, false)
	# 동체를 두른 보강 띠
	for t: float in [0.3, 0.55, 0.8]:
		var q := tail.lerp(nose, t)
		var r := lerpf(1.7, 1.2, t) + 0.05
		_iron.frustum(q - basis.z * 0.09, q + basis.z * 0.09, r, r, 20, Color(0.32, 0.32, 0.34, 0.0), 0.0, 0.0, false)
	# 점검 뚜껑과 환기구
	for i in 3:
		var q := tail.lerp(nose, 0.25 + i * 0.22)
		var up := basis.y.rotated(basis.z, -0.5 + i * 0.4)
		var r := lerpf(1.7, 1.2, 0.25 + i * 0.22)
		_panel.box(q + up * r, Vector3(0.7, 0.06, 0.9), hull * 0.7, Basis.looking_at(basis.z, up).rotated(up, 0.0))
	# 부러진 날개(뜯긴 끝)와 엔진
	_panel.box(c + basis * Vector3(2.6, 1.3, 1.0), Vector3(3.6, 0.18, 2.2), hull * 0.85, basis * Basis(Vector3.FORWARD, -0.35))
	_panel.box(c + basis * Vector3(4.5, 0.62, 1.3), Vector3(0.8, 0.14, 1.1), scorch * 0.7, basis * Basis(Vector3.FORWARD, -0.55) * Basis(Vector3.UP, 0.4))
	_panel.box(c + basis * Vector3(-3.4, 0.4, 2.4), Vector3(2.8, 0.18, 2.0), hull * 0.75, Basis(Vector3.UP, 1.4) * Basis(Vector3.FORWARD, 0.9))
	_iron.frustum(tail + basis * Vector3(0, 0, 0.2), tail + basis * Vector3(0, 0, 1.6), 0.9, 1.1, 16, Color(0.3, 0.3, 0.32, 0.0), 0.0, 0.0, false)
	_iron.frustum(tail + basis * Vector3(0, 0, 1.6), tail + basis * Vector3(0, 0, 1.75), 1.1, 1.18, 16, Color(0.18, 0.17, 0.17, 0.0), 0.0, 0.0, false)
	_solid.disc(tail + basis * Vector3(0, 0, 1.0), 0.95, 16, Color(0.05, 0.05, 0.05, 0.0), basis.z)
	# 창(조종석): 틀과 유리
	_panel.box(nose + basis * Vector3(0, 0.72, 0.4), Vector3(1.5, 0.52, 1.3), hull * 0.6, basis)
	_solid.box(nose + basis * Vector3(0, 0.76, 0.4), Vector3(1.36, 0.5, 1.16), Color(0.12, 0.2, 0.26), basis)
	_box_collider(Vector3(3.4, 3.2, 10.5), Transform3D(basis, c + basis * Vector3(0, 1.4, -0.3)))
	# 흩어진 잔해와 불길
	for i in 9:
		var a := rng.randf() * TAU
		var d := rng.randf_range(5.0, 12.0)
		var p := _ground(FieldLayout.DROP_SITE + Vector2(cos(a), sin(a)) * d)
		var s := rng.randf_range(0.3, 0.9)
		_panel.box(p + Vector3.UP * s * 0.3, Vector3(s * 1.4, s * 0.4, s), hull * rng.randf_range(0.55, 0.9),
			Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5)))
	_fire(c + basis * Vector3(2.0, 0.2, 5.5), 0.8)
	# 땅이 패인 자국
	for i in 6:
		var p := _ground(FieldLayout.DROP_SITE + Vector2(-2.0 - i * 2.2, -3.0 - i * 1.4))
		_solid.box(p + Vector3.UP * 0.02, Vector3(2.0, 0.08, 1.4), Color(0.3, 0.24, 0.17), Basis(Vector3.UP, yaw + 0.2))
	# 공명 장치가 자동으로 펼친 보급 비콘(첫 안전 거점)
	var beacon_pos := _ground(FieldLayout.DROP_SITE + Vector2(7.0, 6.0))
	_supply("drop_site", "강하 지점 비콘", beacon_pos, PI * 0.5)
	# 잔해를 등지고 길이 시작되는 동쪽을 바라본다(잔해는 왼쪽 뒤로 보인다).
	var start := FieldLayout.DROP_SITE + Vector2(13.0, 2.0)
	var look := Vector2(1.0, 0.25).normalized()
	spots["new_game"] = Transform3D(Basis(Vector3.UP, atan2(-look.x, -look.y)), _ground(start) + Vector3.UP * 0.1)


# --- 북쪽 야영지 ---

func _build_camp() -> void:
	var c := _ground(FieldLayout.CAMP)
	var tent := Color(0.62, 0.55, 0.4)
	for i in 2:
		var a := PI * 0.3 + i * PI * 0.9
		var p := c + Vector3(cos(a), 0.0, sin(a)) * 4.2
		var basis := Basis(Vector3.UP, a + PI * 0.5)
		var w := 1.5
		var l := 2.6
		var h := 1.6
		var pts: Array[Vector3] = [
			p + basis * Vector3(-w, 0, -l), p + basis * Vector3(w, 0, -l), p + basis * Vector3(0, h, -l),
			p + basis * Vector3(-w, 0, l), p + basis * Vector3(w, 0, l), p + basis * Vector3(0, h, l),
		]
		_solid.quad(pts[0], pts[3], pts[5], pts[2], Color(tent, 0.0), basis * Vector3(-1, 0.6, 0))
		_solid.quad(pts[1], pts[4], pts[5], pts[2], Color(tent * 0.9, 0.0), basis * Vector3(1, 0.6, 0))
		_solid.tri(pts[0], pts[1], pts[2], Color(tent * 0.8, 0.0), basis * Vector3(0, 0, -1))
		_box_collider(Vector3(w * 2.0, h, l * 2.0), Transform3D(basis, p + Vector3.UP * h * 0.5))
	_fire(c + Vector3(0.0, 0.05, 0.0), 1.0)
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.4
		var p := c + Vector3(cos(a), 0.25, sin(a)) * 2.2
		var basis := Basis(Vector3.UP, a + PI * 0.5)
		_wood.frustum(p - basis.x * 0.9, p + basis.x * 0.9, 0.22, 0.22, 10, Color(0.38, 0.28, 0.18, 0.0))
	_supply("camp", "북쪽 야영지", c + Vector3(-3.5, 0.0, 3.0), PI * 0.8)


# --- 고목 ---

func _build_old_tree() -> void:
	var c := _ground(FieldLayout.OLD_TREE) - Vector3.UP * 0.3
	var mi := MeshInstance3D.new()
	mi.name = "OldTree"
	mi.mesh = TreeKit.ancient(1)
	mi.material_override = TreeKit.material()
	mi.position = c
	add_child(mi)
	var cyl := CylinderShape3D.new()
	cyl.radius = 2.2
	cyl.height = 14.0
	_collider(cyl, Transform3D(Basis.IDENTITY, c + Vector3.UP * 7.0))
	spots["old_tree"] = Transform3D(Basis.IDENTITY, c + Vector3(0, 0.3, 6.0))


# --- 무너진 감시탑(전망 지점) ---

func _build_watchtower() -> void:
	var c := _ground(FieldLayout.WATCHTOWER)
	var stone := Color(0.55, 0.53, 0.49)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var sides := 8
	var radius := 3.6
	var floor_y := 4.0
	# 경사로가 올라오는 쪽이 입구다(위층 난간이 없다).
	var ramp_dir := Vector3(0.38, 0, 0.92).normalized()
	var ramp_angle_y := fposmod(atan2(ramp_dir.z, ramp_dir.x), TAU)
	var gap := int(floor(ramp_angle_y / (TAU / float(sides)))) % sides
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var p0 := c + Vector3(cos(a0), 0, sin(a0)) * radius
		var p1 := c + Vector3(cos(a1), 0, sin(a1)) * radius
		var mid := (p0 + p1) * 0.5
		var len := p0.distance_to(p1)
		var basis := Basis(Vector3.UP, atan2(p1.x - p0.x, p1.z - p0.z) + PI * 0.5)
		var h := floor_y
		if i != gap:
			# 대부분은 허리 높이의 난간만 남고, 두 군데만 기둥처럼 높게 남았다.
			var tall := i == (gap + 3) % sides or i == (gap + 5) % sides
			h = floor_y + (rng.randf_range(2.2, 3.4) if tall else 1.05 + rng.randf_range(0.0, 0.25))
		_stone.box(mid + Vector3.UP * h * 0.5, Vector3(len + 0.1, h, 0.6), stone * rng.randf_range(0.9, 1.08), basis)
		# 벽 위 갓돌
		_stone.box(mid + Vector3.UP * (h + 0.06), Vector3(len + 0.2, 0.14, 0.72), stone * 0.92, basis)
		_box_collider(Vector3(len + 0.1, h, 0.6), Transform3D(basis, mid + Vector3.UP * h * 0.5))
	# 위층 바닥과 경사로(무너진 돌무더기)
	_stone.box(c + Vector3.UP * (floor_y - 0.2), Vector3(radius * 1.8, 0.4, radius * 1.8), stone * 0.85)
	_box_collider(Vector3(radius * 1.8, 0.4, radius * 1.8), Transform3D(Basis.IDENTITY, c + Vector3.UP * (floor_y - 0.2)))
	var ramp_len := 9.0
	var ramp_angle := atan2(floor_y, ramp_len - 1.0)
	var ramp_basis := Basis(Vector3.UP, atan2(ramp_dir.x, ramp_dir.z)) * Basis(Vector3.RIGHT, ramp_angle)
	var ramp_center := c + ramp_dir * (radius + ramp_len * 0.42) + Vector3.UP * (floor_y * 0.45)
	_stone.box(ramp_center, Vector3(2.4, 0.5, ramp_len), stone * 0.75, ramp_basis)
	_box_collider(Vector3(2.4, 0.5, ramp_len), Transform3D(ramp_basis, ramp_center))
	for i in 10:
		var p := ramp_center + ramp_basis * Vector3(rng.randf_range(-1.3, 1.3), 0.3, rng.randf_range(-4.0, 4.0))
		_stone.blob(p, rng.randf_range(0.25, 0.5), Color(stone * 0.8, 0.0), 0.0, rng, 0.3)
	# 무너진 벽 조각
	for i in 7:
		var a := rng.randf() * TAU
		var p := _ground(FieldLayout.WATCHTOWER + Vector2(cos(a), sin(a)) * rng.randf_range(5.0, 9.0))
		var s := rng.randf_range(0.5, 1.1)
		_stone.box(p + Vector3.UP * s * 0.3, Vector3(s * 1.2, s * 0.6, s * 0.8), stone * 0.85, Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)))
	spots["watchtower_top"] = Transform3D(Basis.IDENTITY, c + Vector3.UP * floor_y)


# --- 나무다리 ---

func _build_bridge() -> void:
	# 길을 따라가며 강에서 16m 떨어진 양쪽 지점을 찾는다.
	var samples: Array[Vector2] = []
	var road := layout.road_line()
	for i in road.size() - 1:
		var a: Vector2 = road[i]
		var b: Vector2 = road[i + 1]
		var steps := int(a.distance_to(b) / 0.5)
		for s in steps:
			samples.append(a.lerp(b, float(s) / float(steps)))
	var west := Vector2.INF
	var east := Vector2.INF
	var crossed := false
	for p in samples:
		var d := layout.distance_to_river(p)
		if not crossed:
			if d > 15.5:
				west = p
			elif d < 2.0:
				crossed = true
		elif d > 15.5:
			east = p
			break
	if west == Vector2.INF or east == Vector2.INF:
		push_warning("다리 위치를 찾지 못했습니다.")
		return
	var a3 := _ground(west) + Vector3.UP * 0.12
	var b3 := _ground(east) + Vector3.UP * 0.12
	var dir := b3 - a3
	var len := dir.length()
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var basis := Basis.looking_at(dir.normalized(), Vector3.UP)
	var mid := (a3 + b3) * 0.5
	var wood := Color(0.47, 0.35, 0.22)
	var deck_basis := basis
	# 바닥: 받침 들보 셋 위에 가로 판자를 하나씩 깐다(판자마다 색과 높이가 조금씩 다르다).
	for sx: float in [-1.2, 0.0, 1.2]:
		_wood.box(mid + deck_basis.x * sx - deck_basis.y * 0.2, Vector3(0.26, 0.24, len + 0.6), wood * 0.62, deck_basis)
	var prng := RandomNumberGenerator.new()
	prng.seed = 7
	var planks := int((len + 0.6) / 0.3)
	for i in planks:
		var t := (float(i) + 0.5) / float(planks)
		var q := a3.lerp(b3, t) + (b3 - a3).normalized() * lerpf(-0.3, 0.3, t)
		var pb := deck_basis * Basis(Vector3.FORWARD, prng.randf_range(-0.015, 0.015))
		_wood.box(q + deck_basis.y * (0.04 + prng.randf_range(-0.01, 0.01)), Vector3(3.6 + prng.randf_range(-0.1, 0.1), 0.08, 0.27),
			wood * prng.randf_range(0.85, 1.12), pb)
	_box_collider(Vector3(3.6, 0.3, len + 0.6), Transform3D(deck_basis, mid))
	# 양 끝의 오름판: 다리 바닥이 땅보다 높아 걸어서 못 오르던 턱을 없앤다.
	var ramp_len := 3.2
	var ramp_tilt := 0.2
	for end_sign: float in [1.0, -1.0]:
		var edge := mid + deck_basis.z * end_sign * (len * 0.5 + 0.3)
		var rb := deck_basis * Basis(Vector3.RIGHT, ramp_tilt * end_sign)
		var rc := edge + rb.z * end_sign * (ramp_len * 0.5)
		_wood.box(rc + rb.y * 0.1, Vector3(3.6, 0.1, ramp_len), wood * 0.9, rb)
		_box_collider(Vector3(3.6, 0.3, ramp_len), Transform3D(rb, rc))
	# 난간과 기둥
	var posts := int(len / 3.0)
	for i in posts + 1:
		var t := float(i) / float(posts)
		var p := a3.lerp(b3, t)
		for side in [-1.0, 1.0]:
			var q: Vector3 = p + deck_basis.x * side * 1.7
			_wood.box(q + Vector3.UP * 0.6, Vector3(0.16, 1.2, 0.16), wood * 0.8, Basis(Vector3.UP, atan2(flat.x, flat.z)))
			var ground_y := terrain.height_at(q.x, q.z)
			if q.y - ground_y > 0.6:
				_wood.box(Vector3(q.x, (q.y + ground_y) * 0.5 - 0.2, q.z), Vector3(0.28, q.y - ground_y + 0.4, 0.28), wood * 0.65)
	for side in [-1.0, 1.0]:
		var ra: Vector3 = a3 + deck_basis.x * side * 1.7 + Vector3.UP * 1.15
		var rb: Vector3 = b3 + deck_basis.x * side * 1.7 + Vector3.UP * 1.15
		_wood.box((ra + rb) * 0.5, Vector3(0.12, 0.12, len), wood * 0.9, deck_basis)
		_wood.box((ra + rb) * 0.5 - Vector3.UP * 0.5, Vector3(0.08, 0.1, len), wood * 0.85, deck_basis)
		_box_collider(Vector3(0.2, 1.3, len), Transform3D(deck_basis, (ra + rb) * 0.5 - Vector3.UP * 0.55))
	spots["bridge"] = Transform3D(deck_basis, mid)


# --- 넓어진 땅의 비콘과 이정표 ---

## 가장 가까운 길 위의 점(이정표·비콘이 길을 바라보게)
func _nearest_road_point(p: Vector2) -> Vector2:
	var best := p
	var best_d := INF
	for line: Array[Vector2] in layout.path_lines():
		var c := FieldLayout.closest_on_polyline(p, line)
		var d := c.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = c
	return best


## 보급 비콘: 거점 뒤편에 서서 길 쪽을 바라보게 놓는다.
func _build_beacons() -> void:
	for id: StringName in FieldLayout.BEACONS:
		var at: Vector2 = FieldLayout.BEACONS[id]
		var road := _nearest_road_point(at)
		var look := road - at if road.distance_to(at) > 1.0 else Vector2(1, 0)
		_supply(String(id), String(BEACON_NAMES.get(id, "보급 거점")), _ground(at), atan2(-look.x, -look.y) + PI)


## 갈림길 이정표: 나무 기둥에 장소 쪽을 가리키는 판자와 이름·거리
func _build_signposts() -> void:
	var wood := Color(0.42, 0.31, 0.2)
	for sign: Array in FieldLayout.SIGNPOSTS:
		var at: Vector2 = sign[0]
		var base := _ground(at)
		_wood.frustum(base - Vector3.UP * 0.3, base + Vector3.UP * 2.6, 0.09, 0.08, 6, Color(wood * 0.8, 0.0))
		_box_collider(Vector3(0.22, 2.6, 0.22), Transform3D(Basis.IDENTITY, base + Vector3.UP * 1.3))
		var targets: Array = sign[1]
		for i in targets.size():
			var id: StringName = targets[i]
			var dest := FieldLayout.place(id)
			if dest == Vector2.INF:
				continue
			var dir := (dest - at).normalized()
			var y := 2.25 - i * 0.42
			var yaw := atan2(dir.x, dir.y)
			var board_basis := Basis(Vector3.UP, yaw - PI * 0.5)
			var center := base + Vector3(dir.x, 0, dir.y) * 0.55 + Vector3.UP * y
			_wood.box(center, Vector3(1.0, 0.24, 0.06), wood * (0.95 + 0.05 * i), board_basis)
			# 판자 끝을 뾰족하게(화살표)
			var tip := base + Vector3(dir.x, 0, dir.y) * 1.12 + Vector3.UP * y
			_wood.box(tip, Vector3(0.18, 0.17, 0.06), wood * 0.9, board_basis * Basis(Vector3.BACK, PI * 0.25))
			var l := Label3D.new()
			l.text = "%s %dm" % [String(FieldWorld.AREAS.get(id, String(id))), int(round(at.distance_to(dest) / 10.0) * 10.0)]
			l.font_size = 40
			l.pixel_size = 0.006
			l.outline_size = 8
			l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			l.modulate = Color(0.98, 0.94, 0.82)
			l.position = center + Vector3.UP * 0.2
			l.visibility_range_end = 40.0
			add_child(l)


# --- 흰돌 구릉: 언덕 위에 둥글게 선 흰 선돌 ---

func _build_stone_circle() -> void:
	var c2 := FieldLayout.STONE_HILLS + Vector2(-10, -24)
	var c := _ground(c2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var pale := Color(0.78, 0.77, 0.72)
	for i in 9:
		var a := TAU * float(i) / 9.0 + rng.randf_range(-0.08, 0.08)
		var p2 := c2 + Vector2(cos(a), sin(a)) * 11.0
		var g := _ground(p2)
		var h := rng.randf_range(2.6, 4.2) if i % 3 != 2 else rng.randf_range(1.0, 1.6)
		var basis := Basis(Vector3.UP, a + PI * 0.5) * Basis(Vector3.RIGHT, rng.randf_range(-0.08, 0.08))
		_solid.box(g + Vector3.UP * (h * 0.5 - 0.3), Vector3(1.4, h, 0.7), pale * rng.randf_range(0.9, 1.05), basis)
		_box_collider(Vector3(1.4, h, 0.7), Transform3D(basis, g + Vector3.UP * (h * 0.5 - 0.3)))
	# 가운데 누운 돌판
	_solid.box(c + Vector3.UP * 0.25, Vector3(2.6, 0.5, 1.5), pale * 0.85, Basis(Vector3.UP, 0.4))
	_box_collider(Vector3(2.6, 0.5, 1.5), Transform3D(Basis(Vector3.UP, 0.4), c + Vector3.UP * 0.25))


# --- 바람 언덕: 꼭대기의 돌무더기와 찢긴 깃발 ---

func _build_wind_cairn() -> void:
	var at := FieldLayout.WIND_HILL + Vector2(-6, -5)
	var c := _ground(at)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var stone := Color(0.5, 0.49, 0.46)
	for i in 7:
		var r := 1.1 - i * 0.13
		_solid.blob(c + Vector3(rng.randf_range(-0.15, 0.15), 0.35 + i * 0.42, rng.randf_range(-0.15, 0.15)), r,
			Color(stone * rng.randf_range(0.85, 1.1), 0.0), 0.0, rng, 0.25, Vector3(1.0, 0.55, 1.0))
	_collider(_cyl(1.1, 3.2), Transform3D(Basis.IDENTITY, c + Vector3.UP * 1.6))
	# 깃대와 바람에 찢긴 천
	var top := c + Vector3(0.4, 5.6, 0.2)
	_wood.frustum(c + Vector3(0.4, 2.5, 0.2), top, 0.06, 0.05, 6, Color(0.4, 0.3, 0.2, 0.0))
	_solid.box(top + Vector3(0.75, -0.45, 0.0), Vector3(1.4, 0.8, 0.03), Color(0.62, 0.22, 0.18), Basis(Vector3.FORWARD, 0.08))


static func _cyl(radius: float, height: float) -> CylinderShape3D:
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	return cyl


# --- 동굴 어귀: 북쪽 능선 기슭의 바위 사이로 열린 어두운 구멍 ---

func _build_cave_mouth() -> void:
	var at := FieldLayout.CAVE_MOUTH + Vector2(0, -26)
	var c := _ground(at)
	var rng := RandomNumberGenerator.new()
	rng.seed = 313
	var rock := Color(0.38, 0.37, 0.35)
	# 말굽 모양으로 둘러선 큰 바위(남쪽이 트였다)
	for i in 9:
		var a := lerpf(PI * 1.1, PI * 1.9, float(i) / 8.0)
		var p2 := at + Vector2(cos(a), sin(a)) * 6.5
		var g := _ground(p2)
		var r := rng.randf_range(2.0, 3.0)
		_solid.blob(g + Vector3.UP * r * 0.55, r, Color(rock * rng.randf_range(0.85, 1.05), 0.0), 0.0, rng, 0.28,
			Vector3(1.0, 1.25, 1.0))
		_collider(_sphere(r * 0.9), Transform3D(Basis.IDENTITY, g + Vector3.UP * r * 0.55))
	# 위를 덮은 바위(아치)
	_solid.blob(c + Vector3(0, 5.2, -2.0), 4.2, Color(rock * 0.9, 0.0), 0.0, rng, 0.25, Vector3(1.4, 0.7, 1.0))
	_collider(_sphere(3.6), Transform3D(Basis.IDENTITY, c + Vector3(0, 5.6, -2.5)))
	# 안쪽의 어둠
	_solid.box(c + Vector3(0, 1.6, -3.4), Vector3(5.0, 3.6, 0.4), Color(0.03, 0.03, 0.035))
	_box_collider(Vector3(5.0, 3.6, 0.4), Transform3D(Basis.IDENTITY, c + Vector3(0, 1.6, -3.4)))


static func _sphere(radius: float) -> SphereShape3D:
	var sph := SphereShape3D.new()
	sph.radius = radius
	return sph


# --- 갈대 호수: 물가의 갈대와 작은 나루 ---

func _build_reed_lake() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 818
	var kit := MeshKit.Builder.new()
	var leaf := Color(0.38, 0.44, 0.22)
	for k in 60:
		var a := rng.randf() * TAU
		var r := FieldLayout.REED_LAKE_RADIUS * rng.randf_range(0.88, 1.12)
		var p := FieldLayout.REED_LAKE + Vector2(cos(a), sin(a)) * r
		var base := _ground(p)
		if base.y > 1.2 or base.y < -0.9:
			continue
		for i in rng.randi_range(5, 9):
			var off := Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
			var tip := base + off + Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(1.2, 2.1), rng.randf_range(-0.25, 0.25))
			kit.frustum(base + off - Vector3.UP * 0.1, tip, 0.025, 0.004, 3, Color(leaf * rng.randf_range(0.8, 1.15), 0.0),
				0.0, 0.6, false)
			if rng.randf() < 0.4:
				var head := base + off + (tip - base - off) * 0.78
				kit.frustum(head, head + (tip - head).normalized() * 0.28, 0.045, 0.04, 5, Color(0.36, 0.24, 0.14, 0.5), 0.5, 0.6)
	var mi := MeshInstance3D.new()
	mi.name = "LakeReeds"
	mi.mesh = kit.commit()
	mi.material_override = MeshKit.foliage_material()
	mi.visibility_range_end = 160.0
	add_child(mi)
	# 나루: 비콘 쪽 물가에서 호수로 뻗은 판자 길
	var beacon: Vector2 = FieldLayout.BEACONS[&"reed_lake"]
	var dir := (FieldLayout.REED_LAKE - beacon).normalized()
	var start := FieldLayout.REED_LAKE - dir * (FieldLayout.REED_LAKE_RADIUS + 2.0)
	var deck_y := maxf(_ground(start).y, 0.4) + 0.15
	var basis := Basis(Vector3.UP, atan2(dir.x, dir.y))
	var wood := Color(0.45, 0.34, 0.22)
	for i in 14:
		var q := start + dir * (i * 0.9)
		_wood.box(Vector3(q.x, deck_y, q.y), Vector3(2.0, 0.1, 0.8), wood * rng.randf_range(0.85, 1.1), basis)
	for i in 4:
		for side: float in [-1.0, 1.0]:
			var q := start + dir * (i * 4.0) + Vector2(dir.y, -dir.x) * side * 1.0
			var g := terrain.height_at(q.x, q.y)
			_wood.box(Vector3(q.x, (deck_y + g) * 0.5 - 0.3, q.y), Vector3(0.18, deck_y - g + 0.8, 0.18), wood * 0.7)
	var deck_mid := start + dir * 6.0
	_box_collider(Vector3(2.0, 0.2, 12.6), Transform3D(basis, Vector3(deck_mid.x, deck_y, deck_mid.y)))


# --- 남쪽 고블린 야영지: 엉성한 목책, 가죽 천막, 모닥불, 해골 장대 ---

func _build_goblin_camp() -> void:
	var c2 := FieldLayout.GOBLIN_CAMP
	var c := _ground(c2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 606
	var hide := Color(0.48, 0.38, 0.26)
	var stake := Color(0.33, 0.24, 0.15)
	# 목책: 뾰족한 말뚝을 둘렀고 북쪽과 남동쪽이 트였다.
	var radius := FieldLayout.GOBLIN_CAMP_RADIUS - 2.0
	for i in 64:
		var a := TAU * float(i) / 64.0
		if absf(wrapf(a - PI * 1.5, -PI, PI)) < 0.28 or absf(wrapf(a - PI * 0.25, -PI, PI)) < 0.22:
			continue
		var p2 := c2 + Vector2(cos(a), sin(a)) * radius
		var g := _ground(p2)
		var h := rng.randf_range(2.0, 2.8)
		var lean := Basis(Vector3.UP, a) * Basis(Vector3.FORWARD, rng.randf_range(-0.1, 0.1))
		_wood.frustum(g - Vector3.UP * 0.3, g + lean * Vector3(0, h, 0), 0.16, 0.02, 5, Color(stake * rng.randf_range(0.85, 1.1), 0.0))
		_collider(_cyl(0.2, h), Transform3D(Basis.IDENTITY, g + Vector3.UP * h * 0.5))
	# 가죽 천막 셋
	for i in 3:
		var a := PI * 0.9 + i * 1.6
		var p := c + Vector3(cos(a), 0.0, sin(a)) * 9.0
		p.y = terrain.height_at(p.x, p.z)
		var basis := Basis(Vector3.UP, a + PI * 0.5)
		var w := 1.7
		var l := 2.4
		var h := 1.9
		var pts: Array[Vector3] = [
			p + basis * Vector3(-w, 0, -l), p + basis * Vector3(w, 0, -l), p + basis * Vector3(0, h, -l),
			p + basis * Vector3(-w, 0, l), p + basis * Vector3(w, 0, l), p + basis * Vector3(0, h, l),
		]
		_solid.quad(pts[0], pts[3], pts[5], pts[2], Color(hide, 0.0), basis * Vector3(-1, 0.6, 0))
		_solid.quad(pts[1], pts[4], pts[5], pts[2], Color(hide * 0.88, 0.0), basis * Vector3(1, 0.6, 0))
		_solid.tri(pts[0], pts[1], pts[2], Color(hide * 0.75, 0.0), basis * Vector3(0, 0, -1))
		_box_collider(Vector3(w * 2.0, h, l * 2.0), Transform3D(basis, p + Vector3.UP * h * 0.5))
	_fire(c + Vector3(0.0, 0.05, 0.0), 1.2)
	# 해골 장대(짐승 두개골을 꽂은 말뚝)
	for i in 2:
		var p2 := c2 + Vector2(-3.0 + i * 6.0, -radius + 1.5)
		var g := _ground(p2)
		_wood.frustum(g, g + Vector3.UP * 3.0, 0.08, 0.06, 6, Color(stake, 0.0))
		_solid.blob(g + Vector3.UP * 3.15, 0.28, Color(0.86, 0.82, 0.72, 0.0), 0.0, rng, 0.1, Vector3(0.9, 0.8, 1.2))
