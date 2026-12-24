extends Node3D

const PLAYER_IDS: Array[String] = ["tony","joel","ahmet","alexander","teddy","knug","jesper","hampus","martin","roger"]
const PLAYER_NAMES: Array[String] = ["Tony","Joel","Ahmet","Alexander","Teddy","Knug","Jesper","Hampus","Martin","Roger"]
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
var locked_target: FutsalAthlete
var touch_last_slot: int = -1
var touch_last_time: int = 0
var touch_combo: int = 0
var last_touch_gesture: String = ""
var last_touch_intent: String = ""
var touch_gesture_count: int = 0
var touch_upper_count: int = 0
var touch_pass_slot: int = -1
var guard_tap_time: float = 0
var scorer: FutsalAthlete
var challenger: FutsalAthlete
var home_fighter: FutsalAthlete
var away_fighter: FutsalAthlete
var ai_attack_timer: float = 0.0
var football_contact_timer: float = 0.0
var status_message: String = ""
var status_time: float = 0
var low_quality: bool = false
var quality_override: int = -1
var quality_elapsed: float = 0
var quality_frames: int = 0
var quality_warmup: float = 4
var quality_good_windows: int = 0
var quality_bad_windows: int = 0
var camera_center: Vector3 = Vector3.ZERO
var possession_lock: float = 0.0
var profile_status: String = "OFFLINE ROSTER"
var roster_request: HTTPRequest
var smoke_enabled: bool = false
var smoke_timer: float = 0.0
enum CameraMode { FOLLOW, BROADCAST, WATCH }
var camera_mode: CameraMode = CameraMode.FOLLOW
var camera_yaw: float = 0.0
var watch_slot: int = 0
var camera_snap: bool = true
var camera_shake: float = 0.0
var mouse_orbit: bool = false
var camera_recenter_delay: float = 0.0
var online: FutsalOnline
var online_tick: int = -1
var online_phase: int = -1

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
	camera.fov = 62
	camera.near = 0.12
	camera.far = 85
	camera.position = Vector3(-8,2.8,0)
	add_child(camera)
	camera.look_at(Vector3.ZERO,Vector3.UP)
	camera.current = true
	camera_yaw = atan2(selected.facing.x,selected.facing.z)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = FutsalHUD.new()
	hud.touch_picker = pick_touch_intent
	layer.add_child(hud)
	status_message = "KICK OFF"
	status_time = 2.0
	if OS.has_feature("web"):
		smoke_enabled = bool(JavaScriptBridge.eval("new URLSearchParams(location.search).has('smoke')"))
		var room: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('room')")
		if room is String and not room.is_empty():
			online = FutsalOnline.new()
			add_child(online)
			online.start_room(room,str(JavaScriptBridge.eval("location.origin")))
			ball.freeze = true
			ball.collision_layer = 0
			ball.collision_mask = 0
		if online == null: request_roster()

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
			var aliases := {"tony":"rom-och-cola","ahmet":"kaggen","knug":"taljes-harigaste","martin":"alltid-tvaa","jens":"stekare"}
			var alias_match: bool = (aliases.has(p.model_id) and aliases[p.model_id] == hint) or (p.model_id == "alexander" and normalized.split(" ")[0] == "alex")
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
		var ability: String = str(profile.get("abilityId",""))
		var extra_models := {"storhetsvansinne":"henrik","allahbakar":"roger","muslimen":"hampus","lang-som-fan":"jesper"}
		if ability not in ["frigolit","taljes-harigaste","alltid-tvaa","stekare"] and not extra_models.has(ability): continue
		for p in players:
			if p in matched_players: continue
			if extra_models.has(ability): p.load_model(extra_models[ability])
			p.apply_profile(profile)
			p.display_name = title
			p.label.text = title
			matched += 1
			break
		break
	profile_status = "CLUB PROFILES %d/10" % matched

func flat(value: Vector3) -> Vector3:
	return FutsalAI.flat(value)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		mouse_orbit = event.pressed
	elif event is InputEventMouseMotion and mouse_orbit:
		camera_yaw -= event.relative.x * 0.006
		camera_recenter_delay = 4

func player_movement() -> Vector3:
	var raw := FutsalControls.movement(hud.touch_move)
	if camera_mode == CameraMode.BROADCAST:
		return raw
	var forward := Vector3(sin(camera_yaw),0,cos(camera_yaw))
	var right := forward.cross(Vector3.UP)
	return (right*raw.x-forward*raw.z).limit_length(1)

func valid_lock(p: FutsalAthlete) -> bool:
	return p!=null and selected!=null and p.team!=selected.team and p.visible and p.penalty<=0 and flat(p.global_position-selected.global_position).length()<=12

func update_target_lock() -> void:
	if not valid_lock(locked_target): locked_target = null
	if not hud.pressed("target"): return
	if locked_target!=null:
		locked_target = null
		return
	if selected==null: return
	var best_score := INF
	for p in players:
		if not valid_lock(p): continue
		var offset := flat(p.global_position-selected.global_position)
		var score := offset.length()+(1-selected.facing.dot(offset.normalized()))*2
		if score<best_score:
			best_score = score
			locked_target = p

func pick_touch_intent(point: Vector2) -> Dictionary:
	var result := {"kind":"world","slot":-1}
	var best_distance := INF
	for p in players:
		if not p.visible or p.penalty>0 or p.down_time>0: continue
		if p==selected and camera_mode!=CameraMode.FOLLOW: continue
		var base := p.global_position+Vector3.UP*(p.jump_height+.10)
		var top := base+Vector3.UP*(2.15*p.body_dimensions.y)
		if camera.is_position_behind(base) or camera.is_position_behind(top): continue
		var a := camera.unproject_position(base)
		var b := camera.unproject_position(top)
		var nearest_point := Geometry2D.get_closest_point_to_segment(point,a,b)
		var distance := point.distance_to(nearest_point)
		var tolerance := clampf(a.distance_to(b)*.24,22,100)
		if distance<=tolerance:
			var score := distance/tolerance+camera.global_position.distance_to(base)*.002
			if score<best_distance:
				best_distance = score
				var height := (nearest_point-a).dot(b-a)/maxf(1,(b-a).length_squared())
				var kind := ("self_leg" if height<.47 else "self_upper") if p==selected else ("mate" if p.team==selected.team else "rival")
				result = {"kind":kind,"slot":p.slot}
	return result

func process_touch_gestures() -> void:
	var gestures := hud.take_gestures()
	if rules.phase not in [FutsalRules.Phase.FOOTBALL,FutsalRules.Phase.DUEL] or selected==null: return
	for gesture: Dictionary in gestures:
		last_touch_gesture = "hold" if bool(gesture["hold"]) else "tap"
		touch_gesture_count += 1
		var intent: Dictionary = gesture.get("intent",{})
		var kind := str(intent.get("kind","world"))
		last_touch_intent = kind
		var slot := int(intent.get("slot",-1))
		if hud.has_ball and rules.phase==FutsalRules.Phase.FOOTBALL and kind.begins_with("self_"):
			if not bool(gesture["hold"]) and kind=="self_leg": hud.pending["shoot"] = true
			continue
		if not bool(gesture["hold"]) and kind.begins_with("self_"):
			var nearby := closest_rival(selected)
			if nearby!=null and flat(nearby.global_position-selected.global_position).length()<=2.25:
				locked_target = nearby
			if kind=="self_leg": hud.pending["touch_leg"] = true
			else:
				touch_upper_count += 1
				hud.pending["headbutt" if touch_upper_count%2==1 else "light"] = true
			continue
		if kind=="mate":
			if not bool(gesture["hold"]) and rules.phase==FutsalRules.Phase.FOOTBALL:
				touch_pass_slot = slot
				hud.pending["pass"] = true
			continue
		if kind=="world" and not bool(gesture["hold"]):
			continue
		var rival: FutsalAthlete = players[slot] if kind=="rival" and slot>=0 and slot<players.size() else null
		if rival==null and valid_lock(locked_target): rival = locked_target
		if rival==null:
			var nearby := closest_rival(selected)
			if nearby!=null and flat(nearby.global_position-selected.global_position).length()<=2.25:
				rival = nearby
		if not valid_lock(rival): continue
		locked_target = rival
		var distance := flat(rival.global_position-selected.global_position).length()
		if bool(gesture["hold"]):
			if distance<=1.55: hud.pending["grab"] = true
		elif distance<=2.25:
			var now := Time.get_ticks_msec()
			if touch_last_slot==rival.slot and now-touch_last_time<900: touch_combo += 1
			else: touch_combo = 1
			touch_last_slot = rival.slot
			touch_last_time = now
			hud.pending["fight_heavy" if touch_combo%3==0 or selected.jump_height>.22 else "light"] = true

func try_held_grab(p: FutsalAthlete, duel: bool) -> void:
	if p==null or not hud.grab_held() or p.cooldown>0 or p.grab_prepare_target>=0: return
	var rival := attack_target(p,duel)
	if not duel and (rival==null or flat(rival.global_position-p.global_position).length()>1.55): rival = closest_rival(p)
	if rival==null or flat(rival.global_position-p.global_position).length()>1.55: return
	p.facing = flat(rival.global_position-p.global_position).normalized()
	begin_grab(p,rival)

func begin_grab(p: FutsalAthlete, target: FutsalAthlete) -> bool:
	if p.cooldown>0 or p.stunned>0 or p.down_time>0 or p.jump_height>0 or p.stamina<24 or p.grapple_by>=0 or p.grapple_target>=0 or p.grab_prepare_target>=0: return false
	if target==null or target.team==p.team or target.penalty>0 or target.down_time>0 or target.dodge_window>0 or target.jump_height>.22 or target.grapple_by>=0 or target.grapple_target>=0: return false
	var offset := flat(target.global_position-p.global_position)
	if offset.length()>1.55 or (offset.length_squared()>.001 and p.facing.dot(offset.normalized())<-.1): return false
	p.stamina -= 24
	p.cooldown = 1.8
	p.grab_prepare_time = .4
	p.grab_prepare_target = target.slot
	p.action("grapple",.4)
	return true

func commit_grab(p: FutsalAthlete, target: FutsalAthlete) -> void:
	if target.penalty>0 or target.down_time>0 or target.dodge_window>0 or target.jump_height>.22 or target.grapple_by>=0 or target.grapple_target>=0: return
	var offset := flat(target.global_position-p.global_position)
	if offset.length()>1.55: return
	if target.blocking or (target==selected and local_guard()):
		if target.guard_lock<=0 and target.guard_energy>=22:
			target.guard_energy -= 22
			target.guard_delay = .85
			p.stunned = .55
			p.impulse -= offset.normalized()*3
			p.action("hit",.35)
			impact_effect(target.global_position+Vector3.UP*1.2,true)
			return
	var direction := offset.normalized()
	if direction.length_squared()<.001: direction = p.facing
	var approach := maxf(0,offset.length()-p.contact_radius()-target.contact_radius()-.10)
	p.global_position += direction*approach
	var variant: String = ["slam","nelson","toss","trip","toss"][p.grapple_count%5]
	p.grapple_count += 1
	p.grapple_variant = variant
	p.grapple_duration = 1.35 if variant=="toss" else (1.15 if variant in ["slam","nelson"] else .95)
	p.grapple_time = p.grapple_duration
	p.grapple_target = target.slot
	p.grapple_direction = direction
	p.grapple_origin = p.global_position
	p.grapple_victim_origin = target.global_position
	p.grapple_progress = 0
	p.facing = direction
	target.facing = direction
	p.visual.rotation.y = atan2(direction.x,direction.z)
	target.visual.rotation.y = atan2(direction.x,direction.z)
	p.blocking = false
	target.blocking = false
	target.grapple_by = p.slot
	target.velocity = Vector3.ZERO
	p.action(variant,p.grapple_duration)
	target.grapple_variant = variant
	target.grapple_progress = 0
	var victim_clip: String = {"slam":"slammed","nelson":"nelsoned","toss":"tossed","trip":"tripped"}[variant]
	target.action(victim_clip,p.grapple_duration)

func move_grapple_pair(p: FutsalAthlete, target: FutsalAthlete, progress: float) -> void:
	var direction := p.grapple_direction
	var side := direction.cross(Vector3.UP)
	var windup := sin(PI*clampf(progress/.38,0,1))
	var travel := smoothstep(.18,.98,progress)
	var advance := 1.15
	var lateral := .25
	var step := .08*windup
	match p.grapple_variant:
		"nelson":
			advance = .75
			lateral = .70
			step = -.12*travel
		"toss":
			advance = 2.10
			lateral = .18
			step = .10*windup-.18*travel
		"trip":
			advance = .65
			lateral = .80
			step = -.22*travel
	p.global_position = p.grapple_origin+direction*step
	target.global_position = p.grapple_victim_origin+(direction*advance+side*lateral)*travel
	var duel := rules.phase==FutsalRules.Phase.DUEL
	FutsalContacts.constrain(p,Vector2(p.global_position.x,p.global_position.z),duel)
	FutsalContacts.constrain(target,Vector2(target.global_position.x,target.global_position.z),duel)

func tick_grapples(delta: float) -> void:
	for p in players:
		if p.grab_prepare_target<0: continue
		p.grab_prepare_time = maxf(0,p.grab_prepare_time-delta)
		if p.grab_prepare_time>0: continue
		var target := players[p.grab_prepare_target]
		p.grab_prepare_target = -1
		if p.stunned<=0 and p.down_time<=0 and p.grapple_by<0 and p.grapple_target<0:
			commit_grab(p,target)
	for p in players:
		if p.grapple_target<0: continue
		p.grapple_time = maxf(0,p.grapple_time-delta)
		var target := players[p.grapple_target]
		p.grapple_progress = 1-p.grapple_time/maxf(.01,p.grapple_duration)
		target.grapple_progress = p.grapple_progress
		if target.grapple_by==p.slot: move_grapple_pair(p,target,p.grapple_progress)
		if p.grapple_time>0: continue
		if target.grapple_by==p.slot:
			target.grapple_by = -1
			target.receive_throw(p.grapple_direction,p.grapple_variant)
			impact_effect(target.global_position+Vector3.UP*.6,true)
			audio.play_sound("hit")
		p.grapple_target = -1
		p.grapple_progress = 0
		p.action_remaining = 0

func attack_target(p: FutsalAthlete, duel: bool) -> FutsalAthlete:
	if duel: return away_fighter if p.team==0 else home_fighter
	if p==selected and valid_lock(locked_target): return locked_target
	return closest_rival(p)

func online_step(delta: float) -> void:
	var move := player_movement()
	var duel := rules.phase == FutsalRules.Phase.DUEL
	var light := hud.pressed("light")
	var heavy := hud.pressed("heavy")
	var shoot := hud.pressed("shoot")
	var pass_ball := hud.pressed("pass")
	var pass_slot := touch_pass_slot if pass_ball else -1
	touch_pass_slot = -1
	online.submit({"x":move.x,"z":move.z,"guard":local_guard(),"sprint":hud.sprinting(),
		"jump":hud.pressed("jump"),"grab":hud.pressed("grab"),"grabHeld":hud.grab_held(),"targetSlot":locked_target.slot if locked_target!=null else -1,
		"headbutt":hud.pressed("headbutt"),"touchLeg":hud.pressed("touch_leg"),"passSlot":pass_slot,
		"fightHeavy":hud.pressed("fight_heavy"),
		"light":light or (duel and pass_ball),"heavy":heavy or (duel and shoot),
		"shoot":shoot and not duel,"pass":pass_ball and not duel,"dodge":hud.pressed("dodge"),
		"special":hud.pressed("special"),"switch":hud.pressed("switch")},delta)
	if online.latest.is_empty(): return
	var state := online.latest
	var slot := clampi(int(state.get("slot",0)),0,9)
	var next_phase := int(state.get("phase",0))
	var snap := next_phase != online_phase
	online_phase = next_phase
	online_tick = int(state.get("tick",0))
	if selected != players[slot]:
		if selected != null: selected.set_selected(false)
		selected = players[slot]
		locked_target = null
		selected.set_selected(true)
		if camera_mode == CameraMode.FOLLOW:
			camera_yaw = atan2(selected.facing.x,selected.facing.z)
			camera_snap = true
	match next_phase:
		0: rules.phase = FutsalRules.Phase.FOOTBALL
		1: rules.phase = FutsalRules.Phase.CELEBRATION
		2: rules.phase = FutsalRules.Phase.DUEL
		3: rules.phase = FutsalRules.Phase.RESTART
		4: rules.phase = FutsalRules.Phase.FINISHED
	rules.clock = float(state.get("clock",180))
	rules.phase_time = float(state.get("phaseTime",0))
	var score_data: Array = state.get("score",[0,0])
	if score_data.size() == 2:
		if int(score_data[0]) != rules.score[0] or int(score_data[1]) != rules.score[1]: audio.play_sound("goal")
		rules.score[0] = int(score_data[0])
		rules.score[1] = int(score_data[1])
	var scorer_slot := int(state.get("scorer",-1))
	var rival_slot := int(state.get("challenger",-1))
	scorer = players[scorer_slot] if scorer_slot>=0 and scorer_slot<10 else null
	challenger = players[rival_slot] if rival_slot>=0 and rival_slot<10 else null
	home_fighter = null
	away_fighter = null
	if scorer != null and challenger != null:
		home_fighter = scorer if scorer.team == 0 else challenger
		away_fighter = challenger if scorer.team == 0 else scorer
	var entries: Array = state.get("players",[])
	for entry: Variant in entries:
		if not entry is Dictionary: continue
		var index := int(entry.get("slot",-1))
		if index<0 or index>=10: continue
		var p := players[index]
		var model := str(entry.get("model",PLAYER_IDS[index]))
		if model in PLAYER_IDS or model in ["frigolito","chrille","henrik","jens"]:
			var asset := ("frigolito-blue" if p.team == 0 else "frigolito-red") if model == "frigolito" else model
			if p.render_model != asset: p.load_model(asset)
		var target := Vector3(float(entry.get("x",0)),0,float(entry.get("z",0)))
		p.global_position = target if snap or p.global_position.distance_to(target)>3 else p.global_position.lerp(target,minf(1,delta*16))
		p.facing = Vector3(float(entry.get("fx",1)),0,float(entry.get("fz",0))).normalized()
		if p.facing.length_squared()>.1:
			p.visual.rotation.y = lerp_angle(p.visual.rotation.y,atan2(p.facing.x,p.facing.z),1 if snap else minf(1,delta*18))
		p.health = float(entry.get("hp",100))
		p.stamina = float(entry.get("stamina",100))
		p.guard_energy = float(entry.get("guardEnergy",100))
		p.guard_lock = float(entry.get("guardLock",0))
		p.jump_height = float(entry.get("jumpHeight",0))
		p.network_can_slide = bool(entry.get("canSlide",false))
		p.slide_time = float(entry.get("slideTime",0))
		p.slide_recovery = float(entry.get("slideRecovery",0))
		p.grapple_target = int(entry.get("grappleTarget",-1))
		p.grapple_by = int(entry.get("grappleBy",-1))
		p.grapple_variant = str(entry.get("grappleVariant","slam"))
		p.grapple_progress = float(entry.get("grappleProgress",0))
		p.grab_prepare_time = float(entry.get("grabPrepareTime",0))
		p.grab_prepare_target = int(entry.get("grabPrepareTarget",-1))
		p.penalty = float(entry.get("penalty",0))
		p.ability_cooldown = float(entry.get("boostCooldown",0))
		var human_name := str(entry.get("name",""))
		p.display_name = human_name if bool(entry.get("human",false)) and not human_name.is_empty() else model.capitalize()
		if p.label.text != p.display_name: p.label.text = p.display_name
		var present := p.penalty <= 0 and (next_phase not in [2,3] or p == home_fighter or p == away_fighter)
		if p.visible != present:
			p.set_present(present)
			p.collision_layer = 0
			p.collision_mask = 0
		p.selected_ring.visible = p == selected and present
		p.stunned = float(entry.get("stun",0))
		p.down_time = float(entry.get("downTime",0))
		p.down_duration = float(entry.get("downDuration",0))
		p.thrown_fall = bool(entry.get("thrownFall",false))
		p.fall_direction = float(entry.get("fallDir",-1))
		p.hit_sequence = int(entry.get("hitSeq",0))
		var clip := str(entry.get("clip","idle"))
		p.air_attack = clip == "jumpkick"
		p.update_reaction_pose(delta)
		if clip == "fall":
			p.play_clip("hit" if p.down_duration-p.down_time < .22 else "idle")
		elif clip != p.current_animation:
			var duration := float(entry.get("clipTime",0))
			if duration > 0 and clip not in ["idle","run","block"]: p.action(clip,duration)
			else: p.play_clip(clip)
	var ball_data: Dictionary = state.get("ball",{})
	ball.last_touch = int(ball_data.get("last",-1))
	ball.carrier_slot = int(ball_data.get("carrier",-1))
	var ball_target := Vector3(float(ball_data.get("x",0)),.22,float(ball_data.get("z",0)))
	ball.global_position = ball_target if snap else ball.global_position.lerp(ball_target,minf(1,delta*20))
	ball.visible = next_phase != 2 and next_phase != 3

func apply_render_quality(reduced: bool) -> void:
	if low_quality == reduced: return
	low_quality = reduced
	get_viewport().scaling_3d_scale = .72 if reduced else 1.0
	var key := arena.get_node_or_null("CourtKeyLight") as DirectionalLight3D
	if key != null: key.shadow_enabled = not reduced

func _process(delta: float) -> void:
	if quality_override >= 0: return
	if quality_warmup > 0:
		quality_warmup -= delta
		return
	if delta > .25:
		quality_elapsed = 0
		quality_frames = 0
		return
	quality_elapsed += delta
	quality_frames += 1
	if quality_elapsed < 2: return
	var fps := float(quality_frames)/quality_elapsed
	quality_elapsed = 0
	quality_frames = 0
	quality_bad_windows = quality_bad_windows+1 if fps < 44 else 0
	quality_good_windows = quality_good_windows+1 if fps > 56 else 0
	if quality_bad_windows >= 2:
		apply_render_quality(true)
		quality_bad_windows = 0
	elif quality_good_windows >= 4:
		apply_render_quality(false)
		quality_good_windows = 0

func local_guard() -> bool:
	return hud.down("guard") or guard_tap_time>0

func _physics_process(delta: float) -> void:
	guard_tap_time = maxf(0,guard_tap_time-delta)
	if hud.pressed("guard_tap"): guard_tap_time = .45
	if hud.pressed("leave") and OS.has_feature("web"):
		JavaScriptBridge.eval("location.href='/fight-club/lobby'")
		return

	if hud.pressed("camera"):
		camera_mode = CameraMode.BROADCAST if camera_mode != CameraMode.BROADCAST else CameraMode.FOLLOW
		camera_snap = true
		if selected != null: camera_yaw = atan2(selected.facing.x,selected.facing.z)
	if hud.pressed("watch"):
		watch_slot = (watch_slot+1)%players.size()
		camera_mode = CameraMode.WATCH
		camera_snap = true
		if camera_mode == CameraMode.WATCH:
			camera_yaw = atan2(players[watch_slot].facing.x,players[watch_slot].facing.z)
	camera_yaw -= hud.camera_drag
	if absf(hud.camera_drag)>.001: camera_recenter_delay = 4
	hud.camera_drag = 0
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var orbit: float = Input.get_joy_axis(pads[0],JOY_AXIS_RIGHT_X)
		if absf(orbit)>0.18:
			camera_yaw -= orbit*delta*2.1
			camera_recenter_delay = 4
	if player_movement().length_squared()>.04:
		camera_recenter_delay = maxf(camera_recenter_delay,.65) if camera_recenter_delay<3 else camera_recenter_delay
	else:
		camera_recenter_delay = maxf(0,camera_recenter_delay-delta)
		if camera_recenter_delay<=0 and camera_mode==CameraMode.FOLLOW and selected!=null:
			camera_yaw = lerp_angle(camera_yaw,atan2(selected.facing.x,selected.facing.z),minf(1,delta*2.2))
	camera_shake = move_toward(camera_shake,0,delta*1.8)
	if hud.pressed("restart"):
		get_tree().reload_current_scene()
		return
	if hud.pressed("quality"):
		quality_override = 1 if quality_override < 0 else (0 if quality_override == 1 else -1)
		if quality_override >= 0: apply_render_quality(quality_override == 1)
	hud.has_ball = controls_ball(selected,hud.has_ball)
	process_touch_gestures()
	update_target_lock()
	if online != null:
		online_step(delta)
		update_camera(delta)
		update_hud()
		if not online.connected:
			hud.message = "MULTIPLAYER"
			hud.submessage = online.status+" · ESC för att lämna"
		else:
			hud.profile_status = online.status
		publish_smoke()
		return
	var previous_positions := FutsalContacts.positions(players)
	if rules.phase in [FutsalRules.Phase.FOOTBALL,FutsalRules.Phase.DUEL]: tick_grapples(delta)
	for p in players: p.tick_reaction(delta,rules.phase == FutsalRules.Phase.DUEL)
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
	if rules.phase == FutsalRules.Phase.FOOTBALL or rules.phase == FutsalRules.Phase.DUEL:
		FutsalContacts.resolve(players,previous_positions,rules.phase == FutsalRules.Phase.DUEL)
	update_camera(delta)
	update_hud()
	publish_smoke()

func publish_smoke() -> void:
	if not smoke_enabled: return
	smoke_timer -= get_physics_process_delta_time()
	if smoke_timer > 0: return
	smoke_timer = .1
	var positions: Array = []
	for p in players: positions.append([p.global_position.x,p.global_position.z])
	var touch_points: Array = []
	var intent_points: Array = []
	for p in players:
		if not p.visible or p.penalty>0: continue
		for height: float in ([.23,.74] if p==selected else [.55]):
			var probe := p.global_position+Vector3.UP*(.10+2.15*p.body_dimensions.y*height+p.jump_height)
			if camera.is_position_behind(probe): continue
			var screen_probe := camera.unproject_position(probe)
			if screen_probe.y<=125 or not Rect2(Vector2.ZERO,hud.size).has_point(screen_probe): continue
			var intent := pick_touch_intent(screen_probe)
			if int(intent.get("slot",-1))==p.slot:
				intent_points.append({"kind":intent["kind"],"x":screen_probe.x,"y":screen_probe.y})
		if not valid_lock(p): continue
		var point := p.global_position+Vector3.UP*(1.15*p.body_dimensions.y+p.jump_height)
		if camera.is_position_behind(point): continue
		var screen := camera.unproject_position(point)
		if screen.y>125 and Rect2(Vector2.ZERO,hud.size).has_point(screen):
			touch_points.append({"slot":p.slot,"x":screen.x,"y":screen.y})
	var state := {"phase":rules.phase,"clock":rules.clock,"players":players.size(),
		"viewport":[hud.size.x,hud.size.y],"buttons":hud.button_specs().map(func(button: Dictionary): return {"id":button["id"],"x":button["at"].x,"y":button["at"].y}),
		"x":selected.global_position.x,"z":selected.global_position.z,"selected":selected.slot,
		"health":selected.health,"guardEnergy":selected.guard_energy,"jumpHeight":selected.jump_height,
		"target":locked_target.slot if locked_target!=null else -1,"grappleTarget":selected.grapple_target,
		"score":rules.score,"positions":positions,"touchPoints":touch_points,"intentPoints":intent_points,
		"lastGesture":last_touch_gesture,"lastIntent":last_touch_intent,"grabHeld":hud.grab_held(),"grabWarning":hud.grab_warning,
		"guardTapTime":guard_tap_time,"lastButton":hud.last_touch_button,"guarding":selected.blocking,
		"lastTouch":[hud.last_touch_position.x,hud.last_touch_position.y],
		"gestureCount":touch_gesture_count,"online":online!=null and online.connected,
		"tick":online_tick,"animation":selected.current_animation,"camera":hud.camera_name,"fps":Engine.get_frames_per_second(),"lowQuality":low_quality,
		"networkStatus":online.status if online!=null else "offline"}
	JavaScriptBridge.eval("window.__inkastarnaSmoke = "+JSON.stringify(state))

func football_step(delta: float) -> void:
	ball.claim_lock = maxf(0,ball.claim_lock-delta)
	if ball.carrier_slot >= 0:
		var carrier := players[ball.carrier_slot]
		if carrier.penalty > 0 or carrier.down_time > 0 or ball_distance(carrier)>1.85 or ball.global_position.y>.9:
			ball.release()
	football_contact_timer = maxf(0,football_contact_timer-delta)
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
	var move := player_movement()
	var chaser_home := FutsalAI.nearest(ball.global_position,players,0)
	var chaser_away := FutsalAI.nearest(ball.global_position,players,1)
	var human_pass := hud.pressed("pass")
	# The X gamepad button maps to pass in football and punch in a duel.
	var human_shoot := hud.pressed("shoot")
	var human_light := hud.pressed("light")
	var human_heavy := hud.pressed("heavy")
	var human_fight_heavy := hud.pressed("fight_heavy")
	var human_leg := hud.pressed("touch_leg")
	var human_headbutt := hud.pressed("headbutt")
	var human_dodge := hud.pressed("dodge")
	var human_special := hud.pressed("special")
	for p in players:
		if p.penalty > 0 or p.grapple_by>=0 or p.grapple_target>=0: continue
		var intent: Vector3
		if p == selected:
			intent = move
			p.drive(intent,hud.sprinting(),local_guard(),delta)
			resolve_slide(p)
			if valid_lock(locked_target) and p.slide_time<=0: p.face_target(locked_target,delta)
			var wants_slide := p.can_slide(move) and (human_heavy or human_leg or human_fight_heavy)
			if wants_slide and not hud.has_ball and p.slide_time <= 0: p.queue_slide(move)
			if hud.has_ball or not p.can_slide(move): p.slide_request = 0
			var sliding := p.consume_slide(delta)
			sliding = sliding or p.slide_request > 0 or p.slide_time > 0
			if hud.pressed("jump"): p.jump()
			if hud.pressed("grab"): begin_grab(p,attack_target(p,false))
			try_held_grab(p,false)
			if human_special and p.activate_boost():
				announce("SUPER!",p.ability_id if not p.ability_id.is_empty() else "Arcade speed boost",1.3)
			if human_shoot: kick_ball(p,false)
			if human_pass:
				kick_ball(p,true,18.0,touch_pass_slot)
				touch_pass_slot = -1
			if human_leg and not sliding:
				if not kick_ball(p,false): perform_attack(p,true,false)
			if human_headbutt: perform_attack(p,true,false,"headbutt")
			if human_light and not human_pass: perform_attack(p,false,false)
			if human_fight_heavy and not sliding: perform_attack(p,true,false)
			if human_heavy and not sliding:
				if not kick_ball(p,false,9.0):
					perform_attack(p,true,false)
			if human_shoot and p.jump_height > .22 and ball_distance(p)>1.42:
				perform_attack(p,true,false)
			if human_dodge: p.dodge(intent)
		else:
			intent = FutsalAI.football_intent(p,ball.global_position,chaser_home if p.team==0 else chaser_away)
			p.drive(intent,p == chaser_away or p == chaser_home,false,delta)
			if football_contact_timer <= 0 and p.cooldown <= 0 and ball_distance(p)<2.3:
				var rival := closest_rival(p)
				if rival != null and flat(rival.global_position-p.global_position).length()<1.6:
					perform_attack(p,p.slot%3==0,false)
					football_contact_timer = .7
			if p.cooldown <= 0 and ball_distance(p)<0.98 and possession_lock<=0:
				var own_goal: bool = absf(ball.global_position.x) > 9.0 and signf(ball.global_position.x) == (-1.0 if p.team==0 else 1.0)
				var attack_goal: bool = absf(p.global_position.x)>5.5 and signf(p.global_position.x)==(1.0 if p.team==0 else -1.0)
				if p.keeper or own_goal or attack_goal:
					kick_ball(p,false,15.0 if p.keeper else 18.0)
				elif p.team==1 and p==chaser_away and ball.linear_velocity.length()<2.0:
					kick_ball(p,true)
		if p == selected or p == chaser_home or p == chaser_away or p.slot == ball.carrier_slot:
			dribble(p,intent,delta)

func resolve_slide(p: FutsalAthlete) -> void:
	if p.slide_time <= 0 or p.stunned > 0: return
	var offset_ball := flat(ball.global_position-p.global_position)
	if not p.slide_ball_hit and possession_lock <= 0 and offset_ball.length()<1.45 and offset_ball.dot(p.slide_direction)>-.15 and ball.global_position.y<1.1:
		if ball.carrier_slot < 0:
			p.slide_ball_hit = true
			ball.strike(p.slide_direction,13.0,.12,p.slot)
			possession_lock = .25
		elif steal_ball(p,players[ball.carrier_slot]):
			p.slide_ball_hit = true
	if p.slide_hit: return
	for target in players:
		if target.team==p.team or target.penalty>0 or target.down_time>0 or target.dodge_window>0 or target.jump_height>.5 or target.grapple_by>=0 or target.grapple_target>=0: continue
		var offset := flat(target.global_position-p.global_position)
		if offset.length()>1.75 or offset.dot(p.slide_direction)<-.1 or absf(offset.cross(p.slide_direction).y)>1.0: continue
		p.slide_hit = true
		var blocked := false
		if target.blocking and target.facing.dot(-p.slide_direction)>.1:
			target.guard_delay = .85
			blocked = target.guard_energy >= 22
			target.guard_energy = maxf(0,target.guard_energy-22)
			if not blocked or target.guard_energy<=0:
				target.guard_lock = 2.4
				target.blocking = false
		target.receive_hit(19+p.tackle_rating,p.slide_direction*7,true,blocked)
		if not blocked: steal_ball(p,target)
		if not blocked and target.down_time<=0:
			target.knock_down()
			target.down_duration = 1.15
			target.down_time = 1.15
			target.stunned = 1.15
			target.jump_height = .12
			target.jump_velocity = 3.2
		audio.play_sound("hit")
		return

func dribble(p: FutsalAthlete, direction: Vector3, delta: float) -> void:
	if possession_lock > 0 or p.cooldown > 0 or p.stunned > 0 or ball.global_position.y > 0.7:
		return
	if ball.carrier_slot >= 0 and ball.carrier_slot != p.slot: return
	if ball.carrier_slot < 0 and (ball.claim_lock > 0 or flat(ball.linear_velocity).length()>18): return
	var diff := flat(ball.global_position-p.global_position)
	if diff.length() > (1.65 if ball.carrier_slot == p.slot else 1.12): return
	if ball.carrier_slot < 0 and diff.dot(p.facing)<-0.2: return
	var target := p.global_position+p.facing*0.78
	var desired := flat(target-ball.global_position)*7+p.facing*(3.2 if direction.length_squared()>=.04 else 0.0)
	var velocity := ball.linear_velocity
	var horizontal := flat(velocity).move_toward(desired.limit_length(7.5),delta*45)
	# Settle low incoming balls instead of carrying their bounce into the dribble.
	var vertical := 0.0 if ball.global_position.y < .48 else velocity.y
	ball.linear_velocity = Vector3(horizontal.x,vertical,horizontal.z)
	ball.claim(p.slot)

func steal_ball(p: FutsalAthlete, target: FutsalAthlete) -> bool:
	if target == null or target.team == p.team or ball.carrier_slot != target.slot or ball.claim_lock > 0: return false
	if ball_distance(p)>2.1: return false
	if target.blocking and target.facing.dot(flat(p.global_position-target.global_position).normalized())>.1: return false
	var at := p.global_position+p.facing*.78
	ball.reset(Vector3(at.x,.23,at.z))
	ball.claim(p.slot)
	ball.claim_lock = .35
	ball.linear_velocity = p.facing*3.2
	return true

func controls_ball(p: FutsalAthlete, _was_controlled: bool = false) -> bool:
	if p == null or not p.visible or p.penalty > 0 or rules.phase != FutsalRules.Phase.FOOTBALL: return false
	return ball.carrier_slot == p.slot

func ball_distance(p: FutsalAthlete) -> float:
	return flat(ball.global_position-p.global_position).length()

func kick_ball(p: FutsalAthlete, passing: bool, power: float = 18.0, pass_slot: int = -1) -> bool:
	if ball.carrier_slot >= 0 and ball.carrier_slot != p.slot:
		var offset := flat(ball.global_position-p.global_position)
		if offset.length() <= 1.42 and offset.dot(p.facing) > -.1 and p.jump_height <= 1.3 and ball.global_position.y <= 1.3 and p.cooldown <= 0 and p.stunned <= 0:
			if steal_ball(p,players[ball.carrier_slot]):
				p.cooldown = .35
				p.action("kick",.4)
				audio.play_sound("kick")
				return true
		return false
	if p.jump_height>1.3 or ball_distance(p)>1.42 or ball.global_position.y>1.3 or p.cooldown>0 or possession_lock>0 or p.stunned>0: return false
	var attack_x: float = 1 if p.team==0 else -1
	var target := Vector3(attack_x*13.9,0,clampf(p.global_position.z*0.12,-0.9,0.9))
	if passing:
		var best: FutsalAthlete = null
		var rank: float = -INF
		if pass_slot>=0 and pass_slot<players.size():
			var requested := players[pass_slot]
			if requested!=p and requested.team==p.team and requested.penalty<=0: best = requested
		for teammate in players:
			if pass_slot>=0 and best!=null: break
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
	locked_target = null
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

func perform_attack(p: FutsalAthlete, heavy: bool, duel: bool, style: String = "") -> void:
	var target: FutsalAthlete = attack_target(p,duel)
	var defended := target != null and target.blocking and target.facing.dot(flat(p.global_position-target.global_position).normalized())>.1
	if FutsalCombat.attack(p,target,heavy,duel,style):
		if not duel and not defended: steal_ball(p,target)
		audio.play_sound("hit")
		camera_shake = 0.28 if heavy else 0.12
		impact_effect(target.global_position+Vector3.UP*1.25,heavy)
		if not duel:
			announce("CONTACT!",p.display_name+" creates space",0.55)

func begin_goal(side: int) -> void:
	if not rules.record_goal(side): return
	locked_target = null
	for p in players:
		p.grapple_time = 0
		p.grapple_target = -1
		p.grapple_by = -1
		p.grab_prepare_target = -1
		p.grab_prepare_time = 0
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
	locked_target = null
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
	var move := player_movement()
	var home_free := home_fighter.grapple_by<0 and home_fighter.grapple_target<0
	var away_free := away_fighter.grapple_by<0 and away_fighter.grapple_target<0
	if home_free:
		home_fighter.drive(move,hud.sprinting(),local_guard(),delta)
		if valid_lock(locked_target): home_fighter.face_target(locked_target,delta)
		if hud.pressed("jump"): home_fighter.jump()
	ai_attack_timer-=delta
	var gap: Vector3=flat(home_fighter.global_position-away_fighter.global_position)
	var ai_move := FutsalAI.duel_intent(away_fighter,home_fighter)
	var guard: bool = gap.length()<1.8 and home_fighter.action_remaining>0 and ai_attack_timer>0.15
	if away_free: away_fighter.drive(ai_move,false,guard,delta)
	if away_free: away_fighter.facing=gap.normalized()
	if home_free and move.length_squared()<0.04 and home_fighter.action_remaining<=0: home_fighter.facing=-gap.normalized()
	if home_free:
		if hud.pressed("grab"): begin_grab(home_fighter,away_fighter)
		try_held_grab(home_fighter,true)
		if hud.pressed("headbutt"): perform_attack(home_fighter,true,true,"headbutt")
		if hud.pressed("touch_leg"): perform_attack(home_fighter,true,true)
		if hud.pressed("light") or hud.pressed("pass"): perform_attack(home_fighter,false,true)
		if hud.pressed("heavy") or hud.pressed("shoot") or hud.pressed("fight_heavy"): perform_attack(home_fighter,true,true)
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
	loser.knock_down()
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
	locked_target = null
	ball.visible=true
	ball.collision_layer=4
	ball.collision_mask=1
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
	var blend: float = 1.0 if camera_snap else minf(1,delta*9)
	camera_snap = false
	if camera_mode == CameraMode.BROADCAST:
		hud.camera_name = "BROADCAST"
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 23
		var center := Vector3(clampf(ball.global_position.x*0.18,-2.1,2.1),0,0)
		if rules.phase == FutsalRules.Phase.DUEL and home_fighter != null and away_fighter != null:
			center = (home_fighter.global_position+away_fighter.global_position)*0.5+Vector3.UP*.8
			camera.size = 7.6
		camera.position = camera.position.lerp(center+Vector3(0,20,20) if camera.size>10 else center+Vector3(0,4.1,10.3),blend)
		camera_center = center
		camera.look_at(center,Vector3.UP)
		return
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	hud.camera_name = "WATCH" if camera_mode == CameraMode.WATCH else "FOLLOW"
	var focus: FutsalAthlete = players[watch_slot] if camera_mode == CameraMode.WATCH else selected
	if focus == null: return
	if not focus.visible and home_fighter != null: focus = home_fighter
	if not focus.visible: focus = selected
	if camera_mode == CameraMode.FOLLOW and valid_lock(locked_target):
		var toward := flat(locked_target.global_position-focus.global_position)
		if toward.length_squared()>.01:
			camera_yaw = lerp_angle(camera_yaw,atan2(toward.x,toward.z),minf(1,delta*8))
	var forward := Vector3(sin(camera_yaw),0,cos(camera_yaw))
	var target := focus.global_position+Vector3.UP*(1.22+focus.jump_height*.85)+forward*.85
	var desired := focus.global_position-forward*3.65+forward.cross(Vector3.UP)*.52+Vector3.UP*(1.95+focus.jump_height*.65)
	if rules.phase == FutsalRules.Phase.DUEL and home_fighter != null and away_fighter != null:
		var midpoint := (home_fighter.global_position+away_fighter.global_position)*.5
		var axis := flat(away_fighter.global_position-home_fighter.global_position).normalized()
		var side := axis.cross(Vector3.UP)
		if side.dot(-forward)<0: side = -side
		if side.length_squared()<.1: side = Vector3.BACK
		desired = midpoint+side*4.1+Vector3.UP*2.05-axis*1.0
		target = midpoint+Vector3.UP*1.12
	desired.x = clampf(desired.x,-16.1,16.1)
	desired.z = clampf(desired.z,-10.3,10.3)
	camera.position = camera.position.lerp(desired,blend)
	camera_center = camera_center.lerp(target,blend)
	if camera_shake>0:
		camera.position += Vector3(randf_range(-1,1),randf_range(-1,1),0)*camera_shake*.16
	camera.look_at(camera_center,Vector3.UP)
	for p in players:
		var obscures := p!=focus and (p.global_position+Vector3.UP*.9).distance_to(camera.position)<1.65
		p.visual.visible = not obscures
		p.label.visible = not obscures

func impact_effect(at: Vector3, heavy: bool) -> void:
	var effect := Node3D.new()
	add_child(effect)
	effect.global_position = at
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#ffe28b") if heavy else Color("#ffb54d")
	for i in range(8 if heavy else 5):
		var shard := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = .035
		mesh.height = .24 if heavy else .15
		mesh.radial_segments = 6
		mesh.rings = 3
		shard.mesh = mesh
		shard.material_override = material
		effect.add_child(shard)
		var angle := TAU*float(i)/(8 if heavy else 5)
		var direction := Vector3(cos(angle),sin(angle),randf_range(-.5,.5)).normalized()
		shard.position = direction*.12
		shard.basis = Basis(Quaternion(Vector3.UP,direction))
	var tween := effect.create_tween()
	tween.tween_property(effect,"scale",Vector3.ONE*.15,.22).from(Vector3.ONE*2.0)
	tween.tween_callback(effect.queue_free)

func update_hud() -> void:
	for p in players:
		p.possession_ring.visible = rules.phase == FutsalRules.Phase.FOOTBALL and p.visible and p.slot == ball.carrier_slot
	hud.grab_warning = 0
	hud.touch_guide.clear()
	if selected!=null and selected.visible and camera_mode==CameraMode.FOLLOW:
		var base := selected.global_position+Vector3.UP*(selected.jump_height+.10)
		var top := base+Vector3.UP*(2.15*selected.body_dimensions.y)
		if not camera.is_position_behind(base) and not camera.is_position_behind(top):
			if not hud.has_ball: hud.touch_guide = {"base":camera.unproject_position(base),"top":camera.unproject_position(top)}
	for p in players:
		if p.grab_prepare_target==selected.slot:
			hud.grab_warning = maxf(hud.grab_warning,p.grab_prepare_time)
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
		hud.slide_recovery=selected.slide_recovery
		hud.can_slide=(selected.slide_time > 0 or (selected.network_can_slide and player_movement().length() >= .65 if online != null else selected.can_slide(player_movement()))) and not hud.has_ball
		hud.health=selected.health
		hud.guard_energy=selected.guard_energy
		hud.guard_lock=selected.guard_lock
		hud.special=selected.ability_cooldown
	hud.target_name = locked_target.display_name if valid_lock(locked_target) else ""
	hud.target_health = locked_target.health if valid_lock(locked_target) else 100
	hud.fighter_indicators.clear()
	for p in players:
		if p==selected or not p.visible or (p.health>=99.9 and p!=locked_target): continue
		var above := p.global_position+Vector3.UP*(2.68*p.body_dimensions.y+p.jump_height)
		if camera.is_position_behind(above): continue
		var at := camera.unproject_position(above)
		if not Rect2(Vector2.ZERO,hud.size).has_point(at): continue
		var chest := camera.unproject_position(p.global_position+Vector3.UP*(1.15*p.body_dimensions.y+p.jump_height))
		hud.fighter_indicators.append({"at":at,"chest":chest,"health":p.health,"locked":p==locked_target,"enemy":selected==null or p.team!=selected.team})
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
