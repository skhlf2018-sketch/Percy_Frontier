class_name Pickup
extends Node3D
## 떨어진 보상. 가까이 가면 끌려와 자동으로 회수된다(기획서 §11.1: 중요한 보상은 지형에 끼이거나 사라지지 않고 자동 회수).
## 가진 양이 가득 차 있으면 회수하지 않고 남겨 둔다.
## 은화는 양에 따라 모양이 다르다(사장님 결정, SilverLoot): 은화 한 닢 · 쌓아 놓은 은화 · 은화 주머니 · 은화 보물상자 · 회색 지폐 ·
## 무지개 동전. 떠서 돌지 않고 땅에 놓여 있으며(땅의 기울기에 맞춰 눕는다), 주우면 그 양이 모두 은화로 들어온다.
## 다른 전리품도 실제 물건처럼 땅에 놓인다(사장님 결정): 재료는 형태군별 모양에 재료 색(MaterialLoot),
## 탄약은 줍는 사람의 총이 쓰는 탄 종류의 모양(SupplyLoot: 종이 상자·탄창·산탄·클립, 없으면 탄약통), 회복품은 튜브·앰플.
## 모양만 바뀐다: 줍는 방법·양·알림은 그대로다.

enum Kind { AMMO, CONSUMABLE, MATERIAL, SILVER }

const MAGNET_RADIUS := 4.0
const COLLECT_RADIUS := 1.1
const LIFETIME := 120.0
const GRAVITY := 14.0
## 땅에 놓일 때 원점이 땅에서 뜨는 높이(모양은 이만큼 내려 땅에 닿게 둔다)
const REST_LIFT := 0.15
## 탄약 상자 하나가 채우는 양(종류별 시작 보유량 대비)
const AMMO_FRACTION := 0.35

var kind: int = Kind.AMMO
var consumable_id: StringName = &""
## 재료 id(MATERIAL)
var item_id: StringName = &""
## 재료 개수 또는 은화 양
var amount: int = 1
## 주인(쓰러뜨린 플레이어의 id). 비어 있으면 누구나. 지금은 싱글플레이라 늘 화면의 플레이어가 주인이다.
## 멀티플레이가 되면 주인에게만 보이고 주인만 주울 수 있다(is_for).
var loot_owner: StringName = &""

var _life: float = LIFETIME
var _time: float = 0.0
var _velocity := Vector3.ZERO
var _grounded: bool = false
var _mesh: Node3D
## 은화의 모양(양에 따라 다르다). 은화가 아니면 null.
var _silver: SilverLoot.View = null
## 재료·탄약·회복품의 모양. 은화면 null.
var _view: LootMesh.View = null
## 탄약 모양이 보여 주는 탄 종류(줍는 사람이 총을 바꾸면 모양도 바뀐다)
var _view_ammo: Array[StringName] = []
var _ammo_check: float = 0.0
## 놓인 땅의 기울기(모양을 다시 만들 때 다시 눕힌다)
var _rest_normal := Vector3.UP
var _blocked_notice_cooldown: float = 0.0


## 드롭의 주인 id: 플레이어면 그 플레이어의 id, 아니면 &""(누구나)
static func owner_id_of(node: Node) -> StringName:
	if node != null and is_instance_valid(node) and node.has_method("loot_owner_id"):
		return node.call("loot_owner_id")
	return &""


## 이 플레이어에게 보이고 이 플레이어가 주울 수 있는지(주인이 없으면 누구나)
static func is_owned_by(owner_id: StringName, viewer: Node) -> bool:
	return owner_id == &"" or owner_id_of(viewer) == owner_id


func is_for(viewer: Node) -> bool:
	return Pickup.is_owned_by(loot_owner, viewer)


static func spawn_ammo(ctx: Node, position: Vector3) -> Pickup:
	if ctx == null or not ctx.is_inside_tree():
		return null
	var p := Pickup.new()
	p.kind = Kind.AMMO
	return p._place(ctx, position)


static func spawn_consumable(ctx: Node, position: Vector3, id: StringName) -> Pickup:
	if ctx == null or not ctx.is_inside_tree():
		return null
	var p := Pickup.new()
	p.kind = Kind.CONSUMABLE
	p.consumable_id = id
	return p._place(ctx, position)


static func spawn_material(ctx: Node, position: Vector3, id: StringName, count: int) -> Pickup:
	if ctx == null or not ctx.is_inside_tree() or count <= 0:
		return null
	var p := Pickup.new()
	p.kind = Kind.MATERIAL
	p.item_id = id
	p.amount = count
	return p._place(ctx, position)


static func spawn_silver(ctx: Node, position: Vector3, value: int) -> Pickup:
	if ctx == null or not ctx.is_inside_tree() or value <= 0:
		return null
	var p := Pickup.new()
	p.kind = Kind.SILVER
	p.amount = value
	return p._place(ctx, position)


## at 아래의 땅(바닥) 자리. 조금 위에서부터 아래로 길게 내려 찾는다(공중에서 쓰러진 새의 전리품도 땅에 놓인다).
## 아래에 아무것도 없으면(조금 땅속에 묻힌 자리) 조금 더 위에서 다시 찾고, 그래도 없으면 at 그대로.
## 위로 조금씩만(0.6m → 1.5m) 올려 시작하므로 낮은 천장(피라미드 미로, 높이 4m 넘음) 위로 올라가 놓이지 않는다.
static func ground_below(ctx: Node, at: Vector3, max_drop: float = 300.0) -> Vector3:
	if ctx == null or not ctx.is_inside_tree() or not (ctx is Node3D):
		return at
	var space := (ctx as Node3D).get_world_3d().direct_space_state
	for lift: float in [0.6, 1.5]:
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * lift, at + Vector3.DOWN * max_drop, CombatLayers.WORLD)
		q.hit_back_faces = false
		var hit := Pickup.floor_ray(space, q)
		if not hit.is_empty():
			return hit.position
	return at


## 바닥을 찾는 광선. 밀림 나무 밑동(높이 6m 원기둥)의 윗면은 바닥이 아니다: 닿으면 그 속에서부터 다시 내려
## 진짜 땅을 찾는다(나무 위에서 쓰러진 새의 전리품이 공중에 뜨던 버그).
static func floor_ray(space: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D) -> Dictionary:
	var hit := space.intersect_ray(q)
	for _i in 4:
		if hit.is_empty() or not (hit.collider is JungleScatter):
			return hit
		var shape := PhysicsServer3D.body_get_shape(hit.rid, int(hit.shape))
		if PhysicsServer3D.shape_get_type(shape) != PhysicsServer3D.SHAPE_CYLINDER:
			return hit
		var hp: Vector3 = hit.position
		if hp.y - 0.1 <= q.to.y:
			return {}
		q.from = Vector3(hp.x, hp.y - 0.1, hp.z)
		hit = space.intersect_ray(q)
	return hit


func _place(ctx: Node, position: Vector3) -> Pickup:
	var tree := ctx.get_tree()
	var root: Node = tree.current_scene if tree.current_scene else tree.root
	root.add_child(self)
	global_position = position
	_velocity = Vector3(randf_range(-1.5, 1.5), 3.5, randf_range(-1.5, 1.5))
	# 땅속(비탈 안)에 생겼으면 땅 위로 꺼내 둔다. 공중이면 아래로 떨어져 땅에 놓인다(_physics_process).
	var ground := Pickup.ground_below(self, position)
	if ground.y > position.y:
		global_position = ground + Vector3.UP * REST_LIFT
		_velocity = Vector3.ZERO
		_grounded = true
		_settle(_floor_normal())
	reset_physics_interpolation()
	return self


## 땅에 놓였는지(테스트용)
func is_grounded() -> bool:
	return _grounded


## 은화의 모양(테스트용, 은화가 아니면 -1): SilverLoot.Shape
func silver_shape() -> int:
	return _silver.shape if _silver else -1


## 재료의 형태군(테스트용, 재료가 아니면 -1): MaterialLoot.Form
func loot_form() -> int:
	return _view.form if _view and kind == Kind.MATERIAL else -1


## 탄약의 모양들(테스트용, 탄약이 아니면 빈 배열): SupplyLoot.Ammo
func ammo_shapes() -> Array[int]:
	var out: Array[int] = []
	if _view and kind == Kind.AMMO:
		out = _view.shapes
	return out


## 바닥에 놓인 모양(테스트용): 은화든 다른 전리품이든 모양 노드
func loot_model() -> Node3D:
	if _silver:
		return _silver.model
	return _view.model if _view else null


## 발밑 땅의 기울기(법선). 땅이 없으면 위.
func _floor_normal() -> Vector3:
	if not is_inside_tree():
		return Vector3.UP
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.6,
		CombatLayers.WORLD)
	var hit := Pickup.floor_ray(get_world_3d().direct_space_state, q)
	return hit.normal if not hit.is_empty() else Vector3.UP


## 땅에 놓였다: 모양을 땅의 기울기에 맞춰 눕힌다.
func _settle(normal: Vector3) -> void:
	_rest_normal = normal
	if _silver:
		_silver.rest_on(normal)
	if _view:
		_view.rest_on(normal)


func _ready() -> void:
	add_to_group(&"pickups")
	_mesh = Node3D.new()
	add_child(_mesh)
	if kind == Kind.SILVER:
		# 양에 따라 다른 모양(은화 한 닢 · 쌓은 은화 · 주머니 · 보물상자 · 회색 지폐 · 무지개 동전). 땅에 닿게 내려 둔다.
		_silver = SilverLoot.build(amount)
		_silver.position = Vector3.DOWN * REST_LIFT
		_mesh.add_child(_silver)
	elif kind == Kind.MATERIAL:
		# 형태군별 모양(털가죽 뭉치·비늘판·뿔·주머니·깃털·열매·돌·핵·두루마리·톱니·회로판·전지·블록·메달)에 재료 색
		_set_view(MaterialLoot.build(item_id, amount))
	elif kind == Kind.AMMO:
		_view_ammo = _current_ammo_types()
		_set_view(SupplyLoot.build_ammo(_view_ammo))
	else:
		_set_view(SupplyLoot.build_consumable(consumable_id))
	if _grounded:
		_settle(_floor_normal())


## 모양을 바꿔 단다(땅에 닿게 내려 두고, 놓인 땅의 기울기에 맞춘다).
func _set_view(v: LootMesh.View) -> void:
	if _view and is_instance_valid(_view):
		_view.queue_free()
	_view = v
	_view.position = Vector3.DOWN * REST_LIFT
	_mesh.add_child(_view)
	_view.rest_on(_rest_normal)


## 화면의 플레이어가 줍는다면 채워질 탄 종류(탄약 모양을 정한다)
func _current_ammo_types() -> Array[StringName]:
	var out: Array[StringName] = []
	if not is_inside_tree():
		return out
	var players := get_tree().get_nodes_in_group(&"player")
	var player := players[0] as Player if players.size() > 0 else null
	if player and player.weapons:
		out = _ammo_types(player)
	return out


func _physics_process(delta: float) -> void:
	_time += delta
	_life -= delta
	_blocked_notice_cooldown = maxf(0.0, _blocked_notice_cooldown - delta)
	if _life <= 0.0:
		queue_free()
		return
	var players := get_tree().get_nodes_in_group(&"player")
	var player: Player = players[0] if players.size() > 0 else null
	if kind == Kind.AMMO and _view:
		# 줍는 사람이 총을 바꾸면 바닥의 탄 모양도 그 탄으로 바뀐다(주우면 그 탄이 채워지므로).
		_ammo_check -= delta
		if _ammo_check <= 0.0:
			_ammo_check = 0.5
			var types := _current_ammo_types()
			if types != _view_ammo:
				_view_ammo = types
				_set_view(SupplyLoot.build_ammo(types))
	# 주인이 아닌 사람에게는 보이지 않는다(멀티플레이 대비).
	if _mesh:
		_mesh.visible = player == null or is_for(player)
	var to_player := Vector3.ZERO
	if player and player.alive:
		to_player = player.get_chest_position() - global_position
	if player and player.alive and to_player.length() < MAGNET_RADIUS and is_for(player) and _can_accept(player):
		if to_player.length() < COLLECT_RADIUS:
			_give(player)
			queue_free()
			return
		_velocity = to_player.normalized() * lerpf(9.0, 4.0, to_player.length() / MAGNET_RADIUS)
		_grounded = false
		global_position += _velocity * delta
		return
	if not _grounded:
		_velocity.y -= GRAVITY * delta
		var from := global_position
		var to := from + _velocity * delta
		var q := PhysicsRayQueryParameters3D.create(from, to + Vector3.DOWN * 0.15, CombatLayers.WORLD)
		var hit := Pickup.floor_ray(get_world_3d().direct_space_state, q)
		if not hit.is_empty() and _velocity.y <= 0.0:
			global_position = hit.position + Vector3.UP * REST_LIFT
			_grounded = true
			_velocity = Vector3.ZERO
			_settle(hit.normal)
		else:
			global_position = to
		if global_position.y < -50.0:
			queue_free()


func _can_accept(player: Player) -> bool:
	if kind == Kind.MATERIAL or kind == Kind.SILVER:
		# 재료 보관함에는 무게·개수 제한이 없다(기획서 §11.5).
		return true
	if kind == Kind.CONSUMABLE:
		var c := GameDB.consumable(consumable_id)
		return c != null and player.consumable_counts.get(consumable_id, 0) < c.max_carry
	for type in _ammo_types(player):
		if player.ammo.get_count(type) < player.ammo.get_max(type):
			return true
	return false


func _ammo_types(player: Player) -> Array[StringName]:
	var types: Array[StringName] = []
	for w in [player.weapons.primary, player.weapons.secondary]:
		if w and not w.uses_heat and not types.has(w.ammo_type):
			types.append(w.ammo_type)
	return types


func _give(player: Player) -> void:
	var parts: Array[String] = []
	if kind == Kind.MATERIAL:
		GameState.add_item(item_id, amount)
		parts.append("%s +%d" % [ItemDB.name_of(item_id), amount])
	elif kind == Kind.SILVER:
		# 모양이 무엇이든(주머니·보물상자·지폐·무지개 동전) 그 양이 모두 은화로 들어온다.
		GameState.add_silver(amount)
		parts.append(silver_notice(amount))
	elif kind == Kind.CONSUMABLE:
		var c := GameDB.consumable(consumable_id)
		if player.add_consumable(consumable_id, 1) > 0:
			parts.append("%s +1" % c.display_name)
	else:
		var supply := float(Settings.difficulty_params().supply_mult)
		for type in _ammo_types(player):
			var amount := int(ceil(AmmoInventory.TYPES[type].start * AMMO_FRACTION * supply))
			var added := player.ammo.add(type, amount)
			if added > 0:
				parts.append("%s +%d" % [AmmoInventory.type_name(type), added])
	if parts.is_empty():
		return
	Sfx.play(&"pickup", -4.0)
	GameEvents.notify(", ".join(parts), GameEvents.NoticeKind.PICKUP)


## 은화를 주웠다는 알림: "은화 +1,500"(금화 등으로 나눠 적지 않는다: 모두 은화로 들어온다)
static func silver_notice(amount: int) -> String:
	return "은화 +%s" % Money.grouped(amount)
