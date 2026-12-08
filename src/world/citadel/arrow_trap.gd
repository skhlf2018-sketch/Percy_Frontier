class_name ArrowTrap
extends Node3D
## 화살 함정(사장님 결정: 여러 발 나오는 화살 함정들을 뚫고 지나가야 보스를 만난다).
## 벽에 박힌 쇠 발사기(구멍 다섯, 붉은 눈 둘)에서 화살이 한 번에 여러 발(VOLLEY) 나온다.
## - PERIODIC: 정해진 간격(interval, 시작 어긋남 offset)으로 계속 쏜다.
## - PLATE: 발판(PressurePlate)을 밟으면 쏜다.
## 쏘기 전에(전조 WARN_TIME) 붉은 눈이 밝아지고 딸깍 소리가 난다 — 그 사이 비키거나 회피(무적 시간)로 피한다.
## 화살은 곧게 날아가고(중력 없음) 벽에 박히면 사라진다. 플레이어에게 맞으면 피해(막기로 줄일 수 있고, 스킬 「패리」로는 받아칠 수 없다 — 되돌려 줄 상대가 없다).
## 플레이어가 멀리(ACTIVE_RANGE) 있으면 쉬어 계산을 아낀다.

signal fired(arrows: int)

enum Mode { PERIODIC, PLATE }

const VOLLEY := 5
const ARROW_SPEED := 22.0
const ARROW_DAMAGE := 10.0
const WARN_TIME := 0.7
const ACTIVE_RANGE := 45.0
## 화살이 나오는 자리(발사기 판 위, 판 기준): 가로·세로로 흩어진 다섯 구멍
const HOLES: Array[Vector2] = [Vector2(-0.7, 0.75), Vector2(0.0, 1.0), Vector2(0.7, 0.75), Vector2(-0.35, 1.45),
	Vector2(0.35, 1.45)]

var mode: int = Mode.PERIODIC
var interval: float = 2.8
var offset: float = 0.0
## 화살이 나가는 방향(수평, 세계)
var fire_dir := Vector3.FORWARD
## 쏜 화살 수(테스트용)
var shots: int = 0
## 판 아래쪽 높이(바닥 기준 판 가운데 높이는 hole y)
var spread_deg: float = 6.0

var _clock: float = 0.0
var _warn: float = -1.0
var _eye_mat: StandardMaterial3D
var _player: Player = null


func setup(at: Vector3, dir: Vector3, trap_mode: int, every: float = 2.8, start_offset: float = 0.0) -> ArrowTrap:
	position = at
	fire_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	mode = trap_mode
	interval = every
	offset = start_offset
	_clock = -start_offset
	return self


func _ready() -> void:
	name = "ArrowTrap" if name == "" else name
	var basis := Basis.looking_at(-fire_dir, Vector3.UP)
	var b := MeshKit.Builder.new()
	b.grain = false
	b.default_bevel = 0.02
	var steel := Color(0.2, 0.21, 0.23)
	b.box(Vector3(0, 1.1, -0.06), Vector3(2.0, 1.2, 0.12), steel, basis)
	for h in HOLES:
		b.frustum(basis * Vector3(h.x, h.y, 0.0), basis * Vector3(h.x, h.y, 0.02), 0.07, 0.07, 8, Color(0.02, 0.02, 0.02))
	var mi := MeshInstance3D.new()
	mi.name = "Launcher"
	mi.mesh = b.commit()
	mi.material_override = CityKit.metal_material()
	add_child(mi)
	_eye_mat = StandardMaterial3D.new()
	_eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_eye_mat.albedo_color = Color(0.35, 0.03, 0.02)
	for sx: float in [-0.85, 0.85]:
		var eye := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		eye.mesh = sm
		eye.material_override = _eye_mat
		eye.position = basis * Vector3(sx, 1.55, 0.02)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(eye)


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		var ps := get_tree().get_nodes_in_group(&"player")
		_player = ps[0] if not ps.is_empty() else null
	var near := _player != null and _player.global_position.distance_to(global_position) < ACTIVE_RANGE
	if _warn >= 0.0:
		_warn -= delta
		_eye_mat.albedo_color = Color(1.0, 0.12, 0.08) if fmod(_warn, 0.12) < 0.07 else Color(0.6, 0.06, 0.04)
		if _warn < 0.0:
			fire()
			_eye_mat.albedo_color = Color(0.35, 0.03, 0.02)
		return
	if mode != Mode.PERIODIC or not near:
		return
	_clock += delta
	if _clock >= interval:
		_clock -= interval
		warn()


## 전조: 붉은 눈이 깜빡이고 딸깍 소리. WARN_TIME 뒤에 쏜다.
func warn() -> void:
	if _warn >= 0.0:
		return
	_warn = WARN_TIME
	Sfx.play_at(&"tele_heavy", global_position + Vector3.UP * 1.2, -2.0, 1.5)
	Sfx.play_at(&"reload_in", global_position + Vector3.UP * 1.2, 0.0, 0.7)


## 화살 VOLLEY발을 한꺼번에 쏜다.
func fire() -> int:
	if not is_inside_tree():
		return 0
	var basis := Basis.looking_at(-fire_dir, Vector3.UP)
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_tree().root
	for i in HOLES.size():
		var h := HOLES[i]
		var origin := global_position + basis * Vector3(h.x, h.y, 0.1)
		var spread := deg_to_rad(spread_deg) * (float(i) / float(HOLES.size() - 1) - 0.5) * 2.0
		var dir := fire_dir.rotated(Vector3.UP, spread)
		_launch(parent, origin, dir)
	shots += HOLES.size()
	Sfx.play_at(&"spear_whoosh", global_position + Vector3.UP * 1.2, 2.0, 1.3)
	fired.emit(HOLES.size())
	return HOLES.size()


func _launch(parent: Node, origin: Vector3, dir: Vector3) -> void:
	var p := Projectile.new()
	p.name = "Arrow"
	p.collision_mask = CombatLayers.ENEMY_ATTACK_MASK
	p.collide_with_areas = false
	p.gravity = 0.0
	p.life = 3.0
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.018
	cm.bottom_radius = 0.018
	cm.height = 0.8
	cm.radial_segments = 6
	shaft.mesh = cm
	shaft.rotation.x = PI * 0.5
	shaft.position = Vector3(0, 0, 0.35)
	shaft.material_override = CityKit.metal_material()
	p.add_child(shaft)
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.0
	tm.bottom_radius = 0.045
	tm.height = 0.16
	tm.radial_segments = 6
	tip.mesh = tm
	tip.rotation.x = -PI * 0.5
	tip.position = Vector3(0, 0, -0.08)
	tip.material_override = CombatFx.glow_material(Color(1.0, 0.25, 0.15), 3.0)
	p.add_child(tip)
	var src_ref: WeakRef = weakref(self)
	p.on_hit = func(hit: Dictionary) -> void: ArrowTrap.arrow_hit(p, hit, dir, src_ref)
	p.launch(parent, origin, dir * ARROW_SPEED)


## 화살이 무언가에 맞았다: 플레이어면 피해(패리로 받아칠 수 없다, Enemy.parry_works_on), 벽이면 불꽃만 튄다.
static func arrow_hit(ctx: Node3D, hit: Dictionary, dir: Vector3, src_ref: WeakRef) -> void:
	var at: Vector3 = hit.position
	CombatFx.impact(ctx, at, Color(1.0, 0.6, 0.3), 0.08, 0.1)
	var c: Object = hit.get("collider")
	if not (c is Player):
		Sfx.play_at(&"hit_armor", at, -8.0, 1.6)
		return
	var p := c as Player
	if not p.alive:
		return
	var info := DamageInfo.create(ARROW_DAMAGE, DamageInfo.Kind.ENEMY_PROJECTILE, src_ref.get_ref() as Node)
	info.parryable = false
	info.knockback = 1.5
	info.direction = dir
	info.hit_position = at
	p.receive_enemy_attack(info)
