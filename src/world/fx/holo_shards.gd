class_name HoloShards
extends MultiMeshInstance3D
## 타격 조각: 적이 맞으면 피 대신 빨간 홀로그램 정육면체가 튀어나와, 맞은 방향 반대쪽으로 날아가 떨어지고,
## 바닥에서 한 번 통통 튄 뒤 작아지며 스르르 사라진다(사장님 결정: 실제 피 대신 "게임 속 데이터 조각").
## 장면마다 하나만 두고(MultiMesh 한 번 그리기), 조각은 CPU에서 가볍게 움직인다. 상한을 넘으면 가장 오래된 조각을 바꿔 쓴다.
## 설정 「타격 조각 효과」(hit_shards)를 끄면 만들지 않는다. 화질이 낮을수록 상한과 개수를 줄인다.

const NODE_NAME := &"HoloShards"
const SHADER := preload("res://assets/shaders/holo_shard.gdshader")
## 화질(낮음·보통·높음·최고)별 한 화면 최대 조각 수
const CAP_BY_QUALITY: Array[int] = [96, 192, 320, 400]
## 화질별 한 번에 내는 개수 배율
const COUNT_MULT_BY_QUALITY: Array[float] = [0.5, 0.75, 1.0, 1.0]
const HARD_CAP := 400
## 기본 색(sRGB): 빨강 홀로그램
const SHARD_COLOR := Color(1.0, 0.14, 0.2)
const GRAVITY := 11.0
## 끝에서 이 비율 동안 작아지며 투명해진다
const FADE_PART := 0.45
## 한 인스턴스 버퍼 크기: 변환 12 + 색 4 + 사용자 값 4
const STRIDE := 20

var cap: int = HARD_CAP

var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _axis := PackedVector3Array()
var _ang := PackedFloat32Array()
var _spin := PackedFloat32Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _size := PackedFloat32Array()
var _floor := PackedFloat32Array()
var _seed := PackedFloat32Array()
var _bounce := PackedInt32Array()
var _color: Array[Color] = []
var _n: int = 0
var _cursor: int = 0
var _buf := PackedFloat32Array()
## 8지역에서는 빨간 홀로그램 대신 보라·검정 체크무늬 정육면체가 튄다(사장님 결정). BugWorld가 켜고 끈다.
static var checker_region: bool = false

## 지금까지 낸 조각 수(테스트·성능 확인용)
var spawned_total: int = 0


func _init() -> void:
	name = NODE_NAME
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 조각이 세계 좌표 곳곳에 흩어지므로 잘리지 않게 넓은 경계를 준다.
	custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 2000, 10000))
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	box.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = box
	mm.instance_count = HARD_CAP
	mm.visible_instance_count = 0
	multimesh = mm
	_pos.resize(HARD_CAP)
	_vel.resize(HARD_CAP)
	_axis.resize(HARD_CAP)
	_ang.resize(HARD_CAP)
	_spin.resize(HARD_CAP)
	_age.resize(HARD_CAP)
	_life.resize(HARD_CAP)
	_size.resize(HARD_CAP)
	_floor.resize(HARD_CAP)
	_seed.resize(HARD_CAP)
	_bounce.resize(HARD_CAP)
	_color.resize(HARD_CAP)
	_buf.resize(HARD_CAP * STRIDE)


static func enabled() -> bool:
	return bool(Settings.get_value(&"hit_shards"))


static func _quality() -> int:
	return clampi(Settings.graphics_quality(), 0, CAP_BY_QUALITY.size() - 1)


## 장면의 조각 노드(없으면 만든다). ctx가 장면 밖이면 null.
static func for_scene(ctx: Node) -> HoloShards:
	if ctx == null or not ctx.is_inside_tree():
		return null
	var tree := ctx.get_tree()
	var root: Node = tree.current_scene if tree.current_scene else tree.root
	var existing := root.get_node_or_null(NodePath(String(NODE_NAME))) as HoloShards
	if existing:
		return existing
	var hs := HoloShards.new()
	root.add_child(hs)
	hs.global_transform = Transform3D.IDENTITY
	return hs


## 장면에 조각 노드가 있으면 돌려준다(만들지 않는다).
static func find_in(ctx: Node) -> HoloShards:
	if ctx == null or not ctx.is_inside_tree():
		return null
	var tree := ctx.get_tree()
	var root: Node = tree.current_scene if tree.current_scene else tree.root
	return root.get_node_or_null(NodePath(String(NODE_NAME))) as HoloShards


## 조각을 터뜨린다. dir: 튀어 나갈 쪽(맞은 방향 그대로, 즉 공격이 들어온 쪽의 반대), count: 기본 개수(화질에 따라 줄어든다),
## size: 한 변(m), speed: 처음 빠르기(m/s), spread: 0이면 dir로만, 1이면 사방으로. 낸 개수를 돌려준다.
static func burst(ctx: Node, at: Vector3, dir: Vector3, count: int, size: float = 0.07, speed: float = 3.0,
		spread: float = 0.55, color: Color = SHARD_COLOR) -> int:
	if count <= 0 or not enabled():
		return 0
	var hs := for_scene(ctx)
	if hs == null:
		return 0
	var q := _quality()
	hs.cap = mini(CAP_BY_QUALITY[q], HARD_CAP)
	var n := maxi(1, roundi(count * COUNT_MULT_BY_QUALITY[q]))
	return hs.emit_shards(at, dir, n, size, speed, spread, color)


func emit_shards(at: Vector3, dir: Vector3, count: int, size: float, speed: float, spread: float,
		color: Color) -> int:
	var shard_mat := (multimesh.mesh as BoxMesh).material as ShaderMaterial
	if shard_mat:
		shard_mat.set_shader_parameter(&"checker", 1.0 if checker_region else 0.0)
	var floor_y := _floor_below(at)
	var d := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	for i in count:
		var idx: int
		if _n < cap:
			idx = _n
			_n += 1
		else:
			# 상한: 가장 오래된 쪽부터 돌아가며 바꿔 쓴다.
			idx = _cursor % _n
			_cursor += 1
		var rnd := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		var v := (d + rnd * spread).normalized() * speed * randf_range(0.45, 1.0)
		v.y += randf_range(0.8, 2.4) * (0.6 + 0.4 * speed / 3.0)
		_pos[idx] = at + rnd * size * 0.8
		_vel[idx] = v
		var ax := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		_axis[idx] = ax.normalized() if ax.length_squared() > 0.001 else Vector3.UP
		_ang[idx] = randf() * TAU
		_spin[idx] = randf_range(2.0, 6.0)
		_age[idx] = 0.0
		_life[idx] = randf_range(0.9, 1.4)
		_size[idx] = size * randf_range(0.6, 1.3)
		_floor[idx] = floor_y
		_seed[idx] = randf()
		_bounce[idx] = 0
		_color[idx] = color
	spawned_total += count
	return count


func active_count() -> int:
	return _n


func clear() -> void:
	_n = 0
	multimesh.visible_instance_count = 0


func _floor_below(at: Vector3) -> float:
	if not is_inside_tree():
		return at.y - 30.0
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.1, at + Vector3.DOWN * 30.0, CombatLayers.WORLD)
	var hit := space.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else at.y - 30.0


func _process(delta: float) -> void:
	if _n == 0:
		if multimesh.visible_instance_count != 0:
			multimesh.visible_instance_count = 0
		return
	simulate(delta)
	_upload()


## 조각을 delta초 움직인다(화면 없이도 시험할 수 있게 따로 둔다).
func simulate(delta: float) -> void:
	var i := 0
	while i < _n:
		_age[i] += delta
		if _age[i] >= _life[i]:
			_remove(i)
			continue
		var p := _pos[i]
		var v := _vel[i]
		var half := _size[i] * 0.5
		if _bounce[i] >= 2:
			# 바닥에 내려앉음: 천천히 가라앉는다.
			p.y -= 0.12 * delta
		else:
			v.y -= GRAVITY * delta
			var drag := exp(-1.6 * delta)
			v.x *= drag
			v.z *= drag
			p += v * delta
			if p.y - half < _floor[i] and v.y < 0.0:
				p.y = _floor[i] + half
				if _bounce[i] == 0 and v.y < -1.5:
					# 한 번 통통 튄다.
					v.y = -v.y * 0.35
					v.x *= 0.5
					v.z *= 0.5
					_bounce[i] = 1
					_spin[i] *= 0.6
				else:
					v = Vector3.ZERO
					_bounce[i] = 2
					_spin[i] *= 0.3
		_pos[i] = p
		_vel[i] = v
		_ang[i] += _spin[i] * delta
		i += 1


func _remove(i: int) -> void:
	var last := _n - 1
	if i != last:
		_pos[i] = _pos[last]
		_vel[i] = _vel[last]
		_axis[i] = _axis[last]
		_ang[i] = _ang[last]
		_spin[i] = _spin[last]
		_age[i] = _age[last]
		_life[i] = _life[last]
		_size[i] = _size[last]
		_floor[i] = _floor[last]
		_seed[i] = _seed[last]
		_bounce[i] = _bounce[last]
		_color[i] = _color[last]
	_n = last


## 조각 하나의 (크기 배율, 투명도): 처음 0.06초는 톡 커지고, 끝 FADE_PART 동안 작아지며 투명해진다.
func _look(i: int) -> Vector2:
	var t := _age[i] / _life[i]
	var k := clampf((t - (1.0 - FADE_PART)) / FADE_PART, 0.0, 1.0)
	var pop := clampf(_age[i] / 0.06, 0.4, 1.0)
	var s := pop * (1.0 - 0.8 * k)
	var a := 1.0 - k * k * (3.0 - 2.0 * k)
	return Vector2(s, a)


func _upload() -> void:
	var mm := multimesh
	for i in _n:
		var look := _look(i)
		var b := Basis(_axis[i], _ang[i]).scaled(Vector3.ONE * (_size[i] * look.x))
		var p := _pos[i]
		var o := i * STRIDE
		_buf[o] = b.x.x
		_buf[o + 1] = b.y.x
		_buf[o + 2] = b.z.x
		_buf[o + 3] = p.x
		_buf[o + 4] = b.x.y
		_buf[o + 5] = b.y.y
		_buf[o + 6] = b.z.y
		_buf[o + 7] = p.y
		_buf[o + 8] = b.x.z
		_buf[o + 9] = b.y.z
		_buf[o + 10] = b.z.z
		_buf[o + 11] = p.z
		var c := _color[i]
		_buf[o + 12] = c.r
		_buf[o + 13] = c.g
		_buf[o + 14] = c.b
		_buf[o + 15] = 1.0
		_buf[o + 16] = look.y
		_buf[o + 17] = _seed[i]
		_buf[o + 18] = 0.0
		_buf[o + 19] = 0.0
	mm.buffer = _buf
	mm.visible_instance_count = _n
