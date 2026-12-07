class_name CityDayNight
extends DayNight
## 포르스 시티의 시간과 조명: 퍼시 외곽권과 같은 시계(실제 20분이 하루)에 미래도시 빛깔을 입힌다(세디아의 하늘 셰이더를 쓴다).
## - 낮: 옅은 스모그에 바랜 푸른 하늘, 지평선은 잿빛 안개. 고층 건물이 그늘을 길게 드리운다.
## - 해 질 녘: 분홍·보라 노을이 스모그에 번진다.
## - 밤: 짙은 남색 하늘에 별은 적고, 지평선은 도시 불빛에 분홍·주황으로 물든다(빛 공해). 네온과 창불이 거리를 밝힌다.
## night_amount()는 건물 창불·네온 밝기에 쓴다(CityDecor).

const CITY_SKY := preload("res://assets/shaders/desert_sky.gdshader")


func _ready() -> void:
	super._ready()
	sky_material.shader = CITY_SKY
	environment.adjustment_enabled = true
	_apply()


## 밤의 정도(0 낮 .. 1 밤): 창불과 네온을 켠다.
func night_amount() -> float:
	return clampf(1.0 - daylight() * 1.6, 0.0, 1.0)


func _apply() -> void:
	super._apply()
	if sky_material == null or environment == null:
		return
	var day := daylight()
	var night := 1.0 - day
	var sh := sin(_sun_phase())
	var dusk := clampf(1.0 - absf(sh) * 4.0, 0.0, 1.0) * clampf(sh * 3.0 + 1.0, 0.0, 1.0)
	var top := Color(0.3, 0.46, 0.7).lerp(Color(0.02, 0.025, 0.07), night).lerp(Color(0.25, 0.18, 0.45), dusk * 0.5)
	var mid := Color(0.6, 0.68, 0.76).lerp(Color(0.06, 0.05, 0.12), night).lerp(Color(0.85, 0.45, 0.6), dusk * 0.5)
	# 지평선: 낮은 스모그 잿빛, 밤은 도시 불빛에 분홍·주황으로 물든다.
	var horizon := Color(0.78, 0.8, 0.82).lerp(Color(0.36, 0.16, 0.28), night).lerp(Color(1.0, 0.5, 0.45), dusk * 0.7)
	sky_material.set_shader_parameter("top_color", top)
	sky_material.set_shader_parameter("mid_color", mid)
	sky_material.set_shader_parameter("horizon_color", horizon)
	sky_material.set_shader_parameter("ground_color", Color(0.2, 0.2, 0.22).lerp(Color(0.05, 0.03, 0.06), night))
	sky_material.set_shader_parameter("glow_amount", dusk)
	sky_material.set_shader_parameter("dust", lerpf(0.45, 0.55, night))
	sky_material.set_shader_parameter("dust_color", Color(0.75, 0.77, 0.8).lerp(Color(0.4, 0.18, 0.32), night)
		.lerp(Color(1.0, 0.55, 0.55), dusk * 0.5))
	sky_material.set_shader_parameter("star_amount", clampf(night * 0.8 - 0.35, 0.0, 1.0))
	sky_material.set_shader_parameter("cloud_coverage", 0.35)
	sky_material.set_shader_parameter("cloud_color", Color(0.92, 0.93, 0.95).lerp(Color(0.22, 0.12, 0.22), night)
		.lerp(Color(1.0, 0.6, 0.65), dusk * 0.6))
	var warm := clampf(1.0 - sh * 2.0, 0.0, 1.0)
	sun.light_color = Color(1.0, 0.96, 0.9).lerp(Color(1.0, 0.55, 0.45), warm)
	sun.light_energy *= 0.95
	moon.light_color = Color(0.6, 0.62, 0.9)
	# 주변광: 낮은 하얀 스모그빛, 밤은 네온이 번진 보랏빛
	environment.ambient_light_color = Color(0.6, 0.64, 0.7).lerp(Color(0.36, 0.3, 0.52), night).lerp(Color(0.85, 0.55, 0.65), dusk * 0.3)
	var fog := horizon.lerp(Color(0.66, 0.7, 0.74), day * 0.5)
	environment.fog_light_color = fog
	environment.fog_sun_scatter = 0.08 * day + 0.2 * dusk
	environment.fog_aerial_perspective = 0.5
	var vol := environment.volumetric_fog_enabled
	environment.fog_density = (lerpf(0.0026, 0.0042, night) + dusk * 0.0006) * (0.6 if vol else 1.0)
	environment.fog_height = 6.0
	environment.fog_height_density = 0.01
	if vol:
		environment.volumetric_fog_density = lerpf(0.004, 0.009, night)
		environment.volumetric_fog_albedo = Color(0.8, 0.82, 0.86).lerp(Color(0.6, 0.45, 0.7), night)
		environment.volumetric_fog_anisotropy = 0.5
	environment.adjustment_contrast = lerpf(1.04, 1.02, day)
	environment.adjustment_saturation = lerpf(1.12, 0.98, day)
