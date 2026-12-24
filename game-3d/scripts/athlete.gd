class_name FutsalAthlete
extends CharacterBody3D

const HERO_STYLES := {
	"tony": ["parted", "#e4ad85", "#dfc58c"],
	"joel": ["buzzed", "#87513b", "#241a17"],
	"ahmet": ["bearded", "#bd855f", "#30211e"],
	"alexander": ["bearded", "#dbab86", "#513b29"],
	"teddy": ["slickback", "#e2b693", "#e4b85e"],
	"chrille": ["bearded", "#e6b994", "#8d5838"],
	"jesper": ["long", "#ddb18d", "#99723d"],
	"hampus": ["buzzed", "#d6a17b", "#43342e"],
	"henrik": ["slickback", "#e6b28c", "#7e5031"],
	"roger": ["bearded", "#d5a180", "#553b32"],
	"knug": ["bearded", "#d6a17b", "#60432e"],
	"martin": ["parted", "#e6b28c", "#684533"],
	"jens": ["slickback", "#e4ad85", "#49352a"],
	"frigolito-blue": ["bearded", "#e2b491", "#8d5033"],
	"frigolito-red": ["bearded", "#e2b491", "#8d5033"],
}
const HERO_DIMENSIONS := {
	"tony": Vector2(1.12,.91),
	"joel": Vector2(1.00,1.00),
	"ahmet": Vector2(1.42,1.14),
	"alexander": Vector2(.76,1.10),
	"teddy": Vector2(1.38,.96),
	"chrille": Vector2(1.16,1.03),
	"jesper": Vector2(.73,1.34),
	"hampus": Vector2(1.02,.92),
	"henrik": Vector2(1.08,.90),
	"roger": Vector2(1.25,.89),
	"knug": Vector2(1.40,1.06),
	"martin": Vector2(.76,1.03),
	"jens": Vector2(.96,.91),
	"frigolito-blue": Vector2(.76,1.10),
	"frigolito-red": Vector2(.76,1.10),
}
const FACE_DIMENSIONS := {
	"tony": Vector3(1.02,1.02,1.00),
	"joel": Vector3(0.94,1.05,1.03),
	"ahmet": Vector3(1.10,0.96,1.06),
	"alexander": Vector3(0.98,1.03,0.97),
	"teddy": Vector3(1.06,0.97,1.02),
	"chrille": Vector3(1.02,1.00,1.04),
	"jesper": Vector3(0.95,1.04,0.98),
	"hampus": Vector3(1.04,0.98,1.02),
	"henrik": Vector3(0.96,1.03,1.01),
	"roger": Vector3(1.08,0.98,1.04),
	"knug": Vector3(1.08,1.0,1.05),
	"martin": Vector3(.96,1.02,1.0),
	"jens": Vector3(1.0,1.01,1.0),
	"frigolito-blue": Vector3(0.94,1.04,1.00),
	"frigolito-red": Vector3(0.94,1.04,1.00),
}

var display_name: String = ""
var slot: int = 0
var team: int = 0
var keeper: bool = false
var home: Vector3
var speed_rating: int = 3
var acceleration_rating: int = 3
var size_rating: int = 3
var tackle_rating: int = 3
var ability_id: String = ""
var stamina: float = 100.0
var health: float = 100.0
var health_delay: float = 0.0
var guard_energy: float = 100.0
var guard_delay: float = 0.0
var guard_lock: float = 0.0
var jump_height: float = 0.0
var jump_velocity: float = 0.0
var air_attack: bool = false
var slide_request: float = 0
var slide_request_direction: Vector3 = Vector3.ZERO
var slide_time: float = 0
var slide_recovery: float = 0
var slide_direction: Vector3 = Vector3.ZERO
var slide_hit: bool = false
var slide_ball_hit: bool = false
var grapple_time: float = 0.0
var grapple_target: int = -1
var grapple_by: int = -1
var grapple_direction: Vector3 = Vector3.ZERO
var grapple_origin: Vector3 = Vector3.ZERO
var grapple_victim_origin: Vector3 = Vector3.ZERO
var grapple_count: int = 0
var grapple_variant: String = "slam"
var grapple_duration: float = 0
var grapple_progress: float = 0
var grab_prepare_time: float = 0
var grab_prepare_target: int = -1
var thrown_fall: bool = false
var penalty: float = 0.0
var stunned: float = 0.0
var cooldown: float = 0.0
var ability_cooldown: float = 0.0
var boost: float = 0.0
var aftereffect: float = 0.0
var blocking: bool = false
var facing: Vector3 = Vector3.RIGHT
var impulse: Vector3 = Vector3.ZERO
var action_remaining: float = 0.0
var combo: int = 0
var strike_count: int = 0
var headbutt_count: int = 0
var combo_time: float = 0.0
var dodge_window: float = 0.0
var guard_time: float = 0.0
var visual: Node3D
var animation: AnimationPlayer
var current_animation: String = ""
var selected_ring: MeshInstance3D
var possession_ring: MeshInstance3D
var label: Label3D
var model_id: String = ""
var render_model: String = ""
var beer_prop: Node3D
var network_can_slide: bool = false
var body_dimensions := Vector2.ONE
var balance: float = 100
var balance_delay: float = 0
var down_time: float = 0
var down_duration: float = 0
var fall_direction: float = -1
var hit_sequence: int = 0
var collision_shape: CapsuleShape3D
static var material_cache: Dictionary = {}

func configure(id: String, title: String, side: int, index: int, start: Vector3, goalkeeper: bool = false) -> void:
	model_id = id
	display_name = title
	team = side
	slot = index
	home = start
	keeper = goalkeeper

func _ready() -> void:
	position = home
	floor_snap_length = 0.25
	collision_layer = 2
	collision_mask = 1
	collision_shape = CapsuleShape3D.new()
	collision_shape.radius = contact_radius()
	collision_shape.height = 1.65
	var shape := CollisionShape3D.new()
	shape.position.y = 0.84
	shape.shape = collision_shape
	add_child(shape)
	load_model(model_id)
	# Selection disc and a readable name label are separate from the rig.
	selected_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.44
	torus.outer_radius = 0.50
	torus.rings = 16
	torus.ring_segments = 8
	selected_ring.mesh = torus
	selected_ring.material_override = FutsalArena.material(Color("#f4d15b"))
	selected_ring.position.y = 0.04
	add_child(selected_ring)
	selected_ring.visible = false
	# A separate outer ring identifies the ball carrier for every player.
	possession_ring = MeshInstance3D.new()
	var possession_torus := TorusMesh.new()
	possession_torus.inner_radius = .59
	possession_torus.outer_radius = .66
	possession_torus.rings = 24
	possession_torus.ring_segments = 8
	possession_ring.mesh = possession_torus
	possession_ring.material_override = FutsalArena.material(Color("#4dffd0"))
	possession_ring.position.y = .055
	possession_ring.visible = false
	add_child(possession_ring)
	label = Label3D.new()
	label.text = display_name
	label.font_size = 28
	label.pixel_size = 0.0045
	label.visibility_range_begin = 2.2
	label.visibility_range_end = 16
	label.outline_size = 7
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.43 * body_dimensions.y
	label.modulate = Color("#d4e9ff") if team == 0 else Color("#ffb9aa")
	add_child(label)
	facing = Vector3.RIGHT if team == 0 else Vector3.LEFT
	visual.rotation.y = atan2(facing.x,facing.z)
	play_clip("idle")

func load_model(id: String) -> void:
	if render_model == id and visual != null:
		return
	render_model = id
	var previous_rotation := visual.rotation.y if visual != null else 0.0
	if visual != null:
		remove_child(visual)
		visual.queue_free()
	var style: Array = HERO_STYLES.get(id, HERO_STYLES["alexander"])
	var packed := load("res://assets/heroes/%s.glb" % style[0]) as PackedScene
	visual = packed.instantiate() as Node3D
	add_child(visual)
	visual.rotation.y = previous_rotation
	body_dimensions = HERO_DIMENSIONS.get(id,Vector2.ONE)
	if collision_shape != null: collision_shape.radius = contact_radius()
	visual.scale = Vector3(body_dimensions.x,body_dimensions.y,body_dimensions.x)
	if label != null: label.position.y = 2.43 * body_dimensions.y
	var skeletons := visual.find_children("*","Skeleton3D",true,false)
	if not skeletons.is_empty():
		var skeleton := skeletons[0] as Skeleton3D
		var head := skeleton.find_bone("Head")
		if head >= 0:
			skeleton.set_bone_pose_scale(head,face_scale(id))
			add_santa_hat(skeleton,head)
			add_character_details(skeleton,head,id,style)
	var colors := {
		"Skin": Color(style[1]),
		"FaceSkin": Color(style[1]),
		"Blush": Color(style[1]).lerp(Color("#b44c41"),0.38),
		"Hair": Color(style[2]),
		"HairLight": Color(style[2]).lerp(Color("#f4cd91"),0.19),
		"Kit": Color("#182e54") if team == 0 else Color("#642b36"),
		"KitPanel": Color("#306fbc") if team == 0 else Color("#c74d40"),
		"KitTrim": Color("#ffd56b"),
		"Shorts": Color("#153359") if team == 0 else Color("#652830"),
		"Socks": Color("#233954") if team == 0 else Color("#63303a"),
		"Boot": Color("#316c9f") if team == 0 else Color("#b83d33"),
		"Sole": Color("#e4bc68"),
	}
	var soft_faces := ["FaceSkin","Blush","Lid","EyeWhite","Iris","Pupil","Mouth","Hair","HairLight","Brow"]
	var cache_key := "%s|%s|%s|%d" % [style[0],style[1],style[2],team]
	var overrides: Dictionary = material_cache.get(cache_key,{})
	for part: Node in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh_part := part as MeshInstance3D
		for surface in range(mesh_part.mesh.get_surface_count()):
			var material := mesh_part.get_active_material(surface) as StandardMaterial3D
			if material == null:
				continue
			var material_name := material.resource_name
			if colors.has(material_name) or material_name in soft_faces:
				if not overrides.has(material_name):
					var tinted := material.duplicate() as StandardMaterial3D
					if colors.has(material_name): tinted.albedo_color = colors[material_name]
					if material_name in soft_faces: tinted.disable_receive_shadows = true
					overrides[material_name] = tinted
				mesh_part.set_surface_override_material(surface, overrides[material_name])
	material_cache[cache_key] = overrides
	animation = visual.find_child("AnimationPlayer",true,false) as AnimationPlayer
	current_animation = ""
	if animation != null:
		for clip: String in ["idle","run","block"]:
			if animation.has_animation(clip):
				animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	play_clip("idle")
func add_santa_hat(skeleton: Skeleton3D, head: int) -> void:
	var attachment := BoneAttachment3D.new()
	attachment.name = "SantaHatAttachment"
	attachment.bone_name = skeleton.get_bone_name(head)
	skeleton.add_child(attachment)
	var hat := Node3D.new()
	# Place the hat in model space at rest, then let the head bone animate it.
	var rest := skeleton.get_bone_global_rest(head)
	hat.transform = rest.affine_inverse() * skeleton.global_transform.affine_inverse() * visual.global_transform * Transform3D(Basis.IDENTITY,Vector3(0,2.14,-.015))
	attachment.add_child(hat)
	var red := FutsalArena.material(Color("#c91f32"))
	var white := FutsalArena.material(Color("#fff0d6"))
	var brim := MeshInstance3D.new()
	var brim_mesh := CylinderMesh.new()
	brim_mesh.top_radius = .245
	brim_mesh.bottom_radius = .255
	brim_mesh.height = .105
	brim_mesh.radial_segments = 24
	brim_mesh.material = white
	brim.mesh = brim_mesh
	hat.add_child(brim)
	var cone := MeshInstance3D.new()
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = .025
	cone_mesh.bottom_radius = .23
	cone_mesh.height = .36
	cone_mesh.radial_segments = 24
	cone_mesh.material = red
	cone.mesh = cone_mesh
	cone.position = Vector3(.045,.19,0)
	cone.rotation.z = -.25
	hat.add_child(cone)
	var pom := MeshInstance3D.new()
	var pom_mesh := SphereMesh.new()
	pom_mesh.radius = .075
	pom_mesh.height = .15
	pom_mesh.material = white
	pom.mesh = pom_mesh
	pom.position = Vector3(.095,.37,0)
	hat.add_child(pom)

func face_scale(id: String) -> Vector3:
	# Keep heads proportional when the body silhouette is stretched.
	var face: Vector3 = FACE_DIMENSIONS.get(id,Vector3.ONE)
	return face * Vector3(1/body_dimensions.x,1/body_dimensions.y,1/body_dimensions.x)

func attached_detail(skeleton: Skeleton3D, bone: int, point: Vector3) -> Node3D:
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = skeleton.get_bone_name(bone)
	skeleton.add_child(attachment)
	var detail := Node3D.new()
	detail.transform = skeleton.get_bone_global_rest(bone).affine_inverse() * skeleton.global_transform.affine_inverse() * visual.global_transform * Transform3D(Basis.IDENTITY,point)
	attachment.add_child(detail)
	return detail

func detail_oval(parent: Node3D, point: Vector3, dimensions: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1
	sphere.height = 2
	sphere.radial_segments = 12
	sphere.rings = 6
	part.mesh = sphere
	part.material_override = FutsalArena.material(color)
	part.position = point
	part.scale = dimensions
	parent.add_child(part)

func add_character_details(skeleton: Skeleton3D, head: int, id: String, style: Array) -> void:
	# Belly and facial details follow the same bones as the body.
	if id in ["ahmet","knug"]:
		var spine := skeleton.find_bone("spine_01")
		if spine >= 0:
			var belly := attached_detail(skeleton,spine,Vector3(0,1.19,.10))
			var kit := Color("#182e54") if team == 0 else Color("#642b36")
			detail_oval(belly,Vector3.ZERO,Vector3(.28,.24,.21),kit)
	if id == "roger":
		var beard := attached_detail(skeleton,head,Vector3(0,1.52,.13))
		detail_oval(beard,Vector3.ZERO,Vector3(.15,.17,.095),Color(style[2]))
		for side in [-1,1]:
			detail_oval(beard,Vector3(side*.07,-.10,.01),Vector3(.065,.13,.06),Color(style[2]))
	if id in ["tony","alexander","knug","frigolito-blue","frigolito-red"]:
		var beard := attached_detail(skeleton,head,Vector3(0,1.595,.13))
		detail_oval(beard,Vector3.ZERO,Vector3(.13,.085,.075),Color(style[2]))
	if id == "teddy":
		for side in [-1,1]:
			var arm := skeleton.find_bone("upperarm_l" if side > 0 else "upperarm_r")
			if arm >= 0:
				var muscle := attached_detail(skeleton,arm,Vector3(side*.39,1.47,-.07))
				detail_oval(muscle,Vector3.ZERO,Vector3(.16,.18,.17),Color(style[1]))
				detail_oval(muscle,Vector3(side*.12,-.015,0),Vector3(.16,.14,.15),Color(style[1]))
		var glasses := attached_detail(skeleton,head,Vector3(0,1.815,.228))
		for side in [-1,1]:
			detail_oval(glasses,Vector3(side*.098,0,0),Vector3(.088,.049,.028),Color("#192b3a"))
		detail_oval(glasses,Vector3.ZERO,Vector3(.045,.018,.02),Color("#e4b85e"))
	if id == "knug":
		for side in [-1,1]:
			var forearm := skeleton.find_bone("lowerarm_l" if side > 0 else "lowerarm_r")
			if forearm >= 0:
				var hair := attached_detail(skeleton,forearm,Vector3(side*.53,1.55,-.055))
				for i in range(12):
					detail_oval(hair,Vector3(side*(i%4)*.022,0,(i/4-1)*.038),Vector3(.025,.008,.009),Color(style[2]))
	# A small frothy mug appears while running.
	var hand := skeleton.find_bone("hand_r")
	if hand < 0: hand = skeleton.find_bone("Hand_R")
	beer_prop = null
	if hand >= 0:
		beer_prop = attached_detail(skeleton,hand,Vector3(-.83,1.46,-.07))
		var mug := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = .065
		cylinder.bottom_radius = .06
		cylinder.height = .15
		cylinder.radial_segments = 12
		mug.mesh = cylinder
		mug.material_override = FutsalArena.material(Color("#eaa22d"))
		mug.position = Vector3(0,.055,.07)
		beer_prop.add_child(mug)
		detail_oval(beer_prop,Vector3(0,.135,.07),Vector3(.069,.034,.069),Color("#fff1cc"))
		var handle := MeshInstance3D.new()
		var loop := TorusMesh.new()
		loop.inner_radius = .032
		loop.outer_radius = .045
		handle.mesh = loop
		handle.material_override = FutsalArena.material(Color("#eaa22d"))
		handle.rotation.x = PI/2
		handle.position = Vector3(.075,.055,.07)
		beer_prop.add_child(handle)
		beer_prop.visible = false

func contact_radius() -> float:
	return .37*body_dimensions.x*(1+(size_rating-3)*.045)

func update_reaction_pose(delta: float) -> void:
	if visual == null: return
	var fallen: float = 0
	if down_time > 0:
		var entry := 1.0 if thrown_fall else smoothstep(0,.27,down_duration-down_time)
		fallen = entry*smoothstep(0,.48,down_time)
	var sway := minf(1,stunned/.3) if down_time <= 0 else 0.0
	var blend := minf(1,delta*24)
	var air_lean := .48 if jump_height > .22 and air_attack else (.12 if jump_height > 0 else 0.0)
	var throw_lean := 0.0
	var lift := 0.0
	if grapple_target>=0:
		var t := clampf(grapple_progress,0,1)
		var windup := sin(PI*clampf(t/.38,0,1))
		var release := sin(PI*clampf((t-.30)/.65,0,1))
		match grapple_variant:
			"toss":
				throw_lean = .48*windup-.42*release
				lift = -.07*windup
			"slam": throw_lean = .25*windup+.52*release
			"nelson": throw_lean = -.18*windup+.38*release
			"trip": throw_lean = .20*windup-.26*release
	elif grapple_by>=0:
		var arc := sin(clampf(grapple_progress,0,1)*PI)
		if grapple_variant=="toss":
			var flight := clampf(grapple_progress/.72,0,1)
			throw_lean = lerpf(0,-PI,smoothstep(0,1,flight)) if grapple_progress<=.72 else lerpf(-PI,-1.55,smoothstep(.72,1,grapple_progress))
			# Keep the head above the floor as the character turns into the landing.
			lift = maxf(1.9*sin(flight*PI),maxf(0,-cos(throw_lean))*2.12*body_dimensions.y)
		else:
			var turn := smoothstep(.12,.95,grapple_progress)
			throw_lean = (-1.55 if grapple_variant in ["slam","nelson"] else 1.55)*turn
			lift = (.90 if grapple_variant=="slam" else .38 if grapple_variant=="nelson" else .16)*arc
	var slide_pose := -1.05 * smoothstep(0,.12,slide_time) if slide_time > 0 else 0.0
	visual.rotation.x = lerpf(visual.rotation.x,fall_direction*(1.55*fallen+.30*sway)+air_lean+throw_lean+slide_pose,blend)
	visual.rotation.z = lerpf(visual.rotation.z,(-1 if hit_sequence%2==0 else 1)*.15*sway,blend)
	visual.position.y = .06*fallen+jump_height+lift

func tick_reaction(delta: float, duel: bool = false) -> void:
	var was_down := down_time > 0
	down_time = maxf(0,down_time-delta)
	balance_delay = maxf(0,balance_delay-delta)
	if was_down and down_time <= 0:
		balance = 65
		stunned = 0
		if health <= 0: health = 100
		health_delay = 1
	else:
		health_delay = maxf(0,health_delay-delta)
		if health_delay <= 0 and down_time <= 0 and not duel:
			health = minf(100,health+7*delta)
	if balance_delay <= 0 and down_time <= 0: balance = minf(100,balance+13*delta)
	update_reaction_pose(delta)

func knock_down() -> void:
	slide_time = 0
	thrown_fall = false
	down_duration = 5.4
	down_time = down_duration
	stunned = down_duration
	balance = 0
	jump_height = 0
	jump_velocity = 0
	air_attack = false
	grapple_time = 0
	grapple_target = -1
	grapple_by = -1
	grapple_direction = Vector3.ZERO
	grapple_progress = 0
	blocking = false
	hit_sequence += 1
	action("hit",.22)

func set_selected(value: bool) -> void:
	selected_ring.visible = value and penalty <= 0

func set_present(value: bool) -> void:
	visible = value
	collision_layer = 2 if value else 0
	collision_mask = 1 if value else 0
	velocity = Vector3.ZERO

func apply_profile(profile: Dictionary) -> void:
	speed_rating = clampi(int(profile.get("speed",3)),1,5)
	acceleration_rating = clampi(int(profile.get("acceleration",3)),1,5)
	size_rating = clampi(int(profile.get("size",3)),1,5)
	if collision_shape != null: collision_shape.radius = contact_radius()
	tackle_rating = clampi(int(profile.get("tackling",3)),1,5)
	var ability: Variant = profile.get("abilityId")
	ability_id = str(ability) if ability is String else ""
	if ability_id == "frigolit":
		load_model("frigolito-blue" if team == 0 else "frigolito-red")
	elif ability_id in ["taljes-harigaste","alltid-tvaa","stekare"]:
		load_model({"taljes-harigaste":"knug","alltid-tvaa":"martin","stekare":"jens"}[ability_id])

func reset_at(at: Vector3) -> void:
	slide_time = 0
	slide_recovery = 0
	slide_request = 0
	slide_hit = false
	slide_ball_hit = false
	global_position = at
	velocity = Vector3.ZERO
	impulse = Vector3.ZERO
	stunned = 0
	down_time = 0
	down_duration = 0
	balance = 100
	balance_delay = 0
	health_delay = 0
	guard_energy = 100
	guard_delay = 0
	guard_lock = 0
	jump_height = 0
	jump_velocity = 0
	air_attack = false
	grapple_time = 0
	grapple_target = -1
	grapple_by = -1
	grapple_direction = Vector3.ZERO
	grapple_progress = 0
	grab_prepare_time = 0
	grab_prepare_target = -1
	thrown_fall = false
	impulse = Vector3.ZERO
	action_remaining = 0
	blocking = false
	cooldown = 0
	combo = 0
	combo_time = 0
	play_clip("idle")

func play_clip(clip: String) -> void:
	if is_instance_valid(beer_prop): beer_prop.visible = clip == "run"
	if animation == null or not animation.has_animation(clip):
		return
	if current_animation != clip or not animation.is_playing():
		animation.speed_scale = 1.0
		animation.play(clip,0.10)
		current_animation = clip

func action(clip: String, duration: float) -> void:
	action_remaining = duration
	current_animation = ""
	play_clip(clip)
	if animation != null and animation.has_animation(clip):
		animation.speed_scale = animation.get_animation(clip).length / duration

func dodge(direction: Vector3) -> void:
	if cooldown > 0 or stamina < 12:
		return
	stamina -= 12
	impulse += (direction if direction.length_squared() > 0.04 else -facing) * 8.0
	cooldown = 0.38
	dodge_window = 0.22
	action("dodge",0.24)

func jump() -> void:
	if jump_height > 0 or cooldown > 0 or stunned > 0 or down_time > 0 or stamina < 18:
		return
	stamina -= 18
	jump_velocity = 9.6
	jump_height = .01
	air_attack = false
	action_remaining = 0
	play_clip("jump")

func can_slide(direction: Vector3) -> bool:
	return Vector2(velocity.x,velocity.z).length() >= 3.2 and direction.length() >= .65 and jump_height <= 0

func queue_slide(direction: Vector3) -> void:
	slide_request = 1.1
	slide_request_direction = direction if direction.length_squared() > .04 else facing

func consume_slide(delta: float) -> bool:
	if slide_request <= 0: return false
	if start_slide(slide_request_direction):
		slide_request = 0
		return true
	slide_request = maxf(0,slide_request-delta)
	return false

func start_slide(direction: Vector3) -> bool:
	if cooldown > 0 or slide_time > 0 or slide_recovery > 0 or stunned > 0 or down_time > 0 or jump_height > 0 or grapple_by >= 0 or grapple_target >= 0 or grab_prepare_target >= 0:
		return false
	slide_direction = Vector3(direction.x,0,direction.z).normalized() if direction.length_squared() > .04 else facing
	slide_time = .52
	slide_hit = false
	slide_ball_hit = false
	stamina = maxf(0,stamina-8)
	cooldown = .52
	action("kick",.52)
	return true

func face_target(target: FutsalAthlete, delta: float) -> void:
	var offset := target.global_position-global_position
	offset.y = 0
	if offset.length_squared() < .001 or stunned > 0: return
	facing = offset.normalized()
	visual.rotation.y = lerp_angle(visual.rotation.y,atan2(facing.x,facing.z),minf(1,delta*18))

func receive_throw(direction: Vector3, variant: String) -> void:
	health = maxf(0,health-30)
	health_delay = 4
	impulse += direction*6
	if variant=="toss": visual.rotation.x = wrapf(visual.rotation.x,-PI,PI)
	fall_direction = -1 if variant in ["slam","toss","nelson"] else 1
	knock_down()
	thrown_fall = true

func activate_boost() -> bool:
	if ability_cooldown > 0:
		return false
	ability_cooldown = 60.0
	boost = 4.0
	return true

func drive(direction: Vector3, sprint: bool, guard: bool, delta: float) -> void:
	slide_recovery = maxf(0,slide_recovery-delta)
	var was_sliding := slide_time > 0
	slide_time = maxf(0,slide_time-delta)
	cooldown = maxf(0,cooldown-delta)
	if was_sliding and slide_time <= 0:
		slide_recovery = .5
		cooldown = maxf(cooldown,.5)
	ability_cooldown = maxf(0,ability_cooldown-delta)
	var was_boosted: bool = boost > 0
	boost = maxf(0,boost-delta)
	aftereffect = maxf(0,aftereffect-delta)
	if was_boosted and boost <= 0 and ability_id in ["rom-och-cola","kaggen"]:
		aftereffect = 2.5
	stunned = maxf(0,stunned-delta)
	action_remaining = maxf(0,action_remaining-delta)
	combo_time = maxf(0,combo_time-delta)
	dodge_window = maxf(0,dodge_window-delta)
	if combo_time <= 0:
		combo = 0
	guard_delay = maxf(0,guard_delay-delta)
	guard_lock = maxf(0,guard_lock-delta)
	var wants_guard := guard and stunned <= 0 and down_time <= 0
	if wants_guard and guard_lock <= 0 and guard_energy > 0:
		guard_energy = maxf(0,guard_energy-26*delta)
		guard_delay = .85
		if guard_energy <= 0:
			guard_lock = 2.4
			stunned = maxf(stunned,.35)
	elif guard_delay <= 0:
		guard_energy = minf(100,guard_energy+24*delta)
	var was_blocking := blocking
	blocking = wants_guard and guard_lock <= 0 and guard_energy > 0
	guard_time = guard_time+delta if blocking and was_blocking else 0
	if jump_height > 0:
		jump_velocity -= 20*delta
		jump_height = maxf(0,jump_height+jump_velocity*delta)
		if jump_height <= 0:
			jump_velocity = 0
			air_attack = false
	var intent := direction.limit_length(1.0) if down_time <= 0 else Vector3.ZERO
	if aftereffect > 0 and ability_id == "rom-och-cola": intent = -intent
	var running := sprint and stamina > 1 and slide_recovery <= 0 and intent.length_squared() > 0.05
	stamina = clampf(stamina + (-22.0 if running else 16.0)*delta,0,100)
	var pace: float = 4.4 + (speed_rating-3)*0.35
	if running: pace *= 1.47
	if boost > 0: pace *= 1.40 if ability_id == "rom-och-cola" else 1.25
	if aftereffect > 0 and ability_id == "kaggen": pace *= 0.60
	if ability_id == "kaggen":
		visual.scale.x = body_dimensions.x * (1.16 if boost > 0 else 1.0)
	if blocking: pace *= 0.5
	if action_remaining > 0: pace *= 0.55
	if stunned > 0 or slide_recovery > 0: pace = 0
	var target: Vector3 = intent * pace
	if slide_time > 0 and stunned <= 0:
		target = slide_direction * (7.5+5*slide_time/.52)
	var acceleration: float = 23.0 + acceleration_rating*3
	if boost > 0 and ability_id == "frigolit": acceleration *= 1.7
	velocity.x = move_toward(velocity.x,target.x,acceleration*delta)
	velocity.z = move_toward(velocity.z,target.z,acceleration*delta)
	velocity.y = -2 if is_on_floor() else velocity.y-24.0*delta
	# External knockback is decayed separately from locomotion.
	var saved := Vector3(velocity.x,0,velocity.z)
	velocity += impulse
	move_and_slide()
	velocity.x = saved.x
	velocity.z = saved.z
	impulse = impulse.move_toward(Vector3.ZERO,18.0*delta)
	if intent.length_squared() > 0.05 and stunned <= 0 and action_remaining <= 0 and slide_time <= 0:
		facing = intent.normalized()
	visual.rotation.y = lerp_angle(visual.rotation.y,atan2(facing.x,facing.z),minf(1,delta*15))
	if action_remaining <= 0:
		if down_time > 0:
			play_clip("idle")
		elif blocking:
			play_clip("block")
		elif stunned > 0:
			play_clip("hit")
		elif jump_height > 0:
			play_clip("jump")
		elif intent.length_squared() > 0.04:
			play_clip("run")
			if animation != null: animation.speed_scale = 1.35 if running else 1.0
		else:
			play_clip("idle")
			if animation != null: animation.speed_scale = 1.0

func receive_hit(damage: float, push: Vector3, heavy: bool, blocked: bool = false) -> void:
	if down_time > 0: return
	var mitigation: float = 0.30 if blocked else 1.0
	health = maxf(0,health-damage*mitigation)
	health_delay = 4
	impulse += push*mitigation
	stunned = maxf(stunned,(0.65 if heavy else 0.28)*mitigation)
	balance = maxf(0,balance-(54 if heavy else 27)*mitigation)
	balance_delay = 1.5
	hit_sequence += 1
	fall_direction = 1 if push.dot(facing)>0 else -1
	if health <= 0:
		knock_down()
	elif not blocked:
		action("hit",.58 if heavy else .32)
