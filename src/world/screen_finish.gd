class_name ScreenFinish
extends CanvasLayer
## 화면 마무리(카메라 렌즈 느낌): 가장자리가 아주 조금 어두워지는 비네트와 아주 약한 필름 그레인.
## 3D 화면 바로 위·HUD 아래에 곱하기로 한 장 덮는다(화면을 다시 읽지 않아 가볍다).
##  낮음: 끔 / 보통: 비네트 / 높음 이상: 비네트 + 그레인
## 지역 분위기(세비의 어둠 등)는 vignette 값으로 조금 더 짙게 할 수 있다.

const SHADER := preload("res://assets/shaders/screen_finish.gdshader")

var rect: ColorRect
var material: ShaderMaterial
## 비네트 세기(0 = 없음). 지역이 바꿀 수 있다.
var vignette: float = 0.2:
	set(v):
		vignette = v
		_apply()


func _ready() -> void:
	name = "ScreenFinish"
	# 3D 위, HUD(1층)와 메뉴 아래
	layer = -5
	rect = ColorRect.new()
	rect.name = "Finish"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	material = ShaderMaterial.new()
	material.shader = SHADER
	rect.material = material
	add_child(rect)
	_apply()
	Settings.changed.connect(func(key: StringName) -> void:
		if key == &"graphics_quality":
			_apply())


func _apply() -> void:
	if material == null:
		return
	var q := RenderQuality.level()
	visible = q >= Settings.Quality.MEDIUM and vignette > 0.0
	material.set_shader_parameter("vignette", vignette)
	material.set_shader_parameter("grain", 0.022 if q >= Settings.Quality.HIGH else 0.0)
