class_name DesertModelKit
extends RefCounted
## 세디아 생물 모델(DesertModels)의 무늬·부품 도우미(기획서 §23.1 사실적 재질). 모델 함수 안에서만 부른다.
## - 선인장: 골(리브)과 나란한 명암(마루는 밀랍빛으로 밝고 골은 짙다), 마른 코르크 밑동, 마루를 따라 늘어선 가시 묶음
## - 붕대: 비스듬히 감긴 띠(겹친 가장자리가 도드라지고 틈은 짙다), 얼룩과 해진 자리
## - 마디: 껍질 마디(가운데가 부푼 고리), 깃털 겹(겹마다 짙어지는 깃 판)
## 좌표: 앞 = -Z, 위 = +Y. RigBuilder.loft는 세로 관의 단면 각도 th를 (-cos th, 0, -sin th) 방향에 둔다
## (위 방향 힌트가 앞(-Z)일 때). 그래서 골 무늬는 atan2(-z, -x)로 단면 각도를 되찾아 그린다.

const K := CreatureMaterials.Kind
const SPINE := Color(0.93, 0.89, 0.74)
const SPINE_TIP := Color(0.35, 0.26, 0.18)
const CORK := Color(0.55, 0.48, 0.36)


## 세로 관의 단면 각도(loft의 th)
static func rib_angle(v: Vector3, center: Vector2) -> float:
	return atan2(-(v.z - center.y), -(v.x - center.x))


## 선인장 무늬: 골 명암, 마루의 밝은 밀랍빛, 아래 마른 코르크, 꼭대기 연둣빛 새순, 큰 얼룩.
## cork_top: 코르크가 끝나는 높이(로컬 y), top_y: 새순이 시작되는 높이
static func cactus_paint(ribs: float, center: Vector2, cork_top: float, top_y: float, seed_off := Vector3.ZERO) -> Callable:
	return func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var rib := cos(rib_angle(v, center) * ribs)
		var nz := SpeciesModels.noise3(v * 2.2 + seed_off)
		var col := Color(c.r * (1.0 + nz * 0.08), c.g * (1.0 + nz * 0.06), c.b * (1.0 + nz * 0.08))
		col = col.lerp(col.darkened(0.5), smoothstep(0.1, -0.85, rib))
		col = col.lerp(Color(col.r * 1.12 + 0.02, col.g * 1.1 + 0.03, col.b * 1.18 + 0.03), smoothstep(0.55, 1.0, rib) * 0.7)
		# 새순: 꼭대기 쪽이 연둣빛
		col = col.lerp(Color(0.46, 0.6, 0.3), smoothstep(top_y - 0.25, top_y + 0.1, v.y) * 0.45)
		# 마른 코르크 밑동(골을 따라 위로 번진다)
		var cork := smoothstep(cork_top + 0.12 * nz, cork_top - 0.3, v.y + rib * 0.04)
		col = col.lerp(CORK * (0.85 + 0.2 * nz), cork * 0.9)
		return Color(col, c.a)


## 세로 관의 골 단면(loft section): 마루는 둥글고 골은 좁게 파인다.
static func rib_section(depth: float, ribs: float) -> Callable:
	return func(th: float, _c: Vector3) -> float:
		var k := cos(th * ribs)
		return 1.0 + depth * (k if k > 0.0 else k * 1.4)


## 골 마루를 따라 가시 묶음을 꽂는다(세로 줄기). radius_at(y) -> 그 높이의 줄기 반지름(골 깊이 포함 전),
## spacing: 묶음 세로 간격, chance: 묶음이 있을 확률, per: 묶음 하나의 가시 수
static func areoles(b: RigBuilder, rng: RandomNumberGenerator, bone_name: StringName, center: Vector2, y0: float, y1: float,
		radius_at: Callable, ribs: int, depth: float, spacing: float, length: float, chance: float = 0.5, per: int = 3) -> void:
	var y := y0
	var row := 0
	while y <= y1:
		for i in ribs:
			if rng.randf() > chance:
				continue
			var yy := y + (spacing * 0.5 if i % 2 == 1 else 0.0)
			if yy > y1:
				continue
			var th := TAU * float(i) / ribs
			var dir := Vector3(-cos(th), 0.0, -sin(th))
			var r := float(radius_at.call(yy)) * (1.0 + depth)
			var base := Vector3(center.x, yy, center.y) + dir * (r - 0.004)
			var side := Vector3(-dir.z, 0.0, dir.x)
			for s in per:
				var spread := (float(s) - (per - 1) * 0.5) * 0.7 + rng.randf_range(-0.15, 0.15)
				var out := (dir + side * spread + Vector3(0, rng.randf_range(-0.35, 0.25), 0)).normalized()
				var l := length * rng.randf_range(0.7, 1.15) * (1.25 if s == per / 2 else 1.0)
				spine(b, base, base + out * l, 0.0055 + length * 0.04, bone_name, SPINE, SPINE_TIP)
		y += spacing
		row += 1


## 가시 하나(밑면 세모의 뾰족한 뿔, 정점 넷): 수백 개를 꽂아도 가볍게 RigBuilder의 뿔 표면에 직접 넣는다.
static func spine(b: RigBuilder, base: Vector3, tip: Vector3, radius: float, bone_name: StringName, col: Color, tip_col: Color) -> void:
	var s: RigBuilder.Surf = b._surf(K.HORN)
	var bi := b.bone_index(bone_name)
	var axis := (tip - base).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var fwd := axis.cross(side)
	var start := s.verts.size()
	for i in 3:
		var a := TAU * i / 3.0
		var d := side * cos(a) + fwd * sin(a)
		s.verts.append(base + d * radius)
		s.normals.append((d + axis * 0.2).normalized())
		s.colors.append(Color(col.r, col.g, col.b, 0.0))
		b._add_weights(s, bi, bi, 0.0)
	s.verts.append(tip)
	s.normals.append(axis)
	s.colors.append(Color(tip_col.r, tip_col.g, tip_col.b, 0.0))
	b._add_weights(s, bi, bi, 0.0)
	for i in 3:
		b._tri_out(s, start + i, start + (i + 1) % 3, start + 3)


## 붕대 무늬: 비스듬히 감긴 띠(띠마다 조금씩 다른 빛), 띠 사이 짙은 틈, 누렇게 번진 얼룩과 거뭇한 때.
## pitch: 띠 간격(미터), tilt: 감긴 기울기
static func bandage_paint(pitch: float, tilt: float, seed_off := Vector3.ZERO) -> Callable:
	return func(v: Vector3, _n: Vector3, c: Color) -> Color:
		var w := (v.y + atan2(v.x, v.z) * tilt) / pitch
		var band := floorf(w)
		var t := w - band
		var h := fposmod(sin(band * 12.9898 + seed_off.x) * 43758.5453, 1.0)
		var col := c * (0.88 + 0.2 * h)
		# 겹친 가장자리는 조금 밝고, 그 밑 틈은 짙다.
		col = col.lerp(col.lightened(0.12), smoothstep(0.75, 0.95, t))
		col = col.lerp(Color(0.2, 0.16, 0.11), smoothstep(0.12, 0.0, t) * 0.75)
		var stain := smoothstep(0.15, 0.55, SpeciesModels.noise3(v * 3.2 + seed_off))
		col = col.lerp(Color(col.r * 0.82, col.g * 0.7, col.b * 0.48), stain * 0.6)
		var grime := smoothstep(0.3, 0.7, SpeciesModels.noise3(v * 7.0 + seed_off + Vector3(5, 1, 3)))
		col = col.lerp(Color(0.3, 0.25, 0.18), grime * 0.3)
		return Color(col, c.a)


## 붕대 단면: 띠가 겹친 가장자리마다 살짝 도드라진다(관을 따라 비스듬한 턱).
static func bandage_section(pitch: float, tilt: float) -> Callable:
	return func(th: float, c: Vector3) -> float:
		var w := (c.y + th * tilt) / pitch
		var t := w - floorf(w)
		return 1.0 + 0.06 * smoothstep(0.6, 0.95, t) - 0.04 * smoothstep(0.1, 0.0, t)


## 껍질 마디 하나(가운데가 부푼 둥근 고리 + 뒤쪽 가장자리의 짙은 이음매): a에서 b로
static func segment(b: RigBuilder, a: Vector3, bb: Vector3, r0: float, r1: float, bone_name: StringName, kind: int, top: Color,
		bottom: Color, sides: int = 12, up := Vector3.UP, flat: float = 1.0) -> void:
	var mid := a.lerp(bb, 0.5)
	var pts: Array[RigBuilder.P] = [
		RigBuilder.pt(a, r0 * 0.82, r0 * 0.82 * flat, bone_name),
		RigBuilder.pt(a.lerp(bb, 0.2), r0 * 1.0, r0 * flat, bone_name),
		RigBuilder.pt(mid, (r0 + r1) * 0.53, (r0 + r1) * 0.53 * flat, bone_name),
		RigBuilder.pt(a.lerp(bb, 0.85), r1 * 1.0, r1 * flat, bone_name),
		RigBuilder.pt(bb, r1 * 0.78, r1 * 0.78 * flat, bone_name),
	]
	b.loft(pts, kind, top, bottom, sides, 2, up, true, true)


## 깃 판 한 겹(줄지어 겹친 깃): 시작점 a에서 끝점 bb까지 count장의 깃을 늘어놓는다. 각 깃은 length 길이로 dir쪽을 향한다.
static func feather_row(b: RigBuilder, a: Vector3, bb: Vector3, count: int, dir: Vector3, length: float, width: float, bone_name: StringName,
		col: Color, tip: Color, rng: RandomNumberGenerator, twist: float = 0.0) -> void:
	for i in count:
		var t := float(i) / maxf(count - 1, 1)
		var root := a.lerp(bb, t)
		var d := dir.normalized()
		var l := length * rng.randf_range(0.9, 1.08)
		var center := root + d * l * 0.5
		var basis := Basis.looking_at(-d, Vector3.UP if absf(d.y) < 0.95 else Vector3.BACK) * Basis(Vector3.BACK, twist)
		var shade := rng.randf_range(0.9, 1.08)
		var c := Color(col.r * shade, col.g * shade, col.b * shade)
		var fn := func(v: Vector3, _n: Vector3, _c: Color) -> Color:
			var k := clampf((v - root).dot(d) / l, 0.0, 1.0)
			return c.lerp(tip, smoothstep(0.55, 1.0, k))
		b.ellipsoid(center, Vector3(width, 0.006 + width * 0.08, l * 0.5), bone_name, K.FUR_THIN, c, c.darkened(0.15), 6, basis, fn)
