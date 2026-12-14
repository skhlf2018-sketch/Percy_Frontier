class_name TreeKit
extends RefCounted
## 사실적인 나무·덤불 모델(기획서 §23.1 고품질 숲, §12 지역 1의 숲). 2판: 부피 있는 수관.
## - 줄기: 굵기가 마디마다 바뀌고, 밑동은 판뿌리(골이 진 뿌리 날개)로 퍼지며 굵은 뿌리가 땅으로 뻗는다.
## - 가지: 줄기 → 큰 가지 → 잔가지 두 단계로 갈라지고, 위로 휘어 오른다. 잎 뭉치는 가지 끝을 따라 달린다.
## - 잎 뭉치: 잎가지 카드 여러 장이 뭉치 가운데에서 사방으로 뻗고(별 모양), 카드마다 가운데가 접혀 있어
##   옆에서 봐도 납작하지 않다. 법선은 뭉치 가운데에서 바깥을 향하는 구 법선과 수관 법선을 섞어(둥글게 굽힌 법선)
##   뭉치 하나하나가 둥근 덩어리처럼 빛을 받는다. 수관 안쪽 뭉치·아래를 향한 면은 그늘(차폐)이 진다.
## 정점 색: RGB = 껍질·잎의 바탕색, A = 나무 전체가 바람에 휘는 정도(밑동 0 → 꼭대기 1).
## UV2.x = 종류(0 껍질, 1 잎가지, 2 솔잎 가지), UV2.y = 카드마다 다른 난수(색 변화).
## CUSTOM0: x = 가지의 흔들림 위상(0~1), y = 가지가 따로 흔들리는 정도(가지 밑 0 → 끝 1), z = 구운 가림(0 밝다 ~ 1 어둡다,
## CUSTOM0이 없는 메시도 밝게 보이게 거꾸로 담는다), w = 잎 떨림.
## 가까운 모델(detail = 1)과 먼 모델(detail = 0, 뭉치·카드가 적고 크다)을 따로 만든다.

const KIND_BARK := 0.0
const KIND_LEAF := 1.0
const KIND_NEEDLE := 2.0
const TREE_SHADER := preload("res://assets/shaders/tree.gdshader")

const BARK_BROWN := Color(0.29, 0.24, 0.19)
const BARK_PINE := Color(0.36, 0.26, 0.19)
const BARK_DEAD := Color(0.42, 0.39, 0.35)
const LEAF_TINTS: Array[Color] = [
	Color(0.36, 0.5, 0.24), Color(0.42, 0.54, 0.24), Color(0.32, 0.46, 0.22), Color(0.46, 0.55, 0.26),
]
const PINE_TINT := Color(0.26, 0.4, 0.26)

static var _material: ShaderMaterial

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var tangents := PackedFloat32Array()
var uvs := PackedVector2Array()
var uv2s := PackedVector2Array()
var colors := PackedColorArray()
var custom := PackedFloat32Array()
var indices := PackedInt32Array()

## 지금 만드는 가지의 바람 정보(_vert가 CUSTOM0에 넣는다). 부르는 쪽이 정하지 않으면 줄기처럼 흔들린다.
var cur_phase := 0.0
var cur_flex := 0.0
## 구운 차폐(0~1). 관(줄기·가지)에 쓰인다. 잎 카드는 수관 안 깊이로 따로 구한다.
var cur_ao := 1.0
## 수관 반지름(잎 뭉치의 차폐를 수관 안 깊이로 구할 때). 0이면 뭉치 자리만으로 어림한다.
var crown_radius := 0.0
## 관의 밑동 판뿌리: 골의 수(0이면 없음)와 판뿌리가 사라지는 높이(미터)
var flare_lobes := 0
var flare_height := 0.0
var flare_amount := 0.0


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = TREE_SHADER
		_material.set_shader_parameter(&"leaf_tex", FoliageTextures.get_texture(&"leaves"))
		_material.set_shader_parameter(&"needle_tex", FoliageTextures.get_texture(&"needles"))
		_material.set_shader_parameter(&"bark_tex", FoliageTextures.get_texture(&"bark"))
	return _material


static func clear_cache() -> void:
	_material = null


# --- 기본 도형 ---

func _vert(p: Vector3, n: Vector3, t: Vector3, uv: Vector2, kind: float, rnd: float, col: Color,
		ao: float = -1.0, flutter: float = 0.0) -> int:
	verts.append(p)
	normals.append(n)
	tangents.append_array([t.x, t.y, t.z, 1.0])
	uvs.append(uv)
	uv2s.append(Vector2(kind, rnd))
	colors.append(col)
	custom.append_array([cur_phase, cur_flex, 1.0 - (cur_ao if ao < 0.0 else ao), flutter])
	return verts.size() - 1


## 줄기·가지: 점을 따라 이어진 매끈한 관. radii는 점마다의 반지름, sways는 점마다 흔들림(정점 색 A).
## flare_lobes가 있으면 밑동이 골진 판뿌리로 퍼진다. 가지 흔들림(CUSTOM0.y)은 관을 따라 cur_flex까지 는다.
func tube(points: Array[Vector3], radii: Array[float], sides: int, col: Color, sways: Array[float]) -> void:
	var n := points.size()
	if n < 2:
		return
	var tans: Array[Vector3] = []
	for i in n:
		var d := points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]
		tans.append(d.normalized() if d.length_squared() > 1e-8 else Vector3.UP)
	var side := tans[0].cross(Vector3.FORWARD if absf(tans[0].z) < 0.9 else Vector3.RIGHT).normalized()
	var circ := TAU * radii[0]
	var repeats := maxf(roundf(circ / 0.45), 1.0)
	var along := 0.0
	var total := 0.0
	for i in range(1, n):
		total += points[i].distance_to(points[i - 1])
	var flex_end := cur_flex
	var base := verts.size()
	var lobe_off := float(base % 7) * 0.9
	for i in n:
		if i > 0:
			side = (side - tans[i] * tans[i].dot(side)).normalized()
			along += points[i].distance_to(points[i - 1])
		var up := tans[i].cross(side).normalized()
		var t_along := along / maxf(total, 0.001)
		cur_flex = flex_end * t_along * t_along
		# 판뿌리: 밑동 가까이에서만 골이 깊다.
		var flare := 0.0
		if flare_lobes > 0 and flare_height > 0.0:
			flare = pow(clampf(1.0 - (points[i].y - points[0].y) / flare_height, 0.0, 1.0), 2.2) * flare_amount
		# 밑동은 땅에 가까워 어둡다.
		var ao := cur_ao * lerpf(0.55, 1.0, clampf(points[i].y / 1.6, 0.0, 1.0))
		for j in sides + 1:
			var a := TAU * float(j) / float(sides)
			var dir := side * cos(a) + up * sin(a)
			var tangent := (-side * sin(a) + up * cos(a)).normalized()
			var r := radii[i]
			var nrm := dir
			if flare > 0.0:
				var lobe := pow(maxf(cos(a * float(flare_lobes) + lobe_off), 0.0), 3.0)
				r *= 1.0 + flare * lobe
				# 골 사이는 안쪽으로 패여 어둡다.
				var groove := 1.0 - lobe
				_vert(points[i] + dir * r, nrm, tangent, Vector2(float(j) / float(sides) * repeats, along / 0.45), KIND_BARK,
					0.0, Color(col, sways[i]), ao * lerpf(1.0, 0.72, groove * flare / maxf(flare_amount, 0.01)))
				continue
			_vert(points[i] + dir * r, nrm, tangent, Vector2(float(j) / float(sides) * repeats, along / 0.45), KIND_BARK, 0.0,
				Color(col, sways[i]), ao)
	cur_flex = flex_end
	for i in n - 1:
		for j in sides:
			var a := base + i * (sides + 1) + j
			var b := a + 1
			var c := a + sides + 1
			var d := c + 1
			indices.append_array([a, c, b, b, c, d])


## 잎 카드: center를 가운데로 right·up 방향 크기 w·h의 판. 아래(밑동) 쪽 흔들림 sway0, 위쪽 sway1.
## 법선은 normal 하나(예전과 같다). 둥글게 굽힌 법선이 필요하면 _bent_card를 쓴다.
func card(center: Vector3, right: Vector3, up: Vector3, w: float, h: float, normal: Vector3, col: Color, kind: float,
		rnd: float, sway0: float, sway1: float) -> void:
	var r := right.normalized() * w * 0.5
	var u := up.normalized() * h * 0.5
	var t := right.normalized()
	var a := _vert(center - r - u, normal, t, Vector2(0, 1), kind, rnd, Color(col, sway0), -1.0, 0.3)
	var b := _vert(center + r - u, normal, t, Vector2(1, 1), kind, rnd, Color(col, sway0), -1.0, 0.3)
	var c := _vert(center + r + u, normal, t, Vector2(1, 0), kind, rnd, Color(col, sway1), -1.0, 1.0)
	var d := _vert(center - r + u, normal, t, Vector2(0, 0), kind, rnd, Color(col, sway1), -1.0, 1.0)
	indices.append_array([a, b, c, a, c, d])


## 가운데가 접힌 잎 카드(세로 줄 세 개, 삼각형 네 개. fold가 0이면 접지 않은 판, 삼각형 둘). 밑동(base)에서 up 쪽으로 h만큼 뻗는다.
## 정점마다 법선을 bend_center에서 바깥으로 굽히고(수관 법선 crown_n과 섞는다), 차폐 ao0(밑동)~ao1(끝).
## fold: 접힌 깊이(카드 폭에 대한 비율). 앞(face) 쪽으로 가운데 줄이 솟는다. 끝은 조금 처진다.
func _bent_card(base: Vector3, right: Vector3, up: Vector3, face: Vector3, w: float, h: float, bend_center: Vector3,
		crown_n: Vector3, col: Color, kind: float, rnd: float, sway0: float, sway1: float, ao0: float, ao1: float,
		fold: float = 0.18) -> void:
	var rr := right.normalized()
	var uu := up.normalized()
	var ff := face.normalized()
	var first := verts.size()
	# 접지 않는 카드는 세로 줄 두 개(삼각형 둘)로 가볍게 만든다.
	var cols := 3 if fold > 0.0 else 2
	for row in 2:
		var v := float(row)
		var droop := -Vector3.UP * h * 0.1 * v
		for colm in cols:
			var u := float(colm) / float(cols - 1)
			var x := (u - 0.5) * w
			var lift := (1.0 - absf(u - 0.5) * 2.0) * fold * w
			var p := base + rr * x + uu * (h * v) + ff * lift + droop
			var sph := (p - bend_center)
			sph = sph.normalized() if sph.length_squared() > 1e-6 else uu
			var nrm := (sph * 0.62 + crown_n * 0.38 + Vector3.UP * 0.12).normalized()
			_vert(p, nrm, rr, Vector2(u, 1.0 - v), kind, rnd, Color(col, lerpf(sway0, sway1, v)), lerpf(ao0, ao1, v), v)
	for colm in cols - 1:
		var a := first + colm
		var b := a + 1
		var c := a + cols
		var d := c + 1
		indices.append_array([a, b, d, a, d, c])


func commit() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


# --- 도우미 ---

static func _rand_dir(rng: RandomNumberGenerator) -> Vector3:
	var z := rng.randf_range(-1.0, 1.0)
	var a := rng.randf() * TAU
	var r := sqrt(1.0 - z * z)
	return Vector3(r * cos(a), z, r * sin(a))


## 수관(타원체) 가운데에서 바깥을 향하는 법선
static func _crown_normal(p: Vector3, center: Vector3, squash: float) -> Vector3:
	var d := p - center
	d.y /= squash
	return d.normalized() if d.length_squared() > 1e-6 else Vector3.UP


## 수관 안 깊이에 따른 차폐: 바깥 껍질은 밝고(1), 가운데·아래쪽은 어둡다.
func _crown_ao(p: Vector3, crown: Vector3, squash: float) -> float:
	var d := p - crown
	d.y /= squash
	var rad := crown_radius if crown_radius > 0.0 else maxf(d.length() * 1.15, 0.5)
	var depth := clampf(d.length() / rad, 0.0, 1.2)
	var below := clampf(-d.y / rad, 0.0, 1.0)
	return clampf(lerpf(0.38, 1.0, smoothstep(0.15, 0.95, depth)) - below * 0.22, 0.25, 1.0)


## 잎 뭉치: 뭉치 가운데(at)에서 카드가 사방으로 뻗는 별 모양 덩어리. 카드는 대체로 바깥·위를 향한다.
## 법선은 뭉치 가운데에서 바깥으로 굽혀(수관 법선과 섞어) 뭉치마다 둥글게 빛을 받는다.
func _leaf_cluster(rng: RandomNumberGenerator, at: Vector3, count: int, size: float, crown: Vector3, squash: float,
		tint: Color, kind: float) -> void:
	var outward := _crown_normal(at, crown, squash)
	var ao_c := _crown_ao(at, crown, squash)
	var saved_phase := cur_phase
	var saved_flex := cur_flex
	# 뭉치마다 조금씩 다른 위상으로 따로 흔들린다(가지 위상에 가깝게).
	cur_phase = fposmod(saved_phase + rng.randf_range(-0.08, 0.08), 1.0)
	cur_flex = maxf(saved_flex, 0.75)
	var bend_center := at - outward * size * 0.25
	for k in count:
		# 카드가 뻗는 방향: 바깥쪽 반구에 고루, 위로 조금 더
		var dir := _rand_dir(rng)
		if dir.dot(outward) < -0.2:
			dir = (dir - outward * dir.dot(outward) * 1.6).normalized()
		dir = (dir + outward * 0.55 + Vector3.UP * 0.25).normalized()
		var face := dir.cross(_rand_dir(rng)).cross(dir).normalized()
		if face.dot(outward + Vector3.UP * 0.5) < 0.0:
			face = -face
		var right := dir.cross(face).normalized()
		if right.length_squared() < 0.01:
			right = Vector3.RIGHT
		var s := size * rng.randf_range(0.7, 1.1)
		var start := at + _rand_dir(rng) * size * 0.12 - dir * s * 0.18
		var shade := rng.randf_range(0.85, 1.12)
		var face_ao := clampf(0.75 + 0.25 * face.dot(outward), 0.55, 1.0)
		_bent_card(start, right, dir, face, s * 0.78, s, bend_center, outward, tint * shade, kind, rng.randf(),
			0.6, 1.0, ao_c * 0.82 * face_ao, minf(ao_c * 1.08, 1.0) * face_ao)
	cur_phase = saved_phase
	cur_flex = saved_flex


## 잎 뭉치(먼 모델용): 서로 비스듬히 엇갈린 큰 카드 몇 장(접지 않는다)
func _leaf_cluster_far(rng: RandomNumberGenerator, at: Vector3, count: int, size: float, crown: Vector3, squash: float,
		tint: Color, kind: float) -> void:
	var outward := _crown_normal(at, crown, squash)
	var ao_c := _crown_ao(at, crown, squash)
	for k in count:
		var a := TAU * float(k) / float(count) + rng.randf_range(-0.3, 0.3)
		var flat := Vector3(cos(a), 0.0, sin(a))
		var dir := (outward * 0.6 + flat * 0.5 + Vector3.UP * 0.35).normalized()
		var face := flat.cross(dir).cross(dir).normalized()
		if face.dot(outward) < 0.0:
			face = -face
		var right := dir.cross(face).normalized()
		var s := size * rng.randf_range(0.85, 1.1)
		_bent_card(at - dir * s * 0.45, right, dir, face, s * 0.85, s, at - outward * size * 0.3, outward,
			tint * rng.randf_range(0.88, 1.08), kind, rng.randf(), 0.6, 1.0, ao_c * 0.85, ao_c, 0.0)


## 가지 하나: from에서 dir 쪽으로 length만큼, 끝이 위로 휘어 오른다(curl). 점 목록을 돌려준다.
static func _branch_points(from: Vector3, dir: Vector3, length: float, curl: float, segs: int,
		rng: RandomNumberGenerator, wobble: float = 0.12) -> Array[Vector3]:
	var pts: Array[Vector3] = [from]
	var d := dir.normalized()
	var p := from
	var step := length / float(segs)
	for i in segs:
		d = (d + Vector3.UP * curl / float(segs) + _rand_dir(rng) * wobble).normalized()
		p += d * step
		pts.append(p)
	return pts


# --- 나무 ---

## 활엽수. detail 1 = 가까운 모델, 0 = 먼 모델(잎 뭉치가 적고 크다). 반환 메시의 원점은 밑동.
static func broadleaf(seed_value: int, detail: int = 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := TreeKit.new()
	var height := rng.randf_range(6.5, 9.5)
	var trunk_top := height * rng.randf_range(0.55, 0.65)
	var lean := Vector3(rng.randf_range(-0.4, 0.4), 0.0, rng.randf_range(-0.4, 0.4))
	var r0 := rng.randf_range(0.26, 0.36)
	var trunk: Array[Vector3] = []
	var trunk_r: Array[float] = []
	var trunk_s: Array[float] = []
	var segs := 9 if detail > 0 else 5
	for i in segs + 1:
		var t := float(i) / float(segs)
		var wob := Vector3(sin(t * 5.0 + float(seed_value)) * 0.09, 0.0, cos(t * 4.0 + float(seed_value)) * 0.09)
		trunk.append(Vector3(0, trunk_top * t, 0) + lean * t * t + wob * t)
		# 마디마다 굵기가 조금씩 다르고(가지가 난 자리는 불룩), 밑동은 넓게 퍼진다.
		var knot := 1.0 + 0.05 * sin(t * 17.0 + float(seed_value) * 1.3)
		trunk_r.append(r0 * (1.0 + 0.5 * pow(1.0 - t, 5.0)) * lerpf(1.0, 0.6, t) * knot)
		trunk_s.append(t * 0.2)
	var bark := BARK_BROWN * rng.randf_range(0.9, 1.1)
	if detail > 0:
		k.flare_lobes = rng.randi_range(4, 6)
		k.flare_height = 1.1
		k.flare_amount = 0.55
	k.tube(trunk, trunk_r, 12 if detail > 0 else 6, bark, trunk_s)
	k.flare_lobes = 0
	# 땅 위로 드러난 굵은 뿌리(가까운 모델만)
	if detail > 0:
		k._roots(rng, r0 * 1.2, rng.randi_range(4, 6), bark * 0.92, 1.1)
	var crown := Vector3(0, height * 0.72, 0) + lean
	var crown_r := height * rng.randf_range(0.3, 0.36)
	var squash := 0.8
	k.crown_radius = crown_r
	var tint := LEAF_TINTS[rng.randi() % LEAF_TINTS.size()] * rng.randf_range(0.92, 1.08)
	var tips: Array = []   # [자리, 위상, 크기 배율]
	var branches := rng.randi_range(5, 7)
	for i in branches:
		var a := TAU * float(i) / float(branches) + rng.randf_range(-0.35, 0.35)
		var from_t := rng.randf_range(0.62, 0.98)
		var idx := clampi(int(from_t * segs), 1, segs)
		var from := trunk[idx]
		var el := deg_to_rad(rng.randf_range(24.0, 55.0))
		var dir := Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el))
		var length := crown_r * rng.randf_range(0.85, 1.15)
		var phase := rng.randf()
		k.cur_phase = phase
		k.cur_flex = 0.55
		k.cur_ao = 0.85
		var pts := _branch_points(from, dir, length, 0.6, 4 if detail > 0 else 2, rng)
		var rr: Array[float] = []
		var ss: Array[float] = []
		for j in pts.size():
			var t := float(j) / float(pts.size() - 1)
			rr.append(lerpf(trunk_r[idx] * 0.55, 0.035, pow(t, 0.8)))
			ss.append(lerpf(0.2, 0.55, t))
		k.tube(pts, rr, 6 if detail > 0 else 4, bark, ss)
		tips.append([pts[pts.size() - 1], phase, 1.0])
		# 잔가지: 큰 가지 중간에서 갈라진다.
		var subs := rng.randi_range(2, 4) if detail > 0 else 1
		for s in subs:
			var at_i := clampi(rng.randi_range(1, pts.size() - 2), 1, pts.size() - 1)
			var p := pts[at_i]
			var sd := dir.rotated(Vector3.UP, rng.randf_range(-0.9, 0.9) * (1.0 if s % 2 == 0 else -1.0))
			sd = (sd + Vector3.UP * rng.randf_range(0.1, 0.6)).normalized()
			var sl := length * rng.randf_range(0.35, 0.55)
			k.cur_phase = fposmod(phase + rng.randf_range(0.1, 0.3), 1.0)
			k.cur_flex = 0.8
			var sp := _branch_points(p, sd, sl, 0.4, 2, rng, 0.15)
			if detail > 0:
				var sr: Array[float] = [rr[at_i] * 0.6, 0.03, 0.015]
				var sw: Array[float] = [ss[at_i], ss[at_i] + 0.15, ss[at_i] + 0.3]
				k.tube(sp, sr, 4, bark, sw)
			tips.append([sp[sp.size() - 1], k.cur_phase, 0.9])
	k.cur_ao = 1.0
	# 수관 겉면의 빈자리를 메우는 뭉치(수관이 비어 보이지 않게, 꼭대기는 꼭 덮는다)
	tips.append([crown + Vector3(0, crown_r * squash * 0.75, 0), 0.5, 1.0])
	var fill := 8 if detail > 0 else 6
	for i in fill:
		var dirv := _rand_dir(rng)
		dirv.y = absf(dirv.y) * 0.9 + 0.05
		var p := crown + dirv.normalized() * Vector3(crown_r, crown_r * squash, crown_r) * rng.randf_range(0.6, 0.9)
		tips.append([p, rng.randf(), 0.9])
	var per := 6 if detail > 0 else 3
	var size := 1.45 if detail > 0 else 2.5
	for tip: Array in tips:
		k.cur_phase = float(tip[1])
		k.cur_flex = 0.8
		var at: Vector3 = tip[0]
		if detail > 0:
			k._leaf_cluster(rng, at, per, size * float(tip[2]), crown, squash, tint, KIND_LEAF)
		elif float(tip[2]) >= 0.85:
			k._leaf_cluster_far(rng, at, per, size * float(tip[2]), crown, squash, tint, KIND_LEAF)
	return k.commit()


## 땅 위로 드러난 굵은 뿌리: 밑동에서 사방으로 뻗어 흙에 묻힌다.
func _roots(rng: RandomNumberGenerator, r: float, count: int, col: Color, spread: float) -> void:
	cur_flex = 0.0
	for i in count:
		var a := TAU * float(i) / float(count) + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0.0, sin(a))
		var len_r := spread * rng.randf_range(0.8, 1.3)
		var pts: Array[Vector3] = [out * r * 0.5 + Vector3.UP * r * 1.4, out * (r + len_r * 0.45) + Vector3.UP * r * 0.35,
			out * (r + len_r) + Vector3.UP * 0.02 + out.cross(Vector3.UP) * rng.randf_range(-0.2, 0.2),
			out * (r + len_r * 1.5) - Vector3.UP * 0.18]
		var rr: Array[float] = [r * 0.55, r * 0.38, r * 0.2, r * 0.06]
		var ss: Array[float] = [0.0, 0.0, 0.0, 0.0]
		cur_ao = 0.7
		tube(pts, rr, 5, col, ss)
	cur_ao = 1.0


## 고목(랜드마크): 판뿌리와 드러난 뿌리, 크게 벌어진 굵은 가지와 잔가지, 넓은 수관. 높이 약 20m.
static func ancient(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := TreeKit.new()
	var bark := BARK_BROWN * 0.95
	var trunk: Array[Vector3] = []
	var trunk_r: Array[float] = []
	var trunk_s: Array[float] = []
	var top_y := 11.0
	for i in 13:
		var t := float(i) / 12.0
		trunk.append(Vector3(sin(t * 3.1) * 0.5, top_y * t, cos(t * 2.3) * 0.4 - 0.2))
		trunk_r.append(2.2 * (1.0 + 0.45 * pow(1.0 - t, 5.0)) * lerpf(1.0, 0.55, t) * (1.0 + 0.04 * sin(t * 23.0)))
		trunk_s.append(t * 0.05)
	k.flare_lobes = 7
	k.flare_height = 3.2
	k.flare_amount = 0.45
	k.tube(trunk, trunk_r, 28, bark, trunk_s)
	k.flare_lobes = 0
	# 드러난 뿌리
	for i in 8:
		var a := TAU * float(i) / 8.0 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0.0, sin(a))
		var root: Array[Vector3] = [out * 1.6 + Vector3.UP * 1.6, out * 3.0 + Vector3.UP * 0.55, out * 4.6 + Vector3.UP * 0.05,
			out * 6.4 - Vector3.UP * 0.3 + out.cross(Vector3.UP) * rng.randf_range(-0.6, 0.6)]
		var rr: Array[float] = [1.0, 0.62, 0.34, 0.1]
		var ss: Array[float] = [0.0, 0.0, 0.0, 0.0]
		k.cur_ao = 0.72
		k.tube(root, rr, 12, bark * 0.9, ss)
	k.cur_ao = 1.0
	var crown := Vector3(0, 16.5, 0)
	var crown_r := 8.0
	var squash := 0.6
	k.crown_radius = crown_r
	var tips: Array = []
	for i in 8:
		var a := TAU * float(i) / 8.0 + rng.randf_range(-0.25, 0.25)
		var from := trunk[rng.randi_range(9, 12)]
		var el := deg_to_rad(rng.randf_range(22.0, 48.0))
		var dir := Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el))
		var length := rng.randf_range(6.5, 9.0)
		var phase := rng.randf()
		k.cur_phase = phase
		k.cur_flex = 0.3
		k.cur_ao = 0.8
		var pts := _branch_points(from, dir, length, 0.9, 5, rng, 0.1)
		var rr: Array[float] = []
		var ss: Array[float] = []
		for j in pts.size():
			var t := float(j) / float(pts.size() - 1)
			rr.append(lerpf(0.8, 0.1, pow(t, 0.8)))
			ss.append(lerpf(0.05, 0.3, t))
		k.tube(pts, rr, 12, bark, ss)
		tips.append([pts[pts.size() - 1], phase])
		for s in 3:
			var at_i := rng.randi_range(2, pts.size() - 2)
			var sd := (dir.rotated(Vector3.UP, rng.randf_range(-1.0, 1.0)) + Vector3.UP * rng.randf_range(0.2, 0.7)).normalized()
			k.cur_phase = fposmod(phase + rng.randf_range(0.1, 0.3), 1.0)
			k.cur_flex = 0.7
			var sp := _branch_points(pts[at_i], sd, length * rng.randf_range(0.3, 0.45), 0.5, 3, rng, 0.15)
			var sr: Array[float] = [rr[at_i] * 0.55, rr[at_i] * 0.3, 0.06, 0.02]
			var sw: Array[float] = [ss[at_i], ss[at_i] + 0.1, ss[at_i] + 0.2, ss[at_i] + 0.3]
			k.tube(sp, sr, 6, bark, sw)
			tips.append([sp[sp.size() - 1], k.cur_phase])
			tips.append([sp[1], k.cur_phase])
	k.cur_ao = 1.0
	for i in 20:
		var dirv := _rand_dir(rng)
		dirv.y = absf(dirv.y) * 0.8 + 0.1
		tips.append([crown + dirv.normalized() * Vector3(crown_r, crown_r * squash, crown_r) * rng.randf_range(0.55, 0.92),
			rng.randf()])
	var tint := LEAF_TINTS[1] * 0.92
	for tip: Array in tips:
		k.cur_phase = float(tip[1])
		k.cur_flex = 0.6
		k._leaf_cluster(rng, tip[0], 10, 2.2, crown, squash, tint, KIND_LEAF)
	return k.commit()


## 침엽수: 곧은 줄기를 따라 돌려난 가지 층. 가지(가는 관)는 아래로 처졌다가 끝이 들리고, 가지마다 솔잎 가지 카드가
## 가지를 따라 겹겹이 달린다. 아래 가지는 길고 위로 갈수록 짧아 원뿔 실루엣이 된다. 줄기 가까운 안쪽은 그늘지다.
static func pine(seed_value: int, detail: int = 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := TreeKit.new()
	var height := rng.randf_range(9.0, 13.0)
	var r0 := rng.randf_range(0.22, 0.3)
	var trunk: Array[Vector3] = []
	var trunk_r: Array[float] = []
	var trunk_s: Array[float] = []
	var segs := 9 if detail > 0 else 5
	for i in segs + 1:
		var t := float(i) / float(segs)
		trunk.append(Vector3(sin(t * 3.0 + float(seed_value)) * 0.06, height * t, cos(t * 2.0) * 0.06))
		trunk_r.append(r0 * (1.0 + 0.4 * pow(1.0 - t, 6.0)) * lerpf(1.0, 0.1, t))
		trunk_s.append(t * 0.3)
	var bark := BARK_PINE * rng.randf_range(0.9, 1.1)
	if detail > 0:
		k.flare_lobes = rng.randi_range(5, 7)
		k.flare_height = 0.8
		k.flare_amount = 0.45
	k.tube(trunk, trunk_r, 12 if detail > 0 else 5, bark, trunk_s)
	k.flare_lobes = 0
	var tint := PINE_TINT * rng.randf_range(0.88, 1.1)
	var y := height * rng.randf_range(0.2, 0.28)
	var whorl := 0
	var axis_c := Vector3(0, height * 0.5, 0)
	while y < height - 0.6:
		var t := y / height
		var count := (rng.randi_range(5, 7) if detail > 0 else 5)
		var length := lerpf(3.4, 0.8, pow(t, 0.9)) * rng.randf_range(0.9, 1.1)
		for i in count:
			var a := TAU * float(i) / float(count) + float(whorl) * 0.7 + rng.randf_range(-0.2, 0.2)
			var out := Vector3(cos(a), 0.0, sin(a))
			var droop := rng.randf_range(0.2, 0.45) * lerpf(1.0, 0.4, t)
			var dir := (out - Vector3.UP * droop).normalized()
			var right := out.cross(Vector3.UP).normalized()
			var from := Vector3(0, y, 0)
			k.cur_phase = rng.randf()
			k.cur_flex = 0.7
			k.cur_ao = lerpf(0.5, 0.85, t)
			# 가지: 아래로 처졌다가 끝이 들린다.
			var mid := from + dir * length * 0.55
			var tip := from + out * length - Vector3.UP * droop * length * 0.6 + Vector3.UP * 0.25
			if detail > 0 and t < 0.32:
				var br: Array[Vector3] = [from, mid, tip]
				var rr: Array[float] = [trunk_r[clampi(int(t * segs), 0, segs)] * 0.35, 0.03, 0.012]
				var ss: Array[float] = [0.3, 0.55, 0.8]
				k.tube(br, rr, 3, bark * 0.9, ss)
			# 솔잎 가지: 가지를 따라 두세 마디, 마디마다 누운 카드와 비스듬히 선 카드
			var nodes := 1
			for n in nodes:
				var u0 := float(n) / float(nodes)
				var u1 := float(n + 1) / float(nodes)
				var p0 := from.lerp(mid, minf(u0 * 2.0, 1.0)) if u0 < 0.5 else mid.lerp(tip, (u0 - 0.5) * 2.0)
				var p1 := from.lerp(mid, minf(u1 * 2.0, 1.0)) if u1 < 0.5 else mid.lerp(tip, (u1 - 0.5) * 2.0)
				var seg_dir := (p1 - p0).normalized()
				var seg_len := p0.distance_to(p1) * 1.35
				var w := seg_len * (1.05 if detail > 0 else 1.3) * lerpf(1.0, 0.7, u0)
				var ao0 := lerpf(0.58, 1.0, u0) * lerpf(0.88, 1.05, t)
				var ao1 := lerpf(0.58, 1.0, u1) * lerpf(0.88, 1.05, t)
				var start := p0 - seg_dir * seg_len * 0.12
				var cone_n := (out * 0.75 + Vector3.UP * 0.65).normalized()
				# 누운 카드(위에서 보이는 면)
				var face_up := right.cross(seg_dir).normalized()
				if face_up.y < 0.0:
					face_up = -face_up
				k._bent_card(start, right, seg_dir, face_up, w, seg_len, p0 - Vector3.UP * 0.4 - out * 0.3, cone_n,
					tint * rng.randf_range(0.85, 1.1), KIND_NEEDLE, rng.randf(), 0.4, 0.9, minf(ao0, 1.0), minf(ao1, 1.0), 0.0)
				# 비스듬히 선 카드(옆에서 봐도 두툼하게)
				var tilted := (right * 0.55 + Vector3.UP * 0.83).normalized()
				var face_t := tilted.cross(seg_dir).normalized()
				if face_t.dot(out) < 0.0:
					face_t = -face_t
				k._bent_card(start + Vector3.UP * 0.05, tilted, seg_dir, face_t, w * 0.8, seg_len * 0.95,
					p0 - out * 0.3, cone_n, tint * rng.randf_range(0.8, 1.05), KIND_NEEDLE, rng.randf(), 0.4, 0.9,
					minf(ao0 * 0.95, 1.0), minf(ao1 * 0.95, 1.0), 0.0)
		y += lerpf(0.82, 0.5, t) * rng.randf_range(0.9, 1.15)
		whorl += 1
	k.cur_ao = 1.0
	k.cur_flex = 0.9
	# 꼭대기 순
	var top := Vector3(0, height - 0.6, 0)
	for i in 3:
		var right := Vector3(cos(float(i) * PI / 3.0), 0.0, sin(float(i) * PI / 3.0))
		k._bent_card(top, right, Vector3.UP, right.cross(Vector3.UP), 0.7, 1.7, top, Vector3.UP, tint * 1.05, KIND_NEEDLE,
			rng.randf(), 0.8, 1.0, 0.9, 1.0, 0.0)
	return k.commit()


## 죽은 나무: 잎 없이 회색으로 마른 줄기, 두 단계로 갈라져 꺾인 가지, 부러진 가지 끝
static func dead(seed_value: int, detail: int = 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := TreeKit.new()
	var height := rng.randf_range(5.0, 8.0)
	var r0 := rng.randf_range(0.24, 0.32)
	var lean := Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
	var trunk: Array[Vector3] = []
	var trunk_r: Array[float] = []
	var trunk_s: Array[float] = []
	var segs := 8 if detail > 0 else 5
	for i in segs + 1:
		var t := float(i) / float(segs)
		var twist := Vector3(sin(t * 6.0 + float(seed_value)) * 0.12, 0.0, cos(t * 5.0) * 0.1) * t
		trunk.append(Vector3(0, height * t, 0) + lean * t * t + twist)
		trunk_r.append(r0 * (1.0 + 0.5 * pow(1.0 - t, 6.0)) * lerpf(1.0, 0.25, t) * (1.0 + 0.06 * sin(t * 19.0)))
		trunk_s.append(t * 0.15)
	var bark := BARK_DEAD * rng.randf_range(0.85, 1.1)
	if detail > 0:
		k.flare_lobes = rng.randi_range(3, 5)
		k.flare_height = 0.9
		k.flare_amount = 0.6
	k.tube(trunk, trunk_r, 8 if detail > 0 else 5, bark, trunk_s)
	k.flare_lobes = 0
	if detail > 0:
		k._roots(rng, r0 * 1.1, 4, bark * 0.95, 0.9)
	for i in rng.randi_range(4, 6):
		var from_t := rng.randf_range(0.35, 0.92)
		var idx := clampi(int(from_t * segs), 1, segs)
		var from := trunk[idx]
		var a := rng.randf() * TAU
		var el := deg_to_rad(rng.randf_range(10.0, 50.0))
		var dir := Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el))
		var length := rng.randf_range(1.4, 2.8)
		k.cur_phase = rng.randf()
		k.cur_flex = 0.4
		var pts := _branch_points(from, dir, length, 0.2, 3, rng, 0.35)
		var rr: Array[float] = [trunk_r[idx] * 0.5, trunk_r[idx] * 0.3, 0.05, 0.02]
		var ss: Array[float] = [0.1, 0.2, 0.3, 0.4]
		k.tube(pts, rr, 6 if detail > 0 else 4, bark, ss)
		if detail > 0:
			for s in rng.randi_range(1, 2):
				var p := pts[rng.randi_range(1, 2)]
				var sd := (dir.rotated(Vector3.UP, rng.randf_range(-1.2, 1.2)) + Vector3.UP * 0.4).normalized()
				var sp := _branch_points(p, sd, length * 0.4, 0.1, 2, rng, 0.4)
				var sr: Array[float] = [0.04, 0.025, 0.01]
				var sw: Array[float] = [0.3, 0.4, 0.5]
				k.tube(sp, sr, 4, bark, sw)
	return k.commit()


## 덤불: 땅에 붙은 낮은 잎 뭉치 덩이(가는 줄기 몇 개가 받친다)
static func bush(seed_value: int, detail: int = 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := TreeKit.new()
	var tint := LEAF_TINTS[rng.randi() % LEAF_TINTS.size()] * rng.randf_range(0.8, 0.95)
	var crown := Vector3(0, 0.5, 0)
	k.crown_radius = 0.95
	var clusters := rng.randi_range(4, 5) if detail > 0 else 4
	if detail > 0:
		for i in 4:
			var a := TAU * float(i) / 4.0 + rng.randf_range(-0.4, 0.4)
			var stem: Array[Vector3] = [Vector3(cos(a) * 0.05, 0.0, sin(a) * 0.05), Vector3(cos(a) * 0.35, 0.45, sin(a) * 0.35)]
			var sr: Array[float] = [0.03, 0.012]
			var sw: Array[float] = [0.0, 0.5]
			k.cur_ao = 0.6
			k.tube(stem, sr, 4, BARK_BROWN, sw)
	k.cur_ao = 1.0
	for i in clusters:
		var a := TAU * float(i) / float(clusters) + rng.randf_range(-0.4, 0.4)
		var at := crown + Vector3(cos(a) * 0.5, rng.randf_range(-0.12, 0.2), sin(a) * 0.5)
		k.cur_phase = rng.randf()
		k.cur_flex = 0.8
		if detail > 0:
			k._leaf_cluster(rng, at, 5, 0.95, crown, 0.7, tint, KIND_LEAF)
		else:
			k._leaf_cluster_far(rng, at, 3, 1.2, crown, 0.7, tint, KIND_LEAF)
	k.cur_phase = rng.randf()
	if detail > 0:
		k._leaf_cluster(rng, crown + Vector3(0, 0.35, 0), 6, 1.0, crown, 0.7, tint * 1.05, KIND_LEAF)
	else:
		k._leaf_cluster_far(rng, crown + Vector3(0, 0.35, 0), 3, 1.3, crown, 0.7, tint * 1.05, KIND_LEAF)
	return k.commit()


## 아주 먼 모델(200m 밖, 큰 구역 하나로 묶어 그린다): 세 면 줄기와 큰 잎 카드 몇 장.
## 가까운·먼 모델과 키·수관 크기를 맞춰 실루엣과 색이 이어지게 하고, 카드 법선은 수관을 따라 둥글게 굽힌다.
## kind: 0 활엽수, 1 침엽수, 2 마른 나무
static func distant(kind: int, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := TreeKit.new()
	match kind:
		1:
			var height := 11.0
			k.tube([Vector3.ZERO, Vector3(0, height, 0)] as Array[Vector3], [0.26, 0.03] as Array[float], 3, BARK_PINE,
				[0.0, 0.3] as Array[float])
			# 층마다 네 장, 위로 갈수록 작다(원뿔 실루엣)
			for tier in 4:
				var t := float(tier) / 4.0
				var y := lerpf(height * 0.25, height * 0.86, t)
				var length := lerpf(3.2, 1.1, t)
				for i in 4:
					var a := TAU * float(i) / 4.0 + tier * 0.8
					var out := Vector3(cos(a), 0.0, sin(a))
					var dir := (out - Vector3.UP * 0.3).normalized()
					var right := out.cross(Vector3.UP).normalized()
					var cone_n := (out * 0.8 + Vector3.UP * 0.6).normalized()
					k._bent_card(Vector3(0, y, 0), right, dir, right.cross(dir), length * 1.1, length * 1.05,
						Vector3(0, y - 0.5, 0), cone_n, PINE_TINT * rng.randf_range(0.9, 1.05), KIND_NEEDLE, rng.randf(),
						0.35, 0.9, 0.6, 0.95, 0.0)
		2:
			var height := 7.0
			k.tube([Vector3.ZERO, Vector3(0, height, 0)] as Array[Vector3], [0.24, 0.05] as Array[float], 3, BARK_DEAD,
				[0.0, 0.3] as Array[float])
			for i in 4:
				var a := TAU * float(i) / 4.0 + 0.4
				var from := Vector3(0, height * lerpf(0.45, 0.85, float(i) / 3.0), 0)
				var tip := from + Vector3(cos(a), 0.7, sin(a)) * 2.2
				k.tube([from, tip] as Array[Vector3], [0.08, 0.02] as Array[float], 3, BARK_DEAD, [0.2, 0.5] as Array[float])
		_:
			var height := 8.0
			var crown := Vector3(0, height * 0.72, 0)
			var crown_r := height * 0.33
			k.crown_radius = crown_r
			k.tube([Vector3.ZERO, crown] as Array[Vector3], [0.3, 0.12] as Array[float], 3, BARK_BROWN, [0.0, 0.3] as Array[float])
			var tint := LEAF_TINTS[0]
			# 수관 둘레에 바깥을 향한 큰 뭉치 여섯과 위를 덮는 하나(뭉치마다 두 장)
			for i in 6:
				var a := TAU * float(i) / 6.0
				var out := Vector3(cos(a), 0.25 * float(i % 2), sin(a)).normalized()
				k._leaf_cluster_far(rng, crown + out * crown_r * 0.55, 2, crown_r * 1.3, crown, 0.8, tint, KIND_LEAF)
			k._leaf_cluster_far(rng, crown + Vector3.UP * crown_r * 0.55, 2, crown_r * 1.4, crown, 0.8, tint, KIND_LEAF)
	return k.commit()
