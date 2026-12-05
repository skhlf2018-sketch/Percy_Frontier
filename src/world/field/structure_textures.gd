class_name StructureTextures
extends RefCounted
## 구조물 결 텍스처(기획서 §23.1 사실적 재질): 나뭇결, 회벽, 돌 쌓기, 지붕 너와, 금속 판을 잡음과 무늬로 한 번 만든다.
## 지표 결(TerrainTextures)처럼 법선(RGB)과 높이(A)를 한 장에 담는다. 색은 모델의 정점 색이 맡는다.
## 무늬 방향: 나뭇결·판자는 V(세로) 방향으로 뻗고, 돌 줄눈·너와 줄은 V가 일정한 가로줄이다.
## tools/gen_structure_textures.gd로 미리 만들어 assets/textures/structure/에 두고, 없으면 그 자리에서 만든다.

const SIZE := 512
const KINDS: Array[StringName] = [&"wood", &"plaster", &"stone", &"roof", &"panel"]

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


static func path_of(kind: StringName) -> String:
	return "res://assets/textures/structure/%s.png" % kind


static func get_texture(kind: StringName) -> Texture2D:
	if _cache.has(kind):
		return _cache[kind]
	var tex: Texture2D = null
	if ResourceLoader.exists(path_of(kind)):
		tex = load(path_of(kind))
	if tex == null:
		tex = ImageTexture.create_from_image(make_image(kind))
	_cache[kind] = tex
	return tex


static func make_image(kind: StringName) -> Image:
	var h := PackedFloat32Array()
	h.resize(SIZE * SIZE)
	var bump := 5.0
	match kind:
		&"wood":
			_wood(h)
			bump = 6.0
		&"plaster":
			_plaster(h)
			bump = 3.0
		&"stone":
			_stone(h)
			bump = 9.0
		&"roof":
			_roof(h)
			bump = 9.0
		&"panel":
			_panel(h)
			bump = 4.0
	var bytes := PackedByteArray()
	bytes.resize(SIZE * SIZE * 4)
	for i in SIZE * SIZE:
		var v := clampi(int(clampf(h[i], 0.0, 1.0) * 255.0), 0, 255)
		bytes[i * 4] = v
		bytes[i * 4 + 1] = v
		bytes[i * 4 + 2] = v
		bytes[i * 4 + 3] = 255
	var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, bytes)
	return TerrainTextures.pack(img, bump)


## 이음매 없는 잡음 값(0..1) 배열
static func _noise(seed_value: int, type: FastNoiseLite.NoiseType, freq: float, octaves: int,
		cell_ret := FastNoiseLite.RETURN_DISTANCE) -> PackedFloat32Array:
	var n := TerrainTextures.noise(seed_value, type, freq, octaves)
	n.cellular_return_type = cell_ret
	var img := TerrainTextures.noise_image(n, SIZE)
	var data := img.get_data()
	var out := PackedFloat32Array()
	out.resize(SIZE * SIZE)
	for i in SIZE * SIZE:
		out[i] = float(data[i * 4]) / 255.0
	return out


static func _at(arr: PackedFloat32Array, x: int, y: int) -> float:
	return arr[posmod(y, SIZE) * SIZE + posmod(x, SIZE)]


## 나뭇결: 세로로 흐르는 나이테 줄(잡음으로 휘고), 가는 결, 갈라진 틈, 옹이 몇 개
static func _wood(h: PackedFloat32Array) -> void:
	var warp := _noise(101, FastNoiseLite.TYPE_SIMPLEX, 0.012, 3)
	var fine := _noise(102, FastNoiseLite.TYPE_VALUE, 0.25, 1)
	var cracks := _noise(103, FastNoiseLite.TYPE_SIMPLEX, 0.03, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 104
	var knots: Array[Vector3] = []
	for i in 5:
		knots.append(Vector3(rng.randf() * SIZE, rng.randf() * SIZE, rng.randf_range(7.0, 14.0)))
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			# 결은 세로로 길게 흐르며 완만하게 휜다(주기가 텍스처 크기에 맞아 이음매가 없다).
			var fy := float(y) / SIZE
			var fx := float(x) / SIZE
			var xf := float(x) + 9.0 * sin(TAU * (fy * 2.0 + fx)) + 5.0 * sin(TAU * (fy * 3.0 - fx * 2.0) + 1.3) \
				+ (warp[i] - 0.5) * 14.0
			# 옹이 둘레로 결이 휘어 돈다.
			var knot_dark := 0.0
			for k in knots:
				var dx := wrapf(float(x) - k.x, -SIZE * 0.5, SIZE * 0.5)
				var dy := wrapf(float(y) - k.y, -SIZE * 0.5, SIZE * 0.5)
				var d := sqrt(dx * dx * 2.2 + dy * dy * 0.35)
				xf += k.z * 2.0 * exp(-d / (k.z * 2.5)) * signf(dx)
				knot_dark = maxf(knot_dark, smoothstep(k.z, k.z * 0.3, d))
			var rings := pow(0.5 + 0.5 * sin(xf * TAU / 16.0), 1.6)
			var v := 0.58 + 0.13 * rings + 0.14 * (fine[i] - 0.5) + 0.12 * (warp[i] - 0.5)
			# 결을 따라 가늘게 갈라진 틈(세로로 긴 홈)
			var c := absf(_at(cracks, x, y) - 0.5)
			v -= smoothstep(0.03, 0.0, c) * 0.35 * smoothstep(0.45, 0.6, _at(warp, x / 2, y / 4 + 50))
			v = lerpf(v, 0.25 + 0.2 * rings, knot_dark)
			h[i] = v


## 회벽: 흙손 자국(완만한 얼룩), 잔 모래알, 가는 금, 군데군데 떨어져 나간 자리
static func _plaster(h: PackedFloat32Array) -> void:
	var trowel := _noise(201, FastNoiseLite.TYPE_SIMPLEX, 0.008, 4)
	var grit := _noise(202, FastNoiseLite.TYPE_VALUE, 0.45, 1)
	var cracks := _noise(203, FastNoiseLite.TYPE_CELLULAR, 0.012, 2, FastNoiseLite.RETURN_DISTANCE2_SUB)
	var chips := _noise(204, FastNoiseLite.TYPE_SIMPLEX, 0.02, 3)
	for i in SIZE * SIZE:
		var v := 0.62 + 0.18 * (trowel[i] - 0.5) + 0.07 * (grit[i] - 0.5)
		v -= smoothstep(0.035, 0.0, cracks[i]) * 0.22 * smoothstep(0.4, 0.65, trowel[i])
		# 떨어져 나간 자리: 한 단 낮고 거칠다.
		var chip := smoothstep(0.76, 0.79, chips[i])
		v = lerpf(v, 0.45 + 0.15 * grit[i], chip)
		h[i] = v


## 돌 쌓기: 높이가 다른 돌줄, 줄마다 길이가 다른 돌, 깊은 줄눈, 둥글게 부푼 돌 면과 정 자국
static func _stone(h: PackedFloat32Array) -> void:
	var face := _noise(301, FastNoiseLite.TYPE_SIMPLEX, 0.02, 4)
	var pits := _noise(302, FastNoiseLite.TYPE_CELLULAR, 0.09, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	# 줄 높이(합이 SIZE)
	var rows: Array[int] = []
	var acc := 0
	while acc < SIZE:
		var rh := rng.randi_range(52, 80)
		if SIZE - acc - rh < 52:
			rh = SIZE - acc
		rows.append(rh)
		acc += rh
	var y0 := 0
	for r in rows.size():
		var rh: int = rows[r]
		# 이 줄의 돌 경계(가로 위치, 이음매 없이 감싼다)
		var cuts: Array[int] = []
		var xo := rng.randi_range(0, SIZE)
		var cx := 0
		while cx < SIZE:
			cuts.append(posmod(xo + cx, SIZE))
			cx += rng.randi_range(80, 170)
		cuts.sort()
		var lift: Array[float] = []
		for k in cuts.size():
			lift.append(rng.randf_range(-0.08, 0.08))
		for y in range(y0, y0 + rh):
			var ty := float(y - y0) / float(rh)
			var dy := minf(float(y - y0), float(y0 + rh - 1 - y))
			for x in SIZE:
				# 가장 가까운 경계와 그 돌의 번호
				var dx := float(SIZE)
				var stone_i := cuts.size() - 1
				for k in cuts.size():
					var d := absf(wrapf(float(x - cuts[k]), -SIZE * 0.5, SIZE * 0.5))
					dx = minf(dx, d)
					if x >= cuts[k]:
						stone_i = k
				var i := y * SIZE + x
				var edge := minf(dx, dy)
				var bulge := sin(PI * ty) * 0.12
				var v := 0.62 + bulge + lift[stone_i] + 0.2 * (face[i] - 0.5) - 0.08 * smoothstep(0.25, 0.05, pits[i])
				v *= smoothstep(1.5, 8.0, edge + (face[i] - 0.5) * 4.0)
				h[i] = maxf(v, 0.08 + 0.06 * face[i])
		y0 += rh


## 지붕 너와: 엇갈려 놓인 판 줄. V가 늘수록 처마 쪽(아래)이라 판 아래 끝이 가장 높고, 윗줄에 덮인 위쪽은 낮다.
static func _roof(h: PackedFloat32Array) -> void:
	var grain := _noise(401, FastNoiseLite.TYPE_SIMPLEX, 0.05, 3)
	var wear := _noise(402, FastNoiseLite.TYPE_SIMPLEX, 0.015, 3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 403
	const ROW := 32
	for r in SIZE / ROW:
		var cuts: Array[int] = []
		var xo := rng.randi_range(0, SIZE)
		var cx := 0
		while cx < SIZE - 30:
			cuts.append(posmod(xo + cx, SIZE))
			cx += rng.randi_range(36, 64)
		cuts.sort()
		var tilt: Array[float] = []
		for k in cuts.size():
			tilt.append(rng.randf_range(-0.07, 0.07))
		for y in range(r * ROW, (r + 1) * ROW):
			var t := float(y - r * ROW) / float(ROW)
			for x in SIZE:
				var dx := float(SIZE)
				var si := cuts.size() - 1
				for k in cuts.size():
					dx = minf(dx, absf(wrapf(float(x - cuts[k]), -SIZE * 0.5, SIZE * 0.5)))
					if x >= cuts[k]:
						si = k
				var i := y * SIZE + x
				# 판 하나: 위쪽(덮인 곳)에서 아래 끝으로 갈수록 두꺼워진다. 끝은 살짝 닳아 둥글다.
				var v := 0.25 + 0.6 * t * smoothstep(1.0, 0.86, t) + tilt[si] + 0.12 * (grain[i] - 0.5)
				v -= 0.08 * smoothstep(0.55, 0.8, wear[i])
				v *= smoothstep(0.5, 2.5, dx)
				h[i] = maxf(v, 0.05)


## 금속 판: 판 이음매, 이음매를 따라 박힌 리벳, 옅게 찌그러진 면
static func _panel(h: PackedFloat32Array) -> void:
	var dents := _noise(501, FastNoiseLite.TYPE_SIMPLEX, 0.01, 3)
	var scratch := _noise(502, FastNoiseLite.TYPE_VALUE, 0.3, 1)
	const PW := 128
	const PH := 256
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var row := y / PH
			var xs := posmod(x + (PW / 2 if row % 2 == 1 else 0), SIZE)
			var dx := minf(float(xs % PW), float(PW - xs % PW))
			var dy := minf(float(y % PH), float(PH - y % PH))
			var seam := minf(dx, dy)
			var v := 0.6 + 0.12 * (dents[i] - 0.5) + 0.03 * (scratch[i] - 0.5)
			v -= smoothstep(2.5, 0.0, seam) * 0.35
			# 리벳: 이음매에서 8px 떨어진 줄에 16px 간격
			var rv := 0.0
			if absf(dx - 8.0) < 4.0:
				rv = maxf(rv, 1.0 - Vector2(dx - 8.0, fposmod(float(y), 16.0) - 8.0).length() / 3.5)
			if absf(dy - 8.0) < 4.0:
				rv = maxf(rv, 1.0 - Vector2(dy - 8.0, fposmod(float(xs), 16.0) - 8.0).length() / 3.5)
			v += clampf(rv, 0.0, 1.0) * 0.25
			h[i] = v
