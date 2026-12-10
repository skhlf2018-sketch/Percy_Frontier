class_name CameraRig
extends Node3D
## 카메라 연출: 화면 흔들림, 피격 움찔, 착지 흔들림, 걷기 흔들림(헤드밥).
## 설정의 '화면 흔들림 강도'와 '헤드밥' 옵션을 따른다(기획서 §8.7, §21.3).
## 조준 방향은 머리(Head)에서 계산하므로 이 연출은 명중에 영향을 주지 않는다.

const MAX_SHAKE_DEG := Vector3(3.0, 2.5, 2.0)
const TRAUMA_DECAY := 1.8
const BOB_AMPLITUDE := Vector2(0.018, 0.028)

var trauma: float = 0.0
## 0 정지 ~ 1 최고 속도. 플레이어가 매 프레임 넣는다.
var bob_speed: float = 0.0
var bob_active: bool = false
## 1인칭 몸의 걸음 위상(0~1, 두 걸음). 0 이상이면 걷기 흔들림을 발 디딤에 맞춘다(디딘 직후 살짝 내려앉는다). -1이면 예전대로.
var gait_phase: float = -1.0

var _noise := FastNoiseLite.new()
var _time: float = 0.0
var _flinch := Vector3.ZERO
var _land: float = 0.0
## 총 반동으로 화면이 위로 튀었다가 돌아오는 양(도). 보이는 것만 움직이고 조준(머리)은 그대로다.
var _gun_kick := Vector3.ZERO
var _bob_phase: float = 0.0


func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 0.5


func _shake_scale() -> float:
	return float(Settings.get_value(&"camera_shake"))


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount * _shake_scale(), 0.0, 1.0)


## 피격 움찔. from_right: 오른쪽에서 맞았으면 양수
func flinch(strength: float, from_right: float) -> void:
	var s := _shake_scale() * strength
	_flinch += Vector3(randf_range(1.2, 2.4) * s, -from_right * 1.5 * s, -from_right * 2.5 * s)


## 총 반동의 화면 튐: 위로 pitch_deg만큼 홱 들렸다가 빠르게 돌아온다(설정 「화면 흔들림」을 따르고, 꺼도 아주 조금은 남는다).
func gun_kick(pitch_deg: float, roll_deg: float = 0.0) -> void:
	var s := maxf(_shake_scale(), 0.2)
	_gun_kick += Vector3(clampf(pitch_deg, 0.0, 4.0) * s, 0.0, roll_deg * s)
	_gun_kick.x = minf(_gun_kick.x, 5.0)


func land(impact_speed: float) -> void:
	_land = maxf(_land, clampf(impact_speed * 0.012, 0.0, 0.12) * maxf(_shake_scale(), 0.25))


func _process(delta: float) -> void:
	_time += delta
	trauma = maxf(0.0, trauma - TRAUMA_DECAY * delta)
	var amount := trauma * trauma
	var rot := Vector3(
		_noise.get_noise_2d(_time * 40.0, 0.0) * MAX_SHAKE_DEG.x,
		_noise.get_noise_2d(0.0, _time * 40.0) * MAX_SHAKE_DEG.y,
		_noise.get_noise_2d(_time * 40.0, 100.0) * MAX_SHAKE_DEG.z) * amount
	_flinch = _flinch.lerp(Vector3.ZERO, 1.0 - exp(-10.0 * delta))
	rot += _flinch
	_gun_kick = _gun_kick.lerp(Vector3.ZERO, 1.0 - exp(-16.0 * delta))
	rot += _gun_kick
	var pos := Vector3.ZERO
	if bool(Settings.get_value(&"head_bob")) and bob_active and bob_speed > 0.05:
		if gait_phase >= 0.0:
			# 발을 디딘 직후(위상 0.08, 0.58) 가장 낮고, 디딘 발 쪽으로 조금 기운다. 「화면 흔들림」 세기를 함께 따른다.
			var k := bob_speed * clampf(_shake_scale(), 0.0, 1.0)
			pos.x = cos(gait_phase * TAU) * BOB_AMPLITUDE.x * k
			pos.y = (0.5 - 0.5 * cos((gait_phase - 0.08) * TAU * 2.0)) * BOB_AMPLITUDE.y * k
		else:
			_bob_phase += delta * lerpf(7.0, 11.0, bob_speed)
			pos.x = cos(_bob_phase) * BOB_AMPLITUDE.x * bob_speed
			pos.y = absf(sin(_bob_phase)) * BOB_AMPLITUDE.y * bob_speed
	_land = lerpf(_land, 0.0, 1.0 - exp(-8.0 * delta))
	pos.y -= _land
	rotation_degrees = rot
	position = pos
