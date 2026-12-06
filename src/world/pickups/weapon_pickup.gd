class_name WeaponPickup
extends Interactable
## 바닥에 떨어진 무기 한 자루(몬스터가 떨어뜨린 무기, 플레이어가 가방에서 버린 무기).
## 주우면 가방(인벤토리, 30칸)에 들어간다. 지금 든 무기는 그대로이고, 가방에서 골라 바꿔 든다(공명 장치 → 가방).
## 가방이 가득 차면 줍지 못한다. 예외: 피의 단검은 들고 있거나 가방·창고에 있는 피의 단검과 합쳐져 쌍검이 된다.
## 등급 색 빛기둥·이름표로 한눈에 구분하고(등급 표는 ItemRarity, 위 등급은 반짝이거나 무지개로 돈다),
## 이름표 아래에 시장가치(화폐와 원)를 적는다. 바라보면 HUD가 지금 든 무기와 비교해 보여 준다.

var item: WeaponItem
## 보스가 처음 쓰러질 때 놓은 무기면 그 보스 id(주우면 보스 기록의 "아직 줍지 않음"을 지운다)
var boss_loot: StringName = &""
## 주인(쓰러뜨린 플레이어의 id, Pickup.loot_owner와 같다). 비어 있으면 누구나 줍는다.
var loot_owner: StringName = &""

var _model: Node3D
var _beam_mat: StandardMaterial3D
var _light: OmniLight3D
var _label: Label3D
## 시장가치 이름표(화폐 · 원)
var _value_label: Label3D
var _t: float = 0.0


## 무기를 바닥에 떨어뜨린다(지면을 찾아 내려놓는다).
static func drop(ctx: Node, weapon: WeaponItem, at: Vector3) -> WeaponPickup:
	if ctx == null or not ctx.is_inside_tree() or weapon == null:
		return null
	var tree := ctx.get_tree()
	var root: Node = tree.current_scene if tree.current_scene else tree.root
	var p := WeaponPickup.new()
	p.item = weapon
	p.name = "WeaponPickup_%d" % weapon.uid
	root.add_child(p)
	var space := (ctx as Node3D).get_world_3d().direct_space_state if ctx is Node3D else null
	var ground := at
	if space:
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 6.0, CombatLayers.WORLD)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			ground = hit.position
	p.global_position = ground
	p.rotation.y = randf() * TAU
	return p


func _build() -> void:
	if item == null:
		return
	var col := item.color()
	prompt = "줍기"
	# 무기를 옆으로 눕혀 바닥에 둔다.
	_model = ViewmodelFactory.build_world(item.base_id, item.rarity)
	_model.rotation = Vector3(0.0, 0.0, PI * 0.5) if item.is_gun() else Vector3(PI * 0.5, 0.0, 0.0)
	_model.position = Vector3(0, 0.07, 0)
	_add_internal(_model)
	# 등급 빛기둥: 등급이 높을수록 높고 굵고 밝다(ItemRarity 표).
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	var h := ItemRarity.beam_height(item.rarity)
	cm.top_radius = 0.02
	cm.bottom_radius = 0.1 + 0.12 * ItemRarity.level(item.rarity)
	cm.height = h
	cm.radial_segments = 10
	beam.mesh = cm
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.albedo_color = Color(col, _beam_alpha())
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = _beam_mat
	beam.position = Vector3(0, h * 0.5, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_internal(beam)
	_light = OmniLight3D.new()
	_light.light_color = col
	_light.light_energy = ItemRarity.glow(item.rarity)
	_light.omni_range = 2.2 + 2.4 * ItemRarity.level(item.rarity)
	_light.position = Vector3(0, 0.4, 0)
	_add_internal(_light)
	_add_trigger_box(Vector3(1.4, 1.3, 1.4), Vector3(0, 0.6, 0))
	_label = Label3D.new()
	_label.text = "%s\n[%s · %s]" % [item.display_name(), item.rarity_name(), item.class_label()]
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 40
	_label.pixel_size = 0.005
	_label.outline_size = 10
	_label.modulate = col.lightened(0.2)
	_label.position = Vector3(0, 0.75, 0)
	_add_internal(_label)
	var value := item.market_value()
	_value_label = Label3D.new()
	_value_label.text = "%s\n%s" % [Money.text(value), Money.market_text(value)]
	_value_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_value_label.font_size = 28
	_value_label.pixel_size = 0.004
	_value_label.outline_size = 8
	_value_label.modulate = Color(0.95, 0.9, 0.7)
	_value_label.position = Vector3(0, 0.46, 0)
	_add_internal(_value_label)


## 빛기둥의 기본 투명도(등급이 높을수록 진하다)
func _beam_alpha() -> float:
	return 0.22 + 0.2 * ItemRarity.level(item.rarity)


func get_prompt(_player: Node) -> String:
	if item == null:
		return "줍기"
	var src := GameState.blood_merge_source(item)
	match String(src.get("place", "")):
		"held":
			return "%s 줍기 — 들고 있는 피의 단검과 합쳐진다" % item.display_name()
		"bag":
			return "%s 줍기 — 가방의 피의 단검과 합쳐진다" % item.display_name()
		"warehouse":
			return "%s 줍기 — 창고에 맡긴 피의 단검과 합쳐진다" % item.display_name()
	return "%s 줍기 — 가방으로 (%d/%d)" % [item.display_name(), GameState.bag.size(), GameState.BAG_SIZE]


## 가방이 가득 차면 줍지 못한다(합쳐지는 피의 단검은 칸을 쓰지 않는다).
func get_block_reason(player: Node) -> String:
	if not Pickup.is_owned_by(loot_owner, player):
		return "다른 사람의 전리품입니다."
	if item and GameState.bag_full() and GameState.blood_merge_source(item).is_empty():
		return "가방이 가득 찼습니다 (%d/%d) — 공명 장치(Tab) → 가방에서 버리거나 퍼시 공방 창고에 맡기세요" % [
			GameState.bag.size(), GameState.BAG_SIZE]
	return ""


## 줍는다: 가방에 넣는다(지금 든 무기는 그대로). 피의 단검은 짝과 합쳐진다. 가방이 가득 차면 그대로 둔다.
func interact(player: Node) -> void:
	if item == null or not is_instance_valid(self) or is_queued_for_deletion():
		return
	if not Pickup.is_owned_by(loot_owner, player):
		return
	var twin := GameState.merge_blood_dagger(item)
	if twin:
		_clear_boss_loot()
		Sfx.play_ui(&"unlock")
		GameEvents.notify("피의 단검 두 자루가 합쳐져 %s [%s]이(가) 되었다." % [twin.display_name(), twin.rarity_name()],
			GameEvents.NoticeKind.PICKUP)
		_consume(player)
		return
	if not GameState.add_to_bag(item):
		GameEvents.notify(get_block_reason(player), GameEvents.NoticeKind.WARNING)
		return
	_clear_boss_loot()
	Sfx.play_ui(&"pickup")
	GameEvents.notify("%s [%s]을(를) 가방에 넣었다 (%d/%d) — Tab: 가방에서 바꿔 든다" % [item.display_name(), item.rarity_name(),
		GameState.bag.size(), GameState.BAG_SIZE], GameEvents.NoticeKind.PICKUP)
	_consume(player)


func _clear_boss_loot() -> void:
	if boss_loot != &"":
		GameState.set_boss_loot(boss_loot, false)


func _consume(player: Node) -> void:
	item = null
	collision_layer = 0
	queue_free()
	super.interact(player)


func _process(delta: float) -> void:
	_t += delta
	# 주인이 아닌 사람에게는 보이지 않고 판정도 없다(멀티플레이 대비. 지금은 늘 화면의 플레이어가 주인이다).
	var players := get_tree().get_nodes_in_group(&"player")
	var mine := players.is_empty() or Pickup.is_owned_by(loot_owner, players[0])
	if visible != mine:
		visible = mine
		collision_layer = CombatLayers.INTERACTABLE if mine else 0
	if _beam_mat and item:
		var a := _beam_alpha() * (0.8 + 0.2 * sin(_t * 2.5))
		if ItemRarity.fx_of(item.rarity) != ItemRarity.Fx.NONE:
			# 위 등급은 색이 움직인다(전설부터 숨 쉬듯, 울트라·슈퍼는 반짝, 개발자는 깜빡, 해커는 지직, meme는 무지개).
			var c := item.color_at(_t)
			_beam_mat.albedo_color = Color(c, a)
			if _light:
				_light.light_color = c
			if _label:
				_label.modulate = c.lightened(0.2)
		else:
			_beam_mat.albedo_color.a = a
	if _label:
		# 가까울 때만 이름표를 보인다(멀리서는 빛기둥으로 찾는다).
		var cam := get_viewport().get_camera_3d()
		_label.visible = cam != null and cam.global_position.distance_to(global_position) < 9.0
		if _value_label:
			_value_label.visible = _label.visible
