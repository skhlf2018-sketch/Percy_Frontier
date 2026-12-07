class_name CityCastle
extends Node3D
## 포르스 시티 북쪽의 「기계성」 바깥(보스 「파멸된 로봇」은 성 안, 실내 구역 CitadelWorld).
## 검은 강철로 쌓은 네모난 성: 높은 성벽(위에 톱니 모양 흉벽과 붉은 빛줄), 네 귀퉁이의 둥근 탑(붉은 눈 같은 등),
## 가운데 높이 솟은 성채와 큰 붉은 렌즈, 부러진 안테나 첨탑. 남쪽 성벽 가운데 성문(문 E: 기계성 안으로).
## 성문 앞은 넓은 성 앞 광장이고, 그 남쪽에 보스전 직전 거점 「기계성 앞」 비콘이 있다(CityWorld).

const GATE_W := 7.0
const GATE_H := 9.0

var world: CityWorld
## 성 안으로 들어가는 문
var door: RegionDoor
var body: StaticBody3D

var _eye: MeshInstance3D
var _eye_mat: StandardMaterial3D
var _t: float = 0.0


func build(w: CityWorld) -> void:
	world = w
	name = "CityCastle"
	body = StaticBody3D.new()
	body.name = "CastleColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var c := Vector3(CityLayout.CASTLE.x, 0.0, CityLayout.CASTLE.y)
	var half := Vector2(CityLayout.CASTLE_SIZE.x, CityLayout.CASTLE_SIZE.y) * 0.5
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	b.default_bevel = 0.12
	var neon := MeshKit.Builder.new()
	var steel := Color(0.16, 0.17, 0.19)
	var steel2 := Color(0.22, 0.23, 0.26)
	var red := Color(1.0, 0.12, 0.08)
	var wall_h := 22.0
	var t := 5.0
	# 성벽 넷(남쪽은 성문 자리를 비운다)
	for side in 4:
		var horizontal := side < 2
		var sgn := -1.0 if side % 2 == 0 else 1.0
		var length := half.x * 2.0 if horizontal else half.y * 2.0
		var mid := c + (Vector3(0, 0, sgn * half.y) if horizontal else Vector3(sgn * half.x, 0, 0))
		var pieces: Array[Vector2] = [Vector2(-length * 0.5, length * 0.5)]
		if side == 1:
			pieces = [Vector2(-length * 0.5, -GATE_W * 0.5), Vector2(GATE_W * 0.5, length * 0.5)]
		for pc in pieces:
			var l := pc.y - pc.x
			var off := (pc.x + pc.y) * 0.5
			var center := mid + (Vector3(off, 0, 0) if horizontal else Vector3(0, 0, off))
			var size := Vector3(l, wall_h, t) if horizontal else Vector3(t, wall_h, l)
			b.box(center + Vector3.UP * wall_h * 0.5, size, steel)
			_shape(center + Vector3.UP * wall_h * 0.5, size)
			# 흉벽(톱니)과 붉은 빛줄
			var n := int(l / 4.0)
			for k in n:
				if k % 2 == 1:
					continue
				var u := pc.x + (k + 0.5) * (l / n)
				var tc := mid + (Vector3(u, 0, 0) if horizontal else Vector3(0, 0, u))
				b.box(tc + Vector3.UP * (wall_h + 1.0), Vector3(l / n if horizontal else t, 2.0, t if horizontal else l / n), steel2)
			var out := Vector3(0, 0, sgn) if horizontal else Vector3(sgn, 0, 0)
			neon.box(center + Vector3.UP * (wall_h - 2.0) + out * (t * 0.5 + 0.05), Vector3(size.x if horizontal else 0.1, 0.3,
				0.1 if horizontal else size.z), red)
	# 성문 위 아치 돌과 문 둘레의 기둥
	var gate := c + Vector3(0, 0, half.y)
	b.box(gate + Vector3.UP * (wall_h - (wall_h - GATE_H) * 0.5), Vector3(GATE_W + 2.0, wall_h - GATE_H, t + 1.0), steel2)
	_shape(gate + Vector3.UP * (wall_h - (wall_h - GATE_H) * 0.5), Vector3(GATE_W + 2.0, wall_h - GATE_H, t + 1.0))
	for s: float in [-1.0, 1.0]:
		b.box(gate + Vector3(s * (GATE_W * 0.5 + 1.0), wall_h * 0.5 + 1.0, 1.5), Vector3(2.0, wall_h + 2.0, 3.0), steel2)
		_shape(gate + Vector3(s * (GATE_W * 0.5 + 1.0), wall_h * 0.5 + 1.0, 1.5), Vector3(2.0, wall_h + 2.0, 3.0))
		neon.box(gate + Vector3(s * (GATE_W * 0.5 + 0.05), GATE_H * 0.5, t * 0.5 + 3.05), Vector3(0.15, GATE_H, 0.1), red)
	neon.box(gate + Vector3(0, GATE_H + 0.1, t * 0.5 + 3.05), Vector3(GATE_W, 0.15, 0.1), red)
	# 성문 안쪽의 어두운 문짝(들어가면 실내 구역)
	var dark := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(GATE_W, GATE_H)
	dark.mesh = qm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.02, 0.02, 0.025)
	dm.emission_enabled = true
	dm.emission = Color(0.25, 0.02, 0.02)
	dm.emission_energy_multiplier = 0.6
	dark.material_override = dm
	dark.position = gate + Vector3(0, GATE_H * 0.5, -0.5)
	add_child(dark)
	_shape(gate + Vector3(0, GATE_H * 0.5, -1.5), Vector3(GATE_W, GATE_H, 1.0))
	# 네 귀퉁이 탑
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var tc := c + Vector3(sx * half.x, 0, sz * half.y)
			b.frustum(tc, tc + Vector3.UP * 34.0, 8.0, 7.0, 16, steel)
			b.frustum(tc + Vector3.UP * 34.0, tc + Vector3.UP * 37.0, 8.4, 8.4, 16, steel2)
			b.frustum(tc + Vector3.UP * 37.0, tc + Vector3.UP * 46.0, 6.0, 0.5, 16, steel2)
			neon.frustum(tc + Vector3.UP * 30.0, tc + Vector3.UP * 30.6, 7.25, 7.25, 16, red)
			_cyl(tc + Vector3.UP * 17.0, 8.0, 34.0)
	# 가운데 성채와 큰 붉은 렌즈, 안테나 첨탑
	var keep := c + Vector3(0, 0, -6.0)
	b.box(keep + Vector3.UP * 26.0, Vector3(44.0, 52.0, 40.0), steel)
	b.box(keep + Vector3.UP * 56.0, Vector3(30.0, 8.0, 28.0), steel2)
	b.box(keep + Vector3.UP * 64.0, Vector3(18.0, 8.0, 16.0), steel)
	_shape(keep + Vector3.UP * 26.0, Vector3(44.0, 52.0, 40.0))
	b.frustum(keep + Vector3.UP * 68.0, keep + Vector3.UP * 96.0, 1.2, 0.2, 8, steel2)
	b.frustum(keep + Vector3(6, 68.0, 2), keep + Vector3(9, 82.0, 4), 0.8, 0.2, 6, steel2)
	neon.box(keep + Vector3.UP * 96.0, Vector3(1.2, 1.2, 1.2), red)
	for k in 5:
		neon.box(keep + Vector3(0, 8.0 + k * 9.0, 20.05), Vector3(36.0, 0.25, 0.1), red.darkened(0.25))
	_eye = MeshInstance3D.new()
	_eye.name = "CastleEye"
	var sm := SphereMesh.new()
	sm.radius = 4.5
	sm.height = 9.0
	_eye.mesh = sm
	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = Color(0.3, 0.02, 0.02)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(1.0, 0.1, 0.06)
	_eye_mat.emission_energy_multiplier = 3.0
	_eye_mat.roughness = 0.1
	_eye_mat.metallic = 0.4
	_eye.material_override = _eye_mat
	_eye.position = keep + Vector3(0, 40.0, 18.5)
	_eye.scale = Vector3(1.0, 1.0, 0.35)
	add_child(_eye)
	var eye_light := OmniLight3D.new()
	eye_light.light_color = Color(1.0, 0.15, 0.1)
	eye_light.light_energy = 4.0
	eye_light.omni_range = 50.0
	eye_light.position = _eye.position + Vector3(0, 0, 6.0)
	add_child(eye_light)
	var mi := MeshInstance3D.new()
	mi.name = "CastleBody"
	mi.mesh = b.commit()
	mi.material_override = CityKit.metal_material()
	add_child(mi)
	var ni := MeshInstance3D.new()
	ni.name = "CastleNeon"
	ni.mesh = neon.commit()
	ni.material_override = CityKit.neon_material()
	ni.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ni)
	# 성문(문 E): 나온 사람은 성 앞 광장(남쪽)에 선다.
	door = RegionDoor.new()
	door.name = "CitadelDoor"
	door.destination = RegionDB.CITADEL
	door.door_prompt = "들어간다 · 기계성"
	door.door_label = "기계성"
	door.opening = Vector3(GATE_W, GATE_H, 3.0)
	door.position = gate + Vector3(0, 0, 3.4)
	door.rotation.y = 0.0
	add_child(door)
	var gl := OmniLight3D.new()
	gl.light_color = Color(1.0, 0.25, 0.18)
	gl.light_energy = 2.5
	gl.omni_range = 18.0
	gl.position = gate + Vector3(0, 6.0, 8.0)
	add_child(gl)
	# 성벽 밑의 차가운 조명 둘: 밤에도 검은 성벽이 하늘에서 떨어져 보이게 한다.
	for sx: float in [-1.0, 1.0]:
		var fl := OmniLight3D.new()
		fl.light_color = Color(0.7, 0.78, 1.0)
		fl.light_energy = 2.2
		fl.omni_range = 24.0
		fl.position = gate + Vector3(sx * 20.0, 1.5, 4.0)
		add_child(fl)


func _shape(center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	body.add_child(cs)


func _cyl(center: Vector3, radius: float, height: float) -> void:
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position = center
	body.add_child(cs)


func _process(delta: float) -> void:
	_t += delta
	if _eye_mat:
		_eye_mat.emission_energy_multiplier = 2.4 + 1.2 * (0.5 + 0.5 * sin(_t * 1.3))
