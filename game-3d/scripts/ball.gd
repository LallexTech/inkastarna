class_name FutsalBall
extends RigidBody3D

const RADIUS: float = 0.19
var last_touch: int = -1
var carrier_slot: int = -1
var claim_lock: float = 0.0

func _ready() -> void:
	# Ball contact is handled by kicks and dribbling. Keep it out of the
	# character movement mask so running over it cannot lift a character.
	collision_layer = 4
	collision_mask = 1
	mass = 0.42
	continuous_cd = true
	linear_damp = 0.24
	angular_damp = 0.35
	var physics := PhysicsMaterial.new()
	physics.bounce = 0.24
	physics.friction = 0.76
	physics_material_override = physics
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	collision.shape = sphere
	add_child(collision)
	var mesh := MeshInstance3D.new()
	var geometry := SphereMesh.new()
	geometry.radius = RADIUS
	geometry.height = RADIUS*2
	geometry.radial_segments = 24
	geometry.rings = 12
	mesh.mesh = geometry
	mesh.material_override = FutsalArena.material(Color("#f9f0d7"))
	add_child(mesh)
	# Contrasting geometric patches rotate with the physical ball.
	for axis: Vector3 in [Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		var patch := MeshInstance3D.new()
		var disc := SphereMesh.new()
		disc.radius = 0.065
		disc.height = 0.024
		disc.radial_segments = 10
		disc.rings = 4
		patch.mesh = disc
		patch.material_override = FutsalArena.material(Color("#17283e"))
		add_child(patch)
		patch.position = axis * 0.174
		patch.quaternion = Quaternion(Vector3.UP,axis)

func reset(at: Vector3) -> void:
	freeze = true
	global_position = at
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	last_touch = -1
	carrier_slot = -1
	claim_lock = 0
	freeze = false
	sleeping = false

func claim(player_index: int) -> void:
	carrier_slot = player_index
	last_touch = player_index

func release() -> void:
	carrier_slot = -1

func strike(direction: Vector3, power: float, lift: float, player_index: int) -> void:
	release()
	claim_lock = .22
	last_touch = player_index
	sleeping = false
	linear_velocity = direction.normalized() * power + Vector3.UP * lift
