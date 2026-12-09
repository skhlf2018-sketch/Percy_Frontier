class_name SikDayNight
extends DayNight
## 식시티의 시간과 조명: 퍼시 외곽권과 같은 시계(실제 20분이 하루)에 아주 먼 옛날 초원의 빛깔을 입힌다.
## - 낮: 옅은 먼지가 낀 따뜻한 하늘, 누런 햇빛, 마른 풀빛이 돋보이게 채도를 조금 낮춘다(오래된 사진 같은 느낌).
## - 해 질 녘: 짙은 주황 노을. 밤: 푸르스름한 달빛과 별, 마을·싸움터의 모닥불이 밝아진다.
## night_amount()는 모닥불 밝기에 쓴다(SikVillage).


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
	var top := Color(0.24, 0.42, 0.72).lerp(Color(0.02, 0.035, 0.09), night)
	var horizon := Color(0.8, 0.8, 0.74).lerp(Color(0.07, 0.09, 0.16), night).lerp(Color(1.0, 0.5, 0.25), dusk * 0.7)
	sky_material.set_shader_parameter("top_color", top)
	sky_material.set_shader_parameter("horizon_color", horizon)
	sky_material.set_shader_parameter("ground_color", horizon.darkened(0.55))
	sky_material.set_shader_parameter("star_amount", clampf(night * 1.5 - 0.3, 0.0, 1.0))
	sun.light_color = sun.light_color.lerp(Color(1.0, 0.86, 0.66), 0.4 * day)
	environment.ambient_light_color = Color(0.72, 0.68, 0.58).lerp(Color(0.2, 0.25, 0.4), night).lerp(Color(0.95, 0.6, 0.45), dusk * 0.3)
	environment.fog_light_color = horizon
	var vol := environment.volumetric_fog_enabled
	environment.fog_density = lerpf(0.0012, 0.003, night) * (0.6 if vol else 1.0)
	if vol:
		environment.volumetric_fog_density = lerpf(0.0018, 0.006, night)
		environment.volumetric_fog_albedo = Color(0.95, 0.9, 0.8)
	environment.adjustment_saturation = lerpf(0.98, 1.06, day)
	environment.adjustment_contrast = 1.05
