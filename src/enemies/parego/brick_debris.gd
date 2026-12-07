class_name BrickDebris
extends Node3D
## 흩어지는 블록 조각(보이기만 한다, 판정 없음): 몸에서 와르르 튀어나가 바닥에 떨어져 쌓였다가(linger초),
## gather_to가 있으면 그리로 다시 모여 사라지고(다시 조립), 없으면 작아지며 사라진다. 블록 몬스터가 흩어지고 다시
## 조립되는 모습(조립 병정), 부서지는 모습(쓰러질 때·벽에 부딪힐 때)에 쓴다.

const FLY_TIME := 0.45

static var _materials: Dictionary = {}
static var _meshes: Array[BoxMesh] = []

var pieces: Array[MeshInstance3D] = []
var _gather_to := Vector3.INF
var _rng := RandomNumberGenerator.new()


static func _material(col: Color) -> StandardMaterial3D:
	var key := col.to_html(false)
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.3
	m.metallic_specular = 0.45
	m.clearcoat_enabled = true
	m.clearcoat = 0.22
	m.clearcoat_roughness = 0.18
	_materials[key] = m
	return m


static func _piece_meshes() -> Array[BoxMesh]:
	if _meshes.is_empty():
		for size: Vector3 in [Vector3(0.22, 0.14, 0.22), Vector3(0.22, 0.14, 0.44), Vector3(0.44, 0.14, 0.22), Vector3(0.22, 0.07, 0.44)]:
			var bm := BoxMesh.new()
			bm.size = size
			_meshes.append(bm)
	return _meshes


## center에서 count개의 조각을 radius 안 바닥(ground_y)으로 흩뿌린다. linger초 뒤 gather_to로 모이거나(INF가 아니면) 사라진다.
static func burst(ctx: Node, center: Vector3, ground_y: float, colors: Array[Color], count: int, radius: float, linger: float,
		gather_to := Vector3.INF, piece_scale: float = 1.0) -> BrickDebris:
	if ctx == null or not ctx.is_inside_tree():
		return null
	var d := BrickDebris.new()
	d.name = "BrickDebris"
	var tree := ctx.get_tree()
	var root: Node = tree.current_scene if tree.current_scene else tree.root
	root.add_child(d)
	d.global_position = center
	d._gather_to = gather_to
	d._rng.randomize()
	d._scatter(colors, count, radius, ground_y - center.y, linger, piece_scale)
	return d


func _scatter(colors: Array[Color], count: int, radius: float, floor_y: float, linger: float, piece_scale: float) -> void:
	var meshes := _piece_meshes()
	for i in count:
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[_rng.randi() % meshes.size()]
		mi.material_override = _material(colors[i % colors.size()] if not colors.is_empty() else Color.WHITE)
		mi.scale = Vector3.ONE * piece_scale
		add_child(mi)
		pieces.append(mi)
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.3, 1.0) * radius
		var land := Vector3(cos(a) * r, floor_y + 0.07 * piece_scale + _rng.randf_range(0.0, 0.12) * piece_scale, sin(a) * r)
		var start := Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.2, 0.2))
		var arc := _rng.randf_range(0.8, 1.8)
		var spin := Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6), _rng.randf_range(-6, 6))
		var rest := Vector3(0, _rng.randf() * TAU, 0)
		mi.position = start
		var tw := mi.create_tween()
		tw.tween_method(func(t: float) -> void:
			mi.position = start.lerp(land, t) + Vector3.UP * arc * 4.0 * t * (1.0 - t)
			mi.rotation = spin * t if t < 0.95 else rest, 0.0, 1.0, FLY_TIME)
		tw.tween_interval(maxf(linger, 0.05))
		if _gather_to != Vector3.INF:
			var to := _gather_to - global_position
			tw.tween_method(func(t: float) -> void:
				mi.position = land.lerp(to, t) + Vector3.UP * 1.2 * t * (1.0 - t)
				mi.scale = Vector3.ONE * piece_scale * (1.0 - t * 0.7), 0.0, 1.0, 0.5)
		else:
			tw.tween_property(mi, "scale", Vector3.ONE * 0.05, 0.6)
	var done := create_tween()
	done.tween_interval(FLY_TIME + maxf(linger, 0.05) + 0.65)
	done.tween_callback(queue_free)


## 곧바로 작아지며 사라진다(흩어진 채 쓰러졌을 때).
func dissolve() -> void:
	for mi in pieces:
		if is_instance_valid(mi):
			var tw := mi.create_tween()
			tw.tween_property(mi, "scale", Vector3.ONE * 0.05, 0.8)
	var done := create_tween()
	done.tween_interval(0.85)
	done.tween_callback(queue_free)
