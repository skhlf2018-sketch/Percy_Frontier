class_name JungleTreeKit
extends RefCounted
## 베르데온 밀림의 나무·풀 모델(기획서 §23.1 사실적 재질). 1지역 나무와 같은 방식(TreeKit: 껍질 관 + 잎가지 카드, 같은 재질)으로
## 밀림 빛깔과 모양을 낸다.
## - 거목(판근 나무): 20m 넘게 곧게 솟은 옅은 회색 줄기, 밑동에서 지느러미처럼 뻗은 판근, 꼭대기의 납작한 우산 수관, 늘어진 덩굴
## - 밀림 나무: 10~14m, 짙고 둥근 수관과 가지에서 늘어진 덩굴
## - 야자: 휘어 오른 가는 줄기와 아치처럼 처진 큰 잎
## - 고사리: 땅에서 둥글게 펼쳐진 잎(바닥을 덮는다), 덤불: 큰 잎이 빽빽한 낮은 덤불
## 가까운 모델(detail 1), 먼 모델(detail 0: 카드가 적고 크다), 아주 먼 모델(distant: 삼각형 수십 개)을 따로 만든다.

const LEAF_TINTS: Array[Color] = [
	Color(0.19, 0.38, 0.13), Color(0.23, 0.43, 0.15), Color(0.16, 0.34, 0.12), Color(0.27, 0.44, 0.17),
]
const PALM_TINT := Color(0.3, 0.46, 0.17)
const FERN_TINT := Color(0.24, 0.45, 0.15)
const VINE_TINT := Color(0.17, 0.3, 0.11)
const BARK_KAPOK := Color(0.52, 0.5, 0.44)
const BARK_JUNGLE := Color(0.31, 0.26, 0.19)
const BARK_PALM := Color(0.42, 0.36, 0.27)


## 늘어진 덩굴: from에서 length만큼 아래로 내려가는 가는 잎 카드 줄(바람에 크게 흔들린다)
static func _liana(k: TreeKit, rng: RandomNumberGenerator, from: Vector3, length: float) -> void:
	var n := maxi(int(length / 1.1), 2)
	var drift := Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.3, 0.3))
	var face := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
	if face.length_squared() < 0.01:
		face = Vector3.RIGHT
	for i in n:
		var t := float(i) / float(n)
		var c := from + Vector3.DOWN * (length * (t + 0.5 / n)) + drift * t * length * 0.3
		var w := lerpf(0.55, 0.3, t)
		k.card(c, face, Vector3.UP, w, length / n * 1.2, face.cross(Vector3.UP).normalized(), VINE_TINT * rng.randf_range(0.85, 1.15),
			TreeKit.KIND_LEAF, rng.randf(), lerpf(0.5, 0.9, t), lerpf(0.6, 1.0, t))


## 거목(판근 나무). 원점은 밑동, 높이 약 18~24m.
static func emergent(seed_value: int, detail: int = 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := TreeKit.new()
	var height := rng.randf_range(18.0, 24.0)
	var r0 := rng.randf_range(0.55, 0.72)
	var lean := Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
	var trunk: Array[Vector3] = []
	var trunk_r: Array[float] = []
	var trunk_s: Array[float] = []
	var segs := 8
	for i in segs + 1:
		var t := float(i) / float(segs)
		trunk.append(Vector3(0, height * 0.86 * t, 0) + lean * t * t)
		trunk_r.append(r0 * (1.0 + 0.6 * pow(1.0 - t, 8.0)) * lerpf(1.0, 0.5, t))
		trunk_s.append(t * 0.08)
	var bark := BARK_KAPOK * rng.randf_range(0.9, 1.08)
	k.tube(trunk, trunk_r, 12 if detail > 0 else 7, bark, trunk_s)
	# 판근: 밑동에서 사방으로 뻗어 내려가는 지느러미 같은 뿌리
	var fins := rng.randi_range(5, 7)
	for i in fins:
		var a := TAU * float(i) / float(fins) + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0.0, sin(a))
		var reach := rng.randf_range(2.4, 3.6)
		var fin: Array[Vector3] = [out * r0 * 0.6 + Vector3.UP * 3.2, out * (r0 + reach * 0.45) + Vector3.UP * 1.2,
			out * (r0 + reach) + Vector3.DOWN * 0.25]
		var fr: Array[float] = [0.34, 0.24, 0.07]
		var fs: Array[float] = [0.0, 0.0, 0.0]
		k.tube(fin, fr, 7 if detail > 0 else 4, bark * 0.92, fs)
	# 우산 수관: 꼭대기에서 거의 수평으로 뻗는 굵은 가지 끝마다 납작한 잎 뭉치
	var top := trunk[segs]
	var crown := top + Vector3(0, 2.2, 0)
	var crown_r := rng.randf_range(6.5, 8.5)
	var squash := 0.42
	var tint := LEAF_TINTS[rng.randi() % LEAF_TINTS.size()] * rng.randf_range(0.92, 1.08)
	var tips: Array[Vector3] = []
	var branches := rng.randi_range(5, 7)
	for i in branches:
		var a := TAU * float(i) / float(branches) + rng.randf_range(-0.3, 0.3)
		var from := trunk[segs - rng.randi_range(0, 1)]
		var el := deg_to_rad(rng.randf_range(12.0, 30.0))
		var dir := Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el))
		var length := crown_r * rng.randf_range(0.75, 1.0)
		var mid := from + dir * length * 0.5 + Vector3.UP * 0.6
		var tip := from + dir * length + Vector3.UP * 1.0
		var br: Array[Vector3] = [from, mid, tip]
		var rr: Array[float] = [trunk_r[segs] * 0.7, 0.16, 0.06]
		var ss: Array[float] = [0.08, 0.2, 0.35]
		k.tube(br, rr, 6 if detail > 0 else 4, bark, ss)
		tips.append(tip)
		tips.append(mid + Vector3.UP * 0.8)
		if detail > 0 and rng.randf() < 0.75:
			_liana(k, rng, mid + Vector3.DOWN * 0.2, rng.randf_range(5.0, 9.0))
	tips.append(crown + Vector3.UP * 0.6)
	for i in 7:
		var dirv := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
		tips.append(crown + dirv * crown_r * rng.randf_range(0.35, 0.8) + Vector3.UP * rng.randf_range(-0.4, 0.8))
	var per := 10 if detail > 0 else 3
	var size := 2.0 if detail > 0 else 3.6
	for tip in tips:
		k._leaf_cluster(rng, tip, per, size, crown, squash, tint, TreeKit.KIND_LEAF)
	# 줄기를 타고 오르는 덩굴 잎(줄기 아래쪽)
	if detail > 0:
		for i in 10:
			var t := rng.randf_range(0.08, 0.6)
			var at := Vector3(0, height * 0.86 * t, 0) + lean * t * t
			var a := rng.randf() * TAU
			var outd := Vector3(cos(a), 0.0, sin(a))
			k.card(at + outd * (r0 * lerpf(1.0, 0.5, t) + 0.05), outd.cross(Vector3.UP).normalized(), Vector3.UP, 0.9, 1.1, outd,
				VINE_TINT * rng.randf_range(0.9, 1.2), TreeKit.KIND_LEAF, rng.randf(), 0.05, 0.15)
	return k.commit()


## 밀림 나무: 짙고 둥근 수관과 늘어진 덩굴. 원점은 밑동, 높이 약 10~14m.
static func canopy(seed_value: int, detail: int = 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := TreeKit.new()
	var height := rng.randf_range(10.0, 14.0)
	var trunk_top := height * rng.randf_range(0.5, 0.6)
	var lean := Vector3(rng.randf_range(-0.7, 0.7), 0.0, rng.randf_range(-0.7, 0.7))
	var r0 := rng.randf_range(0.3, 0.42)
	var trunk: Array[Vector3] = []
	var trunk_r: Array[float] = []
	var trunk_s: Array[float] = []
	var segs := 6
	for i in segs + 1:
		var t := float(i) / float(segs)
		var wob := Vector3(sin(t * 4.0 + float(seed_value)) * 0.12, 0.0, cos(t * 3.0 + float(seed_value)) * 0.12)
		trunk.append(Vector3(0, trunk_top * t, 0) + lean * t * t + wob * t)
		trunk_r.append(r0 * (1.0 + 0.7 * pow(1.0 - t, 6.0)) * lerpf(1.0, 0.6, t))
		trunk_s.append(t * 0.15)
	var bark := BARK_JUNGLE * rng.randf_range(0.88, 1.12)
	k.tube(trunk, trunk_r, 10 if detail > 0 else 6, bark, trunk_s)
	var crown := Vector3(0, height * 0.72, 0) + lean
	var crown_r := height * rng.randf_range(0.3, 0.36)
	var squash := 0.72
	var tint := LEAF_TINTS[rng.randi() % LEAF_TINTS.size()] * rng.randf_range(0.9, 1.1)
	var tips: Array[Vector3] = []
	var branches := rng.randi_range(5, 7)
	for i in branches:
		var a := TAU * float(i) / float(branches) + rng.randf_range(-0.35, 0.35)
		var from_t := rng.randf_range(0.65, 1.0)
		var from := trunk[int(from_t * segs)]
		var el := deg_to_rad(rng.randf_range(25.0, 55.0))
		var dir := Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el))
		var length := crown_r * rng.randf_range(0.85, 1.2)
		var mid := from + dir * length * 0.5 + Vector3.UP * 0.25
		var tip := from + dir * length + Vector3.UP * 0.5
		var br: Array[Vector3] = [from, mid, tip]
		var rr: Array[float] = [trunk_r[int(from_t * segs)] * 0.55, 0.08, 0.03]
		var ss: Array[float] = [0.2, 0.4, 0.6]
		k.tube(br, rr, 6 if detail > 0 else 4, bark, ss)
		tips.append(tip)
		tips.append(mid + Vector3.UP * 0.4)
		if detail > 0 and rng.randf() < 0.45:
			_liana(k, rng, mid, rng.randf_range(3.0, 6.5))
	tips.append(crown + Vector3(0, crown_r * 0.55, 0))
	for i in 9:
		var dirv := TreeKit._rand_dir(rng)
		dirv.y = absf(dirv.y) * 0.8 + 0.1
		tips.append(crown + dirv.normalized() * Vector3(crown_r, crown_r * squash, crown_r) * rng.randf_range(0.45, 0.85))
	var per := 9 if detail > 0 else 3
	var size := 1.6 if detail > 0 else 2.8
	for tip in tips:
		k._leaf_cluster(rng, tip, per, size, crown, squash, tint, TreeKit.KIND_LEAF)
	return k.commit()


## 야자: 휘어 오른 가는 줄기와 아치처럼 처진 큰 잎. 원점은 밑동, 높이 약 7~10m.
static func palm(seed_value: int, detail: int = 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := TreeKit.new()
	var height := rng.randf_range(7.0, 10.0)
	var bend_dir := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
	var bend := rng.randf_range(0.8, 2.2)
	var trunk: Array[Vector3] = []
	var trunk_r: Array[float] = []
	var trunk_s: Array[float] = []
	var segs := 7
	for i in segs + 1:
		var t := float(i) / float(segs)
		trunk.append(Vector3(0, height * t, 0) + bend_dir * bend * t * t)
		trunk_r.append(lerpf(0.24, 0.15, t) * (1.0 + 0.4 * pow(1.0 - t, 8.0)))
		trunk_s.append(t * 0.3)
	var bark := BARK_PALM * rng.randf_range(0.9, 1.1)
	k.tube(trunk, trunk_r, 8 if detail > 0 else 5, bark, trunk_s)
	var top := trunk[segs]
	var tint := PALM_TINT * rng.randf_range(0.88, 1.08)
	var fronds := rng.randi_range(9, 12) if detail > 0 else 7
	var pieces := 4 if detail > 0 else 2
	for i in fronds:
		var a := TAU * float(i) / float(fronds) + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0.0, sin(a))
		var length := rng.randf_range(3.6, 4.8)
		var rise := rng.randf_range(0.6, 1.4)
		var side := out.cross(Vector3.UP).normalized()
		for j in pieces:
			var t0 := float(j) / pieces
			var t1 := float(j + 1) / pieces
			# 위로 솟았다가 끝으로 갈수록 처진다(포물선).
			var p0 := top + out * length * t0 + Vector3.UP * (rise * t0 * 2.0 - length * 0.55 * t0 * t0)
			var p1 := top + out * length * t1 + Vector3.UP * (rise * t1 * 2.0 - length * 0.55 * t1 * t1)
			var mid := (p0 + p1) * 0.5
			var along := (p1 - p0).normalized()
			var w := lerpf(1.5, 0.7, t1) * (1.0 if detail > 0 else 1.3)
			var nrm := along.cross(side).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			k.card(mid, side, along, w, p0.distance_to(p1) * 1.15, nrm, tint * rng.randf_range(0.85, 1.1), TreeKit.KIND_LEAF,
				rng.randf(), lerpf(0.5, 0.9, t0), lerpf(0.6, 1.0, t1))
	return k.commit()


## 고사리: 땅에서 둥글게 펼쳐진 잎. 원점은 가운데 밑, 지름 약 2.5m.
static func fern(seed_value: int, detail: int = 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := TreeKit.new()
	var tint := FERN_TINT * rng.randf_range(0.85, 1.1)
	var n := rng.randi_range(8, 11) if detail > 0 else 6
	for i in n:
		var a := TAU * float(i) / float(n) + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(a), 0.0, sin(a))
		var length := rng.randf_range(1.1, 1.6)
		var side := out.cross(Vector3.UP).normalized()
		for j in 2:
			var t0 := float(j) / 2.0
			var t1 := float(j + 1) / 2.0
			var p0 := out * length * t0 + Vector3.UP * (0.9 * t0 - 0.55 * t0 * t0 + 0.05)
			var p1 := out * length * t1 + Vector3.UP * (0.9 * t1 - 0.55 * t1 * t1 + 0.05)
			var along := (p1 - p0).normalized()
			var nrm := along.cross(side).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			k.card((p0 + p1) * 0.5, side, along, lerpf(0.75, 0.45, t1), p0.distance_to(p1) * 1.25, nrm,
				tint * rng.randf_range(0.85, 1.12), TreeKit.KIND_LEAF, rng.randf(), lerpf(0.2, 0.7, t0), lerpf(0.4, 1.0, t1))
	return k.commit()


## 덤불: 큰 잎이 빽빽한 낮은 덤불(높이 약 1.6m)
static func bush(seed_value: int, detail: int = 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := TreeKit.new()
	var tint := LEAF_TINTS[rng.randi() % LEAF_TINTS.size()] * rng.randf_range(0.8, 0.95)
	var crown := Vector3(0, 0.7, 0)
	var clusters := rng.randi_range(4, 6)
	for i in clusters:
		var a := TAU * float(i) / float(clusters) + rng.randf_range(-0.4, 0.4)
		var at := crown + Vector3(cos(a) * 0.7, rng.randf_range(-0.15, 0.35), sin(a) * 0.7)
		k._leaf_cluster(rng, at, 8 if detail > 0 else 3, 1.3 if detail > 0 else 1.9, crown, 0.7, tint, TreeKit.KIND_LEAF)
	k._leaf_cluster(rng, crown + Vector3(0, 0.45, 0), 8 if detail > 0 else 3, 1.3, crown, 0.7, tint * 1.05, TreeKit.KIND_LEAF)
	return k.commit()


## 아주 먼 모델(200m 밖): 세 면 줄기와 큰 잎 카드 몇 장. kind: 0 거목, 1 밀림 나무, 2 야자
static func distant(kind: int, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := TreeKit.new()
	match kind:
		0:
			var height := 21.0
			var top := Vector3(0, height * 0.86, 0)
			k.tube([Vector3.ZERO, top] as Array[Vector3], [0.7, 0.35] as Array[float], 3, BARK_KAPOK, [0.0, 0.1] as Array[float])
			var crown := top + Vector3(0, 2.0, 0)
			for i in 8:
				var a := TAU * float(i) / 8.0
				var out := Vector3(cos(a), 0.12, sin(a)).normalized()
				var right := out.cross(Vector3.UP).normalized()
				k.card(crown + out * 4.2, right, (Vector3.UP * 0.35 + out).normalized(), 6.0, 4.5, (out + Vector3.UP).normalized(),
					LEAF_TINTS[0] * rng.randf_range(0.9, 1.1), TreeKit.KIND_LEAF, rng.randf(), 0.55, 1.0)
			for i in 2:
				var right := Vector3(cos(i * PI * 0.5), 0.0, sin(i * PI * 0.5))
				k.card(crown + Vector3.UP * 1.2, right, right.cross(Vector3.UP), 12.0, 12.0, Vector3.UP, LEAF_TINTS[1],
					TreeKit.KIND_LEAF, rng.randf(), 0.55, 1.0)
		2:
			var height := 8.5
			var top := Vector3(0.8, height, 0)
			k.tube([Vector3.ZERO, top] as Array[Vector3], [0.22, 0.14] as Array[float], 3, BARK_PALM, [0.0, 0.3] as Array[float])
			for i in 6:
				var a := TAU * float(i) / 6.0
				var out := Vector3(cos(a), -0.15, sin(a)).normalized()
				var right := out.cross(Vector3.UP).normalized()
				k.card(top + out * 2.0, right, out, 1.6, 4.4, Vector3.UP, PALM_TINT, TreeKit.KIND_LEAF, rng.randf(), 0.5, 1.0)
		_:
			var height := 12.0
			var crown := Vector3(0, height * 0.72, 0)
			var crown_r := height * 0.33
			k.tube([Vector3.ZERO, crown] as Array[Vector3], [0.36, 0.14] as Array[float], 3, BARK_JUNGLE, [0.0, 0.3] as Array[float])
			for i in 8:
				var a := TAU * float(i) / 8.0
				var out := Vector3(cos(a), 0.15 * float(i % 2), sin(a)).normalized()
				var c := crown + out * crown_r * 0.55 + Vector3.UP * (0.4 * float(i % 2))
				var right := out.cross(Vector3.UP).normalized()
				k.card(c, right, (Vector3.UP * 0.8 + out * 0.4).normalized(), crown_r * 1.5, crown_r * 1.4, out,
					LEAF_TINTS[2] * rng.randf_range(0.88, 1.08), TreeKit.KIND_LEAF, rng.randf(), 0.55, 1.0)
			for i in 2:
				var right := Vector3(cos(i * PI * 0.5), 0.0, sin(i * PI * 0.5))
				k.card(crown + Vector3.UP * crown_r * 0.6, right, right.cross(Vector3.UP), crown_r * 1.6, crown_r * 1.6,
					Vector3.UP, LEAF_TINTS[2], TreeKit.KIND_LEAF, rng.randf(), 0.55, 1.0)
	return k.commit()


## 거목의 뿌리(랜드마크): 하늘을 덮는 거대한 나무. 땅 위로 솟아 아치를 이루는 뿌리(그 밑으로 지나갈 수 있다),
## 여러 줄기가 꼬인 굵은 밑동, 넓게 펼친 수관과 늘어진 덩굴. 원점은 밑동 가운데, 높이 약 40m.
## 아치 뿌리의 자리(충돌체용): roots_out에 뿌리마다 [점 목록(Array[Vector3]), 반지름 목록(Array[float])]을 넣어 준다.
static func great_tree(seed_value: int, roots_out: Array) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := TreeKit.new()
	var bark := Color(0.4, 0.36, 0.3)
	# 꼬인 줄기 다발: 네 줄기가 서로 감으며 오른다.
	var top_y := 26.0
	for s in 4:
		var a0 := TAU * float(s) / 4.0
		var pts: Array[Vector3] = []
		var rr: Array[float] = []
		var sw: Array[float] = []
		for i in 11:
			var t := float(i) / 10.0
			var a := a0 + t * 2.2
			var spread := lerpf(3.4, 1.2, t)
			pts.append(Vector3(cos(a) * spread, top_y * t, sin(a) * spread))
			rr.append(lerpf(2.4, 1.0, t))
			sw.append(t * 0.04)
		k.tube(pts, rr, 14, bark * rng.randf_range(0.92, 1.06), sw)
	# 아치 뿌리: 줄기에서 나와 높이 솟았다가 멀리 땅에 박힌다(밑으로 지나갈 수 있다).
	var arches := 7
	for i in arches:
		var a := TAU * float(i) / float(arches) + rng.randf_range(-0.15, 0.15)
		var out := Vector3(cos(a), 0.0, sin(a))
		var reach := rng.randf_range(16.0, 22.0)
		var crest := rng.randf_range(4.5, 6.5)
		var pts: Array[Vector3] = []
		var rr: Array[float] = []
		var sw: Array[float] = []
		for j in 9:
			var t := float(j) / 8.0
			var y := sin(t * PI) * crest * (1.0 - t * 0.35) + lerpf(3.0, -0.8, t)
			pts.append(out * lerpf(2.8, reach, t) + Vector3.UP * y)
			rr.append(lerpf(1.6, 0.45, t))
			sw.append(0.0)
		k.tube(pts, rr, 12, bark * 0.9, sw)
		roots_out.append([pts, rr])
		# 이끼(뿌리 위를 덮은 짙은 잎 카드)
		for j in 3:
			var c := pts[2 + j * 2] + Vector3.UP * rr[2 + j * 2] * 0.9
			k.card(c, out.cross(Vector3.UP).normalized(), out, 1.8, 2.4, Vector3.UP, Color(0.18, 0.32, 0.1), TreeKit.KIND_LEAF,
				rng.randf(), 0.0, 0.05)
	# 넓게 펼친 수관
	var crown := Vector3(0, top_y + 4.0, 0)
	var crown_r := 17.0
	var squash := 0.4
	var tips: Array[Vector3] = []
	for i in 9:
		var a := TAU * float(i) / 9.0 + rng.randf_range(-0.2, 0.2)
		var from := Vector3(cos(a) * 1.4, top_y - rng.randf_range(0.0, 3.0), sin(a) * 1.4)
		var el := deg_to_rad(rng.randf_range(14.0, 34.0))
		var dir := Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el))
		var length := crown_r * rng.randf_range(0.8, 1.0)
		var mid := from + dir * length * 0.5 + Vector3.UP * 1.4
		var tip := from + dir * length + Vector3.UP * 2.4
		var br: Array[Vector3] = [from, mid, tip]
		var rr: Array[float] = [1.1, 0.55, 0.18]
		var ss: Array[float] = [0.02, 0.08, 0.2]
		k.tube(br, rr, 10, bark, ss)
		tips.append(tip)
		tips.append(mid + Vector3.UP * 1.6)
		tips.append(from.lerp(tip, 0.8) + Vector3(rng.randf_range(-2, 2), 2.0, rng.randf_range(-2, 2)))
		for v in 2:
			_liana(k, rng, from.lerp(tip, rng.randf_range(0.4, 0.9)), rng.randf_range(8.0, 16.0))
	for i in 16:
		var dirv := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
		tips.append(crown + dirv * crown_r * rng.randf_range(0.3, 0.9) + Vector3.UP * rng.randf_range(-1.0, 2.0))
	for tip in tips:
		k._leaf_cluster(rng, tip, 12, 3.2, crown, squash, LEAF_TINTS[1] * 0.95, TreeKit.KIND_LEAF)
	return k.commit()
