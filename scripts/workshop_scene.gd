extends Node3D
## The desk owns interaction and timing. PaperSheet is the only authority on
## topology, including for recipes, tray miniatures, replay and the QA driver.
const Paper := preload("res://scripts/paper_sheet.gd")
const Analyzer := preload("res://scripts/origami_analyzer.gd")
const Guides := preload("res://scripts/origami_guides.gd")
const Audio := preload("res://scripts/sandbox_audio.gd")
const Hud := preload("res://scripts/workshop_ui.gd")
const Desk := preload("res://scripts/workshop_desk.gd")
const Props := preload("res://scripts/workshop_props.gd")
const Marks := preload("res://scripts/workshop_marks.gd")
const Assembly := preload("res://scripts/workshop_assembly.gd")
const Journey := preload("res://scripts/workshop_journey.gd")
const LEVEL := .006
const FOCUS := Vector3(0.0, 0.0, 0.115)
const DISTANCE := 2.22
const GUIDE_GRAB := 0.055
const GUIDE_SNAP := 0.058
const COMMIT_TIME := .13
const IRON_TIME := .20
const BREATH_TIME := 1.6
const SCULPT_DETENTS := [0.0,45.0,90.0,120.0,150.0]
const SCULPT_PIXELS_PER_DEGREE := 2.2
const ACTIONS := {
	KEY_1:"fold",KEY_2:"cut",KEY_3:"assemble",KEY_4:"sculpt",KEY_M:"mirror",KEY_Z:"undo",
	KEY_F:"flip",KEY_U:"unfold_last",KEY_G:"toggle_grip",
	KEY_R:"unfold",KEY_N:"fresh",KEY_P:"store",KEY_H:"view",KEY_SPACE:"awaken",
	KEY_F2:"water",KEY_F3:"cardstock",KEY_Q:"left",KEY_E:"right",KEY_T:"tilt",
	KEY_UP:"up",KEY_DOWN:"down",KEY_W:"up",KEY_S:"down",KEY_BRACKETLEFT:"smaller",
	KEY_BRACKETRIGHT:"larger",KEY_DELETE:"delete",KEY_ESCAPE:"cancel"
}

var sheet := Paper.new()
var tray := Assembly.new()
var journey := Journey.new()
var desk_set := Desk.new()
var audio := Audio.new()
var ui := Hud.new()
var marks := Marks.new()
var camera := Camera3D.new()
var catalog := Guides.catalog()
var tool := "fold"
var mirror := false
var stack_mode := false
var aligned_line: Dictionary = {}
var badge := true
var stats: Dictionary = {}
var guide := -1
var _guide_misses := 0
var _guide_turns := 0
var step := 0:
	set(value):
		step=value
		_guide_misses=0
		_guide_turns=0
var guide_base := 0
var qa_mode := false
var qa_player := false
var _first_gesture := true
var yaw := 0.0
var pitch := -64.0
var distance := DISTANCE
var yaw_target := 0.0
var pitch_target := -64.0
var distance_target := DISTANCE
var orbiting := false
var dragging := false
var start := Vector2.ZERO
var target := Vector2.ZERO
var hover_point: Variant = null
var _cursor := Vector2.ZERO
var _motion_speed := 0.0
var _last_pointer_us := 0
var _locked := false
var _quality := 0.0
var _progress := 0.0
var _commit_from := 0.0
var _press_origin := Vector2.ZERO
var _guide_goal: Variant = null
var _grip := Paper.Grip.SURFACE
var _guide_grip := Paper.Grip.SURFACE
var _alt_drag := false
var _sculpt_pick: Dictionary = {}
var _sculpt_before: Dictionary = {}
var _sculpt_press_y := 0.0
var _sculpt_pointer_y := 0.0
var _sculpt_angle := 0.0
var _sculpt_raw := 0.0
var commit_left := 0.0
var iron_left := 0.0
var reverse_left := 0.0
var breath_left := 0.0
var _breath_records: Array = []
var _center := Vector3.ZERO
var _sparks: Array = []
var _spark_materials: Array = []
var _spark_mesh := BoxMesh.new()
var _age := 0.0
var _stats_clock := 0.0
var _screen_valid := false
var _guide_backup: Dictionary = {}
var _guide_past: Array[Dictionary] = []
var _guide_future: Array[Dictionary] = []

func _ready() -> void:
	get_tree().auto_accept_quit=false
	var args := OS.get_cmdline_user_args()
	var qa_m2 := args.has("--qa-m2") or args.has("--qa-m2-offline")
	# Only the scripted fixture suites suppress input and the welcome whisper.
	qa_player=args.has("--qa-player")
	qa_mode=qa_m2 or args.has("--qa-m1")
	if qa_mode or qa_player:
		get_window().size=Vector2i(1920,1080)
	add_child(desk_set)
	add_child(Props.new())
	add_child(camera)
	camera.name="CraftCamera"
	camera.fov=36.0
	camera.current=true
	camera.near=.02
	camera.far=32.0
	_camera_pose()
	sheet.position.y=LEVEL
	sheet.name="Workpiece"
	sheet.history_cleared.connect(_clear_guide_history)
	sheet.before_edit.connect(_remember_guide)
	add_child(sheet)
	tray.name="Assembly"
	add_child(tray)
	add_child(marks)
	add_child(audio)
	add_child(ui)
	ui.setup(catalog)
	ui.action.connect(action)
	add_child(journey)
	journey.setup(self)
	_prepare_sparks()
	refresh()
	audio.play_fx("sfx_paper_unseal",-11.)
	if qa_mode or qa_player:
		var suite := "qa_m2" if qa_m2 else "qa_m1"
		var runner: Node=load("res://scripts/%s.gd"%("qa_player_sim" if qa_player else suite)).new()
		add_child(runner)
		runner.call_deferred("run",self)

func _camera_pose() -> void:
	var rad := deg_to_rad(-pitch)
	var az := deg_to_rad(yaw)
	var offset := Vector3(sin(az)*cos(rad),sin(rad),cos(az)*cos(rad))
	camera.position=FOCUS+offset*distance
	camera.look_at(FOCUS,Vector3.UP)

func view(az := 0.0,angle := -64.0,zoom := DISTANCE,instant := false) -> void:
	yaw_target=clampf(az,-35.,35.)
	pitch_target=clampf(angle,-82.,-32.)
	distance_target=clampf(zoom,1.10,2.97)
	if instant:
		yaw=yaw_target
		pitch=pitch_target
		distance=distance_target
		_camera_pose()

func on_plane(screen: Vector2,height: float) -> Vector2:
	var origin := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	if ray.y >= -.00001:
		return Vector2(10,10)
	var point := origin+ray*((height-origin.y)/ray.y)
	return Vector2(point.x,point.z)

func _input(event: InputEvent) -> void:
	if qa_mode or journey.blocks_desk():
		return
	if event is InputEventKey and event.keycode==KEY_ALT and not event.echo:
		if dragging and tool=="fold" and event.pressed:
			_alt_drag=true
			move_gesture(_cursor,event.shift_pressed)
		ui.set_stack_grip(stack_mode or event.pressed or (dragging and _grip==Paper.Grip.STACK))
	elif event is InputEventKey and event.keycode==KEY_SHIFT and not event.echo and dragging:
		# Shift also releases a magnet when the pointer itself hasn't moved.
		if tool=="sculpt":
			_move_sculpt(_sculpt_pointer_y,event.pressed)
		else:
			move_gesture(_cursor,event.pressed)
	elif event is InputEventMouseButton and not event.pressed:
		# Releasing a grab over a button still has to release the underlying paper.
		if event.button_index==MOUSE_BUTTON_RIGHT:
			orbiting=false
		if event.button_index==MOUSE_BUTTON_LEFT and (dragging or tray.dragging):
			# On a quick snip the last motion can be coalesced or stale.
			# Finish the segment at the button-up position, including any
			# guide adjustment, so crossing the far rim is not lost.
			if dragging and tool=="cut":
				move_gesture(on_plane(event.position,LEVEL+sheet.top_height()),event.shift_pressed)
			release_gesture()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if orbiting:
			view(yaw_target-event.relative.x*.169,pitch_target-event.relative.y*.153,distance_target)
			get_viewport().set_input_as_handled()
		elif dragging and tool=="sculpt":
			_move_sculpt(event.position.y,event.shift_pressed or Input.is_key_pressed(KEY_SHIFT))
			get_viewport().set_input_as_handled()
		elif dragging or tray.dragging:
			var h := tray.pick_y if tray.dragging else LEVEL+sheet.top_height()
			move_gesture(on_plane(event.position,h),event.shift_pressed)
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if qa_mode or journey.blocks_desk():
		return
	if event is InputEventKey and event.pressed:
		var code: Key=event.keycode
		var cmd: String=ACTIONS.get(code,"")
		if code==KEY_F1:
			cmd="badge" if event.shift_pressed else "fire"
		elif (code==KEY_Y and event.ctrl_pressed) or (code==KEY_Z and event.shift_pressed):
			cmd="redo"
		if event.echo and (tool!="assemble" or not cmd in ["left","right","up","down","smaller","larger"]):
			return
		if not cmd.is_empty():
			action(cmd)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				if event.double_click:
					view()
				else:
					orbiting=true
					_clear_hover()
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				var inward: bool=event.button_index==MOUSE_BUTTON_WHEEL_UP
				if tool=="assemble" and tray.selected>=0 and not event.ctrl_pressed:
					action("left" if inward else "right")
				else:
					view(yaw_target,pitch_target,distance_target*(.918 if inward else 1.0893))
			MOUSE_BUTTON_LEFT:
				if orbiting or _busy():
					return
				var on_desk := on_plane(event.position,.024)
				if absf(on_desk.x+.835)<.162 and -.245<=on_desk.y and on_desk.y<.505:
					var i := floori((on_desk.y+.245)/.15)
					if i<tray.parts.size():
						action("part:"+str(i))
					elif tool!="assemble":
						action("store")
					return
				if tool=="assemble":
					var idx := tray.hit(camera,event.position)
					if idx>=0:
						tray.start_drag(idx,on_plane(event.position,tray.pick_y))
						audio.play_fx("sfx_item_pickup",-10.)
						_refresh_hud()
				elif tool=="sculpt":
					_begin_sculpt(event.position)
				else:
					begin_gesture(on_plane(event.position,LEVEL+sheet.top_height()),event.shift_pressed)
	elif event is InputEventMouseMotion and not orbiting and not _busy() and tool in ["fold","cut"]:
		_screen_valid=true
		_hover_at(on_plane(event.position,LEVEL+sheet.top_height()))

func _busy() -> bool:
	return commit_left>0 or reverse_left>0 or breath_left>0 or sheet.in_motion()

func effective_grip() -> int:
	if stack_mode or Input.is_key_pressed(KEY_ALT) or (dragging and _alt_drag):
		return Paper.Grip.STACK
	return _guide_grip if dragging else Paper.Grip.SURFACE

func _clear_hover() -> void:
	hover_point=null
	_screen_valid=false
	sheet.hover(null)

func _hover_at(at: Vector2) -> void:
	_cursor=at
	var previous: Variant = hover_point
	hover_point=sheet.grab(at)
	# grab() also accepts points anywhere on a face or edge. Only an
	# actual snapped vertex should brush the paper when the pointer enters.
	if tool=="fold" and hover_point!=null and hover_point!=previous:
		for face: Dictionary in sheet.faces:
			if face.verts.has(hover_point):
				audio.corner_hover()
				break
	sheet.hover(hover_point if tool=="fold" else null)

func current_step() -> Dictionary:
	if guide>=0 and step<catalog[guide].steps.size():
		var g: Dictionary=catalog[guide].steps[step]
		if g.action=="rotate" and _guide_turns>=g.get("turns",1) and g.has("next_fold"):
			return g.next_fold
		return g
	return {}

func _guide_endpoints(g: Dictionary, at: Vector2) -> Dictionary:
	if at.distance_to(g.a)<=GUIDE_GRAB:
		return {"a":g.a,"b":g.b}
	if g.get("mirror",false) and absf(g.a.x)>.01:
		var ma := Vector2(-g.a.x,g.a.y)
		var mb := Vector2(-g.b.x,g.b.y)
		if at.distance_to(ma)<=GUIDE_GRAB:
			return {"a":ma,"b":mb}
	return {}

func _begin_sculpt(screen: Vector2) -> void:
	if dragging:
		return
	# A raised wing can project well outside its footprint on the cutting mat.
	var origin := sheet.to_local(camera.project_ray_origin(screen))
	var ray := sheet.global_basis.inverse()*camera.project_ray_normal(screen)
	var picked := sheet.sculpt_ray_pick(origin,ray)
	if not picked.get("ok",false):
		picked=sheet.sculpt_pick(on_plane(screen,LEVEL+sheet.top_height()))
	if not picked.get("ok",false):
		if sheet.folds.is_empty() and sheet.stamps.is_empty():
			ui.toast("先折一道折痕 · 按 U 展开后也能立起两翼")
		return
	_clear_hover()
	ui.clear_toast()
	_sculpt_pick=picked
	_sculpt_before=sheet._history_entry()
	_sculpt_press_y=screen.y
	_sculpt_pointer_y=screen.y
	_sculpt_angle=picked.angle
	_sculpt_raw=_sculpt_angle
	dragging=true
	_first_gesture=false
	ui.sculpt_badge(_sculpt_angle)
	audio.play_fx("sfx_paper_touch",-12.,.94)

func _move_sculpt(screen_y: float,free: bool) -> void:
	_sculpt_pointer_y=screen_y
	var raw := clampf(_sculpt_pick.angle+(_sculpt_press_y-screen_y)/SCULPT_PIXELS_PER_DEGREE,0.,165.)
	var angle := raw
	if not free:
		for stop: float in SCULPT_DETENTS:
			var near := absf(raw-stop)<=4.0
			# Trigger once on entry, including fast motions that skip a notch.
			if absf(_sculpt_raw-stop)>4.0 and (near or (_sculpt_raw-stop)*(raw-stop)<0.0):
				audio.play_fx("sfx_paper_touch",-14.,.88+.0022*stop)
			if near:
				angle=stop
	_sculpt_raw=raw
	if not is_equal_approx(angle,_sculpt_angle):
		_sculpt_angle=sheet.set_sculpt_angle(_sculpt_pick.fold_id,angle)
		ui.sculpt_badge(_sculpt_angle)

func _finish_sculpt(commit: bool) -> void:
	# Commit the snapshot taken on press only once. A canceled drag, a click
	# or a round trip to the original angle must preserve the redo stack.
	var changed := not is_equal_approx(_sculpt_angle,_sculpt_pick.angle)
	if changed:
		if commit:
			sheet._remember(_sculpt_before)
		else:
			sheet.set_sculpt_angle(_sculpt_pick.fold_id,_sculpt_pick.angle)
	_sculpt_pick={}
	_sculpt_before={}
	ui.sculpt_badge(-1.0)
	if commit:
		if changed:
			_advance("sculpt")
		refresh()

func begin_gesture(at: Vector2,free := false) -> bool:
	if _busy() or dragging or tool not in ["fold","cut"] or not at.is_finite():
		return false
	var point: Variant=sheet.grab(at)
	var g := current_step()
	_guide_grip=Paper.Grip.SURFACE
	if not free and g.get("action")==tool and (tool=="cut" or mirror==g.mirror):
		var endpoints := _guide_endpoints(g,at)
		if not endpoints.is_empty() and (_guide_misses==0 or tool!="fold" or _can_grab_anchor(endpoints.a)):
			point=endpoints.a
			_guide_grip=g.get("grip",Paper.Grip.SURFACE)
	if point==null:
		if tool!="cut" or not Paper.MAT_BOUNDS.grow(.02).has_point(at):
			return false
		point=at
	_clear_hover()
	if guide>=0:
		ui.clear_toast()
	start=point
	target=start
	_cursor=start
	_guide_goal=null
	_progress=0
	_quality=0
	_locked=false
	aligned_line={}
	dragging=true
	_alt_drag=Input.is_key_pressed(KEY_ALT)
	_grip=effective_grip()
	ui.set_stack_grip(_grip==Paper.Grip.STACK)
	if _first_gesture:
		_first_gesture=false
		_refresh_hud()
	_last_pointer_us=Time.get_ticks_usec()
	audio.play_fx("sfx_paper_touch",-12.,randf_range(.96,1.06))
	return true

func move_gesture(at: Vector2,free := false,progress_override := -1.0) -> void:
	if not at.is_finite():
		return
	if tray.dragging:
		tray.drag_to(at,free)
		return
	if not dragging:
		return
	var now := Time.get_ticks_usec()
	_motion_speed=minf(2.25,_cursor.distance_to(at)/maxf(.005,(now-_last_pointer_us)*.000001))
	_last_pointer_us=now
	_cursor=at
	var g := current_step()
	var endpoints := _guide_endpoints(g,start) if not free and g.get("action")==tool else {}
	if tool=="cut":
		if not endpoints.is_empty():
			at=at.lerp(endpoints.b,Paper.guide_pull(at.distance_to(endpoints.b)))
		target=at
		return
	_alt_drag = _alt_drag or Input.is_key_pressed(KEY_ALT)
	_grip=effective_grip()
	ui.set_stack_grip(_grip==Paper.Grip.STACK)
	# Keep the raw cursor for Shift and mirror toggles. Only the paper tip
	# stops at a hinge, and a magnet cannot pull it through that hinge.
	var guided: bool=not endpoints.is_empty() and mirror==g.mirror
	var near_goal: bool=guided and at.distance_to(endpoints.b)<=Paper.GUIDE_ZONE
	at=sheet.clamp_drag_target(start,at,mirror,_grip)
	if at==start and target!=start:
		# Sliding outside a corner may leave no hinge along the raw ray.
		# Keep tracking the cursor's travel along the last supported pull.
		var direction := (target-start).normalized()
		var travel := maxf(0.0,(_cursor-start).dot(direction))
		at=sheet.clamp_drag_target(start,start+direction*travel,mirror,_grip)
	# Preserve the last curl (including its release magnet) across an isolated
	# invalid preview. A real return to the pinch must still clear the fold.
	if (at.distance_to(start)<Paper.PREVIEW_DISTANCE and target.distance_to(start)>Paper.PREVIEW_DISTANCE
			and _cursor.distance_to(start)>2.5*Paper.PREVIEW_DISTANCE):
		return
	aligned_line={}
	_guide_goal=null
	if at.distance_to(start)<Paper.PREVIEW_DISTANCE:
		target=start
		_progress=0.
		_quality=0.
		_locked=false
		sheet.clear_preview()
		return
	var magnet := {"quality":0.0,"point":at,"locked":false}
	if not free and (g.is_empty() or near_goal):
		magnet=sheet.snap(start,at,endpoints.get("b"),_grip)
		if magnet.point!=at:
			var snapped := sheet.clamp_drag_target(start,magnet.point,mirror,_grip)
			if snapped.distance_to(magnet.point)>Paper.EPS:
				magnet={"quality":0.0,"point":at,"locked":false}
			else:
				magnet.point=snapped
	if magnet.locked and not _locked:
		audio.snap()
	_locked=magnet.locked
	if _locked:
		aligned_line=magnet.get("aligned_line",{})
	_quality=magnet.quality
	target=magnet.point
	# Accurate releases still earn the guide's gold crease in the outer
	# 10 mm of tolerance, without moving the player's paper to the magnet.
	if guided and target.distance_to(endpoints.b)<=GUIDE_SNAP:
		_quality=1.
	if near_goal and target.distance_to(endpoints.b)<=Paper.GUIDE_ZONE:
		var goal := sheet.clamp_drag_target(start,endpoints.b,mirror,_grip)
		if goal.distance_to(endpoints.b)<=Paper.EPS:
			_guide_goal=goal
	_progress=smoothstep(Paper.PREVIEW_DISTANCE,.055,target.distance_to(start))
	if progress_override>=0.0:
		_progress=clampf(progress_override,0.,1.)
	sheet.preview_fold(start,target,_progress,mirror,_grip)

func release_gesture() -> void:
	if tray.dragging:
		tray.dragging=false
		if tray.locked:
			audio.play_fx("sfx_item_place",-6.,1.05)
			burst(tray.contact,24,"tab")
			_advance("snap")
		else:
			audio.play_fx("sfx_item_place",-15.,.93)
		refresh()
		return
	if not dragging:
		return
	dragging=false
	if tool=="sculpt":
		_finish_sculpt(true)
		return
	ui.set_stack_grip(effective_grip()==Paper.Grip.STACK)
	_motion_speed=0
	var delta := start.distance_to(target)
	if tool=="cut":
		if delta>=.04-.00001 and sheet.cut_segment(start,target,true):
			audio.play_fx("sfx_scissors_snip",-6.,randf_range(.94,1.06))
			var middle := (start+target)*.5
			burst(Vector3(middle.x,LEVEL+sheet.top_height(),middle.y),15,"snip")
			_flutter_scraps()
			_advance("cut")
			refresh()
		return
	if delta<sheet.release_distance(start,target,_grip)-1e-8 or sheet.axis_segments(start,target,mirror,_grip).is_empty():
		aligned_line={}
		sheet.clear_preview()
		return
	_commit_from=_progress
	_press_origin=target
	commit_left=COMMIT_TIME

func _settle() -> void:
	# Actions can finish the press early, before the last animation frame.
	if _guide_goal!=null:
		target=_guide_goal
		_quality=1.
		_guide_goal=null
	if sheet.commit_fold(start,target,_quality,mirror,_grip):
		iron_left=IRON_TIME
		sheet.set_iron(0.0)
		audio.iron(_quality)
		_advance("fold")
		refresh()
	else:
		sheet.clear_preview()
	_locked=false
	aligned_line={}

func _cancel() -> void:
	if guide>=0:
		ui.clear_toast()
	dragging=false
	if not _sculpt_pick.is_empty():
		_finish_sculpt(false)
	tray.dragging=false
	commit_left=0
	iron_left=0
	_guide_goal=null
	_locked=false
	aligned_line={}
	_alt_drag=false
	ui.set_stack_grip(effective_grip()==Paper.Grip.STACK)
	_motion_speed=0
	sheet.finish_motion()
	sheet.clear_preview()
	sheet.set_iron(-1.)
	_clear_hover()


func _set_tool(next: String) -> void:
	if next!=tool:
		_cancel()
		if next=="sculpt":
			view(16.0,-40.0,2.02)
		elif tool=="sculpt":
			view()
	tool=next
	tray.set_active(tool=="assemble")
	sheet.visible=tool!="assemble"

func select_guide(index: int) -> void:
	if index < -1 or index>=catalog.size():
		return
	_cancel()
	var shape: String=catalog[index].get("shape","square") if index>=0 else "square"
	if index>=0 and sheet.paper_shape==shape and index==guide and step>0 and step<catalog[guide].steps.size():
		_guide_misses=0
		_step_setup()
		refresh()
		ui.toast("继续「%s」第 %d/%d 步 · 按 N 可从头重折"%[catalog[guide].name,step+1,catalog[guide].steps.size()])
		return
	if index>=0 and (sheet.paper_shape!=shape or sheet.folds.size()+sheet.cuts.size()+sheet.stamps.size()>0):
		_guide_backup=sheet.snapshot()
		_guide_backup.guide_state=_guide_state()
	guide=index
	step=0
	if guide>=0:
		if index in [6,7] and tray.parts.size()>3:
			tray.remember()
			tray.clear()
		guide_base=tray.parts.size()
		_set_tool("fold")
		stack_mode=false
		sheet.reset_sheet(catalog[guide].get("material",sheet.paper_type),shape)
		audio.reset_combo()
		_step_setup()
		audio.play_fx("sfx_journal_open",-10.)
	else:
		mirror=false
		audio.play_fx("sfx_journal_close",-10.)
	refresh()

func _step_setup(restoring := false) -> void:
	var g := current_step()
	if g.is_empty():
		return
	if not restoring and g.has("material"):
		sheet.set_paper_type(g.material)
	if g.action in ["fold","cut"]:
		_set_tool(g.action)
		if not restoring:
			mirror=g.get("mirror",false)
	elif g.action in ["unfold_last","flip","rotate","sculpt"] and not restoring:
		mirror=false
	if g.action=="tilt":
		tray.select(guide_base+g.part)

func _leave_guide(message := "已切入自由创作 · 随心折叠") -> void:
	guide=-1
	step=0
	mirror=false
	ui.toast(message)

func _can_grab_anchor(anchor: Vector2) -> bool:
	var point: Variant=sheet.grab(anchor)
	return point!=null and anchor.distance_to(point)<=.075

func _guide_anchor_present(g: Dictionary) -> bool:
	return g.get("action")!="fold" or _can_grab_anchor(g.a) or (
			g.mirror and _can_grab_anchor(Vector2(-g.a.x,g.a.y)))

func _same_intent(a: Vector2,b: Vector2) -> bool:
	if start.distance_to(a)>.15:
		return false
	var expected := b-a
	var actual := target-start
	var length := expected.length()
	return (actual.length()>=.40*length and actual.length()<=1.85*length
			and actual.normalized().dot(expected.normalized())>=.55)

func _advance(event: String) -> void:
	if guide<0:
		return
	var g := current_step()
	if g.is_empty():
		return
	var casual := false
	if event in ["fold","cut"]:
		var matches: bool=event==g.action and (event=="cut" or mirror==g.mirror)
		var endpoints := _guide_endpoints(g,start) if matches else {}
		var accurate: bool=not endpoints.is_empty() and target.distance_to(endpoints.b)<=GUIDE_SNAP
		if matches and not accurate:
			casual=_same_intent(g.a,g.b) or (g.mirror and _same_intent(Vector2(-g.a.x,g.a.y),Vector2(-g.b.x,g.b.y)))
		if not accurate and not casual:
			if event=="fold":
				_guide_misses+=1
				if _guide_misses>=2 or not _guide_anchor_present(g):
					_leave_guide("已随你的折法切入自由创作 · 按 Z 可随时退回图谱步骤")
				else:
					ui.toast("这折不在当前步骤 · 按 Z 撤销重折，或再自由折一笔切自由创作")
			else:
				ui.toast("这剪不在当前步骤 · 按 Z 撤销重剪，或按 Esc 切自由折")
			return
	elif event!=g.action:
		return
	if event=="rotate":
		_guide_turns+=1
		if _guide_turns<g.get("turns",1):
			return
		if g.has("next_fold"):
			_step_setup()
			return
	if event=="sculpt" and absf(_sculpt_angle-g.get("angle",0.0))>6.0:
		ui.toast("当前 %d° · 再轻拖到 %d°"%[roundi(_sculpt_angle),roundi(g.angle)])
		return
	if event=="tilt":
		if tray.selected!=guide_base+g.part or tray.parts[tray.selected].tilt!=g.tilt:
			return
	step+=1
	if step==catalog[guide].steps.size():
		mirror=false
		audio.play_fx("mus_stinger_02_lantern_unveil",-16.)
	else:
		_step_setup()
	if casual:
		ui.toast("这一折带点随性 · 接着下一步（Z 可撤销重折）")

func _store_part() -> bool:
	if tool=="assemble":
		return false
	if not tray.store(sheet.snapshot()):
		ui.toast("木托盘已满，拼装时可用 Del 移除部件")
		return false
	audio.play_fx("sfx_item_place",-8.)
	sheet.reset_sheet(sheet.paper_type)
	audio.reset_combo()
	_advance("store")
	ui.toast("已收入木托盘  ·  %d / 5"%tray.parts.size())
	return true

func _enter_assembly() -> void:
	if tool!="assemble" and (not sheet.folds.is_empty() or not sheet.cuts.is_empty()) and tray.parts.size()<5:
		_store_part()
	_set_tool("assemble")
	_advance("assemble")
	if tray.parts.is_empty():
		ui.toast("先存入部件，或从左侧选择一套图例")
	audio.play_fx("sfx_item_pickup",-11.)

func _guide_state() -> Dictionary:
	return {"guide":guide,"step":step,"mirror":mirror,"misses":_guide_misses,
		"turns":_guide_turns,"stack_mode":stack_mode}

func _clear_guide_history() -> void:
	_guide_past.clear()
	_guide_future.clear()

func _remember_guide() -> void:
	# Paired one-to-one with the sheet's edit history, including sculpt releases.
	_guide_past.append(_guide_state())
	if _guide_past.size()>Paper.MAX_HISTORY:
		_guide_past.pop_front()
	_guide_future.clear()

func _restore_guide(state: Dictionary) -> void:
	guide=state.get("guide",-1)
	step=state.get("step",0)
	_guide_misses=state.get("misses",0)
	_guide_turns=state.get("turns",0)
	mirror=state.get("mirror",false)
	stack_mode=state.get("stack_mode",false)
	_step_setup(true)

func _switch_shape(shape: String) -> void:
	if shape==sheet.paper_shape or shape not in ["square","a4"]:
		return
	_guide_backup=sheet.snapshot()
	_guide_backup.guide_state=_guide_state()
	guide=-1
	step=0
	mirror=false
	sheet.reset_sheet(sheet.paper_type,shape)
	audio.reset_combo()
	audio.play_fx("sfx_paper_unseal",-9.)

func _history(redo: bool) -> void:
	var ok := false
	if tool=="assemble":
		ok=tray.history(redo)
	else:
		ok=sheet.redo() if redo else sheet.undo()
		if ok:
			var source := _guide_future if redo else _guide_past
			var destination := _guide_past if redo else _guide_future
			if not source.is_empty():
				destination.append(_guide_state())
				_restore_guide(source.pop_back())
		elif not ok and not redo and not _guide_backup.is_empty():
			sheet.restore(_guide_backup)
			_restore_guide(_guide_backup.get("guide_state",{}))
			_guide_backup={}
			ok=true
	if ok:
		audio.play_fx("sfx_paper_undo",-8.,1.10 if redo else .96)
		audio.reset_combo()

func action(id: String) -> void:
	if journey.blocks_desk():
		return
	if id=="view":
		view()
		return
	if id=="badge":
		badge=not badge
		_refresh_hud()
		return
	if id=="cancel":
		_cancel()
		if guide>=0:
			_leave_guide()
		refresh()
		return
	if reverse_left>0:
		if not id in ["undo","redo","fresh"]:
			return
		reverse_left=0.0
	if commit_left>0:
		commit_left=0.0
		_settle()
	if id.begins_with("guide:"):
		select_guide(int(id.get_slice(":",1)))
		return
	if id=="toggle_grip" or id.begins_with("grip:"):
		if tool!="assemble":
			stack_mode=not stack_mode if id=="toggle_grip" else id=="grip:stack"
			if dragging and tool=="fold":
				move_gesture(_cursor,Input.is_key_pressed(KEY_SHIFT))
			audio.play_fx("sfx_ui_card_equip",-14.,.97 if stack_mode else 1.08)
			_refresh_hud()
		return
	if id=="mirror" and tool=="fold":
		mirror=not mirror
		if dragging:
			move_gesture(_cursor,Input.is_key_pressed(KEY_SHIFT))
		audio.play_fx("sfx_ui_card_equip",-13.,1.08 if mirror else .94)
		_refresh_hud()
		return
	_cancel()
	if id.begins_with("shape:") and tool!="assemble":
		_switch_shape(id.get_slice(":",1))
	elif id.begins_with("part:"):
		var index := int(id.get_slice(":",1))
		if tool!="assemble":
			_enter_assembly()
		tray.select(index)
		audio.play_fx("sfx_item_pickup",-11.)
	elif id.begins_with("kit_"):
		guide=-1
		step=0
		mirror=false
		_set_tool("assemble")
		if tray.load_kit(id.trim_prefix("kit_")):
			audio.play_fx("sfx_item_place",-6.)
			burst(tray.contact,24,"tab")
			ui.toast("图例已拼好  ·  可自由调整，Z 还原托盘")
		else:
			ui.toast("请重新选择图例")
	else:
		match id:
			"fold","cut","sculpt":
				_set_tool(id)
				audio.play_fx("sfx_ui_card_equip",-10.)
			"assemble":
				_enter_assembly()
			"fire","water","cardstock":
				if tool=="assemble" and tray.selected>=0:
					tray.remember()
					var p: Dictionary=tray.parts[tray.selected]
					p.node.set_paper_type(id)
					p.state=p.node.snapshot()
					p.stats=Analyzer.analyze([p.state])
					p.mini.material_override=p.node.mat.duplicate()
				else:
					sheet.set_paper_type(id)
				audio.set_paper_type(id)
				audio.select_paper(id)
			"fresh":
				_set_tool("fold")
				guide=-1
				step=0
				mirror=false
				_guide_backup={}
				sheet.reset_sheet(sheet.paper_type)
				audio.reset_combo()
				audio.play_fx("sfx_paper_unseal",-9.)
			"undo","redo":
				_history(id=="redo")
			"flip":
				if tool!="assemble" and sheet.flip_over():
					if current_step().get("action")=="flip":
						_advance("flip")
					elif guide>=0:
						_leave_guide("翻到纸背自由折 · Z 可回到图谱")
					audio.play_fx("sfx_journal_flip",-8.,.94)
			"unfold_last":
				if tool!="assemble" and sheet.unfold_last():
					if current_step().get("action")=="unfold_last":
						_advance("unfold_last")
					elif guide>=0:
						_leave_guide("已留下折痕 · Z 可回到图谱")
					audio.play_fx("sfx_paper_undo",-8.,1.06)
					audio.reset_combo()
			"unfold":
				if tool=="sculpt":
					if not sheet.sculpt_angles.is_empty():
						sheet.flatten_sculpt()
						audio.play_fx("sfx_paper_undo",-10.,.94)
					refresh()
					return
				if tool=="assemble":
					_set_tool("fold")
				if not sheet.folds.is_empty() or not sheet.sculpt_angles.is_empty():
					if not sheet.folds.is_empty():
						reverse_left=clampf(.24+.075*sheet.folds.size(),.28,.92)
					sheet.unfold()
					audio.play_fx("sfx_paper_undo",-6.,.87)
					audio.reset_combo()
			"store":
				_store_part()
			"awaken":
				_awaken()
			"delete":
				if tool=="assemble" and tray.selected>=0:
					tray.remove()
					audio.play_fx("sfx_item_pickup",-11.)
			"left","right","up","down","tilt","smaller","larger":
				if tool!="assemble" and id in ["left","right"]:
					# Positive mat turns are counterclockwise from the camera.
					# Vector2's second coordinate points down the mat (+Z).
					var mat_angle := 45.0 if id=="left" else -45.0
					if sheet.rotate_paper(-mat_angle):
						var g := current_step()
						if g.get("action")=="rotate" and id==g.get("direction","right"):
							_advance("rotate")
						elif guide>=0:
							_leave_guide("旋转后可自由折 · Z 可回到图谱")
						audio.play_fx("sfx_paper_touch",-14.,1.04)
				elif tool=="assemble" and tray.adjust(id):
					audio.play_fx("sfx_paper_touch",-15.,1.12)
					if id=="tilt":
						ui.toast("立起角度  ·  %d°"%tray.parts[tray.selected].tilt)
						_advance("tilt")
	refresh()

func _material() -> String:
	if tool=="assemble" and tray.selected>=0:
		return tray.parts[tray.selected].state.paper_type
	return sheet.paper_type

func _hints(part: Node) -> void:
	for key in ["aero","spring","cavity"]:
		part.mat.set_shader_parameter(key+"_hint",float(stats[key]))
	part.mat.set_shader_parameter("gold_tier",1.0 if stats.craft_tier=="artisan" else 0.0)

func refresh() -> void:
	var previous: String=stats.get("craft_tier","")
	if tool=="assemble":
		stats=Analyzer.analyze(tray.states(),true)
		for p in tray.parts:
			_hints(p.node)
	else:
		stats=Analyzer.analyze([{"faces":sheet.faces,"cuts":sheet.cuts,"folds":sheet.folds,
			"paper_type":sheet.paper_type,"paper_shape":sheet.paper_shape,"half_extents":sheet.half_extents,
			"sculpt_angles":sheet.sculpt_angles}])
		_hints(sheet)
	if stats.craft_tier=="artisan" and previous!="artisan":
		audio.unlock(_material())
	_refresh_hud()

func _refresh_hud() -> void:
	audio.set_paper_type(_material())
	var instruction := ""
	if guide>=0:
		var g := current_step()
		instruction=g.text if not g.is_empty() else catalog[guide].name+"  ·  已成形，按空格赋灵"
		if g.get("action")=="rotate" and _guide_turns>0:
			instruction="再按 %s 旋转 %d 次，让机身横放"%["E" if g.get("direction","right")=="right" else "Q",g.turns-_guide_turns]
	elif tool=="sculpt":
		instruction="向上拖起纸翼，向下收拢 · Shift 微调 · R 收平" if not sheet.stamps.is_empty() or not sheet.folds.is_empty() else "先按 1 折一道折痕 · 按 U 展开后也能立起两翼"
	elif tool=="cut":
		instruction="从纸边向内剪出纸瓣 · 剪到另一边可裁去余纸 · U 展一步"
	elif not qa_mode and _first_gesture and guide==-1 and stats.fold_count==0 and stats.cut_count==0 and tray.parts.is_empty():
		instruction="拖起纸角自由折纸 · 左上可选简化/深度图谱 · 空格吹气赋灵"
	ui.refresh({"guide":guide,"step":step,"instruction":instruction,"tool":tool,"material":_material(),
		"paper_shape":sheet.paper_shape,"stack_mode":effective_grip()==Paper.Grip.STACK,
		"stats":stats,"mirror":mirror,"part_count":tray.parts.size(),"selected":tray.selected,"badge":badge})

func _draw_marks() -> void:
	marks.start(LEVEL+sheet.top_height(),_age)
	if breath_left>0. or reverse_left>0. or sheet.in_motion():
		marks.finish()
		return
	if tool=="assemble":
		tray.draw_marks(marks)
	elif tool=="sculpt":
		if not _sculpt_pick.is_empty():
			var line := sheet.sculpt_hinge(_sculpt_pick)
			if line.size()>=2:
				marks.sculpt_hinge(sheet.transform*line[0],sheet.transform*line[1],
						_sculpt_pick.center,_sculpt_angle,_sculpt_pick.fold_id<0,camera.position)
	elif dragging or commit_left>0:
		if tool=="cut":
			marks.cut_line(start,target)
			marks.scissors(target,target-start)
		elif start.distance_to(target)>=Paper.PREVIEW_DISTANCE:
			marks.axes(sheet.axis_segments(start,target,mirror,_grip),_locked)
			if not aligned_line.is_empty():
				marks.alignment(aligned_line.a,aligned_line.b)
			marks.target(target)
			if mirror and absf(target.x-sheet.mirror_center_x())>.01:
				marks.target(sheet.mirrored(target))
		else:
			marks.handle(start)
	else:
		var g := current_step()
		if not g.is_empty() and g.action==tool:
			if tool=="fold":
				marks.axes(sheet.axis_segments(g.a,g.b,g.mirror,g.grip),true)
				# A first miss may leave only the opposite grip on a paired step.
				var paired: bool=g.mirror and absf(g.a.x)>.01
				var other := Vector2(-g.a.x,g.a.y)
				if paired and _guide_misses>0 and not _can_grab_anchor(g.a):
					marks.arrow(other,Vector2(-g.b.x,g.b.y))
				else:
					marks.arrow(g.a,g.b)
					if paired and (_guide_misses==0 or _can_grab_anchor(other)):
						marks.handle(other,true)
			elif tool=="cut":
				marks.cut_line(g.a,g.b)
				marks.handle(g.a,true)
				marks.target(g.b)
		if tool=="cut" and _screen_valid and absf(_cursor.x)<.58 and absf(_cursor.y)<.57:
			marks.scissors(_cursor,Vector2.ZERO)
		elif hover_point!=null:
			marks.handle(hover_point)
	marks.finish()


func _prepare_sparks() -> void:
	_spark_mesh.size=Vector3.ONE
	for hex in ["ffd36b","fff1cb","f2884b","73daca"]:
		var m := StandardMaterial3D.new()
		m.albedo_color=Color(hex)
		m.emission_enabled=true
		m.emission=Color(hex)
		m.emission_energy_multiplier=1.12
		_spark_materials.append(m)

func _flutter_scraps() -> void:
	if sheet.last_trimmed_scraps.is_empty():
		return
	var pulp := StandardMaterial3D.new()
	pulp.cull_mode=BaseMaterial3D.CULL_DISABLED
	pulp.roughness=.90
	pulp.albedo_color=Color({"fire":"eeb379","water":"afdad4","cardstock":"dbc391"}[sheet.paper_type])
	pulp.backlight_enabled=true
	pulp.backlight=Color(.88,.78,.62)
	pulp.emission_enabled=true
	pulp.emission=pulp.albedo_color*.14
	for polygon: PackedVector2Array in sheet.last_trimmed_scraps:
		var center := Vector2.ZERO
		for p in polygon:
			center+=p
		center/=polygon.size()
		var fragment := SurfaceTool.new()
		fragment.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(1,polygon.size()-1):
			for j in [0,i,i+1]:
				var offset := polygon[j]-center
				fragment.set_normal(Vector3.UP)
				fragment.add_vertex(Vector3(offset.x,0.,offset.y))
		var body := MeshInstance3D.new()
		body.mesh=fragment.commit()
		body.material_override=pulp
		body.position=Vector3(center.x,LEVEL+sheet.top_height()+.002,center.y)
		add_child(body)
		var away := (center-sheet._paper_bounds().get_center()).normalized()
		var velocity := Vector3(away.x*.13,randf_range(.26,.36),away.y*.13)
		_sparks.append({"node":body,"velocity":velocity,"duration":randf_range(.43,.62),
			"age":0.0,"spin":Vector3(randf_range(-2.,2.),randf_range(-4.,4.),2.2),
			"size":Vector3.ONE,"gravity":1.1,"swirl":0.0,"origin":body.position})

func burst(point: Vector3,count: int,style: String) -> void:
	var snip := style=="snip"
	var breath := style=="breath"
	var airborne: bool = style=="thermal" and journey.soul.get("locomotion") in ["HOVER_LIFT","SPIN_WHIRL"]
	var whirlwind: bool = airborne and journey.soul.locomotion=="SPIN_WHIRL"
	for i in count:
		var body := MeshInstance3D.new()
		body.mesh=_spark_mesh
		body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.material_override=_spark_materials[i%(2 if snip else (3 if airborne else 4))]
		var dir := Vector2.from_angle(TAU*((i+randf())/count if airborne else randf()))
		var spread := .060 if snip else (.50 if breath else .22)
		var velocity := Vector3(dir.x,randf_range(.6,1.8),dir.y)*randf_range(.35,1.0)*spread
		var size := randf_range(.0021,.0069)*(.55 if snip else 1.)
		if style in ["blast","thermal"]:
			size *= 2.45
			velocity *= 6.0
		body.position=point
		if snip:
			var p := start.lerp(target,randf())
			body.position=Vector3(p.x,point.y+.003,p.y)
		if breath:
			body.position+=Vector3(dir.x,.15,dir.y)*randf_range(.014,.22)
		if airborne:
			# Start beyond the shade or rotor so the first glints aren't buried in the folds.
			body.position+=Vector3(dir.x,randf_range(-.72,.15),dir.y)*(.36 if whirlwind else .21)
			velocity.y+=1.1 if whirlwind else .12
		var dims := Vector3(size,size*.36,size*(2.6 if snip else 1.6))
		body.scale=dims
		body.rotation=Vector3(randf(),randf(),randf())*PI
		add_child(body)
		_sparks.append({"node":body,"velocity":velocity,"duration":randf_range(.48,1.3) if breath else randf_range(.24,.59),
			"age":0.0,"spin":Vector3(randf(),randf(),randf())*14.0,"size":dims,"gravity":.53 if breath else 1.2,
			"swirl":5.8 if whirlwind else (2.05 if breath else 0.),"origin":point})

func _particles(delta: float) -> void:
	for i in range(_sparks.size()-1,-1,-1):
		var s: Dictionary=_sparks[i]
		s.age+=delta
		var t: float=s.age/s.duration
		if t>=1.0:
			s.node.queue_free()
			_sparks.remove_at(i)
		else:
			s.velocity.y-=s.gravity*delta
			if s.swirl>0.:
				s.node.position=s.origin+(s.node.position-s.origin).rotated(Vector3.UP,delta*s.swirl)
				s.velocity=s.velocity.rotated(Vector3.UP,delta*s.swirl)
			s.node.position+=s.velocity*delta
			s.node.position.y=maxf(s.node.position.y,LEVEL+.001)
			s.node.rotation+=s.spin*delta
			s.node.scale=s.size*maxf(.001,1.0-smoothstep(.36,1.0,t))

func _awaken() -> void:
	if tool=="assemble" and tray.parts.is_empty():
		ui.toast("先折一件作品，或选一套拼装图例")
		return
	var nodes: Array=[sheet]
	if tool=="assemble":
		nodes.clear()
		for p in tray.parts:
			nodes.append(p.node)
	journey.begin(nodes)
	_breath_records.clear()
	var aggregate := AABB()
	for node in nodes:
		var bounds: AABB=node.mesh_instance.mesh.get_aabb()
		var world_bounds: AABB=node.transform*bounds
		aggregate=world_bounds if _breath_records.is_empty() else aggregate.merge(world_bounds)
		_breath_records.append({"node":node,"original":node.transform})
		node.mat.set_shader_parameter("breath_center",Vector2(bounds.get_center().x,bounds.get_center().z))
		node.set_awakening(true)
	_center=aggregate.get_center()
	breath_left=BREATH_TIME
	burst(_center+Vector3.UP*.035,92,"breath")
	audio.awaken(_material())
	ui.stamp(stats.tier_name,stats.predicted_form)

func _breath(delta: float) -> void:
	breath_left=maxf(.29 if journey.waiting() else 0.,breath_left-delta)
	if breath_left<=0.0:
		_end_breath()
		return
	var t := BREATH_TIME-breath_left
	var phase := journey.ceremony_time*7.7
	var envelope := smoothstep(0.0,.32,t)*smoothstep(0.0,.38,breath_left)
	var puff := sin(PI*clampf(t/.49,0,1))
	var bob := (.077+.029*sin(phase)+.042*float(stats.aero))*envelope
	var hop := .084*absf(sin(t*6.4))*exp(-t*.73)*(.49+float(stats.spring))
	var lift := bob+hop*envelope-.009*puff
	var wave := Basis(Vector3.BACK,.082*sin(phase*.63)*envelope)*Basis(Vector3.RIGHT,.097*cos(phase)*envelope)
	var stretch := Vector3(1.0+.041*puff,1.0+.118*envelope,1.0+.035*puff)
	wave=wave.scaled(stretch)
	var warp := Transform3D(wave,_center+Vector3.UP*lift-wave*_center)
	for record in _breath_records:
		record.node.transform=warp*record.original
		record.node.mat.set_shader_parameter("breath",clampf(.78*envelope+.44*puff,0.,1.))
		record.node.mat.set_shader_parameter("breath_phase",phase)

func _end_breath() -> void:
	for record in _breath_records:
		record.node.transform=record.original
		record.node.mat.set_shader_parameter("breath",0.0)
		record.node.set_awakening(false)
	_breath_records.clear()
	breath_left=0.0

func _process(delta: float) -> void:
	_age+=delta
	if journey.mode=="desk" and journey.panning():
		journey.advance(delta)
		_particles(delta)
		return
	if journey.mode!="desk":
		journey.advance(delta)
		_particles(delta)
		return
	var ease_cam := 1.0-exp(-13.5*delta)
	yaw=lerpf(yaw,yaw_target,ease_cam)
	pitch=lerpf(pitch,pitch_target,ease_cam)
	distance=lerpf(distance,distance_target,ease_cam)
	_camera_pose()
	if reverse_left>0:
		reverse_left=maxf(0.0,reverse_left-delta)
	if iron_left>0.0:
		iron_left=maxf(0.,iron_left-delta)
		sheet.set_iron(1.0-iron_left/IRON_TIME if iron_left>0 else -1.0)
	if commit_left>0.0:
		commit_left=maxf(0.,commit_left-delta)
		if commit_left==0.0:
			_settle()
		else:
			var t := 1.-commit_left/COMMIT_TIME
			if _guide_goal!=null:
				var press := _press_origin.lerp(_guide_goal,smoothstep(0.,1.,t))
				var supported := sheet.clamp_drag_target(start,press,mirror,_grip)
				if supported!=start:
					target=supported
			var arch := _commit_from*pow(1.0-t,2.2)
			sheet.preview_fold(start,target,arch,mirror,_grip)
	if tray.dragging:
		_stats_clock+=delta
		if _stats_clock>.085:
			refresh()
			_stats_clock=0
	audio.drag(_motion_speed if dragging and tool=="fold" else 0.0)
	_motion_speed=move_toward(_motion_speed,0.,delta*11.)
	_particles(delta)
	_draw_marks()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		shutdown(0)
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not qa_mode and is_node_ready():
		orbiting=false
		if dragging or tray.dragging:
			_cancel()


func shutdown(code: int) -> void:
	get_tree().paused=false
	journey.finish_run()
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	audio.shutdown()
	# Leave the mixer a full buffer to release its Vorbis playbacks before exit.
	await get_tree().create_timer(.16).timeout
	get_tree().quit(code)

