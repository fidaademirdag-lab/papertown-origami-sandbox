extends Node3D
## Physical 1:1 object conservation between the 5-slot left tray and the work mat.
## A folded paper exists in EXACTLY ONE place at a time:
##   - `in_tray == true`  -> miniature visible in its assigned tray slot (`0..4`), NOT on the mat.
##   - `in_tray == false` -> full-size mesh visible on the mat (in Assemble mode), tray slot is EMPTY.
const Sheet := preload("res://scripts/origami_bench/paper_sheet.gd")
const Guides := preload("res://scripts/origami_bench/origami_guides.gd")
const Analyzer := preload("res://scripts/origami_bench/origami_analyzer.gd")
const BASE := 0.006
const TILTS := [0, 28, 55, 90]
const LIMIT := 5
const LATCH := 0.047

var parts: Array = []
var selected := -1
var on_mat := false
var locked := false
var contact := Vector3.ZERO
var dragging := false
var pick_y := 0.0
var hover_tray_slot := -1
var _grab_delta := Vector2.ZERO
var _past: Array = []
var _future: Array = []
var _drag_y := 0.0
var _auto_layout := true


func slot_at(desk_pt: Vector2) -> int:
	if absf(desk_pt.x + 0.835) < 0.185 and -0.265 <= desk_pt.y and desk_pt.y < 0.525:
		return clampi(floori((desk_pt.y + 0.245) / 0.15), 0, LIMIT - 1)
	return -1


func part_in_slot(slot_idx: int) -> int:
	for i in parts.size():
		if bool(parts[i].in_tray) and int(parts[i].slot) == slot_idx:
			return i
	return -1


func first_free_slot() -> int:
	for s in LIMIT:
		if part_in_slot(s) < 0:
			return s
	return -1


func tray_count() -> int:
	var n := 0
	for p in parts:
		if bool(p.in_tray):
			n += 1
	return n


func mat_parts() -> Array:
	var res := []
	for p in parts:
		if not bool(p.in_tray):
			res.append(p)
	return res


func mat_count() -> int:
	return mat_parts().size()


func slot_occupancy() -> Array[bool]:
	var occ: Array[bool] = [false, false, false, false, false]
	for p in parts:
		if bool(p.in_tray):
			var s := int(p.slot)
			if s >= 0 and s < LIMIT:
				occ[s] = true
	return occ


func _capture() -> Dictionary:
	var records := []
	for p in parts:
		records.append({
			"state": p.state, "position": p.position, "yaw": p.yaw, "tilt": p.tilt,
			"scale": p.scale, "seat_offset": p.seat_offset,
			"in_tray": p.in_tray, "slot": p.slot,
		})
	return {"records": records, "selected": selected, "auto": _auto_layout}


func remember() -> void:
	_past.append(_capture())
	_future.clear()
	if _past.size() > 24:
		_past.pop_front()


func history(redo: bool) -> bool:
	var src: Array = _future if redo else _past
	var dst: Array = _past if redo else _future
	if src.is_empty():
		return false
	dst.append(_capture())
	restore_work(src.pop_back())
	return true


func snapshot() -> Dictionary:
	return _capture()


func restore_work(saved: Dictionary) -> void:
	clear()
	for r in saved.records:
		_add(r.state, r)
	selected = saved.selected
	_auto_layout = saved.auto


func clear() -> void:
	for p in parts:
		p.node.queue_free()
		p.mini.queue_free()
	parts.clear()
	selected = -1
	dragging = false
	locked = false
	hover_tray_slot = -1
	_auto_layout = true


func _add(state: Dictionary, pose: Dictionary) -> void:
	var sheet := Sheet.new()
	add_child(sheet)
	sheet.restore(state)
	sheet.name = "FoldedPart" + str(parts.size() + 1)
	var mesh := sheet.mesh_instance.mesh
	var mini := MeshInstance3D.new()
	mini.mesh = mesh
	mini.material_override = sheet.mat.duplicate()
	mini.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(mini)
	var local := mesh.get_aabb()
	var in_tray: bool = bool(pose.get("in_tray", false))
	var slot_idx: int = int(pose.get("slot", -1))
	var p := {
		"node": sheet, "state": state, "mini": mini, "bounds": local,
		"stats": Analyzer.analyze([state]),
		"reference_bounds": Analyzer.reference_bounds(local, state.faces),
		"seat_offset": float(pose.get("seat_offset", 0.0)),
		"position": pose.position, "yaw": float(pose.yaw),
		"tilt": int(pose.tilt), "scale": float(pose.scale),
		"in_tray": in_tray, "slot": slot_idx,
	}
	parts.append(p)
	if not in_tray:
		selected = parts.size() - 1
	_layout(parts.size() - 1)


func store(state: Dictionary) -> bool:
	return store_in_slot(state, -1) >= 0


func store_in_slot(state: Dictionary, preferred_slot := -1) -> int:
	var slot_idx := preferred_slot
	if slot_idx < 0 or slot_idx >= LIMIT or part_in_slot(slot_idx) >= 0:
		slot_idx = first_free_slot()
	if slot_idx < 0:
		return -1
	remember()
	_add(state, {
		"position": Vector3(0.0, 0.0, 0.06), "yaw": 0.0, "tilt": 0, "scale": 1.0,
		"in_tray": true, "slot": slot_idx,
	})
	return slot_idx


func take_out_for_folding(slot_idx: int) -> Dictionary:
	var idx := part_in_slot(slot_idx)
	if idx < 0:
		return {}
	remember()
	var rec: Dictionary = parts.pop_at(idx)
	var saved_state: Dictionary = rec.state.duplicate(true)
	rec.node.queue_free()
	rec.mini.queue_free()
	if selected == idx:
		selected = _first_mat_index()
	elif selected > idx:
		selected -= 1
	locked = false
	dragging = false
	for i in parts.size():
		_layout(i)
	return saved_state


func move_slot_to_mat(slot_idx: int, drop_pos := Vector3(0.0, 0.0, 0.06)) -> int:
	var idx := part_in_slot(slot_idx)
	if idx < 0:
		return -1
	remember()
	var rec: Dictionary = parts[idx]
	rec.in_tray = false
	rec.slot = -1
	rec.position = drop_pos
	rec.yaw = 0.0
	rec.tilt = 0
	rec.scale = 1.0
	selected = idx
	locked = false
	if _auto_layout:
		_spread_mat()
	else:
		_layout(idx)
	return idx


func move_part_to_tray(part_idx: int, preferred_slot := -1) -> int:
	if part_idx < 0 or part_idx >= parts.size():
		return -1
	var rec: Dictionary = parts[part_idx]
	if bool(rec.in_tray):
		return int(rec.slot)
	var slot_idx := preferred_slot
	if slot_idx < 0 or slot_idx >= LIMIT or part_in_slot(slot_idx) >= 0:
		slot_idx = first_free_slot()
	if slot_idx < 0:
		return -1
	remember()
	rec.in_tray = true
	rec.slot = slot_idx
	locked = false
	dragging = false
	hover_tray_slot = -1
	_layout(part_idx)
	if selected == part_idx:
		selected = _first_mat_index()
	return slot_idx


func _first_mat_index() -> int:
	for i in range(parts.size() - 1, -1, -1):
		if not bool(parts[i].in_tray):
			return i
	return -1


func _spread_mat() -> void:
	var mat_ids: Array[int] = []
	for i in parts.size():
		if not bool(parts[i].in_tray):
			mat_ids.append(i)
	for k in mat_ids.size():
		var i := mat_ids[k]
		var part: Dictionary = parts[i]
		part.seat_offset = 0.0
		if mat_ids.size() == 1:
			part.position = Vector3(0.0, 0.0, 0.06)
			part.scale = 1.0
		else:
			var across := 2 if mat_ids.size() < 5 else 3
			var rows := ceili(mat_ids.size() / float(across))
			var col := k % across
			var row := floori(float(k) / across)
			var width := 1.08 / across
			part.position = Vector3((col - 0.5 * (across - 1)) * width, 0.0, 0.065 + (row - 0.5 * (rows - 1)) * 0.453)
			var extent: Vector3 = part.bounds.size
			part.scale = clampf(minf((width - 0.022) / maxf(extent.x, 0.001), 0.432 / maxf(extent.z, 0.001)), 0.60, 1.0)
		_layout(i)


func _part_pose(i: int, reference: bool) -> Transform3D:
	var rec: Dictionary = parts[i]
	var box: AABB = rec.reference_bounds if reference else rec.bounds
	var s: float = rec.scale
	var orient := Basis(Vector3.UP, deg_to_rad(rec.yaw)) * Basis(Vector3.RIGHT, deg_to_rad(rec.tilt))
	var basis3 := orient.scaled(Vector3.ONE * s)
	var center := box.get_center()
	var centered := Transform3D(basis3, -(basis3 * center))
	var world: AABB = centered * box
	var pivot: Vector3 = rec.position
	if reference:
		pivot.y += rec.seat_offset
	pivot.y += BASE - world.position.y + 0.00028 * i
	centered.origin += pivot
	return centered


func _layout(i: int) -> void:
	var rec: Dictionary = parts[i]
	var box: AABB = rec.bounds
	var center := box.get_center()
	var centered := _part_pose(i, false)
	rec.node.transform = centered
	rec.reference_pose = _part_pose(i, true)
	rec.world_bounds = centered * box
	# Enforce strict physical conservation: EITHER on the mat OR in its tray slot — NEVER both!
	var in_tray: bool = bool(rec.in_tray)
	rec.node.visible = (not in_tray) and on_mat
	rec.mini.visible = in_tray
	if in_tray:
		var slot_idx := clampi(int(rec.slot), 0, LIMIT - 1)
		var ms := minf(0.209 / maxf(box.size.x, 0.001), 0.114 / maxf(box.size.z, 0.001))
		ms = minf(ms, 0.48)
		var mini_pos := Vector3(-0.827, 0.0245, -0.17 + slot_idx * 0.15)
		rec.mini.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * ms),
			mini_pos - Vector3(center.x, box.position.y, center.z) * ms)


func set_active(active: bool) -> void:
	on_mat = active
	locked = false
	dragging = false
	hover_tray_slot = -1
	for i in parts.size():
		_layout(i)
	if active and (selected < 0 or selected >= parts.size() or bool(parts[selected].in_tray)):
		selected = _first_mat_index()


func load_kit(kind: String) -> bool:
	var blueprints := Guides.kit_steps(kind)
	if blueprints.is_empty():
		return false
	var sheets := []
	var jig := Sheet.new()
	jig.visible = false
	add_child(jig)
	for plan in blueprints:
		jig.reset_sheet(plan.paper_type)
		for step in plan.steps:
			var ok: bool = jig.cut_segment(step.a, step.b) if step.action == "cut" else \
				jig.commit_fold(step.a, step.b, 1.0, step.mirror, step.grip)
			if not ok:
				jig.queue_free()
				return false
		sheets.append(jig.snapshot())
	jig.queue_free()
	remember()
	clear()
	_auto_layout = false
	for i in sheets.size():
		var pose: Dictionary = blueprints[i].duplicate()
		pose.in_tray = false
		pose.slot = -1
		_add(sheets[i], pose)
	if kind == "ember" or kind == "tank":
		var hull_ok := _seat(0, [1, 2])
		var dart_ok := _seat(3, [0])
		locked = hull_ok and dart_ok
	elif kind == "dragon":
		locked = _seat(1, [0])
	else:
		locked = true
		contact = parts[1].world_bounds.get_center()
		contact.y = parts[0].world_bounds.end.y + 0.006
	return locked


func _leaves(record: Dictionary, reference := false) -> Array:
	var pose: Transform3D = record.reference_pose if reference else record.node.transform
	var normal := pose.basis.y.normalized()
	var result := []
	if absf(normal.y) < 0.0001:
		return result
	for face in record.state.faces:
		var poly := PackedVector2Array()
		var plane := 0.0
		var layer_y: float = face.layer * Analyzer.REFERENCE_PLY if reference else Sheet.layer_height(face.layer)
		for v: Vector2 in face.verts:
			var world := pose * Vector3(v.x, layer_y, v.y)
			poly.append(Vector2(world.x, world.z))
			plane = world.dot(normal)
		result.append({"poly": poly, "normal": normal, "plane": plane})
	return result


func _level(leaf: Dictionary, point: Vector2) -> float:
	var n: Vector3 = leaf.normal
	return (leaf.plane - n.x * point.x - n.z * point.y) / n.y


func _support(index: int, supports: Array, reference: bool) -> Dictionary:
	var moving := _leaves(parts[index], reference)
	var gap := -INF
	var pin := Vector3.ZERO
	for j in supports:
		for foundation in _leaves(parts[j], reference):
			for leaf in moving:
				for patch in Geometry2D.intersect_polygons(foundation.poly, leaf.poly):
					for q: Vector2 in patch:
						var y := _level(foundation, q)
						var dy := y - _level(leaf, q)
						if dy > gap:
							gap = dy
							pin = Vector3(q.x, y, q.y)
	return {"gap": gap, "pin": pin}


func _seat(index: int, supports: Array) -> bool:
	var seat := _support(index, supports, false)
	if not is_finite(seat.gap):
		return false
	var reference := _support(index, supports, true)
	var rec: Dictionary = parts[index]
	var pivot: Vector3 = rec.position
	rec.position.y += seat.gap + 0.00145
	if is_finite(reference.gap):
		pivot.y += rec.seat_offset
		pivot.y += reference.gap + 0.00145
		rec.seat_offset = pivot.y - rec.position.y
	_layout(index)
	var pin: Vector3 = seat.pin
	for leaf in _leaves(parts[index]):
		var q := Vector2(pin.x, pin.z)
		if Geometry2D.is_point_in_polygon(q, leaf.poly):
			pin.y = maxf(pin.y, _level(leaf, q))
	contact = pin + Vector3.UP * 0.006
	return true


func states() -> Array:
	var result := []
	for p in parts:
		if bool(p.in_tray):
			continue
		var value: Dictionary = p.state.duplicate()
		value.transform = p.node.transform
		value.reference_pose = p.reference_pose
		result.append(value)
	return result


func select(i: int) -> void:
	if i >= 0 and i < parts.size() and not bool(parts[i].in_tray):
		selected = i
		locked = false


func remove() -> void:
	if selected < 0 or selected >= parts.size():
		return
	remember()
	var rec: Dictionary = parts.pop_at(selected)
	rec.node.queue_free()
	rec.mini.queue_free()
	selected = _first_mat_index()
	locked = false
	dragging = false
	for i in parts.size():
		_layout(i)


func adjust(command: String) -> bool:
	if selected < 0 or selected >= parts.size() or bool(parts[selected].in_tray):
		return false
	var p: Dictionary = parts[selected]
	remember()
	match command:
		"left": p.yaw += 15.0
		"right": p.yaw -= 15.0
		"tilt": p.tilt = TILTS[(TILTS.find(p.tilt) + 1) % TILTS.size()]
		"up": p.position.y = minf(0.63, p.position.y + 0.015)
		"down": p.position.y = maxf(0.0, p.position.y - 0.015)
		"smaller": p.scale = maxf(0.6, p.scale - 0.05)
		"larger": p.scale = minf(1.35, p.scale + 0.05)
		_: return false
	_layout(selected)
	_auto_layout = false
	locked = false
	return true


func hit(camera: Camera3D, screen: Vector2) -> int:
	var best := -1
	var depth := INF
	var origin := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	for i in parts.size():
		var p: Dictionary = parts[i]
		if bool(p.in_tray):
			continue
		var bounds: AABB = p.world_bounds
		if not bounds.grow(0.004).intersects_ray(origin, ray):
			continue
		var inv: Transform3D = p.node.transform.affine_inverse()
		var local_origin := inv * origin
		var local_ray := inv.basis * ray
		if absf(local_ray.y) < 0.00001:
			continue
		for f in p.state.faces:
			var t: float = (Sheet.layer_height(f.layer) - local_origin.y) / local_ray.y
			if t <= 0 or t >= depth:
				continue
			var pt := local_origin + local_ray * t
			if Geometry2D.is_point_in_polygon(Vector2(pt.x, pt.z), f.verts):
				best = i
				depth = t
				pick_y = origin.y + ray.y * t
	return best


func start_drag(index: int, at: Vector2) -> void:
	select(index)
	remember()
	dragging = true
	hover_tray_slot = -1
	var position3: Vector3 = parts[index].position
	_grab_delta = Vector2(position3.x, position3.z) - at
	_drag_y = position3.y
	_auto_layout = false


func _tabs(box: AABB) -> Array[Vector2]:
	var c := box.get_center()
	return [Vector2(c.x, c.z), Vector2(box.position.x, c.z), Vector2(box.end.x, c.z),
		Vector2(c.x, box.position.z), Vector2(c.x, box.end.z)]


func drag_to(at: Vector2, free: bool) -> void:
	if selected < 0 or not dragging:
		return
	var p: Dictionary = parts[selected]
	hover_tray_slot = slot_at(at)
	if hover_tray_slot >= 0:
		# Lift gently while carrying back into the left tray!
		p.position = Vector3(clampf(at.x, -0.96, 0.54), _drag_y + 0.045, clampf(at.y, -0.395, 0.535))
		_layout(selected)
		locked = false
		return
	var point := at + _grab_delta
	p.position = Vector3(clampf(point.x, -0.54, 0.54), _drag_y, clampf(point.y, -0.395, 0.535))
	_layout(selected)
	var best := LATCH
	var delta := Vector2.ZERO
	var level := _drag_y
	var target := Vector2.ZERO
	var top := 0.0
	locked = false
	if free:
		return
	var own := _tabs(p.world_bounds)
	for i in parts.size():
		if i == selected or bool(parts[i].in_tray):
			continue
		var other: AABB = parts[i].world_bounds
		var magnets := _tabs(other)
		for u in own.size():
			for v in magnets.size():
				var offset := magnets[v] - own[u]
				var dist := offset.length()
				if dist >= best:
					continue
				best = dist
				delta = offset
				target = magnets[v]
				top = other.end.y
				level = maxf(_drag_y, other.end.y - BASE + 0.00036) if u == 0 or v == 0 else _drag_y
	if best < LATCH:
		var force := 1.0 - smoothstep(0.015, LATCH, best)
		p.position += Vector3(delta.x, level - _drag_y, delta.y) * force
		_layout(selected)
		locked = best < 0.029
		contact = Vector3(target.x, maxf(top, p.world_bounds.end.y) + 0.004, target.y)


func draw_marks(marks: Node) -> void:
	if dragging and hover_tray_slot >= 0:
		marks.tray_slot_highlight(hover_tray_slot, part_in_slot(hover_tray_slot) >= 0)
		return
	if selected < 0 or selected >= parts.size() or bool(parts[selected].in_tray):
		return
	var p: Dictionary = parts[selected]
	if dragging:
		for i in parts.size():
			if i == selected or bool(parts[i].in_tray):
				continue
			var b: AABB = parts[i].world_bounds
			for a in _tabs(b):
				marks.connector(Vector3(a.x, b.end.y + 0.003, a.y), false)
	if locked:
		marks.connector(contact, true)
	elif not dragging:
		var b: AABB = p.world_bounds
		marks.connector(Vector3(b.get_center().x, b.end.y + 0.004, b.get_center().z), false)
