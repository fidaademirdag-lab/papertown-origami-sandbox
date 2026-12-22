extends RefCounted
## Deterministic fault injection. A separate, hidden sheet exercises the same
## tessellator and history as the workshop, without changing the player's work.
const Sheet := preload("res://scripts/paper_sheet.gd")
const Analyzer := preload("res://scripts/origami_analyzer.gd")
const Compiler := preload("res://scripts/ai_soul_compiler.gd")
const SEED := 47122026
const TOLERANCE := 0.00003
const SQUARE_AREA := .78 * .78
const A4_AREA := .556 * .786

static func run(host: Node) -> Dictionary:
	var report := {
		"passed": false, "failures": [], "seed": SEED,
		"folds": 0, "random_folds": 0, "sliver_mm": 0.0,
		"undo": 0, "redo": 0, "mirror_toggles": 0, "cuts": 0,
		"isolated_flaps": false, "history_limit": 0, "rejected_inputs": 0, "taut_drags": 0,
		"wysiwyg_tip_error_mm": 0.0, "release_shift_mm": 0.0, "micro_drag_continuity": false,
		"meshes": 0, "vertices": 0, "triangles": 0, "nonfinite_vertices": 0,
		"degenerate_triangles": 0, "invalid_indices": 0, "max_area_error_m2": 0.0
	}
	var sheet := Sheet.new()
	sheet.visible = false
	host.add_child(sheet)
	_faults(sheet, report)
	_pinning(sheet, report)
	_deep_fine_stack(sheet, report)
	_folds(sheet, report)
	_mirror(sheet, report)
	_upper_flap_isolation(sheet, report)
	_flap_unfold_stability(sheet, report)
	_exaggerated_non_rip(sheet, report)
	_scissors(sheet, report)
	_severed_edge(sheet, report)
	_history_limit(sheet, report)
	_v2_real_origami_pillars(sheet, report)
	_v2_p2_master_feel_and_sculpt(sheet, report)
	_v2_p3_exposed_tips(sheet, report)
	sheet.free()
	report.passed = report.failures.is_empty() and report.folds == 14 \
		and report.undo == 14 and report.redo == 14 and report.cuts == 5 \
		and report.history_limit == 24 and report.mirror_toggles == 32 \
		and report.isolated_flaps and report.rejected_inputs == 6 and report.taut_drags == 4 \
		and report.has("deep_fine_stack") and report.has("flap_unfold") and report.has("v2_real_paper") \
		and report.has("v2_p2") and report.has("v2_p3") and report.meshes >= 68 and report.triangles > 0
	if not report.passed and report.failures.is_empty():
		report.failures.append("Stress sequence did not complete")
	return report

static func _check(ok: bool, label: String, r: Dictionary) -> void:
	if not ok and not r.failures.has(label):
		r.failures.append(label)

static func _faults(s: Sheet, r: Dictionary) -> void:
	var before := s.snapshot()
	for rejected: bool in [
		not s.commit_fold(Vector2.ZERO, Vector2.ZERO),
		not s.commit_fold(Vector2.ZERO, Vector2(.014, 0)),
		not s.commit_fold(Vector2(NAN, .2), Vector2.ZERO),
		not s.commit_fold(Vector2.ZERO, Vector2(.25, INF)),
		not s.cut_segment(Vector2.ZERO, Vector2(.039, 0)),
		not s.cut_segment(Vector2(0, NAN), Vector2.ZERO)
	]:
		if rejected:
			r.rejected_inputs += 1
	_check(r.rejected_inputs == 6 and before == s.snapshot() and not s.undo(), "Invalid gesture changed sheet", r)
	_validate(s, "initial", r)

# Read the rendered surface, not the solver target. Wall and slit vertices
# repeat the same UVs but are offset from the actual paper by its thickness.
static func mesh_corner(s: Sheet, uv: Vector2) -> Vector3:
	var mesh := s.mesh_instance.mesh
	if not mesh or mesh.get_surface_count() == 0:
		return Vector3.INF
	var data := mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var masks: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	for i in uvs.size():
		if masks[i].y == 0.0 and uvs[i].distance_squared_to(uv) < 1e-12:
			return data[Mesh.ARRAY_VERTEX][i]
	return Vector3.INF

static func _pinning(s: Sheet, r: Dictionary) -> void:
	var a := Vector2(-Sheet.HALF, -Sheet.HALF)
	var direction := a.direction_to(Vector2.ZERO)
	var previous := a
	var continuous := true
	for mm in [5, 8, 14, 16]:
		var d := float(mm) * .001
		var b := a + direction * d
		s.preview_fold(a, b, smoothstep(.003, .055, d))
		_mesh(s, "micro %d mm" % mm, r)
		var tip := mesh_corner(s, Vector2.ZERO)
		var xz := Vector2(tip.x, tip.z)
		continuous = continuous and tip.is_finite() and tip.y > 0.0 and tip.y < .006 \
			and xz.distance_to(b) < .002 and xz.distance_to(previous) < .007
		previous = xz
	# Exercise a visibly rounded spine even at the smallest sample. Reusing
	# its cached plan must never let a sub-15 mm drag enter undo history.
	var tiny := a + direction * .005
	s.preview_fold(a, tiny, 1.0)
	_mesh(s, "5 mm curl", r)
	var heights := {}
	var data := s.mesh_instance.mesh.surface_get_arrays(0)
	for i in data[Mesh.ARRAY_VERTEX].size():
		if data[Mesh.ARRAY_TEX_UV2][i].y == 0.0:
			heights[roundi(data[Mesh.ARRAY_VERTEX][i].y * 100000.0)] = true
	r.micro_drag_continuity = continuous and heights.size() >= 4 and not s.commit_fold(a, tiny) and not s.undo()
	_check(r.micro_drag_continuity, "Micro drag must lift continuously without committing a wiggle", r)

	for mm in [40, 150, 350, 550]:
		s.reset_sheet()
		var b := a + direction * (float(mm) * .001)
		var label := "pin %d mm" % mm
		s.preview_fold(a, b, 1.0)
		_mesh(s, label, r)
		_check_surface_joins(s, label, r)
		var held := mesh_corner(s, Vector2.ZERO)
		var xz := Vector2(held.x, held.z)
		r.wysiwyg_tip_error_mm = maxf(r.wysiwyg_tip_error_mm, xz.distance_to(b) * 1000.0)
		_check(held.is_finite() and xz.distance_to(b) < .002, label + " missed target", r)
		# Sample the press-down as well as both endpoints. A curved path that
		# returns to the mouse only on the last frame must also fail this gate.
		for arch in [.5, .125, 0.0]:
			s.preview_fold(a, b, arch)
			_mesh(s, label + " settle " + str(arch), r)
			var tip := mesh_corner(s, Vector2.ZERO)
			var shift := xz.distance_to(Vector2(tip.x, tip.z))
			_check(tip.is_finite() and shift < .001, label + " shifted during release", r)
			r.release_shift_mm = maxf(r.release_shift_mm, shift * 1000.0)
		_check(s.commit_fold(a, b), label + " rejected", r)
		_mesh(s, label + " committed", r)
		var flat := mesh_corner(s, Vector2.ZERO)
		var committed_shift := xz.distance_to(Vector2(flat.x, flat.z))
		_check(flat.is_finite() and committed_shift < .001, label + " shifted at commit", r)
		r.release_shift_mm = maxf(r.release_shift_mm, committed_shift * 1000.0)
	s.reset_sheet()

static func _deep_fine_stack(s: Sheet, r: Dictionary) -> void:
	s.reset_sheet()
	var expected_mm := {0:0.0, 1:0.38, 8:3.04, 16:4.27, 32:5.44, 64:6.34, 128:6.93}
	for level: int in expected_mm:
		_check(absf(Sheet.layer_height(level)*1000.0 - expected_mm[level]) < .01,
			"Compressed height at layer %d" % level, r)
	for level in range(1,4097):
		_check(Sheet.layer_height(level) > Sheet.layer_height(level-1)
			and Sheet.layer_height(level) < .008, "Stack height must increase below 8 mm", r)

	# Four full folds, two matching nose folds, then two overlapping tail
	# corners. Pinch the closed spine at the left end for the fourth fold.
	var folds := [
		[Vector2(0,-.39), Vector2(0,.39)], [Vector2(0,0), Vector2(0,.39)],
		[Vector2(0,.195), Vector2(0,.39)], [Vector2(-.39,.2925), Vector2(.39,.2925)],
		[Vector2(0,.2925), Vector2(.04875,.34125)], [Vector2(0,.39), Vector2(.04875,.34125)],
		[Vector2(.39,.39), Vector2(.356,.356)], [Vector2(.39,.2925), Vector2(.322,.3605)]]
	var pinch := Vector2(.236,.319)
	var near_corner := Vector2(.355,.355)
	for pair in folds:
		if s.folds.size() == 3:
			# The same transverse pull from a loose edge would sever both hinges.
			var loose := Vector2(-.39,.34)
			var across := Vector2(.39,.34)
			_check(s._plan(loose,across,false).is_empty() and
				not s._plan(loose,across,false,false,Sheet.Grip.STACK).is_empty(),
				"Loose edge bypassed the hinge lock or blocked a whole-stack grip", r)
		if not s.commit_fold(pair[0], pair[1], 1.0):
			r.failures.append("Deep stack rejected fold %d" % (s.folds.size()+1))
			s.reset_sheet()
			return
		if s.folds.size() == 7:
			var visible := s.snap(pinch, near_corner)
			_check(visible.locked and visible.point.distance_to(pair[1]) < TOLERANCE,
				"Exposed tail vertex failed to snap", r)
	var levels := {}
	for face in s.faces:
		levels[face.layer] = true
	var box := s._paper_bounds()
	var short_span := minf(box.size.x, box.size.y)
	var deep := {"folds":s.folds.size(), "layers":levels.size(), "short_span_mm":short_span*1000.0,
		"top_height_mm":s.top_height()*1000.0, "release_shift_mm":0.0}
	r.deep_fine_stack = deep
	_check(deep.folds == 8 and short_span < .16 and levels.size() >= 16 and s.top_height() < .008,
		"Eight-fold dart did not form a thin stack", r)
	_validate(s, "eight-fold dart", r)
	var near_midpoint := Vector2(.36975,.355)
	var corner := s.snap(pinch, near_corner)
	var midpoint := s.snap(Vector2(.2,.302), near_midpoint)
	deep.buried_ignored = not corner.locked and corner.point == near_corner \
		and not midpoint.locked and midpoint.point == near_midpoint
	_check(deep.buried_ignored, "Covered tail corner or midpoint stole a snap", r)
	var from := Vector2(.24,.36)
	_check(s.snap(from, Vector2(.24,.0315)).point.distance_to(Vector2(.24,.0315)) < TOLERANCE
		and s.snap(from, Vector2(.24,.324)).point.distance_to(Vector2(.24,.3225)) < TOLERANCE,
		"Late folds must reflect across the dart center, without the old quarter grid", r)

	var a := Vector2(0,.34125)
	var b := a + Vector2(.018,0)
	var uv := Vector2(.5,.9375) # The nose at the join of the two tapered flaps.
	_check(not s.commit_fold(a,a+Vector2(.0059,0)) and s.commit_fold(a,a+Vector2(.006,0))
		and s.undo(), "Fine commit boundary must be 6 mm", r)
	s.preview_fold(a,b,1.0)
	_mesh(s, "18 mm tip curl", r)
	var held := mesh_corner(s,uv)
	var xz := Vector2(held.x,held.z)
	deep.wysiwyg_tip_error_mm = xz.distance_to(b)*1000.0
	for arch in [.5,.125,0.0]:
		s.preview_fold(a,b,arch)
		_mesh(s, "fine press " + str(arch), r)
		var p := mesh_corner(s,uv)
		deep.release_shift_mm = maxf(deep.release_shift_mm,xz.distance_to(Vector2(p.x,p.z))*1000.0)
	_check(s.commit_fold(a,b), "Fine tip rejected", r)
	_validate(s, "settled fine tip", r)
	var flat := mesh_corner(s,uv)
	deep.release_shift_mm = maxf(deep.release_shift_mm,xz.distance_to(Vector2(flat.x,flat.z))*1000.0)
	var area := 0.0
	for face in s.faces:
		area += absf(_area(face.verts))
	deep.area_m2 = area
	_check(held.is_finite() and flat.is_finite() and deep.wysiwyg_tip_error_mm < .5
		and deep.release_shift_mm < .5 and absf(held.y-flat.y-.0038) < TOLERANCE,
		"Deep tip missed its target, drifted on release or floated above its destination", r)
	_check(absf(area-.78*.78) < 1e-6 and r.degenerate_triangles == 0,
		"Fine fold lost material or introduced degenerate triangles", r)
	s.reset_sheet()

# For a single uncut sheet, every non-boundary edge has a twin with
# identical material coordinates and 3D endpoints, including at lift-off.
static func _check_surface_joins(s: Sheet, label: String, r: Dictionary) -> void:
	var data := s.mesh_instance.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var pending := {}
	for i in range(0,indices.size(),3):
		if data[Mesh.ARRAY_TEX_UV2][indices[i]].y != 0.0:
			continue
		for j in 3:
			var a := indices[i+j]
			var b := indices[i+(j+1)%3]
			var u := uv[a]
			var v := uv[b]
			if (u.x == v.x and u.x in [0.0,1.0]) or (u.y == v.y and u.y in [0.0,1.0]):
				continue
			var twin := Vector4(v.x,v.y,u.x,u.y)
			if pending.has(twin):
				var pair: Vector2i = pending[twin]
				_check(vertices[a] == vertices[pair.y] and vertices[b] == vertices[pair.x],
						label + " mismatched bend positions", r)
				pending.erase(twin)
			else:
				pending[Vector4(u.x,u.y,v.x,v.y)] = Vector2i(a,b)
	_check(pending.is_empty(), label + " open UV edge", r)

static func _folds(s: Sheet, r: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var history := [s.snapshot()]
	for i in range(14):
		var a := Vector2(.390, 0)
		var b := Vector2(.002, 0)
		if i == 1:
			# The first reflection ends at x=.002. This second crease is
			# exactly 1 mm farther in, while the grab easily clears 15 mm.
			a = Vector2(.196, 0)
			b = Vector2(-.190, 0)
		elif i > 1:
			# Choose a real extreme vertex, not an arbitrary point in a box.
			var direction := Vector2.from_angle(rng.randf_range(-PI, PI))
			var lo := INF
			var hi := -INF
			for face in s.faces:
				for v: Vector2 in face.verts:
					var d := v.dot(direction)
					lo = minf(lo, d)
					if d > hi:
						hi = d
						a = v
			b = a - direction * maxf(.016, (hi - lo) * rng.randf_range(.10, .36))
		var label := "fold %d" % (i + 1)
		s.preview_fold(a, b, 1.0 if i == 0 else .48)
		_mesh(s, label + " curl", r)
		if i == 0:
			# A rotating rigid rectangle cannot produce this many distinct
			# elevations along the interior of a straight fold.
			var levels := {}
			var peak := 0.0
			for p: Vector3 in s.mesh_instance.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				levels[roundi(p.y * 1000.0)] = true
				peak = maxf(peak, p.y)
			r.curl_height_mm = snappedf(peak * 1000.0, .1)
			_check(levels.size() >= 10 and peak >= .025, "Missing curved arch", r)
		if not s.commit_fold(a, b, 1.0 if i % 2 == 0 else .32):
			r.failures.append("Rejected " + label)
			break
		r.folds += 1
		if i > 1:
			r.random_folds += 1
		if i == 1:
			var width := INF
			for face in s.faces:
				var bounds := Rect2(face.verts[0], Vector2.ZERO)
				for v: Vector2 in face.verts:
					bounds = bounds.expand(v)
				width = minf(width, bounds.size.x)
			r.sliver_mm = snappedf(width * 1000.0, .0001)
			_check(absf(width - .001) < .00001, "1 mm sliver lost", r)
		_validate(s, label, r)
		history.append(s.snapshot())
	for i in range(history.size() - 2, -1, -1):
		if s.undo() and history[i] == s.snapshot():
			r.undo += 1
		else:
			r.failures.append("Undo mismatch at %d" % i)
	for i in range(1, history.size()):
		if s.redo() and history[i] == s.snapshot():
			r.redo += 1
		else:
			r.failures.append("Redo mismatch at %d" % i)
	_validate(s, "restored", r)
	var marks := s.stamps.duplicate(true)
	s.unfold(false)
	_check(s.folds.is_empty() and not marks.is_empty() and s.stamps == marks, "Permanent marks lost", r)
	_validate(s, "unfold", r)

static func _mirror(s: Sheet, r: Dictionary) -> void:
	s.reset_sheet("water")
	var a := Vector2(-.39, -.39)
	var b := Vector2(-.105, -.053)
	var original := s.snapshot()
	for i in range(32):
		var twin := i % 2 == 1
		var axes := s.axis_segments(a, b, twin)
		_check(axes.size() == (2 if twin else 1), "Stale mirrored axis", r)
		s.preview_fold(a, b, float(i + 1) / 33.0, twin)
		_mesh(s, "mirror %d" % i, r)
		r.mirror_toggles += 1
	# Two oblique cylinders meeting at the centre must share the same
	# stationary edge, even when the crease ends exactly at its corner.
	s.preview_fold(a, Vector2.ZERO, 1.0, true)
	_mesh(s, "mirror centre", r)
	var data := s.mesh_instance.mesh.surface_get_arrays(0)
	var count := 0
	var gap := 0.0
	for i in data[Mesh.ARRAY_VERTEX].size():
		var uv: Vector2 = data[Mesh.ARRAY_TEX_UV][i]
		if absf(uv.x-.5) > 1e-7 or data[Mesh.ARRAY_TEX_UV2][i].y != 0.0:
			continue
		var v: Vector3 = data[Mesh.ARRAY_VERTEX][i]
		gap = maxf(gap, v.distance_to(Vector3(0,0,(uv.y-.5)*Sheet.SIZE)))
		count += 1
	r.mirror_seam_error_mm = gap * 1000.0
	_check(count >= 4 and gap < TOLERANCE, "Separated stationary mirror seam", r)
	s.clear_preview()
	_check(original == s.snapshot(), "Preview mutated stock", r)
	_check(s.commit_fold(a, b, 1.0, true) and s.folds.size() == 1 and s.folds[0].mirror, "Mirror did not commit", r)
	_check(_corner(s, Vector2.ZERO).distance_to(b) < TOLERANCE \
		and _corner(s, Vector2.RIGHT).distance_to(Vector2(-b.x,b.y)) < TOLERANCE, "Asymmetric reflected corners", r)
	_validate(s, "mirror pair", r)

static func _corner(s: Sheet, uv: Vector2) -> Vector2:
	for f in s.faces:
		for j in f.uvs.size():
			if uv.distance_to(f.uvs[j]) < TOLERANCE:
				return f.verts[j]
	return Vector2.INF

static func _check_bottom(s: Sheet, label: String, r: Dictionary) -> void:
	for uv in [Vector2.DOWN, Vector2.ONE]:
		var p := mesh_corner(s, uv)
		var expected := Vector2((uv.x - .5) * Sheet.SIZE, Sheet.HALF)
		_check(p.is_finite() and absf(p.y) <= .0005 and Vector2(p.x,p.z).distance_to(expected) < TOLERANCE,
			label + " moved the white bottom edge", r)

static func _upper_flap_isolation(s: Sheet, r: Dictionary) -> void:
	s.reset_sheet()
	var corner := Vector2(-.39,-.39)
	var tip := Vector2(-.09,.17)
	var target := Vector2(-.09,-.09)
	_check(s.commit_fold(corner,tip), "Amber triangle rejected", r)
	_validate(s, "amber triangle", r)
	var base: Dictionary = s.faces[0].duplicate(true)
	var pinch: Variant = s.grab(tip)
	if pinch == null or pinch.distance_to(tip) >= TOLERANCE:
		r.failures.append("Missed the amber tip")
		return
	s.hover(pinch)
	_check(s._hover_layer == 1 and absf(mesh_corner(s,Vector2.ZERO).y - Sheet.layer_height(1) - .012) < TOLERANCE,
		"Upper flap did not lift 12 mm on hover", r)
	_check_bottom(s,"hover",r)
	s.preview_fold(pinch,target,1.0)
	_mesh(s,"upper flap curl",r)
	_check_bottom(s,"curl",r)
	var held := mesh_corner(s,Vector2.ZERO)
	_check(held.y > .004 and Vector2(held.x,held.z).distance_to(target) < .0001, "Upper tip lost in curl", r)
	_check(s.commit_fold(pinch,target), "Upper flap rejected", r)
	_validate(s,"upper flap",r)
	_check_bottom(s,"commit",r)
	r.upper_flap_tip_error_mm = mesh_corner(s,Vector2.ZERO).distance_to(Vector3(target.x,Sheet.layer_height(2),target.y))*1000.
	_check(base.layer == 0 and s.faces.has(base) and r.upper_flap_tip_error_mm < .1,
		"Upper tip missed layer 2 or changed the base polygon", r)

	# Both sides of the return crease rest on the base at y=.04. Their
	# original hinge is behind y=0, so only contact can lift them now.
	var seam_uv := Vector2.INF
	var seam := Vector2.INF
	for f in s.faces:
		if f.layer == 1:
			for i in f.verts.size():
				if absf(f.verts[i].y - .04) < TOLERANCE:
					seam_uv = f.uvs[i]
					seam = f.verts[i]
	var bottom: Variant = s.grab(Vector2(.39,.39))
	var across := Vector2(.39,-.39)
	_check(bottom != null and s.commit_fold(bottom,across), "Lower sheet lift rejected", r)
	_validate(s,"carried upper flap",r)
	r.stack_carried = seam.is_finite() and _corner(s,Vector2.ONE).distance_to(across) < TOLERANCE \
		and _corner(s,seam_uv).distance_to(Vector2(seam.x,-seam.y)) < TOLERANCE
	_check(r.stack_carried, "Lifting the base left the upper flap behind", r)

	# Two independent grabs on mirrored upper leaves, with the old
	# hinges entirely on the stationary side of the new oblique axes.
	s.reset_sheet()
	tip = Vector2(-.16,-.04)
	target = Vector2(-.18,-.14)
	_check(s.commit_fold(corner,tip,1.,true), "Twin flap setup rejected", r)
	s.preview_fold(tip,target,1.,true)
	_check_bottom(s,"twin curl",r)
	_mesh(s,"twin upper curl",r)
	_check(s.commit_fold(tip,target,1.,true), "Twin upper fold rejected", r)
	_check_bottom(s,"twin commit",r)
	for uv in [Vector2.ZERO,Vector2.RIGHT]:
		var x: float = target.x if uv.x == 0.0 else -target.x
		_check(mesh_corner(s,uv).distance_to(Vector3(x,Sheet.layer_height(2),target.y)) < .0001, "Twin upper tip missed layer 2", r)
	_validate(s,"mirrored upper flaps",r)

	# An exposed rim belongs to the finger. A different layer 15–21 mm
	# away must not win merely because its corner is inside the grab radius.
	s.reset_sheet()
	tip = Vector2(.375,.375)
	_check(s.commit_fold(corner,tip), "Near-edge setup rejected", r)
	_check(s.grab(Vector2(.39,.39)).distance_to(Vector2(.39,.39)) < TOLERANCE, "Upper corner stole exposed tip", r)
	_check(s.grab(Vector2(.39,0)).distance_to(Vector2(.39,0)) < TOLERANCE, "Upper edge stole exposed rim", r)
	_check(s.grab(Vector2(.401,0)).distance_to(Vector2(.39,0)) < TOLERANCE, "Distant upper edge stole pinch", r)

	# Just 1 mm of the upper leaf remains behind the new crease.
	s.reset_sheet()
	_check(s.commit_fold(Vector2(0,-.39),Vector2(0,.15)), "Narrow bend setup rejected", r)
	var plan := s._plan(Vector2(0,.15),Vector2(0,-.388),false)
	_check(not plan.is_empty() and plan.axes[0].radius > 0.0 \
		and plan.axes[0].off - .5 * PI * plan.axes[0].radius > -.12, "Bend crossed the old hinge", r)

static func _flap_unfold_stability(s: Sheet, r: Dictionary) -> void:
	s.reset_sheet()
	var right := Vector2(.39, -.39)
	if not s.commit_fold(Vector2(-.39, -.39), Vector2.ZERO, 1.0) \
			or not s.commit_fold(right, Vector2.ZERO, 1.0):
		r.failures.append("Flap unfold setup rejected")
		return
	var fixed: Array = []
	for f in s.faces:
		if f.layer < 2:
			fixed.append(f.duplicate(true))
	_check(fixed.size() == 2 and s.faces.size() == 3, "Missing plane base or left wing", r)
	var hinge_a := Vector2(0, -.39)
	var hinge_b := Vector2(.39, 0)
	var middle := hinge_a.lerp(hinge_b,.5)
	var inward := -right.normalized()
	_check(s._pinch(middle + inward*.0079, Sheet.Grip.SURFACE).min_layer == 0 and
		s._pinch(middle + inward*.0081, Sheet.Grip.SURFACE).min_layer == 2,
		"Spine grip did not end at 8 mm", r)
	var samples := 0
	var max_jump := 0.0
	for start: Vector2 in [Vector2.ZERO, Vector2(.02, -.02)]:
		var flat := right - start
		var snapped := s.snap(start, flat + Vector2(-.001, .001))
		_check(snapped.locked and snapped.point.distance_to(flat) < TOLERANCE,
			"Missed existing diagonal hinge snap", r)
		for sweep: String in ["45deg_out", "55deg_out", "35deg_out", "arc_near_hinge"]:
			var arc := sweep == "arc_near_hinge"
			var label := "Flap %s from %s" % [sweep, start]
			var last_tip := Vector3.INF
			var last_held := Vector2.INF
			for i in (41 if arc else 80):
				var degrees := 55.0 - .5 * i if arc else float(sweep.left(2))
				var dir := Vector2.RIGHT.rotated(deg_to_rad(-degrees))
				var distance := .57 if arc else .008 * (i + 1)
				var limit := 2.0 * minf((hinge_a - start).dot(dir), (hinge_b - start).dot(dir))
				var held := s.clamp_drag_target(start, start + dir * distance, false, Sheet.Grip.SURFACE)
				_check(held.distance_to(start + dir * minf(limit, distance)) < TOLERANCE,
					label + " missed taut hinge limit", r)
				var plan := s._plan(start, held, false, true)
				if plan.is_empty():
					_check(false, label + " empty plan", r)
					continue
				_check(plan.moving.size() == 1 and plan.moving[0].face.layer == 2,
					label + " lifted another layer", r)
				for lower in fixed:
					_check(plan.still.has(lower) and plan.untouched.has(lower),
						label + " split or bent a lower face", r)
				s.preview_fold(start, held, 1.0)
				_mesh(s, label, r)
				var tip := mesh_corner(s, Vector2.RIGHT)
				_check(s._temporary and tip.is_finite(), label + " lost rendered corner", r)
				if arc and last_tip.is_finite():
					max_jump = maxf(max_jump, maxf(tip.distance_to(last_tip), held.distance_to(last_held)))
				last_tip = tip
				last_held = held
				samples += 1
	_check(samples == 562 and max_jump < .022, "Flap sweep incomplete or jumped across the hinge", r)
	for over: Vector2 in [Vector2(.45, -.45), Vector2(.30, -.45), Vector2(.45, -.25)]:
		_check(s._plan(Vector2.ZERO, over, false, true).is_empty(), "Allowed flap past its hinge", r)
		var dir := over.normalized()
		var limit := 2.0 * minf(hinge_a.dot(dir), hinge_b.dot(dir))
		var held := s.clamp_drag_target(Vector2.ZERO, over, false, Sheet.Grip.SURFACE)
		_check(held.distance_to(dir * limit) < TOLERANCE, "Off-angle hinge clamp missed endpoint", r)

	# Release without new gold ink so the old gold crease must survive in the texture.
	if not s.commit_fold(Vector2.ZERO, right):
		r.failures.append("Flush hinge unfold rejected")
		return
	_validate(s, "unfolded right flap", r)
	for lower in fixed:
		_check(s.faces.has(lower), "Flap release changed base or left wing", r)
	var white := false
	var area := 0.0
	for f in s.faces:
		area += absf(_area(f.verts))
		for i in f.uvs.size():
			if f.uvs[i].distance_to(Vector2.RIGHT) < TOLERANCE:
				white = f.layer == 0 and not f.flipped and f.verts[i].distance_to(right) < TOLERANCE
				_check(f.get("spines", []).is_empty(), "Wall left on unfolded spine", r)
	_check(white and s.faces.size() == 3 and absf(area - Sheet.SIZE * Sheet.SIZE) < Sheet.MIN_AREA,
		"Unfolded corner did not return flat, white and intact", r)
	var texture := s.crease_tex.get_image()
	for i in range(1, 8):
		var uv := Vector2(.5, 0).lerp(Vector2(1, .5), i / 8.0)
		var ink := texture.get_pixelv(Vector2i((uv * (Sheet.RES - 1)).round()))
		_check(ink.r > .5 and ink.g > .5, "Lost permanent diagonal crease", r)
	r.flap_unfold = {"samples":samples, "max_jump_mm":max_jump * 1000.0, "flat_white":white}

	# Unfasten the first half of AB. The new stop is the slit tip, and a
	# pinch on the snipped section must no longer pick up the closed stack.
	if not s.undo() or not s.cut_segment(hinge_a,middle):
		r.failures.append("Could not reopen and snip the hinge")
		return
	var ray := Vector2(.45,-.25).normalized()
	var taut := s.clamp_drag_target(Vector2.ZERO,ray,false,Sheet.Grip.SURFACE)
	_check(s._pinch(hinge_a.lerp(middle,.5),Sheet.Grip.SURFACE).min_layer == 2 and
		taut.distance_to(ray * 2.0 * middle.dot(ray)) < TOLERANCE, "Snipped hinge still anchored", r)

# Check each moving UV island independently. Contact with a different layer
# is not a hinge, even if that other layer has a full-width crease.
static func _anchored(s: Sheet, plan: Dictionary) -> bool:
	for k in plan.axes.size():
		var axis: Dictionary = plan.axes[k]
		var pieces: Array = []
		for entry in plan.moving:
			if entry.axis == k:
				pieces.append(entry.face)
		var visited := {}
		for i in pieces.size():
			if visited.has(i):
				continue
			var island := s._island(pieces, i)
			visited.merge(island)
			var anchored := false
			for index in island:
				var points: PackedVector2Array = pieces[index].verts
				for j in points.size():
					if absf(points[j].dot(axis.n) - axis.off) < TOLERANCE \
							and absf(points[j-1].dot(axis.n) - axis.off) < TOLERANCE \
							and points[j].distance_to(points[j-1]) >= Sheet.MERGE:
						anchored = true
						break
			if not anchored:
				return false
	return true

static func _taut_fold(s: Sheet, r: Dictionary, label: String, a: Vector2, b: Vector2,
		mirror := false) -> void:
	var held := s.clamp_drag_target(a, b, mirror, Sheet.Grip.SURFACE)
	var plan := s._plan(a, held, mirror, true)
	_check(not plan.is_empty() and held.is_finite() and a.distance_to(held) >= Sheet.COMMIT_DISTANCE \
		and a.direction_to(held).dot(a.direction_to(b)) > .99999, label + " lost pull", r)
	if plan.is_empty():
		return
	if mirror:
		var limit := 2.0 * (Vector2(0, -Sheet.HALF) - a).dot(a.direction_to(b))
		_check(absf(a.distance_to(held) - limit) < .002, label + " stopped away from bridge", r)
	var fixed_area := 0.0
	for f in plan.still:
		fixed_area += absf(_area(f.verts))
	_check(fixed_area >= Sheet.MIN_AREA and not plan.moving.is_empty() and _anchored(s, plan),
		label + " detached moving island", r)
	for arch in [1.0, 0.0]:
		s.preview_fold(a, held, arch, mirror)
		_check(s._temporary, label + " reverted to flat stock", r)
		_mesh(s, label + " preview " + str(arch), r)
		if plan.axes.size() == 2:
			# The plane's two top corners fold to the centre, leaving the
			# entire original u=.5 bridge fixed from nose to tail.
			var data := s.mesh_instance.mesh.surface_get_arrays(0)
			var ends := [false, false]
			for i in data[Mesh.ARRAY_VERTEX].size():
				var uv: Vector2 = data[Mesh.ARRAY_TEX_UV][i]
				if absf(uv.x - .5) > 1e-7 or data[Mesh.ARRAY_TEX_UV2][i].y != 0.0:
					continue
				var p: Vector3 = data[Mesh.ARRAY_VERTEX][i]
				_check(Vector2(p.x, p.z).distance_to(Vector2(0, (uv.y - .5) * Sheet.SIZE)) < TOLERANCE,
					label + " opened the centre bridge", r)
				if uv.y < TOLERANCE or uv.y > 1.0 - TOLERANCE:
					ends[roundi(uv.y)] = true
			_check(ends[0] and ends[1], label + " missing bridge endpoint", r)
	if not s.commit_fold(a, held, 1.0, mirror):
		r.failures.append(label + " failed on release")
		return
	_check(s._island(s.faces, 0).size() == s.faces.size(), label + " disconnected stock", r)
	_validate(s, label + " committed", r)
	r.taut_drags += 1

static func _exaggerated_non_rip(s: Sheet, r: Dictionary) -> void:
	var left := Vector2(-.39, 0)
	var corner := Vector2(-.39, -.39)
	s.reset_sheet()
	_check(s._plan(left, Vector2(.60, 0), true, true).is_empty(), "Allowed mirror beyond centre", r)
	_taut_fold(s, r, "straight mirror", left, Vector2(.60, 0), true)
	s.reset_sheet()
	_check(s.commit_fold(corner, Vector2.ZERO) and s.commit_fold(Vector2(.39, -.39), Vector2.ZERO),
		"Plane over-drag setup failed", r)
	var across := Vector2(.45, .25)
	_check(s._plan(left, across, true, true).is_empty(), "Allowed mirror through plane nose", r)
	_taut_fold(s, r, "plane wings", left, across, true)
	s.reset_sheet()
	var far := Vector2(.85, .85)
	# The requested off-mat target is still reachable. Keep that pull
	# finger-faithful, then push beyond twice the diagonal to hit the bound.
	_check(s.clamp_drag_target(corner, far, false, Sheet.Grip.SURFACE).distance_to(far) < TOLERANCE,
		"Clipped a reachable free corner", r)
	var taut := s.clamp_drag_target(corner, Vector2(1.60, 1.60), false, Sheet.Grip.SURFACE)
	_check(absf(corner.distance_to(taut) - 2.0 * (corner.length() * 2.0 - .014)) < TOLERANCE,
		"Far-edge anchor is not 14 mm", r)
	_taut_fold(s, r, "free corner", corner, far)
	s.reset_sheet()
	var tip := Vector2(0, .20)
	_check(s.commit_fold(corner, tip), "Triangle tip setup failed", r)
	var pinch: Variant = s.grab(tip)
	_check(pinch != null and tip.distance_to(pinch) < TOLERANCE, "Missed triangle tip", r)
	_taut_fold(s, r, "upper triangle", tip, Vector2(0, -.65))

static func _scissors(s: Sheet, r: Dictionary) -> void:
	s.reset_sheet("cardstock")
	for i in range(-2, 3):
		if s.cut_segment(Vector2(i * .13, .39), Vector2(i * .13, .025)):
			r.cuts += 1
		_validate(s, "snip %d" % i, r)
	_check(s.cuts.size() == 5, "Cut history mismatch", r)
	var left := Vector2(-.39, .39)
	var right := Vector2(.39, .39)
	var left_to := Vector2(-.39, .07)
	var right_to := Vector2(.32, .15)
	s.preview_fold(left, left_to, 1.0)
	_mesh(s, "curl left of slit", r)
	var lifted := mesh_corner(s, Vector2.DOWN)
	var untouched := mesh_corner(s, Vector2.ONE)
	_check(Vector2(lifted.x, lifted.z).distance_to(left_to) < .002 \
		and untouched.distance_to(Vector3(right.x, 0.0, right.y)) < TOLERANCE, "Preview crossed a cut", r)
	var first := s.commit_fold(left, left_to, .91)
	first = first and _corner(s, Vector2.DOWN).distance_to(left_to) < TOLERANCE \
		and _corner(s, Vector2.ONE).distance_to(right) < TOLERANCE
	_validate(s, "left of slit", r)
	var second := s.commit_fold(right, right_to, .55)
	second = second and _corner(s, Vector2.ONE).distance_to(right_to) < TOLERANCE \
		and _corner(s, Vector2.DOWN).distance_to(left_to) < TOLERANCE
	r.isolated_flaps = first and second
	_check(r.isolated_flaps, "Folding crossed a cut", r)
	_validate(s, "right of slit", r)
	s.unfold(false)
	_check(s.cuts.size() == 5 and _corner(s, Vector2.DOWN).distance_to(left) < TOLERANCE, "Unfold lost cut state", r)
	_validate(s, "unfold cut", r)

static func _severed_edge(s: Sheet, r: Dictionary) -> void:
	# An edge slit leaves a bridge. Two meeting slits sever it and the
	# sheet must now contain two groups, even before starting a fold.
	s.reset_sheet()
	var first := s.cut_segment(Vector2(0, .39), Vector2.ZERO)
	_check(first and s.faces.size() == 2 and s.faces[0].group_id == s.faces[1].group_id, "Slit broke uncut bridge", r)
	var left := Vector2(-.39, 0)
	var across := Vector2(.45, .25)
	_check(s._plan(left, across, true, true).is_empty(), "Mirror ripped the bridge above a slit", r)
	var second := s.cut_segment(Vector2(0, -.39), Vector2.ZERO)
	var groups := {}
	for f in s.faces:
		groups[f.group_id] = true
	r.severed_groups = groups.size()
	_check(second and r.severed_groups == 2, "Cut-through edge still connected", r)
	_validate(s, "severed seam", r)
	_check(not s._plan(left, across, true, true).is_empty(), "Severed centre still blocked mirror", r)
	# Fold the left island onto the right. An underside pull to x=.45 has
	# a real crease at .25 on the base only, past the entire carried island.
	_check(s.commit_fold(left, Vector2(.19, 0)), "Carried cut island setup failed", r)
	_check(s._plan(Vector2(.05, 0), Vector2(.45, 0), false, true, Sheet.Grip.STACK).is_empty(),
		"Carried cut island crossed empty space without a hinge", r)

static func _history_limit(s: Sheet, r: Dictionary) -> void:
	# Distinct short parallel cuts exercise eviction without replaying 24
	# full crease textures or constructing an exponentially deep stack.
	s.reset_sheet()
	for i in range(25):
		var x := -.36 + i * .03
		_check(s.cut_segment(Vector2(x,.39), Vector2(x,.33)), "History setup failed", r)
	for i in range(25):
		if not s.undo():
			break
		r.history_limit += 1
	_check(r.history_limit == 24 and s.cuts.size() == 1, "Wrong history eviction", r)
	_check(s.commit_fold(Vector2(-.39,-.39),Vector2.ZERO) and not s.redo(), "Redo survived branching edit", r)
	_validate(s, "branched history", r)

static func _v2_real_origami_pillars(s: Sheet, r: Dictionary) -> void:
	s.reset_sheet("fire", "square")
	var legacy := s.snapshot()
	for key in ["paper_shape", "half_extents", "_fold_steps", "fold_steps"]:
		legacy.erase(key)
	legacy.faces[0].erase("fold_tags")
	s.reset_sheet("fire", "a4")
	var box := s._paper_bounds()
	# The physical dimensions are specified to the nearest millimetre.
	_check(s.paper_shape == "a4" and box.size.is_equal_approx(Vector2(.556,.786))
		and absf(box.size.y - sqrt(2.0) * box.size.x) < .0005, "A4 stock dimensions", r)
	_validate(s,"A4 stock",r,A4_AREA)
	var edge := s.snap(Vector2(-.278,.08),Vector2(.277,.081))
	_check(_aligned_at_x(edge, .278) and edge.point.distance_to(Vector2(.278,.08)) < TOLERANCE,
		"Parallel A4 edges did not lock flush", r)
	_check(s.commit_fold(Vector2(-.278,0), Vector2(.278,0), 1.0), "A4 centre fold", r)
	_validate(s,"A4 folded",r,A4_AREA)
	var folded := s.snapshot()
	var ink := s._canvas.get_data()
	var centre := false
	for mark in s.stamps:
		if absf(mark.a.x-.5) < TOLERANCE and absf(mark.b.x-.5) < TOLERANCE \
				and absf(mark.a.y-mark.b.y) > .9999 and mark.gold:
			centre = true
	_check(s.unfold_last(false) and s.folds.is_empty() and s.faces.size() == 1
		and centre and s.stamps == folded.stamps and s._canvas.get_data() == ink
		and s._canvas.get_pixel(256,256).g > .3,
		"Single-step unfold lost A4 centre crease or gold ink", r)
	_validate(s,"A4 single-step unfold",r,A4_AREA)
	# Pinch away from the corner. No vertex or midpoint is near the landing.
	var crease := s.snap(Vector2(-.212,-.393),Vector2(.001,-.181))
	_check(_aligned_at_x(crease, 0.0) and crease.point.distance_to(Vector2(0,-.181)) < TOLERANCE,
		"Slanted top edge missed unfolded centre crease", r)
	_check(s.undo() and s.faces == folded.faces and s.folds == folded.folds and s.redo()
		and not s.unfold_last(false), "Undo/redo of last unfold lost stack position", r)
	s.reset_sheet("water")
	_check(s.paper_shape == "a4" and s.stamps.is_empty(), "New stock lost shape or retained ink", r)
	s.reset_sheet("water","square")
	s.restore(folded)
	s.unfold(false)
	_check(s.paper_shape == "a4" and s._paper_bounds().is_equal_approx(box) and s.stamps == folded.stamps
		and not s.unfold_last(false), "Full unfold lost A4 bounds or retained fold steps", r)
	_validate(s,"A4 full unfold",r,A4_AREA)

	var flat: Array = s.faces.duplicate(true)
	_check(s.rotate_paper(90.0), "Quarter turn rejected", r)
	for f in flat:
		for i in f.uvs.size():
			var expected: Vector2 = f.verts[i].rotated(PI*.5)
			_check(_corner(s,f.uvs[i]).distance_to(expected) < TOLERANCE, "Quarter turn drift", r)
	_validate(s,"A4 quarter turn",r,A4_AREA)
	_check(s.commit_fold(Vector2(-.393,0),Vector2(.393,0)), "Rotated A4 fold failed", r)
	_validate(s,"rotated A4 fold",r,A4_AREA)
	s.restore(legacy)
	_check(s.paper_shape == "square" and s.half_extents.is_equal_approx(Vector2(.39,.39))
		and not s.unfold_last(false), "Legacy save did not restore square stock", r)
	_check(s.commit_fold(Vector2(-.39,-.39),Vector2.ZERO)
		and s.commit_fold(Vector2(.39,-.39),Vector2.ZERO), "Two-corner flip setup", r)
	var front: Array = s.faces.duplicate(true)
	var highest := 0
	for f in front:
		highest = maxi(highest, f.layer)
	_check(highest == 2 and s.flip_over(), "Three-layer flip rejected", r)
	var matched := 0
	for old in front:
		for turned in s.faces:
			if old.uvs != turned.uvs:
				continue
			matched += 1
			_check(turned.layer == highest-old.layer and turned.flipped != old.flipped,
				"Flip did not reverse layer order and winding", r)
			for i in old.verts.size():
				var reflected := Vector2(-old.verts[i].x, old.verts[i].y)
				_check(turned.verts[i].distance_to(reflected) < TOLERANCE, "Flip displaced vertices", r)
	_check(matched == front.size(), "Flip lost UV patches", r)
	_validate(s,"flipped corners",r)
	var back := s.snapshot()
	_check(s.commit_fold(Vector2(0,.39),Vector2.ZERO), "Back-side fold rejected", r)
	_validate(s,"back-side fold",r)
	_check(s.undo() and s.faces == back.faces and s.folds == back.folds and s.undo()
		and s.faces == front, "Undo failed across back-side fold or flip", r)

	# First make a four-ply strip. A transverse fold must carry all four
	# moving halves and put them in reverse order on the four fixed ones.
	s.reset_sheet()
	_check(s.commit_fold(Vector2(0,-.39),Vector2(0,.39)) and
		s.commit_fold(Vector2(0,0),Vector2(0,.39),1.0,false,Sheet.Grip.STACK)
		and s.faces.size() == 4, "Four-ply setup", r)
	_check(s.commit_fold(Vector2(-.39,.3),Vector2(.39,.3),1.0,false,Sheet.Grip.STACK),
		"Whole-stack transverse fold rejected", r)
	var layers := {}
	for f in s.faces:
		layers[f.layer] = true
	_check(layers.size() == 8 and absf(s._paper_bounds().size.x-.39) < TOLERANCE,
		"Whole-stack fold missed a ply", r)
	_validate(s,"eight-ply half fold",r)
	var trim := _v2_folded_trim(s,r)
	_v2_trim_tie_and_offset_mirror(s,r)
	r.v2_real_paper = {"a4_area_m2":box.get_area(), "crease_lock":crease.locked,
		"flipped_faces":matched, "stack_layers":layers.size(), "trim":trim}

static func _aligned_at_x(hit: Dictionary, x: float) -> bool:
	var line: Dictionary = hit.get("aligned_line", {})
	return hit.locked and not line.is_empty() and absf(line.a.x-x) < TOLERANCE \
		and absf(line.b.x-x) < TOLERANCE and absf(line.a.y-line.b.y) > .1

static func _v2_folded_trim(s: Sheet, r: Dictionary) -> Dictionary:
	s.reset_sheet("fire","square")
	# The two 26 cm right triangles share their UV spine. The notch must
	# remove exactly 1/9 of the original .78 x .78 sheet in a single snip.
	const KEEP := 8.0 / 9.0
	_check(s.commit_fold(Vector2(-.39,0),Vector2(.39,0),1.0)
		and s.cut_segment(Vector2(0,-.13),Vector2(.26,-.39),true), "Folded snip rejected", r)
	var uv_area := 0.0
	for f in s.faces:
		uv_area += absf(_area(f.uvs))
	_check(uv_area < .92 and not s.last_trimmed_scraps.is_empty() and s.cuts.size() == 1
		and s.cuts[0].segments.size() == 2, "Scissors left folded scraps or missed a ply", r)
	_validate(s,"folded trim",r,SQUARE_AREA,KEEP)
	var trimmed := s.snapshot()
	_check(s.unfold_last(false) and s.cuts == trimmed.cuts and s.stamps == trimmed.stamps,
		"Opening folded trim lost cuts or creases", r)
	_validate(s,"trim opened one step",r,SQUARE_AREA,KEEP)
	for f in s.faces:
		_check(f.layer == 0 and f.fold_tags.is_empty(), "Opened trim retained stack or fold tags", r)
	var stats := Analyzer.analyze([s.snapshot()])
	_check(stats.symmetry > .98 and is_finite(stats.aero) and
		absf(stats.silhouette_area - SQUARE_AREA*KEEP) < TOLERANCE, "Asymmetric or mismeasured trim", r)
	_check(s.undo() and s.faces == trimmed.faces, "Undo resurrected discarded scraps", r)
	s.unfold(false)
	_validate(s,"trim fully opened",r,SQUARE_AREA,KEEP)
	s.restore(trimmed)
	_check(s.flip_over() and s.rotate_paper(90.0), "Turning trimmed stock failed", r)
	var pivot := s._paper_bounds().get_center()
	_check(s.unfold_last(false), "Transformed step lost its crease", r)
	for f in s.faces:
		for i in f.uvs.size():
			var p: Vector2 = (f.uvs[i]-Vector2(.5,.5))*.78
			var expected := pivot + Vector2(-p.y,.195-p.x)
			_check(f.verts[i].distance_to(expected) < TOLERANCE, "Stale crease after flip and turn", r)
	_validate(s,"trim after flip and turn",r,SQUARE_AREA,KEEP)
	return {"uv_area":uv_area,"symmetry":stats.symmetry,"silhouette_m2":stats.silhouette_area}

static func _v2_trim_tie_and_offset_mirror(s: Sheet, r: Dictionary) -> void:
	# The left rim folds inward. The two halves have identical UV mass,
	# but the folded left half's centroid is now closer to the mat origin.
	s.reset_sheet("fire","square")
	_check(s.commit_fold(Vector2(-.39,0),Vector2(-.13,0))
		and s.cut_segment(Vector2(0,-.39),Vector2.ZERO,true) and s.last_trimmed_scraps.is_empty()
		and s.cut_segment(Vector2.ZERO,Vector2(0,.39),true) and not s.last_trimmed_scraps.is_empty()
		and s.unfold_last(false), "Two-stage 50/50 trim failed", r)
	_check(s._paper_bounds().is_equal_approx(Rect2(-.39,-.39,.39,.78)),
		"Equal-area trim kept the more distant half", r)
	_validate(s,"equal trim",r,SQUARE_AREA,.5)
	_check(s.rotate_paper(90.0), "Turn of retained half failed", r)
	var box := s._paper_bounds()
	var pivot := box.get_center()
	var landing := box.position + Vector2(.17,.17)
	_check(absf(pivot.x) > .02 and s.commit_fold(box.position,landing,1.0,true)
		and _corner(s,Vector2.DOWN).distance_to(landing) < TOLERANCE
		and _corner(s,Vector2.ZERO).distance_to(Vector2(box.end.x-.17,landing.y)) < TOLERANCE,
		"Paired fold missed the rotated sheet's own centre", r)
	_validate(s,"offset mirror",r,SQUARE_AREA,.5)
	_check(s.flip_over() and s.unfold_last(false), "Opening inverted pair failed", r)
	for f in s.faces:
		for i in f.uvs.size():
			var p: Vector2 = (f.uvs[i]-Vector2(.5,.5))*.78
			var expected := pivot + Vector2(p.y,p.x+.195)
			_check(f.verts[i].distance_to(expected) < TOLERANCE, "Twin crease opened on wrong axis", r)
	_validate(s,"opened offset mirror",r,SQUARE_AREA,.5)

# Record the pre-split layer numbers. Settling reorders the moved faces,
# so their destination layers alone cannot prove a wing was isolated.
static func _surface_fold(s: Sheet, a: Vector2, b: Vector2, label: String, r: Dictionary) -> Array:
	var landing := s.clamp_drag_target(a,b,false,Sheet.Grip.SURFACE)
	var plan := s._plan(a,landing,false)
	var layers := []
	for item in plan.get("moving",[]):
		if not layers.has(item.face.layer):
			layers.append(item.face.layer)
	layers.sort()
	_check(landing.distance_to(b) < .005 and not layers.is_empty()
		and s.commit_fold(a,landing), label + " froze or stopped short", r)
	return layers

static func _dense_sweep(s: Sheet, a: Vector2, b: Vector2, grip: int, label: String, r: Dictionary) -> float:
	const FRAMES := 60
	var previous := a
	var worst := 0.0
	for i in range(1,FRAMES+1):
		var raw := a.lerp(b,float(i)/FRAMES)
		var held := s.clamp_drag_target(a,raw,false,grip)
		worst = maxf(worst,held.distance_to(previous))
		_check(held.is_finite() and (raw.distance_to(a) <= .008 or held != a), label + " collapsed to start", r)
		previous = held
	_check(worst <= a.distance_to(b)/FRAMES + .006 and previous.distance_to(b) < .005,
		label + " single-frame jump or frozen clamp", r)
	return worst * 1000.0

static func _master_glider(s: Sheet, r: Dictionary, result: Dictionary) -> void:
	s.reset_sheet("fire","a4")
	_check(s.commit_fold(Vector2(.278,0),Vector2(-.278,0)) and s.unfold_last(false)
		and s.folds.is_empty(), "M1 centre pre-crease", r)
	var left_corner := Vector2(-.278,-.393)
	var right_corner := Vector2(.278,-.393)
	var aligned := s.snap(left_corner,Vector2(.001,-.114))
	_check(_aligned_at_x(aligned,0.0) and s.commit_fold(left_corner,aligned.point),
		"M1.3 missing highlight on unfolded crease", r)
	var matching := s.snap(right_corner,Vector2(-.001,-.114))
	_check(_aligned_at_x(matching,0.0), "M1.4 missing second corner highlight", r)
	_check(s.undo() and s.folds.is_empty(), "M1 return to pre-crease", r)
	# Millimetre offsets recreate the 2/4/7/11/15/18/28 face sequence of
	# the hand-folded nose. Perfect symmetry would remove the tiny lock tab.
	_check(s.commit_fold(left_corner,Vector2(.001,-.114))
		and s.commit_fold(right_corner,Vector2(-.003,-.112)), "M1 overlapping nose corners", r)
	s.flip_over()
	s.finish_motion()
	_check(s.commit_fold(Vector2(0,-.389),Vector2(0,.13),1.0,false,Sheet.Grip.STACK)
		and s.commit_fold(Vector2(-.265,-.13),Vector2(0,.07))
		and s.commit_fold(Vector2(.265,-.13),Vector2(0,.07))
		and s.faces.size() == 15, "M1 folded waist and shoulders", r)
	var tab := Vector2(0,.13)
	var next := Vector2(0,.07)
	result.tab_jump_mm = _dense_sweep(s,tab,next,Sheet.Grip.SURFACE,"M1.9",r)
	_check(s.commit_fold(tab,next) and s.faces.size() == 18, "M1.9 locking tab", r)
	var left := Vector2(-.278,.25)
	var right := Vector2(.281,.25)
	result.half_jump_mm = _dense_sweep(s,left,right,Sheet.Grip.STACK,"M1.10",r)
	_check(s.commit_fold(left,right,1.0,false,Sheet.Grip.STACK) and s.faces.size() == 28,
		"M1.10 folded stack", r)
	s.rotate_paper(-90.0)
	s.finish_motion()
	var box := s._paper_bounds()
	var first := Vector2(box.end.x-.08,box.position.y)
	var before := s.faces.duplicate(true)
	result.wing_1 = _surface_fold(s,first,first+Vector2(0,.414),"M1.11 Wing 1",r)
	_check(not result.wing_1.is_empty() and result.wing_1.front() >= 14, "M1.11 crossed fuselage", r)
	for face in before:
		if face.layer < 14:
			_check(s.faces.has(face), "M1.11 bottom wing moved", r)
	_validate(s,"M1.11 Wing 1",r,A4_AREA)
	var second := s.mirrored(first)+Vector2(0,.003)
	s.flip_over()
	s.finish_motion()
	result.wing_2 = _surface_fold(s,second,second+Vector2(0,.408),"M1.12 Wing 2",r)
	_validate(s,"M1.12 Wing 2",r,A4_AREA)

static func _master_shoulders_and_brims(s: Sheet, r: Dictionary, result: Dictionary) -> void:
	s.reset_sheet("fire","a4")
	_check(s.commit_fold(Vector2(-.278,-.393),Vector2(0,-.115))
		and s.commit_fold(Vector2(.278,-.393),Vector2(0,-.115)), "M2 nose", r)
	for side: float in [-1.0,1.0]:
		var layers := _surface_fold(s,Vector2(side*.278,-.115),Vector2(0,.000151),"M2 shoulder",r)
		_check(layers.size() == 2 and layers[0] == 0 and (side > 0.0 or layers[1] == 1),
			"M2 slanted double edge split", r)
	_validate(s,"M2 narrow shoulders",r,A4_AREA)
	s.reset_sheet("water","square")
	_check(s.commit_fold(Vector2(0,-.39),Vector2(0,.39))
		and s.commit_fold(Vector2(-.39,0),Vector2(0,.25),1.0,false,Sheet.Grip.STACK)
		and s.commit_fold(Vector2(.39,0),Vector2(0,.25),1.0,false,Sheet.Grip.STACK)
		and s.faces.size() == 6, "M3 boat corners", r)
	var before := s.faces.duplicate(true)
	var start: Variant = s.grab(Vector2(0,.38))
	if start == null:
		r.failures.append("M3 missed brim")
		return
	result.front_brim = _surface_fold(s,start,Vector2(0,.25),"M3.1 front brim",r)
	_check(result.front_brim.has(1) and not result.front_brim.has(0), "M3.1 moved both brims", r)
	for face in before:
		if face.layer == 0:
			_check(s.faces.has(face), "M3.1 displaced back brim", r)
	_validate(s,"M3.1 front brim",r)
	s.flip_over()
	s.finish_motion()
	result.back_brim = _surface_fold(s,start,Vector2(0,.25),"M3.2 back brim",r)
	_validate(s,"M3.2 back brim",r)

static func _v2_p2_master_feel_and_sculpt(s: Sheet, r: Dictionary) -> void:
	var result := {}
	_master_glider(s,r,result)
	_master_shoulders_and_brims(s,r,result)

	s.reset_sheet("water","square")
	_check(s.commit_fold(Vector2(-.39,0),Vector2(.39,0)), "Sculpt half fold", r)
	var pick := s.sculpt_pick(Vector2(.3,0))
	if not pick.get("ok",false):
		r.failures.append("Missed folded wing in sculpt mode")
		return
	var wing: int = pick.fold_id
	var flat := s.snapshot()
	var legacy := flat.duplicate()
	legacy.erase("sculpt_angles")
	var key := Compiler.structure_id([flat])
	_check(key == Compiler.structure_id([legacy]), "Flat Codex cache key changed", r)
	s.set_sculpt_angle(wing,90.0,true)
	var upright := s.snapshot()
	var box := s.mesh_instance.mesh.get_aabb()
	result.upright_m = box.size.y
	_check(wing > 0 and s.has_sculpt() and box.size.y >= .25 and box.position.y >= -.005
		and mesh_corner(s,Vector2.ZERO).distance_to(Vector3(0,.39,-.39)) < .001,
		"90-degree wing did not stand on its hinge", r)
	_validate(s,"upright wing",r)
	_check_surface_joins(s,"upright wing",r)
	var stats := Analyzer.analyze([upright])
	var base := Analyzer.analyze([flat])
	_check(stats.sculpted_3d and stats.sculpt_angle_max == 90.0 and stats.aero > base.aero
		and stats.cavity > base.cavity, "Missing dihedral stats or bonus", r)
	_check(s.undo() and not s.has_sculpt() and s.mesh_instance.mesh.get_aabb().size.y < .01
		and s.redo() and s.sculpt_angles == upright.sculpt_angles, "Sculpt undo/redo", r)
	var raised_key := Compiler.structure_id([upright])
	s.set_sculpt_angle(wing,89.0)
	_check(key != raised_key and Compiler.structure_id([s.snapshot()]) == raised_key,
		"5-degree sculpt cache quantization", r)
	s.restore(legacy)
	_check(s.sculpt_angles.is_empty(), "Legacy snapshot retained stale sculpt", r)
	s.restore(upright)
	_check(s.sculpt_angles == upright.sculpt_angles and s.max_sculpt_angle() == 90.0
		and s.mesh_instance.mesh.get_aabb().is_equal_approx(box), "Restoring lifted mesh", r)

	# Folding a raised wing flattens the edit surface. Undo must still
	# recover the lifted pose, and redo must recover the winglet crease.
	_check(s.commit_fold(Vector2(.39,0),Vector2(.13,0)) and s.sculpt_angles.is_empty()
		and s.undo() and s.sculpt_angles == upright.sculpt_angles and s.redo(), "Fold over sculpt history", r)
	var child := s.sculpt_pick(Vector2(.2,0))
	if not child.get("ok",false) or child.fold_id == wing:
		r.failures.append("Winglet did not select newest hinge")
		return
	s.set_sculpt_angle(wing,75.0)
	s.set_sculpt_angle(child.fold_id,90.0)
	var hinge := s.sculpt_hinge(child)
	var shoulder := Vector2(.26,0).rotated(deg_to_rad(75.0))
	var tip := shoulder + Vector2(-.13,0).rotated(deg_to_rad(-15.0))
	result.nested_tip_error_mm = 1000.0*mesh_corner(s,Vector2.ZERO).distance_to(Vector3(tip.x,tip.y,-.39))
	_check(hinge.size() == 2 and Vector2(hinge[0].x,hinge[0].y).distance_to(shoulder) < .001
		and result.nested_tip_error_mm < 1.5 and s.mesh_instance.mesh.get_aabb().position.y >= -.005,
		"Winglet did not follow its raised parent", r)
	_validate(s,"nested sculpt",r)
	_check_surface_joins(s,"nested sculpt",r)
	_check(s.unfold_last(false) and s.sculpt_angles == {wing:75.0}, "Unfold removed parent angle", r)
	_check(s.unfold_last(false) and s.sculpt_angles.is_empty(), "Unfold retained orphan angle", r)
	_symmetric_sculpt(s,r)
	r.v2_p2 = result

static func _symmetric_sculpt(s: Sheet, r: Dictionary) -> void:
	# An opened centre crease is a stamp, not an active fold.
	s.reset_sheet("water","square")
	s.commit_fold(Vector2(-.39,0),Vector2(.39,0))
	s.unfold_last(false)
	var pick := s.sculpt_pick(Vector2(.2,0))
	if not pick.get("ok",false) or pick.fold_id != -1:
		r.failures.append("Permanent crease did not get a stable negative ID")
		return
	s.set_sculpt_angle(pick.fold_id,55.0)
	var expected := Vector2(.39,0).rotated(deg_to_rad(27.5))
	for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT]:
		var p := mesh_corner(s,corner)
		_check(Vector2(absf(p.x),p.y).distance_to(expected) < .001,
			"Opened crease lifted unevenly", r)
	_validate(s,"sculpted permanent crease",r)
	_check_surface_joins(s,"sculpted permanent crease",r)
	_check(s.cut_segment(Vector2(-.43,0),Vector2(-.27,0)) and s.sculpt_angles.is_empty()
		and s.undo() and s.sculpt_angles == {-1:55.0}, "Cut over permanent sculpt history", r)
	s.unfold(false)
	_check(s.sculpt_angles.is_empty(), "Full unfold retained permanent sculpt", r)
	s.reset_sheet("fire","square")
	_check(s.commit_fold(Vector2(-.39,0),Vector2(-.13,0),1.0,true), "Twin wing fold", r)
	var twin := s.sculpt_pick(Vector2(.2,0))
	if not twin.get("ok",false) or not twin.is_twin:
		r.failures.append("Mirror picked wrong hinge")
		return
	s.set_sculpt_angle(twin.fold_id,90.0)
	for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT]:
		_check(absf(mesh_corner(s,corner).y-.13) < .001, "One mirrored wing failed to lift", r)
	_validate(s,"twin wing sculpt",r)
	_check_surface_joins(s,"twin wing sculpt",r)

# Analytic fixtures stand apart from the freehand playtest. Reflecting the
# far corner leaves a known diagonal overhang, independent of camera or UI.
static func _v2_p3_exposed_tips(s: Sheet, r: Dictionary) -> void:
	var outer := Vector2.ONE * .39
	var pull := -Vector2.ONE.normalized()
	var stops := []
	for inset: float in [.015,.0045]:
		s.reset_sheet("fire","square")
		var tip := outer - Vector2.ONE*inset
		if not s.commit_fold(-outer,tip):
			r.failures.append("Overhang setup")
			return
		var cover := s.faces[s._nearest_face(s.faces,tip)] as Dictionary
		var old := cover.duplicate(true)
		var grab: Vector2 = s.grab(outer+pull*.002)
		s.hover(grab)
		var pinch := s._surface_pinch(grab,pull,.05)
		_check(grab.distance_to(outer)<TOLERANCE and s._hover_faces.has(pinch.seed)
				and s._hover_layer==0 and pinch.coupled_faces.size()==1
				and pinch.hinges.is_empty(), "Exposed corner grabbed a covered hinge",r)
		var reach := 2.0*outer.distance_to(tip)-.0008
		var goal := outer + pull*.10
		var stop := s.clamp_drag_target(grab,goal,false,Sheet.Grip.SURFACE)
		var magnet := s.snap(grab,stop-pull*.0003)
		var stack := s.clamp_drag_target(grab,goal,false,Sheet.Grip.STACK)
		_check(absf(grab.distance_to(stop)-reach)<TOLERANCE and magnet.locked
				and magnet.point.distance_to(stop)<.0001 and stack.distance_to(goal)<TOLERANCE,
				"Cover must stop only the surface pull and gently lock",r)
		stops.append(grab.distance_to(stop)*1000.0)
		var plan := s._plan(grab,stop,false)
		if plan.is_empty() or plan.moving.size()!=1 or not s.commit_fold(grab,stop):
			r.failures.append("Single exposed tongue could not settle")
			return
		var top: Dictionary = s.faces[s._nearest_face(s.faces,stop)]
		_check(top.layer>old.layer and s.faces.has(old) and top.fold_tags.has(2),
				"Lock moved the cover or slipped under it",r)
		_validate(s,"locked tongue",r)

	s.reset_sheet()
	_check(not s.commit_fold(outer,outer+pull*.012), "Free 12 mm jitter became a lock",r)
	_check(s.commit_fold(-outer,Vector2(.388,.388)) and
			s.grab(outer).distance_to(Vector2(.388,.388))<TOLERANCE,"Coincident upper lip missed",r)
	# Cross the visible rim by less than a millimetre. The hover cache
	# must re-evaluate which surface is on top even on a short move.
	s.hover(Vector2(.3878,.2))
	var high := s._hover_layer
	s.hover(Vector2(.3882,.2))
	_check(high==1 and s._hover_layer==0, "Hover cache retained adjacent layer",r)
	s.reset_sheet()
	_check(s.commit_fold(-outer,Vector2(.375,.375)), "Narrow lane setup",r)
	_check(s.grab(Vector2(.38,.15)).distance_to(Vector2(.39,.15))<TOLERANCE,
			"Upper rim stole an interior click across 5 mm",r)
	var side := s._surface_pinch(outer,Vector2.LEFT,.05)
	_check(is_inf(side.cover_stop), "Off-axis cover imposed a false stop",r)

	# Trim a free skirt to 20 mm under two separate 45-degree shoulders.
	# The two stationary halves share the pull line but neither may lift.
	s.reset_sheet()
	if not s.commit_fold(-outer,Vector2.ZERO) or not s.commit_fold(Vector2(.39,-.39),Vector2.ZERO) \
			or not s.cut_segment(Vector2(-.42,.02),Vector2(.42,.02),true):
		r.failures.append("Two-shoulder fixture")
		return
	var skirt := Vector2(0,.02)
	var press := s.clamp_drag_target(skirt,Vector2(0,-.075),false,Sheet.Grip.SURFACE)
	var plan := s._plan(skirt,press,false)
	var shoulders := []
	var ceiling := 0
	for panel in s.faces:
		if panel.layer > 0:
			shoulders.append(panel.duplicate(true))
			ceiling = maxi(ceiling,panel.layer)
	_check(shoulders.size()==2 and press.distance_to(Vector2(0,-.0192))<TOLERANCE
			and plan.get("moving",[]).size()==1 and s.commit_fold(skirt,press)
			and s.faces.back().layer>ceiling and s.faces.has(shoulders[0]) and s.faces.has(shoulders[1]),
			"Two stationary shoulders blocked or followed the 20 mm lock",r)
	_p3_sculpt_joints(s,r)
	r.v2_p3 = {"cover_stops_mm":stops,"surface_and_stack":true,"compound_hinges":true}

static func _p3_sculpt_joints(s: Sheet, r: Dictionary) -> void:
	s.reset_sheet("water","square")
	var seam := Vector2(.2,.00005)
	var end := Vector2(.9,0)
	_check(not s._uncut(Vector2.ZERO,Vector2.RIGHT,seam,end)
			and not s._uncut_spans(Vector2.ZERO,Vector2.RIGHT,seam,end,true).is_empty()
			and s._uncut_spans(Vector2.ZERO,Vector2.RIGHT,Vector2(.2,.02),Vector2(.9,-.02),true).is_empty(),
			"Tucked seam tolerance merged a crossing or dropped a parallel edge",r)
	s.cuts.append({"segments":[{"a":seam,"b":end}]})
	_check(s._uncut_spans(Vector2.ZERO,Vector2.RIGHT,seam,end,true).is_empty(),
			"Recovered hinge closed a cut",r)
	s.cuts.clear()
	var rim := Vector2(0,.39)
	if not s.commit_fold(-rim,rim) or not s.commit_fold(rim,Vector2(0,.26)):
		r.failures.append("Two-sided folded rim setup")
		return
	s.flip_over()
	s.finish_motion()
	if not s.commit_fold(rim,Vector2(0,.26)):
		r.failures.append("Rear folded rim setup")
		return
	s.set_sculpt_angle(2,90.)
	s.set_sculpt_angle(3,90.)
	var box := s.mesh_instance.mesh.get_aabb()
	_check(box.size.z>.12 and box.size.y>.31 and box.position.y>-.002,
			"Opposite free leaves opened through one another",r)
	s.flatten_sculpt()
	s.set_sculpt_angle(1,60.)
	box = s.mesh_instance.mesh.get_aabb()
	_check(box.size.y>.27 and box.size.z>.30 and box.position.y>-.002,
			"Balanced folded rims did not support roof",r)
	# Simulate a tuck whose only remaining anchor is on another, already
	# rotated panel. It must not inherit a second, unrelated turn.
	var info := s._sculpt_info(3).duplicate(true)
	var offset: Dictionary = s._fold_steps.back().duplicate()
	offset.a += Vector2.DOWN*.0003
	offset.b += Vector2.DOWN*.0003
	_check(not s._fold_hinge(offset,false).is_empty(), "Lost the surviving parallel uncut joint",r)
	var moving: Array = info.get("moving",[])
	if moving.is_empty():
		r.failures.append("Missing surviving rim")
		return
	var fragment := -1
	for i in s.faces.size():
		if not moving.has(i) and not info.anchors.values().has(i) and not s._sculpt_patches[i].pose.basis.is_equal_approx(
				s._sculpt_patches[moving[0]].pose.basis):
			fragment = i
			break
	if fragment < 0:
		r.failures.append("Missing disjoint panel fixture")
		return
	var before: Transform3D = s._sculpt_patches[fragment].pose
	moving.append(fragment)
	s._pose_flap(info,.5)
	_check(before.is_equal_approx(s._sculpt_patches[fragment].pose),
			"Unanchored sliver left its posed parent",r)

static func _area(points: PackedVector2Array) -> float:
	var twice := 0.0
	for i in range(1, points.size() - 1):
		twice += (points[i] - points[0]).cross(points[i + 1] - points[0])
	return twice * .5

static func _validate(s: Sheet, label: String, r: Dictionary,
		stock_area := SQUARE_AREA, remaining_uv := 1.0) -> void:
	var area := 0.0
	var uv_area := 0.0
	var layers := {}
	for f in s.faces:
		var v: PackedVector2Array = f.verts
		var uv: PackedVector2Array = f.uvs
		if v.size() < 3 or v.size() != uv.size():
			r.failures.append(label + " bad vertex count")
			continue
		var a := _area(v)
		var b := _area(uv)
		area += absf(a)
		uv_area += absf(b)
		_check(absf(a) >= 0.999e-6 and (a * b < 0.0) == f.flipped, label + " sliver or winding", r)
		_check(absf(absf(a) - absf(b) * stock_area) < TOLERANCE, label + " facet distortion", r)
		for i in v.size():
			_check(v[i].is_finite() and uv[i].is_finite() and v[i].distance_to(v[i - 1]) >= .000099, label + " invalid vertex", r)
			_check(uv[i].x >= -TOLERANCE and uv[i].y >= -TOLERANCE and uv[i].x <= 1.0 + TOLERANCE and uv[i].y <= 1.0 + TOLERANCE, label + " UV out of range", r)
		_check(f.layer is int and f.layer >= 0, label + " invalid layer", r)
		if not layers.has(f.layer):
			layers[f.layer] = []
		for prior in layers[f.layer]:
			for overlap in Geometry2D.intersect_polygons(prior, v):
				_check(absf(_area(overlap)) < 1e-6, label + " coplanar overlap", r)
		layers[f.layer].append(v)
	var error := absf(area - stock_area * remaining_uv)
	r.max_area_error_m2 = maxf(r.max_area_error_m2, error)
	_check(error < TOLERANCE and absf(uv_area - remaining_uv) < TOLERANCE, label + " stock area changed", r)
	_mesh(s, label, r, remaining_uv)

static func _mesh(s: Sheet, label: String, r: Dictionary, remaining_uv := 1.0) -> void:
	var mesh := s.mesh_instance.mesh
	if not mesh or mesh.get_surface_count() == 0:
		r.failures.append(label + " missing mesh")
		return
	r.meshes += 1
	var coverage := 0.0
	for surface in mesh.get_surface_count():
		var data := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var uvs: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
		var masks: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
		r.vertices += vertices.size()
		_check(not indices.is_empty() and indices.size() % 3 == 0, label + " malformed triangle buffer", r)
		for vertex in vertices:
			if not vertex.is_finite():
				r.nonfinite_vertices += 1
				_check(false, label + " nonfinite vertex", r)
		for i in range(0, indices.size() - 2, 3):
			var a := indices[i]
			var b := indices[i + 1]
			var c := indices[i + 2]
			r.triangles += 1
			if mini(a,mini(b,c)) < 0 or maxi(a,maxi(b,c)) >= vertices.size():
				r.invalid_indices += 1
				_check(false, label + " invalid index", r)
				continue
			# Each retained UV patch appears once, regardless of its shape
			# in XZ. Exclude the thickness walls and slit lips.
			if masks[a].y == 0.0:
				coverage += .5 * absf((uvs[b] - uvs[a]).cross(uvs[c] - uvs[a]))
			var cross := (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a])
			if not cross.is_finite() or cross.length_squared() <= 1e-20:
				r.degenerate_triangles += 1
				_check(false, label + " degenerate triangle", r)
	_check(absf(coverage - remaining_uv) < TOLERANCE, label + " missing or repeated UV area", r)
