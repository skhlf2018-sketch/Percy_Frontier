class_name RobotSpider
extends CaveSpider
## 로봇 거미(4지역 포르스 시티, 일반): 붉은 눈 여섯과 금속 다리 여덟의 거미 로봇. 셋씩 떼로 다닌다.
## - 전기 거미줄: 멀리서 전기가 흐르는 줄을 쏘아 발을 묶는다(굼뜸·감전 누적). 동굴 거미의 거미줄과 달리 감전이 쌓인다.
## - 뛰어 물기: 거미줄을 맞힌 상대에게 곧 뛰어들어 문다(막을 수 있다). 쏜 뒤가 아니면 거리를 두고 옆으로 돈다(CaveSpider).
## - 등의 파란 전지 통이 큰 약점이다(배율 2.4): 위나 옆·뒤에서 잘 보인다. 로봇이라 피가 없고 독이 듣지 않는다.


func _projectile_color() -> Color:
	return Color(0.4, 0.85, 1.0)


func _projectile_size() -> float:
	return 0.7


func _projectile_blast_sound() -> StringName:
	return &"shock"


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"jaw") - global_basis.z * 0.2
	return super._projectile_origin()


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"web_shot":
			Sfx.play_at(&"shock", global_position + Vector3.UP * 0.5, -6.0, 1.5)
		&"leap_bite":
			Sfx.play_at(&"spear_whoosh", global_position + Vector3.UP * 0.5, -2.0, 1.4)


func _die(info: DamageInfo, zone: int) -> void:
	super._die(info, zone)
	CombatFx.impact(self, global_position + Vector3.UP * 0.6, Color(0.4, 0.85, 1.0), 0.35, 0.25)
