class_name PolylineIndex
extends RefCounted
## 여러 꺾은선(길·강)까지의 거리를 빠르게 묻는다. 지도를 칸으로 나눠 칸마다 가까운 선분만 기억해 두고,
## 물을 때는 그 칸의 선분만 본다. reach보다 먼 곳은 정확한 거리 대신 FAR를 돌려준다
## (길·강까지의 거리는 가까울 때만 쓰이므로 결과가 같다). 만든 뒤에는 읽기만 하므로 여러 스레드에서 함께 물어도 된다.

const FAR := 1.0e6

var _half: float
var _bucket: float
var _n: int
## 칸 번호 → 선분 끝점 쌍(a0, b0, a1, b1, ...)
var _cells: Array[PackedVector2Array] = []


## lines: 꺾은선 목록, half: 지도 반 크기, reach: 정확한 거리가 필요한 범위(m), bucket: 칸 크기(m)
func _init(lines: Array, half: float, reach: float, bucket: float = 32.0) -> void:
	_half = half
	_bucket = bucket
	_n = int(ceil(half * 2.0 / bucket))
	_cells.resize(_n * _n)
	for i in _cells.size():
		_cells[i] = PackedVector2Array()
	for line: Array[Vector2] in lines:
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(reach, reach)
			var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(reach, reach)
			var c0 := _cell_of(lo)
			var c1 := _cell_of(hi)
			for cz in range(c0.y, c1.y + 1):
				for cx in range(c0.x, c1.x + 1):
					# 칸 가운데에서 선분까지가 (칸 반 대각선 + reach)보다 멀면 넣지 않는다.
					var cc := Vector2(-_half + (cx + 0.5) * _bucket, -_half + (cz + 0.5) * _bucket)
					var d := cc.distance_to(Geometry2D.get_closest_point_to_segment(cc, a, b))
					if d > reach + _bucket * 0.7072:
						continue
					var idx := cz * _n + cx
					_cells[idx].append(a)
					_cells[idx].append(b)


func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(floor((p.x + _half) / _bucket)), 0, _n - 1), clampi(int(floor((p.y + _half) / _bucket)), 0, _n - 1))


## 가장 가까운 선분까지의 거리(reach 밖이면 FAR일 수 있다)
func distance(p: Vector2) -> float:
	var ix := int((p.x + _half) / _bucket)
	var iz := int((p.y + _half) / _bucket)
	if ix < 0 or iz < 0 or ix >= _n or iz >= _n:
		return FAR
	var segs := _cells[iz * _n + ix]
	var best := FAR
	var i := 0
	var count := segs.size()
	while i < count:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, segs[i], segs[i + 1])))
		i += 2
	return best


## 가장 가까운 선분 위의 점(reach 밖이면 p 그대로)
func closest(p: Vector2) -> Vector2:
	var ix := int((p.x + _half) / _bucket)
	var iz := int((p.y + _half) / _bucket)
	if ix < 0 or iz < 0 or ix >= _n or iz >= _n:
		return p
	var segs := _cells[iz * _n + ix]
	var best := FAR
	var out := p
	var i := 0
	var count := segs.size()
	while i < count:
		var c := Geometry2D.get_closest_point_to_segment(p, segs[i], segs[i + 1])
		var d := p.distance_squared_to(c)
		if d < best:
			best = d
			out = c
		i += 2
	return out
