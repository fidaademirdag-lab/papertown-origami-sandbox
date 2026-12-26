class_name OrigamiAnalyzer
extends RefCounted
## Geometry-only workshop appraisal. No template IDs, input flags or saved scores.
## The desk and living actor share these measurements.

const Sheet := preload("res://scripts/origami_bench/paper_sheet.gd")
const SIDE := 0.78
# Gameplay measures depth in plies. Keep the original appraisal scale for
# upright silhouettes and cavities, independently of the visible compression.
const PLIES_PER_SIDE := 390.0
const REFERENCE_PLY := SIDE / PLIES_PER_SIDE
const REFERENCE_RIM := 0.00135
const ROWS := 144
const EPS := 0.000001
const TIER_NAMES := {"quirky": "稚拙活物", "clean": "实用良品", "artisan": "金线名物"}


static func reference_bounds(box: AABB, faces: Array) -> AABB:
	# Recenter tilted parts in the same units as the scoring projection.
	# Only the lower rim and the upper surface change. Preserve cut lips.
	var top := 0
	for face in faces:
		top = maxi(top, face.layer)
	var upper := box.end
	var lip := snappedf(upper.y - Sheet.layer_height(top), EPS)
	upper.y = top * REFERENCE_PLY
	upper.y += lip
	box.position.y = -REFERENCE_RIM if box.position.y < -EPS else 0.0
	box.size.y = upper.y - box.position.y
	return box


static func analyze(states: Array, assembly: bool = false) -> Dictionary:
	var polygons: Array[PackedVector2Array] = []
	var bounds := Rect2()
	var mix := {"fire": 0.0, "wood": 0.0, "sound": 0.0}
	var area := 0.0
	var projected := 0.0
	var min_height := INF
	var max_height := -INF
	var min_layer := INF
	var max_layer := -INF
	var upright := 0.0
	var folds := 0
	var cuts := 0
	var parts := 0
	var pleats := 0
	var crosswise := 0.0
	var sweep := 0.0
	var diagonal_folds := 0
	var side_folds := 0
	var quality := 0.0
	var cut_length := 0.0
	var crease_length := 0.0
	var stock_perimeter := 0.0
	var trimmed := false
	var primary_yaw := 0.0
	var max_angle := 0.0
	var dihedral := 0.0
	if assembly and not states.is_empty():
		var root_pose: Transform3D = states[0].get("transform", Transform3D.IDENTITY)
		primary_yaw = atan2(-root_pose.basis.x.z, root_pose.basis.x.x)
	var local_frame := Basis(Vector3.UP, -primary_yaw)
	var mass_moment := Vector2.ZERO

	for part: Dictionary in states:
		var pose: Transform3D = part.get("transform", Transform3D.IDENTITY)
		var reference := assembly and part.has("reference_pose")
		if reference:
			pose = part.reference_pose
		var normal := pose.basis.z.cross(pose.basis.x)
		var scale_area := normal.length()
		if scale_area < EPS:
			continue
		var paper_area := 0.0
		for face: Dictionary in part.get("faces", []):
			var flat: PackedVector2Array = face.verts
			var local_area := _area(flat)
			if local_area < EPS:
				continue
			paper_area += local_area * scale_area
			var outline := PackedVector2Array()
			var layer_y: float = face.layer * REFERENCE_PLY if reference else Sheet.layer_height(face.layer)
			min_layer = minf(min_layer, face.layer)
			max_layer = maxf(max_layer, face.layer)
			for p: Vector2 in flat:
				var world := local_frame * (pose * Vector3(p.x, layer_y, p.y))
				min_height = minf(min_height, world.y)
				max_height = maxf(max_height, world.y)
				# An upright panel has zero plan area. Use the desk sightline
				# (cot 64°) for assemblies so such parts retain their silhouette.
				var q := Vector2(world.x, world.z - world.y * 0.48773 if assembly else world.z)
				if polygons.is_empty() and outline.is_empty():
					bounds.position = q
				bounds = bounds.expand(q)
				outline.append(q)
			projected += _area(outline)
			for i in range(1,outline.size()-1):
				var triangle := absf((outline[i]-outline[0]).cross(outline[i+1]-outline[0]))*0.5
				mass_moment += (outline[0]+outline[i]+outline[i+1])*(triangle/3.0)
			polygons.append(outline)
		if paper_area < EPS:
			continue
		parts += 1
		area += paper_area
		var lifts: Dictionary = part.get("sculpt_angles", {})
		for value in lifts.values():
			var angle := clampf(float(value), 0.0, 165.0)
			max_angle = maxf(max_angle, angle)
			# Several winglets on the same sheet don't multiply the lift.
			if angle >= 25.0 and angle <= 135.0:
				dihedral = maxf(dihedral, sin(deg_to_rad(angle)))
		var sheet_size := Sheet.stock_extents(part.get("paper_shape","square")) * 2.0
		stock_perimeter += 2.0 * (sheet_size.x + sheet_size.y)
		var kind := Sheet.normalize_paper_type(str(part.get("paper_type", "fire")))
		mix[kind] = float(mix.get(kind, 0.0)) + paper_area
		upright = maxf(upright, 1.0 - absf(normal.y / scale_area))

		# UV lengths count a cut through multiple layers once per pierced ply.
		for cut: Dictionary in part.get("cuts", []):
			# Tiny slivers merged during folding are still ordinary stock.
			# Only an actual detached offcut changes the integration method.
			trimmed = trimmed or cut.get("trimmed",false)
			cuts += 1
			for segment: Dictionary in cut.get("segments", [cut]):
				var uv_a: Vector2 = segment.a
				cut_length += ((uv_a - Vector2(segment.b)) * sheet_size).length()
		var previous: Array[Dictionary] = []
		for crease: Dictionary in part.get("folds", []):
			folds += 1
			quality += clampf(crease.quality, 0.0, 1.0)
			var a: Vector2 = crease.a
			var b: Vector2 = crease.b
			var axis := (b - a).normalized()
			if maxf(absf(axis.x),absf(axis.y))<=.96:
				diagonal_folds += 1
			elif absf(axis.y) > 0.96:
				# PaperSheet records both mirrored side creases as one gesture.
				side_folds += 2 if crease.get("mirror", false) else 1
			var center := (a + b) * 0.5
			crosswise += absf(axis.x)
			sweep += absf(2.0 * axis.x * axis.y)
			crease_length += a.distance_to(b)
			# Neighbouring parallel hinges with a nonzero offset make a pleat.
			for other: Dictionary in previous:
				var gap := absf(axis.cross(center - Vector2(other.center)))
				if absf(axis.dot(other.axis)) > 0.966 and gap > 0.009 and gap < 0.24:
					pleats += 1
					break
			previous.append({"axis": axis, "center": center})

	for kind: String in mix:
		mix[kind] /= maxf(area, EPS)
	var posed: bool = assembly or parts>1 or (not states.is_empty() and states[0].has("transform"))
	var profile := _silhouette(polygons, bounds, ROWS, not posed, trimmed)
	var surface := profile.x
	var symmetry := profile.y
	# A free sheet still launches along its own -Z nose. A diagonal mirror
	# can match the outline while leaving wildly different port/starboard
	# wings. Keep both readings so this does not erase aerodynamic drift.
	var outline_symmetry := symmetry
	if polygons.size() > 1 and symmetry < 0.9999:
		outline_symmetry = _best_axis(polygons, symmetry if posed else _silhouette(polygons,bounds).y)
		if posed:
			symmetry = outline_symmetry
	var precision := quality / maxi(folds, 1)
	var layers := maxf(1.0, projected / maxf(surface, EPS))
	var coverage := clampf(surface / maxf(bounds.get_area(), EPS), 0.0, 1.0)
	var stack := 1.0 - 1.0 / layers
	var height := clampf((max_height - min_height) / SIDE, 0.0, 1.0) if parts else 0.0
	if parts and not posed:
		height = clampf((max_layer - min_layer) / PLIES_PER_SIDE, 0.0, 1.0)
	# Normalize against each sheet's original stock. Trimming a corner
	# should not increase every previous crease or cut on the remaining ply.
	var crease_density := minf(crease_length / maxf(stock_perimeter, EPS), 1.0)
	var slit := minf(cut_length / maxf(stock_perimeter * 0.25, EPS), 1.0)
	var wing := sweep / maxi(folds, 1)
	var transverse := crosswise / maxi(folds, 1)
	var flex := minf(pleats / 2.0, 1.0)
	var wood_share := float(mix.wood)
	var sound_share := float(mix.sound)
	var fire_share := float(mix.fire)
	var rigidity: float = 0.22 * fire_share + 0.50 * wood_share + 0.18 * sound_share
	rigidity += 0.49 * stack + 0.22 * crease_density - 0.13 * slit
	var aero := (0.24 + 0.3 * wing + 0.35 * (1.0 - coverage) + 0.16 * crease_density)
	aero *= (0.45 + 0.65 * symmetry) * (1.0 - 0.18 * wood_share - 0.18 * slit)
	var spring := 0.11 * slit + 0.24 * stack + 0.13 * transverse + 0.47 * flex
	var cavity := 0.57 * stack * coverage + 0.21 * (1.0 - coverage) + 0.7 * height
	var resonance := (0.18 + 0.36 * cavity + 0.26 * spring + 0.24 * crease_density) * (0.55 + 0.45 * sound_share)
	aero += 0.08 * dihedral
	cavity += 0.06 * dihedral
	resonance += 0.08 * dihedral
	if not parts:
		aero = 0.0
		cavity = 0.0
		resonance = 0.0
	var tier := "quirky"
	if folds >= 6 and precision >= 0.85 and symmetry >= 0.82:
		tier = "artisan"
	elif folds >= 1 and precision >= 0.54 and symmetry >= 0.47:
		tier = "clean"
	var stats := {
		"fold_count": folds, "cut_count": cuts, "part_count": parts,
		"sculpted_3d": max_angle >= 8.0, "sculpt_angle_max": max_angle,
		"aero": clampf(aero, 0.0, 1.0), "spring": clampf(spring, 0.0, 1.0),
		"cavity": clampf(cavity, 0.0, 1.0), "rigidity": clampf(rigidity, 0.0, 1.0),
		"resonance": clampf(resonance, 0.0, 1.0),
		"symmetry": symmetry, "precision": precision, "material_mix": mix,
		"craft_tier": tier, "tier_name": "待折原纸" if folds==0 and cuts==0 and parts<=1 and max_angle<8.0 else TIER_NAMES[tier],
		"balance": clampf((mass_moment.x/maxf(projected, EPS)-profile.z)/maxf(bounds.size.x,EPS)*2.,-1.,1.),
		"primary_yaw":primary_yaw,
		"outline_symmetry":outline_symmetry,
		"silhouette_area": surface, "average_layers": layers, "projected_bounds": bounds,
	}
	var aspect := bounds.size.x / maxf(bounds.size.y, EPS)
	if stats.sculpted_3d and not posed and is_dart(stats, diagonal_folds, aspect):
		stats.sculpted_dart = true
		# The player often turns a dart sideways to fold its wings. The
		# tapered end opposite the centre of mass should lead in flight.
		var aft := mass_moment / maxf(projected, EPS) - bounds.get_center()
		if aspect >= 2.0:
			stats.primary_yaw = PI * 0.5 if aft.x >= 0.0 else -PI * 0.5
		elif aft.y < 0.0:
			stats.primary_yaw = PI
	stats.predicted_form = _describe(stats, upright, pleats, wing, diagonal_folds, side_folds, aspect)
	return stats


static func is_butterfly(s: Dictionary) -> bool:
	return s.get("sculpted_3d", false) and s.part_count == 1 and s.fold_count == 0 \
		and s.cut_count > 0 and s.symmetry >= 0.65


static func has_dragon_wings(s: Dictionary, diagonal_folds: int) -> bool:
	return s.part_count == 2 and s.fold_count >= 3 and s.aero >= 0.48 and diagonal_folds >= 2 \
		and float(s.material_mix.get("fire", 0.0)) > 0.08 and float(s.material_mix.get("wood", 0.0)) > 0.08


static func is_dart(s: Dictionary, diagonal_folds: int, aspect: float) -> bool:
	return s.part_count == 1 and s.cut_count == 0 and s.fold_count >= 3 and diagonal_folds >= 2 \
		and (aspect >= 2.0 or aspect <= 0.5)


static func _describe(s: Dictionary, upright: float, pleats: int, wing: float,
		diagonal_folds: int, side_folds: int, aspect: float) -> String:
	if s.part_count == 0:
		return "静候部件"
	var mix: Dictionary = s.material_mix
	if s.part_count > 1:
		if has_dragon_wings(s, diagonal_folds):
			return "炽翼火龙"
		if upright > 0.72 or s.cut_count >= 2:
			return "轻木行偶"
		if mix.fire > 0.45 and mix.wood < 0.15:
			return "炽焰破藤矢"
		if mix.wood > 0.25 and mix.fire > 0.20:
			return "夜航灯舟"
		return "浮溪木舟" if s.cavity > 0.4 else "拼羽纸鸢"
	if s.fold_count == 0:
		if is_butterfly(s):
			return "折剪声蝶" if mix.sound >= 0.4 else "折剪纸蝶"
		if s.sculpted_3d and not s.cut_count:
			return "立体折页"
		return "剪花纸页" if s.cut_count else "未折原纸"
	if is_dart(s, diagonal_folds, aspect):
		if mix.wood >= 0.5:
			return "乘风木鸢"
		if mix.sound >= 0.5:
			return "传声纸雀"
		return "破藤火燕"
	if s.symmetry < 0.65:
		return "偏翼纸雀"
	if s.cut_count and pleats >= 1:
		return "双褶声蛙" if mix.sound >= 0.4 else "双褶纸蛙"
	if s.cut_count:
		return "旋风纸蜻蜓"
	if (side_folds >= 2 and diagonal_folds >= 2 and aspect < 0.92 and s.spring < 0.28) or (s.cavity > 0.38 and s.aero < 0.55):
		return "暖月灯笼" if mix.fire >= 0.4 else ("扩音纸铃" if mix.sound >= 0.4 else "浮溪木舟")
	if wing > 0.24:
		if mix.sound >= 0.45:
			return "传声纸雀"
		if mix.wood >= 0.45:
			return "乘风木鸢"
		return "极羽火燕" if s.craft_tier == "artisan" else "破藤火燕"
	if s.spring > 0.63:
		return "双褶声蛙" if mix.sound >= 0.4 else "弹跳纸蛙"
	if s.cavity > 0.32:
		if mix.wood >= 0.45:
			return "浮溪木舟"
		return "暖月灯笼" if mix.fire >= 0.45 else "回响纸铃"
	return "初折纸翼"


static func _area(poly: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, poly.size() - 1):
		total += (poly[i] - poly[0]).cross(poly[i + 1] - poly[0])
	return absf(total) * 0.5


static func _rotated_score(polys: Array[PackedVector2Array], angle: float, count: int) -> float:
	var rotation := Transform2D(angle,Vector2.ZERO)
	var rotated: Array[PackedVector2Array] = []
	var box := Rect2(rotation * polys[0][0],Vector2.ZERO)
	for poly in polys:
		var points := rotation * poly
		for p in points:
			box = box.expand(p)
		rotated.append(points)
	return _silhouette(rotated, box, count).y

static func _best_axis(polys: Array[PackedVector2Array], baseline: float) -> float:
	# The assembly is already in its primary part's frame. Use cheaper
	# quadrature for the angular search, then re-integrate the winner.
	var angle := 0.0
	var score := baseline
	var stride := PI/12.0
	for i in range(1,12):
		var candidate := _rotated_score(polys,stride*i,48)
		if candidate > score:
			score = candidate
			angle = stride*i
	for pass_index in 3:
		stride /= 3.0
		var previous := angle
		for offset in [-2,-1,1,2]:
			var trial: float = previous+stride*offset
			var candidate := _rotated_score(polys,trial,72)
			if candidate > score:
				score = candidate
				angle = trial
	return maxf(baseline, _rotated_score(polys,angle,ROWS))

## On trimmed paper, a fixed grid can miss a small notch entirely. Split the
## projection at every vertex and every edge crossing, including crossings
## with the reflected outline. Within a strip all span ends are linear in y.
## Two Gauss samples integrate both area and first moment exactly.
static func _trim_rows(polys: Array[PackedVector2Array], twice_center: float,
		samples: PackedFloat64Array, weights: PackedFloat64Array) -> void:
	var events := PackedFloat64Array()
	var starts := PackedVector2Array()
	var ends := PackedVector2Array()
	for poly in polys:
		for i in poly.size():
			var a := poly[i - 1]
			var b := poly[i]
			events.append(b.y)
			if a.y == b.y:
				continue
			starts.append(a)
			ends.append(b)
			var ma := Vector2(twice_center - a.x, a.y)
			var mb := Vector2(twice_center - b.x, b.y)
			for j in starts.size():
				var c := starts[j]
				var d := ends[j]
				if minf(a.y, b.y) >= maxf(c.y, d.y) or minf(c.y, d.y) >= maxf(a.y, b.y):
					continue
				var crossing: Variant = Geometry2D.segment_intersects_segment(a, b, c, d)
				if crossing != null:
					events.append(crossing.y)
				crossing = Geometry2D.segment_intersects_segment(ma, mb, c, d)
				if crossing != null:
					events.append(crossing.y)
	events.sort()
	for i in range(1, events.size()):
		var half := 0.5 * (events[i] - events[i - 1])
		if half <= 0.0:
			continue
		var mid := events[i - 1] + half
		var offset := half / sqrt(3.0)
		samples.append(mid - offset)
		samples.append(mid + offset)
		weights.append(half)
		weights.append(half)

## Integrate horizontal spans of convex faces.
## Unlike counting facet area, the union does not count any occluded ply twice.
## Return (union area, mirror IoU, union centroid x).
static func _silhouette(polys: Array[PackedVector2Array], bounds: Rect2, count := ROWS,
		along_nose := false, trimmed := false) -> Vector3:
	if bounds.size.x < EPS or bounds.size.y < EPS:
		return Vector3.ZERO
	var samples := PackedFloat64Array()
	var weights := PackedFloat64Array()
	var step := bounds.size.y / count
	var first := bounds.position.y + 0.5 * step
	if trimmed:
		_trim_rows(polys, 2.0 * bounds.get_center().x, samples, weights)
		count = samples.size()
		step = 1.0
	var rows: Array[Array] = []
	for i in count:
		rows.append([])
	for poly in polys:
		var low := INF
		var high := -INF
		for p in poly:
			low = minf(low, p.y)
			high = maxf(high, p.y)
		var begin := samples.bsearch(low) if trimmed else clampi(ceili((low - first) / step), 0, count)
		var end := samples.bsearch(high) if trimmed else clampi(ceili((high - first) / step), 0, count)
		for row in range(begin, end):
			var y := samples[row] if trimmed else first + row * step
			var left := INF
			var right := -INF
			var p := poly[-1]
			for q in poly:
				# Half-open intersections count a vertex on the scanline only once.
				if (p.y <= y) != (q.y <= y):
					var x := p.x + (q.x - p.x) * (y - p.y) / (q.y - p.y)
					left = minf(left, x)
					right = maxf(right, x)
				p = q
			if right > left:
				rows[row].append(Vector2(left, right))
	var width := 0.0
	var shared := 0.0
	var first_moment := 0.0
	var merged: Array[PackedVector2Array] = []
	for row in rows:
		var weight := weights[merged.size()] if trimmed else 1.0
		row.sort()
		var spans := PackedVector2Array()
		for span: Vector2 in row:
			if spans.is_empty() or span.x > spans[-1].y + EPS:
				spans.append(span)
			elif span.y > spans[-1].y:
				spans[-1] = Vector2(spans[-1].x, span.y)
		for span in spans:
			width += (span.y - span.x) * weight
			first_moment += (span.y - span.x) * (span.y + span.x) * weight
		merged.append(spans)
	var centroid := 0.5 * first_moment / maxf(width, EPS)
	var twice_center := 2.0 * (bounds.get_center().x if along_nose else centroid)
	for row in merged.size():
		var spans := merged[row]
		var weight := weights[row] if trimmed else 1.0
		# The reflected spans are sorted in reverse order. A two-pointer
		# intersection keeps disconnected pieces and openings intact.
		var i := 0
		var j := spans.size() - 1
		while i < spans.size() and j >= 0:
			var left := maxf(spans[i].x, twice_center - spans[j].y)
			var mirrored_end := twice_center - spans[j].x
			var right := minf(spans[i].y, mirrored_end)
			shared += maxf(0.0, right - left) * weight
			if spans[i].y <= mirrored_end:
				i += 1
			else:
				j -= 1
	var union_width := 2.0 * width - shared
	return Vector3(width * step, clampf(shared / maxf(union_width, EPS), 0.0, 1.0), centroid)
