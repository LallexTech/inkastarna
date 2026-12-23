class_name FutsalArena
extends Node3D

const HALF_LENGTH: float = 13.0
const HALF_WIDTH: float = 7.5
const GOAL_HALF: float = 1.65
const GOAL_HEIGHT: float = 2.15

var wood: StandardMaterial3D
var white: StandardMaterial3D
var navy: StandardMaterial3D
var gold: StandardMaterial3D
var steel: StandardMaterial3D
var net: StandardMaterial3D
var net_transforms: Array[Transform3D] = []
var scoreboard: Label3D

func _ready() -> void:
	wood = material(Color("#bb8954"))
	white = material(Color("#fff3d4"))
	navy = material(Color("#142940"))
	gold = material(Color("#f4bd57"))
	steel = material(Color("#53677a"))
	net = material(Color("#a9b5b7"))
	build_floor()
	build_markings()
	build_goals()
	build_hall()
	batch_static_boxes()

func batch_static_boxes() -> void:
	var batches: Dictionary = {}
	for child in get_children():
		if not child is MeshInstance3D or not child.mesh is BoxMesh or not child.visible: continue
		var instance := child as MeshInstance3D
		var size: Vector3 = (instance.mesh as BoxMesh).size
		var key := str(instance.material_override.get_instance_id())+"_"+str(instance.cast_shadow)
		if not batches.has(key):
			batches[key] = {"material":instance.material_override,"shadow":instance.cast_shadow,"transforms":[]}
		batches[key]["transforms"].append(Transform3D(instance.basis*Basis.from_scale(size),instance.position))
		instance.free()
	for batch: Dictionary in batches.values():
		var cube := BoxMesh.new()
		cube.size = Vector3.ONE
		cube.material = batch["material"]
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = cube
		mesh.instance_count = batch["transforms"].size()
		for i in range(mesh.instance_count): mesh.set_instance_transform(i,batch["transforms"][i])
		var combined := MultiMeshInstance3D.new()
		combined.multimesh = mesh
		combined.cast_shadow = batch["shadow"]
		add_child(combined)

static func material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.82
	return m

func box(at: Vector3, size: Vector3, mat: Material, collision: bool = false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	add_child(instance)
	instance.position = at
	if collision:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var geometry := BoxShape3D.new()
		geometry.size = size
		shape.shape = geometry
		add_child(body)
		body.position = at
		body.add_child(shape)
	return instance

func build_floor() -> void:
	box(Vector3(0,-0.18,0), Vector3(34,0.30,22), wood, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1926
	# One instanced draw for the individual parquet planks.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var plank := BoxMesh.new()
	plank.size = Vector3(2.27,0.006,0.37)
	var plank_material := material(Color.WHITE)
	plank_material.vertex_color_use_as_albedo = true
	plank.material = plank_material
	mm.mesh = plank
	mm.instance_count = 15 * 48
	for row in range(48):
		for col in range(15):
			var i: int = row * 15 + col
			var x: float = -15.82 + col * 2.27 + (0.38 if row % 2 == 0 else 0.0)
			var z: float = -8.7 + row * 0.37
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x,-0.009,z)))
			mm.set_instance_color(i, Color("#997044").darkened(rng.randf_range(0,0.09)))
	var boards := MultiMeshInstance3D.new()
	boards.multimesh = mm
	boards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(boards)

func line(a: Vector3, b: Vector3, width: float = 0.055, mat: Material = null) -> void:
	var direction: Vector3 = b - a
	var instance := box((a+b)*0.5, Vector3(width,0.015,direction.length()), white if mat == null else mat)
	instance.rotation.y = atan2(direction.x,direction.z)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func arc(center: Vector3, radius: float, start: float, finish: float, segments: int) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, white)
	for i in range(segments):
		var a: float = lerpf(start,finish,float(i)/segments)
		var b: float = lerpf(start,finish,float(i+1)/segments)
		var va := Vector3(cos(a),0,sin(a))
		var vb := Vector3(cos(b),0,sin(b))
		var p := center + va * (radius-0.032)
		var q := center + va * (radius+0.032)
		var r := center + vb * (radius-0.032)
		var s := center + vb * (radius+0.032)
		for point in [p,q,r,q,s,r]:
			mesh.surface_set_normal(Vector3.UP)
			mesh.surface_add_vertex(point)
	mesh.surface_end()
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	# Use an unshaded double-sided material for flat line geometry.
	var m := material(Color("#fff3d4"))
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	instance.material_override = m
	add_child(instance)

func build_markings() -> void:
	var y: float = 0.014
	line(Vector3(-13,y,-7.5),Vector3(13,y,-7.5))
	line(Vector3(-13,y,7.5),Vector3(13,y,7.5))
	line(Vector3(-13,y,-7.5),Vector3(-13,y,7.5))
	line(Vector3(13,y,-7.5),Vector3(13,y,7.5))
	line(Vector3(0,y,-7.5),Vector3(0,y,7.5))
	arc(Vector3(0,y,0),2.2,0,TAU,48)
	box(Vector3(0,y,0),Vector3(0.17,0.015,0.17),white)
	for side: int in [-1,1]:
		var x: float = side * HALF_LENGTH
		var inner: float = x - side * 3.8
		line(Vector3(x,y,-3.3),Vector3(inner,y,-3.3))
		line(Vector3(inner,y,-3.3),Vector3(inner,y,3.3))
		line(Vector3(inner,y,3.3),Vector3(x,y,3.3))
		box(Vector3(x-side*5,y,0),Vector3(0.14,0.015,0.14),white)

func net_bar(at: Vector3, size: Vector3) -> void:
	net_transforms.append(Transform3D(Basis.IDENTITY.scaled(size),at))

func build_goals() -> void:
	for side: int in [-1,1]:
		var x: float = side * HALF_LENGTH
		var back: float = x + side * 1.65
		for z: float in [-GOAL_HALF,GOAL_HALF]:
			box(Vector3(x,GOAL_HEIGHT/2,z),Vector3(0.12,GOAL_HEIGHT,0.12),white,true)
			box(Vector3(back,GOAL_HEIGHT/2,z),Vector3(0.07,GOAL_HEIGHT,0.07),steel)
			box(Vector3((x+back)/2,GOAL_HEIGHT,z),Vector3(1.7,0.07,0.07),steel)
			for i in range(7):
				net_bar(Vector3(lerpf(x,back,i/6.0),GOAL_HEIGHT/2,z),Vector3(0.018,GOAL_HEIGHT,0.018))
			for i in range(1,8):
				net_bar(Vector3((x+back)/2,i*GOAL_HEIGHT/8,z),Vector3(1.65,0.018,0.018))
		box(Vector3(x,GOAL_HEIGHT,0),Vector3(0.12,0.12,GOAL_HALF*2+0.12),white,true)
		box(Vector3(back,1.05,0),Vector3(0.08,2.1,GOAL_HALF*2),net,true).visible = false
		for i in range(15):
			net_bar(Vector3(back,GOAL_HEIGHT/2,-GOAL_HALF+i*GOAL_HALF*2/14),Vector3(0.018,GOAL_HEIGHT,0.018))
		for i in range(9):
			net_bar(Vector3(back,i*GOAL_HEIGHT/8,0),Vector3(0.018,0.018,GOAL_HALF*2))
		for zsign: int in [-1,1]:
			box(Vector3(x,0.42,zsign*(GOAL_HALF+HALF_WIDTH)/2),Vector3(0.17,0.84,HALF_WIDTH-GOAL_HALF),navy,true)
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = net
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = net_transforms.size()
	for i in range(net_transforms.size()): mm.set_instance_transform(i,net_transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = mm
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	# Invisible high wall prevents the ball from escaping above the boards.
	for side: int in [-1,1]:
		box(Vector3(0,0.40,side*7.68),Vector3(26.4,0.8,0.27),navy,true)
		box(Vector3(0,2.0,side*7.82),Vector3(26.4,4,0.1),navy,true).visible = false

func sign_text(value: String, at: Vector3, size: int, rotation_y: float = 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = value
	label.font_size = size
	label.pixel_size = 0.012
	label.modulate = Color("#f8dda3")
	label.outline_size = 3
	label.rotation.y = rotation_y
	add_child(label)
	label.position = at
	return label

func build_hall() -> void:
	var concrete := material(Color("#293847"))
	var seat := material(Color("#254765"))
	var env := WorldEnvironment.new()
	var world := Environment.new()
	world.background_mode = Environment.BG_COLOR
	world.background_color = Color("#182532")
	world.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.ambient_light_color = Color("#e6ecff")
	world.ambient_light_energy = 0.38
	env.environment = world
	add_child(env)
	var light := DirectionalLight3D.new()
	light.name = "CourtKeyLight"
	light.rotation_degrees = Vector3(-60,-32,0)
	light.light_energy = 0.72
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 25
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(light)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-28,135,0)
	rim.light_color = Color("#ffc18a")
	rim.light_energy = 0.24
	add_child(rim)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-24,-125,0)
	fill.light_color = Color("#91baff")
	fill.light_energy = 0.15
	add_child(fill)
	box(Vector3(0,3,-11.2),Vector3(35,6,0.45),concrete)
	box(Vector3(0,3,11.2),Vector3(35,6,0.45),concrete)
	var trim := material(Color("#d69e43"))
	var glow := material(Color("#63b1df"))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for z: float in [-10.93,10.93]:
		box(Vector3(0,3.54,z),Vector3(33,0.055,0.07),trim)
		box(Vector3(0,5.25,z),Vector3(33,0.08,0.07),glow)
		for x in range(-15,16,5):
			box(Vector3(x,4.35,z),Vector3(.14,1.5,.10),steel)
			if z>0:
				box(Vector3(x+2,4.35,z-.08),Vector3(3.8,.85,.08),navy)
				var banner := "STORA MOSSEN" if x==0 else ("INKASTARNA" if x<0 else "FUTSAL FIGHT CLUB")
				sign_text(banner,Vector3(x+2,4.35,z-.15),30,PI)
	for side: int in [-1,1]:
		box(Vector3(side*16.8,3,0),Vector3(0.45,6,22),concrete)
		box(Vector3(side*16.53,4.7,0),Vector3(.08,.09,21),glow)
		box(Vector3(side*16.53,2.7,0),Vector3(.08,.065,21),trim)
		for z: float in [-6.0,0.0,6.0]:
			box(Vector3(side*16.49,3.8,z),Vector3(.12,1.3,4.8),navy)
			sign_text("FUTSAL FIGHT CLUB" if z==0 else "INKASTARNA",Vector3(side*16.38,3.8,z),32,-side*PI/2)
		for i in range(5):
			box(Vector3(side*16.45,3,-8+i*4),Vector3(0.32,6,0.35),steel)
	# Low spectator terraces stay visible from the broadcast camera.
	for row in range(4):
		var z: float = -8.30-row*0.74
		var top: float = 0.32+row*0.43
		box(Vector3(0,top/2,z),Vector3(25.5,top,0.69),concrete)
		for section in range(5):
			box(Vector3(-10+section*5,top+0.12,z),Vector3(4.5,0.20,0.53),seat if section%2==0 else navy)
			box(Vector3(-10+section*5,top+0.39,z-0.20),Vector3(4.5,0.42,0.13),seat)
	for row in range(2):
		var z: float = 9.40+row*.74
		var top: float = .46+row*.46
		box(Vector3(0,top/2,z),Vector3(25.5,top,.69),concrete)
		for section in range(5):
			box(Vector3(-10+section*5,top+.12,z),Vector3(4.5,.20,.53),seat if section%2==0 else navy)
			box(Vector3(-10+section*5,top+.39,z+.20),Vector3(4.5,.42,.13),seat)
	for x: float in [-8.0,0.0,8.0]:
		box(Vector3(x,4.35,-10.93),Vector3(6,1.22,0.13),navy)
		sign_text("INKASTARNA" if x!=0 else "FUTSAL FIGHT CLUB",Vector3(x,4.35,-10.82),52 if x!=0 else 40)
	for side: int in [-1,1]:
		box(Vector3(side*5,0.4,8.47),Vector3(4,0.18,0.65),steel)
		box(Vector3(side*5,0.8,8.75),Vector3(4,0.65,0.13),navy)
		for xoff: float in [-1.7,1.7]:
			box(Vector3(side*5+xoff,0.16,8.47),Vector3(0.13,0.35,0.55),steel)
	# Architectural trusses and bright light panels beyond the court.
	for x in range(-12,13,6):
		box(Vector3(x,5.9,-10.8),Vector3(0.17,0.2,1.1),steel)
		var lamp := material(Color("#fff7db"))
		lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		box(Vector3(x,5.7,-10.4),Vector3(3.2,0.11,0.5),lamp)
	scoreboard = sign_text("0  :  0",Vector3(0,2.65,-10.83),64)
	build_crowd()

func build_crowd() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1926
	var torsos := MultiMesh.new()
	var heads := MultiMesh.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.18
	body_mesh.height = 0.57
	body_mesh.radial_segments = 8
	body_mesh.rings = 3
	var body_material := material(Color.WHITE)
	body_material.vertex_color_use_as_albedo = true
	body_mesh.material = body_material
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.13
	head_mesh.height = 0.26
	head_mesh.radial_segments = 8
	head_mesh.rings = 4
	var head_material := material(Color.WHITE)
	head_material.vertex_color_use_as_albedo = true
	head_mesh.material = head_material
	for mm: MultiMesh in [torsos,heads]:
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = body_mesh if mm == torsos else head_mesh
		mm.instance_count = 96
	var colors: Array[Color] = [Color("#4c6680"),Color("#bd9d67"),Color("#526752"),Color("#303f55"),Color("#a44b43")]
	for i in range(96):
		var row: int = (i if i<64 else i-64) / 16
		var x: float = -11.3 + (i % 16) * 1.49 + rng.randf_range(-0.15,0.15)
		var y: float = .81+row*.43 if i<64 else .95+row*.46
		var z: float = -8.30-row*.74 if i<64 else 9.40+row*.74
		torsos.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,y,z)))
		torsos.set_instance_color(i,colors[i % colors.size()])
		heads.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,y+0.38,z+0.02)))
		heads.set_instance_color(i,Color("#bf9677").darkened(rng.randf_range(0,0.38)))
	for mm: MultiMesh in [torsos,heads]:
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = mm
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
