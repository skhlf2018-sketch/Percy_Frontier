class_name HeatHaze
extends MeshInstance3D
## 세디아 한낮의 열기 아지랑이(heat_haze.gdshader). 화면 전체를 덮는 사각형 하나로, 먼 지평선 근처만 일렁인다.
## 그래픽 품질 "보통" 이상에서만 켜진다(화면 복사 한 번이 든다). 세기는 DesertDayNight가 해 높이로 정한다.

const SHADER := preload("res://assets/shaders/heat_haze.gdshader")

var _mat: ShaderMaterial


func _init() -> void:
	name = "HeatHaze"
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	mesh = qm
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = Material.RENDER_PRIORITY_MIN
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# 화면 전체를 덮으므로 절두체 판정에서 빠지지 않게 한다.
	extra_cull_margin = 16384.0
	ignore_occlusion_culling = true
	visible = false


## 0..1. 0이면 그리지 않는다.
func set_strength(s: float) -> void:
	var on := s > 0.01 and RenderQuality.level() >= Settings.Quality.MEDIUM
	visible = on
	if on:
		_mat.set_shader_parameter(&"strength", s)
