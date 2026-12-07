class_name ParegoDayNight
extends DayNight
## 파레고의 시간과 조명: 퍼시 외곽권과 같은 시계(실제 20분이 하루)에 장난감 세상의 맑은 빛깔을 입힌다.
## - 낮: 티 없이 맑고 짙은 파란 하늘과 뭉게구름, 또렷한 햇빛(플라스틱 블록이 반들반들 빛난다). 안개는 아주 옅다.
## - 해 질 녘: 분홍·주황 노을. 밤: 짙은 남색 하늘에 별이 많고, 마을 등불 블록이 켜진다.
## night_amount()는 마을 등불 밝기에 쓴다(ParegoVillage).


func _ready() -> void:
	super._ready()
	environment.adjustment_enabled = true
	_apply()


## 밤의 정도(0 낮 .. 1 밤)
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
	# 하늘: 낮에는 더 짙고 맑은 파랑, 지평선은 하얗게 맑다.
	var top := Color(0.16, 0.4, 0.9).lerp(Color(0.02, 0.035, 0.11), night)
	var horizon := Color(0.72, 0.86, 0.98).lerp(Color(0.07, 0.1, 0.22), night).lerp(Color(1.0, 0.6, 0.55), dusk * 0.6)
	sky_material.set_shader_parameter("top_color", top)
	sky_material.set_shader_parameter("horizon_color", horizon)
	sky_material.set_shader_parameter("ground_color", horizon.darkened(0.5))
	sky_material.set_shader_parameter("star_amount", clampf(night * 1.5 - 0.3, 0.0, 1.0))
	sky_material.set_shader_parameter("cloud_color", Color(1.0, 1.0, 1.0).lerp(Color(0.12, 0.14, 0.22), night)
		.lerp(Color(1.0, 0.72, 0.68), dusk * 0.5))
	# 햇빛은 또렷하게, 주변광은 맑고 밝게(장난감 세상은 그늘도 산뜻하다)
	sun.light_energy *= 1.08
	environment.ambient_light_color = Color(0.68, 0.74, 0.86).lerp(Color(0.24, 0.3, 0.52), night).lerp(Color(0.9, 0.66, 0.62), dusk * 0.3)
	environment.ambient_light_energy *= 1.05
	environment.fog_light_color = horizon
	var vol := environment.volumetric_fog_enabled
	environment.fog_density = lerpf(0.0012, 0.0035, night) * (0.6 if vol else 1.0)
	environment.fog_height_density = 0.0
	if vol:
		environment.volumetric_fog_density = lerpf(0.0015, 0.006, night)
		environment.volumetric_fog_albedo = Color(0.9, 0.93, 1.0)
	environment.adjustment_saturation = lerpf(1.08, 1.16, day)
	environment.adjustment_contrast = 1.03
