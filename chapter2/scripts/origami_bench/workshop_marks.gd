extends MeshInstance3D
## Clean minimalist editorial origami diagram graphics (Yoshizawa-Randlett / Paper Trail style).
## Single hairline slate-ink fold lines, soft translucent destination anchors, and sleek open-chevron arcs.
const SLATE := Color(0.15, 0.14, 0.21, 0.94)
const SLATE_SOFT := Color(0.20, 0.19, 0.28, 0.68)
const ACCENT := Color(0.84, 0.39, 0.17, 0.98)
const ACCENT_SOFT := Color(0.84, 0.39, 0.17, 0.36)
const IVORY := Color(0.99, 0.97, 0.94, 0.98)
const CUT_INK := Color(0.78, 0.23, 0.19, 0.94)

var _ink := ImmediateMesh.new()
var _material := StandardMaterial3D.new()
var _height := 0.0
var _drawing := false
var _phase := 0.0


func _ready() -> void:
	mesh = _ink
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.no_depth_test = true
	_material.render_priority = 4


func start(height: float, clock: float) -> void:
	_ink.clear_surfaces()
	_drawing = false
	_height = height
	_phase = clock


func finish() -> void:
	if _drawing:
		_ink.surface_end()
		_drawing = false


func _v(p: Vector2, color: Color) -> void:
	_v3(Vector3(p.x, _height, p.y), color)


func _v3(p: Vector3, color: Color) -> void:
	if not _drawing:
		_ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material)
		_drawing = true
	_ink.surface_set_color(color)
	_ink.surface_add_vertex(p)


func _tri(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	_v(a, color)
	_v(b, color)
	_v(c, color)


func _line(a: Vector2, b: Vector2, w: float, color: Color) -> void:
	if a.distance_squared_to(b) < 1e-10:
		return
	var n := (b - a).normalized().orthogonal() * (0.5 * w)
	_tri(a - n, a + n, b - n, color)
	_tri(b - n, a + n, b + n, color)


func _ring(at: Vector2, r: float, w: float, col: Color, solid: bool = false) -> void:
	var last := at + Vector2.RIGHT * r
	for i in range(1, 33):
		var b := at + Vector2.from_angle(TAU * i / 32.0) * r
		if solid:
			_tri(at, last, b, col)
		else:
			_line(last, b, w, col)
		last = b


func handle(at: Vector2, guide := false, alpha := 1.0) -> void:
	# Clean Swiss-editorial tactile handle: crisp breathing ring + ivory contrast halo + ink dot
	var wave := 0.5 + 0.5 * sin(_phase * 3.2)
	var r := (0.020 + 0.0038 * wave) if guide else (0.015 + 0.0022 * wave)
	var col := Color(ACCENT.r, ACCENT.g, ACCENT.b, ACCENT.a * alpha) if guide else Color(SLATE.r, SLATE.g, SLATE.b, SLATE.a * alpha)
	_ring(at, r, 0.0034, col)
	_ring(at, 0.0076, 0.0, Color(IVORY.r, IVORY.g, IVORY.b, alpha), true)
	_ring(at, 0.0048, 0.0, col, true)


func _dashes(a: Vector2, b: Vector2, cut: bool, locked: bool, alpha := 1.0) -> void:
	# Single clean uniform dashed line (Yoshizawa-Randlett valley-fold style — crisp editorial pen weight)
	var length := a.distance_to(b)
	if length < 0.0002:
		return
	var dir := (b - a) / length
	var period := 0.022 if cut else 0.026
	var dash_len := period * 0.54
	var offset := -period * fposmod(_phase * 0.45, 1.0) if cut else 0.0
	var base := CUT_INK if cut else (ACCENT if locked else SLATE)
	var tint := Color(base.r, base.g, base.b, base.a * alpha)
	while offset < length:
		var u := a + dir * maxf(offset, 0.0)
		var v := a + dir * minf(offset + dash_len, length)
		if offset + dash_len > 0.0:
			_line(u, v, 0.0038 if not locked else 0.0044, tint)
		offset += period


func axes(segments: Array, locked: bool, alpha := 1.0) -> void:
	for seg in segments:
		_dashes(seg.a, seg.b, false, locked, alpha)


func alignment(a: Vector2, b: Vector2) -> void:
	# Crisp continuous terracotta-accent registration line when two edges align
	_line(a, b, 0.0052, ACCENT_SOFT)
	_line(a, b, 0.0024, ACCENT)
	for p in [a, b]:
		_ring(p, 0.0034, 0.0, ACCENT, true)


func _ribbon(a: Vector3, b: Vector3, width: float, color: Color, eye: Vector3) -> void:
	var side := (b - a).cross(eye - a)
	if side.length_squared() < 1e-12:
		return
	side = side.normalized() * (0.5 * width)
	_v3(a - side, color)
	_v3(a + side, color)
	_v3(b - side, color)
	_v3(b - side, color)
	_v3(a + side, color)
	_v3(b + side, color)


func sculpt_hinge(a: Vector3, b: Vector3, center: Vector2, degrees: float, paired: bool, eye: Vector3) -> void:
	var axis := (b - a).normalized()
	if axis.is_zero_approx():
		return
	_ribbon(a, b, 0.0028, ACCENT, eye)
	var midpoint := (a + b) * 0.5
	var radial := axis.cross(Vector3.UP).normalized()
	if radial.is_zero_approx():
		radial = axis.cross(Vector3.FORWARD).normalized()
	if radial.dot(Vector3(center.x, _height, center.y) - midpoint) < 0.0:
		radial = -radial
	var radius := clampf(a.distance_to(b) * 0.16, 0.024, 0.048)
	var angle := deg_to_rad(degrees) * (0.5 if paired else 1.0)
	for i in (2 if paired else 1):
		var offset := radial * radius * (1.0 if i == 0 else -1.0)
		var sweep := angle if axis.cross(offset).y >= 0.0 else -angle
		var last := midpoint + offset
		var count := maxi(1, ceili(absf(sweep) * 10.0))
		for j in range(1, count + 1):
			var p := midpoint + offset.rotated(axis, sweep * float(j) / count)
			_ribbon(last, p, 0.0020, SLATE, eye)
			last = p
		_ribbon(midpoint, last, 0.0022, ACCENT, eye)


func target(at: Vector2, alpha := 1.0) -> void:
	# Crisp editorial destination ring (clean ivory halo + terracotta stroke + center dot)
	var col := Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.96 * alpha)
	_ring(at, 0.0145, 0.0, Color(IVORY.r, IVORY.g, IVORY.b, 0.65 * alpha), true)
	_ring(at, 0.0145, 0.0034, col)
	_ring(at, 0.0040, 0.0, col, true)


func arrow(a: Vector2, b: Vector2, alpha := 1.0) -> void:
	# Sleek editorial curved motion arc with crisp open V-chevron head
	var dir := (b - a).normalized()
	var length := a.distance_to(b)
	if length < 0.032:
		return
	var from := a + dir * minf(0.028, length * 0.12)
	var to := b - dir * minf(0.022, length * 0.10)
	var ctrl := (a + b) * 0.5 + dir.orthogonal() * minf(0.086, length * 0.24)
	var stroke_col := Color(SLATE.r, SLATE.g, SLATE.b, 0.90 * alpha)
	var tail := from
	for i in range(1, 25):
		var t := i / 24.0
		var q := from.lerp(ctrl, t).lerp(ctrl.lerp(to, t), t)
		_line(tail, q, 0.0036, stroke_col)
		tail = q
	# Minimalist open chevron tip (2 crisp hairline strokes)
	var tangent := (to - ctrl).normalized()
	var normal := tangent.orthogonal()
	var wing_l := to - tangent * 0.020 + normal * 0.013
	var wing_r := to - tangent * 0.020 - normal * 0.013
	_line(wing_l, to, 0.0038, stroke_col)
	_line(wing_r, to, 0.0038, stroke_col)
	handle(a, true, alpha)
	target(b, alpha)


func cut_line(a: Vector2, b: Vector2, alpha := 1.0) -> void:
	_dashes(a, b, true, false, alpha)


func scissors(p: Vector2, dir: Vector2) -> void:
	var u := Vector2.RIGHT.rotated(-PI * 0.25) if dir.is_zero_approx() else dir.normalized()
	var n := u.orthogonal()
	var spread := 0.008 + 0.002 * sin(_phase * 12.0)
	for sign_value: int in [-1, 1]:
		var a := p - u * 0.018 + n * sign_value * spread
		var b := p + u * 0.025 - n * sign_value * spread
		_line(a, b, 0.0024, SLATE)
		_ring(a, 0.0068, 0.0020, SLATE)
	_ring(p, 0.0028, 0.0, CUT_INK, true)


func connector(p: Vector3, locked: bool) -> void:
	_height = p.y
	var c := Vector2(p.x, p.z)
	var r := 0.014 + 0.0018 * sin(_phase * 5.0)
	var color := ACCENT if locked else SLATE
	_ring(c, r, 0.0024, color)
	for i in range(4):
		var dir := Vector2.from_angle(PI * 0.5 * i)
		_line(c + dir * r * 0.65, c + dir * r * 1.35, 0.0022, color)
	_ring(c, 0.0030, 0.0, IVORY, true)


func tray_slot_highlight(slot_idx: int, occupied := false) -> void:
	if slot_idx < 0 or slot_idx >= 5:
		return
	var saved_h := _height
	_height = 0.028
	var cz := -0.17 + float(slot_idx) * 0.15
	var cx := -0.835
	var hw := 0.132
	var hh := 0.064
	var c := Color(CUT_INK.r, CUT_INK.g, CUT_INK.b, 0.72) if occupied else Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.92)
	var fill := Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.12) if not occupied else Color(CUT_INK.r, CUT_INK.g, CUT_INK.b, 0.08)
	var a := Vector2(cx - hw, cz - hh)
	var b := Vector2(cx + hw, cz - hh)
	var d := Vector2(cx + hw, cz + hh)
	var e := Vector2(cx - hw, cz + hh)
	_tri(a, b, d, fill)
	_tri(a, d, e, fill)
	_line(a, b, 0.0042, c)
	_line(b, d, 0.0042, c)
	_line(d, e, 0.0042, c)
	_line(e, a, 0.0042, c)
	_height = saved_h
