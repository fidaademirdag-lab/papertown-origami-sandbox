class_name WorkshopProps
extends Node3D
## The desk accessories are modelled in metres. Static geometry is batched by
## finish so the small turned rims, stitching and rivets cost no extra draws.

enum Finish { WOOD, SILK, GLAZE, BRASS, STEEL, LANTERN, BULB, FITTING }

const GOLD := Color("#e8b365")
const OLD_GOLD := Color("#b47e43")
const PALE_GOLD := Color("#ffdb8c")
const TEAL := Color("#265459")
const INK := Color("#232032")
const CERAMIC := Color("#d0ded3")
const WALNUT := Color("#935b3b")
const EDGE := Color("#b97e4f")
const SHADE := Vector3(-0.629, 0.334, -0.257)

var _surfaces: Array[SurfaceTool] = []
var _frame := Transform3D.IDENTITY


func _ready() -> void:
	for i in Finish.size():
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces.append(surface)
	_parts_case()
	_desk_lamp()
	# No starter metal scissors or brush on the right desk — scissors are folded by the player in-game!
	_paper_corner_accent()
	for i in _surfaces.size():
		var part := MeshInstance3D.new()
		part.name = Finish.keys()[i]
		_surfaces[i].index()
		part.mesh = _surfaces[i].commit()
		part.material_override = _material(i)
		if i >= Finish.LANTERN:
			# Let the practical light escape the pleated paper shade.
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	_surfaces.clear()


func _material(finish: int) -> Material:
	# Unified thick matte textured cotton-paper whitebox finish across all desk props!
	# Keeps every prop cohesive with Paper Moon Pastoral's handmade thick-paper aesthetic.
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.normal_enabled = true
	mat.normal_texture = preload("res://assets/origami_bench_tex/Valley_Cotton_Normal.png")
	mat.normal_scale = 0.72
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(5.2, 5.2, 5.2)
	mat.roughness = 0.93
	mat.metallic = 0.0
	mat.metallic_specular = 0.12
	match finish:
		Finish.WOOD:
			mat.albedo_color = Color("#e7e1d7")
		Finish.SILK:
			mat.albedo_color = Color("#dfd9d0")
		Finish.GLAZE:
			mat.albedo_color = Color("#f0ece4")
		Finish.BRASS, Finish.FITTING:
			mat.albedo_color = Color("#ded6c8")
		Finish.STEEL:
			mat.albedo_color = Color("#d8d5dc")
		Finish.LANTERN:
			mat.albedo_color = Color("#f6efe2")
			mat.emission_enabled = true
			mat.emission = Color("#ffd59c")
			mat.emission_energy_multiplier = 0.24
		Finish.BULB:
			mat.albedo_color = Color("#fff3d6")
			mat.emission_enabled = true
			mat.emission = Color("#ffe0a6")
			mat.emission_energy_multiplier = 1.65
	return mat


# Stored colours are sRGB swatches. The mesh contains linear tints.
func _v(st: SurfaceTool, at: Vector3, normal: Vector3, tint: Color) -> void:
	st.set_normal(_frame.basis * normal)
	st.set_color(tint)
	st.add_vertex(_frame * at)


func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color, finish: int) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1.0e-18:
		return
	n = n.normalized()
	var st := _surfaces[finish]
	var tint := col.srgb_to_linear()
	_v(st, a, n, tint)
	_v(st, b, n, tint)
	_v(st, c, n, tint)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, finish: int) -> void:
	_tri(a, b, c, col, finish)
	_tri(a, c, d, col, finish)


func _strip(lo: PackedVector3Array, hi: PackedVector3Array, col: Color, finish: int) -> void:
	for i in lo.size():
		var j := (i + 1) % lo.size()
		_quad(lo[i], lo[j], hi[j], hi[i], col, finish)


func _circle(t: float) -> Vector3:
	return Vector3(cos(t), 0.0, sin(t))


# Revolve a section from its lower edge to its upper edge. The axis can also
# follow a brush or an inlaid pin. Keep radial normals smooth across the seam.
func _turn(center: Vector3, section: Array, col: Color, finish: int, sides := 36, axis := Vector3.UP) -> void:
	var x := Vector3.RIGHT if absf(axis.x) < 0.96 else Vector3.BACK
	x = (x - axis * x.dot(axis)).normalized()
	var z := x.cross(axis)
	var st := _surfaces[finish]
	var tint := col.srgb_to_linear()
	for i in sides:
		var t := TAU * i / sides
		var t2 := TAU * (i + 1) / sides
		var r := x * cos(t) + z * sin(t)
		var s := x * cos(t2) + z * sin(t2)
		for j in range(1, section.size()):
			var a: Vector2 = section[j-1]
			var b: Vector2 = section[j]
			var delta := b - a
			var na := (r * delta.y - axis * delta.x).normalized()
			var nb := (s * delta.y - axis * delta.x).normalized()
			var ca := center + axis * a.y
			var cb := center + axis * b.y
			if a.x > 0.0:
				_v(st, ca + r * a.x, na, tint)
				_v(st, ca + s * a.x, nb, tint)
				_v(st, cb + s * b.x, nb, tint)
			if b.x > 0.0:
				_v(st, ca + r * a.x, na, tint)
				_v(st, cb + s * b.x, nb, tint)
				_v(st, cb + r * b.x, na, tint)


func _rod(a: Vector3, b: Vector3, r1: float, r2: float, col: Color, finish: int, sides := 16) -> void:
	var h := a.distance_to(b)
	_turn(a, [Vector2.ZERO, Vector2(r1, 0.0), Vector2(r2, h), Vector2(0, h)], col, finish, sides, (b-a).normalized())


func _wire(points: PackedVector3Array, radius: float, col: Color, finish: int, ref := Vector3.UP, closed := false, sides := 8) -> void:
	var previous := PackedVector3Array()
	var n := points.size()
	for i in range(n + int(closed)):
		var b := points[(i + 1) % n] if closed else points[mini(i+1, n-1)]
		var a := points[(i + n - 1) % n] if closed else points[maxi(i-1, 0)]
		var tangent := (b-a).normalized()
		var x := tangent.cross(ref).normalized()
		var y := x.cross(tangent)
		var section := PackedVector3Array()
		for j in sides:
			var ang := TAU * j / sides
			section.append(points[i % n] + radius * (x * cos(ang) + y * sin(ang)))
		if i > 0:
			_strip(previous, section, col, finish)
		previous = section


func _oval(center: Vector3, rx: float, rz: float, width: float, col: Color, finish: int, angle := 0.0, count := 48) -> void:
	var pts := PackedVector3Array()
	for i in count:
		var offset := _circle(TAU*i/count) * Vector3(rx, 1.0, rz)
		pts.append(center + offset.rotated(Vector3.UP, angle))
	_wire(pts, width, col, finish, Vector3.UP, true)


func _outline(center: Vector3, width: float, depth: float, r: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for j in 4:
		var corner := Vector3(1 if j in [0, 3] else -1, 0, 1 if j < 2 else -1)
		corner *= Vector3(width * 0.5 - r, 0, depth * 0.5 - r)
		for i in 6:
			ring.append(center + corner + r * _circle(PI * 0.5 * (j + i/5.0)))
	return ring


func _slab(at: Vector3, size: Vector3, r: float, bevel: float, col: Color, finish: int) -> void:
	var foot := at - Vector3.UP * size.y * 0.5
	var top := at + Vector3.UP * size.y * 0.5
	var low := _outline(foot, size.x, size.z, r)
	var high := _outline(top - Vector3.UP * bevel, size.x, size.z, r)
	var face := _outline(top, size.x - bevel*2, size.z - bevel*2, r - bevel)
	_strip(low, high, col, finish)
	_strip(high, face, col.lightened(0.05), finish)
	for i in face.size():
		_tri(top, face[i], face[(i+1)%face.size()], col, finish)
		_tri(foot, low[(i+1)%low.size()], low[i], col, finish)


func _parts_case() -> void:
	_frame = Transform3D(Basis.IDENTITY, Vector3(-0.835, 0, 0.13))
	_slab(Vector3(0, 0.0095, 0), Vector3(0.33, 0.019, 0.75), 0.026, 0.004, Color("#69402e"), Finish.WOOD)
	# The stepped rim makes a real open cavity with a rolled outer edge.
	var edge := _outline(Vector3(0, 0.013, 0), 0.33, 0.75, 0.026)
	for f in [[0.33,0.75,0.026,0.047,WALNUT], [0.322,0.742,0.022,0.052,EDGE],
			[0.295,0.715,0.012,0.052,WALNUT], [0.287,0.707,0.009,0.048,EDGE],
			[0.287,0.707,0.009,0.016,Color("#70442f")]]:
		var next := _outline(Vector3(0, f[3], 0), f[0], f[1], f[2])
		_strip(edge, next, f[4], Finish.WOOD)
		edge = next
	_wire(_outline(Vector3(0, 0.0521, 0), 0.311, 0.731, 0.017), 0.00095, GOLD, Finish.BRASS, Vector3.UP, true)
	for i in 5:
		var z := (i - 2) * 0.15
		var shift := -signf(z) * 0.009 if i == 0 or i == 4 else 0.0
		_slab(Vector3(0, 0.021, z+shift), Vector3(0.286, 0.004, 0.144-2*absf(shift)), 0.008, 0.0015, Color("#533932"), Finish.SILK)
		# Recessed brass index plates with engraved Roman numerals.
		_slab(Vector3(-0.12,0.024,z), Vector3(0.027,0.002,0.027), 0.004,0.0006, OLD_GOLD, Finish.BRASS)
		_slab(Vector3(-0.12,0.025,z), Vector3(0.023,0.0012,0.023), 0.003,0.0004, Color("#383633"), Finish.GLAZE)
		var origin := Vector3(-0.12,0.02575,z)
		if i < 3:
			for j in i+1:
				_engrave(origin, (j - 0.5*i)*0.0048)
		else:
			if i == 3:
				_engrave(origin, -0.006)
				origin.x += 0.002
			_wire([origin+Vector3(-0.004,0,-0.005), origin+Vector3(0,0,0.005), origin+Vector3(0.004,0,-0.005)], 0.00095, PALE_GOLD, Finish.BRASS)
		if i < 4:
			_slab(Vector3(0,0.029,z+0.075), Vector3(0.292,0.024,0.009), 0.003,0.0017,WALNUT,Finish.WOOD)
	for x in [-0.149, 0.149]:
		for z in [-0.359, 0.359]:
			var joint := Vector3(x, 0.0522, z)
			_rod(joint, joint + Vector3.UP*0.0022, 0.0065, 0.005, GOLD, Finish.BRASS, 12)
			_wire([joint + Vector3(-0.0025,0.0023,-0.001), joint + Vector3(0.0025,0.0023,0.001)], 0.00075, INK, Finish.STEEL)
	_frame = Transform3D.IDENTITY


func _engrave(origin: Vector3, offset: float) -> void:
	_wire([origin+Vector3(offset,0,-0.005), origin+Vector3(offset,0,0.005)], 0.00085, PALE_GOLD, Finish.BRASS)


func _desk_lamp() -> void:
	var foot := Vector3(-0.97, 0.0, -0.43)
	_turn(foot, [Vector2(0,0.001), Vector2(0.119,0.001), Vector2(0.123,0.007),
			Vector2(0.122,0.015), Vector2(0.115,0.021), Vector2(0,0.021)], OLD_GOLD, Finish.BRASS, 64)
	_turn(foot, [Vector2(0.113,0.019), Vector2(0.11,0.028), Vector2(0.10,0.035),
			Vector2(0.082,0.042), Vector2(0.044,0.049), Vector2(0.037,0.056),
			Vector2(0,0.056)], TEAL, Finish.GLAZE, 64)
	_oval(foot + Vector3.UP*0.017, 0.118,0.118,0.003, PALE_GOLD, Finish.BRASS)
	_oval(foot + Vector3.UP*0.037, 0.094,0.094,0.0015, GOLD, Finish.BRASS)
	_turn(foot, [Vector2(0.045,0.048),Vector2(0.046,0.055),Vector2(0.032,0.06),
			Vector2(0.025,0.077),Vector2(0.024,0.091),Vector2(0.013,0.094)],GOLD, Finish.BRASS)
	_turn(foot, [Vector2(0.018,0.09), Vector2(0.018,0.16),Vector2(0.022,0.164),
			Vector2(0.022,0.172),Vector2(0.011,0.177)], TEAL, Finish.GLAZE)
	for y in [0.094, 0.159, 0.173]:
		_oval(foot + Vector3.UP*y, 0.019,0.019,0.0021, PALE_GOLD, Finish.BRASS)
	var knob := foot + Vector3(0.048,0.04,0.053)
	_turn(knob, [Vector2(0.019,-0.004),Vector2(0.019,0.008),Vector2(0.013,0.012),
			Vector2(0.013,0.022),Vector2(0.01,0.026),Vector2(0.0,0.026)], GOLD, Finish.BRASS)
	_wire([knob+Vector3(0.0,0.026,0.007),knob+Vector3(0.0,0.026,-0.003)],0.0014,INK,Finish.STEEL)
	var cord := Curve3D.new()
	cord.add_point(foot + Vector3(-0.10,0.009,0.0),Vector3.ZERO,Vector3(-0.24,0.0,0.025))
	cord.add_point(Vector3(-1.44,0.006,-0.58),Vector3(0.105,0,0.19))
	_wire(cord.tessellate(5, 5.0),0.006,INK,Finish.SILK)
	var arch := Curve3D.new()
	arch.add_point(foot + Vector3.UP*0.169,Vector3.ZERO,Vector3(-0.022,0.26,0.0))
	arch.add_point(SHADE + Vector3.UP*0.088,Vector3(0.003,0.137,-0.015))
	var arc := arch.tessellate(6,4.0)
	_wire(arc,0.0122,GOLD,Finish.FITTING,Vector3.BACK,false,16)
	# Round shade with alternating mountain and valley pleats, brass bindings,
	# suspended bulb and a separate linen inner lining.
	var lower := PackedVector3Array()
	var hem := PackedVector3Array()
	var crown := PackedVector3Array()
	var neck := PackedVector3Array()
	var count := 64
	for i in count:
		var dir := _circle(TAU*i/count)
		var pleat := float(i % 2)
		lower.append(SHADE + dir * (0.142 - pleat*0.013) + Vector3.DOWN*(0.067 - 0.004*pleat))
		hem.append(SHADE + dir * (0.138 - pleat*0.013) + Vector3.DOWN*(0.058 - 0.004*pleat))
		crown.append(SHADE + dir * (0.064 - pleat*0.006) + Vector3.UP*0.065)
		neck.append(SHADE + dir * (0.057 - pleat*0.005) + Vector3.UP*0.074)
	for i in count:
		var j := (i+1) % count
		var tone := Color("#ffdfa0") if i % 2 == 0 else Color("#e99e50")
		_quad(lower[i],lower[j],hem[j],hem[i],OLD_GOLD,Finish.FITTING)
		_quad(hem[i],hem[j],crown[j],crown[i],tone,Finish.LANTERN)
		_quad(crown[i],crown[j],neck[j],neck[i],OLD_GOLD,Finish.FITTING)
		if i % 4 == 0:
			var a := hem[i].lerp(crown[i], 0.23)
			var b := hem[i].lerp(crown[i], 0.42)
			var out := _circle(TAU*i/count) * 0.00125
			var left := hem[i-1].lerp(crown[i-1], 0.32)
			var right := hem[j].lerp(crown[j], 0.32)
			var mid := a.lerp(b,0.5)
			_tri(a+out, mid.lerp(left,0.55)+out,b+out,GOLD,Finish.FITTING)
			_tri(a+out,b+out,mid.lerp(right,0.55)+out,GOLD,Finish.FITTING)
	_wire(lower,0.0022,GOLD,Finish.FITTING,Vector3.UP,true)
	_wire(hem,0.0015,PALE_GOLD,Finish.FITTING,Vector3.UP,true)
	_turn(SHADE, [Vector2(0.061,0.064),Vector2(0.063,0.07),Vector2(0.058,0.075),
			Vector2(0.035,0.083),Vector2(0.031,0.096),Vector2(0.02,0.102),Vector2(0,0.102)],GOLD,Finish.FITTING)
	_oval(SHADE+Vector3.UP*0.075,0.055,0.055,0.0024,PALE_GOLD,Finish.FITTING)
	_turn(SHADE,[Vector2(0.013,-0.015),Vector2(0.022,0.014),Vector2(0.024,0.065)],OLD_GOLD,Finish.FITTING)
	_turn(SHADE,[Vector2(0,-0.084),Vector2(0.017,-0.08),Vector2(0.031,-0.069),
			Vector2(0.039,-0.052),Vector2(0.04,-0.038),Vector2(0.035,-0.024),
			Vector2(0.019,-0.009),Vector2(0.016,0.005)],Color("#fff2c0"),Finish.BULB)
	var chain := SHADE + Vector3(-0.06,-0.058,0.098)
	_rod(chain,chain + Vector3.DOWN*0.105,0.0015,0.0015,OLD_GOLD,Finish.FITTING,8)
	for j in 12:
		var bead := chain - Vector3.UP*(j * 0.0085)
		_rod(bead,bead+Vector3.DOWN*0.0045,0.0023,0.0027,PALE_GOLD,Finish.FITTING,8)
	_turn(chain,[Vector2(0,-0.138),Vector2(0.012,-0.123),Vector2(0.007,-0.11),Vector2(0.003,-0.102)], GOLD,Finish.FITTING,8)


func _paper_corner_accent() -> void:
	# Clean whitebox folded paper scrap resting quietly at the right corner (zero starter metal tools!)
	_frame = Transform3D(Basis(Vector3.UP, -0.36), Vector3(0.82, 0.002, 0.24))
	for side in [-1.0, 1.0]:
		var head := Vector3(0.0, 0.017, -0.026)
		var tail := Vector3(0.0, 0.001, 0.053)
		var joint := Vector3(0.023 * side, 0.0, 0.009)
		var tip := Vector3(0.105 * side, 0.055, -0.062)
		var back := Vector3(0.075 * side, 0.025, 0.063)
		var mid := Vector3(0.062 * side, 0.043, 0.008)
		_tri(head, joint, tail, Color("#eae4da"), Finish.SILK)
		_tri(head, tip, joint, Color("#e4ded4"), Finish.SILK)
		_tri(joint, tip, mid, Color("#ded8ce"), Finish.SILK)
		_tri(joint, mid, back, Color("#ece7de"), Finish.SILK)
		_tri(joint, back, tail, Color("#d8d2c8"), Finish.SILK)
	_frame = Transform3D.IDENTITY


func _ceramics() -> void:
	_frame = Transform3D(Basis(Vector3.UP, 0.15), Vector3(0.863, 0.0, 0.0))
	_slab(Vector3(0,0.008,0),Vector3(0.238,0.016,0.392),0.065,0.003,CERAMIC,Finish.GLAZE)
	var rim := _outline(Vector3(0,0.003,0),0.23,0.38,0.055)
	for row in [[0.269,0.425,0.063,0.009],[0.293,0.446,0.07,0.021],
			[0.304,0.459,0.072,0.038],[0.302,0.457,0.072,0.043],
			[0.294,0.449,0.069,0.044],[0.286,0.441,0.065,0.039],
			[0.269,0.425,0.061,0.025],[0.245,0.402,0.056,0.018],
			[0.222,0.376,0.058,0.015]]:
		var next := _outline(Vector3(0,row[3],0), row[0], row[1], row[2])
		_strip(rim, next, CERAMIC, Finish.GLAZE)
		rim = next
	_wire(_outline(Vector3(0,0.0439,0),0.299,0.454,0.07),0.0021,GOLD,Finish.BRASS,Vector3.UP,true)
	_wire(_outline(Vector3(0,0.0369,0),0.282,0.437,0.064),0.0014,TEAL,Finish.GLAZE,Vector3.UP,true)
	_wire(_outline(Vector3(0,0.0171,0),0.239,0.397,0.056),0.001,OLD_GOLD,Finish.BRASS,Vector3.UP,true)
	# A painted olive spray in the exposed corner of the porcelain basin.
	for k: float in [1.0,-1.0]:
		var spray := Vector3(0.094*k,0.0164,-0.104*k)
		var pts := PackedVector3Array()
		for i in 17:
			var u := i/16.0
			pts.append(spray + k*Vector3(-0.064*u*u,0,-0.072*u))
		_wire(pts,0.00088,TEAL,Finish.GLAZE)
		for i in range(2,16,2):
			var v := pts[i]
			var s := 1.0 if i % 4 == 0 else -1.0
			var tip := v + k * Vector3(-0.012-0.01*s,0,-0.01+0.01*s)
			var mid := tip.lerp(v,0.48)
			var off := (v-tip).cross(Vector3.UP).normalized()*0.0035
			_quad(v,mid+off,tip,mid-off,TEAL,Finish.GLAZE)
	# Folded rose-and-ivory tool cradle with a continuous zigzag section.
	for z in [-0.082, 0.08]:
		var profile := [-0.114,-0.103,-0.089,-0.075,-0.052,-0.022,0.033,0.088,0.105]
		var heights := [0.017,0.034,0.04,0.028,0.04,0.017,0.036,0.017,0.024]
		for j in range(1,profile.size()):
			var a := Vector3(profile[j-1],heights[j-1],z)
			var b := Vector3(profile[j],heights[j],z)
			var back := Vector3.BACK*0.032
			_quad(a,b,b+back,a+back,Color("#a6646c") if j % 2 else Color("#dba69a"),Finish.SILK)
			_wire([a+back,b+back],0.00085,Color("#f7dec5"),Finish.SILK)
	_brush()
	_frame *= Transform3D(Basis(Vector3.UP,0.116), Vector3(0.031,0.037,0.012))
	_scissors()
	_frame = Transform3D.IDENTITY


func _brush() -> void:
	var handle := Vector3(-0.075,0.041,0.0)
	_turn(handle,[Vector2(0.009,-0.116),Vector2(0.0105,-0.09),Vector2(0.008,0.135),
			Vector2(0.007,0.172), Vector2(0,0.176)],Color("#873e3b"),Finish.GLAZE,20,Vector3.BACK)
	_turn(handle,[Vector2(0.012,-0.132),Vector2(0.013,-0.126),Vector2(0.012,-0.109),
			Vector2(0.011,-0.092),Vector2(0.011,-0.087)],GOLD,Finish.BRASS,20,Vector3.BACK)
	for z in [-0.123,-0.116,-0.093,0.144,0.16]:
		var r := 0.0126 if z < 0.0 else 0.009
		_rod(handle+Vector3.BACK*z,handle+Vector3.BACK*(z+0.0028),r,r,PALE_GOLD,Finish.BRASS)
	_turn(handle,[Vector2(0.006,-0.172),Vector2(0.012,-0.15),Vector2(0.011,-0.13)],Color("#b08058"),Finish.SILK,18,Vector3.BACK)
	_turn(handle,[Vector2(0,-0.197),Vector2(0.004,-0.181),Vector2(0.0064,-0.17),
			Vector2(0.008,-0.164)],Color("#40313b"),Finish.SILK,18,Vector3.BACK)
	_rod(handle+Vector3.BACK*0.161,handle+Vector3.BACK*0.176,0.008,0.006,GOLD,Finish.BRASS)
	_oval(handle+Vector3.BACK*0.181,0.0045,0.008,0.0017,OLD_GOLD,Finish.BRASS)


func _scissors() -> void:
	# Two separate ground blades lie at different heights around one joint.
	for sign_x in [-1.0,1.0]:
		var hinge := Vector3(0.0, 0.004*sign_x, 0)
		var tip := hinge + Vector3(0.019*sign_x,0,-0.172)
		var edge := hinge + Vector3(-0.012*sign_x,0.001,0)
		var spine := hinge + Vector3(0.013*sign_x,0,0.003)
		var ridge := hinge + Vector3(0.007*sign_x,0.0035,-0.046)
		var point := hinge + Vector3(-0.012*sign_x,0,0.031)
		_tri(tip,ridge,edge,Color("#dccfc1"),Finish.STEEL)
		_tri(tip,spine,ridge,Color("#95a9ae"),Finish.STEEL)
		_tri(edge,ridge,spine,Color("#b6bdba"),Finish.STEEL)
		_tri(edge,spine,point,Color("#b6bdba"),Finish.STEEL)
		_wire([tip,spine,point],0.0019,Color("#a1a8a8"),Finish.STEEL)
		_wire([tip,edge],0.0012,Color("#fff5db"),Finish.STEEL)
		var lower := Vector3(-0.042*sign_x,0.003,0.112)
		var neck := Vector3(-0.02*sign_x,0.003,0.069)
		var grip := Curve3D.new()
		grip.add_point(hinge+Vector3.BACK*0.009,Vector3.ZERO,Vector3(-0.048*sign_x,0,0.049))
		grip.add_point(neck,Vector3(0.014*sign_x,0,-0.027))
		_wire(grip.tessellate(4,5.0),0.0072,GOLD,Finish.BRASS,Vector3.UP,false,12)
		_rod(neck-Vector3.UP*0.004,neck+Vector3.UP*0.006,0.011,0.009,GOLD,Finish.BRASS)
		_oval(lower,0.034,0.052,0.0078,GOLD,Finish.BRASS,-0.19*sign_x)
		_oval(lower+Vector3.UP*0.0035,0.030,0.048,0.0037,Color("#753135"),Finish.GLAZE,-0.19*sign_x)
	_turn(Vector3.ZERO,[Vector2(0.014,-0.007),Vector2(0.016,0.007),
			Vector2(0.013,0.012),Vector2(0.009,0.014),Vector2(0.0,0.014)],GOLD,Finish.BRASS,24)
	_rod(Vector3.UP*0.014,Vector3.UP*0.017,0.0075,0.0065,TEAL,Finish.GLAZE)
	_wire([Vector3(-0.004,0.017,0.002),Vector3(0.004,0.017,-0.002)],0.0009,GOLD,Finish.BRASS)


func _thread_and_paper() -> void:
	var spool := Vector3(0.967,0.0,0.341)
	var silk := Color("#ad4d4c")
	_turn(spool,[Vector2(0.0,0.001),Vector2(0.061,0.001),Vector2(0.064,0.005),
			Vector2(0.064,0.011),Vector2(0.059,0.014),Vector2(0.024,0.014),
			Vector2(0.024,0.093), Vector2(0.059,0.093),Vector2(0.064,0.097),
			Vector2(0.064,0.103),Vector2(0.059,0.107),Vector2(0.014,0.107),
			Vector2(0.014,0.0)],EDGE,Finish.WOOD,48)
	_rod(spool+Vector3.UP*0.014,spool+Vector3.UP*0.093,0.051,0.051,silk,Finish.SILK,36)
	for i in 19:
		var offset := spool + Vector3.UP*(0.016 + 0.0041*i)
		_oval(offset,0.051,0.051,0.0025,silk.lightened(0.08*(i%3)),Finish.SILK,0.0,32)
	_oval(spool+Vector3.UP*0.107,0.05,0.05,0.0016,GOLD,Finish.BRASS)
	_oval(spool+Vector3.UP*0.107,0.018,0.018,0.002,OLD_GOLD,Finish.BRASS)
	var strand := Curve3D.new()
	strand.add_point(spool + Vector3(0.041,0.04,0.028),Vector3.ZERO,Vector3(0.012,-0.035,0.081))
	strand.add_point(Vector3(0.897,0.003,0.465),Vector3(0.039,0,0.041),Vector3(-0.055,0,-0.058))
	strand.add_point(Vector3(0.75,0.003,0.479),Vector3(0.044,0,0.072))
	_wire(strand.tessellate(5,4.0),0.0015,silk,Finish.SILK)
	# A tiny folded moth. Front and reverse form distinct faces even side-on.
	_frame = Transform3D(Basis(Vector3.UP,-0.38),Vector3(0.761,0.002,0.33))
	for side in [-1.0,1.0]:
		var head := Vector3(0.0,0.017,-0.026)
		var tail := Vector3(0.0,0.001,0.053)
		var joint := Vector3(0.023*side,0,0.009)
		var tip := Vector3(0.105*side,0.055,-0.062)
		var back := Vector3(0.075*side,0.025,0.063)
		var mid := Vector3(0.062*side,0.043,0.008)
		_tri(head,joint,tail,Color("#e1b26f"),Finish.SILK)
		_tri(head,tip,joint,Color("#8ec4ba"),Finish.SILK)
		_tri(joint,tip,mid,Color("#699f9d"),Finish.SILK)
		_tri(joint,mid,back,Color("#b9d9c7"),Finish.SILK)
		_tri(joint,back,tail,Color("#507471"),Finish.SILK)
		_wire([head,tip,mid,back,tail],0.0009,Color("#f0dfbf"),Finish.SILK)
		_wire([head,Vector3(0.019*side,0.038,-0.047)],0.0011,GOLD,Finish.BRASS)
	_frame = Transform3D.IDENTITY
