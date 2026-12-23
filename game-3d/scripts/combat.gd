class_name FutsalCombat
extends RefCounted

static func attack(attacker: FutsalAthlete, target: FutsalAthlete, heavy: bool, duel: bool) -> bool:
	if attacker.cooldown > 0 or attacker.stunned > 0 or attacker.penalty > 0 or attacker.down_time > 0:
		return false
	if attacker.stamina < (14.0 if heavy else 5.0):
		return false
	attacker.stamina -= 14.0 if heavy else 5.0
	attacker.cooldown = 0.78 if heavy else 0.38
	attacker.combo = mini(attacker.combo+1,3)
	attacker.combo_time = 1.1
	var move: String = "kick" if heavy else ("hook" if attacker.combo%2==0 else "punch")
	attacker.action(move,0.55 if heavy else 0.40)
	if target == null or target.penalty > 0 or target.down_time > 0 or attacker.team == target.team:
		return false
	if target.dodge_window > 0: return false
	var offset := target.global_position-attacker.global_position
	offset.y = 0
	if offset.length() > (1.95 if heavy else 1.65):
		return false
	if offset.length_squared() > 0.001 and attacker.facing.dot(offset.normalized()) < -0.20:
		return false
	var damage: float = (23.0 if heavy else 12.0) + attacker.tackle_rating + attacker.combo*1.5
	if attacker.boost > 0 and attacker.ability_id == "kaggen": damage *= 1.2
	var strength: float = (7.5 if heavy else 4.2) + attacker.size_rating*0.4
	if target.ability_id == "frigolit": strength *= 1.2
	if target.blocking and target.guard_time < .18:
		attacker.stunned = .55
		attacker.impulse -= offset.normalized()*3
		return false
	target.receive_hit(damage if duel else 0.0,offset.normalized()*strength,heavy)
	return true
