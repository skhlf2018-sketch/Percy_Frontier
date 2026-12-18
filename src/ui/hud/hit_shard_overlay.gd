class_name HitShardOverlay
extends Control
## 내가 맞을 때의 타격 조각: 1인칭이라 화면 가운데를 가리지 않게, 맞은 쪽 화면 가장자리에서만
## 빨간 홀로그램 정육면체 몇 개가 스치듯 떨어지며 작아지고 투명해진다. 설정 「타격 조각 효과」를 따른다.

const LIFE := 0.75
const MAX_SHARDS := 40
## 가장자리에서 안쪽으로 들어오는 최대 거리(화면 짧은 변 비율). 가운데는 비운다.
const EDGE_DEPTH := 0.16
const SHARD_COLOR := Color(1.0, 0.14, 0.2)
## 8지역(HoloShards.checker_region): 보라·검정 체크무늬 조각(사장님 결정 — 오류 난 정육면체)
const CHECK_PURPLE := Color(0.78, 0.12, 0.92)
const CHECK_BLACK := Color(0.03, 0.0, 0.05)

var player: Player
var _shards: Array[Dictionary] = []


func add(source_position: Vector3, amount: float) -> void:
	if player == null or not HoloShards.enabled():
		return
	var to := source_position - player.global_position
	to.y = 0.0
	var fwd := -player.look_basis().z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var angle := 0.0
	if to.length_squared() > 0.01:
		to = to.normalized()
		angle = atan2(to.dot(right), to.dot(fwd))
	var count := clampi(3 + int(amount / 15.0), 3, 7)
	var s := size
	var c := s * 0.5
	# 맞은 방향의 화면 가장자리 점(앞이면 위쪽 가장자리, 뒤면 아래쪽)
	var d := Vector2(sin(angle), -cos(angle))
	var t := minf(c.x / maxf(absf(d.x), 0.001), c.y / maxf(absf(d.y), 0.001))
	var edge := c + d * t
	var short := minf(s.x, s.y)
	for i in count:
		var tangent := Vector2(-d.y, d.x)
		var p := edge + tangent * randf_range(-0.18, 0.18) * short - d * randf_range(0.0, EDGE_DEPTH * 0.6) * short
		_shards.append({
			"p": p, "v": -d * randf_range(40.0, 120.0) + tangent * randf_range(-60.0, 60.0),
			"r": randf() * TAU, "w": randf_range(-4.0, 4.0), "s": randf_range(10.0, 22.0) * short / 900.0,
			"t": 0.0, "life": randf_range(0.55, LIFE)})
	while _shards.size() > MAX_SHARDS:
		_shards.pop_front()


func shard_count() -> int:
	return _shards.size()


func _process(delta: float) -> void:
	if _shards.is_empty():
		return
	for sh in _shards:
		sh.t += delta
		var v: Vector2 = sh.v
		v.y += 520.0 * delta
		sh.v = v
		sh.p += v * delta
		sh.r += float(sh.w) * delta
	_shards = _shards.filter(func(sh: Dictionary) -> bool: return float(sh.t) < float(sh.life))
	queue_redraw()


func _draw() -> void:
	for sh in _shards:
		var k: float = clampf(float(sh.t) / float(sh.life), 0.0, 1.0)
		var fade := 1.0 - k * k
		var half: float = float(sh.s) * (1.0 - 0.6 * k)
		var r: float = sh.r
		var p: Vector2 = sh.p
		var pts := PackedVector2Array()
		for j in 4:
			pts.append(p + Vector2(half, 0.0).rotated(r + j * PI * 0.5 + PI * 0.25) * 1.414)
		if HoloShards.checker_region:
			_draw_checker(p, half, r, fade)
			continue
		draw_colored_polygon(pts, Color(SHARD_COLOR, 0.22 * fade))
		pts.append(pts[0])
		draw_polyline(pts, Color(1.0, 0.45, 0.5, 0.85 * fade), maxf(1.5, half * 0.22))


## 보라·검정 2x2 체크무늬 네모(검은 칸이 밝은 바탕에서도 보이게 보라 테두리를 두른다)
func _draw_checker(p: Vector2, half: float, r: float, fade: float) -> void:
	var ax := Vector2(half, 0.0).rotated(r)
	var ay := Vector2(0.0, half).rotated(r)
	for j in 2:
		for i in 2:
			var o := p + ax * (float(i) - 1.0) + ay * (float(j) - 1.0)
			var quad := PackedVector2Array([o, o + ax, o + ax + ay, o + ay])
			var col := CHECK_PURPLE if (i + j) % 2 == 0 else CHECK_BLACK
			draw_colored_polygon(quad, Color(col, 0.8 * fade))
	var outline := PackedVector2Array([p - ax - ay, p + ax - ay, p + ax + ay, p - ax + ay, p - ax - ay])
	draw_polyline(outline, Color(CHECK_PURPLE, 0.9 * fade), maxf(1.5, half * 0.18))
