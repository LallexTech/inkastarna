class_name FutsalAthlete
extends CharacterBody3D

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
var combo_time: float = 0.0
var visual: Node3D
var animation: AnimationPlayer
var current_animation: String = ""
var selected_ring: MeshInstance3D
var label: Label3D
var model_id: String = ""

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
	collision_mask = 3
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.65
	var shape := CollisionShape3D.new()
	shape.position.y = 0.84
	shape.shape = capsule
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
	label = Label3D.new()
	label.text = display_name
	label.font_size = 34
	label.pixel_size = 0.008
	label.outline_size = 7
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.22
	label.modulate = Color("#d4e9ff") if team == 0 else Color("#ffb9aa")
	add_child(label)
	facing = Vector3.RIGHT if team == 0 else Vector3.LEFT
	play_clip("idle")

func load_model(id: String) -> void:
	if visual != null:
		remove_child(visual)
		visual.queue_free()
	var packed := load("res://assets/players/%s.glb" % id) as PackedScene
	visual = packed.instantiate() as Node3D
	add_child(visual)
	animation = visual.find_child("AnimationPlayer",true,false) as AnimationPlayer
	current_animation = ""
	if animation != null:
		for clip: String in ["idle","run","block"]:
			if animation.has_animation(clip):
				animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	play_clip("idle")
func set_selected(value: bool) -> void:
	selected_ring.visible = value and penalty <= 0

func set_present(value: bool) -> void:
	visible = value
	collision_layer = 2 if value else 0
	collision_mask = 3 if value else 0
	velocity = Vector3.ZERO

func apply_profile(profile: Dictionary) -> void:
	speed_rating = clampi(int(profile.get("speed",3)),1,5)
	acceleration_rating = clampi(int(profile.get("acceleration",3)),1,5)
	size_rating = clampi(int(profile.get("size",3)),1,5)
	tackle_rating = clampi(int(profile.get("tackling",3)),1,5)
	var ability: Variant = profile.get("abilityId")
	ability_id = str(ability) if ability is String else ""
	if ability_id == "frigolit":
		load_model("frigolito-blue" if team == 0 else "frigolito-red")

func reset_at(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	impulse = Vector3.ZERO
	stunned = 0
	action_remaining = 0
	blocking = false
	cooldown = 0
	combo = 0
	combo_time = 0
	play_clip("idle")

func play_clip(clip: String) -> void:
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

func dodge(direction: Vector3) -> void:
	if cooldown > 0 or stamina < 12:
		return
	stamina -= 12
	impulse += (direction if direction.length_squared() > 0.04 else -facing) * 8.0
	cooldown = 0.38
	action("hit",0.24)

func activate_boost() -> bool:
	if ability_cooldown > 0:
		return false
	ability_cooldown = 60.0
	boost = 4.0
	return true

func drive(direction: Vector3, sprint: bool, guard: bool, delta: float) -> void:
	cooldown = maxf(0,cooldown-delta)
	ability_cooldown = maxf(0,ability_cooldown-delta)
	var was_boosted: bool = boost > 0
	boost = maxf(0,boost-delta)
	aftereffect = maxf(0,aftereffect-delta)
	if was_boosted and boost <= 0 and ability_id in ["rom-och-cola","kaggen"]:
		aftereffect = 2.5
	stunned = maxf(0,stunned-delta)
	action_remaining = maxf(0,action_remaining-delta)
	combo_time = maxf(0,combo_time-delta)
	if combo_time <= 0:
		combo = 0
	blocking = guard and stunned <= 0
	var intent := direction.limit_length(1.0)
	if aftereffect > 0 and ability_id == "rom-och-cola": intent = -intent
	var running := sprint and stamina > 1 and intent.length_squared() > 0.05
	stamina = clampf(stamina + (-22.0 if running else 16.0)*delta,0,100)
	var pace: float = 4.4 + (speed_rating-3)*0.35
	if running: pace *= 1.47
	if boost > 0: pace *= 1.40 if ability_id == "rom-och-cola" else 1.25
	if aftereffect > 0 and ability_id == "kaggen": pace *= 0.60
	if ability_id == "kaggen": visual.scale.x = 1.16 if boost > 0 else 1.0
	if blocking: pace *= 0.5
	if action_remaining > 0: pace *= 0.55
	if stunned > 0: pace = 0
	var target: Vector3 = intent * pace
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
	if intent.length_squared() > 0.05 and stunned <= 0 and action_remaining <= 0:
		facing = intent.normalized()
	visual.rotation.y = lerp_angle(visual.rotation.y,atan2(facing.x,facing.z),minf(1,delta*15))
	if action_remaining <= 0:
		if blocking:
			play_clip("block")
		elif stunned > 0:
			play_clip("hit")
		elif intent.length_squared() > 0.04:
			play_clip("run")
			if animation != null: animation.speed_scale = 1.35 if running else 1.0
		else:
			play_clip("idle")
			if animation != null: animation.speed_scale = 1.0

func receive_hit(damage: float, push: Vector3, heavy: bool) -> void:
	var mitigation: float = 0.30 if blocking else 1.0
	health = maxf(0, health-damage*mitigation)
	impulse += push*mitigation
	stunned = (0.65 if heavy else 0.28)*mitigation
	if not blocking:
		action("fall" if health <= 0 else "hit", 0.75 if health <= 0 else 0.4)

