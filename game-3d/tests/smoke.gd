extends SceneTree

var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func run() -> void:
	var rules := FutsalRules.new()
	check(rules.goal_side(Vector3(13.3,.3,0)) == 0,"Home goal detected")
	check(rules.goal_side(Vector3(-13.3,.3,0)) == 1,"Away goal detected")
	check(rules.goal_side(Vector3(13.3,.3,2)) == -1,"Outside goal width")
	check(rules.goal_side(Vector3(13.3,3,0)) == -1,"Above crossbar")
	check(rules.record_goal(0),"First goal accepted")
	check(not rules.record_goal(0),"Duplicate goal rejected")
	check(rules.score[0] == 1,"Score remains one")
	rules.tick(1.0)
	check(rules.clock == 180.0,"Match clock pauses for celebrations")
	var packed := load("res://scenes/match.tscn") as PackedScene
	var game = packed.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	check(game.players.size() == 10,"Ten athletes instantiated")
	for p: FutsalAthlete in game.players:
		var hats := p.visual.find_children("SantaHatAttachment","BoneAttachment3D",true,false)
		check(hats.size() == 1,"Santa hat attached: "+p.model_id)
		if not hats.is_empty():
			var hat_height: float = hats[0].get_child(0).global_position.y-p.global_position.y
			check(hat_height > 1.65*p.body_dimensions.y and hat_height < 2.7*p.body_dimensions.y,"Santa hat at head: "+p.model_id)
		check(p.animation != null,"Imported animation player: "+p.model_id)
		var skeletons := p.visual.find_children("*","Skeleton3D",true,false)
		check(not skeletons.is_empty(),"Imported skeleton: "+p.model_id)
		if not skeletons.is_empty():
			var skeleton := skeletons[0] as Skeleton3D
			var head := skeleton.find_bone("Head")
			check(head >= 0,"Head bone: "+p.model_id)
			if head >= 0:
				check(skeleton.get_bone_pose_scale(head).is_equal_approx(p.face_scale(p.model_id)),"Face proportions: "+p.model_id)
		if p.animation != null:
			for clip: String in ["idle","run","punch","hook","kick","celebrate","block","dodge","hit","fall","slam","slammed","trip","tripped","jump","jumpkick","headbutt","headbutt_turn","uppercut","backfist","nelson","nelsoned","toss","tossed"]:
				check(p.animation.has_animation(clip),"Imported clip: "+p.model_id+"/"+clip)
	# Exercise real match state transitions and combat.
	# Resolve overlap and fast crossings using the same body sizes as the server.
	var first: FutsalAthlete = game.players[0]
	var second: FutsalAthlete = game.players[5]
	first.global_position = Vector3(1,0,0)
	second.global_position = Vector3(-1,0,0)
	var previous := FutsalContacts.positions(game.players)
	previous[0] = Vector2(-1,0)
	previous[5] = Vector2(1,0)
	FutsalContacts.resolve(game.players,previous,false)
	check(first.global_position.x < second.global_position.x,"Fast players cannot cross")
	check(first.global_position.distance_to(second.global_position) >= first.contact_radius()+second.contact_radius()-.001,"Bodies stay apart")
	first.reset_at(first.home)
	second.reset_at(second.home)
	second.receive_hit(30,Vector3.RIGHT*8,true)
	check(second.stunned > 0 and second.health == 70 and second.balance < 100,"Hit causes stagger and reduces health")
	second.receive_hit(40,Vector3.RIGHT*8,true)
	check(second.down_time == 0,"Health remains before knockdown")
	second.receive_hit(30,Vector3.RIGHT*8,true)
	check(is_equal_approx(second.down_time,5.4),"Zero health causes a longer knockdown")
	second.tick_reaction(.35)
	check(absf(second.visual.rotation.x)>1,"Knockdown has a visible pose")
	second.tick_reaction(5.1)
	check(second.down_time == 0 and absf(second.visual.rotation.x)<.01,"Player gets back up")
	second.reset_at(second.home)
	second.health = 100
	first.reset_at(Vector3(-.65,0,0))
	second.reset_at(Vector3(.65,0,0))
	first.facing = Vector3.RIGHT
	second.facing = Vector3.LEFT
	second.blocking = true
	second.guard_time = .3
	check(FutsalCombat.attack(first,second,true,false),"Guarded hit lands")
	check(second.health > 90 and second.guard_energy < 100,"Guard absorbs damage and consumes energy")
	first.reset_at(Vector3(-.65,0,0))
	for i in range(40): first.drive(Vector3.ZERO,false,true,.1)
	check(first.guard_energy <= 0 and first.guard_lock > 0 and not first.blocking,"Held guard becomes exhausted")
	for i in range(35): first.drive(Vector3.ZERO,false,false,.1)
	check(first.guard_energy > 50 and first.guard_lock == 0,"Guard recovers after release")
	first.reset_at(Vector3(-.65,0,0))
	second.reset_at(Vector3(.65,0,0))
	second.health = 100
	first.facing = Vector3.RIGHT
	game.locked_target = second
	check(game.attack_target(first,false) == second,"Target lock selects the rival")
	first.jump()
	first.drive(Vector3.ZERO,false,false,.15)
	check(first.jump_height > .22,"Jump rises")
	check(FutsalCombat.attack(first,second,true,false) and first.air_attack,"Airborne heavy attack kicks")
	check(second.down_time > 0 and second.jump_height > 0,"An unblocked flying kick launches the rival")
	first.reset_at(Vector3(-.65,0,0))
	second.reset_at(Vector3(.65,0,0))
	second.health = 100
	first.facing = Vector3.RIGHT
	check(first.start_slide(Vector3.RIGHT),"Slide starts with movement direction")
	game.resolve_slide(first)
	check(second.down_time > 0 and second.down_time <= 1.15,"Slide trips a nearby rival")
	var slide_health := second.health
	game.resolve_slide(first)
	check(second.health == slide_health,"A slide hits each rival once")
	first.reset_at(Vector3(-.65,0,0))
	first.facing = Vector3.RIGHT
	first.queue_slide(Vector3.ZERO)
	check(first.consume_slide(.016),"Slide starts using facing when the stick is released")
	for i in range(12): first.drive(Vector3.ZERO,false,false,.1)
	first.queue_slide(Vector3.ZERO)
	check(first.consume_slide(.016),"Slide can start again after recovery")
	first.stamina = 100
	check(game.ball.collision_layer == 4 and (first.collision_mask & game.ball.collision_layer) == 0,"Running cannot step onto the ball")
	game.rules.phase = FutsalRules.Phase.FOOTBALL
	game.ball.reset(first.global_position+Vector3(.7,.22,0))
	game.ball.claim(first.slot)
	check(game.controls_ball(first),"Ball carrier is recognized")
	game.update_hud()
	check(first.possession_ring.visible and not second.possession_ring.visible,"Only the carrier has a possession ring")
	game.hud.phase = FutsalRules.Phase.FOOTBALL
	game.hud.has_ball = true
	var ids: Array = game.hud.button_specs().map(func(button: Dictionary): return button["id"])
	check("shoot" in ids and "pass" in ids and not "slide" in ids and not "guard" in ids,"Ball controls hide fighting buttons")
	game.hud.has_ball = false
	ids = game.hud.button_specs().map(func(button: Dictionary): return button["id"])
	check("heavy" in ids and not "slide" in ids and "guard" in ids,"Kick replaces the separate slide button")
	first.reset_at(Vector3(-.65,0,0))
	second.reset_at(Vector3(.65,0,0))
	first.facing = Vector3.RIGHT
	second.facing = Vector3.LEFT
	second.blocking = true
	game.ball.reset(Vector3(0,.23,0))
	game.ball.claim(second.slot)
	check(not game.steal_ball(first,second),"A front block protects possession")
	second.blocking = false
	game.possession_lock = 0
	check(game.kick_ball(first,false) and game.ball.carrier_slot == first.slot,"A close kick steals possession")
	check(not game.steal_ball(second,first),"New possession has a short protection window")
	first.cooldown = 0
	check(game.kick_ball(first,false) and game.ball.carrier_slot == -1,"Shooting releases possession")
	game.update_hud()
	check(not first.possession_ring.visible,"The possession ring disappears on a shot")
	game.possession_lock = 0
	game.ball.reset(Vector3(0,.3,0))
	second.reset_at(second.home)
	first.reset_at(Vector3(-.65,0,0))
	second.reset_at(Vector3(.65,0,0))
	second.health = 100
	first.facing = Vector3.RIGHT
	check(game.begin_grab(first,second),"Close grab starts")
	check(first.grab_prepare_target == second.slot and first.grab_prepare_time <= .4,"Grab has a block window")
	game.tick_grapples(.4)
	check(first.grapple_target == second.slot and second.grapple_by == first.slot,"Both fighters are held")
	check(first.grapple_variant == "slam","First throw uses a slam")
	game.tick_grapples(1.15)
	check(second.down_time > 5.3 and second.health == 70,"Throw knocks down and deals damage")
	second.tick_reaction(5.41)
	check(second.down_time == 0 and second.health == 70,"Throw recovery retains remaining health")
	first.reset_at(Vector3(-.65,0,0))
	second.reset_at(Vector3(.65,0,0))
	first.facing = Vector3.RIGHT
	first.grapple_count = 2
	check(game.begin_grab(first,second),"Air grab starts")
	game.tick_grapples(.4)
	check(first.grapple_variant == "toss","Air toss selected")
	var toss_start := second.global_position
	game.tick_grapples(.35)
	second.update_reaction_pose(.1)
	check(second.global_position.x > toss_start.x+.4 and second.visual.position.y > 1,"Air toss lifts and moves the opponent")
	game.tick_grapples(.7)
	check(second.down_time > 5.3,"Air toss ends in a knockdown")
	game.locked_target = null
	first.reset_at(first.home)
	second.reset_at(second.home)
	second.health = 100
	var human: FutsalAthlete = game.players[0]
	var before: Vector3 = human.position
	human.drive(Vector3.RIGHT,false,false,.1)
	check(human.position.x > before.x,"Controllable movement")
	game.ball.reset(human.global_position+Vector3(.6,.2,0))
	check(game.kick_ball(human,false),"Shoot close ball")
	check(game.ball.linear_velocity.length()>5.0,"Ball receives velocity")
	game.begin_goal(0)
	check(game.rules.phase == FutsalRules.Phase.CELEBRATION,"Goal triggers celebration")
	game.begin_goal(0)
	check(game.rules.score[0] == 1,"Match duplicate guard")
	game.start_duel()
	check(game.rules.phase == FutsalRules.Phase.DUEL,"Duel starts")
	var a: FutsalAthlete = game.home_fighter
	var b: FutsalAthlete = game.away_fighter
	a.global_position=Vector3(-.6,0,0)
	b.global_position=Vector3(.6,0,0)
	a.facing=Vector3.RIGHT
	check(FutsalCombat.attack(a,b,true,true),"Heavy attack lands")
	check(b.health<100 and b.impulse.length()>0,"Health and knockback recorded")
	game.end_duel(b)
	check(b.penalty == 30.0,"Loser receives 30 second penalty")
	game.end_duel(a)
	check(a.penalty == 0.0,"Repeated penalty blocked")
	game.resume_football()
	check(not b.visible and b.penalty>0,"Excluded player stays absent")
	b.penalty=.01
	game.football_step(.02)
	check(b.visible and b.penalty==0.0,"Excluded player returns")
	# Let already-started one-shot audio finish before tearing down the headless engine.
	game.set_physics_process(false)
	await create_timer(0.7).timeout
	game.queue_free()
	await process_frame
	print("Inkastarna smoke test failures: ",failures)
	quit(1 if failures>0 else 0)
