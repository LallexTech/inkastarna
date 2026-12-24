extends RefCounted

# Jaw, cheekbone, nose projection and smile width, in bind-pose units.
const PROFILES := {
 "hampus": Vector4(-.12,.06,.008,.03),
 "joel": Vector4(.12,.10,.018,.13),
 "jesper": Vector4(-.16,.02,.012,.16),
 "alexander": Vector4(.05,.13,.012,.14),
 "tony": Vector4(-.10,.04,.016,.06),
 "jens": Vector4(-.08,.04,.010,.02),
 "roger": Vector4(.16,.10,.023,-.03),
 "ahmet": Vector4(.13,.10,.022,-.04),
 "chrille": Vector4(.10,.06,.012,.02),
 "knug": Vector4(.15,.08,.019,.08),
 "martin": Vector4(-.12,.06,.012,.05),
 "teddy": Vector4(.10,.08,.018,.04),
 "henrik": Vector4(-.03,.12,.016,.07),
 "frigolito-blue": Vector4(.05,.13,.012,.14),
 "frigolito-red": Vector4(.05,.13,.012,.14),
}
# Mouth corner lift and eyelid opening give each face its own expression.
const EXPRESSIONS := {
 "ahmet": Vector2(-.032,.76), "hampus": Vector2(-.012,.91),
 "joel": Vector2(.008,1.02), "jesper": Vector2(.014,.97),
 "alexander": Vector2(.012,.96), "tony": Vector2(.003,.92),
 "jens": Vector2(-.006,.95), "roger": Vector2(-.018,.82),
 "knug": Vector2(.005,.91), "chrille": Vector2(-.008,.91),
}
static var meshes: Dictionary = {}

static func bell(v: float, center: float, spread: float) -> float:
 var d := (v-center)/spread
 return exp(-d*d)

static func shaped_mesh(source: ArrayMesh, id: String) -> ArrayMesh:
 if not PROFILES.has(id) or source.get_aabb().end.y < 1.8: return source
 var key := str(source.get_instance_id())+":"+id
 if meshes.has(key): return meshes[key]
 var profile: Vector4 = PROFILES[id]
 var result := ArrayMesh.new()
 for surface in range(source.get_surface_count()):
  var arrays := source.surface_get_arrays(surface)
  var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
  var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
  for i in range(vertices.size()):
   var p := vertices[i]
   if p.y < 1.53 or absf(p.x) > .34: continue
   var fade := smoothstep(1.53,1.60,p.y)
   var width := 1.0 + fade*(profile.x*bell(p.y,1.59,.085) + profile.y*bell(p.y,1.73,.085) + profile.w*bell(p.y,1.655,.035)*smoothstep(.10,.19,p.z))
   p.x *= width
   var expression: Vector2 = EXPRESSIONS.get(id,Vector2.ZERO+Vector2(0,1))
   var front := smoothstep(.12,.20,p.z)
   var corner := minf(1.0,absf(p.x)/.106)
   p.y += expression.x*corner*corner*bell(p.y,1.666,.045)*front
   p.y += (p.y-1.805)*(expression.y-1)*bell(p.y,1.805,.055)*front
   if id == "ahmet":
    p.y -= .012*bell(absf(p.x),.035,.04)*bell(p.y,1.855,.035)*front
   p.z += profile.z*bell(p.x,0,.065)*bell(p.y,1.744,.055)*smoothstep(.18,.24,p.z)
   vertices[i] = p
   if i < normals.size():
    var n := normals[i]
    n.x /= width
    normals[i] = n.normalized()
  arrays[Mesh.ARRAY_VERTEX] = vertices
  arrays[Mesh.ARRAY_NORMAL] = normals
  result.add_surface_from_arrays(source.surface_get_primitive_type(surface),arrays)
  result.surface_set_material(surface,source.surface_get_material(surface))
 meshes[key] = result
 return result
