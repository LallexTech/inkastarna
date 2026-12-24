extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
 if not ok:
  push_error(message)
  failures += 1

func _initialize() -> void:
 call_deferred("run")

func run() -> void:
 var scene := load("res://assets/heroes/shaved.glb").instantiate() as Node3D
 root.add_child(scene)
 var face: ArrayMesh
 for child: Node in scene.find_children("*","MeshInstance3D",true,false):
  var mesh := (child as MeshInstance3D).mesh as ArrayMesh
  if mesh == null: continue
  for surface in range(mesh.get_surface_count()):
   var mat := mesh.surface_get_material(surface)
   if mat != null and mat.resource_name == "FaceSkin": face = mesh
 check(face != null,"Shaved model contains a face")
 if face != null:
  var shapes = preload("res://scripts/caricature.gd")
  var a: ArrayMesh = shapes.shaped_mesh(face,"joel")
  var b: ArrayMesh = shapes.shaped_mesh(face,"ahmet")
  check(a != b and a != face,"Different players receive distinct face shapes")
  check(a == shapes.shaped_mesh(face,"joel"),"Shapes are cached")
  var changed := false
  for surface in range(face.get_surface_count()):
   var original: PackedVector3Array = face.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
   var shaped: PackedVector3Array = a.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
   if original != shaped: changed = true
   check(original.size() == shaped.size(),"Skin topology is preserved")
  check(changed,"Facial vertices are reshaped")
 scene.queue_free()
 print("Caricature test failures: ",failures)
 quit(1 if failures else 0)
