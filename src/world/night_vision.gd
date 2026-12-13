class_name NightVision
extends Node
## 공명 장치의 야간투시 화면(사장님 결정: "밤 정글, 도시 야간투시 효과 부여").
## 밤의 써디 정글·포르스 시티에서 저절로 켜지고 낮이 되면 꺼진다(켜고 끄는 규칙은 NightVisionRule).
## 화면 전체를 덮는 사각형 하나(night_vision.gdshader)로 어두운 곳을 초록빛으로 증폭한다: 화면 복사 한 번, 그래픽 품질과 상관없이 같다.
## 빛기둥·이름표·HUD는 효과 뒤에 그려지므로 등급 색과 전조 표시(노란 ◇, 빨간 ▲)가 그대로 보인다.
## Game이 지역 장면과 따로 들고 있어(일반 Node라 지역을 옮길 때 치워지지 않는다) 지역을 옮겨도 이어진다.

## 켜졌다(true) / 꺼졌다(false). 부드럽게 바뀌기 시작할 때 한 번 알린다.
signal switched(on: bool)

const SHADER := preload("res://assets/shaders/night_vision.gdshader")

## 0..1 지금 세기(켜고 끌 때 FADE_TIME초에 걸쳐 바뀐다)
var amount: float = 0.0
## 지금 켜져 있어야 하는지(목표)
var active: bool = false
## 저격 조준경 야간투시의 세기(0..1, Game이 조준경을 들여다보는 정도로 매 프레임 넣는다).
## 화면 전체 야간투시와 겹치면 둘 가운데 큰 값 하나만 쓴다(초록이 두 번 먹지 않게). 조준경 바깥은 조준경 화면이 검게 가린다.
var scope_amount: float = 0.0

var quad: MeshInstance3D
var _mat: ShaderMaterial


func _init() -> void:
	name = "NightVision"
	quad = MeshInstance3D.new()
	quad.name = "NightVisionQuad"
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	quad.mesh = qm
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	# 반투명 물체 가운데 가장 먼저 그린다: 빛기둥·이름표는 이 뒤에 본래 색으로 그려진다.
	_mat.render_priority = Material.RENDER_PRIORITY_MIN
	quad.material_override = _mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# 화면 전체를 덮으므로 절두체 판정에서 빠지지 않게 한다.
	quad.extra_cull_margin = 16384.0
	quad.ignore_occlusion_culling = true
	quad.visible = false
	add_child(quad)


## 지역과 시각을 보고 목표를 정하고 세기를 delta초만큼 옮긴다. 켜짐·꺼짐이 바뀌면 switched를 보낸다.
func update(region: RegionWorld, delta: float) -> void:
	_set_active(_want(region))
	amount = NightVisionRule.step(amount, active, delta)
	_apply()


## 부드럽게 바꾸지 않고 곧바로 맞춘다(지역을 옮긴 뒤, 저장을 불러온 뒤). 새로 켜졌으면 switched(true)를 알린다.
## 지역을 떠나 꺼질 때는 알리지 않는다(도착 알림만 뜬다).
func snap(region: RegionWorld) -> void:
	var want := _want(region)
	var was := active
	active = want
	amount = 1.0 if want else 0.0
	_apply()
	if want and not was:
		switched.emit(true)


func is_on() -> bool:
	return amount > 0.001


func _want(region: RegionWorld) -> bool:
	if region == null or not is_instance_valid(region) or region.day_night == null:
		return false
	return NightVisionRule.wanted(region.region_id(), region.day_night.hour, bool(Settings.get_value(&"night_vision_auto")))


func _set_active(want: bool) -> void:
	if want == active:
		return
	active = want
	switched.emit(want)


func _apply() -> void:
	var eff := maxf(amount, clampf(scope_amount, 0.0, 1.0))
	var on := eff > 0.001
	# 물(water.gdshader)은 야간투시 사각형보다 뒤에 그려지므로 이 값을 읽고 스스로 비쳐 보이게 한다.
	RenderingServer.global_shader_parameter_set(&"night_vision_amount", smoothstep(0.0, 1.0, eff))
	quad.visible = on
	if on:
		# 켜질 때 살짝 늦게 밝아지게(눈부심 없이) 부드러운 곡선을 쓴다.
		_mat.set_shader_parameter(&"amount", smoothstep(0.0, 1.0, eff))
