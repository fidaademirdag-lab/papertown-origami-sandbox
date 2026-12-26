class_name OrigamiGeometry
extends RefCounted

## Procedural flat-shaded origami mesh library for 《牧月纸镇》 Chapter 2 Test.
## Builds crisp unshared-vertex folded paper geometry for vines, accordion leaves,
## origami frogs, sky lantern, fire swallow, dry knots, and papercraft props.


static func add_flat_tri(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3,
	c0: Color, c1: Color, c2: Color,
	uv0: Vector2 = Vector2.ZERO, uv1: Vector2 = Vector2(1, 0), uv2: Vector2 = Vector2(0, 1)
) -> void:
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

	var open_w: float = lerpf(0.18, 1.0, fold_open)
	var dihedral_h: float = lerpf(0.28, 0.11, fold_open) * width
	var pleat_amp: float = lerpf(0.03, 0.075, fold_open) * width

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

		center_pts.append(origin + axis_z * (zf * length) + axis_y * (ay - dihedral_h * 0.35 * (1.0 - zf * 0.5)))
		mid_l_pts.append(origin + axis_z * (zf * length - wf * 0.12) - axis_x * (wf * 0.52) + axis_y * (ay + dihedral_h * 0.32 + ps))
		mid_r_pts.append(origin + axis_z * (zf * length - wf * 0.12) + axis_x * (wf * 0.52) + axis_y * (ay + dihedral_h * 0.32 + ps))
		edge_l_pts.append(origin + axis_z * (zf * length - wf * 0.24) - axis_x * wf + axis_y * (ay + dihedral_h * 0.68 - ps * 0.45))
		edge_r_pts.append(origin + axis_z * (zf * length - wf * 0.24) + axis_x * wf + axis_y * (ay + dihedral_h * 0.68 - ps * 0.45))

	var col_valley := Color(0.15, 0.22, curl_weight, 1.0)
	var col_ridge := Color(0.95, 0.96, curl_weight, 1.0)
	var col_edge := Color(0.82, 0.90, curl_weight, 1.0)

	for i in range(z_fracs.size() - 1):
		var uv_a := Vector2(0.5, u_along_vine)
		var uv_b := Vector2(0.8, u_along_vine)
		var uv_c := Vector2(1.0, u_along_vine)

		if i < z_fracs.size() - 2:
			add_flat_quad(st, center_pts[i], mid_r_pts[i], mid_r_pts[i + 1], center_pts[i + 1], col_valley, col_ridge, col_ridge, col_valley, uv_a, uv_b, uv_b, uv_a)
			add_flat_quad(st, mid_r_pts[i], edge_r_pts[i], edge_r_pts[i + 1], mid_r_pts[i + 1], col_ridge, col_edge, col_edge, col_ridge, uv_b, uv_c, uv_c, uv_b)
			add_flat_quad(st, center_pts[i], center_pts[i + 1], mid_l_pts[i + 1], mid_l_pts[i], col_valley, col_valley, col_ridge, col_ridge, uv_a, uv_a, uv_b, uv_b)
			add_flat_quad(st, mid_l_pts[i], mid_l_pts[i + 1], edge_l_pts[i + 1], edge_l_pts[i], col_ridge, col_ridge, col_edge, col_edge, uv_b, uv_b, uv_c, uv_c)
		else:
			var tip := center_pts[i + 1]
			add_flat_tri(st, center_pts[i], mid_r_pts[i], tip, col_valley, col_ridge, col_ridge, uv_a, uv_b, uv_c)
			add_flat_tri(st, mid_r_pts[i], edge_r_pts[i], tip, col_ridge, col_edge, col_ridge, uv_b, uv_c, uv_c)
			add_flat_tri(st, center_pts[i], tip, mid_l_pts[i], col_valley, col_ridge, col_ridge, uv_a, uv_c, uv_b)
			add_flat_tri(st, mid_l_pts[i], tip, edge_l_pts[i], col_ridge, col_ridge, col_edge, uv_b, uv_c, uv_c)


## Origami Fire Swallow (折纸火燕) — sharp swept folded wings + forked swallow tail
static func build_origami_swallow(scale_len: float = 0.52) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := scale_len
	var cr := Color(0.98, 0.96, 0.8, 1.0)
	var cv := Color(0.35, 0.45, 0.4, 1.0)

	var beak := Vector3(0.0, 0.02 * s, -0.78 * s)
	var head_top := Vector3(0.0, 0.14 * s, -0.34 * s)
	var chest := Vector3(0.0, -0.10 * s, -0.22 * s)
	var back_mid := Vector3(0.0, 0.08 * s, 0.18 * s)
	var tail_c := Vector3(0.0, 0.01 * s, 0.40 * s)
	var tail_l := Vector3(-0.24 * s, 0.06 * s, 0.82 * s)
	var tail_r := Vector3(0.24 * s, 0.06 * s, 0.82 * s)
	var wing_l_mid := Vector3(-0.55 * s, 0.16 * s, -0.05 * s)
	var wing_r_mid := Vector3(0.55 * s, 0.16 * s, -0.05 * s)
	var wing_l_tip := Vector3(-1.05 * s, 0.28 * s, 0.34 * s)
	var wing_r_tip := Vector3(1.05 * s, 0.28 * s, 0.34 * s)

	# Body prism
	add_flat_tri(st, beak, head_top, wing_l_mid, cr, cr, cv)
	add_flat_tri(st, beak, wing_r_mid, head_top, cr, cv, cr)
	add_flat_tri(st, beak, chest, wing_l_mid, cr, cv, cv)
	add_flat_tri(st, beak, wing_r_mid, chest, cr, cv, cv)

	# Swept origami wings
	add_flat_tri(st, head_top, back_mid, wing_l_mid, cr, cv, cr)
	add_flat_tri(st, back_mid, wing_l_tip, wing_l_mid, cv, cr, cr)
	add_flat_tri(st, head_top, wing_r_mid, back_mid, cr, cr, cv)
	add_flat_tri(st, back_mid, wing_r_mid, wing_r_tip, cv, cr, cr)

	# Forked origami swallow tail
	add_flat_tri(st, back_mid, tail_c, tail_l, cr, cv, cr)
	add_flat_tri(st, back_mid, tail_r, tail_c, cr, cr, cv)
	add_flat_tri(st, chest, tail_c, back_mid, cv, cv, cr)

	return st.commit()


## Origami Jumping Frog (折纸绿蛙 / 黑蛙) — faceted folded triangular body + spring legs
static func build_origami_frog(scale_sz: float = 0.42) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := scale_sz
	var cr := Color(0.95, 0.96, 0.0, 1.0)
	var cv := Color(0.22, 0.35, 0.0, 1.0)

	var nose := Vector3(0.0, 0.20 * s, -0.58 * s)
	var back_peak := Vector3(0.0, 0.42 * s, 0.06 * s)
	var rump := Vector3(0.0, 0.16 * s, 0.48 * s)
	var side_l := Vector3(-0.36 * s, 0.14 * s, -0.08 * s)
	var side_r := Vector3(0.36 * s, 0.14 * s, -0.08 * s)
	var foot_fl := Vector3(-0.44 * s, 0.0, -0.34 * s)
	var foot_fr := Vector3(0.44 * s, 0.0, -0.34 * s)
	var knee_l := Vector3(-0.46 * s, 0.24 * s, 0.28 * s)
	var knee_r := Vector3(0.46 * s, 0.24 * s, 0.28 * s)
	var foot_bl := Vector3(-0.38 * s, 0.0, 0.56 * s)
	var foot_br := Vector3(0.38 * s, 0.0, 0.56 * s)

	# Upper folded back pyramid
	add_flat_tri(st, nose, back_peak, side_l, cr, cr, cv)
	add_flat_tri(st, nose, side_r, back_peak, cr, cv, cr)
	add_flat_tri(st, back_peak, rump, side_l, cr, cv, cv)
	add_flat_tri(st, back_peak, side_r, rump, cr, cv, cv)

	# Folded front legs
	add_flat_tri(st, nose, side_l, foot_fl, cr, cv, cr)
	add_flat_tri(st, nose, foot_fr, side_r, cr, cr, cv)

	# Accordion spring hind legs
	add_flat_tri(st, side_l, rump, knee_l, cv, cv, cr)
	add_flat_tri(st, knee_l, rump, foot_bl, cr, cv, cr)
	add_flat_tri(st, rump, side_r, knee_r, cv, cv, cr)
	add_flat_tri(st, rump, knee_r, foot_br, cv, cr, cr)

	return st.commit()


## Origami Sky Lantern (折纸孔明灯) — octagonal faceted glowing paper cupola
static func build_origami_sky_lantern(radius: float = 0.34, height: float = 0.62) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 8
	var cr := Color(0.95, 0.95, 0.0, 1.0)
	var cv := Color(0.35, 0.45, 0.0, 1.0)

	var rings_y: Array[float] = [0.0, height * 0.32, height * 0.78, height]
	var rings_r: Array[float] = [radius * 0.56, radius * 0.98, radius * 0.92, radius * 0.26]

	var rings: Array = []
	for j in range(rings_y.size()):
		var ring: Array[Vector3] = []
		for i in range(sides):
			var a := TAU * float(i) / float(sides)
			var r_mod := rings_r[j] * (1.04 if (i % 2 == 0) else 0.94)
			ring.append(Vector3(cos(a) * r_mod, rings_y[j], sin(a) * r_mod))
		rings.append(ring)

	for j in range(rings.size() - 1):
		var r0: Array = rings[j]
		var r1: Array = rings[j + 1]
		for i in range(sides):
			var ni := (i + 1) % sides
			var c_a := cr if (i % 2 == 0) else cv
			var c_b := cr if (ni % 2 == 0) else cv
			add_flat_quad(st, r0[i], r1[i], r1[ni], r0[ni], c_a, c_a, c_b, c_b)

	var top_c := Vector3(0.0, height + 0.05, 0.0)
	var top_r: Array = rings[rings.size() - 1]
	for i in range(sides):
		var ni := (i + 1) % sides
		add_flat_tri(st, top_c, top_r[ni], top_r[i], cr, cr, cr)

	return st.commit()


## Pale Brittle Dry Knot (浅色枯黑藤干结) — tangled jagged dry paper strips blocking a stair or clapper
static func build_dry_knot_cluster(radius: float = 0.55) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cr := Color(0.95, 0.95, 0.0, 1.0)
	var cv := Color(0.28, 0.35, 0.0, 1.0)

	# 7 crisscrossing angular brittle paper strips knotted together
	for strand in range(7):
		var phase := float(strand) * 1.13
		var tilt_x := sin(phase * 1.7) * 0.85
		var tilt_z := cos(phase * 1.3) * 0.85
		var axis_a := Vector3(cos(phase), tilt_x * 0.55, sin(phase)).normalized()
		var axis_b := Vector3(-sin(phase), tilt_z * 0.55, cos(phase)).normalized()
		var axis_n := axis_a.cross(axis_b).normalized()

		var segs := 10
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		for i in range(segs + 1):
			var t := float(i) / float(segs)
			var ang := (t - 0.5) * PI * 1.75 + phase
			var rad := radius * (0.48 + 0.42 * absf(sin(ang * 1.5 + float(strand))))
			var center := (axis_a * cos(ang) + axis_b * sin(ang)) * rad + axis_n * (sin(t * PI * 2.0 + phase) * radius * 0.38)
			var w := radius * 0.14 * (1.0 - 0.55 * absf(t - 0.5) * 2.0)
			var p_l := center + axis_n * w
			var p_r := center - axis_n * w
			if i > 0:
				add_flat_quad(st, prev_l, prev_r, p_r, p_l, cr, cv, cv, cr)
			prev_l = p_l
			prev_r = p_r

	return st.commit()


## Faceted paper box helper
static func build_faceted_paper_box(size: Vector3, bevel: float = 0.03) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var bx := minf(bevel, hx * 0.25)
	var by := minf(bevel, hy * 0.25)
	var bz := minf(bevel, hz * 0.25)

	var c_edge := Color(0.85, 0.92, 0.0, 1.0)
	var c_base := Color(0.35, 0.62, 0.0, 1.0)
	var c_top := Color(0.92, 0.96, 0.0, 1.0)

	var p000 := Vector3(-hx, -hy, -hz)
	var p100 := Vector3(hx, -hy, -hz)
	var p101 := Vector3(hx, -hy, hz)
	var p001 := Vector3(-hx, -hy, hz)

	var p010 := Vector3(-hx + bx * 0.35, hy, -hz + bz * 0.35)
	var p110 := Vector3(hx - bx * 0.35, hy, -hz + bz * 0.35)
	var p111 := Vector3(hx - bx * 0.35, hy, hz - bz * 0.35)
	var p011 := Vector3(-hx + bx * 0.35, hy, hz - bz * 0.35)
	var top_mid := Vector3(0.0, hy + by * 0.25, 0.0)

	add_flat_tri(st, p010, p110, top_mid, c_top, c_top, c_edge)
	add_flat_tri(st, p110, p111, top_mid, c_top, c_top, c_edge)
	add_flat_tri(st, p111, p011, top_mid, c_top, c_top, c_edge)
	add_flat_tri(st, p011, p010, top_mid, c_top, c_top, c_edge)
	add_flat_quad(st, p000, p001, p101, p100, c_base, c_base, c_base, c_base)
	add_flat_quad(st, p001, p011, p111, p101, c_base, c_edge, c_edge, c_base)
	add_flat_quad(st, p100, p110, p010, p000, c_base, c_edge, c_edge, c_base)
	add_flat_quad(st, p101, p111, p110, p100, c_base, c_edge, c_edge, c_base)
	add_flat_quad(st, p000, p010, p011, p001, c_base, c_edge, c_edge, c_base)
	return st.commit()
