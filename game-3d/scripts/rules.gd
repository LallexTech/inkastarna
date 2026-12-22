class_name FutsalRules
extends RefCounted

enum Phase { FOOTBALL, CELEBRATION, DUEL, RESTART, FINISHED }
const PENALTY_SECONDS: float = 30.0
var phase: Phase = Phase.FOOTBALL
var score: Array[int] = [0,0]
var clock: float = 180.0
var phase_time: float = 0.0

func goal_side(ball_at: Vector3) -> int:
	if phase != Phase.FOOTBALL: return -1
	if absf(ball_at.z) > FutsalArena.GOAL_HALF-FutsalBall.RADIUS: return -1
	if ball_at.y > FutsalArena.GOAL_HEIGHT-FutsalBall.RADIUS: return -1
	if ball_at.x > FutsalArena.HALF_LENGTH+FutsalBall.RADIUS: return 0
	if ball_at.x < -FutsalArena.HALF_LENGTH-FutsalBall.RADIUS: return 1
	return -1

func record_goal(side: int) -> bool:
	if phase != Phase.FOOTBALL or side < 0 or side > 1: return false
	score[side] += 1
	transition(Phase.CELEBRATION,2.25)
	return true

func transition(next: Phase, duration: float) -> void:
	phase = next
	phase_time = duration

func tick(delta: float) -> void:
	phase_time = maxf(0.0,phase_time-delta)
	if phase == Phase.FOOTBALL:
		clock = maxf(0,clock-delta)
		if clock <= 0:
			transition(Phase.FINISHED,0)
