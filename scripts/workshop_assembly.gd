extends Node3D
## A record carries a paper snapshot and an independent pose. The tray uses the same
## committed mesh with a separate material, never a screen-space picture of the part.
const Sheet := preload("res://scripts/paper_sheet.gd")
const Guides := preload("res://scripts/origami_guides.gd")
const Analyzer := preload("res://scripts/origami_analyzer.gd")
const BASE := .006
const TILTS := [0,28,55,90]
const LIMIT := 5
const LATCH := .047
var parts: Array = []
var selected := -1
var on_mat := false
var locked := false
var contact := Vector3.ZERO
var dragging := false
var pick_y := 0.0
var _grab_delta := Vector2.ZERO
var _past: Array = []
var _future: Array = []
var _drag_y := 0.0
var _auto_layout := true

func _capture() -> Dictionary:
	var records := []
	for p in parts:
		records.append({"state":p.state,"position":p.position,"yaw":p.yaw,"tilt":p.tilt,"scale":p.scale,
			"seat_offset":p.seat_offset})
	return {"records":records,"selected":selected,"auto":_auto_layout}

func remember() -> void:
	_past.append(_capture())
	_future.clear()
	if _past.size()>24:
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
		_add(r.state,r)
	selected = saved.selected
	_auto_layout = saved.auto

func clear() -> void:
	for p in parts:
		p.node.queue_free()
		p.mini.queue_free()
	parts.clear()
	selected=-1
	dragging=false
	locked=false
	_auto_layout=true

func _add(state: Dictionary,pose: Dictionary) -> void:
	var sheet := Sheet.new()
	add_child(sheet)
	sheet.restore(state)
	sheet.name = "FoldedPart"+str(parts.size()+1)
	sheet.visible = on_mat
	var mesh := sheet.mesh_instance.mesh
	var mini := MeshInstance3D.new()
	mini.mesh = mesh
	mini.material_override = sheet.mat.duplicate()
	mini.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(mini)
	var local := mesh.get_aabb()
	var p := {"node":sheet,"state":state,"mini":mini,"bounds":local,"stats":Analyzer.analyze([state]),
		"reference_bounds":Analyzer.reference_bounds(local,state.faces),"seat_offset":pose.get("seat_offset",0.0),
		"position":pose.position,"yaw":float(pose.yaw),"tilt":int(pose.tilt),"scale":float(pose.scale)}
	parts.append(p)
	selected=parts.size()-1
	_layout(selected)

func store(state: Dictionary) -> bool:
	if parts.size()>=LIMIT:
		return false
	remember()
	_add(state,{"position":Vector3(0,0,.07),"yaw":0.0,"tilt":0,"scale":1.0})
	if _auto_layout:
		_spread()
	else:
		var rec: Dictionary = parts.back()
		rec.position=Vector3(-.31,.012*selected,.31)
		rec.scale=.60
		_layout(selected)
	return true

func _spread() -> void:
	for i in parts.size():
		var part: Dictionary = parts[i]
		part.seat_offset = 0.0
		if parts.size()==1:
			part.position=Vector3(0,0,.06)
			part.scale=1.0
		else:
			var across := 2 if parts.size()<5 else 3
			var rows := ceili(parts.size()/float(across))
			var col := i%across
			var row := floori(float(i)/across)
			var width := 1.08/across
			part.position=Vector3((col-.5*(across-1))*width,0,.065+(row-.5*(rows-1))*.453)
			var extent: Vector3 = part.bounds.size
			part.scale=clampf(minf((width-.022)/maxf(extent.x,.001),.432/maxf(extent.z,.001)),.60,1.0)
		_layout(i)

func _part_pose(i: int, reference: bool) -> Transform3D:
	var rec: Dictionary = parts[i]
	var box: AABB = rec.reference_bounds if reference else rec.bounds
	var s: float = rec.scale
	var orient := Basis(Vector3.UP,deg_to_rad(rec.yaw))*Basis(Vector3.RIGHT,deg_to_rad(rec.tilt))
	var basis3 := orient.scaled(Vector3.ONE*s)
	var center := box.get_center()
	var centered := Transform3D(basis3,-(basis3*center))
	var world: AABB = centered*box
	var pivot: Vector3 = rec.position
	if reference:
		pivot.y += rec.seat_offset
	pivot.y += BASE-world.position.y+.00028*i
	centered.origin += pivot
	return centered

func _layout(i: int) -> void:
	var rec: Dictionary = parts[i]
	var box: AABB = rec.bounds
	var center := box.get_center()
	var centered := _part_pose(i,false)
	rec.node.transform = centered
	rec.reference_pose = _part_pose(i,true)
	rec.world_bounds = centered*box
	var ms := minf(.209/maxf(box.size.x,.001),.114/maxf(box.size.z,.001))
	ms = minf(ms,.48)
	var mini_pos := Vector3(-.827,.0245,-.17+i*.15)
	rec.mini.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*ms),
		mini_pos-Vector3(center.x,box.position.y,center.z)*ms)

func set_active(active: bool) -> void:
	on_mat=active
	locked=false
	dragging=false
	for p in parts:
		p.node.visible=on_mat
	if active and selected<0:
		selected=parts.size()-1

func load_kit(kind: String) -> bool:
	var blueprints := Guides.kit_steps(kind)
	if blueprints.is_empty():
		return false
	var sheets := []
	var jig := Sheet.new()
	jig.visible=false
	add_child(jig)
	for plan in blueprints:
		jig.reset_sheet(plan.paper_type)
		for step in plan.steps:
			var ok: bool = jig.cut_segment(step.a,step.b) if step.action=="cut" else \
				jig.commit_fold(step.a,step.b,1.0,step.mirror,step.grip)
			if not ok:
				jig.queue_free()
				return false
		sheets.append(jig.snapshot())
	jig.queue_free()
	remember()
	clear()
	_auto_layout=false
	for i in sheets.size():
		_add(sheets[i],blueprints[i])
	if kind=="tank":
		# Seat the hull, turret and angled tube on the highest *overlapping*
		# leaves, so neither a folded guard nor a high corner becomes a false floor.
		var hull_ok := _seat(0,[1,2])
		var turret_ok := _seat(3,[0])
		var tube_ok := _seat(4,[3])
		locked=hull_ok and turret_ok and tube_ok
	elif kind=="dragon":
		locked=_seat(1,[0])
	else:
		locked=true
		contact=parts[1].world_bounds.get_center()
		contact.y=parts[0].world_bounds.end.y+.006
	return locked

func _leaves(record: Dictionary, reference := false) -> Array:
	var pose: Transform3D=record.reference_pose if reference else record.node.transform
	var normal := pose.basis.y.normalized()
	var result := []
	if absf(normal.y)<.0001:
		return result
	for face in record.state.faces:
		var poly := PackedVector2Array()
		var plane := 0.0
		var layer_y: float = face.layer * Analyzer.REFERENCE_PLY if reference else Sheet.layer_height(face.layer)
		for v: Vector2 in face.verts:
			var world := pose*Vector3(v.x,layer_y,v.y)
			poly.append(Vector2(world.x,world.z))
			plane=world.dot(normal)
		result.append({"poly":poly,"normal":normal,"plane":plane})
	return result

func _level(leaf: Dictionary,point: Vector2) -> float:
	var n: Vector3=leaf.normal
	return (leaf.plane-n.x*point.x-n.z*point.y)/n.y

func _support(index: int, supports: Array, reference: bool) -> Dictionary:
	# Height differences are affine on convex intersections. Their maxima
	# occur at vertices, including intersections of two nonparallel edges.
	var moving := _leaves(parts[index],reference)
	var gap := -INF
	var pin := Vector3.ZERO
	for j in supports:
		for foundation in _leaves(parts[j],reference):
			for leaf in moving:
				for patch in Geometry2D.intersect_polygons(foundation.poly,leaf.poly):
					for q: Vector2 in patch:
						var y := _level(foundation,q)
						var dy := y-_level(leaf,q)
						if dy>gap:
							gap=dy
							pin=Vector3(q.x,y,q.y)
	return {"gap":gap,"pin":pin}

func _seat(index: int, supports: Array) -> bool:
	var seat := _support(index,supports,false)
	if not is_finite(seat.gap):
		return false
	# Compression also moves the supporting leaves. Measure that offset
	# once at placement so scores stay stable after a move, undo or recall.
	var reference := _support(index,supports,true)
	var rec: Dictionary = parts[index]
	var pivot: Vector3 = rec.position
	rec.position.y+=seat.gap+.00145
	if is_finite(reference.gap):
		pivot.y += rec.seat_offset
		pivot.y += reference.gap+.00145
		rec.seat_offset = pivot.y-rec.position.y
	_layout(index)
	var pin: Vector3 = seat.pin
	# Project the tiny connector through the upper leaves at the same XZ.
	for leaf in _leaves(parts[index]):
		var q := Vector2(pin.x,pin.z)
		if Geometry2D.is_point_in_polygon(q,leaf.poly):
			pin.y=maxf(pin.y,_level(leaf,q))
	contact=pin+Vector3.UP*.006
	return true

func states() -> Array:
	var result := []
	for p in parts:
		var value: Dictionary=p.state.duplicate()
		value.transform=p.node.transform
		value.reference_pose=p.reference_pose
		result.append(value)
	return result

func select(i: int) -> void:
	if i>=0 and i<parts.size():
		selected=i
		locked=false

func remove() -> void:
	if selected<0:
		return
	remember()
	var rec: Dictionary=parts.pop_at(selected)
	rec.node.queue_free()
	rec.mini.queue_free()
	selected=mini(selected,parts.size()-1)
	locked=false
	dragging=false
	for i in parts.size():
		_layout(i)

func adjust(command: String) -> bool:
	if selected<0:
		return false
	var p: Dictionary=parts[selected]
	remember()
	match command:
		"left": p.yaw+=15.0
		"right": p.yaw-=15.0
		"tilt": p.tilt=TILTS[(TILTS.find(p.tilt)+1)%TILTS.size()]
		"up": p.position.y=minf(.63,p.position.y+.015)
		"down": p.position.y=maxf(0.0,p.position.y-.015)
		"smaller": p.scale=maxf(.6,p.scale-.05)
		"larger": p.scale=minf(1.35,p.scale+.05)
		_: return false
	_layout(selected)
	_auto_layout=false
	locked=false
	return true

func hit(camera: Camera3D,screen:Vector2) -> int:
	var best := -1
	var depth := INF
	var origin := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	for i in parts.size():
		var p: Dictionary=parts[i]
		var bounds: AABB=p.world_bounds
		if not bounds.grow(.004).intersects_ray(origin,ray):
			continue
		var inv: Transform3D=p.node.transform.affine_inverse()
		var local_origin := inv*origin
		var local_ray := inv.basis*ray
		if absf(local_ray.y)<.00001:
			continue
		for f in p.state.faces:
			var t: float=(Sheet.layer_height(f.layer)-local_origin.y)/local_ray.y
			if t<=0 or t>=depth:
				continue
			var pt := local_origin+local_ray*t
			if Geometry2D.is_point_in_polygon(Vector2(pt.x,pt.z),f.verts):
				best=i
				depth=t
				pick_y=origin.y+ray.y*t
	return best

func start_drag(index: int,at: Vector2) -> void:
	select(index)
	remember()
	dragging=true
	var position3: Vector3=parts[index].position
	_grab_delta=Vector2(position3.x,position3.z)-at
	_drag_y=position3.y
	_auto_layout=false

func _tabs(box: AABB) -> Array[Vector2]:
	var c := box.get_center()
	return [Vector2(c.x,c.z),Vector2(box.position.x,c.z),Vector2(box.end.x,c.z),
		Vector2(c.x,box.position.z),Vector2(c.x,box.end.z)]

func drag_to(at: Vector2,free: bool) -> void:
	if selected<0 or not dragging:
		return
	var p: Dictionary=parts[selected]
	var point := at+_grab_delta
	p.position=Vector3(clampf(point.x,-.54,.54),_drag_y,clampf(point.y,-.395,.535))
	_layout(selected)
	var best := LATCH
	var delta := Vector2.ZERO
	var level := _drag_y
	var target := Vector2.ZERO
	var top := .0
	locked=false
	if free:
		return
	var own := _tabs(p.world_bounds)
	for i in parts.size():
		if i==selected:
			continue
		var other: AABB=parts[i].world_bounds
		var magnets := _tabs(other)
		for u in own.size():
			for v in magnets.size():
				var offset := magnets[v]-own[u]
				var dist := offset.length()
				if dist>=best:
					continue
				best=dist
				delta=offset
				target=magnets[v]
				top=other.end.y
				level=maxf(_drag_y,other.end.y-BASE+.00036) if u==0 or v==0 else _drag_y
	if best<LATCH:
		var force := 1.0-smoothstep(.015,LATCH,best)
		p.position+=Vector3(delta.x,level-_drag_y,delta.y)*force
		_layout(selected)
		locked=best<.029
		contact=Vector3(target.x,maxf(top,p.world_bounds.end.y)+.004,target.y)

func draw_marks(marks: Node) -> void:
	if selected<0:
		return
	var p: Dictionary=parts[selected]
	if dragging:
		for i in parts.size():
			if i==selected:
				continue
			var b: AABB=parts[i].world_bounds
			for a in _tabs(b):
				marks.connector(Vector3(a.x,b.end.y+.003,a.y),false)
	if locked:
		marks.connector(contact,true)
	elif not dragging:
		var b: AABB=p.world_bounds
		marks.connector(Vector3(b.get_center().x,b.end.y+.004,b.get_center().z),false)

