class_name ChoRevive
extends Node3D
## 초~고추장 되살리기 연출(사장님 결정): 그 캐릭터가 「고추장고추장 초~고추장」을 처음 쓰러뜨리면, 고추장 무기를 훔쳐 갔던
## 유령(GochuGhostFall.make_ghost와 같은 모양)이 쓰러진 초~고추장 위에 나타나 마법으로 되살린다.
##  - 약 3.6초. 그동안 조작을 막고 다치지 않는다(Player.story_lock — 지속 피해도 막힌다). 건너뛰기는 없다.
##  - 0~1.0초: 유령이 위에서 내려온다 → 1.0~REVIVE_AT: 푸른 마법 고리와 빛이 초~고추장을 감싼다
##    → REVIVE_AT: 체력 300,000으로 일어서고(ChoArena.revive_now) 스포츠카 3대가 달려 들어온다 → 유령이 웃으며 위로 사라진다.
##  - 연출 카메라: 플레이어 눈 높이에서 초~고추장을 바라본다. 끝나면 플레이어 카메라로 돌아온다.

signal revived
signal finished

const DURATION := 3.6
const GHOST_IN := 1.0
const REVIVE_AT := 2.4

var arena: Node
var boss: GochujangBoss
var player: Player
var t: float = 0.0
var done_revive: bool = false

var _ghost: Node3D
var _mats: Array[StandardMaterial3D] = []
var _alphas: Array[float] = []
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _glow: OmniLight3D
var _cam: Camera3D
var _sparks: CPUParticles3D


func start(a: Node, b: GochujangBoss, p: Player) -> void:
	arena = a
	boss = b
	player = p
	name = "ChoRevive"
	if player:
		player.input_enabled = false
		player.story_lock = true


func is_playing() -> bool:
	return t < DURATION


func _ready() -> void:
	if boss == null or not is_instance_valid(boss):
		return
	var at := boss.global_position
	_ghost = GochuGhostFall.make_ghost(_mats, _alphas)
	add_child(_ghost)
	_ghost.scale = Vector3.ONE * 1.4
	_ghost.global_position = at + Vector3(0, 12.0, 0)
	# 마법 고리(바닥의 푸른 원)와 빛
	_ring = MeshInstance3D.new()
	_ring.name = "ReviveRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 2.6
	tm.outer_radius = 3.0
	tm.rings = 32
	tm.ring_segments = 8
	_ring.mesh = tm
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(0.55, 0.85, 1.0, 0.0)
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_ring.global_position = at + Vector3(0, 0.15, 0)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.55, 0.85, 1.0)
	_glow.light_energy = 0.0
	_glow.omni_range = 12.0
	add_child(_glow)
	_glow.global_position = at + Vector3(0, 2.5, 0)
	_sparks = CPUParticles3D.new()
	_sparks.emitting = false
	_sparks.amount = 60
	_sparks.lifetime = 1.2
	_sparks.direction = Vector3.UP
	_sparks.spread = 20.0
	_sparks.gravity = Vector3(0, 2.0, 0)
	_sparks.initial_velocity_min = 2.0
	_sparks.initial_velocity_max = 4.5
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_sparks.emission_ring_axis = Vector3.UP
	_sparks.emission_ring_radius = 2.8
	_sparks.emission_ring_inner_radius = 2.4
	_sparks.emission_ring_height = 0.1
	var dot := SphereMesh.new()
	dot.radius = 0.06
	dot.height = 0.12
	dot.radial_segments = 6
	dot.rings = 3
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.7, 0.92, 1.0)
	dot.material = dm
	_sparks.mesh = dot
	add_child(_sparks)
	_sparks.global_position = at
	# 연출 카메라: 플레이어 눈에서 초~고추장을 본다.
	if player and is_instance_valid(player):
		_cam = Camera3D.new()
		_cam.name = "ReviveCamera"
		_cam.fov = player.camera.fov
		add_child(_cam)
		var eye := player.camera.global_position
		var look := at + Vector3.UP * 3.0
		var back := (eye - look)
		back.y = 0.0
		if back.length() < 6.0:
			eye = look + (back.normalized() if back.length_squared() > 0.01 else Vector3.BACK) * 9.0 + Vector3.UP * 0.5
		_cam.global_position = eye
		_cam.look_at(look, Vector3.UP)
		_cam.make_current()
	Sfx.play_ui(&"boss_sting")
	GameEvents.announce("…유령이 나타났다!", "고추장 무기를 훔쳐 갔던 유령이 쓰러진 초~고추장에게 마법을 건다", GameEvents.AnnounceKind.SYSTEM)


func _process(delta: float) -> void:
	t += delta
	if boss == null or not is_instance_valid(boss):
		_finish()
		return
	var at := boss.global_position
	# 유령: 위에서 내려와 초~고추장 머리 위에 머물다, 되살린 뒤 위로 사라진다.
	var y := 0.0
	var fade := 1.0
	if t < GHOST_IN:
		var k := t / GHOST_IN
		y = lerpf(12.0, 5.5, 1.0 - (1.0 - k) * (1.0 - k))
	elif t < REVIVE_AT:
		y = 5.5 + sin(t * 4.0) * 0.2
	else:
		var k := clampf((t - REVIVE_AT) / (DURATION - REVIVE_AT), 0.0, 1.0)
		y = 5.5 + k * k * 10.0
		fade = 1.0 - k
	if _ghost:
		_ghost.global_position = at + Vector3(sin(t * 2.0) * 0.4, y, 0)
		if _cam:
			_ghost.look_at(_cam.global_position, Vector3.UP, true)
		for i in _mats.size():
			_mats[i].albedo_color.a = _alphas[i] * fade
	# 마법: 고리가 밝아지며 돈다.
	var magic := clampf((t - GHOST_IN * 0.7) / 0.6, 0.0, 1.0) * (1.0 - clampf((t - REVIVE_AT) / 0.8, 0.0, 1.0))
	if _ring_mat:
		_ring_mat.albedo_color.a = 0.85 * magic
		_ring.rotation.y = t * 3.0
		_ring.scale = Vector3.ONE * (1.0 + 0.08 * sin(t * 9.0))
	if _glow:
		_glow.light_energy = 3.0 * magic
	if _sparks:
		_sparks.emitting = magic > 0.2
	if not done_revive and t >= REVIVE_AT:
		done_revive = true
		Sfx.play_at(&"maw_roar", at + Vector3.UP * 3.0, 6.0, 0.7)
		CombatFx.ring(self, at + Vector3.UP * 0.2, 9.0, Color(0.6, 0.88, 1.0), 0.7)
		if player and is_instance_valid(player):
			player.camera_rig.add_trauma(0.45)
		revived.emit()
	if t >= DURATION:
		_finish()


func _finish() -> void:
	set_process(false)
	if player and is_instance_valid(player):
		player.input_enabled = true
		player.story_lock = false
		player.camera.make_current()
	finished.emit()
	queue_free()
