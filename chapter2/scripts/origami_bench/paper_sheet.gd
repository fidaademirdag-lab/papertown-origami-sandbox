class_name PaperSheet
extends Node3D
## The paper lives in XZ. Each polygon carries its original (unfolded) UV
## coordinates, so the same crease, cut and material survive every reflection.

# Ordinary pinches start on the visible surface. A recipe can explicitly
# pinch a coincident edge from below or separate a leaf at an existing slit.
enum Grip { SURFACE, STACK, SEPARATED }

signal history_cleared
signal before_edit

const EPS := 1.0e-5
const MERGE := 1.0e-4
const FAR_ANCHOR := 0.014
const SPINE_GRAB := 0.008
const HINGE_TOL := 0.0015
const UNRESTRICTED_PINCH := {"min_layer":0, "hinges":[]}
const BRIDGE_TOLERANCE := 0.002
const GUIDE_ZONE := 0.048
const MIN_AREA := 1.0e-6
const SIZE := 0.78
const HALF := 0.39
const MAT_BOUNDS := Rect2(-0.62, -0.46, 1.24, 1.12)
const EDGE_THICKNESS := 0.00034
const PREVIEW_DISTANCE := 0.003
const COMMIT_DISTANCE := 0.015
const GOLD_THRESHOLD := 0.82
const MAX_RADIUS := 0.017
const PICK_RADIUS := 0.026
const PICK_TIE := 0.004
const EXPOSED_RIM := 0.0035
const COVER_GAP := 0.0008
const COVER_MIN := 0.003
const LOCK_DISTANCE := 0.008
const HOVER_LIFT := 0.012
const SPINE_STRIPS := 16
const RES := 512
const MAX_HISTORY := 24
const PULPS := {
	"fire":"03_Origami_Glowing_Flower_Pulp_FFF1C2.png",
	"wood":"08B_Origami_Broadleaf_Tree_Full_Pulp_DDD0B8.png",
	"sound":"01_Origami_Pine_Tree_Pulp_FAF8F2.png"
}

static func normalize_paper_type(kind: String) -> String:
	match kind:
		"fire", "wood", "sound":
			return kind
		"water", "cardstock":
			return "wood"
		_:
			return "fire"

# Geometry edits replace the face array. A drag can test several candidate
# hinges per event, all against that same settled outline.
var _fold_bounds := Rect2()
var faces: Array = []:
	set(value):
		faces = value
		_fold_bounds = _paper_bounds()
		_pinches.clear()
		_pinch_links.clear()
		_alignment_cache.clear()
		_sculpt_cache.clear()
var cuts: Array = []
var folds: Array = []
var stamps: Array = []
## Positive IDs refer to committed folds. Negative IDs refer to permanent UV stamps.
var sculpt_angles: Dictionary = {}
var _sculpt_cache := {}
var _sculpt_patches: Array = []
var _posed_hinges := {}
var paper_type := "fire"
var paper_shape: String = "square"
var half_extents := Vector2(HALF, HALF)
var last_trimmed_scraps: Array = []
var crease_tex: ImageTexture
var mat := ShaderMaterial.new()
var mesh_instance := MeshInstance3D.new()
var _canvas: Image
var _past: Array = []
var _future: Array = []
var _frames: Array = []
var _fold_steps: Array = []
var _next_fold_id := 1
var _unfold_tween: Tween
var _hover: Variant = null
var _hover_layer := -1
var _hover_faces := {}
var _hover_scale := 1.0
var _temporary := false
var _cache: Dictionary = {}
var _pinches: Dictionary = {}
var _pinch_links: Dictionary = {}
var _mirror_parts: Array = []
var _bridges: Dictionary = {}
var _slice: Dictionary = {}
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _tangents := PackedFloat32Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _indices := PackedInt32Array()

func _ready() -> void:
	mesh_instance.name = "Cotton"
	add_child(mesh_instance)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	mat.shader = load("res://shaders/origami_bench/cotton_paper.gdshader")
	mat.set_shader_parameter("fiber_tex", load("res://assets/origami_bench_tex/Valley_Cotton_Normal.png"))
	mat.set_shader_parameter("sizing_tex", load("res://assets/origami_bench_tex/01_Origami_Pine_Tree_Sizing_Matte.png"))
	mat.set_shader_parameter("burnished_tex", load("res://assets/origami_bench_tex/01_Origami_Pine_Tree_Sizing_Polished.png"))
	mat.set_shader_parameter("edge_pulp_tex", load("res://assets/origami_bench_tex/01_Origami_Pine_Tree_Pulp_F5F0E4.png"))
	mesh_instance.material_override = mat
	_canvas = Image.create(RES, RES, false, Image.FORMAT_RG8)
	crease_tex = ImageTexture.create_from_image(_canvas)
	mat.set_shader_parameter("crease_tex", crease_tex)
	reset_sheet(paper_type)

static func stock_extents(shape: String) -> Vector2:
	return Vector2(0.278, 0.393) if shape == "a4" else Vector2(HALF, HALF)

func _base_sheet() -> Dictionary:
	var hx := half_extents.x
	var hy := half_extents.y
	return {"verts": PackedVector2Array([Vector2(-hx,-hy), Vector2(hx,-hy),
			Vector2(hx,hy), Vector2(-hx,hy)]),
		"uvs": PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]),
		"layer": 0, "flipped": false, "group_id": 0, "fold_tags": PackedInt32Array()}

func reset_sheet(kind: String = "fire", shape: String = "") -> void:
	_cancel_motion()
	if not shape.is_empty():
		paper_shape = "a4" if shape == "a4" else "square"
	half_extents = stock_extents(paper_shape)
	_past.clear()
	_future.clear()
	history_cleared.emit()
	_frames = []
	_fold_steps = []
	sculpt_angles.clear()
	_next_fold_id = 1
	last_trimmed_scraps = []
	faces = [_base_sheet()]
	cuts = []
	folds = []
	stamps = []
	set_paper_type(kind)
	_refresh_canvas()
	_display()

func set_paper_type(kind: String) -> void:
	var canonical := normalize_paper_type(kind)
	paper_type = canonical
	mat.set_shader_parameter("paper_type", ["fire", "wood", "sound"].find(canonical))
	mat.set_shader_parameter("pulp_tex", load("res://assets/origami_bench_tex/" + PULPS[canonical]))

# Layer indices define the stacking order. Compression keeps even a densely
# folded sheet below 7.64 mm without flattening all high layers to one plane.
static func layer_height(layer: int) -> float:
	if layer <= 0:
		return 0.0
	if layer <= 8:
		return float(layer) * 0.00038
	var extra := float(layer - 8)
	return 8.0 * 0.00038 + 0.0046 * (extra / (extra + 22.0))

func top_height() -> float:
	var highest := 0
	for f in faces:
		highest = maxi(highest, f.layer)
	return layer_height(highest)

func snapshot() -> Dictionary:
	# Immutable curl plans are shared. Editable polygons, cuts and stamps are copied.
	return {"faces":faces.duplicate(true), "cuts":cuts.duplicate(true),
		"folds":folds.duplicate(true), "stamps":stamps.duplicate(true),
		"sculpt_angles":sculpt_angles.duplicate(),
		"paper_type":paper_type, "paper_shape":paper_shape, "half_extents":half_extents,
		"_frames":_frames.duplicate(), "_fold_steps":_fold_steps.duplicate(),
		"_next_fold_id":_next_fold_id}

func restore(state: Dictionary) -> void:
	_past.clear()
	_future.clear()
	history_cleared.emit()
	_restore_geometry(state)

func _restore_geometry(state: Dictionary) -> void:
	_cancel_motion()
	paper_shape = state.get("paper_shape", "square")
	half_extents = state.get("half_extents", stock_extents(paper_shape))
	last_trimmed_scraps = []
	faces = state.faces.duplicate(true)
	for f in faces:
		if not f.has("fold_tags"):
			f.fold_tags = PackedInt32Array()
	cuts = state.cuts.duplicate(true)
	folds = state.folds.duplicate(true)
	stamps = state.get("stamps", []).duplicate(true)
	_frames = state.get("_frames", []).duplicate()
	_fold_steps = state.get("_fold_steps", []).duplicate()
	_next_fold_id = state.get("_next_fold_id", folds.size() + 1)
	sculpt_angles.clear()
	var saved: Dictionary = state.get("sculpt_angles", {})
	for key in saved:
		var deg := clampf(float(saved[key]), 0.0, 165.0)
		if is_finite(deg) and deg >= 0.5 and _has_sculpt_hinge(int(key)):
			sculpt_angles[int(key)] = deg
	set_paper_type(state.paper_type)
	if state.has("_crease_data"):
		_canvas.set_data(RES, RES, false, Image.FORMAT_RG8, state._crease_data)
		crease_tex.update(_canvas)
	else:
		_refresh_canvas()
	_display()

func _history_entry() -> Dictionary:
	# Bounded to 24 entries (12 MiB of RG8). Replaying thousands of strokes
	# on every Ctrl+Z would otherwise stall heavily folded sheets.
	var state := snapshot()
	state["_crease_data"] = _canvas.get_data()
	return state

func _remember(previous: Dictionary = {}) -> void:
	before_edit.emit()
	_past.append(_history_entry() if previous.is_empty() else previous)
	if _past.size() > MAX_HISTORY:
		_past.pop_front()
	_future.clear()

func undo() -> bool:
	if _past.is_empty():
		return false
	_future.append(_history_entry())
	_restore_geometry(_past.pop_back())
	return true

func redo() -> bool:
	if _future.is_empty():
		return false
	_past.append(_history_entry())
	_restore_geometry(_future.pop_back())
	return true

func unfold(animate: bool = true) -> void:
	if folds.is_empty():
		flatten_sculpt()
		return
	_cancel_motion()
	_remember()
	sculpt_angles.clear()
	var previous := _frames if _frames.size() == folds.size() else []
	_frames = []
	_fold_steps = []
	folds = []
	if cuts.is_empty():
		faces = [_base_sheet()]
	else:
		var flat: Array = []
		for f in faces:
			var points := PackedVector2Array()
			for uv: Vector2 in f.uvs:
				points.append((uv - Vector2.ONE * 0.5) * (half_extents * 2.0))
			flat.append({"verts":points, "uvs":f.uvs, "layer":0,
				"flipped":false, "group_id":f.group_id, "fold_tags":PackedInt32Array()})
		faces = flat
		_update_groups()
	if animate and not previous.is_empty():
		_unfold_tween = create_tween()
		_unfold_tween.tween_method(_reverse_frame.bind(previous), float(previous.size()), 0.0,
			clampf(0.24 + 0.075 * previous.size(), 0.28, 0.92)).set_trans(Tween.TRANS_SINE)
		_unfold_tween.tween_callback(_display)
	else:
		_display()

func can_unfold_last() -> bool:
	return not _fold_steps.is_empty() and not folds.is_empty()

func unfold_last(animate := true) -> bool:
	if not can_unfold_last():
		return false
	_cancel_motion()
	_remember()
	var step: Dictionary = _fold_steps.pop_back()
	sculpt_angles.erase(step.id)
	folds.pop_back()
	if not _frames.is_empty():
		_frames.pop_back()
	if step.dirty:
		_open_surviving_faces(step)
	else:
		faces = step.pre_faces.duplicate(true)
		cuts = step.pre_cuts.duplicate(true)
	# Ink is in stock UV space. Neither path replaces the canvas or stamps.
	if animate and not step.dirty and not step.plan.is_empty():
		_unfold_tween = create_tween()
		_unfold_tween.tween_method(_render_step.bind(step.plan),1.0,0.0,0.24)
		_unfold_tween.tween_callback(_display)
	else:
		_display()
	return true

func _render_step(progress: float, plan: Dictionary) -> void:
	_render_unfold(plan,progress)

func _open_surviving_faces(step: Dictionary) -> void:
	var opened := []
	for face in faces:
		var f: Dictionary = face.duplicate()
		var tags: PackedInt32Array = face.fold_tags
		if tags.has(step.id):
			var a: Vector2 = step.a
			var b: Vector2 = step.b
			var twins: PackedInt32Array = f.get("twin_tags",PackedInt32Array())
			if twins.has(step.id):
				a = step.twin[0]
				b = step.twin[1]
				twins = twins.duplicate()
				twins.remove_at(twins.find(step.id))
				if twins.is_empty():
					f.erase("twin_tags")
				else:
					f.twin_tags = twins
			var normal := (b-a).normalized().orthogonal()
			f.verts = _reflected_verts(face,{"n":normal,"off":normal.dot(a)})
			f.flipped = not face.flipped
			tags = tags.duplicate()
			tags.remove_at(tags.find(step.id))
			f.fold_tags = tags
		# Every surviving convex patch is contained in exactly one pre-fold
		# UV face. Recover only stack order and rim metadata from that face.
		var uv := Vector2.ZERO
		for p: Vector2 in f.uvs:
			uv += p
		uv /= f.uvs.size()
		for prior in step.pre_faces:
			if Geometry2D.is_point_in_polygon(uv,prior.uvs):
				f.layer = -prior.layer if step.get("inverted",false) else prior.layer
				if prior.has("spines"):
					f.spines = prior.spines
				else:
					f.erase("spines")
				break
		opened.append(f)
	# Pack each patch down to the first free level above its supports.
	var ordered := opened.duplicate()
	ordered.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.layer < b.layer)
	for i in ordered.size():
		var level := 0
		for j in i:
			if ordered[j].layer >= level and _overlaps(ordered[i].verts,ordered[j].verts):
				level = ordered[j].layer+1
		ordered[i].layer = level
	faces = opened
	_update_groups()

func _reverse_frame(t: float, frames: Array) -> void:
	var index := clampi(floori(t), 0, frames.size() - 1)
	_render_unfold(frames[index], t - index)

func in_motion() -> bool:
	return _unfold_tween != null and _unfold_tween.is_running()

func finish_motion() -> void:
	if in_motion():
		_cancel_motion()
		_display()

func _cancel_motion() -> void:
	if _unfold_tween != null and _unfold_tween.is_valid():
		_unfold_tween.kill()
	_unfold_tween = null
	mesh_instance.transform = Transform3D.IDENTITY
	_cache = {}
	_mirror_parts.clear()
	_bridges.clear()
	_reset_hover()
	_temporary = false
	set_iron(-1.0)

func mirror_center_x() -> float:
	return _fold_bounds.get_center().x

func mirrored(point: Vector2) -> Vector2:
	return Vector2(2.0 * mirror_center_x() - point.x, point.y)

# A turned or cut sheet can never replay an old curl mesh. Replace the step
# records instead of mutating them, as earlier undo entries share the records.
func _invalidate_steps(motion := Transform2D.IDENTITY) -> void:
	_frames = []
	var turning := motion != Transform2D.IDENTITY
	if turning:
		for fold in folds:
			for key in ["a", "b", "start", "target"]:
				if fold.has(key):
					fold[key] = motion * fold[key]
	for i in _fold_steps.size():
		var step: Dictionary = _fold_steps[i].duplicate()
		step.dirty = true
		step.plan = {}
		if turning:
			step.a = motion * step.a
			step.b = motion * step.b
			if step.has("twin"):
				step.twin = motion * step.twin
			if motion.determinant() < 0.0:
				step.inverted = not step.get("inverted",false)
		_fold_steps[i] = step

func _transform_stock(motion: Transform2D) -> void:
	var turned := []
	var layers := {}
	for face in faces:
		layers[face.layer] = 0
	var levels := layers.keys()
	levels.sort()
	for i in levels.size():
		layers[levels[i]] = levels.size()-1-i
	for face in faces:
		var f: Dictionary = face.duplicate()
		f.verts = motion * face.verts
		if motion.determinant() < 0.0:
			f.flipped = not face.flipped
			f.layer = layers[face.layer]
		turned.append(f)
	faces = turned
	_invalidate_steps(motion)

func flip_over() -> bool:
	if faces.is_empty():
		return false
	_cancel_motion()
	_remember()
	var cx := mirror_center_x()
	var pivot := Vector3(cx, top_height() * 0.5, 0.0)
	var radius := _fold_bounds.size.x * 0.5
	# Render the original front up to edge-on, then the inverted stack. The
	# lower rim clears the desk by 6 cm at the top of the turn.
	_display()
	_transform_stock(Transform2D(Vector2.LEFT,Vector2.DOWN,Vector2(2.0*cx,0.0)))
	_unfold_tween = create_tween().set_trans(Tween.TRANS_SINE)
	var turn := _flip_pose.bind(pivot,radius)
	_unfold_tween.tween_method(turn,0.0,PI*0.5,0.15).set_ease(Tween.EASE_IN)
	_unfold_tween.tween_callback(_display)
	_unfold_tween.tween_method(turn,-PI*0.5,0.0,0.15).set_ease(Tween.EASE_OUT)
	return true

func _flip_pose(angle: float, pivot: Vector3, radius: float) -> void:
	var rotation_basis := Basis(Vector3.BACK,angle)
	var lift := Vector3.UP * ((radius + 0.06) * absf(sin(angle)))
	mesh_instance.transform = Transform3D(rotation_basis,pivot+lift-rotation_basis*pivot)

func _mat_offset(box: Rect2) -> Vector2:
	var limit := MAT_BOUNDS.grow(-0.003)
	var room := ((limit.size-box.size)*0.5).max(Vector2.ZERO)
	var center := limit.get_center()
	return box.get_center().clamp(center-room,center+room)-box.get_center()

func rotate_paper(angle_deg: float) -> bool:
	if faces.is_empty() or not is_finite(angle_deg) or is_zero_approx(fmod(angle_deg,360.0)):
		return false
	_cancel_motion()
	_remember()
	var angle := deg_to_rad(angle_deg)
	var center := _fold_bounds.get_center()
	var motion := Transform2D(angle,center-center.rotated(angle))
	var box := Rect2(motion * faces[0].verts[0],Vector2.ZERO)
	for face in faces:
		for point: Vector2 in face.verts:
			box = box.expand(motion * point)
	var shift := _mat_offset(box)
	motion.origin += shift
	_transform_stock(motion)
	_display()
	var spin := _spin_pose.bind(angle,center,shift)
	spin.call(0.0)
	_unfold_tween = create_tween()
	_unfold_tween.tween_method(spin,0.0,1.0,0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return true

func _spin_pose(t: float, angle: float, center: Vector2, shift: Vector2) -> void:
	# Godot's XZ work plane has the opposite handedness to a Y-axis spin.
	var basis_y := Basis(Vector3.UP,angle*(1.0-t))
	var pivot := Vector3(center.x,0.0,center.y)
	var travel := Vector3(shift.x,0.0,shift.y)
	var pose := Transform3D(basis_y,pivot+t*travel-basis_y*(pivot+travel))
	var flat := Transform2D(-angle*(1.0-t),Vector2(pose.origin.x,pose.origin.z))
	var box := Rect2(flat * faces[0].verts[0],Vector2.ZERO)
	for f in faces:
		for p: Vector2 in f.verts:
			box = box.expand(flat * p)
	var delta := _mat_offset(box)
	pose.origin += Vector3(delta.x,0.0,delta.y)
	mesh_instance.transform = pose

func set_iron(progress: float) -> void:
	mat.set_shader_parameter("iron_progress", progress)

func _refresh_canvas() -> void:
	_canvas.fill(Color.BLACK)
	for mark in stamps:
		_paint(mark)
	crease_tex.update(_canvas)

func _paint(mark: Dictionary) -> void:
	var a: Vector2 = mark.a * (RES - 1)
	var b: Vector2 = mark.b * (RES - 1)
	var span := b - a
	var steps := maxi(1, ceili(span.length() * 1.4))
	for i in range(steps + 1):
		var center := a + span * (float(i) / steps)
		var pixel := Vector2i(center.round())
		for x in range(maxi(0, pixel.x-2), mini(RES, pixel.x+3)):
			for y in range(maxi(0, pixel.y-2), mini(RES, pixel.y+3)):
				var distance := center.distance_to(Vector2(x,y))
				if distance > 2.35:
					continue
				var old := _canvas.get_pixel(x,y)
				var g := 1.0 - smoothstep(0.3, 1.48, distance) if mark.gold else 0.0
				var r := 1.0 - smoothstep(0.4, 2.35, distance)
				_canvas.set_pixel(x,y, Color(maxf(old.r,r), maxf(old.g,g), 0.0))

# A clipping intersection is computed once in physical space and interpolated
# with the identical parameter in UV space. Winding is never normalized away.
func _area(v: PackedVector2Array) -> float:
	var twice := 0.0
	for i in range(1,v.size()-1):
		twice += (v[i]-v[0]).cross(v[i+1]-v[0])
	return absf(twice) * 0.5

func _clean(f: Dictionary, v: PackedVector2Array, uv: PackedVector2Array,
		visual: bool = false) -> Dictionary:
	# Early in a 5 mm drag the whole bend can be only 17 microns wide.
	var lim := 1.0e-7 if visual else MERGE
	var n := v.size()
	for i in range(n-1,-1,-1):
		if v.size() < 3:
			return {}
		if v[i].distance_squared_to(v[i-1]) < lim*lim:
			v.remove_at(i)
			uv.remove_at(i)
	if v.size() < 3:
		return {}
	if _area(v) < (5.0e-14 if visual else MIN_AREA):
		return {}
	var out := f.duplicate()
	out.verts = v
	out.uvs = uv
	return out

func _clip(f: Dictionary, n: Vector2, offset: float, visual: bool = false) -> Dictionary:
	var v: PackedVector2Array = f.verts
	var uv: PackedVector2Array = f.uvs
	var result := PackedVector2Array()
	var tex := PackedVector2Array()
	var dist := v[-1].dot(n) - offset
	var eps := 1.0e-7 if visual else EPS
	if absf(dist) < eps:
		dist = 0.0
	for i in v.size():
		var next := v[i].dot(n) - offset
		if absf(next) < eps:
			next = 0.0
		if next*dist < 0.0:
			var t := dist / (dist - next)
			result.append(v[i-1].lerp(v[i],t))
			tex.append(uv[i-1].lerp(uv[i],t))
		if next >= 0.0:
			result.append(v[i])
			tex.append(uv[i])
		dist = next
	return _clean(f,result,tex,visual)

func _range_on(f: Dictionary, n: Vector2) -> Vector2:
	var limits := Vector2(INF,-INF)
	for p: Vector2 in f.verts:
		var dot := p.dot(n)
		limits.x = minf(limits.x, dot)
		limits.y = maxf(limits.y, dot)
	return limits

func _split(f: Dictionary, n: Vector2, offset: float) -> Array:
	var bounds := _range_on(f,n)
	if bounds.x >= offset - EPS:
		return [{}, f]
	if bounds.y <= offset + EPS:
		return [f, {}]
	var neg := _clip(f,-n,-offset)
	var pos := _clip(f,n,offset)
	# Keep the source polygon intact when an almost tangential pass would
	# otherwise remove an invisible sliver of stock with every gesture.
	if neg.is_empty():
		return [{},f]
	if pos.is_empty():
		return [f,{}]
	return [neg,pos]

func _axes(start: Vector2, target: Vector2, mirror: bool) -> Array:
	var n := (start-target).normalized()
	var center := (start+target)*0.5
	var axes := [{"n":n,"off":center.dot(n),"start":start,"max_d":0.0}]
	if mirror and absf(n.x) > EPS:
		var other := Vector2(-n.x,n.y)
		axes.append({"n":other,"off":mirrored(center).dot(other),
			"start":mirrored(start),"max_d":0.0})
	return axes

func _on_line(f: Dictionary, n: Vector2, off: float) -> Dictionary:
	var v: PackedVector2Array = f.verts
	var uv: PackedVector2Array = f.uvs
	var first := -1
	var last := -1
	var t := Vector2(-n.y, n.x)
	for i in v.size():
		if absf(n.dot(v[i]) - off) > EPS * 2.0:
			continue
		if first < 0 or v[i].dot(t) < v[first].dot(t):
			first = i
		if last < 0 or v[i].dot(t) > v[last].dot(t):
			last = i
	if first < 0 or v[first].distance_to(v[last]) < MERGE:
		return {}
	return {"a":v[first],"b":v[last],"u":uv[first],"v":uv[last]}

# An overlap of two UV edges remains a hinge only if some positive-length
# interval is not covered by a snip. This also handles T-junctions at slit tips.
func _uncut(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	return not _uncut_spans(a,b,c,d).is_empty()

func _uncut_spans(a: Vector2, b: Vector2, c: Vector2, d: Vector2, tucked := false) -> Array:
	var t := (b-a).normalized()
	var s := (c-a).dot(t)
	var e := (d-a).dot(t)
	var l := maxf(0.0, minf(s,e))
	var h := minf(a.distance_to(b), maxf(s,e))
	if h-l < MERGE:
		return []
	# A short tuck can merge away one of two nearly identical seam
	# endpoints. Compare only the common interval, with the same tolerance
	# as the vertex weld; extending a short lip to a whole edge magnifies
	# rounding at a T-junction. Crossing edges must still never be joined.
	if absf((c-a).cross(t)) > EPS or absf((d-a).cross(t)) > EPS:
		if not tucked or absf((d-c).normalized().cross(t)) > 0.002:
			return []
		for x: float in [l,h]:
			if absf((c.lerp(d,(x-s)/(e-s))-a).cross(t)) > MERGE:
				return []
	var open := [Vector2(l,h)]
	for cut in cuts:
		for seg in cut.segments:
			var v: Vector2 = seg.a - a
			var w: Vector2 = seg.b - a
			var x := minf(v.dot(t),w.dot(t))
			var y := maxf(v.dot(t),w.dot(t))
			if absf(v.cross(t)) > EPS or absf(w.cross(t)) > EPS:
				# Render-time tolerance must never sew across a snip.
				if not tucked or y-x < MERGE or absf((w-v).normalized().cross(t)) > .002:
					continue
				var near_cut := v.lerp(w,(maxf(l,x)-v.dot(t))/(w-v).dot(t))
				var far_cut := v.lerp(w,(minf(h,y)-v.dot(t))/(w-v).dot(t))
				if maxf(absf(near_cut.cross(t)),absf(far_cut.cross(t))) > MERGE:
					continue
			var after: Array = []
			for interval: Vector2 in open:
				if x-interval.x >= MERGE:
					after.append(Vector2(interval.x,minf(x,interval.y)))
				if interval.y-y >= MERGE:
					after.append(Vector2(maxf(y,interval.x),interval.y))
			open = after
			if open.is_empty():
				return []
	return open

# A previous mirror fold or a short slit can already have subdivided the
# centre. Only matching UV intervals on opposite sides still join the stock.
func _add_bridge(index: int, edge: Dictionary, other: Dictionary) -> void:
	var length: float = edge.u.distance_to(edge.v)
	for span: Vector2 in _uncut_spans(edge.u,edge.v,other.u,other.v):
		var z: Vector2 = _bridges.get(index,Vector2(INF,-INF))
		z.x = minf(z.x,lerpf(edge.a.y,edge.b.y,span.x/length))
		z.y = maxf(z.y,lerpf(edge.a.y,edge.b.y,span.y/length))
		_bridges[index] = z

func _prepare_mirror() -> void:
	if not _mirror_parts.is_empty():
		return
	var sides := [{},{}]
	for i in faces.size():
		var pair := _split(faces[i],Vector2.RIGHT,mirror_center_x())
		_mirror_parts.append(pair)
		var side := 1 if pair[0].is_empty() else 0
		var edge := _on_line(pair[side],Vector2.RIGHT,mirror_center_x())
		if edge.is_empty():
			continue
		if not pair[1-side].is_empty():
			_add_bridge(i,edge,edge)
		else:
			sides[side][i] = edge
	for i in sides[0]:
		for j in sides[1]:
			var left: Dictionary = sides[0][i]
			var right: Dictionary = sides[1][j]
			if left.b.y < right.a.y or right.b.y < left.a.y:
				continue
			_add_bridge(i,left,right)
			_add_bridge(j,right,left)

func _connected(f: Dictionary, g: Dictionary) -> bool:
	var u: PackedVector2Array = f.uvs
	var v: PackedVector2Array = g.uvs
	for i in u.size():
		for j in v.size():
			if _uncut(u[i-1],u[i],v[j-1],v[j]):
				return true
	return false

func _bounds(points: PackedVector2Array) -> Rect2:
	var box := Rect2(points[0],Vector2.ZERO)
	for point in points:
		box = box.expand(point)
	return box

func _paper_bounds() -> Rect2:
	if faces.is_empty():
		return Rect2()
	var box := Rect2(faces[0].verts[0], Vector2.ZERO)
	for f in faces:
		for p: Vector2 in f.verts:
			box = box.expand(p)
	return box

func _fine_scale() -> float:
	var short_span := minf(_fold_bounds.size.x, _fold_bounds.size.y)
	return clampf(short_span / 0.52, 0.24, 1.0)

func min_commit_distance() -> float:
	if folds.size() < 2:
		return COMMIT_DISTANCE
	return clampf(COMMIT_DISTANCE * _fine_scale(), 0.006, COMMIT_DISTANCE)

func release_distance(start: Vector2, target: Vector2, grip: int) -> float:
	var normal := min_commit_distance()
	var travel := start.distance_to(target)
	if grip == Grip.SURFACE and travel >= LOCK_DISTANCE and travel < normal:
		var pinch := _pinch(start,grip,(target-start)/travel,travel*0.5)
		if absf(travel - pinch.get("cover_stop",INF)) <= 0.001:
			return LOCK_DISTANCE
	return normal

func _island(pool: Array, seed: int, blocked: Dictionary = {}) -> Dictionary:
	return _connected_from(pool,[seed],blocked,false)

func _connected_from(pool: Array, queue: Array, blocked: Dictionary, same_layer: bool) -> Dictionary:
	var found := {}
	for i in queue:
		found[i] = true
	var bounds: Array[Rect2] = []
	for f in pool:
		bounds.append(_bounds(f.uvs).grow(EPS))
	var cursor := 0
	while cursor < queue.size():
		var i: int = queue[cursor]
		cursor += 1
		for j in pool.size():
			if found.has(j) or blocked.has(j) or not bounds[i].intersects(bounds[j]):
				continue
			if same_layer and pool[i].layer != pool[j].layer:
				continue
			if _connected(pool[i],pool[j]):
				found[j] = true
				queue.append(j)
	return found

func _select_moving(candidates: Array, seed: int) -> Dictionary:
	var selected := _island(candidates,seed)
	if selected.size() == candidates.size():
		return selected
	# A rising island carries material resting on it. Test each newly lifted
	# face once, including remote parts of an island joined by a hinge.
	var bounds: Array[Rect2] = []
	for f in candidates:
		bounds.append(_bounds(f.verts))
	var queue := selected.keys()
	var cursor := 0
	while cursor < queue.size() and selected.size() < candidates.size():
		var i: int = queue[cursor]
		cursor += 1
		for j in candidates.size():
			if selected.has(j) or candidates[j].layer <= candidates[i].layer:
				continue
			if not bounds[i].intersects(bounds[j]):
				continue
			var area := 0.0
			for overlap in Geometry2D.intersect_polygons(candidates[i].verts,candidates[j].verts):
				area += _area(overlap)
			if area > MIN_AREA:
				var carried := _island(candidates,j,selected)
				selected.merge(carried)
				queue.append_array(carried.keys())
	return selected

func _update_groups() -> void:
	if cuts.is_empty():
		return
	var assigned := {}
	var group := 0
	for i in faces.size():
		if assigned.has(i):
			continue
		var island := _island(faces,i,assigned)
		for j in island:
			faces[j].group_id = group
		assigned.merge(island)
		group += 1

func _nearest_face(pool: Array, point: Vector2, limit: float = INF, underside := false) -> int:
	var seed := -1
	var best := limit
	var highest := -1
	for i in pool.size():
		var v: PackedVector2Array = pool[i].verts
		var dist := 0.0 if Geometry2D.is_point_in_polygon(point,v) else INF
		if dist != 0.0:
			for j in v.size():
				dist = minf(dist, point.distance_to(Geometry2D.get_closest_point_to_segment(
					point,v[j-1],v[j])))
		var priority: int = -pool[i].layer if underside else pool[i].layer
		if dist < best-EPS or (dist <= best+EPS and (seed < 0 or priority > highest)):
			best = dist
			highest = priority
			seed = i
	return seed

# Cache the unsplit sheet's contact graph. A crease at a T-junction, or
# one partly snipped by scissors, contributes only its actual uncut spans.
func _pinch_neighbors(source: int) -> Dictionary:
	if _pinch_links.has(source):
		return _pinch_links[source]
	var f: Dictionary = faces[source]
	var u: PackedVector2Array = f.uvs
	var v: PackedVector2Array = f.verts
	var uv_box := _bounds(u).grow(EPS)
	var box := _bounds(v)
	var above: Array = []
	var below: Array = []
	for index in faces.size():
		if index == source:
			continue
		var g: Dictionary = faces[index]
		var other: PackedVector2Array = g.uvs
		var adjacent := uv_box.intersects(_bounds(other))
		if g.layer >= f.layer:
			var shared := adjacent and _connected(f,g)
			var contact := PackedVector2Array()
			if g.layer > f.layer and box.intersects(_bounds(g.verts)):
				for overlap in Geometry2D.intersect_polygons(v,g.verts):
					if _area(overlap) >= MIN_AREA:
						contact.append_array(overlap)
			if shared or not contact.is_empty():
				above.append({"index":index,"contact":contact})
		elif adjacent:
			for i in u.size():
				for j in other.size():
					for span: Vector2 in _uncut_spans(u[i-1],u[i],other[j-1],other[j]):
						var length := u[i-1].distance_to(u[i])
						below.append({"source":source, "lower":index,
							"a":v[i-1].lerp(v[i],span.x/length),
							"b":v[i-1].lerp(v[i],span.y/length)})
	var links := {"above":above,"below":below}
	_pinch_links[source] = links
	return links

# A projected corner at the other end of a slanted edge is not a stop.
# Require the leading boundary itself to reach the narrow strip swept by
# the finger. Interpolate across long edges, not just their end vertices.
static func _cover_reach(points: PackedVector2Array, start: Vector2, dir: Vector2) -> float:
	var near := INF
	var local := INF
	for i in points.size():
		var a := points[i-1]-start
		var b := points[i]-start
		var x := a.cross(dir)
		var y := b.cross(dir)
		near = minf(near,b.dot(dir))
		if absf(y) <= PICK_TIE:
			local = minf(local,b.dot(dir))
		if x*y < 0.0:
			local = minf(local,a.lerp(b,x/(x-y)).dot(dir))
	return near if near > COVER_MIN and local <= near+PICK_TIE else INF

func _surface_pinch(start: Vector2, dir := Vector2.ZERO, half_drag := INF) -> Dictionary:
	var seed := _nearest_face(faces,start)
	if seed < 0:
		return UNRESTRICTED_PINCH
	# An earlier freehand landing can put a recipe's next grab just
	# outside the paper. Couple the layers actually touching the finger,
	# keeping the recipe's crease axis and release point unchanged.
	var v: PackedVector2Array = faces[seed].verts
	if not Geometry2D.is_point_in_polygon(start,v):
		var closest := Vector2.INF
		for i in v.size():
			var p := Geometry2D.get_closest_point_to_segment(start,v[i-1],v[i])
			if p.distance_squared_to(start) < closest.distance_squared_to(start):
				closest = p
		start = closest
	var coupled := {seed:true}
	var queue := [seed]
	var hinges: Array = []
	var stopped := {}
	var layer: int = faces[seed].layer
	var cover_stop := INF
	for cover in _pinch_neighbors(seed).above:
		var near := _cover_reach(cover.contact,start,dir)
		cover_stop = minf(cover_stop,2.0*near-COVER_GAP)
	var moving_depth := minf(half_drag,cover_stop*.5)
	# Rolling a folded strip produces several parallel seams. Gripping
	# one of them lets its moving end carry the other rails of the strip.
	# A loose pinch between the seams cannot start that transverse fold.
	var on_spine := false
	for edge in _pinch_neighbors(seed).below:
		if start.distance_to(Geometry2D.get_closest_point_to_segment(start,edge.a,edge.b)) <= SPINE_GRAB:
			on_spine = true
			break
	var cursor := 0
	while cursor < queue.size():
		var source: int = queue[cursor]
		cursor += 1
		var links := _pinch_neighbors(source)
		for link in links.above:
			var index: int = link.index
			if coupled.has(index):
				continue
			# A cover in front of the fingertip acts as a straightedge. Its
			# distant hinges cannot constrain the exposed tongue. Only a
			# contact at or behind the pinch travels with this hand.
			var near := INF
			for p: Vector2 in link.contact:
				near = minf(near,(p-start).dot(dir))
			if near < INF and near > maxf(COVER_MIN,moving_depth):
				continue
			coupled[index] = true
			queue.append(index)
		for edge in links.below:
			if coupled.has(edge.lower):
				continue
			var near_proj := minf((edge.a-start).dot(dir),(edge.b-start).dot(dir))
			if dir == Vector2.ZERO or (source == seed and not on_spine
					and absf((edge.b-edge.a).normalized().cross(dir)) < EPS):
				near_proj = start.distance_to(Geometry2D.get_closest_point_to_segment(start,edge.a,edge.b))
			if near_proj > SPINE_GRAB or near_proj >= half_drag-EPS or stopped.has(edge.lower):
				hinges.append(edge)
				stopped[edge.lower] = true
				continue
			coupled[edge.lower] = true
			queue.append(edge.lower)
			layer = mini(layer,faces[edge.lower].layer)
	# An old far hinge can also be approached through an overlapping
	# folded corner. It is the back layer's corner, so it must stay with
	# the support if their joining crease would otherwise be torn.
	for edge in hinges:
		if not coupled.has(edge.lower) and edge.source != seed and dir != Vector2.ZERO:
			var near_proj := minf((edge.a-start).dot(dir),(edge.b-start).dot(dir))
			if near_proj <= SPINE_GRAB and near_proj < half_drag-EPS:
				coupled.erase(edge.source)
	var stops: Array = []
	for edge in hinges:
		if coupled.has(edge.source) and not coupled.has(edge.lower):
			stops.append(edge)
	for index in queue:
		if not coupled.has(index):
			for edge in _pinch_neighbors(index).below:
				if coupled.has(edge.lower):
					stops.append({"source":edge.lower,"lower":index,"a":edge.a,"b":edge.b})
	return {"coupled_faces":coupled,"min_layer":layer,"hinges":stops,"seed":seed,
		"cover_stop":cover_stop}

func _pinch(start: Vector2, grip: int, dir := Vector2.ZERO, half_drag := INF) -> Dictionary:
	if grip != Grip.SURFACE:
		return UNRESTRICTED_PINCH
	# Cache one direction per hand. Exact directions keep the 8 mm boundary
	# stable even when the cursor sweeps around a far end of the crease.
	var reach := half_drag
	var previous: Dictionary = _pinches.get(start,{})
	if previous.get("dir") == dir and previous.reach == reach:
		return previous.pinch
	if _pinches.size() >= 2 and previous.is_empty():
		_pinches.clear()
	var pinch := _surface_pinch(start,dir,reach)
	_pinches[start] = {"dir":dir,"reach":reach,"pinch":pinch}
	return pinch

# The rolling-open replay and the committed topology use the split at off.
# A held curl instead needs the original material on BOTH sides of that line.
func _prepare_bend(axis: Dictionary, stationary: Array, untouched: Array,
		half_drag: float, mirrored: bool) -> void:
	var n: Vector2 = axis.n
	var off: float = axis.off
	var fine := _fine_scale()
	var max_radius := minf(clampf(MAX_RADIUS * fine, 0.005, MAX_RADIUS), half_drag * 0.5)
	var band := off - 0.5 * PI * max_radius
	var nearby: Array = []
	var strips: Array = []
	for f in stationary:
		if _range_on(f,n).y > band + 1.0e-7:
			var clipped := _clip(f,n,band,true)
			if not clipped.is_empty():
				nearby.append(f)
				strips.append(clipped)
				continue
		untouched.append(f)
	if not nearby.is_empty():
		# Seed every lifted island. Stationary strips already end at off,
		# so only uncut, same-layer contact in [band, off] can propagate.
		var first: int = axis.bending.size()
		var connected := _connected_from(axis.bending + strips,range(first),{},true)
		for i in nearby.size():
			if connected.has(first+i):
				axis.bending.append(nearby[i])
			else:
				untouched.append(nearby[i])
	var back_extent := 0.0
	for f in axis.bending:
		back_extent = maxf(back_extent, off - _range_on(f,n).x)
	if mirrored:
		# Limit the available run along the pull normal to the centre seam.
		var center: Vector2 = axis.start - n * half_drag
		var to_seam := (center.x-mirror_center_x()) / n.x
		if to_seam >= 0.0:
			back_extent = minf(back_extent, to_seam)
	axis.radius = minf(max_radius, 0.55 * back_extent / (0.5 * PI))

# When the axis follows an existing edge, it is a hinge only where there is
# still uncut material on the stationary side. A free rim is not an anchor.
func _hinge_layer(seam: Dictionary, still: Array, axis: Dictionary) -> int:
	for other in still:
		var fixed := _on_line(other,axis.n,axis.off)
		if not fixed.is_empty() and _uncut(seam.u,seam.v,fixed.u,fixed.v):
			return other.layer
	return -1

func _reflected_verts(f: Dictionary, axis: Dictionary) -> PackedVector2Array:
	var n: Vector2 = axis.n
	var reflected := PackedVector2Array()
	for p: Vector2 in f.verts:
		reflected.append(p - 2.0 * (p.dot(n) - axis.off) * n)
	return reflected

func _overlaps(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	var area := 0.0
	for piece in Geometry2D.intersect_polygons(a,b):
		area += _area(piece)
	return area >= MIN_AREA

# Only a whole leaf swinging on an old crease can return to the support's
# level. Check both hands' final footprints before compacting the stack.
func _can_reseat(index: int, moving: Array, still: Array, axes: Array) -> bool:
	var item: Dictionary = moving[index]
	var flat := _reflected_verts(item.face,axes[item.axis])
	for f in still:
		if f.layer >= item.anchor_layer and _overlaps(flat,f.verts):
			return false
	for i in moving.size():
		if i == index:
			continue
		var other: Dictionary = moving[i]
		if _overlaps(flat,_reflected_verts(other.face,axes[other.axis])):
			return false
	return true

func _plan(start: Vector2, target: Vector2, mirror: bool, allow_micro := false,
		grip := Grip.SURFACE) -> Dictionary:
	var distance := start.distance_to(target)
	var minimum := PREVIEW_DISTANCE if allow_micro else release_distance(start,target,grip)
	# Validate before reusing a micro-preview plan on mouse-up.
	if not start.is_finite() or not target.is_finite() or distance < minimum - 1e-8:
		return {}
	if not _cache.is_empty() and _cache.start == start and _cache.target == target \
			and _cache.mirror == mirror and _cache.grip == grip:
		return _cache
	var axes := _axes(start,target,mirror)
	if axes.size() == 2:
		_prepare_mirror()
	var overlap := 0.0
	var still: Array = []
	var moving: Array = []
	var untouched: Array = []
	var lines: Array = []
	var marks: Array = []
	var high := 0
	for f in faces:
		high = maxi(high, f.layer)
	for k in axes.size():
		var axis: Dictionary = axes[k]
		var pinch := _pinch(axis.start,grip,-axis.n,distance*0.5)
		axis.bending = []
		axis.destinations = {}
		var side_x: float = axis.start.x-mirror_center_x()
		axis.side = signf(side_x if absf(side_x) > EPS else axis.n.x)
		var candidates: Array = []
		var parts: Array = []
		var stationary: Array = []
		var seed := -1
		for source in faces.size():
			var part: Dictionary = faces[source]
			if axes.size() == 2:
				# Partition by the hand's side, not by the direction of travel.
				# This also handles pulls from the inside toward an outer edge.
				part = _mirror_parts[source][1 if axis.side > 0.0 else 0]
			if part.is_empty():
				continue
			# Broad phase excludes stationary contacts and blocked hinges.
			# _select_moving below checks actual overlap after clipping.
			if pinch.has("coupled_faces") and not pinch.coupled_faces.has(source):
				still.append(part)
				untouched.append(part)
				continue
			var pair := _split(part,axis.n,axis.off)
			if pair[1].is_empty():
				still.append(part)
				stationary.append(part)
				continue
			if source == pinch.get("seed",-1):
				seed = candidates.size()
			parts.append([part,pair[0],source])
			candidates.append(pair[1])
		if candidates.is_empty():
			untouched.append_array(stationary)
			continue
		# Connectivity is computed AFTER clipping the moving half. A bridge
		# behind the crease must never pull the other side of a slit along.
		if not pinch.has("seed"):
			seed = _nearest_face(candidates,axis.start,INF,grip == Grip.STACK)
		elif seed < 0:
			return {}
		# Pulling a cut leaf clear is a separate preparation in the recipe.
		# Only that leaf is still in contact when the upward fold begins.
		var contact := candidates
		var indices: Array = []
		if grip == Grip.SEPARATED:
			indices = _island(candidates,seed).keys()
			contact = []
			for i in indices:
				contact.append(candidates[i])
			seed = indices.find(seed)
		var selected := _select_moving(contact,seed)
		if not indices.is_empty():
			var original := {}
			for i in selected:
				original[indices[i]] = true
			selected = original
		var a: Vector2 = Vector2.ZERO
		var b: Vector2 = Vector2.ZERO
		var lo := INF
		var hi := -INF
		var tangent := Vector2(-axis.n.y,axis.n.x)
		var lifted: Array = []
		var roots: Array = []
		# Resolve all stationary pieces before looking up an existing seam.
		# The supporting face can appear later in the stock than its flap.
		for i in candidates.size():
			if not selected.has(i):
				still.append(parts[i][0])
				untouched.append(parts[i][0])
			elif not parts[i][1].is_empty():
				still.append(parts[i][1])
		var clearance := INF
		for i in candidates.size():
			if not selected.has(i):
				continue
			for edge in pinch.hinges:
				if edge.source != parts[i][2]:
					continue
				var reach: float = maxf(axis.n.dot(edge.a),axis.n.dot(edge.b)) - axis.off
				if reach > HINGE_TOL:
					return {}
				clearance = minf(clearance,-reach)
			if axes.size() == 2 and _bridges.has(parts[i][2]):
				var z: Vector2 = _bridges[parts[i][2]]
				overlap = maxf(overlap,axis.n.x*mirror_center_x()+maxf(axis.n.y*z.x,axis.n.y*z.y)-axis.off)
				if overlap > BRIDGE_TOLERANCE:
					return {}
			axis.bending.append(parts[i][0])
			var f: Dictionary = candidates[i]
			lifted.append(f)
			var seam := _on_line(f,axis.n,axis.off)
			var anchor_layer := -1
			if not seam.is_empty():
				var split: bool = not parts[i][1].is_empty()
				if not split:
					anchor_layer = _hinge_layer(seam,still,axis)
				if split or anchor_layer >= 0:
					roots.append(lifted.size()-1)
				marks.append({"a":seam.u,"b":seam.v})
				if tangent.dot(seam.a) < lo:
					a = seam.a
					lo = tangent.dot(a)
				if tangent.dot(seam.b) > hi:
					b = seam.b
					hi = tangent.dot(b)
			axis.max_d = maxf(axis.max_d, _range_on(f,axis.n).y - axis.off)
			moving.append({"face":f, "axis":k, "seam":seam,
				"new_layer":high+1+(high-f.layer)+k*(high+1)})
			if anchor_layer >= 0 and anchor_layer < f.layer and pinch.has("seed"):
				moving[-1].anchor_layer = anchor_layer
		if clearance < -EPS:
			# Resolve a sub-tolerance overshoot exactly, including direct commits.
			return _plan(start,target - axes[0].n*(2.0*clearance),mirror,allow_micro,grip)
		# Stacked contact can select several separate UV islands. Each one
		# must reach its own hinge through selected, uncut edges on this axis.
		if roots.is_empty() or (roots.size() < lifted.size() and
				_connected_from(lifted,roots,{},false).size() != lifted.size()):
			return {}
		_prepare_bend(axis,stationary,untouched,distance*0.5,axes.size()==2)
		# Keep even the back tangent of the held curl clear of the fixed seam.
		axis.radius = minf(axis.radius, maxf(0.0,clearance) * 2.0 / PI)
		if hi-lo >= MERGE:
			lines.append({"a":a, "b":b})
	if still.is_empty() or moving.is_empty() or lines.is_empty():
		return {}
	if overlap > EPS:
		# Resolve sub-tolerance contact exactly, so even the ends of the
		# centre bridge remain coincident in the held and settled meshes.
		if distance <= 2.0*overlap:
			return {}
		return _plan(start,target + axes[0].n*(2.0*overlap),mirror,allow_micro,grip)
	if axes.size() == 2:
		# Reflections confined to disjoint half-planes can occupy the same
		# height. Crossing stacks instead keep their separate layer ranges.
		var separate := true
		for entry in moving:
			var axis: Dictionary = axes[entry.axis]
			var n: Vector2 = axis.n
			for p: Vector2 in entry.face.verts:
				var x: float = p.x-2.0*(p.dot(n)-axis.off)*n.x
				if (x-mirror_center_x())*axis.side < -EPS:
					separate = false
					break
			if not separate:
				break
		if separate:
			for entry in moving:
				entry.new_layer = high+1+(high-entry.face.layer)
	# Renumber occupied levels only. Repeated tip folds must not turn gaps
	# in the order into exponential increases in physical thickness.
	var occupied := {}
	for f in still:
		occupied[f.layer] = 0
	for i in moving.size():
		var entry: Dictionary = moving[i]
		if entry.has("anchor_layer") and _can_reseat(i,moving,still,axes):
			entry.new_layer = entry.anchor_layer
			entry.reseated = true
		occupied[entry.new_layer] = 0
	var levels := occupied.keys()
	levels.sort()
	for i in levels.size():
		occupied[levels[i]] = i
	for entry in moving:
		entry.new_layer = occupied[entry.new_layer]
		axes[entry.axis].destinations[entry.face.layer] = entry.new_layer
	_cache = {"axes":axes,"still":still,"moving":moving,"lines":lines,"marks":marks,
		"untouched":untouched,"half_drag":distance*0.5,
		"start":start,"target":target,"mirror":mirror,"grip":grip,"occupied":occupied}
	return _cache

func clamp_drag_target(start: Vector2, target: Vector2, mirror: bool, grip: int) -> Vector2:
	var delta := target-start
	var dist := delta.length()
	if not is_finite(dist):
		return start
	if dist < PREVIEW_DISTANCE:
		return target
	var dir := delta/dist
	var limit := INF
	var hinged := false
	for axis in _axes(start,target,mirror):
		var pinch := _pinch(axis.start,grip,-axis.n,dist*0.5)
		limit = minf(limit,pinch.get("cover_stop",INF))
		# The crease travels half as far as the hand. The first taut end
		# is the exact stop, with no far-edge margin on an existing hinge.
		for edge in pinch.hinges:
			hinged = true
			for p: Vector2 in [edge.a,edge.b]:
				var projection: float = (p-axis.start).dot(-axis.n)
				if projection > 0.0:
					limit = minf(limit,2.0*projection)
	if not hinged:
		var max_proj := 0.0
		for f in faces:
			for p: Vector2 in f.verts:
				max_proj = maxf(max_proj,(p-start).dot(dir))
		var far_anchor := clampf(FAR_ANCHOR * _fine_scale(), 0.0035, FAR_ANCHOR)
		if max_proj > far_anchor:
			limit = minf(limit,2.0*(max_proj-far_anchor))
	if mirror and absf(dir.x) > EPS:
		_prepare_mirror()
		for z: Vector2 in _bridges.values():
			for end: float in [z.x,z.y]:
				var proj := (Vector2(mirror_center_x(),end)-start).dot(dir)
				if proj > 0.0:
					limit = minf(limit,2.0*proj+0.001)
	var t_hi := minf(dist,limit)
	var candidate := target if t_hi == dist else start+dir*t_hi
	var plan := _plan(start,candidate,mirror,true,grip)
	if not plan.is_empty():
		return plan.target
	# A crease passing exactly through a vertex can make one clipped
	# sliver singular. Try either side without exceeding the physical stop.
	for nudge: float in [-0.0015,0.0015]:
		var t := t_hi+nudge
		if t >= PREVIEW_DISTANCE and t <= limit:
			plan = _plan(start,start+dir*t,mirror,true,grip)
			if not plan.is_empty():
				return plan.target
	# Establish a known valid lower bound before bisecting: validity
	# near a dense stack of corners is not necessarily monotone.
	var lo := PREVIEW_DISTANCE
	var best := start
	if t_hi < lo:
		return best
	for t: float in [0.75*t_hi,0.5*t_hi,0.25*t_hi,lo]:
		if t < lo:
			continue
		plan = _plan(start,start+dir*t,mirror,true,grip)
		if not plan.is_empty():
			best = plan.target
			lo = t
			break
	for iteration in 10:
		var mid := (lo+t_hi)*0.5
		plan = _plan(start,start+dir*mid,mirror,true,grip)
		if plan.is_empty():
			t_hi = mid
		else:
			best = plan.target
			lo = mid
	return best

func axis_segments(start: Vector2, target: Vector2, mirror: bool = false, grip := Grip.SURFACE) -> Array:
	return _plan(start,target,mirror,true,grip).get("lines",[])

func preview_fold(start: Vector2, target: Vector2, arch: float, mirror: bool = false,
		grip := Grip.SURFACE) -> void:
	if _unfold_tween != null and _unfold_tween.is_running():
		_cancel_motion()
	var plan := _plan(start,target,mirror,true,grip)
	if plan.is_empty() or not is_finite(arch):
		clear_preview()
		return
	_reset_hover()
	_temporary = true
	_render_curl(plan,clampf(arch,0.0,1.0))

func clear_preview() -> void:
	if _temporary or _hover != null:
		_reset_hover()
		_display()

func _settled_faces(plan: Dictionary, fold_id: int) -> Array:
	var settled: Array = []
	for f in plan.still:
		var fixed: Dictionary = f.duplicate()
		fixed.layer = plan.occupied[f.layer]
		settled.append(fixed)
	for item in plan.moving:
		var axis: Dictionary = plan.axes[item.axis]
		var original: Dictionary = item.face
		var moved := original.duplicate()
		moved.verts = _reflected_verts(original,axis)
		moved.layer = item.new_layer
		moved.flipped = not original.flipped
		var tags: PackedInt32Array = original.get("fold_tags",PackedInt32Array()).duplicate()
		tags.append(fold_id)
		moved.fold_tags = tags
		if item.axis == 1:
			var twins: PackedInt32Array = original.get("twin_tags",PackedInt32Array()).duplicate()
			twins.append(fold_id)
			moved.twin_tags = twins
		if item.get("reseated",false):
			# The UV ink survives, but an open crease has no vertical wall.
			var walls := PackedVector3Array()
			for line: Vector3 in original.get("spines",[]):
				var normal := Vector2(line.x,line.y)
				if absf(normal.dot(item.seam.u)+line.z) > EPS or absf(normal.dot(item.seam.v)+line.z) > EPS:
					walls.append(line)
			if walls.is_empty():
				moved.erase("spines")
			else:
				moved.spines = walls
		elif not item.seam.is_empty():
			# Keep the exposed spine on the reflected leaf. An artificial
			# partition (mirror, slit extension, tessellation) gets no wall.
			var edge: Vector2 = (item.seam.v-item.seam.u).normalized()
			var n_uv := Vector2(-edge.y,edge.x)
			var spines: PackedVector3Array = moved.get("spines", PackedVector3Array()).duplicate()
			spines.append(Vector3(n_uv.x,n_uv.y,-n_uv.dot(item.seam.u)))
			moved["spines"] = spines
		settled.append(moved)
	return settled

func commit_fold(start: Vector2, target: Vector2, quality: float = 0.0, mirror: bool = false,
		grip := Grip.SURFACE) -> bool:
	var plan := _plan(start,target,mirror,false,grip)
	if plan.is_empty():
		clear_preview()
		return false
	_cancel_motion()
	_remember()
	sculpt_angles.clear()
	target = plan.target
	var line: Dictionary = plan.lines[0]
	var step := {"id":_next_fold_id, "a":line.a, "b":line.b, "dirty":false,
		"pre_faces":faces.duplicate(true), "pre_cuts":cuts.duplicate(true), "plan":plan}
	if plan.axes.size() == 2:
		var twin: Dictionary = plan.axes[1]
		var on_axis: Vector2 = twin.n * twin.off
		step.twin = PackedVector2Array([on_axis,on_axis + twin.n.orthogonal()])
	_fold_steps.append(step)
	mat.set_shader_parameter("iron_center_x",mirror_center_x())
	faces = _settled_faces(plan,_next_fold_id)
	_next_fold_id += 1
	quality = clampf(quality,0.0,1.0)
	for mark in plan.marks:
		var stroke := {"a":mark.a, "b":mark.b, "gold":quality >= GOLD_THRESHOLD}
		stamps.append(stroke)
		_paint(stroke)
	crease_tex.update(_canvas)
	_frames.append(plan)
	folds.append({"a":line.a,"b":line.b,"start":start,"target":target,
		"quality":quality,"mirror":plan.axes.size()==2,"marks":plan.marks})
	mat.set_shader_parameter("iron_line_a",line.a)
	mat.set_shader_parameter("iron_line_b",line.b)
	mat.set_shader_parameter("iron_mirror",plan.lines.size() > 1)
	_display()
	return true

func cut_segment(a: Vector2, b: Vector2, trim_scrap := false) -> bool:
	last_trimmed_scraps = []
	var length := a.distance_to(b)
	if not a.is_finite() or not b.is_finite() or length < 0.04-EPS:
		return false
	if not trim_scrap:
		length = minf(length,0.45)
	var t := (b-a).normalized()
	var n := Vector2(t.y,-t.x)
	var off := a.dot(n)
	var segments: Array = []
	var seen := {}
	var result: Array = []
	for f in faces:
		var pair := _split(f,n,off)
		var seam := _on_line(pair[1] if not pair[1].is_empty() else pair[0],n,off)
		if seam.is_empty():
			result.append(f)
			continue
		var s: float = (seam.a-a).dot(t)
		var e: float = (seam.b-a).dot(t)
		var lo := maxf(s,0.0)
		var hi := minf(e,length)
		if hi-lo < MERGE:
			result.append(f)
			continue
		var u: Vector2 = seam.u.lerp(seam.v,(lo-s)/(e-s))
		var v: Vector2 = seam.u.lerp(seam.v,(hi-s)/(e-s))
		var id := Vector4(u.x,u.y,v.x,v.y).snappedf(EPS)
		if not seen.has(id) and _uncut(u,v,u,v):
			segments.append({"a":u, "b":v})
			seen[id] = true
		for piece in pair:
			if not piece.is_empty():
				result.append(piece.duplicate())
	if segments.is_empty():
		return false
	_cancel_motion()
	_remember()
	sculpt_angles.clear()
	_invalidate_steps()
	faces = result
	cuts.append({"a":segments[0].a, "b":segments[-1].b, "segments":segments})
	_update_groups()
	if trim_scrap:
		_trim_groups()
		if not last_trimmed_scraps.is_empty():
			cuts.back().trimmed = true
	_display()
	return true

func _trim_groups() -> void:
	var groups := {}
	var total := 0.0
	for f in faces:
		var id: int = f.group_id
		if not groups.has(id):
			groups[id] = {"area":0.0,"moment":Vector2.ZERO}
		# Integrate the folded centroid with original sheet area as weight.
		for i in range(1,f.uvs.size()-1):
			var u: Vector2 = f.uvs[i]-f.uvs[0]
			var area := absf(u.cross(f.uvs[i+1]-f.uvs[0]))*0.5
			groups[id].area += area
			groups[id].moment += (f.verts[0]+f.verts[i]+f.verts[i+1])*(area/3.0)
			total += area
	if groups.size() < 2 or total <= EPS:
		return
	var main := -1
	var largest := 0.0
	var nearest := INF
	for id in groups:
		var area: float = groups[id].area
		var distance: float = groups[id].moment.length()/maxf(area,EPS)
		if area > largest+EPS or (absf(area-largest)<=EPS and distance < nearest):
			main = id
			largest = area
			nearest = distance
	var halves := groups.size()==2 and absf(largest-total*0.5) <= EPS
	var kept := []
	for f in faces:
		if f.group_id != main and (halves or groups[f.group_id].area < total*0.48):
			last_trimmed_scraps.append(f.verts)
		else:
			kept.append(f)
	if not last_trimmed_scraps.is_empty():
		faces = kept
		_update_groups()

func grab(p: Vector2) -> Variant:
	if not p.is_finite():
		return null
	var fine := _fine_scale()
	var corner_r := clampf(0.024 * fine, 0.007, 0.024)
	var edge_r := clampf(PICK_RADIUS * fine, 0.008, PICK_RADIUS)
	var interior_r := clampf(0.011 * fine, EXPOSED_RIM, 0.011)
	var under := _nearest_face(faces,p,EPS)
	var options: Array[Dictionary] = []
	var closest := INF
	var nearest := p
	for index in faces.size():
		var f: Dictionary = faces[index]
		var v: PackedVector2Array = f.verts
		if not _bounds(v).grow(edge_r).has_point(p):
			continue
		for i in v.size():
			var rim := Geometry2D.get_closest_point_to_segment(p,v[i-1],v[i])
			for q: Vector2 in [v[i],rim]:
				var d := p.distance_to(q)
				var corner := q == v[i]
				if d > (corner_r if corner else edge_r):
					continue
				if under >= 0:
					if index != under and d > EXPOSED_RIM:
						continue
					if not corner and d > interior_r:
						continue
				# Test the actual landing point. A buried vertex, even one
				# near a visible rim, cannot be selected through the cover.
				var front := _nearest_face(faces,q)
				if front < 0 or faces[front].layer > f.layer:
					continue
				options.append({"point":q,"d":d,"layer":f.layer,"corner":corner})
				if d < closest:
					closest = d
					nearest = q
	var best := {}
	for opt in options:
		# Tie against the absolute nearest rim, never the previous winner.
		# This prevents a staircase of layers walking away from the hand.
		if opt.d > closest + PICK_TIE or opt.point.distance_to(nearest) > PICK_TIE:
			continue
		if best.is_empty() or opt.layer > best.layer or (opt.layer == best.layer and (
				(opt.corner and not best.corner) or (opt.corner == best.corner and opt.d < best.d))):
			best = opt
	return best.get("point",p if under >= 0 else null)

func _pull(distance: float, limit: float) -> float:
	return pow(1.0 - smoothstep(0.0025, limit, distance), 1.6)

static func guide_pull(distance: float) -> float:
	return pow(1.0 - smoothstep(0.008, GUIDE_ZONE, distance), 1.5)

# Only test candidates already within the magnet radius. A point on a shared
# rim stays reachable, even when several other leaves end at that same rim.
func _buried(point: Vector2, layer: int) -> bool:
	const RIM := 0.002
	for other in faces:
		if other.layer <= layer:
			continue
		var v: PackedVector2Array = other.verts
		if not Geometry2D.is_point_in_polygon(point, v):
			continue
		var on_rim := false
		for i in v.size():
			var edge := Geometry2D.get_closest_point_to_segment(point, v[i-1], v[i])
			if point.distance_squared_to(edge) <= RIM * RIM:
				on_rim = true
				break
		if not on_rim:
			return true
	return false

# Every flat face is convex. Clip a reference to its UV footprint, or find
# just the part hidden inside a higher leaf (shared rims remain reachable).
func _alignment_span(a: Vector2, b: Vector2, polygon: PackedVector2Array,
		flipped := false, interior := false) -> Vector2:
	var lo := 0.0
	var hi := 1.0
	for i in polygon.size():
		var edge := polygon[i] - polygon[i-1]
		if flipped:
			edge = -edge
		var inset := EPS * edge.length() if interior else 0.0
		var da := edge.cross(a-polygon[i-1]) - inset
		var db := edge.cross(b-polygon[i-1]) - inset
		if da < 0.0 and db < 0.0:
			return Vector2.ZERO
		if da < 0.0:
			lo = maxf(lo,da/(da-db))
		elif db < 0.0:
			hi = minf(hi,da/(da-db))
		if hi <= lo:
			return Vector2.ZERO
	return Vector2(lo,hi)

func _alignment_lines() -> Array:
	var lines: Array = []
	# New commits carry their own UV footprints. Legacy saves can contain
	# physical fold axes alone, so clip those to the current sheet as well.
	var unmarked: Array = []
	for crease in folds:
		if stamps.is_empty() or crease.get("marks",[]).is_empty():
			unmarked.append(crease)
	for face in faces:
		var v: PackedVector2Array = face.verts
		var u: PackedVector2Array = face.uvs
		for i in v.size():
			lines.append({"a":v[i-1],"b":v[i],"layer":face.layer})
		for crease in unmarked:
			var hit := _alignment_span(crease.a,crease.b,v,face.flipped)
			if hit.y > hit.x:
				lines.append({"a":crease.a.lerp(crease.b,hit.x),
					"b":crease.a.lerp(crease.b,hit.y),"layer":face.layer})
		if stamps.is_empty():
			continue
		# A wide triangle in the UV fan gives a stable affine map, including
		# on anisotropic A4 stock and on the reversed side of the sheet.
		var index := 1
		var largest := 0.0
		for i in range(1,u.size()-1):
			var area := absf((u[i]-u[0]).cross(u[i+1]-u[0]))
			if area > largest:
				largest = area
				index = i
		if largest == 0.0:
			continue
		var uv_frame := Transform2D(u[index]-u[0],u[index+1]-u[0],u[0])
		var flat := Transform2D(v[index]-v[0],v[index+1]-v[0],v[0]) * uv_frame.affine_inverse()
		var box := _bounds(u)
		for stamp_index in stamps.size():
			var mark: Dictionary = stamps[stamp_index]
			if not box.intersects(Rect2(mark.a,mark.b-mark.a).abs(),true):
				continue
			var hit := _alignment_span(mark.a,mark.b,u)
			if hit.y > hit.x:
				lines.append({"a":flat * mark.a.lerp(mark.b,hit.x),
					"b":flat * mark.a.lerp(mark.b,hit.y),"layer":face.layer,
					"stamp":stamp_index})
	return lines

# A pinch is fixed through mouse motion. Rebuild only on a new pinch or
# when a geometry edit replaces faces, never for every cursor sample.
var _alignment_cache := {}

func _alignment_candidates(start: Vector2, fine: float, minimum: float) -> Array:
	if _alignment_cache.get("start") == start:
		return _alignment_cache.candidates
	var candidates: Array = []
	_alignment_cache = {"start":start,"candidates":candidates}
	var seed := _nearest_face(faces,start)
	if seed < 0:
		return candidates
	var v: PackedVector2Array = faces[seed].verts
	var lines: Array = []
	for i in v.size():
		var grab_point := Geometry2D.get_closest_point_to_segment(start,v[i-1],v[i])
		if start.distance_to(grab_point) > 0.025 * fine:
			continue
		if lines.is_empty():
			lines = _alignment_lines()
		var e := (v[i]-v[i-1]).normalized().orthogonal()
		for line in lines:
			var span: Vector2 = line.b-line.a
			if span.length() < MERGE:
				continue
			var l := span.normalized().orthogonal()
			if e.dot(l) < 0.0:
				l = -l
			# The bisectors are the equal signed-distance loci E = ±L.
			# The sum gives the midline even for exactly parallel edges,
			# without computing an intersection far outside the mat.
			var count := 1 if absf(e.cross(l)) <= sin(deg_to_rad(3.0)) else 2
			for k in count:
				var other := l if k == 0 else -l
				var normal := e + other
				var d := e.dot(start-v[i]) + other.dot(start-line.a)
				var point := start - normal * (2.0*d/normal.length_squared())
				if start.distance_to(point) >= minimum:
					candidates.append({"point":point,"line":line,"e0":v[i-1],"e1":v[i]})
	return candidates

func _visible_alignment(start: Vector2, candidate: Dictionary) -> Dictionary:
	var line: Dictionary = candidate.line
	var a: Vector2 = line.a
	var b: Vector2 = line.b
	var point: Vector2 = candidate.point
	# Only the stationary side can be a reference. A pair of infinite lines
	# crossing outside the paper must not create a magnet.
	var n := (point-start).normalized()
	var mid := (point+start)*0.5
	var da := n.dot(a-mid)
	var db := n.dot(b-mid)
	if da < 0.0 and db < 0.0:
		return {}
	if da < 0.0:
		a = a.lerp(b,da/(da-db))
	elif db < 0.0:
		b = a.lerp(b,da/(da-db))
	var length := a.distance_to(b)
	if length < MERGE:
		return {}
	var along := (b-a)/length
	var from_edge := along - n * (2.0*n.dot(along))
	var p0 := along.dot(point-a) + from_edge.dot(candidate.e0-start)
	var p1 := along.dot(point-a) + from_edge.dot(candidate.e1-start)
	var lo := minf(p0,p1)/length
	var hi := maxf(p0,p1)/length
	if minf(hi,1.0) <= maxf(lo,0.0):
		return {}
	var spans := [Vector2(0.0,1.0)]
	for face in faces:
		if face.layer <= line.layer:
			continue
		var hidden := _alignment_span(a,b,face.verts,face.flipped,true)
		if hidden.y <= hidden.x:
			continue
		for i in range(spans.size()-1,-1,-1):
			var part: Vector2 = spans[i]
			if hidden.y <= part.x or hidden.x >= part.y:
				continue
			spans.remove_at(i)
			if hidden.x > part.x:
				spans.append(Vector2(part.x,hidden.x))
			if hidden.y < part.y:
				spans.append(Vector2(hidden.y,part.y))
	var visible := {}
	var best := MERGE
	for part: Vector2 in spans:
		var overlap := (minf(hi,part.y)-maxf(lo,part.x))*length
		if overlap > best:
			best = overlap
			visible = {"a":a.lerp(b,part.x),"b":a.lerp(b,part.y)}
	return visible

func snap(start: Vector2, target: Vector2, guide_target: Variant = null,
		grip := Grip.SURFACE) -> Dictionary:
	const ANGLE := deg_to_rad(2.4)
	var delta := target - start
	if not delta.is_finite() or delta.length() < PREVIEW_DISTANCE:
		return {"point":target,"quality":0.0,"locked":false}

	# All distances use the unmodified cursor. Only the winning anchor
	# contributes any displacement, including when magnets overlap.
	var fine := _fine_scale()
	var zone := clampf(0.018 * fine, 0.0045, 0.018)
	var minimum := min_commit_distance()
	var best := zone
	var anchor := target
	for f in faces:
		var v: PackedVector2Array = f.verts
		for i in v.size():
			for exact: Vector2 in [v[i],(v[i-1]+v[i])*0.5]:
				var distance := target.distance_to(exact)
				if distance < best and start.distance_to(exact) >= minimum and not _buried(exact, f.layer):
					best = distance
					anchor = exact
	var normals := [Vector2.RIGHT, Vector2.DOWN]
	var box := _fold_bounds
	if folds.size() < 3:
		normals.append_array([Vector2(1,1).normalized(), Vector2(1,-1).normalized()])
	for n: Vector2 in normals:
		var offsets: Array
		if folds.size() < 3:
			offsets = [box.get_center().dot(n),0.0]
			if n.x*n.y == 0.0:
				var quarter := half_extents.dot(n) * 0.5
				offsets.append_array([quarter,-quarter])
		else:
			offsets = [box.get_center().dot(n)]
			if box.position.dot(n) <= 0.0 and box.end.dot(n) >= 0.0:
				offsets.append(0.0)
		for off: float in offsets:
			var reflected := start - 2.0*(n.dot(start)-off)*n
			var distance := target.distance_to(reflected)
			if distance < best and start.distance_to(reflected) >= minimum:
				best = distance
				anchor = reflected
	var quality := _pull(best,zone)
	var angle := delta.angle()
	var turn := snappedf(angle, PI/8.0) - angle
	var angular := _pull(absf(turn), ANGLE)
	if angular > quality:
		anchor = start + delta.rotated(turn)
		quality = angular
	var aligned := {}
	var edge_zone := zone
	var edge_best := edge_zone
	var guided := guide_pull(target.distance_to(guide_target)) if guide_target is Vector2 else 0.0
	for candidate in _alignment_candidates(start,fine,minimum):
		var distance := target.distance_to(candidate.point)
		if distance >= edge_best:
			continue
		var weight := _pull(distance,edge_zone)
		# Keep a recipe's exact landing point, but also show the crease
		# when that guided fold lands on a visible edge.
		if guided > 0.0:
			if candidate.point.distance_to(guide_target) > 0.003:
				continue
		elif weight < quality-0.04 and candidate.point.distance_to(anchor) > 0.003:
			continue
		if not candidate.has("visible"):
			candidate.visible = _visible_alignment(start,candidate)
		if candidate.visible.is_empty():
			continue
		aligned = candidate.visible
		edge_best = distance
		if guided == 0.0:
			quality = weight
			anchor = candidate.point
	# An existing crease wins over angle and grid magnets near its flat pose.
	# Reflect the actual pinch, which need not be a vertex of the flap.
	var closest := zone
	var pinch := _pinch(start,grip,delta.normalized(),delta.length()*0.5)
	for edge in pinch.hinges:
		var along: Vector2 = (edge.b-edge.a).normalized()
		var normal := Vector2(-along.y,along.x)
		var flat := start - 2.0 * normal.dot(start-edge.a) * normal
		var distance := target.distance_to(flat)
		if guided == 0.0 and distance < closest and start.distance_to(flat) >= minimum:
			closest = distance
			if anchor.distance_to(flat) > EPS:
				aligned = {}
			anchor = flat
			quality = _pull(distance,zone)
	var stop: float = pinch.get("cover_stop",INF)
	var gap := absf(stop-delta.length())
	if guided == 0.0 and gap < PICK_TIE and stop >= LOCK_DISTANCE:
		anchor = start + delta.normalized()*stop
		quality = _pull(gap,PICK_TIE)
		aligned = {}
	if guided > 0.0:
		anchor = guide_target
		quality = guided
	var result := {"point":target.lerp(anchor,quality),"quality":quality,"locked":quality >= GOLD_THRESHOLD}
	if not aligned.is_empty():
		result.aligned_line = aligned
	return result

# Mesh construction. UVs always describe the undeformed pulp sheet.
var _awakening := false

func set_awakening(active: bool) -> void:
	_awakening = active
	_reset_hover()
	_display()

func _reset_hover() -> void:
	_hover = null
	_hover_layer = -1
	_hover_faces.clear()

func hover(p: Variant) -> void:
	if not sculpt_angles.is_empty() or _awakening or (_unfold_tween != null and _unfold_tween.is_running()):
		return
	if p != null:
		_hover_scale = _fine_scale()
	var hover_pick := clampf(PICK_RADIUS * _hover_scale, 0.008, PICK_RADIUS)
	var seed := _nearest_face(faces,p,hover_pick) if p != null else -1
	if seed >= 0 and _hover != null and _hover_layer == faces[seed].layer \
			and _hover_faces.has(seed) and p.distance_to(_hover) < 0.001:
		return
	if seed < 0:
		if _hover != null:
			_reset_hover()
			_display()
		return
	# Reuse the same island as the pointer travels across a flap. A path
	# through the underlying sheet must not lift a separate, adjacent tip.
	if _hover_layer != faces[seed].layer or not _hover_faces.has(seed):
		_hover_layer = faces[seed].layer
		var lower := {}
		for i in faces.size():
			if faces[i].layer < _hover_layer:
				lower[i] = true
		_hover_faces = _island(faces,seed,lower)
	_hover = p
	_display()

func _begin() -> void:
	_points = PackedVector3Array()
	_normals = PackedVector3Array()
	_uv = PackedVector2Array()
	_uv2 = PackedVector2Array()
	_tangents = PackedFloat32Array()
	_indices = PackedInt32Array()
	_slice = {}

func _finish() -> void:
	if _indices.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TANGENT] = _tangents
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh_instance.mesh = mesh

func _display() -> void:
	_temporary = false
	_sculpt_patches.clear()
	_posed_hinges.clear()
	if sculpt_angles.is_empty():
		_flat_mesh(faces)
	else:
		_build_sculpt_mesh()

# A hinge exists only where a moving UV edge still meets an uncut stationary
# edge. Cache that topology through the drag, never the angle or the 3D pose.
func _sculpt_info(id: int, twin := false) -> Dictionary:
	var key := Vector2i(id, int(twin))
	if _sculpt_cache.has(key):
		return _sculpt_cache[key]
	var info := {}
	if id < 0:
		_cache_stamp_hinges()
		return _sculpt_cache.get(key,{})
	for step in _fold_steps:
		if step.id == id and (not twin or step.has("twin")):
			info = _fold_hinge(step,twin)
			break
	_sculpt_cache[key] = info
	return info

func _has_sculpt_hinge(id: int) -> bool:
	# A trim can leave only the mirrored half of a paired crease.
	return not _sculpt_info(id).is_empty() or (id > 0 and not _sculpt_info(id,true).is_empty())

func _fold_hinge(step: Dictionary, twin: bool) -> Dictionary:
	var a: Vector2 = step.twin[0] if twin else step.a
	var b: Vector2 = step.twin[1] if twin else step.b
	var dir := (b-a).normalized()
	var n := dir.orthogonal()
	var moving := []
	var seams := {}
	var fixed := {}
	var center := Vector2.ZERO
	var area := 0.0
	for i in faces.size():
		var f: Dictionary = faces[i]
		var edge := _on_line(f,n,a.dot(n))
		if not f.fold_tags.has(step.id):
			if not edge.is_empty():
				fixed[i] = edge
			continue
		if f.get("twin_tags",PackedInt32Array()).has(step.id) != twin:
			continue
		moving.append(i)
		if not edge.is_empty():
			seams[i] = edge
		var v: PackedVector2Array = f.verts
		for j in range(1,v.size()-1):
			var weight := absf((v[j]-v[0]).cross(v[j+1]-v[0]))
			center += weight * (v[0]+v[j]+v[j+1])/3.0
			area += weight
	var anchors := {}
	var lo := INF
	var hi := -INF
	for i in seams:
		var seam: Dictionary = seams[i]
		for j in fixed:
			var other: Dictionary = fixed[j]
			for span: Vector2 in _uncut_spans(seam.u,seam.v,other.u,other.v,true):
				anchors[i] = j
				var length: float = seam.u.distance_to(seam.v)
				var x := dir.dot(seam.a.lerp(seam.b,span.x/length) - a)
				var y := dir.dot(seam.a.lerp(seam.b,span.y/length) - a)
				lo = minf(lo,minf(x,y))
				hi = maxf(hi,maxf(x,y))
	if anchors.is_empty() and area > 0.0:
		# Tip tucks can remove both end vertices of a former hinge. Recover
		# the remaining joint from the actual paired, uncut material edges.
		var joint := _surviving_joint(moving,step.id,a,n)
		if not joint.is_empty():
			joint.merge({"fold_id":step.id,"center":center/area,"is_twin":twin,"moving":moving})
			return joint
	if anchors.is_empty() or hi-lo < MERGE or area <= 0.0:
		return {}
	return {"fold_id":step.id,"a":a+lo*dir,"b":a+hi*dir,"center":center/area,
		"is_twin":twin,"moving":moving,"anchors":anchors}

func _surviving_joint(moving: Array, id: int, origin: Vector2, n: Vector2) -> Dictionary:
	var longest := MERGE
	var joint := {}
	for index in moving:
		var f: Dictionary = faces[index]
		for i in f.verts.size():
			var a: Vector2 = f.verts[i-1]
			var b: Vector2 = f.verts[i]
			if absf((b-a).normalized().dot(n)) > 0.002:
				continue
			for k in faces.size():
				var other: Dictionary = faces[k]
				if other.fold_tags.has(id):
					continue
				for j in other.uvs.size():
					for span in _uncut_spans(f.uvs[i-1],f.uvs[i],other.uvs[j-1],other.uvs[j],true):
						var length: float = f.uvs[i-1].distance_to(f.uvs[i])
						var p := a.lerp(b,span.x/length)
						var q := a.lerp(b,span.y/length)
						if maxf(absf(n.dot(p-origin)),absf(n.dot(q-origin))) > PICK_TIE:
							continue
						if p.distance_to(q) <= longest:
							continue
						longest = p.distance_to(q)
						joint = {"a":p,"b":q,"anchors":{index:k}}
	return joint

func _cache_stamp_hinges() -> void:
	if _sculpt_cache.has("stamps"):
		return
	_sculpt_cache.stamps = []
	for line in _alignment_lines():
		if not line.has("stamp") or line.a.distance_to(line.b) < MERGE:
			continue
		var center: Vector2 = (line.a+line.b)*0.5
		if _buried(center,line.layer):
			continue
		var id: int = -1-line.stamp
		var key := Vector2i(id,0)
		var info := {"fold_id":id,"a":line.a,"b":line.b,"center":center,
			"is_twin":false,"layer":line.layer}
		# Several convex cut patches can expose pieces of the same UV stamp.
		# Keep its longest surviving span for posing and all spans for picking.
		_sculpt_cache.stamps.append(info)
		if _sculpt_cache.has(key):
			var prior: Dictionary = _sculpt_cache[key]
			if prior.a.distance_to(prior.b) >= line.a.distance_to(line.b):
				continue
		_sculpt_cache[key] = info

func _pick_sculpt_face(seed: int, point: Vector2) -> Dictionary:
	if seed < 0:
		return {}
	var tags: PackedInt32Array = faces[seed].fold_tags
	var twins: PackedInt32Array = faces[seed].get("twin_tags",PackedInt32Array())
	var info := {}
	for i in range(tags.size()-1,-1,-1):
		info = _sculpt_info(tags[i],twins.has(tags[i]))
		if not info.is_empty():
			break
	if tags.is_empty() and not _fold_steps.is_empty():
		var step: Dictionary = _fold_steps.back()
		info = _sculpt_info(step.id)
		if step.has("twin"):
			var other := _sculpt_info(step.id,true)
			if not other.is_empty() and (info.is_empty() or
					point.distance_to(other.center) < point.distance_to(info.center)):
				info = other
	# Ink on a buried or severed hinge must not act as a new infinite
	# hinge through an already posed stack. Only free, opened ink folds.
	if info.is_empty() and tags.is_empty() and not stamps.is_empty():
		_cache_stamp_hinges()
		var nearest := INF
		for line in _sculpt_cache.stamps:
			var d := point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,line.a,line.b))
			if d < nearest:
				nearest = d
				info = line
	if info.is_empty():
		return {}
	return {"ok":true,"fold_id":info.fold_id,"a":info.a,"b":info.b,"center":info.center,
		"is_twin":info.is_twin,"angle":sculpt_angles.get(info.fold_id,0.0)}

func sculpt_pick(p: Vector2) -> Dictionary:
	return _pick_sculpt_face(_nearest_face(faces,p,PICK_RADIUS),p)

# Map a hit on a raised wing back into its original flat patch. This also
# permits grabbing a vertical wing again, including its exposed reverse side.
func sculpt_ray_pick(local_origin: Vector3, local_dir: Vector3) -> Dictionary:
	var best := INF
	var seed := -1
	var hit := Vector2.ZERO
	for patch in _sculpt_patches:
		var inverse: Transform3D = patch.pose.inverse()
		var origin := inverse * local_origin
		var ray := inverse.basis * local_dir
		if absf(ray.y) < EPS:
			continue
		var t := -origin.y/ray.y
		if t < 0.0 or t >= best:
			continue
		var p := origin + t*ray
		var flat := Vector2(p.x,p.z)
		if Geometry2D.is_point_in_polygon(flat,patch.face.verts):
			best = t
			hit = flat
			seed = patch.index
	return _pick_sculpt_face(seed,hit)

func sculpt_hinge(pick: Dictionary) -> PackedVector3Array:
	if pick.is_empty():
		return PackedVector3Array()
	var key := Vector2i(pick.fold_id,int(pick.is_twin))
	if _posed_hinges.has(key):
		return _posed_hinges[key]
	var info := _sculpt_info(pick.fold_id,pick.is_twin)
	var pose := Transform3D.IDENTITY
	if info.has("anchors"):
		var fixed: int = info.anchors.values()[0]
		pose.origin.y = layer_height(faces[fixed].layer)
		if not _sculpt_patches.is_empty():
			pose = _sculpt_patches[fixed].pose
	return _hinge_line(pick,pose)

func set_sculpt_angle(fold_id: int, angle_deg: float, record_undo := false) -> float:
	var old: float = sculpt_angles.get(fold_id,0.0)
	if not is_finite(angle_deg):
		return old
	var deg := clampf(angle_deg,0.0,165.0)
	if deg < 0.5:
		deg = 0.0
	if deg == old or not _has_sculpt_hinge(fold_id):
		return old
	if in_motion():
		finish_motion()
	if record_undo:
		_remember()
	_reset_hover()
	if deg == 0.0:
		sculpt_angles.erase(fold_id)
	else:
		sculpt_angles[fold_id] = deg
	_display()
	return deg

func flatten_sculpt(record_undo := true) -> void:
	if sculpt_angles.is_empty():
		return
	if record_undo:
		_remember()
	sculpt_angles.clear()
	_display()

func max_sculpt_angle() -> float:
	var maximum := 0.0
	for id in sculpt_angles:
		maximum = maxf(maximum,sculpt_angles[id])
	return maximum

func has_sculpt() -> bool:
	return max_sculpt_angle() >= 5.0

static func _xz(p: Vector2) -> Vector3:
	return Vector3(p.x,0.0,p.y)

static func _hinge_line(info: Dictionary, pose: Transform3D) -> PackedVector3Array:
	return PackedVector3Array([pose * _xz(info.a),pose * _xz(info.b)])

static func _lift_rotation(line: PackedVector3Array, center: Vector3, rad: float) -> Transform3D:
	var axis := (line[1]-line[0]).normalized()
	var plus := Basis(axis,rad)
	var minus := Basis(axis,-rad)
	var arm := center-line[0]
	var rotation_basis := plus if (plus*arm).y >= (minus*arm).y else minus
	return Transform3D(rotation_basis,line[0]-rotation_basis*line[0])

func _outer_side(info: Dictionary) -> int:
	var score := 0
	for i in info.anchors:
		score += signi(faces[i].layer - faces[info.anchors[i]].layer)
	return signi(score)

# A folded packet with two equal, reinforced rims can stand on both of
# them. Test the actual spans on either side of the root hinge, not the
# paper format or the number of folds in the model.
func _rest_on_rims(info: Dictionary, rad: float) -> bool:
	if _fold_steps.is_empty() or info.fold_id != _fold_steps[0].id or info.is_twin:
		return false
	var axis: Vector2 = (info.b-info.a).normalized()
	var n := axis.orthogonal()
	if (info.center-info.a).dot(n) < 0.0:
		n = -n
	var spans := [0.0,0.0]
	var areas := [0.0,0.0]
	var reinforced := [false,false]
	for f in faces:
		var side := int(f.fold_tags.has(info.fold_id))
		var extent := _range_on(f,n) - Vector2.ONE*n.dot(info.a)
		if extent.x < -HINGE_TOL:
			return false
		spans[side] = maxf(spans[side],extent.y)
		areas[side] += _area(f.verts)
	for f in faces:
		var side := int(f.fold_tags.has(info.fold_id))
		if f.fold_tags.size() > side and _range_on(f,n).y-n.dot(info.a) >= spans[side]-HINGE_TOL:
			reinforced[side] = true
	if not reinforced[0] or not reinforced[1] or absf(spans[0]-spans[1]) > PICK_TIE \
			or absf(areas[0]-areas[1]) > 0.02*(areas[0]+areas[1]):
		return false
	var line := _hinge_line(info,Transform3D.IDENTITY)
	var tilt := (PI+rad)*0.5*smoothstep(0.0,PI*0.25,rad)
	var roll := _lift_rotation(line,_xz(info.center),tilt).inverse()
	for patch in _sculpt_patches:
		patch.pose = roll*patch.pose
	for key in _posed_hinges:
		_posed_hinges[key] = roll * _posed_hinges[key]
	return true

# Two separate leaves folded onto opposite skins of the same spine must
# open away from one another. Roll the stock as the second leaf opens, so
# the spine supports both leaves instead of driving one through the desk.
func _opposed_leaves(active: Array[Dictionary]) -> Dictionary:
	for i in active.size():
		var a := active[i]
		var along: Vector2 = (a.b-a.a).normalized()
		var n := along.orthogonal()
		var side := _outer_side(a)
		if side == 0:
			continue
		for j in range(i+1,active.size()):
			var b := active[j]
			if a.fold_id == b.fold_id or _outer_side(b) != -side:
				continue
			if absf(n.dot(b.a-a.a)) > PICK_TIE or absf(n.dot(b.b-a.a)) > PICK_TIE:
				continue
			if n.dot(a.center-a.a)*n.dot(b.center-b.a) <= 0.0:
				continue
			var lo := minf(along.dot(b.a-a.a),along.dot(b.b-a.a))
			var hi := maxf(along.dot(b.a-a.a),along.dot(b.b-a.a))
			if minf(hi,a.a.distance_to(a.b))-maxf(0.0,lo) < MERGE:
				continue
			if a.moving.any(func(idx: int) -> bool: return b.moving.has(idx)):
				continue
			var degrees := minf(90.0,minf(sculpt_angles[a.fold_id],sculpt_angles[b.fold_id]))
			var line := _hinge_line(a,Transform3D.IDENTITY)
			var roll := _lift_rotation(line,_xz(a.center),deg_to_rad(degrees)).inverse()
			var sides := {a.fold_id:side,b.fold_id:-side}
			# A parallel parent separating these leaves is a second hinge,
			# not a rigid support. Keep its bisector upright. Choosing the
			# world-up turn on an already vertical spine can fold it inward.
			for k in range(i-1,-1,-1):
				var parent := active[k]
				if absf((parent.b-parent.a).normalized().dot(n)) > .002:
					continue
				var carries_a: bool = a.moving.all(func(idx: int) -> bool: return parent.moving.has(idx))
				var carries_b: bool = b.moving.all(func(idx: int) -> bool: return parent.moving.has(idx))
				if carries_a == carries_b:
					continue
				var hand := side if carries_a else -side
				sides[parent.fold_id] = hand
				var half := deg_to_rad(sculpt_angles[parent.fold_id])*.5
				var axis := _hinge_line(parent,Transform3D.IDENTITY)
				var balance := _lift_rotation(axis,_xz(parent.center),half)
				roll = roll * (balance.inverse() if hand > 0 else balance)
				break
			for patch in _sculpt_patches:
				patch.pose = roll * patch.pose
			return sides
	return {}

func _pose_flap(info: Dictionary, rad: float, side := 0) -> void:
	# One flat crease can pass through several panels which have since
	# opened apart. Retain each panel's own stationary frame. An attached
	# corner without a seam must inherit the transform of its own panel.
	var frames := {}
	var largest := -1.0
	var key := Vector2i(info.fold_id,int(info.is_twin))
	for i in info.anchors:
		var anchor: Transform3D = _sculpt_patches[info.anchors[i]].pose
		var before: Transform3D = _sculpt_patches[i].pose
		var line := _hinge_line(info,anchor)
		var turn := _lift_rotation(line,anchor * _xz(info.center),rad)
		if side != 0:
			var local := _lift_rotation(_hinge_line(info,Transform3D.IDENTITY),_xz(info.center),rad)
			turn = anchor * (local if side > 0 else local.inverse()) * anchor.inverse()
		var area := _area(faces[i].verts)
		if area > largest:
			largest = area
			_posed_hinges[key] = line
		frames[i] = {"before":before,"after":turn*anchor,"area":area}
	for i in info.moving:
		var patch: Dictionary = _sculpt_patches[i]
		if frames.has(i):
			patch.pose = frames[i].after
			continue
		var parent := -1
		var best := INF
		for j in frames:
			var prior: Transform3D = frames[j].before
			if not prior.basis.is_equal_approx(patch.pose.basis):
				continue
			var distance := prior.origin.distance_squared_to(patch.pose.origin)
			if distance < best or (distance == best and frames[j].area > frames[parent].area):
				best = distance
				parent = j
		# A previous hinge may have carried this tucked fragment clear of
		# every surviving segment. It must stay with its existing panel.
		if parent < 0:
			continue
		var frame: Dictionary = frames[parent]
		patch.pose = frame.after * frame.before.inverse() * patch.pose

func _pose_stamp(info: Dictionary, rad: float) -> void:
	# The full sheet can be a single polygon after U. Clip render patches
	# only, retaining the permanent UV crease and the editable stock verbatim.
	var n: Vector2 = (info.b-info.a).normalized().orthogonal()
	var off: float = n.dot(info.a)
	var posed := []
	for patch in _sculpt_patches:
		var parent: Transform3D = patch.pose
		var line := _hinge_line(info,parent)
		if patch.face.layer == info.layer:
			_posed_hinges[Vector2i(info.fold_id,0)] = line
		for f in _split(patch.face,n,off):
			if f.is_empty():
				continue
			var center := Vector2.ZERO
			for p: Vector2 in f.verts:
				center += p
			center /= f.verts.size()
			var turn := _lift_rotation(line,parent * _xz(center),rad*0.5)
			posed.append({"face":f,"index":patch.index,"pose":turn * parent})
	_sculpt_patches = posed

func _emit_sculpt_patch(patch: Dictionary, welds: Dictionary) -> void:
	var f: Dictionary = patch.face
	var depth := _thickness(f,faces)
	var start := _points.size()
	var height := layer_height(f.layer)
	var thickness := EDGE_THICKNESS
	if f.layer > 8:
		thickness = minf(thickness,height-layer_height(f.layer-1))
	# Reuse the cotton top, cut lips and edge walls. The shader selects the
	# verso by winding, so the offset back skin keeps the material's UV winding.
	_emit(f,depth)
	var count: int = f.verts.size()
	var back := _points.size()
	for i in range(start,start+count):
		var t := Vector3(_tangents[4*i],_tangents[4*i+1],_tangents[4*i+2])
		_vertex(_points[i]-Vector3.UP*thickness,_normals[i],t,_uv[i],Vector2(depth,-1.0))
	for j in range(1,count-1):
		_tri(back,back+j,back+j+1)
	var pose: Transform3D = patch.pose
	for i in range(start,_points.size()):
		var point := pose * (_points[i]-Vector3.UP*height)
		# Reuse the first computed hinge point exactly. A cut can have two
		# different positions for the same UV, so only weld roundoff-sized gaps.
		if i < start+count:
			var uv := _uv[i]
			if welds.has(uv) and point.distance_squared_to(welds[uv]) < EPS*EPS:
				point = welds[uv]
			else:
				welds[uv] = point
		_points[i] = point
		_normals[i] = pose.basis * _normals[i]
		var t := pose.basis * Vector3(_tangents[4*i],_tangents[4*i+1],_tangents[4*i+2])
		_tangents[4*i] = t.x
		_tangents[4*i+1] = t.y
		_tangents[4*i+2] = t.z

func _build_sculpt_mesh() -> void:
	_begin()
	var levels := 1
	for i in faces.size():
		var f: Dictionary = faces[i]
		levels = maxi(levels,f.layer+1)
		var pose := Transform3D(Basis.IDENTITY,Vector3.UP*layer_height(f.layer))
		_sculpt_patches.append({"face":f,"index":i,"pose":pose})
	var active: Array[Dictionary] = []
	for step in _fold_steps:
		if not sculpt_angles.has(step.id):
			continue
		for twin in [false,true] if step.has("twin") else [false]:
			var info := _sculpt_info(step.id,twin)
			if not info.is_empty():
				active.append(info)
	var opposed := {}
	if not active.is_empty() and active[0].fold_id == _fold_steps[0].id:
		var root := active[0]
		var rad := deg_to_rad(sculpt_angles[root.fold_id])
		_pose_flap(root,rad)
		_rest_on_rims(root,rad)
		active.pop_front()
	else:
		opposed = _opposed_leaves(active)
	for info in active:
		_pose_flap(info,deg_to_rad(sculpt_angles[info.fold_id]),opposed.get(info.fold_id,0))
	# Match the cache key's independence from the order of the player's drags.
	var ids := sculpt_angles.keys()
	ids.sort()
	ids.reverse()
	for id in ids:
		if id < 0:
			var stamp := _sculpt_info(id)
			if not stamp.is_empty():
				_pose_stamp(stamp,deg_to_rad(sculpt_angles[id]))
	var welds := {}
	for patch in _sculpt_patches:
		_emit_sculpt_patch(patch,welds)
	# A compound dihedral can put a remote corner below its root even when
	# each rotation lifts its centroid. Rest the whole rigid work on the desk.
	var lift := 0.0
	for p in _points:
		lift = maxf(lift,-p.y)
	if lift > 0.0:
		for i in _points.size():
			_points[i].y += lift
		for patch in _sculpt_patches:
			patch.pose.origin.y += lift
		for key in _posed_hinges:
			var endpoints: PackedVector3Array = _posed_hinges[key]
			for i in endpoints.size():
				endpoints[i].y += lift
			_posed_hinges[key] = endpoints
	mat.set_shader_parameter("layer_count",float(levels))
	_finish()

func _flat_mesh(stock: Array) -> void:
	_begin()
	var levels := 1
	for index in stock.size():
		var f: Dictionary = stock[index]
		levels = maxi(levels,f.layer + 1)
		var depth := _thickness(f,stock)
		var lift := _hover != null and _hover_faces.has(index)
		if lift or _awakening:
			var unit := 0.061 if _awakening else 0.027 * _hover_scale
			var center: Vector2 = Vector2.ZERO if _awakening else _hover
			var count := 7 if _awakening else 3
			var pieces := [f]
			for n: Vector2 in [Vector2.RIGHT,Vector2.DOWN]:
				for i in range(-count,count+1):
					var off := n.dot(center) + i * unit
					var divided := []
					for piece in pieces:
						var limits := _range_on(piece,n)
						if limits.x < off-EPS and limits.y > off+EPS:
							var first := _clip(piece,n,off,true)
							var second := _clip(piece,-n,-off,true)
							if not first.is_empty():
								divided.append(first)
							if not second.is_empty():
								divided.append(second)
						else:
							divided.append(piece)
					pieces = divided
			for piece in pieces:
				_emit(piece,depth,lift)
		else:
			_emit(f,depth)
	mat.set_shader_parameter("layer_count", float(levels))
	_finish()

func _thickness(f: Dictionary, stock: Array) -> float:
	if stock.size() > 128:
		return float(f.layer + 1)
	var centroid := Vector2.ZERO
	for p: Vector2 in f.verts:
		centroid += p
	centroid /= f.verts.size()
	var depth := 0.0
	for other in stock:
		if Geometry2D.is_point_in_polygon(centroid,other.verts):
			depth += 1.0
	return maxf(1.0,depth)

func _render_curl(plan: Dictionary, arch: float) -> void:
	# At zero use the actual commit tessellation, including the spine walls.
	if arch == 0.0:
		_flat_mesh(_settled_faces(plan,_next_fold_id))
		return
	_begin()
	for f in plan.untouched:
		_emit(f, float(f.layer + 1))
	for axis in plan.axes:
		if axis.bending.is_empty():
			continue
		var radius: float = axis.radius * arch
		if radius <= EPS:
			radius = 0.0
		# The held point is half_drag from the axis. Finish the descent
		# there even when the entire flap is shorter than a normal curl.
		var span := maxf(EPS, plan.half_drag - 0.5 * PI * radius)
		# Centre the arc in material space. At the far tangent the reflected
		# coordinate is 2*base + PI*r - x == 2*off - x for every radius.
		_slice = {"n":axis.n, "off":axis.off, "base":axis.off - 0.5 * PI * radius,
			"radius":radius, "span":span, "slope_strips":4 if arch > 0.02 else 0,
			"drop":0.0038 * arch - 2.0 * radius,
			"paired":plan.axes.size()==2,"side":axis.side}
		for f in axis.bending:
			var top: int = axis.destinations.get(f.layer,f.layer)
			_slice.lift = (layer_height(top) - layer_height(f.layer)) * 0.5
			_slice.destination = top
			_emit_held_face(f)
	_slice = {}
	_finish()

func _emit_held_face(f: Dictionary) -> void:
	# An oblique mirror crease can terminate on the centre seam. Constrain the
	# shared stationary edge there, with a support row one half-arc away
	# so only the end of the cylinder tapers into the join.
	if _slice.paired:
		for p: Vector2 in f.verts:
			if absf(p.x-mirror_center_x()) > 1.0e-7 or p.dot(_slice.n) <= _slice.base:
				continue
			var extent: float = 0.5 * PI * _slice.radius
			var side: Vector2 = Vector2.RIGHT * _slice.side
			var offset := extent + side.x*mirror_center_x()
			var near := _clip(f,-side,-offset,true)
			var far := _clip(f,side,offset,true)
			if not near.is_empty() and not far.is_empty():
				_emit_bend(near)
				_emit_bend(far)
				return
			break
	_emit_bend(f)

# R rolls the bend back out to the edge. Only replay uses a travelling axis.
func _render_unfold(plan: Dictionary, progress: float) -> void:
	_begin()
	for f in plan.still:
		_emit(f, float(f.layer + 1))
	var eased := smoothstep(0.0,1.0,progress)
	for entry in plan.moving:
		var axis: Dictionary = plan.axes[entry.axis]
		var max_d: float = axis.max_d
		var radius := minf(lerpf(0.11,0.018,eased), max_d/PI)
		radius = maxf(radius * (1.0 - smoothstep(0.82,1.0,progress)),EPS)
		var h := maxf(0.0,(1.0-progress)*max_d - minf(0.5,progress)*PI*radius)
		var base: float = axis.off + h
		_slice = {"n":axis.n,"base":base,"off":base + 0.5 * PI * radius,
			"radius":radius,"destination":entry.new_layer,
			"lift":(layer_height(entry.new_layer)-layer_height(entry.face.layer))*0.5,
			"slope_strips":0,"span":0.0,"drop":0.0,"paired":false}
		_emit_bend(entry.face)
	_slice = {}
	_finish()

func _emit_bend(f: Dictionary) -> void:
	var n: Vector2 = _slice.n
	var arc: float = PI * _slice.radius
	var bounds := _range_on(f,n)
	var depth := float(1 + f.layer)
	var remainder := f
	# Reuse the source tangent on narrow strips. The two sides of each
	# clip use the same edge interpolation in both XZ and original UV.
	_slice.u = _tangent(f.verts,f.uvs)
	var strips := SPINE_STRIPS if arc > 0.0 else 0
	for i in range(strips + 1 + _slice.slope_strips):
		var plane: float = _slice.base + arc * i / SPINE_STRIPS
		if i > strips:
			plane = _slice.base + arc + _slice.span * (i-strips) / _slice.slope_strips
		if plane <= bounds.x + 1.0e-7:
			continue
		if plane >= bounds.y - 1.0e-7:
			break
		var strip := _clip(remainder,-n,-plane,true)
		if not strip.is_empty():
			_emit(strip,depth)
		remainder = _clip(remainder,n,plane,true)
		if remainder.is_empty():
			return
	_emit(remainder,depth)

func _tangent(v: PackedVector2Array, uv: PackedVector2Array) -> Vector2:
	for i in range(1,v.size()-1):
		var u := uv[i]-uv[0]
		var w := uv[i+1]-uv[0]
		var det := u.cross(w)
		if absf(det) > 1.0e-10:
			return (((v[i]-v[0])*w.y - (v[i+1]-v[0])*u.y)/det).normalized()
	return Vector2.RIGHT

func _vertex(pos: Vector3, normal: Vector3, tangent: Vector3, uv: Vector2, mask: Vector2) -> void:
	_points.append(pos)
	_normals.append(normal)
	_tangents.append(tangent.x)
	_tangents.append(tangent.y)
	_tangents.append(tangent.z)
	_tangents.append(-1.0)
	_uv.append(uv)
	_uv2.append(mask)

func _tri(a: int,b: int,c: int) -> void:
	var cross := (_points[b]-_points[a]).cross(_points[c]-_points[a])
	if cross.length_squared() > 1.0e-20:
		_indices.append(a)
		_indices.append(b)
		_indices.append(c)

func _emit(f: Dictionary, depth: float, hover_lift := false) -> void:
	var v: PackedVector2Array = f.verts
	var uv: PackedVector2Array = f.uvs
	var base := _points.size()
	var front := -1.0 if f.flipped else 1.0
	var u: Vector2 = _tangent(v,uv) if _slice.is_empty() else _slice.u
	var surface := layer_height(f.layer)
	var edge := EDGE_THICKNESS
	# At a taut hinge the bend has zero radius. The two strips share the
	# same crease positions but need opposite normals right up to that edge.
	var sharp: bool = not _slice.is_empty() and _slice.radius == 0.0
	var turned: bool = sharp and _range_on(f,_slice.n).y > _slice.off + 1.0e-7
	# A turned-over rim extrudes upward. Limit both sides of the bend to
	# the smaller clearance, including when a low layer becomes the top.
	var level: int = f.layer
	if not _slice.is_empty():
		level = maxi(level, _slice.destination + 1)
	if level > 8:
		edge = minf(edge, layer_height(level) - layer_height(level - 1))
	for i in v.size():
		var p := v[i]
		var normal := Vector3.UP
		var tangent := Vector3(u.x,0.0,u.y)
		var height := surface
		if not _slice.is_empty():
			var n: Vector2 = _slice.n
			var x := n.dot(p)
			var d: float = x - _slice.base
			var shared_edge: bool = _slice.paired and absf(p.x-mirror_center_x()) <= 1.0e-7 and x <= _slice.off + 1.0e-7
			if turned or (not sharp and d > 0.0 and not shared_edge):
				var r: float = _slice.radius
				var rad: float = r + _slice.lift
				# Derivatives of (x', height) with respect to material x.
				# Only height includes the layer separation.
				var dx := -1.0
				var dy := 0.0
				if r > EPS and d < PI * r:
					var theta := d / r
					dx = cos(theta)
					dy = rad * sin(theta) / r
					p += n * (r * sin(theta) - d)
					height += rad * (1.0 - dx)
				else:
					p -= 2.0 * (x - _slice.off) * n
					height += 2.0 * rad
					if _slice.span > 0.0:
						var s := clampf((d - PI*r) / _slice.span,0.0,1.0)
						height += _slice.drop * smoothstep(0.0,1.0,s)
						dy = _slice.drop * 6.0 * s * (1.0 - s) / _slice.span
				normal = Vector3(-n.x * dy,dx,-n.y * dy).normalized()
				var proj := u.dot(n)
				var xz := u + n*(dx-1.0)*proj
				tangent = Vector3(xz.x,proj*dy,xz.y).normalized()
		elif hover_lift:
			var diff: Vector2 = p-_hover
			var radius_sq := 0.0035 * _hover_scale * _hover_scale
			var lift_h := clampf(HOVER_LIFT * sqrt(_hover_scale), 0.0045, HOVER_LIFT)
			var raise := lift_h * exp(-diff.length_squared()/radius_sq)
			height += raise
			var slope := -2.0*raise*diff/radius_sq
			normal = Vector3(-slope.x,1.0,-slope.y).normalized()
			tangent.y = slope.dot(u)
			tangent = tangent.normalized()
		_vertex(Vector3(p.x,height,p.y),normal*front,tangent,uv[i],Vector2(depth,0.0))
	for i in range(1,v.size()-1):
		_tri(base,base+i,base+i+1)
	for i in v.size():
		var j := (i+1)%v.size()
		var a := uv[i]
		var b := uv[j]
		var boundary := (absf(a.x-b.x)<EPS and (a.x < EPS or a.x>1.0-EPS)) or (
			absf(a.y-b.y)<EPS and (a.y < EPS or a.y>1.0-EPS))
		if boundary:
			_wall(base+i,base+j,front,depth,edge)
		else:
			if f.has("spines") and f.layer > 0:
				for line: Vector3 in f.spines:
					var n := Vector2(line.x,line.y)
					if absf(a.dot(n)+line.z)<EPS and absf(b.dot(n)+line.z)<EPS:
						_wall(base+i,base+j,front,depth,edge)
						break
			if not cuts.is_empty():
				_cut_lip(base+i,base+j,front,depth)

func _wall(a: int, b: int, front: float, depth: float, thickness: float) -> void:
	var pa := _points[a]
	var pb := _points[b]
	var da := _normals[a]*front*thickness
	var db := _normals[b]*front*thickness
	var tangent := (pb-pa).normalized()
	var normal := tangent.cross(da+db).normalized()
	if normal.length_squared() < EPS:
		return
	var base := _points.size()
	var mask := Vector2(depth,1.0)
	_vertex(pa,normal,tangent,_uv[a],mask)
	_vertex(pb,normal,tangent,_uv[b],mask)
	_vertex(pb-db,normal,tangent,_uv[b],mask)
	_vertex(pa-da,normal,tangent,_uv[a],mask)
	_tri(base,base+1,base+2)
	_tri(base,base+2,base+3)

func _cut_lip(a: int,b: int,front: float,depth: float) -> void:
	var uv := _uv[a]
	var delta := _uv[b]-uv
	var size := delta.length()
	if size < EPS:
		return
	var dir := delta/size
	var intervals: Array[Vector2] = []
	for cut in cuts:
		for span in cut.segments:
			var left: Vector2 = span.a-uv
			var right: Vector2 = span.b-uv
			if absf(left.cross(dir))>EPS or absf(right.cross(dir))>EPS:
				continue
			var low := maxf(0.0,minf(left.dot(dir),right.dot(dir))/size)
			var high := minf(1.0,maxf(left.dot(dir),right.dot(dir))/size)
			if high-low >= EPS:
				intervals.append(Vector2(low,high))
	if intervals.is_empty():
		return
	# Re-cutting part of an existing slit must never duplicate a coplanar lip.
	intervals.sort()
	var merged: Array[Vector2] = []
	for interval in intervals:
		if not merged.is_empty() and interval.x <= merged[-1].y + EPS:
			merged[-1].y = maxf(merged[-1].y,interval.y)
		else:
			merged.append(interval)
	for interval in merged:
		# Each side receives its own narrow exposed-fiber lip, never a
		# connecting strip of paper across the discontinuity.
		var tangent := (_points[b]-_points[a]).normalized()
		var normal := (_normals[a]+_normals[b]).normalized()
		var inner := tangent.cross(normal).normalized()*0.0022
		var pa := _points[a].lerp(_points[b],interval.x) + normal*front*0.00018
		var pb := _points[a].lerp(_points[b],interval.y) + normal*front*0.00018
		var base := _points.size()
		# UV2.y distinguishes the dark slit from the pale outer paper walls.
		var mask := Vector2(depth,2.0)
		_vertex(pa,normal,tangent,uv + delta*interval.x,mask)
		_vertex(pb,normal,tangent,uv + delta*interval.y,mask)
		_vertex(pb+inner,normal,tangent,uv + delta*interval.y,Vector2(depth,1.0))
		_vertex(pa+inner,normal,tangent,uv + delta*interval.x,Vector2(depth,1.0))
		_tri(base,base+1,base+2)
		_tri(base,base+2,base+3)

