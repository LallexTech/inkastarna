class_name FutsalAI
extends RefCounted

static func flat(value: Vector3) -> Vector3:
	return Vector3(value.x,0,value.z)

static func nearest(ball_at: Vector3, players: Array[FutsalAthlete], side: int, include_keeper: bool = false) -> FutsalAthlete:
	var best: FutsalAthlete = null
	var distance: float = INF
	for p in players:
		if p.team != side or p.penalty > 0 or (p.keeper and not include_keeper): continue
		var d: float = flat(p.global_position-ball_at).length_squared()
		if d < distance:
			best = p
			distance = d
	return best

static func football_intent(player: FutsalAthlete, ball_at: Vector3, chasing: FutsalAthlete) -> Vector3:
	var target: Vector3
	if player.keeper:
		var gx: float = -11.9 if player.team == 0 else 11.9
		target = Vector3(gx,0,clampf(ball_at.z,-1.45,1.45))
		if absf(ball_at.x-gx) < 2.5 and absf(ball_at.z) < 3.2:
			target = Vector3(clampf(ball_at.x,gx-1.6,gx+1.6),0,clampf(ball_at.z,-2.5,2.5))
	elif player == chasing:
		target = flat(ball_at)
	else:
		target = player.home + Vector3(clampf(ball_at.x*0.32,-3,3),0,clampf(ball_at.z*0.24,-2,2))
	var offset := flat(target-player.global_position)
	return offset.limit_length(1.0) if offset.length() > 0.18 else Vector3.ZERO

static func duel_intent(player: FutsalAthlete, rival: FutsalAthlete) -> Vector3:
	var offset := flat(rival.global_position-player.global_position)
	return offset.normalized() if offset.length() > 1.25 else Vector3.ZERO
