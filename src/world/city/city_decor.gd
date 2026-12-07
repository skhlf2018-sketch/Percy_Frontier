class_name CityDecor
extends Node3D
## 포르스 시티의 건물과 거리(기획서 §23.1 사실적 재질과 조명의 스타일화된 리얼리즘):
## - 고층 건물: CityLayout.buildings()의 바닥과 높이로 세운다. 벽은 창이 나는 셰이더(낮엔 하늘을 비추는 유리, 밤엔 창불),
##   위층이 물러난 층 계단, 옥상의 기계실·물탱크·안테나(붉은 표시등), 모서리의 세로 네온, 꼭대기 네온 띠.
##   192m 구역마다 메시 하나로 묶고, 충돌체는 건물마다 상자 하나(내비게이션 원본: nav_source 그룹).
## - 거리: 가로등(빛나는 머리), 길가에 선 차(버려진 자동차, 충돌), 1층의 네온 간판과 글자.
## - 랜드마크: 중앙 광장의 홀로그램 탑, 고철 야적장의 고철 더미와 크레인, 발전소의 냉각탑과 전선탑,
##   빛의 공원의 홀로그램 나무. 기계성은 CityCastle, 홀로그램 마을은 HoloVillage가 맡는다.

const CHUNK := 192.0
const LAMP_STEP := 24.0
const CAR_COUNT := 90
const ROOF_GREY := Color(0.42, 0.42, 0.43)
const WALL_COLORS: Array[Color] = [Color(0.55, 0.58, 0.62), Color(0.7, 0.68, 0.64), Color(0.38, 0.42, 0.48),
	Color(0.62, 0.6, 0.66), Color(0.3, 0.32, 0.36), Color(0.75, 0.74, 0.72), Color(0.46, 0.5, 0.56)]
const CAR_COLORS: Array[Color] = [Color(0.75, 0.12, 0.12), Color(0.15, 0.25, 0.6), Color(0.85, 0.85, 0.86), Color(0.12, 0.12, 0.13),
	Color(0.9, 0.7, 0.15), Color(0.2, 0.5, 0.45), Color(0.55, 0.55, 0.58)]

var layout: CityLayout
var terrain: CityTerrain
## 건물·차·랜드마크 충돌체
var body: StaticBody3D
## 간판 글자 수(테스트용)
var sign_count: int = 0
## 중앙 광장 홀로그램 탑
var plaza_tower: Node3D


func build(t: CityTerrain, l: CityLayout) -> void:
	terrain = t
	layout = l
	body = StaticBody3D.new()
	body.name = "CityColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	_build_buildings()
	_build_lamps()
	_build_cars()
	_build_plaza()
	_build_scrapyard()
	_build_power_plant()
	_build_park()


func _box_shape(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(basis, center)
	body.add_child(cs)


func _cyl_shape(center: Vector3, radius: float, height: float) -> void:
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position = center
	body.add_child(cs)


func _emit(mesh: ArrayMesh, node_name: String, mat: Material, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


static func _chunk_key(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))


# --- 고층 건물 ---

func _build_buildings() -> void:
	var facades := {}
	var props := {}
	var neons := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = CityLayout.SEED + 9
	var list := layout.buildings()
	for i in list.size():
		var row: Array = list[i]
		var r: Rect2 = row[0]
		var h: float = row[1]
		var style: int = row[2]
		var tiers: int = row[3]
		var key := _chunk_key(r.get_center())
		if not facades.has(key):
			facades[key] = CityKit.Facade.new()
			var pb := MeshKit.Builder.new()
			pb.tangents = true
			pb.grain = false
			pb.default_bevel = 0.04
			props[key] = pb
			var nb := MeshKit.Builder.new()
			nb.grain = false
			neons[key] = nb
		var fb: CityKit.Facade = facades[key]
		var pb: MeshKit.Builder = props[key]
		var nb: MeshKit.Builder = neons[key]
		var col := WALL_COLORS[rng.randi() % WALL_COLORS.size()]
		var seed_v := rng.randf()
		var ground := terrain.height_at(r.get_center().x, r.get_center().y) - 0.3
		var base_h := h
		if tiers > 0 and h > 30.0:
			base_h = h * rng.randf_range(0.55, 0.75)
			fb.block(r, ground, ground + base_h, col, seed_v, style)
			var inset := minf(r.size.x, r.size.y) * rng.randf_range(0.12, 0.22)
			var upper := r.grow(-inset)
			fb.block(upper, ground + base_h, ground + h, col.lightened(0.04), seed_v, style)
			if tiers > 1 and h > 60.0:
				var top_r := upper.grow(-inset * 0.8)
				var extra := rng.randf_range(8.0, 18.0)
				fb.block(top_r, ground + h, ground + h + extra, col.darkened(0.05), seed_v, style)
				h += extra
				r = top_r
			else:
				r = upper
		else:
			fb.block(r, ground, ground + h, col, seed_v, style)
		# 충돌: 바닥 상자(아래층)
		var foot: Rect2 = row[0]
		_box_shape(Vector3(foot.get_center().x, ground + base_h * 0.5, foot.get_center().y), Vector3(foot.size.x, base_h, foot.size.y))
		_roof_props(pb, nb, r, ground + h, rng)
		_neon_trim(nb, foot, ground, base_h, rng)
		if rng.randf() < 0.55:
			_street_sign(nb, foot, ground, rng)
	for key: Vector2i in facades:
		var fb: CityKit.Facade = facades[key]
		if fb.is_empty():
			continue
		var mi := _emit(fb.commit(), "Buildings_%d_%d" % [key.x, key.y], CityKit.building_material())
		mi.visibility_range_end = 1400.0
		_emit((props[key] as MeshKit.Builder).commit(), "RoofProps_%d_%d" % [key.x, key.y], CityKit.metal_material())
		_emit((neons[key] as MeshKit.Builder).commit(), "Neon_%d_%d" % [key.x, key.y], CityKit.neon_material(), false)


## 옥상: 기계실·물탱크·환기구, 높은 건물에는 안테나와 붉은 표시등
func _roof_props(pb: MeshKit.Builder, nb: MeshKit.Builder, r: Rect2, top: float, rng: RandomNumberGenerator) -> void:
	var c := r.get_center()
	var n := rng.randi_range(1, 3)
	for k in n:
		var sz := Vector3(rng.randf_range(3.0, 7.0), rng.randf_range(2.0, 4.0), rng.randf_range(3.0, 7.0))
		var at := Vector2(rng.randf_range(r.position.x + sz.x, r.end.x - sz.x), rng.randf_range(r.position.y + sz.z, r.end.y - sz.z))
		if r.size.x < sz.x * 2.2 or r.size.y < sz.z * 2.2:
			at = c
		pb.box(Vector3(at.x, top + sz.y * 0.5, at.y), sz, ROOF_GREY.darkened(rng.randf_range(0.0, 0.3)))
	if rng.randf() < 0.4:
		var at := c + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
		pb.frustum(Vector3(at.x, top, at.y), Vector3(at.x, top + 3.0, at.y), 2.0, 2.0, 12, Color(0.5, 0.48, 0.45))
	if top > 50.0:
		var at := c + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
		var ah := rng.randf_range(8.0, 22.0)
		pb.frustum(Vector3(at.x, top, at.y), Vector3(at.x, top + ah, at.y), 0.35, 0.08, 6, Color(0.3, 0.3, 0.32))
		nb.box(Vector3(at.x, top + ah, at.y), Vector3(0.6, 0.6, 0.6), Color(1.0, 0.12, 0.08))
	# 옥상 가장자리 난간
	pb.box(Vector3(c.x, top + 0.5, r.position.y + 0.2), Vector3(r.size.x, 1.0, 0.4), ROOF_GREY)
	pb.box(Vector3(c.x, top + 0.5, r.end.y - 0.2), Vector3(r.size.x, 1.0, 0.4), ROOF_GREY)
	pb.box(Vector3(r.position.x + 0.2, top + 0.5, c.y), Vector3(0.4, 1.0, r.size.y), ROOF_GREY)
	pb.box(Vector3(r.end.x - 0.2, top + 0.5, c.y), Vector3(0.4, 1.0, r.size.y), ROOF_GREY)


## 모서리의 세로 네온과 아래층 꼭대기의 네온 띠
func _neon_trim(nb: MeshKit.Builder, r: Rect2, ground: float, h: float, rng: RandomNumberGenerator) -> void:
	if rng.randf() < 0.45:
		var col := CityKit.NEON_COLORS[rng.randi() % CityKit.NEON_COLORS.size()]
		var corner := Vector2(r.position.x if rng.randf() < 0.5 else r.end.x, r.position.y if rng.randf() < 0.5 else r.end.y)
		var y0 := ground + 5.0
		var y1 := ground + h * rng.randf_range(0.5, 0.95)
		nb.box(Vector3(corner.x, (y0 + y1) * 0.5, corner.y), Vector3(0.35, y1 - y0, 0.35), col)
	if rng.randf() < 0.35:
		var col := CityKit.NEON_COLORS[rng.randi() % CityKit.NEON_COLORS.size()]
		var y := ground + h - 0.6
		var c := r.get_center()
		nb.box(Vector3(c.x, y, r.position.y - 0.1), Vector3(r.size.x, 0.25, 0.12), col)
		nb.box(Vector3(c.x, y, r.end.y + 0.1), Vector3(r.size.x, 0.25, 0.12), col)
		nb.box(Vector3(r.position.x - 0.1, y, c.y), Vector3(0.12, 0.25, r.size.y), col)
		nb.box(Vector3(r.end.x + 0.1, y, c.y), Vector3(0.12, 0.25, r.size.y), col)


## 찻길 쪽 벽의 1층 위 네온 간판(빛나는 테두리 상자와 글자)
func _street_sign(nb: MeshKit.Builder, r: Rect2, ground: float, rng: RandomNumberGenerator) -> void:
	var c := r.get_center()
	# 가장 가까운 찻길 쪽 면을 고른다.
	var lx := CityLayout.nearest_line(c.x)
	var lz := CityLayout.nearest_line(c.y)
	var face := Vector2.ZERO
	var along := Vector2.ZERO
	var at := Vector2.ZERO
	if absf(c.x - lx) < absf(c.y - lz):
		face = Vector2(signf(lx - c.x), 0)
		at = Vector2(r.end.x if face.x > 0.0 else r.position.x, c.y + rng.randf_range(-r.size.y, r.size.y) * 0.3)
		along = Vector2(0, 1)
	else:
		face = Vector2(0, signf(lz - c.y))
		at = Vector2(c.x + rng.randf_range(-r.size.x, r.size.x) * 0.3, r.end.y if face.y > 0.0 else r.position.y)
		along = Vector2(1, 0)
	var col := CityKit.NEON_COLORS[rng.randi() % CityKit.NEON_COLORS.size()]
	var y := ground + rng.randf_range(5.6, 9.0)
	var w := rng.randf_range(5.0, 9.0)
	var p := Vector3(at.x + face.x * 0.3, y, at.y + face.y * 0.3)
	var size := Vector3(absf(along.x) * w + absf(face.x) * 0.15, 1.6, absf(along.y) * w + absf(face.y) * 0.15)
	# 테두리 네온(위·아래 띠)
	nb.box(p + Vector3.UP * 0.8, Vector3(size.x, 0.1, size.z), col)
	nb.box(p - Vector3.UP * 0.8, Vector3(size.x, 0.1, size.z), col)
	var label := Label3D.new()
	label.text = CityKit.SIGN_WORDS[rng.randi() % CityKit.SIGN_WORDS.size()]
	label.font_size = 96
	label.pixel_size = 0.012
	label.outline_size = 18
	label.outline_modulate = Color(col.r * 0.4, col.g * 0.4, col.b * 0.4)
	label.modulate = col.lightened(0.35)
	label.position = p + Vector3(face.x, 0, face.y) * 0.12
	label.rotation.y = atan2(face.x, face.y)
	label.visibility_range_end = 140.0
	label.double_sided = false
	add_child(label)
	sign_count += 1


# --- 거리 ---

## 가로등: 찻길 양쪽 인도에 24m마다. 기둥과 팔은 쇠, 머리는 빛난다(밤에 길이 밝아 보인다).
func _build_lamps() -> void:
	var poles := {}
	var heads := {}
	var L := CityLayout.LINES
	for li in range(-L, L + 1):
		var line := li * CityLayout.PITCH
		for vertical: bool in [true, false]:
			var half := CityLayout.ns_half(line) if vertical else CityLayout.ROAD_HALF
			var t := -CityLayout.RIM + 6.0
			while t < CityLayout.RIM - 6.0:
				for side: float in [-1.0, 1.0]:
					var p := Vector2(line + side * (half + 1.4), t) if vertical else Vector2(t, line + side * (half + 1.4))
					var o := CityLayout.road_offsets(p)
					# 교차로 둘레와 특별한 터에는 세우지 않는다.
					if (vertical and o.y < 6.0) or (not vertical and o.x < 6.0) or layout._special_open(p) or layout.in_building(p, 0.5):
						continue
					var key := _chunk_key(p)
					if not poles.has(key):
						var pb := MeshKit.Builder.new()
						pb.grain = false
						poles[key] = pb
						heads[key] = MeshKit.Builder.new()
					var g := terrain.point_at(p)
					var arm := Vector3(-side, 0, 0) if vertical else Vector3(0, 0, -side)
					var pb: MeshKit.Builder = poles[key]
					pb.frustum(g, g + Vector3.UP * 7.5, 0.12, 0.08, 8, Color(0.22, 0.23, 0.25))
					pb.box(g + Vector3.UP * 7.4 + arm * 1.0, Vector3(absf(arm.x) * 2.0 + 0.12, 0.12, absf(arm.z) * 2.0 + 0.12),
						Color(0.22, 0.23, 0.25))
					(heads[key] as MeshKit.Builder).box(g + Vector3.UP * 7.25 + arm * 1.8, Vector3(absf(arm.x) * 0.9 + 0.3, 0.12,
						absf(arm.z) * 0.9 + 0.3), Color(0.85, 0.92, 1.0))
				t += LAMP_STEP
	for key: Vector2i in poles:
		_emit((poles[key] as MeshKit.Builder).commit(), "LampPoles_%d_%d" % [key.x, key.y], CityKit.metal_material())
		_emit((heads[key] as MeshKit.Builder).commit(), "LampHeads_%d_%d" % [key.x, key.y], CityKit.neon_material(), false)


## 길가에 선 차(버려진 자동차): 차체·지붕·바퀴, 앞뒤 불빛. 충돌 상자가 있다(엄폐물, 돌진하던 로봇이 부딪힌다).
func _build_cars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = CityLayout.SEED + 55
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	b.default_bevel = 0.08
	var lights := MeshKit.Builder.new()
	var placed := 0
	var tries := 0
	while placed < CAR_COUNT and tries < CAR_COUNT * 8:
		tries += 1
		var li := rng.randi_range(-CityLayout.LINES, CityLayout.LINES)
		var line := li * CityLayout.PITCH
		var vertical := rng.randf() < 0.5
		var half := CityLayout.ns_half(line) if vertical else CityLayout.ROAD_HALF
		var t := rng.randf_range(-CityLayout.RIM + 20.0, CityLayout.RIM - 20.0)
		var lane := (half - 2.2) * (1.0 if rng.randf() < 0.5 else -1.0)
		var p := Vector2(line + lane, t) if vertical else Vector2(t, line + lane)
		var o := CityLayout.road_offsets(p)
		if (vertical and o.y < 10.0) or (not vertical and o.x < 10.0) or not layout.is_road(p):
			continue
		if p.distance_to(CityLayout.VILLAGE) < 70.0 or p.distance_to(CityLayout.CASTLE_FRONT) < 30.0:
			continue
		var yaw := (0.0 if vertical else PI * 0.5) + rng.randf_range(-0.25, 0.25) + (PI if rng.randf() < 0.5 else 0.0)
		var basis := Basis(Vector3.UP, yaw)
		var g := terrain.point_at(p)
		var col := CAR_COLORS[rng.randi() % CAR_COLORS.size()]
		b.box(g + Vector3.UP * 0.75, Vector3(1.9, 0.75, 4.4), col, basis)
		b.box(g + Vector3.UP * 1.35 + basis * Vector3(0, 0, 0.25), Vector3(1.7, 0.6, 2.3), Color(0.08, 0.09, 0.11), basis)
		for wx: float in [-0.9, 0.9]:
			for wz: float in [-1.4, 1.4]:
				var wp := g + basis * Vector3(wx, 0.38, wz)
				b.frustum(wp - basis * Vector3(0.15, 0, 0), wp + basis * Vector3(0.15, 0, 0), 0.38, 0.38, 10, Color(0.06, 0.06, 0.06))
		lights.box(g + basis * Vector3(0, 0.8, -2.22), Vector3(1.5, 0.12, 0.05), Color(1.0, 0.95, 0.8), basis)
		lights.box(g + basis * Vector3(0, 0.85, 2.22), Vector3(1.5, 0.1, 0.05), Color(1.0, 0.1, 0.08), basis)
		_box_shape(g + Vector3.UP * 0.95, Vector3(1.9, 1.5, 4.4), basis)
		placed += 1
	_emit(b.commit(), "Cars", CityKit.metal_material())
	_emit(lights.commit(), "CarLights", CityKit.neon_material(), false)


# --- 중앙 광장 ---

## 둥근 광장 한가운데의 홀로그램 탑: 쇠 받침과 가운데 기둥, 기둥을 감고 오르는 빛의 고리들, 하늘에 뜬 「포르스 시티」 글자
func _build_plaza() -> void:
	plaza_tower = Node3D.new()
	plaza_tower.name = "PlazaTower"
	add_child(plaza_tower)
	var c := terrain.point_at(CityLayout.PLAZA)
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	b.frustum(c - Vector3.UP * 0.2, c + Vector3.UP * 0.8, 9.0, 8.6, 32, Color(0.32, 0.33, 0.36))
	b.frustum(c + Vector3.UP * 0.8, c + Vector3.UP * 1.4, 6.0, 5.6, 32, Color(0.24, 0.25, 0.28))
	b.frustum(c + Vector3.UP * 1.4, c + Vector3.UP * 48.0, 1.4, 0.6, 12, Color(0.3, 0.31, 0.34))
	_cyl_shape(c + Vector3.UP * 0.3, 9.0, 1.0)
	_cyl_shape(c + Vector3.UP * 25.0, 1.4, 48.0)
	_emit(b.commit(), "PlazaBase", CityKit.metal_material())
	var nb := MeshKit.Builder.new()
	for k in 24:
		var a := TAU * float(k) / 24.0
		nb.box(c + Vector3(cos(a) * 8.8, 0.82, sin(a) * 8.8), Vector3(1.8, 0.08, 0.2), CityKit.NEON_COLORS[1], Basis(Vector3.UP, -a))
	_emit(nb.commit(), "PlazaNeon", CityKit.neon_material(), false)
	# 빛의 고리(홀로그램): 위로 갈수록 작아지며 천천히 돈다(CityWorld가 돌린다).
	var holo := CityKit.hologram_material(Color(0.35, 0.85, 1.0), 1.4)
	for k in 7:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		var r := 6.5 - k * 0.7
		tm.inner_radius = r - 0.15
		tm.outer_radius = r
		tm.rings = 48
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = holo
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = c + Vector3.UP * (6.0 + k * 6.0)
		ring.rotation = Vector3(0.15 * sin(k), 0, 0.15 * cos(k))
		plaza_tower.add_child(ring)
	var title := Label3D.new()
	title.text = "포르스 시티"
	title.font_size = 160
	title.pixel_size = 0.05
	title.outline_size = 24
	title.modulate = Color(0.55, 0.95, 1.0)
	title.outline_modulate = Color(0.1, 0.25, 0.5)
	title.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	title.position = c + Vector3.UP * 54.0
	plaza_tower.add_child(title)
	var light := OmniLight3D.new()
	light.light_color = Color(0.4, 0.85, 1.0)
	light.light_energy = 3.0
	light.omni_range = 40.0
	light.position = c + Vector3.UP * 10.0
	add_child(light)


func tick_plaza(delta: float) -> void:
	if plaza_tower == null:
		return
	var i := 0
	for ring in plaza_tower.get_children():
		if ring is MeshInstance3D:
			(ring as MeshInstance3D).rotate_y(delta * (0.3 + 0.12 * i) * (1.0 if i % 2 == 0 else -1.0))
			i += 1


# --- 고철 야적장 ---

## 녹슨 고철 더미(충돌), 쌓아 둔 납작한 차, 가운데의 크레인, 둘레의 철망 울타리
func _build_scrapyard() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = CityLayout.SEED + 71
	var r := CityLayout.SCRAPYARD
	var piles := MeshKit.Builder.new()
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	for k in 22:
		var p := Vector2(rng.randf_range(r.position.x + 12, r.end.x - 12), rng.randf_range(r.position.y + 12, r.end.y - 12))
		if p.distance_to(r.get_center()) < 22.0:
			continue
		var g := terrain.point_at(p)
		var rad := rng.randf_range(3.0, 6.5)
		piles.blob(g, rad, Color(0.42, 0.28, 0.18), 0.0, rng, 0.35, Vector3(1.0, rng.randf_range(0.45, 0.8), 1.0), 0.0, 0.4, 0.25)
		for j in 5:
			var off := Vector3(rng.randf_range(-rad, rad) * 0.6, rng.randf_range(0.5, rad * 0.5), rng.randf_range(-rad, rad) * 0.6)
			b.box(g + off, Vector3(rng.randf_range(0.8, 2.4), rng.randf_range(0.1, 0.6), rng.randf_range(0.8, 2.0)),
				CAR_COLORS[rng.randi() % CAR_COLORS.size()].darkened(0.35), Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6),
				rng.randf(), rng.randf_range(-0.6, 0.6))))
		_cyl_shape(g + Vector3.UP * rad * 0.3, rad * 0.75, rad * 0.8)
	# 납작하게 눌린 차 더미
	for k in 6:
		var p := Vector2(rng.randf_range(r.position.x + 10, r.end.x - 10), r.position.y + 8.0 + k * 0.1)
		var g := terrain.point_at(p)
		for j in rng.randi_range(2, 5):
			b.box(g + Vector3(0, 0.35 + j * 0.62, 0), Vector3(2.0, 0.55, 4.0), CAR_COLORS[(k + j) % CAR_COLORS.size()].darkened(0.3),
				Basis(Vector3.UP, rng.randf_range(-0.15, 0.15)))
		_box_shape(g + Vector3.UP * 1.6, Vector3(2.0, 3.2, 4.0))
	# 크레인: 네 다리 탑과 긴 팔, 매달린 자석
	var c := terrain.point_at(r.get_center() + Vector2(10, -12))
	var yellow := Color(0.85, 0.65, 0.12)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box(c + Vector3(sx * 1.6, 12.0, sz * 1.6), Vector3(0.4, 24.0, 0.4), yellow)
	b.box(c + Vector3(0, 24.4, 0), Vector3(4.0, 0.8, 4.0), yellow)
	b.box(c + Vector3(10.0, 25.2, 0), Vector3(30.0, 0.8, 1.2), yellow)
	b.box(c + Vector3(20.0, 18.0, 0), Vector3(0.1, 13.0, 0.1), Color(0.2, 0.2, 0.2))
	b.frustum(c + Vector3(20.0, 10.6, 0), c + Vector3(20.0, 11.6, 0), 1.8, 1.8, 16, Color(0.3, 0.3, 0.32))
	_box_shape(c + Vector3.UP * 12.0, Vector3(3.6, 24.0, 3.6))
	# 철망 울타리(입구는 동쪽 비콘 쪽으로 열어 둔다)
	var fence := Color(0.45, 0.46, 0.48)
	for k in 4:
		var horizontal := k < 2
		var y_edge := r.position.y if k == 0 else (r.end.y if k == 1 else 0.0)
		var x_edge := r.position.x if k == 2 else (r.end.x if k == 3 else 0.0)
		var length := r.size.x if horizontal else r.size.y
		var n := int(length / 4.0)
		for i in n:
			var t := (i + 0.5) * 4.0
			var p := Vector2(r.position.x + t, y_edge) if horizontal else Vector2(x_edge, r.position.y + t)
			if k == 3 and absf(p.y) < 20.0:
				continue
			var g := terrain.point_at(p)
			b.box(g + Vector3.UP * 1.5, Vector3(4.0 if horizontal else 0.08, 3.0, 0.08 if horizontal else 4.0), fence)
			_box_shape(g + Vector3.UP * 1.5, Vector3(4.0 if horizontal else 0.3, 3.0, 0.3 if horizontal else 4.0))
	_emit(piles.commit(), "ScrapPiles", MeshKit.solid_material())
	_emit(b.commit(), "Scrapyard", CityKit.metal_material())


# --- 발전소 ---

## 냉각탑 셋(김이 오른다), 전선탑과 빛나는 굵은 전선, 변압기 상자
func _build_power_plant() -> void:
	var r := CityLayout.POWER_PLANT
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	var nb := MeshKit.Builder.new()
	var concrete := Color(0.62, 0.62, 0.6)
	var towers: Array[Vector2] = [r.position + Vector2(44, 44), r.position + Vector2(124, 52), r.position + Vector2(70, 128)]
	for t in towers:
		var g := terrain.point_at(t)
		# 허리가 잘록한 냉각탑(아래 넓고 가운데 좁고 위가 조금 벌어진다)
		b.frustum(g, g + Vector3.UP * 14.0, 16.0, 12.0, 32, concrete)
		b.frustum(g + Vector3.UP * 14.0, g + Vector3.UP * 30.0, 12.0, 10.5, 32, concrete.lightened(0.04))
		b.frustum(g + Vector3.UP * 30.0, g + Vector3.UP * 38.0, 10.5, 11.5, 32, concrete)
		nb.frustum(g + Vector3.UP * 37.6, g + Vector3.UP * 38.0, 11.6, 11.6, 32, Color(1.0, 0.2, 0.15))
		_cyl_shape(g + Vector3.UP * 19.0, 14.0, 38.0)
		var steam := CPUParticles3D.new()
		steam.name = "Steam"
		steam.amount = 24
		steam.lifetime = 6.0
		steam.position = g + Vector3.UP * 38.0
		steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		steam.emission_sphere_radius = 7.0
		steam.direction = Vector3.UP
		steam.spread = 15.0
		steam.gravity = Vector3(0.6, 0.8, 0)
		steam.initial_velocity_min = 2.0
		steam.initial_velocity_max = 4.0
		steam.scale_amount_min = 8.0
		steam.scale_amount_max = 16.0
		var qm := QuadMesh.new()
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pmat.albedo_color = Color(0.9, 0.92, 0.95, 0.12)
		pmat.albedo_texture = JungleTerrain._soft_dot()
		qm.material = pmat
		steam.mesh = qm
		add_child(steam)
	# 변압기 상자와 빛나는 전선관
	var rng := RandomNumberGenerator.new()
	rng.seed = CityLayout.SEED + 81
	for k in 8:
		var p := Vector2(rng.randf_range(r.position.x + 20, r.end.x - 20), rng.randf_range(r.position.y + 20, r.end.y - 20))
		var skip := false
		for t in towers:
			if p.distance_to(t) < 22.0:
				skip = true
		if skip:
			continue
		var g := terrain.point_at(p)
		b.box(g + Vector3.UP * 1.6, Vector3(4.0, 3.2, 3.0), Color(0.3, 0.34, 0.3))
		nb.box(g + Vector3(0, 2.4, -1.52), Vector3(3.0, 0.12, 0.04), Color(0.3, 1.0, 0.6))
		_box_shape(g + Vector3.UP * 1.6, Vector3(4.0, 3.2, 3.0))
	# 전선탑 넷과 그 사이 빛나는 굵은 전선
	var pylons: Array[Vector3] = []
	for k in 4:
		var p := Vector2(r.end.x - 14.0, r.position.y + 20.0 + k * 45.0)
		var g := terrain.point_at(p)
		b.frustum(g, g + Vector3.UP * 26.0, 2.2, 0.5, 4, Color(0.4, 0.42, 0.45))
		b.box(g + Vector3.UP * 24.0, Vector3(8.0, 0.4, 0.4), Color(0.4, 0.42, 0.45))
		_cyl_shape(g + Vector3.UP * 6.0, 2.2, 12.0)
		pylons.append(g + Vector3.UP * 24.0)
	for k in pylons.size() - 1:
		for sx: float in [-3.5, 3.5]:
			var a := pylons[k] + Vector3(sx, -0.3, 0)
			var c := pylons[k + 1] + Vector3(sx, -0.3, 0)
			nb.frustum(a, (a + c) * 0.5 - Vector3.UP * 2.0, 0.08, 0.08, 4, Color(0.3, 0.85, 1.0))
			nb.frustum((a + c) * 0.5 - Vector3.UP * 2.0, c, 0.08, 0.08, 4, Color(0.3, 0.85, 1.0))
	_emit(b.commit(), "PowerPlant", CityKit.metal_material())
	_emit(nb.commit(), "PowerNeon", CityKit.neon_material(), false)


# --- 빛의 공원 ---

## 풀밭과 산책로, 빛나는 홀로그램 나무(쇠 줄기 위에 둥근 빛의 잎), 벤치, 가운데의 둥근 빛 분수
func _build_park() -> void:
	var r := CityLayout.PARK
	var rng := RandomNumberGenerator.new()
	rng.seed = CityLayout.SEED + 91
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	var tree_mat := CityKit.hologram_material(Color(0.4, 1.0, 0.65), 1.1, 0.18)
	var crowns := MeshKit.Builder.new()
	for k in 40:
		var p := Vector2(rng.randf_range(r.position.x + 8, r.end.x - 8), rng.randf_range(r.position.y + 8, r.end.y - 8))
		var mid := r.get_center()
		if minf(absf(p.x - mid.x), absf(p.y - mid.y)) < 6.0:
			continue
		var g := terrain.point_at(p)
		var h := rng.randf_range(4.0, 7.0)
		b.frustum(g, g + Vector3.UP * h, 0.25, 0.12, 8, Color(0.25, 0.26, 0.28))
		_cyl_shape(g + Vector3.UP * h * 0.5, 0.3, h)
		var cr := rng.randf_range(1.8, 3.0)
		crowns.blob(g + Vector3.UP * (h + cr * 0.4), cr, Color(1, 1, 1), 0.0, rng, 0.2, Vector3(1.0, 0.85, 1.0), -2.0, 0.0, 0.0)
	_emit(b.commit(), "ParkTrunks", CityKit.metal_material())
	var cm := _emit(crowns.commit(), "HoloTreeCrowns", tree_mat, false)
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 벤치(산책로 가)
	var bench := MeshKit.Builder.new()
	bench.tangents = true
	bench.grain = false
	var mid := r.get_center()
	for k in 8:
		var along := -70.0 + k * 20.0
		for side: float in [-1.0, 1.0]:
			var p := mid + Vector2(along, side * 6.0)
			if absf(along) < 10.0:
				continue
			var g := terrain.point_at(p)
			bench.box(g + Vector3.UP * 0.45, Vector3(2.0, 0.1, 0.6), Color(0.4, 0.42, 0.45))
			bench.box(g + Vector3(0, 0.8, side * 0.28), Vector3(2.0, 0.6, 0.08), Color(0.4, 0.42, 0.45))
	_emit(bench.commit(), "ParkBenches", CityKit.metal_material())
	# 가운데의 빛 분수: 둥근 받침과 위로 솟는 빛 기둥
	var g := terrain.point_at(mid)
	var fb := MeshKit.Builder.new()
	fb.frustum(g - Vector3.UP * 0.1, g + Vector3.UP * 0.6, 6.0, 5.8, 24, Color(0.35, 0.36, 0.4))
	_emit(fb.commit(), "ParkFountain", CityKit.metal_material())
	_cyl_shape(g + Vector3.UP * 0.25, 6.0, 0.7)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.6
	cyl.bottom_radius = 3.2
	cyl.height = 14.0
	beam.mesh = cyl
	beam.material_override = CityKit.hologram_material(Color(0.45, 0.75, 1.0), 1.0, 0.2)
	beam.position = g + Vector3.UP * 7.6
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
