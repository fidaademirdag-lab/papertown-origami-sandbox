extends RefCounted
## A batch of individually creased coloured sheets with a shared fibre material.
## Local coordinates are kept on moving bodies. One draw per moving component.
const CARD := preload("res://shaders/arena_cardstock.gdshader")
const PULP := preload("res://assets/textures/08B_Origami_Broadleaf_Tree_Full_Pulp_DDD0B8.png")
const COTTON := preload("res://assets/textures/Valley_Cotton_Normal.png")
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _indices := PackedInt32Array()
var _inks := PackedColorArray()
var _uv := PackedVector2Array()

static func fibre_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CARD
	mat.set_shader_parameter("pulp",PULP)
	mat.set_shader_parameter("cotton",COTTON)
	return mat

func finish(parent: Node3D, mat: Material, title: String) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _inks
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(node)
	return node

func panel(points: Array, ink: String, light := 0.0) -> void:
	var normal: Vector3 = (points[1]-points[0]).cross(points[2]-points[0]).normalized()
	if normal.length_squared() < 0.9:
		return
	var tint := Color(ink).srgb_to_linear()
	tint.a = light * 0.2
	var axis := normal.abs().max_axis_index()
	var first := _vertices.size()
	for p: Vector3 in points:
		_vertices.append(p)
		_normals.append(normal)
		_inks.append(tint)
		_uv.append(Vector2(p[(axis+1)%3],p[(axis+2)%3])*1.65)
	for i in range(1,points.size()-1):
		_indices.append(first)
		_indices.append(first+i+1)
		_indices.append(first+i)

func _box(p: Vector3, x: Vector3, y: Vector3, z: Vector3, ink: String, light: float) -> void:
	for side: float in [-1.0,1.0]:
		var a := p+x*side
		var b := p+y*side
		var c := p+z*side
		panel([a-y-z,a+y-z,a+y+z,a-y+z],ink,light)
		panel([b-x-z,b+x-z,b+x+z,b-x+z],ink,light)
		panel([c-x-y,c+x-y,c+x+y,c-x+y],ink,light)

func box(p: Vector3, size: Vector3, ink: String, light := 0.0) -> void:
	_box(p,Vector3.RIGHT*size.x*.5,Vector3.UP*size.y*.5,Vector3.BACK*size.z*.5,ink,light)

func beam(a: Vector3,b: Vector3,width: float,ink: String,light := 0.0,depth := -1.0) -> void:
	var along := (b-a).normalized()
	var across := along.cross(Vector3.BACK if absf(along.z)<.97 else Vector3.UP).normalized()
	var back := across.cross(along)
	_box((a+b)*.5,across*width*.5,(b-a)*.5,back*(width if depth<0 else depth)*.5,ink,light)

static func radial(angle: float) -> Vector3:
	return Vector3(sin(angle),0,cos(angle))

## Folded truncated polygon with open ends. Alternating panels are the valleys.
func band(p: Vector3, r0: float, r1: float, height: float, count: int, ink: String,
		shade := "", light := 0.0, twist := 0.0, pleat := 1.0) -> void:
	for i in count:
		var a := (i-.5)*TAU/count
		var b := (i+.5)*TAU/count
		var u := 1.0 if i%2==0 else pleat
		var v := pleat if i%2==0 else 1.0
		var colour := ink if i%2==0 or shade=="" else shade
		var tip := p+Vector3.UP*height
		var lo := p+radial(a)*r0*u
		var hi := p+radial(b)*r0*v
		var left := tip+radial(a+twist)*r1*u
		var right := tip+radial(b+twist)*r1*v
		if r0<.0001:
			panel([p,right,left],colour,light)
		elif r1<.0001:
			panel([lo,hi,tip],colour,light)
		else:
			panel([lo,hi,right,left],colour,light)

func disk(p: Vector3, r: float, count: int, ink: String, light := 0.0) -> void:
	band(p,r,0.0,0.0,count,ink,"",light)

func star(p: Vector3, r: float, ink: String, light := .0, horizontal := false, rays := 4) -> void:
	var n := Vector3.UP if horizontal else Vector3.BACK
	var up := Vector3.FORWARD if horizontal else Vector3.UP
	var center := p+n*r*.23
	for i in rays*2:
		var a := TAU*i/(rays*2)
		var b := TAU*(i+1)/(rays*2)
		var one := p+(up*cos(a)+Vector3.RIGHT*sin(a))*r*(1.0 if i%2==0 else .35)
		var two := p+(up*cos(b)+Vector3.RIGHT*sin(b))*r*(.35 if i%2==0 else 1.0)
		panel([center,one,two],ink,light*(1.0 if i%2 else .67))

func lantern(p: Vector3,r: float,ink: String,shade: String) -> void:
	band(p-Vector3.UP*r, r*.52,r,.86*r,16,ink,shade,1.2,0,.91)
	band(p-Vector3.UP*.14*r,r,r*.91,.65*r,16,ink,shade,1.7,0,.91)
	band(p+Vector3.UP*.51*r,r*.91,r*.52,.51*r,16,ink,shade,1.2,0,.91)
	for sign_y: float in [-1.,1.]:
		var collar := p+Vector3.UP*r*sign_y
		band(collar,r*.59,r*.58,r*.22*sign_y,8,"85484b","9f5a4d")
		band(collar,r*.60,r*.60,r*.09*sign_y,8,"f8cc7e","e1a858",.4)
		disk(collar+Vector3.UP*r*.22*sign_y,r*.58,8,"8e4451")
	for i in 8:
		var axis := radial(TAU*(i-.25)/8.)
		var a := p+axis*r*.52-Vector3.UP*r
		var b := p+axis*r-Vector3.UP*.14*r
		var c := p+axis*.91*r+Vector3.UP*.51*r
		var d := p+axis*r*.52+Vector3.UP*r
		for pair in [[a,b],[b,c],[c,d]]:
			beam(pair[0],pair[1],.043*r,"fbd092",.36)
	band(p-Vector3.UP*r*1.22,r*.075,r*.19,-r*.63,8,"d76c5d","a8474d",.15)
	star(p+Vector3.BACK*r*1.02,r*.39,"ffe8b4",1.2)
