class_name FutsalCombat
extends RefCounted

static func attack(attacker: FutsalAthlete, target: FutsalAthlete, heavy: bool, _duel: bool, style: String = "") -> bool:
	if attacker.cooldown > 0 or attacker.stunned > 0 or attacker.penalty > 0 or attacker.down_time > 0 or attacker.grapple_by>=0 or attacker.grapple_target>=0 or attacker.grab_prepare_target>=0:
		return false
	if attacker.stamina < (14.0 if heavy else 5.0):
		return false
	attacker.stamina -= 14.0 if heavy else 5.0
	attacker.cooldown = 0.78 if heavy else 0.38
	attacker.combo = mini(attacker.combo+1,3)
	attacker.strike_count += 1
	attacker.combo_time = 1.1
	var air_kick := heavy and style!="headbutt" and attacker.jump_height > .22 and not attacker.air_attack
	if air_kick: attacker.air_attack = true
	var punches := ["punch","hook","uppercut","backfist"]
	var move: String = "headbutt" if style=="headbutt" else ("jumpkick" if air_kick else ("kick" if heavy else punches[(attacker.strike_count-1)%4]))
	if style=="headbutt":
		attacker.headbutt_count += 1
		if attacker.headbutt_count%2==0: move = "headbutt_turn"
	attacker.action(move,0.55 if heavy else 0.40)
	if target == null or target.penalty > 0 or target.down_time > 0 or target.grapple_by >= 0 or target.grapple_target >= 0 or attacker.team == target.team:
		return false
	if target.dodge_window > 0: return false
	var offset := target.global_position-attacker.global_position
	offset.y = 0
	if offset.length() > (2.25 if air_kick else (1.95 if heavy else 1.65)):
		return false
	if offset.length_squared() > 0.001 and attacker.facing.dot(offset.normalized()) < -0.20:
		return false
	if absf(attacker.jump_height-target.jump_height) > (2.1 if air_kick else .7):
		return false
	var damage: float = (30.0 if air_kick else (23.0 if heavy else 12.0)) + attacker.tackle_rating + attacker.combo*1.5
	if attacker.boost > 0 and attacker.ability_id == "kaggen": damage *= 1.2
	var strength: float = (11.0 if air_kick else (7.5 if heavy else 4.2)) + attacker.size_rating*0.4
	if target.ability_id == "frigolit": strength *= 1.2
	var blocked := false
	if target.blocking and target.facing.dot(-offset.normalized()) > .1:
		var cost := 26.0 if air_kick else (22.0 if heavy else 14.0)
		target.guard_delay = .85
		if target.guard_energy >= cost:
			target.guard_energy -= cost
			blocked = true
			if target.guard_energy <= 0:
				target.guard_lock = 2.4
				target.blocking = false
			if target.guard_time < .16:
				attacker.stunned = .55
				attacker.impulse -= offset.normalized()*3
				return false
		else:
			target.guard_energy = 0
			target.guard_lock = 2.4
			target.blocking = false
			target.stunned = maxf(target.stunned,.65)
	target.receive_hit(damage,offset.normalized()*strength,heavy,blocked)
	if air_kick and not blocked and target.down_time<=0:
		target.knock_down()
		target.down_duration = 1.4
		target.down_time = 1.4
		target.stunned = 1.4
		target.jump_height = .12
		target.jump_velocity = 4.5
	return true
