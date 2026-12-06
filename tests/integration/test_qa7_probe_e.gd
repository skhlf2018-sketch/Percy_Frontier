extends TestCase
## (임시 점검, 커밋하지 않음) 몬스터 수치 덤프

func test_dump_enemy_stats() -> void:
	var ids: Array[StringName] = [&"killer_rabbit", &"rock_charger", &"wolf_alpha", &"goblin_chief", &"mire_maw", &"desert_goblin", &"bandage_mummy",
		&"cactus_giant", &"mummy_priest", &"sphinx", &"jungle_monkey", &"dart_frog", &"vine_snake", &"shadow_jaguar", &"great_beak", &"gulp_trap",
		&"rhino_beetle", &"moss_tortoise", &"beast_kingdom"]
	for id in ids:
		var d := GameDB.enemy(id)
		if d == null:
			continue
		var atk: Array[String] = []
		var tot := 0.0
		for a in d.attacks:
			atk.append("%s:%d" % [a.id, int(a.damage)])
			tot = maxf(tot, a.damage)
		print("STAT %-16s lv%2d %-4s hp=%6.0f def=%4.1f poise=%4.0f walk=%.1f run=%.1f maxhit=%3d xp=%4d | %s" % [id, d.level, d.tier_label(), d.max_hp, d.defense, d.poise,
			d.walk_speed, d.run_speed, int(tot), d.xp_reward, ", ".join(atk)])
	# 플레이어 DPS(기본 소총·권총·L-14)
	for gid in [&"rifle_bfa3", &"pistol_bf9", &"sniper_l14", &"pipe_shotgun", &"energy_re2", &"bolt_rifle", &"scrap_smg", &"shotgun_logger"]:
		var g := GameDB.weapon(gid)
		print("GUN %-14s dmg=%.0f pellets=%d rpm=%.0f mag=%d  burst_dps=%.0f" % [gid, g.damage, g.pellets, g.rounds_per_minute, g.magazine_size, g.damage * g.pellets * g.rounds_per_minute / 60.0])
	var lv := 15
	print("PLAYER lv15 base hp=", 100 + (lv - 1) * 6)
