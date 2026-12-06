class_name PyramidDayNight
extends DayNight
## 대피라미드 안의 시간과 조명. 시계는 바깥과 똑같이 흐르지만(나가면 시각이 이어진다) 해·달·하늘은 보이지 않는다.
## 빛은 벽의 횃불과 화로가 맡고(PyramidWorld), 여기서는 아주 어두운 따뜻한 주변광과 먼지 낀 안개만 둔다.

const AMBIENT := Color(0.45, 0.35, 0.25)
const AMBIENT_ENERGY := 0.2
const FOG := Color(0.11, 0.08, 0.055)


func _ready() -> void:
	super._ready()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.008, 0.006, 0.004)
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.fog_sky_affect = 0.0
	_apply()


func _apply() -> void:
	super._apply()
	if environment == null or sun == null:
		return
	sun.visible = false
	sun.shadow_enabled = false
	moon.visible = false
	moon.shadow_enabled = false
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = AMBIENT
	environment.ambient_light_energy = AMBIENT_ENERGY * (0.8 if environment.sdfgi_enabled else 1.0)
	environment.fog_light_color = FOG
	environment.fog_density = 0.016 * (0.6 if environment.volumetric_fog_enabled else 1.0)
	environment.fog_height_density = 0.0
	if environment.volumetric_fog_enabled:
		environment.volumetric_fog_density = 0.012
		environment.volumetric_fog_albedo = Color(0.85, 0.72, 0.55)
		environment.volumetric_fog_anisotropy = 0.3
