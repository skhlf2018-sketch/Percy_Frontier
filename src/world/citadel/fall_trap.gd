class_name FallTrap
extends Node3D
## 꺼지는 바닥(사장님 결정: 땅처럼 보이다가 갑자기 꺼지는 바닥. 떨어지면 그 안에 갇혀 즉사).
## - 둘레 바닥과 똑같이 생긴 2.5m 바닥판이다(같은 재질·같은 모양·같은 높이, 닫혀 있을 때는 한 장짜리 판이라 가운데 이음도 없다).
##   단서는 하나뿐이다(사장님 결정): 판의 색이 둘레 바닥과 아주 미세하게 다르다(LOOK_TINT — 쇳빛이 아주 조금 따뜻하다).
##   깜빡임·붉은 빛·짙은 틈은 없다. 주의 깊게 봐야 겨우 보인다(둘레 판은 밝기만 조금씩 다르고, 함정 판은 빛깔이 다르다).
## - 플레이어가 밟으면(몬스터는 밟아도 꺼지지 않는다) 두 쪽 문이 아래로 벌어지며 꺼진다(소리).
##   발이 바닥 아래(FALL_LINE)로 내려가면 그 자리에서 문이 다시 닫혀 갇히고 곧바로 쓰러진다(기존 사망·부활 흐름).
##   구덩이는 깊고 벽으로 막혀 있어 나올 수 없다.
## - 떨어지지 않고 넘어갔으면 잠시 뒤 문이 닫히고 다시 함정이 된다. 쓰러진 사람이 구덩이에 있는 동안은 닫힌 문에
##   충돌을 켜지 않는다(겹친 몸이 위로 밀려 나오지 않게) — 부활해서 떠나면 켠다.
## - 열린 사이 몬스터가 구덩이에 떨어지면 보상 없이 사라진다.

signal triggered
signal caught(player: Player)

const SIZE := CitadelLayout.TILE
const SLAB := 0.4
## 발이 이 높이 아래로 내려가면 갇혀 즉사한다.
const FALL_LINE := -0.8
const OPEN_TIME := 0.18
const RESET_TIME := 2.0
## 함정 판의 색 = 둘레 바닥의 기본색 × 이 배율(채널마다). 밝기(휘도)는 거의 같고 빛깔만 아주 조금 따뜻하다
## (sRGB 0~1에서 채널마다 0.015 안쪽: 8비트로 1~4단계). 시간에 따라 바뀌지 않는다(깜빡임 없음).
const LOOK_TINT := Vector3(1.04, 0.985, 0.957)

var tile := Vector2i.ZERO
var armed: bool = true
## 꺼진 횟수·잡은 횟수(테스트용)
var trigger_count: int = 0
var catch_count: int = 0

var _lid: StaticBody3D
var _lid_shape: CollisionShape3D
var _halves: Array[Node3D] = []
## 닫혀 있을 때 보이는 한 장짜리 판(둘레 바닥판과 똑같은 모양). 꺼지는 순간 두 쪽 문으로 바뀐다.
var _slab: MeshInstance3D
var _trigger: Area3D
var _open: float = 0.0
var _want_open: bool = false
var _reset_timer: float = -1.0
var _victim: Player = null
## 이 판의 정점 색(테스트용: 둘레 바닥과 아주 미세하게 다르다)
var look_color := Color.WHITE


## 둘레 바닥의 기본색으로 함정 판의 색을 정한다(아주 미세하게 다르다, LOOK_TINT).
static func look_color_for(floor_color: Color) -> Color:
	return Color(floor_color.r * LOOK_TINT.x, floor_color.g * LOOK_TINT.y, floor_color.b * LOOK_TINT.z, 1.0)


## floor_color: 둘레 바닥판의 기본 정점 색(바닥 재질은 정점 색을 바탕색으로 쓴다). 함정 판은 이 색에서 아주 조금만 비켜 간다.
func setup(t: Vector2i, floor_mat: Material, floor_color: Color) -> void:
	tile = t
	name = "FallTrap_%d_%d" % [t.x, t.y]
	var c := CitadelLayout.tile_center(t)
	position = Vector3(c.x, 0.0, c.y)
	look_color = look_color_for(floor_color)
	_build(floor_mat, look_color)


func _build(floor_mat: Material, tile_color: Color) -> void:
	# 바닥판(충돌): 둘레 바닥과 같은 높이
	_lid = StaticBody3D.new()
	_lid.name = "Lid"
	_lid.collision_layer = CombatLayers.WORLD
	_lid.collision_mask = 0
	add_child(_lid)
	_lid_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(SIZE, SLAB, SIZE)
	_lid_shape.shape = bs
	_lid_shape.position = Vector3(0, -SLAB * 0.5, 0)
	_lid.add_child(_lid_shape)
	# 닫혀 있을 때의 판: 둘레 바닥판과 같은 방식(같은 크기·같은 모서리 깎기)으로 한 장을 만든다.
	var sb := MeshKit.Builder.new()
	sb.tangents = true
	sb.grain = false
	sb.default_bevel = 0.03
	sb.box(Vector3(0, -SLAB * 0.5, 0), Vector3(SIZE - 0.02, SLAB, SIZE - 0.02), tile_color)
	_slab = MeshInstance3D.new()
	_slab.name = "Slab"
	_slab.mesh = sb.commit()
	_slab.material_override = floor_mat
	add_child(_slab)
	# 두 쪽 문(바깥 가장자리에 경첩): 꺼질 때만 보인다.
	for s: float in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(s * SIZE * 0.5, 0, 0)
		add_child(hinge)
		# 둘레 바닥판과 같은 방식(같은 모서리 깎기·같은 정점 색)으로 만든다.
		var hb := MeshKit.Builder.new()
		hb.tangents = true
		hb.grain = false
		hb.default_bevel = 0.03
		hb.box(Vector3.ZERO, Vector3(SIZE * 0.5 - 0.02, SLAB, SIZE - 0.04), tile_color)
		var mi := MeshInstance3D.new()
		mi.mesh = hb.commit()
		mi.material_override = floor_mat
		mi.position = Vector3(-s * SIZE * 0.25, -SLAB * 0.5, 0)
		hinge.add_child(mi)
		hinge.visible = false
		_halves.append(hinge)
	# 밟음 판정(플레이어만)
	_trigger = Area3D.new()
	_trigger.name = "Trigger"
	_trigger.collision_layer = 0
	_trigger.collision_mask = CombatLayers.PLAYER
	_trigger.monitorable = false
	var ts := CollisionShape3D.new()
	var tb := BoxShape3D.new()
	tb.size = Vector3(SIZE - 0.5, 0.8, SIZE - 0.5)
	ts.shape = tb
	ts.position = Vector3(0, 0.4, 0)
	_trigger.add_child(ts)
	add_child(_trigger)
	_trigger.body_entered.connect(_on_body_entered)
	_build_pit()


## 구덩이: 네 벽(나올 수 없다)과 바닥의 가시
func _build_pit() -> void:
	var body := StaticBody3D.new()
	body.name = "PitWalls"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var d := CitadelLayout.PIT_DEPTH
	var h := SIZE * 0.5
	for i in 4:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var along_x := i < 2
		bs.size = Vector3(SIZE + 0.6, d, 0.3) if along_x else Vector3(0.3, d, SIZE + 0.6)
		cs.shape = bs
		var sgn := -1.0 if i % 2 == 0 else 1.0
		cs.position = Vector3(0, -SLAB - d * 0.5, sgn * (h + 0.15)) if along_x else Vector3(sgn * (h + 0.15), -SLAB - d * 0.5, 0)
		body.add_child(cs)
	var floor_cs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(SIZE, 0.4, SIZE)
	floor_cs.shape = fb
	floor_cs.position = Vector3(0, -SLAB - d - 0.2, 0)
	body.add_child(floor_cs)
	var b := MeshKit.Builder.new()
	b.grain = false
	var wall := Color(0.08, 0.08, 0.09)
	for i in 4:
		var along_x := i < 2
		var sgn := -1.0 if i % 2 == 0 else 1.0
		var size := Vector3(SIZE, d, 0.1) if along_x else Vector3(0.1, d, SIZE)
		var at := Vector3(0, -SLAB - d * 0.5, sgn * h) if along_x else Vector3(sgn * h, -SLAB - d * 0.5, 0)
		b.box(at, size, wall)
	var spike := Color(0.35, 0.33, 0.32)
	for z in 4:
		for x in 4:
			var p := Vector3(-h + 0.3 + x * 0.63, -SLAB - d, -h + 0.3 + z * 0.63)
			b.frustum(p, p + Vector3.UP * 0.9, 0.12, 0.0, 6, spike)
	var mi := MeshInstance3D.new()
	mi.name = "Pit"
	mi.mesh = b.commit()
	mi.material_override = CityKit.metal_material()
	add_child(mi)


func is_open() -> bool:
	return _want_open


## 지금 보이는 판이 닫힌 한 장짜리 판인지(꺼지는 동안·열려 있는 동안은 두 쪽 문이 보인다)
func shows_closed_slab() -> bool:
	return _slab != null and _slab.visible


func _on_body_entered(b: Node3D) -> void:
	if not armed or not (b is Player):
		return
	var p := b as Player
	if p.alive:
		collapse(p)


## 꺼진다: 충돌이 사라지고 두 쪽 문이 아래로 벌어진다.
func collapse(_p: Player = null) -> void:
	if not armed:
		return
	armed = false
	_want_open = true
	trigger_count += 1
	_lid_shape.set_deferred(&"disabled", true)
	_reset_timer = RESET_TIME
	Sfx.play_at(&"wall_crash", global_position, 2.0, 1.4)
	Sfx.play_at(&"anvil_strike", global_position, -2.0, 0.6)
	triggered.emit()


func _physics_process(delta: float) -> void:
	_open = move_toward(_open, 1.0 if _want_open else 0.0, delta / OPEN_TIME)
	# 닫혀 있으면 한 장짜리 판, 움직이는 동안은 두 쪽 문(가운데 이음이 닫힌 판에서는 보이지 않게)
	var closed := not _want_open and _open <= 0.0
	if _slab.visible != closed:
		_slab.visible = closed
		for h in _halves:
			h.visible = not closed
	for i in _halves.size():
		var s := -1.0 if i == 0 else 1.0
		_halves[i].rotation.z = s * -_open * 1.45
	if _want_open:
		_check_fall()
		_reset_timer -= delta
		if _reset_timer <= 0.0 and _victim == null:
			_close(true)
	elif not armed and _victim != null:
		# 갇힌 사람이 부활해 떠나면 다시 함정이 된다.
		if not _victim_in_pit():
			_victim = null
			_close(true)


## 구덩이에 떨어진 것: 플레이어는 갇혀 즉사, 몬스터는 보상 없이 사라진다.
func _check_fall() -> void:
	var players := get_tree().get_nodes_in_group(&"player")
	for n in players:
		var p := n as Player
		if p and p.alive and _in_pit(p.global_position):
			_catch(p)
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var en := e as Enemy
		if en and not en.flying and en.is_alive() and _in_pit(en.global_position) and not en.is_queued_for_deletion():
			en.queue_free()


func _in_pit(at: Vector3) -> bool:
	var local := at - global_position
	return local.y < FALL_LINE and absf(local.x) < SIZE * 0.5 + 0.2 and absf(local.z) < SIZE * 0.5 + 0.2


func _victim_in_pit() -> bool:
	if _victim == null or not is_instance_valid(_victim):
		return false
	var local := _victim.global_position - global_position
	return local.y < 0.5 and absf(local.x) < SIZE * 0.5 + 0.3 and absf(local.z) < SIZE * 0.5 + 0.3


## 갇혀 즉사: 위의 문이 닫히고(충돌은 갇힌 사람이 떠난 뒤에 켠다) 곧바로 쓰러진다.
func _catch(p: Player) -> void:
	_victim = p
	_want_open = false
	catch_count += 1
	Sfx.play_at(&"wall_crash", global_position, 4.0, 0.8)
	GameEvents.notify("꺼지는 바닥! 구덩이에 갇혀 버렸다…", GameEvents.NoticeKind.WARNING)
	p.stats.take_damage(p.stats.hp + p.stats.shield + 99999.0)
	caught.emit(p)


func _close(rearm: bool) -> void:
	_want_open = false
	if _victim_in_pit():
		return
	_lid_shape.set_deferred(&"disabled", false)
	if rearm:
		armed = true


## 휴식·싸움 초기화 때 다시 함정으로 되돌린다(구덩이에 아무도 없을 때).
func rearm() -> void:
	if _victim_in_pit():
		return
	_victim = null
	_close(true)
