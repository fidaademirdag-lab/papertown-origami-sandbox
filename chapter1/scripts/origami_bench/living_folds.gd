extends RefCounted
## A piecewise-affine pop-up, applied once to the real, ironed desk mesh.
## Split triangles on each new hinge before lifting them. Adjacent paper leaves
## share the same displacement field, even across disjoint material UV islands.

const EPS := 0.000001

var _points: PackedVector3Array
var _normals: PackedVector3Array
var _uv: PackedVector2Array
var _edge: PackedVector2Array
var _tangents: PackedFloat32Array
var _center: Vector3
var _half: Vector3
var _motion: String
var _assembly: bool
var _layers: float

func inflate(source: Mesh, motion: String, assembled: bool) -> ArrayMesh:
	var data := source.surface_get_arrays(0)
	_points = data[Mesh.ARRAY_VERTEX]
	_normals = data[Mesh.ARRAY_NORMAL]
	_tangents = data[Mesh.ARRAY_TANGENT]
	_uv = data[Mesh.ARRAY_TEX_UV]
	_edge = data[Mesh.ARRAY_TEX_UV2]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var box := source.get_aabb()
	_center = box.get_center()
	_half = (box.size * 0.5).max(Vector3.ONE * .001)
	_motion = motion
	_assembly = assembled
	_layers = 1.85 if assembled else clampf(.058 / _half.y, 2.2, 6.4)
	var hinges := [Vector2(0, _center.x), Vector2(2, _center.z)]
	if not assembled:
		for side in [-1.0, 1.0]:
			hinges.append(Vector2(0, _center.x + side * .54 * _half.x))
			if motion in ["GLIDE", "FLOAT_SWIM", "HOVER_LIFT", "HOP"]:
				hinges.append(Vector2(2, _center.z + side * .52 * _half.z))
	var output := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var pieces: Array = [[indices[i], indices[i+1], indices[i+2]]]
		for hinge: Vector2 in hinges:
			var count := pieces.size()
			for j in count:
				_bisect(pieces, j, int(hinge.x), hinge.y)
		for polygon: Array in pieces:
			for j in range(1,polygon.size()-1):
				output.append(polygon[0])
				output.append(polygon[j])
				output.append(polygon[j+1])
	# Dual-shell cavity puff: separate upper folded layers upward and lower layers downward
	# so even arbitrary free-folded paper inflates into a real 3D hollow cavity!
	for i in _points.size():
		var p := _points[i] - _center
		var x := clampf(p.x / _half.x, -1.0, 1.0)
		var z := clampf(p.z / _half.z, -1.0, 1.0)
		var layer_sign := clampf(p.y / maxf(_half.y, 0.0005), -1.0, 1.0)
		var dome := maxf(0.0, 1.0 - 0.55 * x * x - 0.55 * z * z)
		var cavity_puff := (0.0 if assembled else 0.048) * dome * layer_sign
		var lift := _relief(x,z) + cavity_puff
		var dx := (_relief(x+.0005,z)-_relief(x-.0005,z)) / (.001*_half.x)
		var dz := (_relief(x,z+.0005)-_relief(x,z-.0005)) / (.001*_half.z)
		_points[i].y = maxf(0.0, _center.y + p.y * _layers + lift)
		var n := _normals[i]
		n.y /= _layers
		_normals[i] = Vector3(n.x - n.y*dx, n.y, n.z - n.y*dz).normalized()
		var k := i * 4
		var t := Vector3(_tangents[k],_tangents[k+1],_tangents[k+2])
		t.y = t.y * _layers + dx * t.x + dz * t.z
		t = t.normalized()
		for axis in 3:
			_tangents[k+axis] = t[axis]
	data[Mesh.ARRAY_VERTEX] = _points
	data[Mesh.ARRAY_NORMAL] = _normals
	data[Mesh.ARRAY_TANGENT] = _tangents
	data[Mesh.ARRAY_TEX_UV] = _uv
	data[Mesh.ARRAY_TEX_UV2] = _edge
	data[Mesh.ARRAY_INDEX] = output
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func _relief(x: float, z: float) -> float:
	var u := absf(x)
	var v := absf(z)
	if _assembly:
		var depth := minf(_half.x*.26,_half.z*.15)
		if _motion=="GLIDE" and _half.x>1.35*_half.z:
			# Open the two wide wing leaves along the spine of the assembly.
			return depth*(.5-.22*v)+minf(.126,_half.x*.32)*u
		return depth * (.74 - .52*u - .22*v)
	var a := maxf(0., u-.54)
	var b := maxf(0., v-.52)
	var amplitude := clampf(minf(_half.x, _half.z)*4.4, .25, 1.0)
	match _motion:
		"GLIDE":
			return amplitude*(.078 - .112*u + .26*a + .046*z + .057*b)
		"HOP":
			return amplitude*(.16 - .136*u - .094*v + .075*a + .09*b)
		"FLOAT_SWIM":
			return amplitude*(.018*u + .25*a + .045*v + .123*b)
		"SPIN_WHIRL":
			# Pitch opposing tips into the wind while keeping the slit ends joined.
			return amplitude*(.045*(1.-u)+.105*x*z+.12*a)
		"HOVER_LIFT":
			return amplitude*(.24 - .14*u - .12*v - .095*a - .07*b)
		"STATIC_STRUCT":
			return amplitude*(.16 - .10*u - .12*a + .035*v)
		_:
			return amplitude*(.13 - .085*u - .045*v)

func _bisect(pieces: Array, index: int, axis: int, line: float) -> void:
	var polygon: Array = pieces[index]
	var lo := false
	var hi := false
	for i: int in polygon:
		var off := _points[i][axis] - line
		lo = lo or off < -EPS
		hi = hi or off > EPS
	if not (lo and hi):
		return
	var left := []
	var right := []
	var prev: int = polygon[-1]
	for current: int in polygon:
		var a := _points[prev][axis] - line
		var b := _points[current][axis] - line
		if (a < -EPS and b > EPS) or (a > EPS and b < -EPS):
			var t := a / (a-b)
			var added := _points.size()
			_points.append(_points[prev].lerp(_points[current],t))
			_normals.append(_normals[prev].lerp(_normals[current],t))
			_uv.append(_uv[prev].lerp(_uv[current],t))
			_edge.append(_edge[prev].lerp(_edge[current],t))
			for c in 4:
				_tangents.append(lerpf(_tangents[4*prev+c],_tangents[4*current+c],t))
			left.append(added)
			right.append(added)
		if b <= EPS:
			left.append(current)
		if b >= -EPS:
			right.append(current)
		prev = current
	pieces[index] = left
	pieces.append(right)
