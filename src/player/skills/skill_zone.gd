class_name SkillZone
extends Node3D
## 몬스터 스킬이 땅에 남기는 자리(기획서 §8.5).
##  - 거미줄 덫(WEB): 반경 안의 적을 남은 시간 동안 속박한다(이동 속도가 크게 준다).
##  - 포자낭(MINE): 잠깐 뒤 부풀어 무장되고, 적이 가까이 오거나 시간이 다 되면 터진다(SkillCaster가 피해를 준다).
## 시전자(SkillCaster)가 사라지면 함께 사라진다. 모양은 임시(정식 이펙트가 준비되면 바꾼다).

enum Mode { WEB, MINE }

const TICK := 0.1
## 거미줄: 한 번 닿을 때 걸리는 속박 시간(벗어나면 곧 풀린다)
const SNARE_REFRESH := 0.35
## 포자낭: 무장까지 걸리는 시간과 적이 닿았다고 보는 거리
const MINE_ARM_TIME := 0.6
const MINE_TRIGGER_RADIUS := 2.2

var mode: int = Mode.WEB
var skill: SkillData
var caster: SkillCaster
var life: float = 6.0

var _t: float = 0.0
var _tick: float = 0.0
var _done: bool = false
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D


static func spawn(ctx: Node, p_mode: int, p_skill: SkillData, p_caster: SkillCaster, at: Vector3) -> SkillZone:
	if ctx == null or not ctx.is_inside_tree() or p_skill == null:
		return null
	var tree := ctx.get_tree()
	var root: Node = tree.current_scene if tree.current_scene else tree.root
	var z := SkillZone.new()
	z.mode = p_mode
	z.skill = p_skill
	z.caster = p_caster
	z.life = p_skill.linger if p_skill.linger > 0.0 else 6.0
	z.name = "SkillZone_%s" % p_skill.id
	root.add_child(z)
	z.global_position = at
	return z


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if mode == Mode.WEB:
		var disc := CylinderMesh.new()
		disc.top_radius = skill.radius
		disc.bottom_radius = skill.radius
		disc.height = 0.03
		disc.radial_segments = 28
		disc.rings = 1
		_mesh.mesh = disc
		_mesh.position = Vector3(0, 0.06, 0)
		_mat.albedo_color = Color(skill.color, 0.32)
	else:
		var pod := SphereMesh.new()
		pod.radius = 0.26
		pod.height = 0.46
		_mesh.mesh = pod
		_mesh.position = Vector3(0, 0.22, 0)
		_mat.albedo_color = Color(skill.color, 0.95)
		_mat.emission_enabled = true
		_mat.emission = skill.color
		_mat.emission_energy_multiplier = 0.6
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)


func is_armed() -> bool:
	return mode == Mode.MINE and _t >= MINE_ARM_TIME


func _physics_process(delta: float) -> void:
	if _done:
		return
	if caster == null or not is_instance_valid(caster) or caster.player == null or not is_instance_valid(caster.player):
		_finish()
		return
	_t += delta
	_tick -= delta
	if mode == Mode.WEB:
		if _tick <= 0.0:
			_tick = TICK
			for e in enemies_within(skill.radius):
				e.status.apply_snare(SNARE_REFRESH, skill.slow_mult)
		_mat.albedo_color.a = 0.32 * clampf(life - _t, 0.0, 1.0)
		if _t >= life:
			_finish()
		return
	# 포자낭: 무장되면 부풀었다 줄었다 하며 빛난다.
	if is_armed():
		var pulse := 0.5 + 0.5 * sin(_t * 9.0)
		_mesh.scale = Vector3.ONE * (1.0 + 0.18 * pulse)
		_mat.emission_energy_multiplier = 0.8 + 1.6 * pulse
		if _tick <= 0.0:
			_tick = TICK
			if not enemies_within(MINE_TRIGGER_RADIUS).is_empty():
				detonate()
				return
	if _t >= life:
		detonate()


## 포자낭을 터뜨린다.
func detonate() -> void:
	if _done or mode != Mode.MINE:
		return
	if caster and is_instance_valid(caster):
		caster.mine_explode(skill, global_position)
	_finish()


func _finish() -> void:
	_done = true
	queue_free()


## 반경 안의 살아 있는 적(지형에 가려도 센다: 땅에 깔린 덫이라서)
func enemies_within(r: float) -> Array[Enemy]:
	var out: Array[Enemy] = []
	if not is_inside_tree():
		return out
	for e in CombatQuery.entities_in_radius(get_world_3d(), global_position + Vector3.UP * 0.5, r, false):
		if e is Enemy and (e as Enemy).is_alive():
			out.append(e as Enemy)
	return out
