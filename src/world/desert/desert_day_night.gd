class_name DesertDayNight
extends DayNight
## 세디아의 시간과 조명: 퍼시 외곽권과 같은 시계(실제 20분이 하루)에 사막 빛깔을 입힌다(사막 하늘 desert_sky.gdshader).
## - 낮: 하늘 꼭대기는 짙푸르고 지평선은 모래 먼지로 뿌옇다. 햇빛은 세고 하얗게 따뜻하며, 그늘은 하늘빛을 받아 푸르스름하다.
##   해 둘레는 먼지에 빛이 번지고(안개의 해 산란), 한낮에는 먼 지평선이 열기로 일렁인다(HeatHaze, 품질 "보통" 이상).
## - 해 질 녘: 해 쪽 지평선이 붉게 타고 반대쪽 하늘에 분홍 띠, 빛은 길고 주황빛이다.
## - 밤: 맑고 별이 많으며 은하수가 지나간다. 달빛이 밝아 모래 언덕의 윤곽이 푸르게 보인다.

const DESERT_SKY := preload("res://assets/shaders/desert_sky.gdshader")

var heat_haze: HeatHaze


func _ready() -> void:
	super._ready()
	sky_material.shader = DESERT_SKY
	environment.adjustment_enabled = true
	heat_haze = HeatHaze.new()
	add_child(heat_haze)
	_apply()


func _apply() -> void:
	super._apply()
	if sky_material == null or environment == null:
		return
	var day := daylight()
	var night := 1.0 - day
	var sh := sin(_sun_phase())
	var dusk := clampf(1.0 - absf(sh) * 4.0, 0.0, 1.0) * clampf(sh * 3.0 + 1.0, 0.0, 1.0)
	# 한낮일수록 1(해가 높이 뜬 정도)
	var noon := clampf((sh - 0.35) / 0.5, 0.0, 1.0) * day
	var top := Color(0.15, 0.36, 0.76).lerp(Color(0.012, 0.022, 0.06), night).lerp(Color(0.12, 0.2, 0.45), dusk * 0.4)
	var mid := Color(0.5, 0.68, 0.88).lerp(Color(0.03, 0.05, 0.11), night).lerp(Color(0.88, 0.62, 0.45), dusk * 0.5)
	var horizon := Color(0.93, 0.87, 0.76).lerp(Color(0.07, 0.08, 0.13), night)
	horizon = horizon.lerp(Color(1.0, 0.58, 0.32), dusk * 0.75)
	sky_material.set_shader_parameter("top_color", top)
	sky_material.set_shader_parameter("mid_color", mid)
	sky_material.set_shader_parameter("horizon_color", horizon)
	sky_material.set_shader_parameter("ground_color", horizon.darkened(0.45))
	sky_material.set_shader_parameter("glow_amount", dusk)
	sky_material.set_shader_parameter("dust", lerpf(0.75, 0.35, night))
	sky_material.set_shader_parameter("dust_color", Color(0.96, 0.84, 0.64).lerp(Color(0.12, 0.12, 0.16), night)
		.lerp(Color(1.0, 0.6, 0.35), dusk * 0.6))
	sky_material.set_shader_parameter("star_amount", clampf(night * 1.6 - 0.35, 0.0, 1.0))
	sky_material.set_shader_parameter("cloud_color", Color(1.0, 0.98, 0.94).lerp(Color(0.08, 0.1, 0.15), night)
		.lerp(Color(1.0, 0.62, 0.42), dusk * 0.7))
	# 햇빛: 더 세고 하얗게 따뜻하다. 해가 낮을수록 주황빛.
	var warm := clampf(1.0 - sh * 2.0, 0.0, 1.0)
	sun.light_color = Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.56, 0.3), warm)
	# 기본 햇빛이 세진 만큼(DayNight) 모래가 하얗게 타지 않게 덜 곱한다(예전 1.25×1.3과 비슷한 밝기).
	sun.light_energy *= 1.0
	moon.light_energy *= 0.95
	moon.light_color = Color(0.6, 0.72, 1.0)
	# 주변광: 낮의 그늘은 하늘빛(푸르스름)과 모래가 되비추는 빛이 섞인다. 밤은 푸른 달빛.
	environment.ambient_light_color = Color(0.72, 0.68, 0.64).lerp(Color(0.13, 0.17, 0.3), night).lerp(Color(0.85, 0.55, 0.5), dusk * 0.35)
	# 먼지 낀 공기: 거리 안개는 모래빛이고 해 쪽이 밝다. 낮은 골짜기에는 먼지가 조금 더 깔린다.
	var fog := horizon.lerp(Color(0.86, 0.76, 0.6), day * 0.35)
	environment.fog_light_color = fog
	environment.fog_sun_scatter = 0.18 * day + 0.25 * dusk
	environment.fog_aerial_perspective = 0.35
	environment.fog_density = (lerpf(0.0026, 0.0034, night) + dusk * 0.0008) * (0.6 if environment.volumetric_fog_enabled else 1.0)
	environment.fog_height = 3.5
	environment.fog_height_density = 0.012 * (0.5 + 0.5 * day)
	if environment.volumetric_fog_enabled:
		environment.volumetric_fog_density = lerpf(0.0025, 0.005, night) + dusk * 0.004
		environment.volumetric_fog_albedo = Color(0.94, 0.84, 0.68).lerp(Color(0.5, 0.55, 0.7), night)
		environment.volumetric_fog_anisotropy = 0.6
	# 색감: 낮에는 대비를 조금 올려 강한 햇빛, 밤에는 차분하게
	environment.adjustment_contrast = lerpf(1.0, 1.06, day)
	environment.adjustment_saturation = lerpf(0.95, 1.08, day)
	if heat_haze:
		heat_haze.set_strength(noon)
