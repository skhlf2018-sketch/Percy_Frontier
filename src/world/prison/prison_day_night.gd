class_name PrisonDayNight
extends DayNight
## 감옥(7지역) 안의 시간과 조명. 시계는 바깥과 똑같이 흐르지만(나가면 시각이 이어진다) 감옥은 늘 어둑하다:
## 안은 천장 등과 교도관의 손전등이 비추고, 마당은 흐린 달빛과 탐조등뿐이다(본부장 기본값: 밤낮이 거의 같다,
## 야간투시 없음 — 어둠이 무서움을 만든다). 그래도 아무것도 안 보일 만큼 어둡지는 않게 차가운 주변광을 둔다.

const AMBIENT := Color(0.42, 0.47, 0.6)
const AMBIENT_ENERGY := 0.5
const FOG := Color(0.04, 0.045, 0.06)
const MOON := Color(0.55, 0.62, 0.85)


func _ready() -> void:
	super._ready()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.012, 0.014, 0.022)
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.fog_sky_affect = 0.0
	_apply()


func _apply() -> void:
	super._apply()
	if environment == null or sun == null:
		return
	# 해는 쓰지 않고, 달빛 하나만 마당에 비스듬히 든다(시각과 상관없이 흐린 밤처럼).
	sun.visible = false
	sun.shadow_enabled = false
	moon.visible = true
	# 실내(천장 밑)에 달빛이 새지 않게 그림자를 늘 켠다.
	moon.shadow_enabled = true
	moon.light_color = MOON
	moon.light_energy = 0.55
	moon.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(28.0), 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = AMBIENT
	environment.ambient_light_energy = AMBIENT_ENERGY * (0.8 if environment.sdfgi_enabled else 1.0)
	environment.fog_light_color = FOG
	environment.fog_density = 0.02 * (0.6 if environment.volumetric_fog_enabled else 1.0)
	environment.fog_height_density = 0.0
	if environment.volumetric_fog_enabled:
		environment.volumetric_fog_density = 0.012
		environment.volumetric_fog_albedo = Color(0.6, 0.64, 0.75)
		environment.volumetric_fog_anisotropy = 0.4
