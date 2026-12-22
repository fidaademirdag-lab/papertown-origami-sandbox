extends RefCounted
## A tiny scored-paper mesh builder shared by the living accessories.
## Faces use metres as texture coordinates so fibres match across sizes.

const HEM := Color("ffebbb")
const BACK := Color("815561")
const INK := Color("39283f")
const BRASS := Color("dea354")

var _st := SurfaceTool.new()

func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_smooth_group(-1)

func panel(points: Array, color: Color) -> void:
	var tint := color.srgb_to_linear()
	var from: Vector3 = points[0]
	var axis: Vector3 = (points[1]-from).normalized()
	var across: Vector3 = (points[-1]-from).normalized()
	for i in range(1,points.size()-1):
		for p: Vector3 in [from,points[i],points[i+1]]:
			var d := p-from
			_st.set_color(tint)
			_st.set_uv(Vector2(d.dot(axis),d.dot(across))*6.)
			_st.add_vertex(p)

func fan(corners: Array, ridge: Vector3, face: Color, reverse: Color) -> void:
	for i in corners.size():
		panel([corners[i-1],corners[i],ridge], face if i%2==0 else reverse)

func polygon(center: Vector3, a: Vector3, b: Vector3, color: Color, sides := 8) -> void:
	var loop := []
	for i in sides:
		var angle := TAU*i/sides+PI/sides
		loop.append(center+a*cos(angle)+b*sin(angle))
	panel(loop,color)

func finish() -> ArrayMesh:
	_st.generate_normals()
	_st.generate_tangents()
	return _st.commit()

static func stock() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.normal_enabled = true
	m.normal_texture = preload("res://assets/textures/Valley_Cotton_Normal.png")
	m.normal_scale = .38
	m.roughness = .87
	m.metallic_specular = .22
	return m
