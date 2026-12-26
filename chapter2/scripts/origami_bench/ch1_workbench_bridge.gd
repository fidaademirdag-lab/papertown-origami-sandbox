extends Node3D
## Direct In-World Tabletop Origami Workbench for Chapter 1.
## Mounts PaperSheet, Yoshizawa-Randlett fold guides, and 15fps 3D hollow volumetric inflation
## DIRECTLY ON THE REAL CHAPTER 1 COFFEE TABLE / STONE ALTAR / RIVERSIDE CELADON DRAFT STONE!
## Zero separate SubViewport room, zero modern white desk lamp, zero purple cutting mat, zero plastic tray.

signal crafted(result: Dictionary)
signal closed(info: Dictionary)
signal open_journal_requested(page_idx: int)

const Paper := preload("res://scripts/origami_bench/paper_sheet.gd")
const Analyzer := preload("res://scripts/origami_bench/origami_analyzer.gd")
const Compiler := preload("res://scripts/origami_bench/ai_soul_compiler.gd")
const Volumetric := preload("res://scripts/origami_bench/volumetric_origami.gd")
const Guides := preload("res://scripts/origami_bench/origami_guides.gd")
const Audio := preload("res://scripts/origami_bench/sandbox_audio.gd")
const Hud := preload("res://scripts/origami_bench/workshop_ui.gd")
const Marks := preload("res://scripts/origami_bench/workshop_marks.gd")

const STAGE_SCALE := 0.54
const LEVEL := 0.004
const GUIDE_GRAB := 0.058
const GUIDE_SNAP := 0.060
const COMMIT_TIME := 0.13
const IRON_TIME := 0.20
const BREATH_TIME := 1.25

const ACTIONS := {
	KEY_1: "fold", KEY_2: "cut", KEY_M: "mirror", KEY_Z: "undo",
	KEY_F: "flip", KEY_U: "unfold_last", KEY_R: "unfold", KEY_SPACE: "awaken",
	KEY_F1: "fire", KEY_F2: "wood", KEY_F3: "sound", KEY_Q: "left", KEY_E: "right",
	KEY_TAB: "journal", KEY_ESCAPE: "exit_bench", KEY_A:"auto_fold",
}

var host_camera: Camera3D = null
var asset_builder: Callable = Callable()
var stage_root := Node3D.new()
var sheet := Paper.new()
var marks := Marks.new()
var audio := Audio.new()
var ui := Hud.new()

var is_open := false
var auto_fold:=false
var _auto_elapsed:=0.
var _auto_step:=-1
var _auto_retry:=false
var catalog := chapter_patterns()

func chapter_patterns() -> Array:
	var patterns: Array=[]
	for row in Guides.catalog():
		match row.id:
			"plane","lotus_pad","lantern":
				if row.id=="plane":row.steps[2].text="收拢双翼，再吹气唤醒火燕"
				if row.id=="lotus_pad":row.name="瓦楞荷叶"
				patterns.append(row)
			"frog":
				for green in [true,false]:
					var leaf:Dictionary=row.duplicate(true)
					leaf.id="green_frog" if green else "frog"
					leaf.name="绿纸蛙" if green else "黑纸蛙"
					leaf.property="wood" if green else "sound"
					leaf.role="弹跳" if green else "攀爬"
					leaf.steps[0].material=leaf.property
					leaf.steps[0].text="两侧向内斜收，折出蛙头"
					leaf.steps[1].text="托起下沿，折出弹力后腿" if green else "托起下沿，折出弯钩"
					leaf.steps[2].text="再叠一褶，吹气撑开"+leaf.name
					patterns.append(leaf)
	return patterns
var tool := "fold"
var mirror := false
var has_active_sheet := true
var paper_stock := {"fire": 0, "wood": 0, "sound": 0}
var locked_properties: Array = []
var scissors_unlocked := false
var fire_swallow_unlocked := false
var bench_label := "折纸台"
var _bench_context: Dictionary = {}
var _completed_guide_id := ""
var _pending_result: Dictionary = {}

var _breath_3d: Node3D = null
var _breath_3d_base_pos := Vector3.ZERO
var _breath_archetype := ""
var _breath_records: Array = []
var aligned_line: Dictionary = {}
var badge := true
var stats: Dictionary = {}
var guide := -1
var _guide_misses := 0
var _guide_turns := 0
var step := 0:
	set(value):
		step = value
		_guide_misses = 0
		_guide_turns = 0
var _first_gesture := true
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
var commit_left := 0.0
var iron_left := 0.0
var reverse_left := 0.0
var breath_left := 0.0
var _center := Vector3.ZERO
var _sparks: Array = []
var _spark_materials: Array = []
var _spark_mesh := BoxMesh.new()
var _age := 0.0
var _screen_valid := false
var _guide_backup: Dictionary = {}
var _guide_past: Array[Dictionary] = []
var _guide_future: Array[Dictionary] = []
var _initialized := false


func _ready() -> void:
	name = "InWorldOrigamiWorkbench"
	visible = false
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	_setup_in_world_stage()


func _setup_in_world_stage() -> void:
	if _initialized:
		return
	_initialized = true

	stage_root.name = "TabletopPaperStage"
	stage_root.scale = Vector3.ONE * STAGE_SCALE
	add_child(stage_root)

	sheet.position.y = LEVEL
	sheet.name = "Workpiece"
	sheet.history_cleared.connect(_clear_guide_history)
	sheet.before_edit.connect(_remember_guide)
	stage_root.add_child(sheet)

	marks.name = "OrigamiMarks"
	stage_root.add_child(marks)

	audio.embedded_mode = true
	add_child(audio)

	ui.embedded_mode = true
	add_child(ui)
	ui.setup(catalog)
	ui.action.connect(action)
	ui.visible = false

	_prepare_sparks()


func open_bench(ctx: Dictionary) -> void:
	if not _initialized:
		_setup_in_world_stage()
	_bench_context = ctx.duplicate(true)
	_pending_result = {}
	_completed_guide_id = ""
	_cancel()
	_clear_breath_3d()
	ui.clear_stamp()
	ui.clear_toast()
	breath_left = 0.0

	var bench_pos: Vector3 = ctx.get("bench_pos", Vector3.ZERO)
	stage_root.position = bench_pos + Vector3(0.0, 0.004, 0.0)
	stage_root.rotation = Vector3.ZERO
	stage_root.scale = Vector3.ONE * STAGE_SCALE

	var bkind: String = str(ctx.get("bench_kind", "table"))
	match bkind:
		"table": bench_label = "客厅茶几"
		"stone": bench_label = "河岸石台"
		"annex_2f": bench_label = "二楼钟表修补台"
		"annex_3f": bench_label = "三楼天窗露台石案"
		"school_table": bench_label = "学堂活动圆桌"
		_: bench_label = "青石草稿台"

	bench_label=str(ctx.get("label",bench_label))
	ui.allowed=ctx.get("patterns",[])
	var pref: String = str(ctx.get("preferred_material", "fire"))
	var fire_avail: int = int(ctx.get("fire_available", 0))
	var water_avail: int = int(ctx.get("wood_available", 0))
	var sound_avail: int = int(ctx.get("sound_available", 0))
	scissors_unlocked = bool(ctx.get("scissors_unlocked", false))
	fire_swallow_unlocked = bool(ctx.get("fire_swallow_unlocked", false))

	locked_properties.clear()
	if not bool(ctx.get("fire_manual", false)):
		locked_properties.append("fire")
	if not bool(ctx.get("wood_manual", false)):
		locked_properties.append("wood")
	if not bool(ctx.get("sound_manual", false)):
		locked_properties.append("sound")

	paper_stock = {
		"fire": maxi(0, fire_avail),
		"wood": maxi(0, water_avail),
		"sound": maxi(0, sound_avail),
	}
	if int(paper_stock.get(pref, 0)) <= 0:
		pref = "sound" if int(paper_stock.sound) > 0 else ("fire" if int(paper_stock.fire) > 0 else "wood")

	tool = "fold"
	mirror = false
	guide = -1
	step = 0
	_guide_backup = {}
	_clear_guide_history()

	if int(paper_stock.get(pref, 0)) > 0:
		paper_stock[pref] = int(paper_stock[pref]) - 1
		has_active_sheet = true
		sheet.visible = true
		sheet.reset_sheet(pref, "square")
	else:
		has_active_sheet = false
		sheet.visible = false

	is_open = true
	visible = true
	stage_root.visible = true
	ui.visible = true
	set_process(true)
	set_process_input(true)
	set_process_unhandled_input(true)

	var default_id: String = str(ctx.get("default_guide_id", ""))
	if not default_id.is_empty() and has_active_sheet and not (pref in locked_properties):
		var g_idx := find_guide_index(default_id)
		if g_idx >= 0 and str(catalog[g_idx].get("property", "")) == pref:
			select_guide(g_idx)

	refresh()
	audio.play_fx("sfx_paper_unseal", -9.0)
	if pref in locked_properties:ui.toast("折页未收录")


func close_without_craft() -> void:
	if not is_open:
		return
	_cancel()
	_clear_breath_3d()
	ui.clear_stamp()
	ui.clear_toast()
	breath_left = 0.0
	if has_active_sheet:
		paper_stock[sheet.paper_type] = int(paper_stock.get(sheet.paper_type, 0)) + 1
		has_active_sheet = false
		sheet.visible = false
	var info := {
		"cancelled": true,
		"fire_remaining": int(paper_stock.get("fire", 0)),
		"wood_remaining": int(paper_stock.get("wood", 0)),
		"sound_remaining": int(paper_stock.get("sound", 0)),
		"scissors_unlocked": scissors_unlocked,
	}
	_hide_bench()
	audio.play_fx("sfx_journal_close", -9.0)
	closed.emit(info)


func _hide_bench() -> void:
	auto_fold=false
	is_open = false
	visible = false
	stage_root.visible = false
	ui.visible = false
	marks.start(LEVEL, _age)
	marks.finish()
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)


func find_guide_index(id_str: String) -> int:
	for i in catalog.size():
		if str(catalog[i].get("id", "")) == id_str:
			return i
	return -1


func on_plane(screen: Vector2, local_height: float) -> Vector2:
	if host_camera == null:
		return Vector2(10.0, 10.0)
	var origin := host_camera.project_ray_origin(screen)
	var ray := host_camera.project_ray_normal(screen)
	if ray.y >= -0.00001:
		return Vector2(10.0, 10.0)
	var world_y := stage_root.global_position.y + local_height * STAGE_SCALE
	var world_pt := origin + ray * ((world_y - origin.y) / ray.y)
	var local_pt := stage_root.to_local(world_pt)
	return Vector2(local_pt.x, local_pt.z)


func _input(event: InputEvent) -> void:
	if not is_open or not ui.visible or auto_fold:
		return
	if event is InputEventKey and event.keycode == KEY_SHIFT and not event.echo and dragging:
		move_gesture(_cursor, event.pressed)
	elif event is InputEventMouseButton and not event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and dragging:
			if tool == "cut":
				move_gesture(on_plane(event.position, LEVEL + sheet.top_height()), event.shift_pressed)
			release_gesture()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and dragging:
		move_gesture(on_plane(event.position, LEVEL + sheet.top_height()), event.shift_pressed)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open or not ui.visible:
		return
	if auto_fold:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:action("exit_bench")
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.keycode
		var cmd: String = ACTIONS.get(code, "")
		if (code == KEY_Y and event.ctrl_pressed) or (code == KEY_Z and event.shift_pressed):
			cmd = "redo"
		if not cmd.is_empty():
			action(cmd)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if _busy():
				get_viewport().set_input_as_handled()
				return
			if has_active_sheet:
				begin_gesture(on_plane(event.position, LEVEL + sheet.top_height()), event.shift_pressed)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and not _busy() and tool in ["fold", "cut"]:
		_screen_valid = true
		_hover_at(on_plane(event.position, LEVEL + sheet.top_height()))


func _busy() -> bool:
	return commit_left > 0.0 or reverse_left > 0.0 or breath_left > 0.0 or sheet.in_motion()


func _clear_hover() -> void:
	hover_point = null
	_screen_valid = false
	sheet.hover(null)


func _hover_at(at: Vector2) -> void:
	_cursor = at
	var previous: Variant = hover_point
	hover_point = sheet.grab(at)
	if tool == "fold" and hover_point != null and hover_point != previous:
		for face: Dictionary in sheet.faces:
			if face.verts.has(hover_point):
				audio.corner_hover()
				break
	sheet.hover(hover_point if tool == "fold" else null)


func current_step() -> Dictionary:
	if guide >= 0 and step < catalog[guide].steps.size():
		return catalog[guide].steps[step]
	return {}


func _guide_endpoints(g: Dictionary, at: Vector2) -> Dictionary:
	if at.distance_to(g.a) <= GUIDE_GRAB:
		return {"a": g.a, "b": g.b}
	if g.get("mirror", false) and absf(g.a.x) > 0.01:
		var ma := Vector2(-g.a.x, g.a.y)
		var mb := Vector2(-g.b.x, g.b.y)
		if at.distance_to(ma) <= GUIDE_GRAB:
			return {"a": ma, "b": mb}
	return {}


func begin_gesture(at: Vector2, free := false) -> bool:
	if _busy() or dragging or not has_active_sheet or tool not in ["fold", "cut"] or not at.is_finite():
		return false
	var point: Variant = sheet.grab(at)
	var g := current_step()
	_guide_grip = Paper.Grip.SURFACE
	if not free and g.get("action") == tool and (tool == "cut" or mirror == g.mirror):
		var endpoints := _guide_endpoints(g, at)
		if not endpoints.is_empty() and (_guide_misses == 0 or tool != "fold" or _can_grab_anchor(endpoints.a)):
			point = endpoints.a
			_guide_grip = g.get("grip", Paper.Grip.SURFACE)
	if point == null:
		if tool != "cut" or not Paper.MAT_BOUNDS.grow(0.02).has_point(at):
			return false
		point = at
	_clear_hover()
	if guide >= 0:
		ui.clear_toast()
	start = point
	target = start
	_cursor = start
	_guide_goal = null
	_progress = 0.0
	_quality = 0.0
	_locked = false
	aligned_line = {}
	dragging = true
	_grip = _guide_grip
	if _first_gesture:
		_first_gesture = false
		_refresh_hud()
	_last_pointer_us = Time.get_ticks_usec()
	audio.play_fx("sfx_paper_touch", -12.0, randf_range(0.96, 1.06))
	return true


func move_gesture(at: Vector2, free := false, progress_override := -1.0) -> void:
	if not at.is_finite() or not dragging:
		return
	var now := Time.get_ticks_usec()
	_motion_speed = minf(2.25, _cursor.distance_to(at) / maxf(0.005, (now - _last_pointer_us) * 0.000001))
	_last_pointer_us = now
	_cursor = at
	var g := current_step()
	var endpoints := _guide_endpoints(g, start) if not free and g.get("action") == tool else {}
	if tool == "cut":
		if not endpoints.is_empty():
			at = at.lerp(endpoints.b, Paper.guide_pull(at.distance_to(endpoints.b)))
		target = at
		return
	var guided: bool = not endpoints.is_empty() and mirror == g.mirror
	var near_goal: bool = guided and at.distance_to(endpoints.b) <= Paper.GUIDE_ZONE
	at = sheet.clamp_drag_target(start, at, mirror, _grip)
	if at == start and target != start:
		var direction := (target - start).normalized()
		var travel := maxf(0.0, (_cursor - start).dot(direction))
		at = sheet.clamp_drag_target(start, start + direction * travel, mirror, _grip)
	if (at.distance_to(start) < Paper.PREVIEW_DISTANCE and target.distance_to(start) > Paper.PREVIEW_DISTANCE
			and _cursor.distance_to(start) > 2.5 * Paper.PREVIEW_DISTANCE):
		return
	aligned_line = {}
	_guide_goal = null
	if at.distance_to(start) < Paper.PREVIEW_DISTANCE:
		target = start
		_progress = 0.0
		_quality = 0.0
		_locked = false
		sheet.clear_preview()
		return
	var magnet := {"quality": 0.0, "point": at, "locked": false}
	if not free and (g.is_empty() or near_goal):
		magnet = sheet.snap(start, at, endpoints.get("b"), _grip)
		if magnet.point != at:
			var snapped := sheet.clamp_drag_target(start, magnet.point, mirror, _grip)
			if snapped.distance_to(magnet.point) > Paper.EPS:
				magnet = {"quality": 0.0, "point": at, "locked": false}
			else:
				magnet.point = snapped
	if magnet.locked and not _locked:
		audio.snap()
	_locked = magnet.locked
	if _locked:
		aligned_line = magnet.get("aligned_line", {})
	_quality = magnet.quality
	target = magnet.point
	if guided and target.distance_to(endpoints.b) <= GUIDE_SNAP:
		_quality = 1.0
	if near_goal and target.distance_to(endpoints.b) <= Paper.GUIDE_ZONE:
		var goal := sheet.clamp_drag_target(start, endpoints.b, mirror, _grip)
		if goal.distance_to(endpoints.b) <= Paper.EPS:
			_guide_goal = goal
	_progress = smoothstep(Paper.PREVIEW_DISTANCE, 0.055, target.distance_to(start))
	if progress_override >= 0.0:
		_progress = clampf(progress_override, 0.0, 1.0)
	sheet.preview_fold(start, target, _progress, mirror, _grip)


func release_gesture() -> void:
	if not dragging:
		return
	dragging = false
	_motion_speed = 0.0
	var delta := start.distance_to(target)
	if tool == "cut":
		if delta >= 0.04 - 0.00001 and sheet.cut_segment(start, target, true):
			audio.play_fx("sfx_scissors_snip", -6.0, randf_range(0.94, 1.06))
			var middle := (start + target) * 0.5
			burst(Vector3(middle.x, LEVEL + sheet.top_height(), middle.y), 14, "snip")
			_advance("cut")
			refresh()
		return
	if delta < sheet.release_distance(start, target, _grip) - 1e-8 or sheet.axis_segments(start, target, mirror, _grip).is_empty():
		aligned_line = {}
		sheet.clear_preview()
		return
	_commit_from = _progress
	_press_origin = target
	commit_left = COMMIT_TIME


func _settle() -> void:
	if _guide_goal != null:
		target = _guide_goal
		_quality = 1.0
		_guide_goal = null
	if sheet.commit_fold(start, target, _quality, mirror, _grip):
		iron_left = IRON_TIME
		sheet.set_iron(0.0)
		audio.iron(_quality)
		_advance("fold")
		refresh()
	else:
		sheet.clear_preview()
	_locked = false
	aligned_line = {}


func _cancel() -> void:
	if guide >= 0:
		ui.clear_toast()
	dragging = false
	commit_left = 0.0
	iron_left = 0.0
	_guide_goal = null
	_locked = false
	aligned_line = {}
	_motion_speed = 0.0
	sheet.finish_motion()
	sheet.clear_preview()
	sheet.set_iron(-1.0)
	_clear_hover()


func _set_tool(next: String) -> void:
	if next == "cut" and not scissors_unlocked:
		ui.toast("没有剪刀")
		return
	if next != tool:
		_cancel()
	tool = next
	sheet.visible = has_active_sheet


func select_guide(index: int) -> void:
	if index < -1 or index >= catalog.size() or (index>=0 and catalog[index].id not in ui.allowed):
		return
	_cancel()
	_completed_guide_id = ""
	if index >= 0 and index == guide and step > 0 and step < catalog[guide].steps.size():
		_guide_misses = 0
		_step_setup()
		refresh()
		return
	if index >= 0 and (sheet.folds.size() + sheet.cuts.size() > 0):
		_guide_backup = sheet.snapshot()
		_guide_backup.guide_state = _guide_state()
	guide = index
	step = 0
	if guide >= 0:
		var need_mat: String = catalog[guide].get("property", sheet.paper_type)
		if need_mat in locked_properties:
			guide = -1
			step = 0
			ui.toast("折页未收录")
			refresh()
			return
		if not has_active_sheet:
			if int(paper_stock.get(need_mat, 0)) <= 0:
				guide = -1
				step = 0
				ui.toast("缺少原纸")
				refresh()
				return
			paper_stock[need_mat] = int(paper_stock[need_mat]) - 1
			has_active_sheet = true
		elif sheet.paper_type != need_mat:
			if int(paper_stock.get(need_mat, 0)) > 0:
				paper_stock[sheet.paper_type] = int(paper_stock.get(sheet.paper_type, 0)) + 1
				paper_stock[need_mat] = int(paper_stock[need_mat]) - 1
			else:
				guide = -1
				step = 0
				ui.toast("缺少原纸")
				refresh()
				return
		_set_tool("fold")
		sheet.reset_sheet(need_mat, "square")
		sheet.visible = true
		audio.reset_combo()
		_step_setup()
		audio.play_fx("sfx_journal_open", -10.0)
	else:
		mirror = false
		audio.play_fx("sfx_journal_close", -10.0)
	refresh()


func _step_setup(restoring := false) -> void:
	var g := current_step()
	if g.is_empty():
		return
	if not restoring and g.has("material"):
		sheet.set_paper_type(g.material)
	if g.action in ["fold", "cut"]:
		_set_tool(g.action)
		if not restoring:
			mirror = g.get("mirror", false)


func _leave_guide(message := "自由折纸") -> void:
	guide = -1
	step = 0
	mirror = false
	_completed_guide_id = ""
	ui.toast(message)


func _can_grab_anchor(anchor: Vector2) -> bool:
	var point: Variant = sheet.grab(anchor)
	return point != null and anchor.distance_to(point) <= 0.075


func _guide_anchor_present(g: Dictionary) -> bool:
	return g.get("action") != "fold" or _can_grab_anchor(g.a) or (
			g.mirror and _can_grab_anchor(Vector2(-g.a.x, g.a.y)))


func _same_intent(a: Vector2, b: Vector2) -> bool:
	if start.distance_to(a) > 0.15:
		return false
	var expected := b - a
	var actual := target - start
	var length := expected.length()
	return (actual.length() >= 0.40 * length and actual.length() <= 1.85 * length
			and actual.normalized().dot(expected.normalized()) >= 0.55)


func _advance(event: String) -> void:
	if guide < 0:
		return
	var g := current_step()
	if g.is_empty():
		return
	var casual := false
	if event in ["fold", "cut"]:
		var matches: bool = event == g.action and (event == "cut" or mirror == g.mirror)
		var endpoints := _guide_endpoints(g, start) if matches else {}
		var accurate: bool = not endpoints.is_empty() and target.distance_to(endpoints.b) <= GUIDE_SNAP
		if matches and not accurate:
			casual = _same_intent(g.a, g.b) or (g.mirror and _same_intent(Vector2(-g.a.x, g.a.y), Vector2(-g.b.x, g.b.y)))
		if not accurate and not casual:
			if event == "fold":
				_guide_misses += 1
				if _guide_misses >= 2 or not _guide_anchor_present(g):
					_leave_guide("自由折纸　·　Z 撤销")
				else:
					ui.toast("折痕未对齐　·　Z 撤销")
			return
	elif event != g.action:
		return
	step += 1
	if step == catalog[guide].steps.size():
		mirror = false
		_completed_guide_id = str(catalog[guide].get("id", ""))
		audio.play_fx("mus_stinger_02_lantern_unveil", -16.0)
		if _completed_guide_id == "scissors" and not scissors_unlocked:
			scissors_unlocked = true
			ui.toast("已折出「锋利叶脉剪刀」· 按 Space 吹气成形带回手中")
	else:
		_step_setup()


func _guide_state() -> Dictionary:
	return {"guide": guide, "step": step, "mirror": mirror, "misses": _guide_misses}


func _clear_guide_history() -> void:
	_guide_past.clear()
	_guide_future.clear()


func _remember_guide() -> void:
	_guide_past.append(_guide_state())
	if _guide_past.size() > Paper.MAX_HISTORY:
		_guide_past.pop_front()
	_guide_future.clear()


func _restore_guide(st: Dictionary) -> void:
	guide = st.get("guide", -1)
	step = st.get("step", 0)
	_guide_misses = st.get("misses", 0)
	mirror = st.get("mirror", false)
	_completed_guide_id = ""
	_step_setup(true)


func _history(redo: bool) -> void:
	var ok := sheet.redo() if redo else sheet.undo()
	if ok:
		var source := _guide_future if redo else _guide_past
		var destination := _guide_past if redo else _guide_future
		if not source.is_empty():
			destination.append(_guide_state())
			_restore_guide(source.pop_back())
	elif not ok and not redo and not _guide_backup.is_empty():
		sheet.restore(_guide_backup)
		_restore_guide(_guide_backup.get("guide_state", {}))
		_guide_backup = {}
		ok = true
	if ok:
		audio.play_fx("sfx_paper_undo", -8.0, 1.10 if redo else 0.96)
		audio.reset_combo()


func _start_auto():
	if dragging or not has_active_sheet or sheet.paper_type in locked_properties:return
	if guide<0 or _guide_misses>0:
		# A free fold can return to the matching recipe without taking a second sheet.
		for idx in catalog.size():
			if catalog[idx].property==sheet.paper_type and catalog[idx].id in ui.allowed:
				guide=-1
				select_guide(idx)
				break
	if guide<0 or catalog[guide].id not in ui.allowed or catalog[guide].property!=sheet.paper_type:return
	if not _completed_guide_id.is_empty():
		_awaken()
		return
	auto_fold=true
	_auto_elapsed=0.
	_auto_step=-1
	_auto_retry=false
	_clear_hover()
	ui.clear_toast()
	_refresh_hud()

func _retry_auto():
	var idx:=guide
	if _auto_retry or idx<0:
		auto_fold=false
		_cancel()
		refresh()
		ui.toast("请重新选择折谱")
		return
	_auto_retry=true
	_auto_step=-1
	guide=-1
	select_guide(idx)

func _play_auto(delta:float):
	# Drive the same grab, preview, press and breath as a manual fold.
	if _busy():return
	var g:=current_step()
	if g.is_empty():
		_awaken()
		if breath_left<=0.:_retry_auto()
		return
	if not dragging:
		if step==_auto_step:
			_retry_auto()
			return
		_auto_step=step
		_auto_elapsed=0.
		tool=g.action
		mirror=bool(g.get("mirror",false))
		if not begin_gesture(g.a):
			_retry_auto()
			return
	_auto_elapsed+=delta
	var u:=smoothstep(0.,.225,_auto_elapsed)
	move_gesture(g.a.lerp(g.b,u),false,u)
	if u>=1.:release_gesture()

func action(id: String) -> void:
	if not is_open:
		return
	if id == "exit_bench":
		if breath_left > 0.0:
			return
		close_without_craft()
		return
	if auto_fold or breath_left>0.:return
	if id == "journal":
		if dragging:return
		if breath_left > 0.0:
			return
		var j_page := int(_bench_context.get("page",0))
		if "plane" in ui.allowed or "frog" in ui.allowed or "green_frog" in ui.allowed:
			j_page = 2 if sheet.paper_type=="fire" else 1
		open_journal_requested.emit(j_page)
		return
	if id == "badge":
		badge = not badge
		_refresh_hud()
		return
	if reverse_left > 0.0:
		if not (id in ["undo", "redo"]):
			return
		reverse_left = 0.0
	if commit_left > 0.0:
		commit_left = 0.0
		_settle()
	if id=="auto_fold":
		_start_auto()
		return
	if id.begins_with("guide:"):
		select_guide(int(id.get_slice(":", 1)))
		return
	if id == "mirror" and tool == "fold":
		mirror = not mirror
		if dragging:
			move_gesture(_cursor, Input.is_key_pressed(KEY_SHIFT))
		audio.play_fx("sfx_ui_card_equip", -13.0, 1.08 if mirror else 0.94)
		_refresh_hud()
		return
	_cancel()
	match id:
		"fold":
			_set_tool("fold")
			audio.play_fx("sfx_ui_card_equip", -10.0)
		"cut":
			_set_tool("fold" if tool == "cut" else "cut")
			audio.play_fx("sfx_ui_card_equip", -10.0)
		"fire", "wood", "sound":
			if sheet.paper_type == id:
				refresh()
				return
			if not sheet.folds.is_empty() or not sheet.cuts.is_empty():
				ui.toast("R 展开后换纸")
				refresh()
				return
			if int(paper_stock.get(id, 0)) <= 0:
				var p_lbl := "黑叶" if id == "sound" else ("暖焰原纸" if id == "fire" else "绿原叶")
				ui.toast("背包里暂无新的" + p_lbl)
				refresh()
				return
			paper_stock[sheet.paper_type] = int(paper_stock.get(sheet.paper_type, 0)) + 1
			paper_stock[id] = int(paper_stock[id]) - 1
			sheet.set_paper_type(id)
			guide = -1
			step = 0
			mirror = false
			_completed_guide_id = ""
			audio.set_paper_type(id)
			audio.select_paper(id)
			for idx in catalog.size():
				if catalog[idx].property==id and catalog[idx].id in ui.allowed:
					select_guide(idx)
					return
		"undo", "redo":
			_history(id == "redo")
		"flip":
			if sheet.flip_over():
				if guide >= 0:
					_leave_guide("翻到纸背自由折 · Z 可退回折谱")
				audio.play_fx("sfx_journal_flip", -8.0, 0.94)
		"unfold_last":
			if sheet.unfold_last():
				if guide >= 0:
					_leave_guide("已留下折痕 · Z 可退回折谱")
				audio.play_fx("sfx_paper_undo", -8.0, 1.06)
		"unfold":
			if not sheet.folds.is_empty():
				reverse_left = clampf(0.24 + 0.075 * sheet.folds.size(), 0.28, 0.92)
				sheet.unfold()
				_completed_guide_id = ""
				step=0
				if guide>=0:_step_setup()
				audio.play_fx("sfx_paper_undo", -6.0, 0.87)
		"awaken":
			_awaken()
		"left", "right":
			var mat_angle := 45.0 if id == "left" else -45.0
			if sheet.rotate_paper(-mat_angle):
				if guide >= 0:
					_leave_guide("旋转后可自由折 · Z 可退回折谱")
				audio.play_fx("sfx_paper_touch", -14.0, 1.04)
	refresh()


func _hints(part: Node) -> void:
	for key in ["aero", "spring", "cavity"]:
		part.mat.set_shader_parameter(key + "_hint", float(stats[key]))
	part.mat.set_shader_parameter("gold_tier", 1.0 if stats.craft_tier == "artisan" else 0.0)


func _resolve_live_soul(live_states: Array) -> Dictionary:
	if live_states.is_empty():
		return {}
	var compiled := Compiler.compile_local(stats, Compiler.summarize(live_states))
	if not _completed_guide_id.is_empty() and guide >= 0 and guide < catalog.size():
		var entry: Dictionary = catalog[guide]
		var arch: String = str(entry.get("archetype", ""))
		if not arch.is_empty() and Compiler.FORMS.has(arch):
			var f: Array = Compiler.FORMS[arch]
			compiled.archetype = arch
			compiled.name = entry.name
			compiled.commentary = f[3]
			compiled.locomotion = f[0]
			compiled.action = f[1]
	return compiled


func _map_to_ch1_item(soul: Dictionary) -> Dictionary:
	var arch: String = str(soul.get("archetype", ""))
	var prop: String = str(soul.get("property", sheet.paper_type))
	if prop == "sound":
		match arch:
			"sound_bird":
				return {"ch1_slot": 4, "ch1_item": 2, "ch1_kind": "sound_bird"}
			"sound_frog":
				return {"ch1_slot": 4, "ch1_item": 3, "ch1_kind": "sound_frog"}
			_:
				return {"ch1_slot": 4, "ch1_item": 1, "ch1_kind": "sound_chime"}
	if prop == "wood":
		match arch:
			"wood_scissors":
				return {"ch1_slot": 2, "ch1_item": 3, "ch1_kind": "scissors"}
			"wood_pad", "wood_shelter", "wood_walker":
				return {"ch1_slot": 2, "ch1_item": 2, "ch1_kind": "mini_pad"}
			_:
				return {"ch1_slot": 2, "ch1_item": 1, "ch1_kind": "mini_boat"}
	else:
		match arch:
			"fire_lantern":
				return {"ch1_slot": 1, "ch1_item": 3, "ch1_kind": "skylamp"}
			"fire_swallow":
				return {"ch1_slot": 1, "ch1_item": 4, "ch1_kind": "fire_swallow"}
			"fire_moth", "fire_dragon":
				return {"ch1_slot": 1, "ch1_item": 2, "ch1_kind": "moth"}
			_:
				return {"ch1_slot": 1, "ch1_item": 1, "ch1_kind": "lamp"}


func refresh() -> void:
	var previous: String = stats.get("craft_tier", "")
	if has_active_sheet:
		stats = Analyzer.analyze([{
			"faces": sheet.faces, "cuts": sheet.cuts, "folds": sheet.folds,
			"paper_type": sheet.paper_type, "paper_shape": sheet.paper_shape,
			"half_extents": sheet.half_extents, "sculpt_angles": sheet.sculpt_angles,
		}])
		if auto_fold:
			stats.craft_tier="clean"
			stats.tier_name="实用良品"
		_hints(sheet)
	else:
		stats = Analyzer.analyze([])
	if stats.craft_tier == "artisan" and previous != "artisan":
		audio.unlock(sheet.paper_type)
	_refresh_hud()


func _refresh_hud() -> void:
	audio.set_paper_type(sheet.paper_type)
	var instruction := ""
	var guide_complete := false
	if guide >= 0:
		var g := current_step()
		guide_complete = g.is_empty()
		instruction = g.text if not guide_complete else catalog[guide].name + "  ·  已折成，按 Space 吹气鼓起带回手中"
	elif tool == "cut":
		instruction = "用叶脉剪刀从纸边剪入 · 再按 2 切回折叠"
	elif _first_gesture and int(stats.get("fold_count", 0)) == 0:
		instruction = "直接拖起纸角折叠 · 左上可切换折谱 · Space 吹气鼓起带回手中"

	var live_states: Array = [{
		"faces": sheet.faces, "cuts": sheet.cuts, "folds": sheet.folds,
		"paper_type": sheet.paper_type, "paper_shape": sheet.paper_shape,
		"half_extents": sheet.half_extents, "sculpt_angles": sheet.sculpt_angles,
		"transform": Transform3D.IDENTITY,
	}] if has_active_sheet else []
	var live_soul := _resolve_live_soul(live_states)
	if guide>=0:live_soul["name"]=catalog[guide].name
	if auto_fold:instruction="自动折叠中" if not guide_complete else "吹气成形"
	ui.refresh({
		"auto_fold":auto_fold,
		"guide": guide, "step": step, "guide_complete": guide_complete, "instruction": instruction,
		"tool": tool, "material": sheet.paper_type, "bench_label": bench_label,
		"stats": stats, "live_soul": live_soul,
		"mirror": mirror, "has_active_sheet": has_active_sheet,
		"paper_stock": paper_stock.duplicate(), "scissors_unlocked": scissors_unlocked,
		"fire_swallow_unlocked": fire_swallow_unlocked,
		"locked_properties": locked_properties.duplicate(), "badge": badge,
	})


func _awaken() -> void:
	if breath_left > 0.0 or not has_active_sheet:
		return
	if int(stats.get("fold_count", 0)) == 0 and int(stats.get("cut_count", 0)) == 0:
		ui.toast("先折一道折痕")
		return

	var live_states: Array = [sheet.snapshot()]
	var soul := _resolve_live_soul(live_states)
	_breath_archetype = str(soul.get("archetype", ""))
	if _breath_archetype == "wood_scissors":
		scissors_unlocked = true

	if _completed_guide_id.is_empty() or _completed_guide_id not in ui.allowed:
		ui.toast("折纸尚未完成")
		return
	var mapped := _map_to_ch1_item(soul)
	_pending_result = {
		"pattern":_completed_guide_id,
		"property": str(soul.get("property", sheet.paper_type)),
		"archetype": _breath_archetype,
		"name": str(soul.get("name", stats.get("predicted_form", "折纸作品"))),
		"commentary": str(soul.get("commentary", "")),
		"craft_tier": str(stats.get("craft_tier", "clean")),
		"tier_name": str(stats.get("tier_name", "实用良品")),
		"buff_multiplier": float(soul.get("buff_multiplier", 1.0)),
		"ch1_slot": int(mapped.ch1_slot),
		"ch1_item": int(mapped.ch1_item),
		"ch1_kind": str(mapped.ch1_kind),
		"fire_remaining": int(paper_stock.get("fire", 0)),
		"wood_remaining": int(paper_stock.get("wood", 0)),
		"sound_remaining": int(paper_stock.get("sound", 0)),
		"scissors_unlocked": scissors_unlocked,
		"stats": stats.duplicate(true),
	}

	_breath_records.clear()
	var bounds: AABB = sheet.mesh_instance.mesh.get_aabb()
	var world_bounds: AABB = sheet.transform * bounds
	_breath_records.append({"node": sheet, "original": sheet.transform})
	sheet.mat.set_shader_parameter("breath_center", Vector2(bounds.get_center().x, bounds.get_center().z))
	sheet.set_awakening(true)
	_center = world_bounds.get_center()

	_clear_breath_3d()
	if not _breath_archetype.is_empty():
		if asset_builder.is_valid():
			var custom: Variant = asset_builder.call(_breath_archetype, str(soul.get("property", sheet.paper_type)))
			if custom is Node3D:
				_breath_3d = custom
		if _breath_3d == null:
			var built := Volumetric.build_for(_breath_archetype, stats, sheet.mesh_instance.material_override)
			if not built.is_empty():
				_breath_3d = built.node
		if _breath_3d != null:
			_breath_3d_base_pos = Vector3(_center.x, LEVEL + 0.012, _center.z)
			_breath_3d.position = _breath_3d_base_pos
			_breath_3d.scale = Vector3(1.0, 0.05, 1.0)
			_breath_3d.visible = false
			stage_root.add_child(_breath_3d)

	breath_left = BREATH_TIME
	marks.start(LEVEL, _age)
	marks.finish()
	burst(_center + Vector3.UP * 0.035, 64, "breath")
	audio.awaken(sheet.paper_type)
	ui.stamp(str(stats.get("tier_name", "实用良品")), str(soul.get("name", "折纸作品")))


func _clear_breath_3d() -> void:
	if is_instance_valid(_breath_3d):
		_breath_3d.queue_free()
	_breath_3d = null


func _breath(delta: float) -> void:
	breath_left = maxf(0.0, breath_left - delta)
	if breath_left <= 0.0:
		_finish_craft_handover()
		return
	var t := BREATH_TIME - breath_left
	var sm_t := floorf(t * 15.0) / 15.0
	var envelope := smoothstep(0.0, 0.28, sm_t) * smoothstep(0.0, 0.24, breath_left)
	var puff := sin(PI * clampf(sm_t / 0.44, 0.0, 1.0))
	if is_instance_valid(_breath_3d) and sm_t >= 0.24:
		var pop := clampf((sm_t - 0.24) / 0.48, 0.0, 1.0)
		var bounce := 1.0 + 0.14 * sin(pop * PI) * (1.0 - pop * 0.5)
		var lift_h := 0.062 * smoothstep(0.0, 1.0, pop) + 0.014 * sin(sm_t * 6.0)
		for record in _breath_records:
			record.node.visible = false
		_breath_3d.visible = true
		_breath_3d.position = _breath_3d_base_pos + Vector3.UP * lift_h
		_breath_3d.scale = Vector3(lerpf(0.86, 1.0, pop) * bounce, lerpf(0.08, 1.0, smoothstep(0.0, 1.0, pop)) * bounce, lerpf(0.86, 1.0, pop) * bounce)
		_breath_3d.rotation.y = 0.28 * sin(sm_t * 2.4)
		return
	var lift := (0.068 + 0.025 * sin(sm_t * 7.2)) * envelope - 0.008 * puff
	var wave := Basis(Vector3.BACK, 0.075 * sin(sm_t * 4.5) * envelope) * Basis(Vector3.RIGHT, 0.088 * cos(sm_t * 7.0) * envelope)
	wave = wave.scaled(Vector3(1.0 + 0.04 * puff, 1.0 + 0.11 * envelope, 1.0 + 0.035 * puff))
	var warp := Transform3D(wave, _center + Vector3.UP * lift - wave * _center)
	for record in _breath_records:
		record.node.transform = warp * record.original
		record.node.mat.set_shader_parameter("breath", clampf(0.75 * envelope + 0.42 * puff, 0.0, 1.0))
		record.node.mat.set_shader_parameter("breath_phase", sm_t * 7.2)


func _finish_craft_handover() -> void:
	_clear_breath_3d()
	for record in _breath_records:
		record.node.transform = record.original
		record.node.mat.set_shader_parameter("breath", 0.0)
		record.node.set_awakening(false)
	_breath_records.clear()
	breath_left = 0.0
	has_active_sheet = false
	sheet.visible = false

	var result := _pending_result.duplicate(true)
	_pending_result = {}
	_hide_bench()
	crafted.emit(result)


func _draw_marks() -> void:
	marks.start(LEVEL + sheet.top_height(), _age)
	if breath_left > 0.0 or reverse_left > 0.0 or sheet.in_motion() or not has_active_sheet:
		marks.finish()
		return
	var g := current_step()
	if dragging or commit_left > 0.0:
		if not g.is_empty() and g.action == tool:
			if tool == "fold":
				marks.axes(sheet.axis_segments(g.a, g.b, g.mirror, g.grip), false, 0.85)
				marks.arrow(g.a, g.b, 0.72 if start.distance_to(target) < Paper.PREVIEW_DISTANCE else 0.62)
				if g.mirror and absf(g.a.x) > 0.01:
					marks.target(Vector2(-g.b.x, g.b.y), 0.88)
			elif tool == "cut":
				marks.cut_line(g.a, g.b, 0.80)
				marks.target(g.b, 0.92)
		if tool == "cut":
			marks.cut_line(start, target)
			marks.scissors(target, target - start)
		elif start.distance_to(target) >= Paper.PREVIEW_DISTANCE:
			marks.axes(sheet.axis_segments(start, target, mirror, _grip), _locked)
			if not aligned_line.is_empty():
				marks.alignment(aligned_line.a, aligned_line.b)
			marks.target(target)
			if mirror and absf(target.x - sheet.mirror_center_x()) > 0.01:
				marks.target(sheet.mirrored(target))
		else:
			marks.handle(start)
	else:
		if not g.is_empty() and g.action == tool:
			if tool == "fold":
				marks.axes(sheet.axis_segments(g.a, g.b, g.mirror, g.grip), true)
				var paired: bool = g.mirror and absf(g.a.x) > 0.01
				var other := Vector2(-g.a.x, g.a.y)
				if paired and _guide_misses > 0 and not _can_grab_anchor(g.a):
					marks.arrow(other, Vector2(-g.b.x, g.b.y))
				else:
					marks.arrow(g.a, g.b)
					if paired and (_guide_misses == 0 or _can_grab_anchor(other)):
						marks.handle(other, true)
			elif tool == "cut":
				marks.cut_line(g.a, g.b)
				marks.handle(g.a, true)
				marks.target(g.b)
		if tool == "cut" and _screen_valid and absf(_cursor.x) < 0.58 and absf(_cursor.y) < 0.57:
			marks.scissors(_cursor, Vector2.ZERO)
		elif hover_point != null:
			marks.handle(hover_point)
	marks.finish()


func _prepare_sparks() -> void:
	_spark_mesh.size = Vector3.ONE
	for hex in ["f4cb7c", "fff2d2", "7fd2c1", "bfeae0"]:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(hex)
		m.emission_enabled = true
		m.emission = Color(hex)
		m.emission_energy_multiplier = 1.05
		_spark_materials.append(m)


func burst(point: Vector3, count: int, style: String) -> void:
	var is_water := sheet.paper_type == "wood"
	var breath := style == "breath"
	for i in count:
		var body := MeshInstance3D.new()
		body.mesh = _spark_mesh
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.material_override = _spark_materials[(2 + (i % 2)) if is_water else (i % 2)]
		var dir := Vector2.from_angle(TAU * randf())
		var spread := 0.44 if breath else 0.16
		var velocity := Vector3(dir.x, randf_range(0.55, 1.5), dir.y) * randf_range(0.35, 1.0) * spread
		var size := randf_range(0.0024, 0.0068)
		body.position = point
		if breath:
			body.position += Vector3(dir.x, 0.12, dir.y) * randf_range(0.014, 0.18)
		var dims := Vector3(size, size * 0.36, size * 1.6)
		body.scale = dims
		body.rotation = Vector3(randf(), randf(), randf()) * PI
		stage_root.add_child(body)
		_sparks.append({"node": body, "velocity": velocity, "duration": randf_range(0.45, 1.1) if breath else 0.4,
			"age": 0.0, "spin": Vector3(randf(), randf(), randf()) * 12.0, "size": dims,
			"gravity": 0.55 if breath else 1.1, "swirl": 1.9 if breath else 0.0, "origin": point})


func _particles(delta: float) -> void:
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s.age += delta
		var u: float = s.age / s.duration
		if u >= 1.0:
			s.node.queue_free()
			_sparks.remove_at(i)
		else:
			s.velocity.y -= s.gravity * delta
			if s.swirl > 0.0:
				s.node.position = s.origin + (s.node.position - s.origin).rotated(Vector3.UP, delta * s.swirl)
				s.velocity = s.velocity.rotated(Vector3.UP, delta * s.swirl)
			s.node.position += s.velocity * delta
			s.node.position.y = maxf(s.node.position.y, LEVEL + 0.001)
			s.node.rotation += s.spin * delta
			s.node.scale = s.size * maxf(0.001, 1.0 - smoothstep(0.36, 1.0, u))


func _process(delta: float) -> void:
	if not is_open:
		return
	_age += delta
	if breath_left > 0.0:
		_breath(delta)
		_particles(delta)
		return
	if reverse_left > 0.0:
		reverse_left = maxf(0.0, reverse_left - delta)
	if iron_left > 0.0:
		iron_left = maxf(0.0, iron_left - delta)
		sheet.set_iron(1.0 - iron_left / IRON_TIME if iron_left > 0.0 else -1.0)
	if commit_left > 0.0:
		commit_left = maxf(0.0, commit_left - delta)
		if commit_left == 0.0:
			_settle()
		else:
			var u := 1.0 - commit_left / COMMIT_TIME
			if _guide_goal != null:
				var press := _press_origin.lerp(_guide_goal, smoothstep(0.0, 1.0, u))
				var supported := sheet.clamp_drag_target(start, press, mirror, _grip)
				if supported != start:
					target = supported
			var arch := _commit_from * pow(1.0 - u, 2.2)
			sheet.preview_fold(start, target, arch, mirror, _grip)
	if auto_fold:_play_auto(delta)
	audio.drag(_motion_speed if dragging and tool == "fold" else 0.0)
	_motion_speed = move_toward(_motion_speed, 0.0, delta * 11.0)
	_particles(delta)
	_draw_marks()


func qa_run_guide(guide_id: String) -> bool:
	var idx := find_guide_index(guide_id)
	if idx < 0:
		return false
	select_guide(idx)
	if guide != idx:
		return false
	var entry: Dictionary = catalog[idx]
	for _k in entry.steps.size():
		var g := current_step()
		if g.is_empty():
			break
		if g.action == "fold":
			mirror = bool(g.get("mirror", false))
			if begin_gesture(g.a, false):
				move_gesture(g.b, false, 1.0)
				release_gesture()
				if commit_left > 0.0:
					commit_left = 0.0
					_settle()
		elif g.action == "cut":
			if begin_gesture(g.a, false):
				move_gesture(g.b, false)
				release_gesture()
	refresh()
	return _completed_guide_id == guide_id


func qa_trigger_awaken() -> void:
	_awaken()
