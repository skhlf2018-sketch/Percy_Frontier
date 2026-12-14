class_name RockKit
extends RefCounted
## 바위(기획서 §23.1 사실적 재질): 쪼개진 면이 각진 바위 덩이(boulder, rock.gdshader)와
## 물에 깎인 바위 기둥(pillar, 돌 결 재질, 식시티 선돌 등).

const ROCK := Color(0.42, 0.4, 0.36)
const MOSS := Color(0.26, 0.34, 0.14)


## 바위 덩이(원점이 밑면 가운데, 대략 반지름 1m, 아래 0.35m는 땅에 묻힌다). flat: 납작한 정도(1이면 둥글다)
## 2판: 쪼개진 면이 각진 바위. 타원체를 여러 평면으로 잘라 큰 면(쪼개진 자리)을 만들고, 잡음으로 모서리를 닳게 한 뒤
## 결 따라 층(지층)을 살짝 낸다. 각이 큰 모서리는 법선을 나눠 또렷하고, 완만한 곳은 부드럽게 이어진다.
## 정점 색: RGB = 바위 바탕색(바위마다 조금 다르다), A = 오목한 정도(틈·밑동은 1에 가깝다, 셰이더가 그늘·흙때로 쓴다).
## detail 1 = 가까운 모델(면 1,280개), 0 = 먼 모델(면 320개, 같은 모양).
static func boulder(seed_value: int, flat: float = 0.62, detail: int = 0) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var seed_off := Vector3(float(seed_value) * 0.71, float(seed_value) * 0.13, float(seed_value) * 0.37)
	var height := 1.0 * flat * rng.randf_range(0.85, 1.15)
	var half_h := (height + 0.35) * 0.5
	var center := Vector3(rng.randf_range(-0.05, 0.05), height - half_h, rng.randf_range(-0.05, 0.05))
	var radii := Vector3(rng.randf_range(0.95, 1.1), half_h * 1.12, rng.randf_range(0.72, 0.92))
	# 쪼개진 면: 바깥쪽에서 잘라 내는 평면들(옆·위를 고루, 아래는 땅에 묻혀 자르지 않는다)
	var planes: Array[Plane] = []
	var cuts := rng.randi_range(9, 13)
	for i in cuts:
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.25, 1.0), rng.randf_range(-1, 1))
		if n.length_squared() < 0.05:
			n = Vector3.UP
		n = n.normalized()
		planes.append(Plane(n, rng.randf_range(0.62, 0.86)))
	var ico := _sphere(3 if detail > 0 else 2)
	var pts := PackedVector3Array()
	var cavity := PackedFloat32Array()
	for v: Vector3 in ico.verts:
		# 단위 구 → 타원체(단위 공간에서 평면으로 자른다)
		var q := v
		for pl in planes:
			var dn := q.dot(pl.normal)
			if dn > pl.d:
				q = q * (pl.d / dn)
		# 닳은 모서리와 잔 굴곡(잡음은 면을 따라 조금만), 결 따라 층
		var nz := SpeciesModels.noise3(q * 2.1 + seed_off)
		var fine := SpeciesModels.noise3(q * 6.3 + seed_off * 1.3)
		var bump := 0.045 * nz + 0.018 * fine
		var strata := 0.02 * signf(sin(q.y * 11.0 + nz * 2.0)) * smoothstep(0.2, 0.9, 1.0 - absf(q.y))
		var len_q := q.length()
		var scale := 1.0 + bump + strata
		var p := center + Vector3(q.x * radii.x, q.y * radii.y, q.z * radii.z) * scale
		# 땅에 묻힌 아래쪽은 평평하게 눌러 둔다(묻힌 부분이 땅 밖으로 삐져나오지 않게).
		if p.y < -0.35:
			p.y = -0.35 + (p.y + 0.35) * 0.15
		pts.append(p)
		cavity.append(clampf(0.5 - bump * 6.0 - strata * 8.0 + (1.0 - len_q) * 0.4, 0.0, 1.0))
	# 면 법선과 각진 모서리 나누기
	var faces := ico.faces
	var fn: Array[Vector3] = []
	var adj: Array = []
	adj.resize(pts.size())
	for i in pts.size():
		adj[i] = []
	for fi in faces.size():
		var f: Vector3i = faces[fi]
		var n := (pts[f.y] - pts[f.x]).cross(pts[f.z] - pts[f.x])
		fn.append(n.normalized() if n.length_squared() > 1e-12 else Vector3.UP)
		(adj[f.x] as Array).append(fi)
		(adj[f.y] as Array).append(fi)
		(adj[f.z] as Array).append(fi)
	var tint := ROCK * rng.randf_range(0.88, 1.1)
	tint = tint.lerp(Color(0.46, 0.42, 0.36), rng.randf() * 0.4)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cos_split := cos(deg_to_rad(34.0))
	for fi in faces.size():
		var f: Vector3i = faces[fi]
		var nf := fn[fi]
		var corners: Array[int] = [f.x, f.z, f.y]
		# 바깥쪽에서 보이게 감는 방향을 맞춘다.
		if nf.dot(pts[f.x] - center) < 0.0:
			corners = [f.x, f.y, f.z]
		for vi in corners:
			var n_sum := Vector3.ZERO
			for other: int in adj[vi]:
				var no := fn[other]
				if no.dot(nf) >= cos_split:
					n_sum += no
			var nrm := n_sum.normalized() if n_sum.length_squared() > 1e-8 else nf
			if nrm.dot(nf) < 0.0:
				nrm = nf
			var p := pts[vi]
			# 땅에 닿는 밑동은 오목한 것으로 친다(흙때·그늘)
			var cav := clampf(cavity[vi] + smoothstep(0.05, -0.35, p.y) * 0.35, 0.0, 1.0)
			var c := tint * (0.92 + 0.16 * SpeciesModels.noise3(p * 0.9 + seed_off))
			st.set_color(Color(c, cav))
			st.set_normal(nrm)
			st.set_uv(Vector2(p.x + p.z, p.y))
			st.add_vertex(p)
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, material())
	return mesh


static var _material: ShaderMaterial
static var _ico_cache: Dictionary = {}


## 바위 재질(rock.gdshader): 바위 결 텍스처를 삼면 투영으로 입히고, 윗면 이끼·지의류, 밑동 흙때를 그린다.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://assets/shaders/rock.gdshader")
		_material.set_shader_parameter(&"rock_tex", TerrainTextures.get_texture(&"rock"))
	return _material


static func clear_cache() -> void:
	_material = null


## levels번 나눈 정이십면체(정점·면)
static func _sphere(levels: int) -> MeshKit.Icosphere:
	if _ico_cache.has(levels):
		return _ico_cache[levels]
	var base := MeshKit.icosphere()
	var ico := MeshKit.Icosphere.new()
	ico.verts = base.verts.duplicate()
	ico.faces = base.faces.duplicate()
	for l in levels - 1:
		var cache := {}
		var faces: Array[Vector3i] = []
		for f in ico.faces:
			var m: Array[int] = []
			for e: Vector2i in [Vector2i(f.x, f.y), Vector2i(f.y, f.z), Vector2i(f.z, f.x)]:
				var key := Vector2i(mini(e.x, e.y), maxi(e.x, e.y))
				if not cache.has(key):
					ico.verts.append(((ico.verts[e.x] + ico.verts[e.y]) * 0.5).normalized())
					cache[key] = ico.verts.size() - 1
				m.append(int(cache[key]))
			faces.append_array([Vector3i(f.x, m[0], m[2]), Vector3i(f.y, m[1], m[0]), Vector3i(f.z, m[2], m[1]),
				Vector3i(m[0], m[1], m[2])])
		ico.faces = faces
	_ico_cache[levels] = ico
	return ico


## 바위 기둥: 물에 깎여 울퉁불퉁한 바위 기둥(예전 늪턱 구렁 싸움터의 돌기둥, 지금은 식시티 선돌이 쓴다). 물 높이 아래는 젖어 짙고, 윗면에는 이끼가 앉았다.
static func pillar(seed_value: int, height: float, radius: float) -> Mesh:
	var b := RigBuilder.new()
	b.bone(&"root", &"", Vector3.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pts: Array[RigBuilder.P] = []
	var steps := 8
	var lean := Vector3(rng.randf_range(-0.35, 0.35), 0.0, rng.randf_range(-0.35, 0.35))
	for i in steps:
		var t := float(i) / float(steps - 1)
		var y := lerpf(-1.4, height, t)
		var r := lerpf(radius * 1.12, radius * 0.72, t) * rng.randf_range(0.9, 1.1)
		pts.append(RigBuilder.pt(Vector3(0, y, 0) + lean * t * t, r, r * rng.randf_range(0.85, 1.1), &"root"))
	var seed_off := Vector3(float(seed_value) * 0.37, 0.0, float(seed_value) * 0.11)
	b.section = func(th: float, c: Vector3) -> float:
		var q := Vector3(cos(th) * 1.6, c.y * 0.45, sin(th) * 1.6) + seed_off
		return 1.0 + 0.2 * SpeciesModels.noise3(q) + 0.07 * SpeciesModels.noise3(q * 3.1)
	var paint := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col := c
		# 결을 따라 층진 바위
		col = col.darkened(0.12 * (0.5 + 0.5 * sin(v.y * 5.0 + SpeciesModels.noise3(v * 0.8) * 2.0)))
		# 물에 잠겼던 아랫부분은 짙고 미끈하다
		col = col.lerp(Color(0.16, 0.15, 0.11), smoothstep(0.9, 0.1, v.y) * 0.8)
		# 윗면과 틈의 이끼
		var moss := smoothstep(0.35, 0.85, n.y) + smoothstep(0.2, 0.6, SpeciesModels.noise3(v * 1.3 + seed_off)) * 0.35
		col = col.lerp(MOSS.darkened(0.05), clampf(moss, 0.0, 1.0) * 0.75)
		return Color(col, c.a)
	b.loft(pts, CreatureMaterials.Kind.STONE, ROCK, ROCK.darkened(0.25), 20, 3, Vector3.BACK, true, true, paint)
	b.section = Callable()
	BeastModels.rock_lumps(b, &"root", Vector3(0, -0.1, 0), 5, 0.55, rng, 0.8, ROCK.darkened(0.1))
	return b.build().mesh


## 바위 무늬: 갈라진 금, 윗면의 이끼, 땅에 묻힌 아랫부분의 흙물
static func _paint(seed_off: Vector3) -> Callable:
	return func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col := c
		var crack := smoothstep(0.06, 0.0, absf(SpeciesModels.noise3(v * 2.6 + seed_off)))
		col = col.darkened(crack * 0.45)
		col = col.darkened(0.1 * SpeciesModels.noise3(v * 1.1 + seed_off))
		var moss := smoothstep(0.45, 0.9, n.y) * smoothstep(-0.1, 0.45, SpeciesModels.noise3(v * 1.4 + seed_off * 1.7))
		col = col.lerp(MOSS, moss * 0.8)
		col = col.lerp(Color(0.24, 0.21, 0.16), smoothstep(0.15, -0.2, v.y) * 0.7)
		return Color(col, c.a)
