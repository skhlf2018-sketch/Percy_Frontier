class_name JungleDayNight
extends DayNight
## 베르데온 밀림의 시간과 조명: 퍼시 외곽권과 같은 시계(실제 20분이 하루)에 밀림 빛깔을 입힌다(세디아의 하늘 셰이더를 쓴다).
## - 낮: 하늘은 습기로 옅게 바래고 지평선은 하얀 물안개, 뭉게구름이 많다. 햇빛은 따뜻하지만 습한 공기에 부드럽게 퍼진다.
## - 수관 아래(local_shade): 빛이 줄고 초록빛 안개가 낀다. 늪은 더 짙다.
## - 해 질 녘: 주황 노을이 물안개에 번진다. 밤: 짙푸른 하늘과 별, 초록빛이 도는 어둠.

const JUNGLE_SKY := preload("res://assets/shaders/desert_sky.gdshader")


func _ready() -> void:
	super._ready()
	sky_material.shader = JUNGLE_SKY
	environment.adjustment_enabled = true
	_apply()


func _apply() -> void:
	super._apply()
	if sky_material == null or environment == null:
		return
	var day := daylight()
	var night := 1.0 - day
	var sh := sin(_sun_phase())
	var dusk := clampf(1.0 - absf(sh) * 4.0, 0.0, 1.0) * clampf(sh * 3.0 + 1.0, 0.0, 1.0)
	var shade := clampf(local_shade, 0.0, 1.0)
	var top := Color(0.22, 0.42, 0.72).lerp(Color(0.012, 0.03, 0.06), night).lerp(Color(0.16, 0.22, 0.42), dusk * 0.4)
	var mid := Color(0.56, 0.7, 0.8).lerp(Color(0.03, 0.06, 0.09), night).lerp(Color(0.86, 0.6, 0.46), dusk * 0.5)
	var horizon := Color(0.82, 0.88, 0.84).lerp(Color(0.06, 0.09, 0.1), night).lerp(Color(1.0, 0.6, 0.38), dusk * 0.7)
	sky_material.set_shader_parameter("top_color", top)
	sky_material.set_shader_parameter("mid_color", mid)
	sky_material.set_shader_parameter("horizon_color", horizon)
	sky_material.set_shader_parameter("ground_color", Color(0.12, 0.18, 0.1).lerp(Color(0.02, 0.03, 0.03), night))
	sky_material.set_shader_parameter("glow_amount", dusk)
	sky_material.set_shader_parameter("dust", lerpf(0.55, 0.3, night))
	sky_material.set_shader_parameter("dust_color", Color(0.86, 0.92, 0.88).lerp(Color(0.08, 0.11, 0.12), night)
		.lerp(Color(1.0, 0.66, 0.42), dusk * 0.5))
	sky_material.set_shader_parameter("star_amount", clampf(night * 1.4 - 0.35, 0.0, 1.0))
	sky_material.set_shader_parameter("cloud_coverage", 0.5)
	sky_material.set_shader_parameter("cloud_color", Color(1.0, 1.0, 0.98).lerp(Color(0.1, 0.12, 0.15), night)
		.lerp(Color(1.0, 0.66, 0.46), dusk * 0.6))
	# 햇빛: 습한 공기에 조금 누그러진 따뜻한 빛. 수관 아래에서는 더 줄어든다.
	var warm := clampf(1.0 - sh * 2.0, 0.0, 1.0)
	sun.light_color = Color(1.0, 0.95, 0.84).lerp(Color(1.0, 0.6, 0.34), warm)
	sun.light_energy *= 1.05 * (1.0 - shade * 0.3)
	moon.light_color = Color(0.58, 0.72, 0.9)
	# 주변광: 잎에 걸러진 초록빛이 섞인다.
	environment.ambient_light_color = Color(0.56, 0.66, 0.56).lerp(Color(0.14, 0.2, 0.24), night).lerp(Color(0.85, 0.6, 0.5), dusk * 0.3)
	# 습한 공기: 물안개빛 거리 안개, 수관 아래와 늪은 초록빛으로 짙다.
	var fog := horizon.lerp(Color(0.6, 0.7, 0.62), day * 0.4).lerp(Color(0.16, 0.24, 0.16), shade * 0.6 * day)
	environment.fog_light_color = fog
	environment.fog_sun_scatter = 0.12 * day + 0.2 * dusk
	environment.fog_aerial_perspective = 0.4
	var vol := environment.volumetric_fog_enabled
	environment.fog_density = (lerpf(0.0034, 0.0062, night) + shade * 0.006 + dusk * 0.0008) * (0.6 if vol else 1.0)
	environment.fog_height = 2.5
	environment.fog_height_density = 0.02 + shade * 0.04
	if vol:
		environment.volumetric_fog_density = lerpf(0.006, 0.01, night) + shade * 0.012 + dusk * 0.004
		environment.volumetric_fog_albedo = Color(0.82, 0.9, 0.84).lerp(Color(0.4, 0.5, 0.5), night)
		environment.volumetric_fog_anisotropy = 0.55
	environment.adjustment_contrast = lerpf(1.0, 1.04, day)
	environment.adjustment_saturation = lerpf(0.95, 1.1, day)
