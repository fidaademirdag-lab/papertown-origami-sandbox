class_name OrigamiGeometry
extends RefCounted

## Procedural flat-shaded origami mesh helpers (zero external 3D art assets).
## Every triangle uses unshared vertices and exact outward CW normals so fold
## creases catch light like crisp handmade cardstock.
## Vertex COLOR channels used by origami_paper.gdshader / origami_vine.gdshader:
##   R = mountain/crease ridge factor (1.0 = sharp fold highlight)
##   G = valley AO factor (0.0 = deep fold crease shadow, 1.0 = exposed facet)
##   B = tip curl / photophobic reaction weight (0.0..1.0)


static func add_flat_tri(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3,
	c0: Color, c1: Color, c2: Color,
	uv0: Vector2 = Vector2.ZERO, uv1: Vector2 = Vector2(1, 0), uv2: Vector2 = Vector2(0, 1)
) -> void:
	# Godot front face is clockwise when viewed from outside -> (p2 - p0) x (p1 - p0) points outward
	var n := (p2 - p0).cross(p1 - p0)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()

	st.set_normal(n)
	st.set_color(c0)
	st.set_uv(uv0)
	st.add_vertex(p0)

	st.set_normal(n)
	st.set_color(c1)
	st.set_uv(uv1)
	st.add_vertex(p1)

	st.set_normal(n)
	st.set_color(c2)
	st.set_uv(uv2)
	st.add_vertex(p2)


static func add_flat_quad(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
	c0: Color, c1: Color, c2: Color, c3: Color,
	uv0: Vector2 = Vector2(0, 0), uv1: Vector2 = Vector2(1, 0),
	uv2: Vector2 = Vector2(1, 1), uv3: Vector2 = Vector2(0, 1)
) -> void:
	add_flat_tri(st, p0, p1, p2, c0, c1, c2, uv0, uv1, uv2)
	add_flat_tri(st, p0, p2, p3, c0, c2, c3, uv0, uv2, uv3)


## Appends an accordion-pleated origami leaf directly into an active SurfaceTool.
## Local leaf frame: origin at petiole base, +Z along midrib toward leaf tip,
## +Y = leaf upper face normal, +X = leaf right side.
static func append_origami_leaf(
	st: SurfaceTool,
	origin: Vector3,
	axis_x: Vector3,
	axis_y: Vector3,
	axis_z: Vector3,
	length: float,
	width: float,
	fold_open: float,
	u_along_vine: float,
	curl_weight: float
) -> void:
	if length < 0.008 or width < 0.005:
		return

	# fold_open in [0, 1]: 0 = folded tightly shut along midrib, 1 = unfolded pleated origami leaf
	var open_w: float = lerpf(0.18, 1.0, fold_open)
	var dihedral_h: float = lerpf(0.28, 0.11, fold_open) * width
	var pleat_amp: float = lerpf(0.03, 0.075, fold_open) * width

	# 4 longitudinal chevron stations along the leaf blade (petiole -> widest -> taper -> pointed tip)
	var z_fracs: Array[float] = [0.0, 0.24, 0.56, 0.82, 1.0]
	var w_fracs: Array[float] = [0.06, 0.44, 0.52, 0.30, 0.0]
	var arch_y: Array[float] = [0.0, 0.055, 0.070, 0.025, -0.055]
	var pleat_sign: Array[float] = [0.0, 1.0, -0.65, 0.75, 0.0]

	var center_pts: Array[Vector3] = []
	var mid_l_pts: Array[Vector3] = []
	var mid_r_pts: Array[Vector3] = []
	var edge_l_pts: Array[Vector3] = []
	var edge_r_pts: Array[Vector3] = []

	for i in range(z_fracs.size()):
		var zf: float = z_fracs[i]
		var wf: float = w_fracs[i] * width * open_w
		var ay: float = arch_y[i] * length
		var ps: float = pleat_sign[i] * pleat_amp

		var c_pt := origin + axis_z * (zf * length) + axis_y * (ay - dihedral_h * 0.35 * (1.0 - zf * 0.5))
		var ml_pt := origin + axis_z * (zf * length - wf * 0.12) - axis_x * (wf * 0.52) + axis_y * (ay + dihedral_h * 0.32 + ps)
		var mr_pt := origin + axis_z * (zf * length - wf * 0.12) + axis_x * (wf * 0.52) + axis_y * (ay + dihedral_h * 0.32 + ps)
		var el_pt := origin + axis_z * (zf * length - wf * 0.24) - axis_x * wf + axis_y * (ay + dihedral_h * 0.68 - ps * 0.45)
		var er_pt := origin + axis_z * (zf * length - wf * 0.24) + axis_x * wf + axis_y * (ay + dihedral_h * 0.68 - ps * 0.45)

		center_pts.append(c_pt)
		mid_l_pts.append(ml_pt)
		mid_r_pts.append(mr_pt)
		edge_l_pts.append(el_pt)
		edge_r_pts.append(er_pt)

	var col_valley := Color(0.15, 0.22, curl_weight, 1.0)
	var col_ridge := Color(0.95, 0.96, curl_weight, 1.0)
	var col_edge := Color(0.82, 0.90, curl_weight, 1.0)

	for i in range(z_fracs.size() - 1):
		var uv_a := Vector2(0.5, u_along_vine)
		var uv_b := Vector2(0.8, u_along_vine)
		var uv_c := Vector2(1.0, u_along_vine)

		if i < z_fracs.size() - 2:
			# Right side: center -> mid_r -> edge_r
			add_flat_quad(
				st,
				center_pts[i], mid_r_pts[i], mid_r_pts[i + 1], center_pts[i + 1],
				col_valley, col_ridge, col_ridge, col_valley,
				uv_a, uv_b, uv_b, uv_a
			)
			add_flat_quad(
				st,
				mid_r_pts[i], edge_r_pts[i], edge_r_pts[i + 1], mid_r_pts[i + 1],
				col_ridge, col_edge, col_edge, col_ridge,
				uv_b, uv_c, uv_c, uv_b
			)
			# Left side: center -> mid_l -> edge_l (preserve outward +Y winding)
			add_flat_quad(
				st,
				center_pts[i], center_pts[i + 1], mid_l_pts[i + 1], mid_l_pts[i],
				col_valley, col_valley, col_ridge, col_ridge,
				uv_a, uv_a, uv_b, uv_b
			)
			add_flat_quad(
				st,
				mid_l_pts[i], mid_l_pts[i + 1], edge_l_pts[i + 1], edge_l_pts[i],
				col_ridge, col_ridge, col_edge, col_edge,
				uv_b, uv_b, uv_c, uv_c
			)
		else:
			# Pointed origami leaf tip triangles
			var tip := center_pts[i + 1]
			add_flat_tri(st, center_pts[i], mid_r_pts[i], tip, col_valley, col_ridge, col_ridge, uv_a, uv_b, uv_c)
			add_flat_tri(st, mid_r_pts[i], edge_r_pts[i], tip, col_ridge, col_edge, col_ridge, uv_b, uv_c, uv_c)
			add_flat_tri(st, center_pts[i], tip, mid_l_pts[i], col_valley, col_ridge, col_ridge, uv_a, uv_c, uv_b)
			add_flat_tri(st, mid_l_pts[i], tip, edge_l_pts[i], col_ridge, col_ridge, col_edge, uv_b, uv_c, uv_c)


## Builds a large 12-pleat radial folded green origami lotus shade canopy
## (the player's shadow-casting paper tool in 牧月纸镇).
static func build_origami_lotus_canopy(radius: float = 0.95) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var spokes: int = 16
	var center := Vector3(0.0, -0.05, 0.0)
	var col_center := Color(0.18, 0.25, 0.0, 1.0)
	var col_mtn := Color(0.95, 0.98, 0.0, 1.0)
	var col_val := Color(0.10, 0.32, 0.0, 1.0)
	var col_rim := Color(0.86, 0.92, 0.0, 1.0)

	var inner_ring: Array[Vector3] = []
	var outer_ring: Array[Vector3] = []
	var inner_cols: Array[Color] = []
	var outer_cols: Array[Color] = []

	for i in range(spokes):
		var a: float = TAU * float(i) / float(spokes)
		var is_mtn: bool = (i % 2 == 0)
		var r_in: float = radius * (0.54 if is_mtn else 0.46)
		var r_out: float = radius * (1.02 if is_mtn else 0.84)
		# Slight organic notch on one side like a lotus leaf
		if i == 0:
			r_out *= 0.72
		var y_in: float = 0.08 if is_mtn else -0.02
		var y_out: float = 0.14 if is_mtn else 0.02

		inner_ring.append(Vector3(cos(a) * r_in, y_in, sin(a) * r_in))
		outer_ring.append(Vector3(cos(a) * r_out, y_out, sin(a) * r_out))
		inner_cols.append(col_mtn if is_mtn else col_val)
		outer_cols.append(col_rim if is_mtn else col_val)

	for i in range(spokes):
		var j: int = (i + 1) % spokes
		add_flat_tri(
			st,
			center, inner_ring[i], inner_ring[j],
			col_center, inner_cols[i], inner_cols[j],
			Vector2(0.5, 0.5), Vector2(float(i) / spokes, 0.4), Vector2(float(j) / spokes, 0.4)
		)
		add_flat_quad(
			st,
			inner_ring[i], outer_ring[i], outer_ring[j], inner_ring[j],
			inner_cols[i], outer_cols[i], outer_cols[j], inner_cols[j],
			Vector2(float(i) / spokes, 0.4), Vector2(float(i) / spokes, 1.0),
			Vector2(float(j) / spokes, 1.0), Vector2(float(j) / spokes, 0.4)
		)

	return st.commit()


## Builds a faceted folded-cardstock box with crisp beveled ridge highlights
## (avoids sterile default BoxMesh look).
static func build_faceted_paper_box(size: Vector3, bevel: float = 0.03) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var bx := minf(bevel, hx * 0.25)
	var by := minf(bevel, hy * 0.25)
	var bz := minf(bevel, hz * 0.25)

	# 8 corners of a slightly chamfered/organic paper block
	var c_edge := Color(0.85, 0.92, 0.0, 1.0)
	var c_base := Color(0.35, 0.62, 0.0, 1.0)
	var c_top := Color(0.92, 0.96, 0.0, 1.0)

	# Slight paper fold irregularity on top edges
	var p000 := Vector3(-hx, -hy, -hz)
	var p100 := Vector3(hx, -hy, -hz)
	var p101 := Vector3(hx, -hy, hz)
	var p001 := Vector3(-hx, -hy, hz)

	var p010 := Vector3(-hx + bx * 0.35, hy, -hz + bz * 0.35)
	var p110 := Vector3(hx - bx * 0.35, hy, -hz + bz * 0.35)
	var p111 := Vector3(hx - bx * 0.35, hy, hz - bz * 0.35)
	var p011 := Vector3(-hx + bx * 0.35, hy, hz - bz * 0.35)

	var top_mid := Vector3(0.0, hy + by * 0.25, 0.0)

	# Top faceted pyramid crown (subtle cardstock bulge)
	add_flat_tri(st, p010, p110, top_mid, c_top, c_top, c_edge)
	add_flat_tri(st, p110, p111, top_mid, c_top, c_top, c_edge)
	add_flat_tri(st, p111, p011, top_mid, c_top, c_top, c_edge)
	add_flat_tri(st, p011, p010, top_mid, c_top, c_top, c_edge)

	# Bottom
	add_flat_quad(st, p000, p001, p101, p100, c_base, c_base, c_base, c_base)
	# +Z front
	add_flat_quad(st, p001, p011, p111, p101, c_base, c_edge, c_edge, c_base)
	# -Z back
	add_flat_quad(st, p100, p110, p010, p000, c_base, c_edge, c_edge, c_base)
	# +X right
	add_flat_quad(st, p101, p111, p110, p100, c_base, c_edge, c_edge, c_base)
	# -X left
	add_flat_quad(st, p000, p010, p011, p001, c_base, c_edge, c_edge, c_base)

	return st.commit()


## Builds a faceted origami paper river surface with gentle diagonal fold ripples.
static func build_origami_water_plane(width: float, length: float, seg_x: int = 10, seg_z: int = 16) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var grid: Array = []
	for iz in range(seg_z + 1):
		var row: Array[Vector3] = []
		var tz := float(iz) / float(seg_z)
		for ix in range(seg_x + 1):
			var tx := float(ix) / float(seg_x)
			var x := (tx - 0.5) * width
			var z := (tz - 0.5) * length
			var y := sin(ix * 1.45 + iz * 0.9) * 0.032 + cos(iz * 1.3 - ix * 0.7) * 0.022
			row.append(Vector3(x, y, z))
		grid.append(row)

	for iz in range(seg_z):
		for ix in range(seg_x):
			var a: Vector3 = grid[iz][ix]
			var b: Vector3 = grid[iz][ix + 1]
			var c: Vector3 = grid[iz + 1][ix + 1]
			var d: Vector3 = grid[iz + 1][ix]

			var ca := Color(clampf(0.45 + a.y * 8.0, 0.1, 1.0), clampf(0.6 + a.y * 5.0, 0.25, 1.0), 0.0, 1.0)
			var cb := Color(clampf(0.45 + b.y * 8.0, 0.1, 1.0), clampf(0.6 + b.y * 5.0, 0.25, 1.0), 0.0, 1.0)
			var cc := Color(clampf(0.45 + c.y * 8.0, 0.1, 1.0), clampf(0.6 + c.y * 5.0, 0.25, 1.0), 0.0, 1.0)
			var cd := Color(clampf(0.45 + d.y * 8.0, 0.1, 1.0), clampf(0.6 + d.y * 5.0, 0.25, 1.0), 0.0, 1.0)

			add_flat_tri(st, a, b, c, ca, cb, cc)
			add_flat_tri(st, a, c, d, ca, cc, cd)

	return st.commit()


## Builds a charming low-poly folded paper tree (18th-century storybook aesthetic).
static func build_origami_pine_tree(height: float = 1.6, radius: float = 0.52) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var tiers := 3
	var sides := 7
	var c_ridge := Color(0.95, 0.98, 0.0, 1.0)
	var c_val := Color(0.20, 0.40, 0.0, 1.0)

	for t in range(tiers):
		var y0 := height * (0.16 + 0.24 * t)
		var y1 := height * (0.56 + 0.22 * t)
		var r0 := radius * (1.0 - 0.24 * t)
		var apex := Vector3(0.0, y1, 0.0)
		var rot_off := t * 0.45

		for s in range(sides):
			var a0 := TAU * float(s) / float(sides) + rot_off
			var a1 := TAU * float(s + 1) / float(sides) + rot_off
			var am := (a0 + a1) * 0.5
			var p0 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p1 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var pm := Vector3(cos(am) * r0 * 0.78, y0 + 0.04, sin(am) * r0 * 0.78)
			add_flat_tri(st, apex, p0, pm, c_ridge, c_ridge, c_val)
			add_flat_tri(st, apex, pm, p1, c_ridge, c_val, c_ridge)

	return st.commit()


## Builds a faceted storybook paper gable roof.
static func build_origami_gable_roof(width: float, depth: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var hx := width * 0.5
	var hz := depth * 0.5
	var c_ridge := Color(0.96, 0.98, 0.0, 1.0)
	var c_eave := Color(0.32, 0.55, 0.0, 1.0)

	var fl := Vector3(-hx, 0.0, hz)
	var fr := Vector3(hx, 0.0, hz)
	var bl := Vector3(-hx, 0.0, -hz)
	var br := Vector3(hx, 0.0, -hz)
	var ridge_l := Vector3(-hx, height, 0.0)
	var ridge_r := Vector3(hx, height, 0.0)

	# Front slope (+Z)
	add_flat_quad(st, fl, ridge_l, ridge_r, fr, c_eave, c_ridge, c_ridge, c_eave)
	# Back slope (-Z)
	add_flat_quad(st, br, ridge_r, ridge_l, bl, c_eave, c_ridge, c_ridge, c_eave)
	# Left & right gables
	add_flat_tri(st, bl, ridge_l, fl, c_eave, c_ridge, c_eave)
	add_flat_tri(st, fr, ridge_r, br, c_eave, c_ridge, c_eave)
	# Bottom
	add_flat_quad(st, fl, fr, br, bl, c_eave, c_eave, c_eave, c_eave)

	return st.commit()
