class_name BugDayNight
extends DayNight
## 8지역 「에#$이21^티*&!야」의 시간과 조명: 퍼시 외곽권과 같은 시계(실제 20분이 하루)에, 그림이 덜 그려진 세상처럼 빛깔을 뺀 하늘.
## - 낮: 채도를 낮춘 회백색 하늘과 흰 햇빛(그림자가 또렷하다). 해 질 녘: 옅은 분홍 보라(텍스처 없음 무늬의 빛깔).
## - 밤: 짙은 남색 하늘(희귀 「와이어프레임」이 나온다). 깜빡이거나 번쩍이는 빛은 없다.
## night_amount()는 마을 등불 밝기에 쓴다.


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
	var top := Color(0.5, 0.52, 0.58).lerp(Color(0.03, 0.03, 0.08), night)
	var horizon := Color(0.82, 0.82, 0.85).lerp(Color(0.08, 0.08, 0.14), night).lerp(Color(0.85, 0.5, 0.85), dusk * 0.6)
	sky_material.set_shader_parameter("top_color", top)
	sky_material.set_shader_parameter("horizon_color", horizon)
	sky_material.set_shader_parameter("ground_color", horizon.darkened(0.6))
	sky_material.set_shader_parameter("star_amount", clampf(night * 1.5 - 0.3, 0.0, 1.0))
	sun.light_color = sun.light_color.lerp(Color(1.0, 1.0, 1.0), 0.5 * day)
	environment.ambient_light_color = Color(0.75, 0.75, 0.78).lerp(Color(0.22, 0.22, 0.35), night)
	environment.fog_light_color = horizon
	var vol := environment.volumetric_fog_enabled
	environment.fog_density = lerpf(0.001, 0.0028, night) * (0.6 if vol else 1.0)
	environment.adjustment_saturation = lerpf(0.75, 0.9, night)
	environment.adjustment_contrast = 1.06
