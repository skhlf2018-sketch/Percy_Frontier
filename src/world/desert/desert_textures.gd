class_name DesertTextures
extends RefCounted
## 세디아(사막)의 결 텍스처(기획서 §23.1 사실적 재질). 지표 결(TerrainTextures)처럼 법선(RGB)과 높이(A)를 한 장에 담는다.
##  - ripples: 바람이 만든 모래 잔물결(완만한 바람받이 면과 가파른 그늘 면, 갈라지고 휘는 물결 줄, 잔 모래알).
##    줄은 V 방향으로 늘어서고(물결마루가 U와 나란하다), 텍스처 한 장에 14줄이 있다.
##  - cracked: 물이 말라 갈라진 땅(크고 작은 금이 겹친 다각형 조각, 조각 가장자리가 말려 올라간다)
##  - sandstone: 층층이 쌓인 사암(두께가 다른 층, 무른 층은 깊이 파이고, 세로 절리, 풍화 구멍). 층은 V가 일정한 가로줄이다.
##  - sandstone_tone: 사암 색 얼룩(RGB, 1 근처의 곱하는 색). 같은 층 배치로 층마다 붉거나 옅은 빛을 띤다.
## tools/gen_desert_textures.gd로 미리 만들어 assets/textures/desert/에 두고, 없으면 그 자리에서 만든다.

const SIZE := 512
const TONE_SIZE := 256
const KINDS: Array[StringName] = [&"ripples", &"cracked", &"sandstone", &"sandstone_tone", &"ashlar", &"ashlar_tone"]
## 다듬은 돌 쌓기(ashlar) 한 장이 덮는 길이(미터). 돌 줄 높이 0.55~0.85m, 돌 길이 0.9~2m.
const ASHLAR_M := 4.0
## 잔물결 텍스처 한 장의 물결 줄 수
const RIPPLE_COUNT := 14

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


static func path_of(kind: StringName) -> String:
	return "res://assets/textures/desert/%s.png" % kind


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
	if kind == &"sandstone_tone":
		return _sandstone_tone()
	if kind == &"ashlar_tone":
		return _ashlar_tone()
	if kind == &"ashlar":
		var ha := PackedFloat32Array()
		ha.resize(SIZE * SIZE)
		_ashlar(ha, PackedInt32Array())
		return TerrainTextures.pack(_to_image(ha), 8.0)
	var h := PackedFloat32Array()
	h.resize(SIZE * SIZE)
	var bump := 6.0
	match kind:
		&"ripples":
			_ripples(h)
			bump = 5.0
		&"cracked":
			_cracked(h)
			bump = 7.0
		&"sandstone":
			_sandstone(h, PackedFloat32Array())
			bump = 9.0
	return TerrainTextures.pack(_to_image(h), bump)


static func _to_image(h: PackedFloat32Array) -> Image:
	var bytes := PackedByteArray()
	bytes.resize(SIZE * SIZE * 4)
	for i in SIZE * SIZE:
		var v := clampi(int(clampf(h[i], 0.0, 1.0) * 255.0), 0, 255)
		bytes[i * 4] = v
		bytes[i * 4 + 1] = v
		bytes[i * 4 + 2] = v
		bytes[i * 4 + 3] = 255
	return Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, bytes)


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


## 모래 잔물결: 줄마다 바람받이 면은 길고 완만하게 오르고 그늘 면은 짧고 가파르게 떨어진다.
## 물결 줄은 큰 잡음으로 휘고, 군데군데 끊기거나 둘로 갈라진다(위상이 반 줄 어긋나는 자리).
static func _ripples(h: PackedFloat32Array) -> void:
	var warp := _noise(601, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.006, 3)
	var split := _noise(602, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.004, 1)
	var amp := _noise(603, FastNoiseLite.TYPE_SIMPLEX, 0.01, 2)
	var grains := _noise(604, FastNoiseLite.TYPE_VALUE, 0.6, 1)
	var clumps := _noise(605, FastNoiseLite.TYPE_CELLULAR, 0.08, 1)
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var fx := float(x) / SIZE
			var fy := float(y) / SIZE
			# 위상: 줄 수(정수)만큼 돌아 이음매가 없다. 휨은 이음매 없는 잡음과 정수 주기 사인으로 만든다.
			var phase := fy * RIPPLE_COUNT + (warp[i] - 0.5) * 0.9 + 0.3 * sin(TAU * (fx * 2.0 + fy)) \
				+ 0.1 * sin(TAU * (fx * 5.0 - fy * 2.0) + 0.7)
			# 갈라짐: 잡음 등고선을 따라 반 줄씩 어긋나 물결이 갈라지고 이어진다.
			phase += smoothstep(0.4, 0.62, split[i]) * 0.5
			var p := fposmod(phase, 1.0)
			var prof := smoothstep(0.0, 0.78, p) if p < 0.78 else smoothstep(1.0, 0.78, p)
			# 마루는 살짝 둥글고 골은 넓다.
			prof = pow(prof, 1.25)
			var a := 0.7 + 0.3 * smoothstep(0.25, 0.75, amp[i])
			var v := 0.5 + (prof - 0.5) * 0.62 * a
			v += (grains[i] - 0.5) * 0.07 + (clumps[i] - 0.5) * 0.04
			h[i] = v


## 갈라진 마른 땅: 큰 금(넓고 깊다)과 그 안을 다시 나눈 잔금. 조각은 가장자리가 말려 올라가 가운데가 살짝 오목하다.
static func _cracked(h: PackedFloat32Array) -> void:
	var big := _noise(701, FastNoiseLite.TYPE_CELLULAR, 0.011, 1, FastNoiseLite.RETURN_DISTANCE2_SUB)
	var small := _noise(702, FastNoiseLite.TYPE_CELLULAR, 0.026, 1, FastNoiseLite.RETURN_DISTANCE2_SUB)
	var center := _noise(703, FastNoiseLite.TYPE_CELLULAR, 0.026, 1, FastNoiseLite.RETURN_DISTANCE)
	var grit := _noise(704, FastNoiseLite.TYPE_VALUE, 0.45, 1)
	var wobble := _noise(705, FastNoiseLite.TYPE_SIMPLEX, 0.03, 3)
	var flake := _noise(706, FastNoiseLite.TYPE_SIMPLEX, 0.02, 2)
	for i in SIZE * SIZE:
		var db := big[i] + (wobble[i] - 0.5) * 0.04
		var ds := small[i] + (wobble[i] - 0.5) * 0.05
		# 조각 면: 가장자리로 갈수록 말려 올라간다.
		var edge := maxf(1.0 - smoothstep(0.0, 0.16, ds), 1.0 - smoothstep(0.0, 0.12, db))
		var v := 0.66 + 0.1 * edge - 0.08 * center[i] + (grit[i] - 0.5) * 0.06
		# 겉껍질이 벗겨진 자리(한 단 낮다)
		v -= smoothstep(0.7, 0.74, flake[i]) * 0.07
		# 금: 큰 금은 넓고 깊게, 잔금은 가늘고 얕게
		v = lerpf(v, 0.06, smoothstep(0.03, 0.006, db))
		v = lerpf(v, 0.3, smoothstep(0.035, 0.008, ds) * 0.85)
		h[i] = v


## 층 배치(합이 SIZE): [시작 줄, 두께, 단단함 0..1]
static func _strata() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 803
	var layers: Array = []
	var acc := 0
	while acc < SIZE:
		var th := rng.randi_range(14, 70)
		if SIZE - acc - th < 14:
			th = SIZE - acc
		layers.append([acc, th, rng.randf()])
		acc += th
	return layers


## 사암: 층마다 단단함이 달라 무른 층은 깊이 파이고 단단한 층은 처마처럼 나온다.
## 층 경계는 잡음으로 물결치고, 일부 층에는 비스듬한 엇결(사층리)이 보인다. 세로 절리와 풍화 구멍.
## layer_out이 비어 있지 않으면 화소마다 층 번호(0..1로 나눈 값)를 담는다(색 얼룩에 쓴다).
static func _sandstone(h: PackedFloat32Array, layer_out: PackedFloat32Array) -> void:
	var warp := _noise(801, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.008, 3)
	var face := _noise(802, FastNoiseLite.TYPE_SIMPLEX, 0.03, 4)
	var pits := _noise(804, FastNoiseLite.TYPE_CELLULAR, 0.05, 1)
	var joints := _noise(805, FastNoiseLite.TYPE_SIMPLEX, 0.01, 2)
	var grain := _noise(806, FastNoiseLite.TYPE_VALUE, 0.5, 1)
	var layers := _strata()
	var row_layer := PackedInt32Array()
	row_layer.resize(SIZE)
	for li in layers.size():
		var l: Array = layers[li]
		for r in int(l[1]):
			row_layer[int(l[0]) + r] = li
	var want_layers := layer_out.size() == SIZE * SIZE
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var fx := float(x) / SIZE
			# 층 경계가 물결친다(이음매 없게: 잡음 + 정수 주기 사인).
			var yy := float(y) + (warp[i] - 0.5) * 26.0 + 4.0 * sin(TAU * fx * 2.0)
			var row := posmod(int(floor(yy)), SIZE)
			var li := row_layer[row]
			var l: Array = layers[li]
			var t := (fposmod(yy, SIZE) - float(l[0])) / float(l[1])
			t = clampf(t, 0.0, 1.0)
			var hard := float(l[2])
			# 층 단면: 가운데가 나오고 위·아래 경계로 갈수록 파인다(무른 층일수록 깊다).
			var bulge := sin(t * PI)
			var v := 0.38 + 0.32 * hard + (0.12 + 0.2 * (1.0 - hard)) * (bulge - 0.5)
			# 층 경계의 가는 홈
			v -= smoothstep(0.08, 0.0, minf(t, 1.0 - t)) * 0.18
			# 엇결: 무른 층에만 비스듬한 가는 줄
			if hard < 0.45:
				var cb := sin((float(x) * 0.55 + yy * 1.6) * 0.32 + float(li) * 2.1)
				v += cb * 0.025
			v += (face[i] - 0.5) * 0.16 + (grain[i] - 0.5) * 0.05
			# 풍화 구멍(무른 층에 몰려 있다)
			var pit := smoothstep(0.22 - 0.1 * hard, 0.04, pits[i]) * smoothstep(0.45, 0.7, face[(i + SIZE * 97) % (SIZE * SIZE)])
			v -= pit * 0.2 * (1.0 - hard * 0.6)
			# 세로 절리: 몇 층에만 걸친 가늘고 깊은 세로 금(층마다 있고 없다)
			var xj := float(x) + (warp[i] - 0.5) * 14.0
			var jx := absf(_at(joints, int(xj), 7) - 0.5)
			var has_joint := fposmod(sin(float(li) * 12.9898) * 43758.5453, 1.0) < 0.45
			var joint := smoothstep(0.02, 0.0, jx) * (1.0 if has_joint else 0.0)
			v = lerpf(v, 0.08, joint * 0.75)
			h[i] = v
			if want_layers:
				layer_out[i] = float(li) + t * 0.999
	return


static func _at(arr: PackedFloat32Array, x: int, y: int) -> float:
	return arr[posmod(y, SIZE) * SIZE + posmod(x, SIZE)]


## 사암 색 얼룩(RGB, 곱하는 색): 층마다 크림·주황·붉은 빛, 층 경계와 구멍은 짙고, 바위 겉의 검붉은 사막 칠(때)
static func _sandstone_tone() -> Image:
	var h := PackedFloat32Array()
	h.resize(SIZE * SIZE)
	var lay := PackedFloat32Array()
	lay.resize(SIZE * SIZE)
	_sandstone(h, lay)
	var stain := _noise(811, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.01, 4)
	var speck := _noise(812, FastNoiseLite.TYPE_VALUE, 0.35, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 813
	var tints: Array[Color] = []
	for i in 64:
		var k := rng.randf()
		var c := Color(1.0, 0.97, 0.92)
		if k < 0.3:
			c = Color(1.06, 0.98, 0.88)
		elif k < 0.6:
			c = Color(1.02, 0.88, 0.74)
		elif k < 0.85:
			c = Color(0.94, 0.78, 0.64)
		else:
			c = Color(1.1, 1.04, 0.94)
		tints.append(c)
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var li := int(lay[i]) % tints.size()
			var c := tints[li]
			c = c.lerp(Color(1.0, 0.94, 0.86), 0.5)
			var shade := lerpf(0.8, 1.04, smoothstep(0.1, 0.75, h[i]))
			var varnish := smoothstep(0.55, 0.85, stain[i]) * 0.25
			var s := 0.96 + 0.08 * speck[i]
			var col := Color(c.r * shade * s, c.g * shade * s, c.b * shade * s)
			col = col.lerp(Color(0.5, 0.34, 0.26), varnish)
			img.set_pixel(x, y, Color(clampf(col.r * 0.9, 0.0, 1.0), clampf(col.g * 0.9, 0.0, 1.0), clampf(col.b * 0.9, 0.0, 1.0)))
	img.resize(TONE_SIZE, TONE_SIZE, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return img


## 돌 쌓기 배치: 줄마다 [위 줄(px), 높이(px), 이음매 x 목록(0..SIZE, 고리처럼 이어진다)]
static func _ashlar_courses() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 911
	var rows: Array = []
	var y := 0
	while y < SIZE:
		var hh := rng.randi_range(70, 108)
		if SIZE - y - hh < 70:
			hh = SIZE - y
		var cuts: Array[int] = []
		var x := rng.randi_range(0, 200)
		var first := x
		while true:
			cuts.append(x % SIZE)
			var l := rng.randi_range(115, 250)
			if x + l >= first + SIZE - 90:
				break
			x += l
		rows.append([y, hh, cuts])
		y += hh
	return rows


## 다듬은 사암 돌 쌓기(피라미드 안 벽·바닥): 가는 줄눈, 깎이고 이 빠진 모서리, 돌마다 조금씩 나오고 들어간 면,
## 면에는 사암 층 결과 풍화 구멍. block_out이 비어 있지 않으면 화소마다 돌 번호를 담는다(색 얼룩에 쓴다).
static func _ashlar(h: PackedFloat32Array, block_out: PackedInt32Array) -> void:
	var strata := PackedFloat32Array()
	strata.resize(SIZE * SIZE)
	_sandstone(strata, PackedFloat32Array())
	var chip := _noise(921, FastNoiseLite.TYPE_SIMPLEX, 0.06, 3)
	var pits := _noise(922, FastNoiseLite.TYPE_CELLULAR, 0.07, 1)
	var wave := _noise(923, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.015, 2)
	var rows := _ashlar_courses()
	var want := block_out.size() == SIZE * SIZE
	var row_of := PackedInt32Array()
	row_of.resize(SIZE)
	for ri in rows.size():
		var r: Array = rows[ri]
		for k in int(r[1]):
			row_of[int(r[0]) + k] = ri
	for y in SIZE:
		var ri := row_of[y]
		var r: Array = rows[ri]
		var top := int(r[0])
		var hh := int(r[1])
		var cuts: Array[int] = r[2]
		var dy := minf(float(y - top) + 0.5, float(top + hh - y) - 0.5)
		for x in SIZE:
			var i := y * SIZE + x
			# 가장 가까운 세로 줄눈(고리처럼 이어진다)과 이 화소가 속한 돌
			var dx := 1e9
			var bi := 0
			for ci in cuts.size():
				var d := absf(float(x - cuts[ci]))
				d = minf(d, float(SIZE) - d)
				dx = minf(dx, d)
				var c0 := cuts[ci]
				var c1 := cuts[(ci + 1) % cuts.size()]
				var inside := (x >= c0 and x < c1) if c1 > c0 else (x >= c0 or x < c1)
				if inside:
					bi = ci
			var block := ri * 31 + bi
			var e := minf(dx, dy)
			var ch := chip[i]
			# 줄눈 폭과 모서리 깎임(잡음으로 군데군데 크게 이가 빠졌다)
			var joint := 1.6 + (wave[i] - 0.5) * 1.2
			var bevel := 3.0 + 9.0 * smoothstep(0.55, 0.85, ch)
			var hb := fposmod(sin(float(block) * 12.9898) * 43758.5453, 1.0)
			var face := 0.64 + (hb - 0.5) * 0.08 + (strata[i] - 0.5) * 0.22
			face -= smoothstep(0.16, 0.03, pits[i]) * 0.14 * smoothstep(0.4, 0.65, chip[(i + SIZE * 131) % (SIZE * SIZE)])
			var v := face
			if e < joint:
				v = 0.06
			elif e < joint + bevel:
				var t := (e - joint) / bevel
				v = lerpf(0.22, face, smoothstep(0.0, 1.0, t))
			h[i] = v
			if want:
				block_out[i] = block if e >= joint else -1


## 돌 쌓기 색 얼룩(곱하는 색): 돌마다 크림·분홍·황토빛, 줄눈은 짙고, 면에는 층 결의 옅은 줄무늬
static func _ashlar_tone() -> Image:
	var h := PackedFloat32Array()
	h.resize(SIZE * SIZE)
	var blocks := PackedInt32Array()
	blocks.resize(SIZE * SIZE)
	_ashlar(h, blocks)
	var stain := _noise(931, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 4)
	var speck := _noise(932, FastNoiseLite.TYPE_VALUE, 0.4, 1)
	var palette: Array[Color] = [Color(1.04, 0.97, 0.86), Color(1.0, 0.9, 0.78), Color(0.95, 0.84, 0.7), Color(1.06, 0.95, 0.8),
		Color(0.9, 0.8, 0.68), Color(1.02, 0.88, 0.74)]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var bk := blocks[i]
			var c := Color(0.55, 0.47, 0.38)
			if bk >= 0:
				var k := fposmod(sin(float(bk) * 78.233) * 43758.5453, 1.0)
				c = palette[int(k * palette.size()) % palette.size()]
				var shade := lerpf(0.82, 1.02, smoothstep(0.2, 0.75, h[i]))
				var s := 0.95 + 0.08 * speck[i]
				c = Color(c.r * shade * s, c.g * shade * s, c.b * shade * s)
				c = c.lerp(Color(0.62, 0.48, 0.36), smoothstep(0.55, 0.85, stain[i]) * 0.3)
			img.set_pixel(x, y, Color(clampf(c.r * 0.92, 0.0, 1.0), clampf(c.g * 0.92, 0.0, 1.0), clampf(c.b * 0.92, 0.0, 1.0)))
	img.generate_mipmaps()
	return img


## 사막 지형 재질(desert_terrain.gdshader)에 결 텍스처를 넣는다.
static func bind_terrain(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter(&"tex_ripples", get_texture(&"ripples"))
	mat.set_shader_parameter(&"tex_cracked", get_texture(&"cracked"))
	mat.set_shader_parameter(&"tex_sandstone", get_texture(&"sandstone"))
	mat.set_shader_parameter(&"tex_grain", TerrainTextures.get_texture(&"sand"))
	mat.set_shader_parameter(&"tex_dirt", TerrainTextures.get_texture(&"dirt"))
	mat.set_shader_parameter(&"tex_rock", TerrainTextures.get_texture(&"rock"))
