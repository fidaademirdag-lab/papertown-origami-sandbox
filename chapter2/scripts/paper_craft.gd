extends RefCounted
## Construction helpers. Every dimension is in metres. Parents may be in local space.
const Geometry = preload("res://scripts/origami_geometry.gd")
const PAPER = preload("res://shaders/origami_paper_gltf.gdshader")

static func group(parent: Node, title: String, at := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = title
	n.position = at
	parent.add_child(n)
	return n

static func mat(c: Color, glow := 0.0, metal := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = c
	material.roughness = 0.89 if metal == 0.0 else 0.38
	material.metallic = metal
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = c
		material.emission_energy_multiplier = glow
	if c.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material

static func cardstock(c: Color) -> ShaderMaterial:
	var paper := ShaderMaterial.new()
	paper.shader = PAPER
	paper.set_shader_parameter("paper_color", c)
	paper.set_shader_parameter("back_paper_color", c.darkened(0.035))
	paper.set_shader_parameter("bump_strength", 0.006)
	paper.set_shader_parameter("grain_strength", 0.063)
	paper.set_shader_parameter("fiber_scale", 38.0)
	return paper

static func mesh(parent: Node, title: String, at: Vector3, shape: Mesh, paper: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = title
	m.position = at
	m.mesh = shape
	m.material_override = paper
	parent.add_child(m)
	return m

static func solid(parent: Node, title: String, at: Vector3, shape: Shape3D, bits := 3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.position = at
	body.collision_layer = bits
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.name = "Shape"
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)
	return body

static func blocker(parent: Node, title: String, at: Vector3, size: Vector3, bits := 3) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return solid(parent,title,at,shape,bits)

static func box(parent: Node, title: String, at: Vector3, size: Vector3, paper: Material, bits := 0, bevel := 0.0) -> MeshInstance3D:
	var shape: Mesh
	if bevel > 0.0:
		shape = Geometry.build_faceted_paper_box(size,bevel)
	else:
		shape = BoxMesh.new()
		shape.size = size
	var m := mesh(parent,title,at,shape,paper)
	if bits:
		blocker(m,"Contact",Vector3.ZERO,size,bits)
	return m

static func beam(parent: Node, title: String, a: Vector3, b: Vector3, radius: float, paper: Material, ends := 8) -> MeshInstance3D:
	var cyl := CylinderMesh.new()
	cyl.height = a.distance_to(b)
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.radial_segments = ends
	cyl.rings = 1
	var m := mesh(parent,title,(a+b)/2.0,cyl,paper)
	var y := a.direction_to(b)
	var z := (Vector3.RIGHT if absf(y.x) < 0.89 else Vector3.FORWARD).cross(y).normalized()
	m.basis = Basis(y.cross(z),y,z)
	return m

static func ring(parent: Node, title: String, at: Vector3, radius: float, thickness: float, paper: Material) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = radius-thickness
	t.outer_radius = radius+thickness
	t.rings = 36
	t.ring_segments = 5
	var mi := mesh(parent,title,at,t,paper)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func lamp(parent: Node, title: String, at: Vector3, tint: Color, energy: float, radius: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = title
	light.light_color = tint
	light.position = at
	light.omni_range = radius
	light.omni_attenuation = 1.38
	light.light_energy = energy
	light.shadow_enabled = false
	light.light_specular = 0.35
	parent.add_child(light)
	return light

static func ramp(parent: Node, label: String, low: Vector3, high: Vector3, width: float, extra := 0.0) -> StaticBody3D:
	var half := (high-low).cross(Vector3.UP).normalized()*width*0.5
	var v := PackedVector3Array()
	for p: Vector3 in [low,high]:
		for side: Vector3 in [half,-half]:
			v.append(p+side-low)
			v.append(p+side-low-Vector3.UP*0.095)
	var shape := ConvexPolygonShape3D.new()
	shape.points = v
	var body := solid(parent,label,low,shape,1)
	if extra>0:
		var cap := CollisionShape3D.new()
		var slab := BoxShape3D.new()
		slab.size = Vector3(extra,0.095,width)
		cap.shape = slab
		cap.position = high-low+Vector3(signf(high.x-low.x)*extra*0.5,-0.0475,0)
		body.add_child(cap)
	return body

static func lettering(parent: Node, title: String, at: Vector3, words: String, height: float, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.name = title
	label.font_size = 52
	label.pixel_size = height/52.0
	label.text = words
	label.outline_size = 0
	label.modulate = tint
	label.position = at
	label.double_sided = false
	parent.add_child(label)
	return label

static func cast(from: Vector3, to: Vector3, world: World3D, bits := 2, exclude: Array[RID] = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from,to,bits,exclude)
	q.hit_back_faces = true
	return world.direct_space_state.intersect_ray(q)

static func arc(parent: Node, at: Vector3, end: Vector3, width: float, material: Material, from_angle: float, to_angle: float, count := 26) -> void:
	var radius := end.x
	var base := Vector3(radius*cos(from_angle),radius*sin(from_angle),0)
	for i in range(1,count+1):
		var phi := lerpf(from_angle,to_angle,float(i)/count)
		var tip := Vector3(radius*cos(phi),radius*sin(phi),0)
		beam(parent,"Moon",at+base,at+tip,width,material,5)
		base=tip
