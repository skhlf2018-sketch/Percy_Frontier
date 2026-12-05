class_name DesertDayNight
extends DayNight
## 세디아의 시간과 조명: 퍼시 외곽권과 같은 시계(실제 20분이 하루)에 사막 빛깔을 입힌다.
## 낮은 하늘이 짙고 햇빛이 강하며 지평선은 모래 먼지로 뿌옇다. 해 질 녘은 붉고, 밤은 맑고 별이 많다.


func _apply() -> void:
	super._apply()
	if sky_material == null or environment == null:
		return
	var day := daylight()
	var night := 1.0 - day
	var sh := sin(_sun_phase())
	var dusk := clampf(1.0 - absf(sh) * 4.0, 0.0, 1.0) * clampf(sh * 3.0 + 1.0, 0.0, 1.0)
	var top := Color(0.18, 0.42, 0.86).lerp(Color(0.02, 0.035, 0.1), night)
	var horizon := Color(0.93, 0.82, 0.66).lerp(Color(0.1, 0.1, 0.16), night)
	horizon = horizon.lerp(Color(1.0, 0.55, 0.3), dusk * 0.65)
	sky_material.set_shader_parameter("top_color", top)
	sky_material.set_shader_parameter("horizon_color", horizon)
	sky_material.set_shader_parameter("ground_color", horizon.darkened(0.5))
	sky_material.set_shader_parameter("star_amount", clampf(night * 1.5 - 0.3, 0.0, 1.0))
	sky_material.set_shader_parameter("cloud_color", Color(1.0, 0.97, 0.92).lerp(Color(0.1, 0.12, 0.18), night)
		.lerp(Color(1.0, 0.6, 0.4), dusk * 0.6))
	# 햇빛: 더 세고 따뜻하다.
	sun.light_energy *= 1.18
	sun.light_color = sun.light_color.lerp(Color(1.0, 0.9, 0.74), 0.35)
	# 주변광은 모래가 되비추는 따뜻한 빛
	environment.ambient_light_color = Color(0.72, 0.64, 0.56).lerp(Color(0.24, 0.28, 0.44), night).lerp(Color(0.9, 0.55, 0.42), dusk * 0.3)
	# 먼지 낀 지평선: 거리 안개를 모래빛으로
	environment.fog_light_color = horizon.lerp(Color(0.85, 0.72, 0.55), day * 0.4)
	environment.fog_density = lerpf(0.0032, 0.004, night) * (0.6 if environment.volumetric_fog_enabled else 1.0)
	environment.fog_height_density = 0.0
	if environment.volumetric_fog_enabled:
		environment.volumetric_fog_density = lerpf(0.003, 0.006, night) + dusk * 0.004
		environment.volumetric_fog_albedo = Color(0.92, 0.82, 0.66).lerp(Color(0.5, 0.55, 0.7), night)
