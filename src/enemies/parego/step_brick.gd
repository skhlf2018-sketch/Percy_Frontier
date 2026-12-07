class_name StepBrick
extends Node3D
## 「밟으면 아픈 블록」: 블록 투척꾼이 던져 땅에 남은 작은 블록. LIFE초 동안 남고, 플레이어가 밟으면 아프고
## (막을 수 없는 피해 — 회피 무적이면 피한다) 잠깐 발이 굼떠진다(냉기 누적 → 굼뜸). 밟히면 부서진다.
## 몬스터는 밟아도 아무렇지 않다.

signal stepped(player: Player)

const LIFE := 8.0
const RADIUS := 0.5
const CHILL := 45.0

var damage: float = 10.0
var color := ParegoKit.ORANGE
var life: float = LIFE
var _attacker: WeakRef = null
var _done := false
var _mesh: MeshInstance3D

static var _shared_mesh: Dictionary = {}


## at(바닥)에 블록 하나를 놓는다.
static func spawn(ctx: Node, at: Vector3, dmg: float, col: Color, attacker: Node) -> StepBrick:
	if ctx == null or not ctx.is_inside_tree():
		return null
	var sb := StepBrick.new()
	sb.name = "StepBrick"
	sb.damage = dmg
	sb.color = col
	sb._attacker = weakref(attacker) if attacker else null
	var tree := ctx.get_tree()
	var root: Node = tree.current_scene if tree.current_scene else tree.root
	root.add_child(sb)
	sb.global_position = at
	sb.rotation.y = randf() * TAU
	return sb


## 작은 1×2 블록 메시(빛깔마다 하나)
static func brick_mesh(col: Color) -> ArrayMesh:
	var key := col.to_html(false)
	if _shared_mesh.has(key):
		return _shared_mesh[key]
	var b := ParegoKit.Bricks.new()
	b.stud_sides = 8
	b.box(Vector3(0, 0.1, 0), Vector3(0.28, 0.2, 0.5), col)
	for k in 2:
		b.stud(Vector3(0, 0.2, (k - 0.5) * 0.25), col, Basis.IDENTITY, 0.075, 0.05)
	var m := b.commit()
	_shared_mesh[key] = m
	return m


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.mesh = brick_mesh(color)
	_mesh.material_override = ParegoKit.plastic_material()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 기울어진 채 떨어져 있다(뾰족한 모서리가 위로).
	_mesh.rotation = Vector3(0.0, 0.0, 0.35)
	add_child(_mesh)


func _physics_process(delta: float) -> void:
	if _done:
		return
	life -= delta
	if life <= 0.0:
		_break(false)
		return
	if life < 1.0 and _mesh:
		_mesh.scale = Vector3.ONE * maxf(life, 0.1)
	var players := get_tree().get_nodes_in_group(&"player")
	if players.is_empty():
		return
	var p := players[0] as Player
	if p == null or not p.alive:
		return
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
	if d > RADIUS + Player.RADIUS * 0.6 or absf(p.global_position.y - global_position.y) > 0.6:
		return
	step_on(p)


## 플레이어가 밟았다: 막을 수 없는 피해와 굼뜸(냉기 누적), 「아야!」. 블록은 부서진다.
func step_on(p: Player) -> void:
	if _done:
		return
	var info := DamageInfo.create(damage, DamageInfo.Kind.ENEMY_PROJECTILE, _attacker.get_ref() if _attacker else null)
	info.parryable = false
	info.status_buildup = {StatusEffects.Type.CHILL: CHILL}
	info.direction = Vector3.ZERO
	info.hit_position = global_position
	p.receive_area_damage(info)
	CombatFx.float_text(self, global_position + Vector3.UP * 0.6, "아야!", Color(1.0, 0.75, 0.3))
	stepped.emit(p)
	_break(true)


func _break(loud: bool) -> void:
	_done = true
	if loud:
		Sfx.play_at(&"armor_break", global_position, -4.0, 1.6)
		CombatFx.impact(self, global_position + Vector3.UP * 0.15, color, 0.18, 0.2)
	queue_free()
