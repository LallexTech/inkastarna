extends Node3D

const PLAYER_IDS: Array[String] = ["tony","joel","ahmet","alexander","teddy","chrille","jesper","hampus","henrik","roger"]
const PLAYER_NAMES: Array[String] = ["Tony","Joel","Ahmet","Alexander","Teddy","Chrille","Jesper","Hampus","Henrik","Roger"]
const STARTING_POSITIONS: Array[Vector3] = [Vector3(-3,0,0),Vector3(-5,0,-4),Vector3(-7,0,3.8),Vector3(-9,0,-2),Vector3(-11.8,0,0)]
@export var penalty_seconds: float = FutsalRules.PENALTY_SECONDS
var rules := FutsalRules.new()
var players: Array[FutsalAthlete] = []
var arena: FutsalArena
var ball: FutsalBall
var camera: Camera3D
var hud: FutsalHUD
var audio: FutsalAudio
var selected: FutsalAthlete
var scorer: FutsalAthlete
var challenger: FutsalAthlete
var home_fighter: FutsalAthlete
var away_fighter: FutsalAthlete
var ai_attack_timer: float = 0.0
var status_message: String = ""
var status_time: float = 0
var low_quality: bool = false
var camera_center: Vector3 = Vector3.ZERO
var possession_lock: float = 0.0
var profile_status: String = "OFFLINE ROSTER"
var roster_request: HTTPRequest
var smoke_enabled: bool = false
var smoke_timer: float = 0.0

func _ready() -> void:
	FutsalControls.install()
	arena = FutsalArena.new()
	add_child(arena)
	ball = FutsalBall.new()
	ball.collision_mask = 3
	add_child(ball)
	ball.reset(Vector3(0,0.35,0))
	audio = FutsalAudio.new()
	add_child(audio)
	for i in range(10):
		var player := FutsalAthlete.new()
		var side: int = i/5
		var role: int = i%5
		var start: Vector3 = STARTING_POSITIONS[role]
		if side == 1: start.x *= -1
		player.configure(PLAYER_IDS[i],PLAYER_NAMES[i],side,i,start,role==4)
		add_child(player)
		players.append(player)
		if PLAYER_IDS[i] == "tony": player.ability_id = "rom-och-cola"
		if PLAYER_IDS[i] == "ahmet": player.ability_id = "kaggen"
	selected = players[0]
	selected.set_selected(true)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 23.0
	camera.position = Vector3(0,20,20)
	add_child(camera)
	camera.look_at(Vector3.ZERO,Vector3.UP)
	camera.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = FutsalHUD.new()
	layer.add_child(hud)
	status_message = "KICK OFF"
	status_time = 2.0
	if OS.has_feature("web"):
		smoke_enabled = bool(JavaScriptBridge.eval("new URLSearchParams(location.search).has('smoke')"))
		request_roster()

func request_roster() -> void:
	var origin: Variant = JavaScriptBridge.eval("window.location.origin")
	if not origin is String or not origin.begins_with("http"): return
	roster_request = HTTPRequest.new()
	roster_request.timeout = 6.0
	add_child(roster_request)
	roster_request.request_completed.connect(_on_roster)
	roster_request.request(str(origin)+"/api/team")

func _on_roster(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200: return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary: return
	var roster: Variant = data.get("players",[])
	if not roster is Array: return
	var matched: int = 0
	var matched_entries: Dictionary = {}
	var matched_players: Array[FutsalAthlete] = []
	for p in players:
		for entry: Variant in roster:
			if not entry is Dictionary: continue
			var name_text: String = str(entry.get("name",""))
			var normalized: String = name_text.to_lower().strip_edges()
			if matched_entries.has(name_text): continue
			var profile_hint: Variant = entry.get("gameProfile",{})
			var hint: String = str(profile_hint.get("abilityId","")) if profile_hint is Dictionary else ""
			var alias_match: bool = (p.model_id == "tony" and hint == "rom-och-cola") or (p.model_id == "ahmet" and hint == "kaggen")
			if normalized.split(" ")[0] != p.model_id and not alias_match: continue
			var profile: Variant = entry.get("gameProfile",{})
			if profile is Dictionary:
				p.apply_profile(profile)
				p.display_name = name_text
				p.label.text = name_text
				matched += 1
				matched_entries[name_text] = true
				matched_players.append(p)
			break
	# A nickname may not match the offline first-name list. Use the authoritative ability ID.
	for entry: Variant in roster:
		if not entry is Dictionary: continue
		var title: String = str(entry.get("name",""))
		var profile: Variant = entry.get("gameProfile",{})
		if matched_entries.has(title) or not profile is Dictionary: continue
		if str(profile.get("abilityId","")) != "frigolit": continue
		for p in players:
			if p in matched_players: continue
			p.apply_profile(profile)
			p.display_name = title
			p.label.text = title
			matched += 1
			break
		break
	profile_status = "CLUB PROFILES %d/10" % matched

func flat(value: Vector3) -> Vector3:
	return FutsalAI.flat(value)

func _physics_process(delta: float) -> void:
	if hud.pressed("restart"):
		get_tree().reload_current_scene()
		return
	if hud.pressed("quality"):
		low_quality = not low_quality
		get_viewport().scaling_3d_scale = 0.68 if low_quality else 1.0
		for child in arena.get_children():
			if child is DirectionalLight3D: child.shadow_enabled = not low_quality
	rules.tick(delta)
	status_time = maxf(0,status_time-delta)
	possession_lock = maxf(0,possession_lock-delta)
	match rules.phase:
		FutsalRules.Phase.FOOTBALL:
			football_step(delta)
		FutsalRules.Phase.CELEBRATION:
			if rules.phase_time <= 0: start_duel()
		FutsalRules.Phase.DUEL:
			duel_step(delta)
		FutsalRules.Phase.RESTART:
			if rules.phase_time <= 0: resume_football()
		FutsalRules.Phase.FINISHED:
			ball.freeze = true
			for p in players:
				if p.penalty <= 0: p.play_clip("idle")
	update_camera(delta)
	update_hud()
	if smoke_enabled:
		smoke_timer -= delta
		if smoke_timer <= 0:
			smoke_timer = 0.1
			var state := {"phase":rules.phase,"clock":rules.clock,"players":players.size(),"x":selected.global_position.x,"z":selected.global_position.z,"selected":selected.slot,"score":rules.score}
			JavaScriptBridge.eval("window.__inkastarnaSmoke = "+JSON.stringify(state))

func football_step(delta: float) -> void:
	for p in players:
		if p.penalty > 0:
			p.penalty = maxf(0,p.penalty-delta)
			if p.penalty <= 0:
				p.reset_at(p.home)
				p.set_present(true)
	if selected == null or selected.penalty > 0 or hud.pressed("switch"):
		switch_player()
	var goal: int = rules.goal_side(ball.global_position)
	if goal >= 0:
		begin_goal(goal)
		return
	if absf(ball.global_position.x) > 16.4 or absf(ball.global_position.z) > 9.0 or ball.global_position.y < -2:
		ball.reset(Vector3(0,0.3,0))
		possession_lock = 0.3
	var move := FutsalControls.movement(hud.touch_move)
	var chaser_home := FutsalAI.nearest(ball.global_position,players,0)
	var chaser_away := FutsalAI.nearest(ball.global_position,players,1)
	var human_pass := hud.pressed("pass")
	# The X gamepad button maps to pass in football and punch in a duel.
	var human_shoot := hud.pressed("shoot")
	var human_light := hud.pressed("light")
	var human_heavy := hud.pressed("heavy")
	var human_dodge := hud.pressed("dodge")
	var human_special := hud.pressed("special")
	for p in players:
		if p.penalty > 0: continue
		var intent: Vector3
		if p == selected:
			intent = move
			p.drive(intent,hud.down("sprint"),hud.down("guard"),delta)
			if human_special and p.activate_boost():
				announce("SUPER!",p.ability_id if not p.ability_id.is_empty() else "Arcade speed boost",1.3)
			if human_shoot: kick_ball(p,false)
			if human_pass: kick_ball(p,true)
			if human_light and not human_pass: perform_attack(p,false,false)
			if human_heavy:
				if not kick_ball(p,false,9.0):
					perform_attack(p,true,false)
			if human_dodge: p.dodge(intent)
		else:
			intent = FutsalAI.football_intent(p,ball.global_position,chaser_home if p.team==0 else chaser_away)
			p.drive(intent,p == chaser_away or p == chaser_home,false,delta)
			if p.cooldown <= 0 and ball_distance(p)<0.98 and possession_lock<=0:
				var own_goal: bool = absf(ball.global_position.x) > 9.0 and signf(ball.global_position.x) == (-1.0 if p.team==0 else 1.0)
				var attack_goal: bool = absf(p.global_position.x)>5.5 and signf(p.global_position.x)==(1.0 if p.team==0 else -1.0)
				if p.keeper or own_goal or attack_goal:
					kick_ball(p,false,15.0 if p.keeper else 18.0)
				elif p.team==1 and p==chaser_away and ball.linear_velocity.length()<2.0:
					kick_ball(p,true)
		if p == selected or p == chaser_home or p == chaser_away:
			dribble(p,intent,delta)

func dribble(p: FutsalAthlete, direction: Vector3, delta: float) -> void:
	if possession_lock > 0 or p.cooldown > 0 or p.stunned > 0 or direction.length_squared()<0.04 or ball.global_position.y > 0.7:
		return
	var diff := flat(ball.global_position-p.global_position)
	if diff.length() > 1.12 or diff.dot(p.facing)<-0.2: return
	var target := p.global_position+p.facing*0.78
	var desired := flat(target-ball.global_position)*7+p.facing*3.2
	var velocity := ball.linear_velocity
	var horizontal := flat(velocity).move_toward(desired.limit_length(7.5),delta*45)
	ball.linear_velocity = Vector3(horizontal.x,velocity.y,horizontal.z)
	ball.last_touch = p.slot

func ball_distance(p: FutsalAthlete) -> float:
	return flat(ball.global_position-p.global_position).length()

func kick_ball(p: FutsalAthlete, passing: bool, power: float = 18.0) -> bool:
	if ball_distance(p)>1.42 or ball.global_position.y>1.3 or p.cooldown>0 or possession_lock>0 or p.stunned>0: return false
	var attack_x: float = 1 if p.team==0 else -1
	var target := Vector3(attack_x*13.9,0,clampf(p.global_position.z*0.12,-0.9,0.9))
	if passing:
		var best: FutsalAthlete = null
		var rank: float = -INF
		for teammate in players:
			if teammate==p or teammate.team!=p.team or teammate.penalty>0 or teammate.keeper: continue
			var offset := flat(teammate.global_position-p.global_position)
			var value: float = offset.normalized().dot(p.facing)*4-offset.length()*0.15+offset.x*attack_x*0.12
			if value>rank:
				rank=value
				best=teammate
		if best!=null: target=best.global_position+flat(best.velocity)*0.20
		power = 11.0
	var direction := flat(target-ball.global_position).normalized()
	if p==selected and not passing:
		# Aim follows the controlled player's last direction, with a small goal assist.
		if p.facing.x*attack_x > 0.45 and absf(p.global_position.z)<5:
			direction = direction.lerp(p.facing,0.25).normalized()
		else: direction = p.facing
	if direction.length_squared()<0.01: direction=Vector3(attack_x,0,0)
	p.facing=direction
	p.cooldown=0.35
	p.action("kick",0.50)
	ball.strike(direction,power,0.8 if not passing else 0.12,p.slot)
	possession_lock=0.22
	audio.play_sound("kick")
	return true

func switch_player() -> void:
	if selected!=null: selected.set_selected(false)
	var best: FutsalAthlete = null
	var distance: float = INF
	for p in players:
		if p.team!=0 or p.penalty>0 or p==selected or p.keeper: continue
		var d: float = ball_distance(p)
		if d<distance:
			distance=d
			best=p
	if best==null: best=FutsalAI.nearest(ball.global_position,players,0,true)
	if best!=null: selected=best
	if selected!=null: selected.set_selected(true)

func closest_rival(p: FutsalAthlete, outfield_only: bool = false) -> FutsalAthlete:
	return FutsalAI.nearest(p.global_position,players,1-p.team,not outfield_only)

func perform_attack(p: FutsalAthlete, heavy: bool, duel: bool) -> void:
	var target: FutsalAthlete = (away_fighter if p.team==0 else home_fighter) if duel else closest_rival(p)
	if FutsalCombat.attack(p,target,heavy,duel):
		audio.play_sound("hit")
		if not duel:
			announce("CONTACT!",p.display_name+" creates space",0.55)

func begin_goal(side: int) -> void:
	if not rules.record_goal(side): return
	scorer = null
	if ball.last_touch>=0 and ball.last_touch<players.size() and players[ball.last_touch].team==side and players[ball.last_touch].penalty<=0:
		scorer=players[ball.last_touch]
	if scorer==null: scorer=FutsalAI.nearest(ball.global_position,players,side,true)
	if scorer==null:
		rules.transition(FutsalRules.Phase.RESTART,1)
		return
	challenger=closest_rival(scorer,true)
	if challenger==null: challenger=closest_rival(scorer)
	ball.freeze=true
	for p in players:
		p.velocity=Vector3.ZERO
		if p.penalty<=0: p.play_clip("idle")
	if challenger!=null: scorer.facing=flat(challenger.global_position-scorer.global_position).normalized()
	scorer.visual.rotation.y=atan2(scorer.facing.x,scorer.facing.z)
	scorer.action("celebrate",2.0)
	audio.play_sound("goal")

func start_duel() -> void:
	if scorer==null or challenger==null or scorer.penalty>0 or challenger.penalty>0:
		rules.transition(FutsalRules.Phase.RESTART,1)
		return
	home_fighter = scorer if scorer.team==0 else challenger
	away_fighter = challenger if scorer.team==0 else scorer
	if selected!=null: selected.set_selected(false)
	selected=home_fighter
	for p in players:
		p.set_present(p==home_fighter or p==away_fighter)
		if p==home_fighter or p==away_fighter:
			p.reset_at(Vector3(-1.85 if p.team==0 else 1.85,0,0))
			p.facing=Vector3.RIGHT if p.team==0 else Vector3.LEFT
			p.health=100
			p.stamina=100
	ball.visible=false
	ball.collision_layer=0
	ball.collision_mask=0
	ball.global_position=Vector3(0,6,0)
	selected.set_selected(true)
	rules.transition(FutsalRules.Phase.DUEL,22.0)
	ai_attack_timer=0.65
	audio.play_sound("whistle")

func duel_step(delta: float) -> void:
	if home_fighter==null or away_fighter==null:
		rules.transition(FutsalRules.Phase.RESTART,1)
		return
	var move := FutsalControls.movement(hud.touch_move)
	home_fighter.drive(move,hud.down("sprint"),hud.down("guard"),delta)
	ai_attack_timer-=delta
	var gap: Vector3=flat(home_fighter.global_position-away_fighter.global_position)
	var ai_move := FutsalAI.duel_intent(away_fighter,home_fighter)
	var guard: bool = gap.length()<1.8 and home_fighter.action_remaining>0 and ai_attack_timer>0.15
	away_fighter.drive(ai_move,false,guard,delta)
	away_fighter.facing=gap.normalized()
	if move.length_squared()<0.04 and home_fighter.action_remaining<=0: home_fighter.facing=-gap.normalized()
	if hud.pressed("light") or hud.pressed("pass"): perform_attack(home_fighter,false,true)
	if hud.pressed("heavy") or hud.pressed("shoot"): perform_attack(home_fighter,true,true)
	if hud.pressed("dodge"): home_fighter.dodge(move)
	if hud.pressed("special"): home_fighter.activate_boost()
	if ai_attack_timer<=0 and gap.length()<1.8:
		perform_attack(away_fighter,away_fighter.health<55 or int(rules.phase_time)%3==0,true)
		ai_attack_timer=0.65
	for p in [home_fighter,away_fighter]:
		p.global_position=Vector3(clampf(p.global_position.x,-4.6,4.6),p.global_position.y,clampf(p.global_position.z,-3.3,3.3))
	if home_fighter.health<=0 or away_fighter.health<=0 or rules.phase_time<=0:
		# A tied timeout favors the defender, who did not initiate the duel.
		var loser: FutsalAthlete
		if is_equal_approx(home_fighter.health,away_fighter.health): loser=scorer
		else: loser=home_fighter if home_fighter.health<away_fighter.health else away_fighter
		end_duel(loser)

func end_duel(loser: FutsalAthlete) -> void:
	if rules.phase!=FutsalRules.Phase.DUEL: return
	loser.penalty=penalty_seconds
	loser.action("fall",0.9)
	var winner := away_fighter if loser==home_fighter else home_fighter
	winner.action("celebrate",1.5)
	# Ensure each team always retains at least one available player.
	var available: int = 0
	var earliest: FutsalAthlete = null
	for p in players:
		if p.team!=loser.team or p==loser: continue
		if p.penalty<=0: available+=1
		elif earliest==null or p.penalty<earliest.penalty: earliest=p
	if available==0 and earliest!=null: earliest.penalty=0
	announce(winner.display_name+" WINS",loser.display_name+" excluded for %ds"%ceili(penalty_seconds),2.1)
	rules.transition(FutsalRules.Phase.RESTART,2.1)
	audio.play_sound("whistle")

func resume_football() -> void:
	ball.visible=true
	ball.collision_layer=1
	ball.collision_mask=3
	ball.reset(Vector3(0,0.35,0))
	possession_lock=0.30
	for p in players:
		p.set_selected(false)
		p.reset_at(p.home)
		p.health=100
		p.set_present(p.penalty<=0)
	selected=FutsalAI.nearest(ball.global_position,players,0)
	if selected==null: selected=FutsalAI.nearest(ball.global_position,players,0,true)
	if selected!=null: selected.set_selected(true)
	rules.transition(FutsalRules.Phase.FOOTBALL,0)
	home_fighter = null
	away_fighter = null
	announce("PLAY ON","Temporary exclusions count down during football",1.2)

func announce(title: String, description: String, duration: float) -> void:
	status_message=title+"|"+description
	status_time=duration

func update_camera(delta: float) -> void:
	var duel: bool = rules.phase==FutsalRules.Phase.DUEL
	var celebration: bool = rules.phase==FutsalRules.Phase.CELEBRATION
	var restarting: bool = rules.phase==FutsalRules.Phase.RESTART and home_fighter!=null
	var target: Vector3 = Vector3.ZERO
	var camera_offset := Vector3(0,20,20)
	var zoom: float = 23.0
	if duel or restarting:
		target=(home_fighter.global_position+away_fighter.global_position)*0.5+Vector3.UP*0.8
		camera_offset=Vector3(0,4.1,10.3)
		zoom=7.6
	elif celebration and scorer!=null:
		target=scorer.global_position+Vector3.UP*0.85
		camera_offset=Vector3(0,5.4,11)
		zoom=9.0
	else:
		target=Vector3(clampf(ball.global_position.x*0.18,-2.1,2.1),0,0)
	camera_center=camera_center.lerp(target,minf(1,delta*4.5))
	camera.position=camera.position.lerp(target+camera_offset,minf(1,delta*4.5))
	camera.size=lerpf(camera.size,zoom,minf(1,delta*4.0))
	camera.look_at(camera_center,Vector3.UP)

func update_hud() -> void:
	hud.score=rules.score
	var arena_score: String = "%d  :  %d" % [rules.score[0],rules.score[1]]
	if arena.scoreboard.text != arena_score: arena.scoreboard.text = arena_score
	hud.seconds=rules.clock
	hud.set_phase(rules.phase)
	hud.profile_status=profile_status
	hud.low_quality=low_quality
	hud.home_penalty=0
	hud.away_penalty=0
	hud.home_excluded=0
	hud.away_excluded=0
	for p in players:
		if p.penalty <= 0: continue
		if p.team==0:
			hud.home_penalty=maxf(hud.home_penalty,p.penalty)
			hud.home_excluded+=1
		else:
			hud.away_penalty=maxf(hud.away_penalty,p.penalty)
			hud.away_excluded+=1
	if selected!=null:
		hud.player_name=selected.display_name
		hud.stamina=selected.stamina
		hud.health=selected.health
		hud.special=selected.ability_cooldown
	hud.message=""
	hud.submessage=""
	match rules.phase:
		FutsalRules.Phase.CELEBRATION:
			hud.message="GOAL!  "+(scorer.display_name if scorer!=null else "")
			hud.submessage="The celebration challenges "+(challenger.display_name if challenger!=null else "a rival")
		FutsalRules.Phase.DUEL:
			hud.message="DUEL  ·  %02d" % ceili(rules.phase_time)
			hud.submessage="Win the fight to send your rival off!"
			hud.rival_name=away_fighter.display_name
			hud.rival_health=away_fighter.health
		FutsalRules.Phase.FINISHED:
			hud.message="FULL TIME  %d — %d" % [rules.score[0],rules.score[1]]
			hud.submessage="Press R / START or tap to play again"
		_:
			if status_time>0:
				var parts:=status_message.split("|",false,1)
				hud.message=parts[0]
				hud.submessage=parts[1] if parts.size()>1 else "Five-a-side arcade futsal"
	hud.queue_redraw()

