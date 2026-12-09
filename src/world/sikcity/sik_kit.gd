class_name SikKit
extends RefCounted
## 식시티(옛날 세상)의 구조물 메시(모두 코드로 만든 오리지널). 돌은 돌 결 재질(RigBuilder의 STONE, 바위와 같다),
## 나무·이엉·흙은 정점 색 재질(MeshKit.solid_material: 삼면 투영 결과 때 얼룩)이다. 메시는 한 번 만들어 나눠 쓴다.
## - 고인돌: 받침돌 둘~넷 위에 넓적한 덮개돌. 크기 0(작은 것, 덮개 높이 1.3m) · 1(중간, 2m) · 2(큰 것, 2.8m) · 3(제단, 4m)
## - 움집: 땅에 닿을 듯한 고깔 이엉 지붕(두 겹), 앞쪽 낮은 출입구, 꼭대기 연기 구멍, 둘레 돌
## - 망루: 통나무 기둥 넷, 높은 발판과 난간, 이엉 지붕, 사다리
## - 통나무 울타리 말뚝(끝이 뾰족), 돌담 한 칸(납작한 돌을 두 단 쌓았다), 토템 기둥(얼굴 셋을 새기고 칠했다), 모닥불 자리

const THATCH := Color(0.62, 0.5, 0.3)
const THATCH_DARK := Color(0.45, 0.35, 0.2)
const LOG := Color(0.4, 0.28, 0.17)
const LOG_DARK := Color(0.28, 0.19, 0.11)
const STONE := Color(0.5, 0.48, 0.44)
const DOLMEN_STONE := Color(0.52, 0.5, 0.46)
## 고인돌 크기별 [덮개돌 윗면 높이, 덮개돌 반너비(x), 반길이(z), 두께]
const DOLMEN_SIZES := [[1.3, 1.5, 1.1, 0.35], [2.1, 2.2, 1.6, 0.5], [2.9, 3.0, 2.2, 0.65], [4.2, 5.0, 3.4, 1.1]]

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


static func _cached(key: String, maker: Callable) -> Mesh:
	if not _cache.has(key):
		_cache[key] = maker.call()
	return _cache[key]


## 고인돌(원점 = 땅, 앞 = -Z). 덮개돌은 x로 길다.
static func dolmen(size: int, variant: int = 0) -> Mesh:
	return _cached("dolmen:%d:%d" % [size, variant], func() -> Mesh: return _make_dolmen(size, variant))


static func dolmen_top(size: int) -> float:
	return float((DOLMEN_SIZES[clampi(size, 0, DOLMEN_SIZES.size() - 1)] as Array)[0])


## 고인돌의 덮개돌 반크기(x, z)
static func dolmen_half(size: int) -> Vector2:
	var d: Array = DOLMEN_SIZES[clampi(size, 0, DOLMEN_SIZES.size() - 1)]
	return Vector2(float(d[1]), float(d[2]))


static func _make_dolmen(size: int, variant: int) -> Mesh:
	var d: Array = DOLMEN_SIZES[clampi(size, 0, DOLMEN_SIZES.size() - 1)]
	var top: float = d[0]
	var hx: float = d[1]
	var hz: float = d[2]
	var th: float = d[3]
	var b := RigBuilder.new()
	b.bone(&"root", &"", Vector3.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7000 + size * 31 + variant
	var seed_off := Vector3(float(rng.randi() % 97), 0.0, float(rng.randi() % 89))
	var paint := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col := c * (0.85 + 0.25 * SpeciesModels.noise3(v * 1.7 + seed_off))
		col = col.darkened(smoothstep(0.08, 0.0, absf(SpeciesModels.noise3(v * 2.6 + seed_off))) * 0.4)
		var lichen := smoothstep(0.4, 0.9, n.y) * smoothstep(0.1, 0.55, SpeciesModels.noise3(v * 1.2 + seed_off * 0.5))
		col = col.lerp(Color(0.62, 0.6, 0.42), lichen * 0.55)
		col = col.lerp(Color(0.2, 0.18, 0.14), smoothstep(0.5, 0.0, v.y) * 0.6)
		return Color(col, c.a)
	b.section = func(th2: float, c: Vector3) -> float:
		var q := Vector3(cos(th2) * 1.4, c.y * 0.9, sin(th2) * 1.4) + seed_off
		return 1.0 + 0.16 * SpeciesModels.noise3(q) + 0.06 * SpeciesModels.noise3(q * 3.0)
	# 받침돌: 크기 0~1은 둘(양옆 판석), 2 이상은 넷
	var legs: Array[Vector2] = []
	if size <= 1:
		legs = [Vector2(-hx * 0.62, 0.0), Vector2(hx * 0.62, 0.0)]
	else:
		legs = [Vector2(-hx * 0.6, -hz * 0.5), Vector2(hx * 0.6, -hz * 0.5), Vector2(-hx * 0.6, hz * 0.5), Vector2(hx * 0.6, hz * 0.5)]
	var leg_h := top - th
	for l in legs:
		var w := (0.22 + 0.12 * size) * rng.randf_range(0.85, 1.15)
		var dep := (hz * (0.75 if size <= 1 else 0.35)) * rng.randf_range(0.85, 1.1)
		var pts: Array[RigBuilder.P] = []
		for i in 4:
			var t := float(i) / 3.0
			pts.append(RigBuilder.pt(Vector3(l.x, lerpf(-0.4, leg_h + 0.05, t), l.y), w * lerpf(1.1, 0.9, t), dep * lerpf(1.05, 0.9, t),
				&"root"))
		b.loft(pts, CreatureMaterials.Kind.STONE, DOLMEN_STONE, DOLMEN_STONE.darkened(0.25), 12, 2, Vector3.BACK, true, true, paint)
	# 덮개돌: 넓적하고 조금 기울었다
	var tilt := Basis(Vector3.FORWARD, rng.randf_range(-0.05, 0.05)) * Basis(Vector3.RIGHT, rng.randf_range(-0.04, 0.04))
	var cap_c := Vector3(0, top - th * 0.5, 0)
	var cap: Array[RigBuilder.P] = []
	for i in 5:
		var t := -1.0 + 2.0 * float(i) / 4.0
		var sx := sqrt(maxf(1.0 - pow(absf(t), 3.0), 0.12))
		cap.append(RigBuilder.pt(cap_c + tilt * Vector3(t * hx, 0, 0), hz * sx, th * 0.5 * (0.8 + 0.2 * sx), &"root"))
	b.loft(cap, CreatureMaterials.Kind.STONE, DOLMEN_STONE.lightened(0.05), DOLMEN_STONE.darkened(0.3), 16, 3, tilt * Vector3.UP, true,
		true, paint)
	b.section = Callable()
	return b.build().mesh


## 바위 덩이(원점 = 땅, 반지름 약 1m, 높이 약 1m): 아래·위가 모두 닫힌 둥근 덩이라 비탈에 놓여도 속이 비어 보이지 않는다.
## 고인돌과 같은 돌 결·이끼·땅에 묻힌 아랫부분의 흙물.
static func rock(variant: int) -> Mesh:
	return _cached("rock:%d" % variant, func() -> Mesh:
		var b := RigBuilder.new()
		b.bone(&"root", &"", Vector3.ZERO)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9100 + variant
		var seed_off := Vector3(float(variant) * 3.7, 1.3, float(variant) * 1.9)
		b.section = func(th: float, c: Vector3) -> float:
			var q := Vector3(cos(th) * 1.5, c.z * 1.2, sin(th) * 1.5) + seed_off
			return 1.0 + 0.22 * SpeciesModels.noise3(q) + 0.08 * SpeciesModels.noise3(q * 3.2)
		var paint := func(v: Vector3, n: Vector3, c: Color) -> Color:
			var col := c * (0.85 + 0.25 * SpeciesModels.noise3(v * 1.9 + seed_off))
			col = col.darkened(smoothstep(0.08, 0.0, absf(SpeciesModels.noise3(v * 2.8 + seed_off))) * 0.35)
			var lichen := smoothstep(0.45, 0.9, n.y) * smoothstep(0.15, 0.6, SpeciesModels.noise3(v * 1.3 + seed_off * 0.5))
			col = col.lerp(Color(0.6, 0.58, 0.4), lichen * 0.5)
			col = col.lerp(Color(0.22, 0.19, 0.15), smoothstep(0.25, -0.1, v.y) * 0.7)
			return Color(col, c.a)
		var h := 0.55 + 0.15 * float(variant % 3)
		b.ellipsoid(Vector3(0, h * 0.55 - 0.2, 0), Vector3(1.0, h, 1.15) * rng.randf_range(0.9, 1.1), &"root", CreatureMaterials.Kind.STONE,
			DOLMEN_STONE, DOLMEN_STONE.darkened(0.3), 16, Basis(Vector3.UP, rng.randf() * TAU), paint)
		b.section = Callable()
		return b.build().mesh)


## 선돌(멘히르): 바위 기둥(RockKit.pillar)을 높이·굵기별로 나눠 쓴다.
static func menhir(variant: int) -> Mesh:
	return _cached("menhir:%d" % variant, func() -> Mesh: return RockKit.pillar(8100 + variant, 2.6 + 0.7 * float(variant % 3),
		0.55 + 0.1 * float(variant % 2)))


## 움집: 고깔 이엉 지붕(반지름 3m, 높이 4.4m), 앞쪽(-Z) 출입구
static func hut(variant: int = 0) -> Mesh:
	return _cached("hut:%d" % variant, func() -> Mesh: return _make_hut(variant))


static func _make_hut(variant: int) -> Mesh:
	var k := MeshKit.Builder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8200 + variant
	var r := 3.0 + 0.3 * float(variant % 2)
	var h := 4.4 + 0.3 * float(variant % 3)
	# 둘레 흙벽(낮다)과 이엉 지붕 두 겹
	k.frustum(Vector3(0, -0.2, 0), Vector3(0, 0.45, 0), r * 0.92, r * 0.9, 18, Color(0.42, 0.33, 0.24), 0.0, 0.0, false, 0.04, rng)
	k.frustum(Vector3(0, 0.25, 0), Vector3(0, h, 0), r + 0.15, 0.12, 18, THATCH, 0.0, 0.0, true, 0.06, rng)
	k.frustum(Vector3(0, h * 0.45, 0), Vector3(0, h + 0.25, 0), r * 0.62, 0.05, 16, THATCH_DARK, 0.0, 0.0, true, 0.05, rng)
	# 꼭대기 연기 구멍(짙은 나무 테)
	k.frustum(Vector3(0, h - 0.1, 0), Vector3(0, h + 0.5, 0), 0.22, 0.28, 8, LOG_DARK, 0.0, 0.0, true)
	# 앞쪽 출입구: 짧은 이엉 처마가 나온 입구와 깜깜한 안
	k.box(Vector3(0, 0.75, -r + 0.25), Vector3(1.2, 1.5, 0.9), Color(0.05, 0.04, 0.03))
	k.box(Vector3(0, 1.62, -r - 0.05), Vector3(1.9, 0.18, 1.3), THATCH_DARK)
	for sx: float in [-1.0, 1.0]:
		k.frustum(Vector3(sx * 0.72, 0, -r - 0.35), Vector3(sx * 0.72, 1.62, -r - 0.35), 0.09, 0.08, 6, LOG, 0.0, 0.0, true)
	# 둘레의 돌
	for i in 14:
		var a := TAU * float(i) / 14.0 + rng.randf_range(-0.1, 0.1)
		if absf(wrapf(a - PI * 1.5, -PI, PI)) < 0.35:
			continue
		k.blob(Vector3(cos(a) * (r + 0.1), 0.1, sin(a) * (r + 0.1)), rng.randf_range(0.22, 0.34), STONE, 0.0, rng, 0.25,
			Vector3(1.2, 0.6, 1.0))
	return k.commit()


## 망루: 높이 6m 발판, 지붕 꼭대기 8.8m
static func watchtower() -> Mesh:
	return _cached("watchtower", func() -> Mesh:
		var k := MeshKit.Builder.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 8300
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				k.frustum(Vector3(sx * 1.3, -0.3, sz * 1.3), Vector3(sx * 1.05, 7.3, sz * 1.05), 0.16, 0.13, 8, LOG, 0.0, 0.0, true, 0.02, rng)
		# 가새
		for sz: float in [-1.0, 1.0]:
			k.frustum(Vector3(-1.2, 1.0, sz * 1.2), Vector3(1.15, 4.6, sz * 1.15), 0.07, 0.07, 6, LOG_DARK, 0.0, 0.0, true)
		k.box(Vector3(0, 6.0, 0), Vector3(3.2, 0.22, 3.2), LOG)
		for i in 4:
			var a := float(i) * PI * 0.5
			var basis := Basis(Vector3.UP, a)
			k.box(basis * Vector3(0, 6.8, 1.55), Vector3(3.2, 0.12, 0.12), LOG_DARK, basis)
		k.frustum(Vector3(0, 7.2, 0), Vector3(0, 8.9, 0), 2.3, 0.1, 14, THATCH, 0.0, 0.0, true, 0.05, rng)
		# 사다리(앞쪽)
		for sx: float in [-1.0, 1.0]:
			k.frustum(Vector3(sx * 0.35, 0.0, -2.2), Vector3(sx * 0.35, 6.1, -1.45), 0.05, 0.05, 6, LOG_DARK, 0.0, 0.0, true)
		for j in 9:
			var t := (float(j) + 0.5) / 9.0
			k.box(Vector3(0, t * 6.0, lerpf(-2.2, -1.48, t)), Vector3(0.75, 0.06, 0.08), LOG)
		return k.commit())


## 통나무 울타리 말뚝(높이 3.4m, 끝이 뾰족)
static func stake(variant: int = 0) -> Mesh:
	return _cached("stake:%d" % variant, func() -> Mesh:
		var k := MeshKit.Builder.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 8400 + variant
		var h := 2.9 + 0.25 * float(variant % 3)
		k.frustum(Vector3(0, -0.4, 0), Vector3(0, h, 0), 0.2, 0.18, 8, LOG, 0.0, 0.0, false, 0.02, rng)
		k.frustum(Vector3(0, h, 0), Vector3(0, h + 0.5, 0), 0.18, 0.02, 8, LOG.lightened(0.15), 0.0, 0.0, true)
		k.box(Vector3(0, h * 0.6, 0), Vector3(0.44, 0.1, 0.44), LOG_DARK)
		return k.commit())


## 돌담 한 칸(길이 3m, 높이 1.1m): 납작한 돌을 두 단 엇갈려 쌓았다(x로 길다).
static func stone_wall(variant: int = 0) -> Mesh:
	return _cached("wall:%d" % variant, func() -> Mesh:
		var k := MeshKit.Builder.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 8500 + variant
		for row in 3:
			var n := 4 - row % 2
			for i in n:
				var x := lerpf(-1.25, 1.25, (float(i) + (0.5 if row % 2 == 1 else 0.0)) / float(maxi(n - 1, 1) + (1 if row % 2 == 1 else 0)))
				var c := STONE.lerp(Color(0.4, 0.39, 0.35), rng.randf()) * rng.randf_range(0.9, 1.1)
				k.blob(Vector3(x, 0.22 + row * 0.36, rng.randf_range(-0.05, 0.05)), rng.randf_range(0.36, 0.44), c, 0.0, rng, 0.2,
					Vector3(1.1, 0.55, 0.8))
		return k.commit())


## 토템 기둥(높이 5m): 얼굴 셋을 새기고 붉은 흙·흰 흙으로 칠했다. 맨 위에는 날개처럼 편 판.
static func totem() -> Mesh:
	return _cached("totem", func() -> Mesh:
		var k := MeshKit.Builder.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 8600
		k.frustum(Vector3(0, -0.3, 0), Vector3(0, 4.6, 0), 0.38, 0.32, 12, LOG, 0.0, 0.0, true, 0.02, rng)
		var paints: Array[Color] = [Color(0.7, 0.22, 0.1), Color(0.9, 0.88, 0.8), Color(0.15, 0.12, 0.1)]
		for f in 3:
			var y := 1.0 + f * 1.3
			var col := paints[f % paints.size()]
			for sx: float in [-1.0, 1.0]:
				k.blob(Vector3(sx * 0.14, y + 0.25, -0.33), 0.09, Color(0.92, 0.9, 0.82), 0.0, rng, 0.05)
				k.blob(Vector3(sx * 0.14, y + 0.25, -0.38), 0.045, Color(0.03, 0.03, 0.03), 0.0, rng, 0.05)
			k.box(Vector3(0, y - 0.1, -0.34), Vector3(0.42, 0.1, 0.12), col)
			k.box(Vector3(0, y + 0.05, -0.38), Vector3(0.1, 0.24, 0.12), LOG_DARK)
			k.box(Vector3(0, y + 0.62, -0.31), Vector3(0.62, 0.07, 0.1), col)
		k.box(Vector3(0, 4.45, 0), Vector3(2.2, 0.22, 0.3), Color(0.7, 0.22, 0.1))
		return k.commit())


## 모닥불 자리: 둥글게 놓은 돌과 쌓은 장작(불빛·불꽃은 SikVillage가 따로 단다)
static func fire_pit() -> Mesh:
	return _cached("fire_pit", func() -> Mesh:
		var k := MeshKit.Builder.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 8700
		for i in 10:
			var a := TAU * float(i) / 10.0
			k.blob(Vector3(cos(a) * 0.9, 0.1, sin(a) * 0.9), 0.2, STONE * rng.randf_range(0.85, 1.1), 0.0, rng, 0.25, Vector3(1.2, 0.7, 1.0))
		for i in 5:
			var a := TAU * float(i) / 5.0
			k.frustum(Vector3(cos(a) * 0.6, 0.05, sin(a) * 0.6), Vector3(cos(a) * 0.08, 0.7, sin(a) * 0.08), 0.07, 0.05, 6, LOG_DARK,
				0.0, 0.0, true)
		k.blob(Vector3(0, 0.08, 0), 0.45, Color(0.12, 0.1, 0.09), 0.0, rng, 0.2, Vector3(1.0, 0.2, 1.0))
		return k.commit())


## 매머드 뼈 아치(상아 둘을 마주 세운 문): 옛 사당과 마을 입구에 선다.
static func tusk_arch() -> Mesh:
	return _cached("tusk_arch", func() -> Mesh:
		var b := RigBuilder.new()
		b.bone(&"root", &"", Vector3.ZERO)
		for sx: float in [-1.0, 1.0]:
			b.cone(Vector3(sx * 1.9, -0.3, 0), Vector3(sx * 0.15, 4.4, 0), 0.24, &"root", CreatureMaterials.Kind.HORN,
				Color(0.88, 0.83, 0.68), Vector3(sx * 1.2, 0.6, 0), 12, Color(0.95, 0.92, 0.82))
		return b.build().mesh)
