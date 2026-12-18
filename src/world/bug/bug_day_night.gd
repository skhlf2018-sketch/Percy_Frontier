class_name BugDayNight
extends DayNight
## 8지역 「에#$이21^티*&!」의 시간과 조명: 퍼시 외곽권과 같은 시계(실제 20분이 하루)에, 그림이 덜 그려진 세상처럼 빛깔을 뺀 하늘.
## - 낮: 채도를 낮춘 회백색 하늘과 흰 햇빛(그림자가 또렷하다). 해 질 녘: 옅은 분홍 보라(텍스처 없음 무늬의 빛깔).
## - 밤: 짙은 남색 하늘(희귀 「와이어프레임」이 나온다). 깜빡이거나 번쩍이는 빛은 없다.
## - 하늘 몇 칸은 그려지지 않은 채 비어 있다(bug_sky 셰이더 — 텅 빈 땅과 같은 격자).
## - 땅이 하얗게 날리지 않도록 낮 하늘·주변광을 한 단계 눅이고, 밤에는 주변광을 푸르게 조금 남겨 길과 몬스터가 보이게 한다(선임).
## night_amount()는 마을 등불 밝기와 땅·하늘 격자선의 은은한 빛에 쓴다.

const BUG_SKY := preload("res://assets/shaders/bug_sky.gdshader")


func _ready() -> void:
	super._ready()
	sky_material.shader = BUG_SKY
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
	var top := Color(0.36, 0.39, 0.47).lerp(Color(0.03, 0.035, 0.09), night)
	var horizon := Color(0.66, 0.67, 0.71).lerp(Color(0.09, 0.1, 0.17), night).lerp(Color(0.8, 0.5, 0.82), dusk * 0.6)
	sky_material.set_shader_parameter("top_color", top)
	sky_material.set_shader_parameter("horizon_color", horizon)
	sky_material.set_shader_parameter("ground_color", horizon.darkened(0.6))
	sky_material.set_shader_parameter("star_amount", clampf(night * 1.5 - 0.3, 0.0, 1.0))
	sky_material.set_shader_parameter("night", night_amount())
	sun.light_color = sun.light_color.lerp(Color(1.0, 1.0, 1.0), 0.5 * day)
	environment.ambient_light_color = Color(0.6, 0.61, 0.66).lerp(Color(0.3, 0.33, 0.5), night)
	environment.fog_light_color = horizon
	var vol := environment.volumetric_fog_enabled
	environment.fog_density = lerpf(0.001, 0.0028, night) * (0.6 if vol else 1.0)
	environment.adjustment_saturation = lerpf(0.85, 0.95, night)
	environment.adjustment_contrast = 1.1
