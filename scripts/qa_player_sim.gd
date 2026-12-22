extends Node
## Godot --path . -- --qa-player
## Use the normal viewport, GUI, input handlers and physics polling. Scene state
## is only observed here. No recipe, gesture, command or pilot method is called.
const OUT := "res://qa_shots/round4/"
const ROUND5 := "res://qa_shots/round5/"
const ROUND6 := "res://qa_shots/round6/"
const ROUND7 := "res://qa_shots/round7/"
const ROUND8 := "res://qa_shots/round8/"
const ROUND9 := "res://qa_shots/round9/"
const ROUND10 := "res://qa_shots/round10/"
const V2 := "res://qa_shots/v2_p1/"
const P2 := "res://qa_shots/v2_p2/"
const RES := Vector2i(1920,1080)
const TEST_POINTER := 8
const Sheet := preload("res://scripts/paper_sheet.gd")
const GeometryQA := preload("res://scripts/qa_geometry.gd")
const Journal := preload("res://scripts/codex_store.gd")
const RuntimeLog := preload("res://scripts/qa_runtime_log.gd")

var desk: Node
var game: Node
var _log := RuntimeLog.new()
var _start_ms := 0
var _v2_start_ms := 0
var _sculpt_only := false
var _done := false
var _checks := {}
var _observed := {}
var _failures: Array[String] = []
var _stuck: Array[String] = []
var _shots: Array[String] = []
var _shot_paths := {}
var _lantern_id := ""
var _events := {"InputEventKey":0,"InputEventMouseMotion":0,"InputEventMouseButton":0}
var _keys: Array[String] = []
var _pointer := Vector2.ZERO
var _held := false

func _check(label: String, ok: bool) -> bool:
	_checks[label] = ok
	if not ok:
		_failures.append(label)
		print("PLAYER_CHECK_FAILED ",label)
	return ok

func _process(_delta: float) -> void:
	# Keep the original rounds' watchdog, then bound the extra flight and craft separately.
	var start := _v2_start_ms if _v2_start_ms else _start_ms
	var budget := 45000 if _v2_start_ms else 90000
	if not _done and start>0 and Time.get_ticks_msec()-start>budget:
		_stuck.append("watchdog")
		_check("watchdog",false)
		_finish()

func _until(label: String, condition: Callable, timeout_ms := 3000) -> bool:
	var deadline := Time.get_ticks_msec()+timeout_ms
	while not condition.call():
		if _done or Time.get_ticks_msec()>=deadline:
			_stuck.append(label)
			return _check(label,false)
		await get_tree().process_frame
	return _check(label,true)

func _input(event: InputEvent) -> void:
	# Desktop pointer motion arriving between two simulated samples must
	# not change the last point of a cut or move a button's hover target.
	if event is InputEventMouse and event.device!=TEST_POINTER:
		get_viewport().set_input_as_handled()

func _send(event: InputEventFromWindow) -> void:
	event.window_id = get_window().get_window_id()
	if event is InputEventMouse:
		event.device = TEST_POINTER
	_events[event.get_class()] += 1
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.shift_pressed = down if code==KEY_SHIFT else Input.is_key_pressed(KEY_SHIFT)
	event.ctrl_pressed = down if code==KEY_CTRL else Input.is_key_pressed(KEY_CTRL)
	event.alt_pressed = down if code==KEY_ALT else Input.is_key_pressed(KEY_ALT)
	if down:
		_keys.append(OS.get_keycode_string(code))
	_send(event)

func _tap(code: Key) -> void:
	_key(code,true)
	await get_tree().process_frame
	_key(code,false)
	await get_tree().process_frame

func _move_to(screen: Vector2, orbit := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = screen
	event.global_position = screen
	event.relative = screen-_pointer
	event.screen_relative = event.relative
	event.alt_pressed = Input.is_key_pressed(KEY_ALT)
	event.shift_pressed = Input.is_key_pressed(KEY_SHIFT)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if _held else 0
	if orbit:
		event.button_mask = MOUSE_BUTTON_MASK_RIGHT
	_pointer = screen
	_send(event)

func _left(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = _pointer
	event.global_position = _pointer
	event.button_index = MOUSE_BUTTON_LEFT
	event.alt_pressed = Input.is_key_pressed(KEY_ALT)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	_held = down
	_send(event)

func _screen(p: Vector2) -> Vector2:
	var at := Vector3(p.x,desk.LEVEL+desk.sheet.top_height(),p.y)
	return desk.camera.unproject_position(at)

func _click(item: Control) -> void:
	_move_to(item.get_global_rect().get_center())
	await get_tree().process_frame
	_left(true)
	await get_tree().process_frame
	_left(false)
	await get_tree().process_frame

func _drag(a: Vector2, b: Vector2, inspect := Callable()) -> void:
	var start := _screen(a)
	var end := _screen(b)
	_move_to(start)
	await get_tree().process_frame
	_left(true)
	await get_tree().process_frame
	for i in range(1,17):
		_move_to(start.lerp(end,smoothstep(0.,16.,float(i))))
		await get_tree().process_frame
	if inspect.is_valid():
		inspect.call()
	_left(false)
	await get_tree().process_frame

func _fold(label: String, a: Vector2, b: Vector2, check_chord := false) -> void:
	await _drag(a,b)
	await _fold_result(label,check_chord)

func _fold_result(label: String, check_chord := false) -> void:
	if check_chord:
		var pitch: float = desk.audio.CHIME_PITCHES[desk.audio._combo]
		var overtone: Array = {"fire":["sfx_gather_fire_wisps",-22.,0.],"water":["sfx_hint_water",-21.,0.],
				"cardstock":["sfx_item_place",-18.,.86]}[desk.sheet.paper_type]
		await _until(label+"_overtone",func(): return (_playing("sfx_paper_crease_iron",-9.+desk.audio._material_gain)
				and _playing(overtone[0],overtone[1],overtone[2])),1500)
		await _until(label+"_chime",func(): return _playing("sfx_paper_peek_chime",-9.,pitch),1200)
	await _until(label+"_settled",func(): return not desk.dragging and desk.commit_left<=0. and desk.iron_left<=0.)
	await RenderingServer.frame_post_draw

func _guide_drag(a: Vector2, b: Vector2) -> void:
	# Cross the old 58 mm snap boundary on the first mirrored lantern fold.
	_move_to(_screen(a))
	await get_tree().process_frame
	_left(true)
	await get_tree().process_frame
	var rim := b + b.direction_to(a)*.068
	var last := a
	var largest := 0.0
	var largest_near := 0.0
	for i in range(1,34):
		var p := a.lerp(rim,i/16.0) if i<=16 else rim.lerp(b,(i-16)/17.0)
		_move_to(_screen(p))
		await get_tree().process_frame
		var tip := GeometryQA.mesh_corner(desk.sheet,Vector2.RIGHT)
		var xz := Vector2(tip.x,tip.z)
		var jump := last.distance_to(xz) if tip.is_finite() and last.is_finite() else INF
		largest = maxf(largest,jump)
		if i>16:
			largest_near = maxf(largest_near,jump)
		last = xz
	_observed.guide_max_step_mm = largest*1000.0
	_observed.guide_zone_max_step_mm = largest_near*1000.0
	_check("guide_continuity_4mm",largest<=.025 and largest_near<.012 and desk.dragging and desk.guide==3)
	_left(false)
	await get_tree().process_frame

func _cursor_overlay() -> CanvasLayer:
	# Hardware cursors are absent from viewport readback. Show the actual event
	# hotspot in both frames, independent of the snapped target and the mesh.
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.offset = _pointer
	add_child(layer)
	var arrow := Polygon2D.new()
	arrow.polygon = PackedVector2Array([Vector2.ZERO,Vector2(0,20),Vector2(5,15),
			Vector2(9,24),Vector2(13,22),Vector2(9,14),Vector2(16,14)])
	layer.add_child(arrow)
	var outline := Line2D.new()
	outline.points = arrow.polygon
	outline.closed = true
	outline.width = 1.5
	outline.default_color = Color(.1,.07,.05)
	outline.antialiased = true
	layer.add_child(outline)
	return layer

func _finger_tracking(corner: Vector2) -> void:
	_move_to(_screen(corner))
	await get_tree().process_frame
	_left(true)
	await get_tree().process_frame
	var last := corner
	var tip := Vector3.INF
	var max_step := 0.0
	var valid := true
	# Sample the first 8 mm separately, then finish a uniform 24-step sweep.
	for i in range(25):
		var p := corner.move_toward(Vector2.ZERO,.008) if i==0 else corner.lerp(Vector2.ZERO,i/24.0)
		_move_to(_screen(p))
		await get_tree().process_frame
		tip = GeometryQA.mesh_corner(desk.sheet,Vector2.ZERO)
		valid = valid and desk.dragging and desk.sheet._temporary and tip.is_finite()
		var xz := Vector2(tip.x,tip.z)
		if i==0:
			_check("live_preview_8mm",valid and xz.distance_to(p)<.002 and tip.y>0.)
		if tip.is_finite():
			max_step = maxf(max_step,last.distance_to(xz))
			last = xz
	_observed.freeform_max_step_mm = max_step*1000.0
	_observed.max_step_jump_mm = maxf(_observed.freeform_max_step_mm,_observed.guide_max_step_mm)
	_check("max_step_jump_mm",valid and _observed.max_step_jump_mm<=25.)
	var error := INF
	if tip.is_finite():
		var world: Vector3 = desk.sheet.mesh_instance.to_global(tip)
		error = desk.camera.unproject_position(world).distance_to(_pointer)
	_observed.finger_tracking_px = error
	_check("finger_tracking_px",valid and error<14.0)
	var cursor := _cursor_overlay()
	await _capture("mid_drag_wysiwyg.png",ROUND6)
	_check("drag_marks_visible",desk.marks.is_visible_in_tree() and desk.marks.mesh.get_surface_count()>0
			and desk.marks._material.no_depth_test)
	_left(false)
	await _until("first_pressed_flat",func(): return not desk.dragging and desk.commit_left<=0.)
	await _capture("after_release_wysiwyg.png",ROUND6)
	cursor.queue_free()
	var flat := GeometryQA.mesh_corner(desk.sheet,Vector2.ZERO)
	_observed.release_shift_mm = last.distance_to(Vector2(flat.x,flat.z))*1000.0
	_check("release_shift_mm",valid and flat.is_finite() and _observed.release_shift_mm<1.)
	await _fold_result("first")

func _vertex(at: Vector2) -> bool:
	for face: Dictionary in desk.sheet.faces:
		for p: Vector2 in face.verts:
			if p.distance_to(at)<.002:
				return true
	return false

func _welcome() -> void:
	await RenderingServer.frame_post_draw
	var ui: CanvasLayer = desk.ui
	_observed.welcome = ui._data.instruction
	_check("welcome_visible",ui.visible and ui._canvas.is_visible_in_tree() and desk._first_gesture and
		desk.stats.fold_count==0 and desk.stats.cut_count==0 and game.codex.entries.is_empty() and
		_observed.welcome.contains("拖起纸角自由折纸"))
	await _tap(KEY_F1)
	var first: bool = desk.badge
	await _tap(KEY_F1)
	_check("f1_double_tap",first and desk.badge and desk.sheet.paper_type=="fire")
	_key(KEY_SHIFT,true)
	await _tap(KEY_F1)
	_key(KEY_SHIFT,false)
	_check("shift_f1_collapses",not desk.badge)
	await _click(ui._buttons.badge)
	_check("seal_header_expands",desk.badge)
	for choice in [[KEY_F2,"water","sfx_acquire_water_paper",-10.],
			[KEY_F3,"cardstock","sfx_quilt_settle",-9.],[KEY_F1,"fire","sfx_acquire_fire_paper",-10.]]:
		await _tap(choice[0])
		_check("switch_"+choice[1],desk.sheet.paper_type==choice[1] and
				desk.audio._paper_type==choice[1] and _playing(choice[2],choice[3]))

func _playing(clip: String, db: float, pitch := 0.) -> bool:
	for voice: AudioStreamPlayer in desk.audio._voices:
		if voice.playing and voice.stream==desk.audio._clips.get(clip) and is_equal_approx(voice.volume_db,db):
			if pitch==0. or is_equal_approx(voice.pitch_scale,pitch):
				return true
	return false

func _launch(label: String) -> bool:
	await _tap(KEY_SPACE)
	_check(label+"_ceremony",game.mode=="breath" and not desk.marks.is_visible_in_tree())
	return await _until(label+"_play",func(): return (game.mode=="play" and is_instance_valid(game.actor)
			and not desk.marks.is_visible_in_tree()),8500)

func _return_to_desk(label: String) -> bool:
	await _tap(KEY_R)
	return await _until(label+"_return",func(): return game.mode=="desk" and desk.ui.visible and not is_instance_valid(game.actor))

func _blank() -> bool:
	_check("fresh_blank",desk.stats.part_count==1 and desk.stats.fold_count==0 and desk.stats.cut_count==0)
	if not await _launch("blank"):
		return false
	var art: Node = game.actor.art
	_observed.blank_name = game.soul.name
	_check("runaway_sheet",game.soul.name=="逃跑空白纸" and game.soul.archetype=="creature" and
			game.soul.locomotion=="GLIDE" and game.soul.action=="WIND_BLOW" and game.soul.quirk=="wobble_left" and
			game.soul.living_parts==["paper_eyes"] and game.soul.commentary=="还没来得及折呢，我就先借晚风溜出来透气啦！")
	_check("blank_eyes_no_wings",art._eyes.size()==2 and art._wings.is_empty() and
			art._hull[0].mesh.get_aabb().size.y<.01)
	await _until("blank_flying",func(): return game.actor.age>.6 and game.actor.position.y>.15)
	_check("blank_no_errors",_log.errors==0)
	return await _return_to_desk("blank")

func _lantern() -> bool:
	await _click(desk.ui._buttons.picker)
	var item: Button = desk.ui._buttons["guide:3"]
	if not _check("lantern_picker",item.is_visible_in_tree()):
		return false
	await _click(item)
	_observed.selected_guide = desk.guide
	_check("lantern_selected",desk.guide==3 and desk.step==0 and desk.mirror)
	var steps := [[Vector2(.39,-.39),Vector2(.14,-.14)],[Vector2(.39,.39),Vector2(.14,.14)],
			[Vector2(.39,0.),Vector2(.17,0.)]]
	for i in steps.size():
		var label := "right_guide_%d"%(i+1)
		if i==0:
			await _guide_drag(steps[i][0],steps[i][1])
			await _fold_result(label,true)
		else:
			await _fold(label,steps[i][0],steps[i][1],true)
		_observed[label] = {"guide":desk.guide,"step":desk.step,"folds":desk.sheet.folds.size()}
		if not _check(label,desk.guide==3 and desk.step==i+1 and desk.sheet.folds.size()==i+1 and
				desk.sheet.folds.back().mirror and desk.sheet.folds.back().target.distance_to(steps[i][1])<.002):
			return false
	_observed.lantern_form = desk.stats.predicted_form
	_check("lantern_appraisal",desk.stats.predicted_form=="暖焰小灯笼")
	if not await _launch("lantern"):
		return false
	var actor: Node = game.actor
	_lantern_id = game.soul.structure_id
	if not _check("lantern_soul",game.soul.archetype=="lantern" and game.soul.locomotion=="HOVER_LIFT" and game.soul.action=="LIGHT_AURA"):
		return false
	var basket := actor.art.find_child("OctagonalLanternBasket",true,false) as MeshInstance3D
	var tassel := actor.art.find_child("LanternTassel",true,false) as Node3D
	var aura := actor.art.find_child("LanternLight",true,false) as OmniLight3D
	if not _check("lantern_details",basket!=null and tassel!=null and aura!=null and actor.art._aura==aura and
			actor.art.find_child("EmberMotes",true,false)!=null):
		return false
	var stock := basket.material_override as StandardMaterial3D
	_check("lantern_paper_glow",stock!=null and stock.emission_enabled and is_equal_approx(stock.emission_energy_multiplier,.42))
	var swing := tassel.rotation
	if not await _until("lantern_over_creek",func(): return actor.position.z< -8.4 and absf(actor.position.x)<2.3 and actor.position.y>.8,10000):
		return false
	_check("lantern_sway",not tassel.rotation.is_equal_approx(swing) and absf(aura.light_energy-2.45)<.23)
	_check("night_crickets",desk.audio._crickets.playing and desk.audio._crickets.stream.loop and
			absf(desk.audio._crickets.volume_db+24.5)<.1)
	await _tap(KEY_SPACE)
	await _until("aura_bloom",func(): return actor.controlled and actor._boost>0. and aura.light_energy>3.55,1000)
	_observed.lantern_bloom = snappedf(aura.light_energy,.001)
	_check("aura_sound",_playing("sfx_paper_peek_chime",-9.5,1.26) and _playing("sfx_hint_fire",-18.))
	await _until("lantern_backlit",func(): return actor.art._recoil<.71 and stock.emission_energy_multiplier>.9,1000)
	await _capture("lantern_flight.png",ROUND5)
	await _until("lantern_lit_lighthouse",func(): return game.arena.objectives.lighthouse_lit,12500)
	_observed.lantern_distance_m = snappedf(actor.distance_m,.001)
	await _tap(KEY_E)
	_check("lantern_saved",game.codex.entries.size()==1 and game.codex.find_work(_lantern_id)==0)
	return await _return_to_desk("lantern")

func _spinner() -> bool:
	await _tap(KEY_N)
	_check("fresh_fire",desk.sheet.paper_type=="fire" and desk.stats.fold_count==0 and desk.stats.cut_count==0)
	await _tap(KEY_2)
	await _drag(Vector2(0,.39),Vector2(0,.06))
	await _drag(Vector2(0,-.39),Vector2(0,-.06))
	_check("spinner_slits",desk.stats.cut_count==2 and not desk.dragging)
	await _tap(KEY_1)
	await _fold("lower_flap",Vector2(-.39,.39),Vector2(-.39,.13))
	await _fold("upper_flap",Vector2(.39,-.39),Vector2(.39,-.13))
	_observed.spinner_folds = desk.stats.fold_count
	_observed.spinner_cuts = desk.stats.cut_count
	_observed.spinner_spring = snappedf(desk.stats.spring,.001)
	_check("opposite_flaps",desk.stats.fold_count==2 and not _vertex(Vector2(-.39,.39)) and
			not _vertex(Vector2(.39,-.39)) and _vertex(Vector2(-.39,-.39)) and _vertex(Vector2(.39,.39)))
	if not await _launch("spinner"):
		return false
	var actor: Node = game.actor
	if not _check("spinner_soul",game.soul.locomotion=="SPIN_WHIRL" and game.soul.action=="WIND_BLOW"):
		return false
	_observed.spinner_name = game.soul.name
	var chase := Vector3(1.18,0.,1.92).normalized()
	if not await _until("spinner_glide",func(): return (actor.position.z< -3.1 and actor.position.y>.4
			and actor.global_basis.z.dot(chase)>.84),7000):
		return false
	var before: Vector3 = actor.position
	var yaw: float = actor.rotation.y
	await _tap(KEY_SPACE)
	await _until("spinner_gust",func(): return actor.controlled and actor._boost>.8 and actor.velocity.y>1.,1000)
	await _until("spinner_lift",func(): return actor.position.y>before.y+.23 and actor.position.z<before.z-.12,1500)
	_check("spinner_whirl",absf(angle_difference(yaw,actor.rotation.y))>.45 and
			desk.camera.is_position_in_frustum(actor.global_position))
	await _until("spinner_facing_camera",func(): return -actor.global_basis.z.dot(chase)>.91,1000)
	await _capture("kirigami_spinner.png",ROUND5)
	await _until("spinner_keeps_moving",func(): return actor.position.z<before.z-2. and actor.position.y>.4,3600)
	_observed.spinner_distance_m = snappedf(actor.distance_m,.001)
	return await _return_to_desk("spinner")

func _paper() -> void:
	for kind in ["water","cardstock"]:
		await _tap(KEY_N)
		await _tap(KEY_F2 if kind=="water" else KEY_F3)
		await _fold(kind+"_crease",Vector2(-.39,-.39),Vector2.ZERO,true)
	await _tap(KEY_F1)
	await _tap(KEY_N)
	var ui: CanvasLayer = desk.ui
	var corner := Vector2(-.39,-.39)
	_move_to(_screen(corner))
	await RenderingServer.frame_post_draw
	_check("hover_lift",desk.hover_point!=null and desk.hover_point.distance_to(corner)<.002 and desk.sheet._hover!=null)
	await _finger_tracking(corner)
	_observed.first_fold_count = desk.stats.fold_count
	_check("corner_to_center",desk.stats.fold_count==1 and desk.sheet.folds.back().target.length()<.002)
	_check("welcome_dismissed",not desk._first_gesture and ui._data.instruction.is_empty())
	var before: float = ui._pulse_time
	await RenderingServer.frame_post_draw
	_check("awaken_pulse",ui._crafted and ui._buttons.awaken.is_visible_in_tree() and ui._pulse_time>before)

	await _tap(KEY_M)
	await _fold("mirror",Vector2(.39,.39),Vector2(.195,.195))
	_observed.second_fold_count = desk.stats.fold_count
	_observed.mirror = desk.mirror
	_check("mirrored_fold",desk.stats.fold_count==2 and desk.mirror and desk.sheet.folds.back().mirror)
	await _tap(KEY_2)
	_check("scissors_selected",desk.tool=="cut")
	await _drag(Vector2(0,.39),Vector2(0,.08))
	_observed.cut_count = desk.stats.cut_count
	_check("kirigami_slit",desk.stats.cut_count>=1 and not desk.dragging)
	await _tap(KEY_1)
	_check("fold_selected",desk.tool=="fold")
	# A vertical pull gives a single transverse crease. Track both original
	# corners of the remaining straight edge, on opposite sides of the slit.
	var left := Vector2(-.195,.39)
	var right := Vector2(.195,.39)
	var destination := Vector2(-.195,.13)
	var both := _vertex(left) and _vertex(right)
	await _fold("flap",left,destination)
	_observed.flap_fold_count = desk.stats.fold_count
	_observed.left_flap_moved = not _vertex(left) and _vertex(destination)
	_observed.right_flap_still = _vertex(right)
	_check("isolated_flap",both and desk.stats.fold_count==3 and _observed.left_flap_moved and _observed.right_flap_still)

func _white_base_error(tip: Vector2) -> float:
	# The first crease bisects the original corner and its reflected tip.
	# UVs on the tip's side of that bisector belong to the white base.
	var data: Array = desk.sheet.mesh_instance.mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var masks: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var left := false
	var right := false
	var error := 0.0
	for i in uvs.size():
		var p := (uvs[i]-Vector2(.5,.5))*.78
		if masks[i].y!=0. or p.distance_to(tip)+.0001>=p.distance_to(Vector2(-.39,-.39)):
			continue
		left = left or uvs[i].is_equal_approx(Vector2.DOWN)
		right = right or uvs[i].is_equal_approx(Vector2.ONE)
		error = maxf(error,vertices[i].distance_to(Vector3(p.x,0.,p.y)))
	return error if left and right else INF

func _upper_flap() -> void:
	await _tap(KEY_N)
	var tip := Vector2(-.09,.17)
	var target := Vector2(-.09,-.09)
	await _fold("amber_triangle",Vector2(-.39,-.39),tip)
	var rest := GeometryQA.mesh_corner(desk.sheet,Vector2.ZERO)
	_check("amber_tip_on_base",desk.stats.fold_count==1 and desk.sheet.paper_type=="fire"
			and rest.distance_to(Vector3(tip.x,Sheet.layer_height(1),tip.y))<.0001)
	_move_to(_screen(tip))
	await RenderingServer.frame_post_draw
	var raised := GeometryQA.mesh_corner(desk.sheet,Vector2.ZERO)
	_observed.upper_flap_hover_layer = desk.sheet._hover_layer
	_observed.upper_flap_hover_mm = (raised.y-rest.y)*1000.
	_check("upper_flap_hover",desk.sheet._hover_layer>=1 and desk.sheet._hover!=null
			and absf(_observed.upper_flap_hover_mm-12.)<.1 and _white_base_error(tip)<=.0005)
	_left(true)
	await get_tree().process_frame
	var base_error := 0.0
	for i in range(1,17):
		var point := tip.lerp(target,i/16.)
		_move_to(_screen(point))
		await get_tree().process_frame
		base_error = maxf(base_error,_white_base_error(tip))
		if i==13:
			var held := GeometryQA.mesh_corner(desk.sheet,Vector2.ZERO)
			_check("upper_flap_drag",desk.dragging and desk.sheet._temporary and held.y>.004
					and Vector2(held.x,held.z).distance_to(point)<.002)
			var cursor := _cursor_overlay()
			await _capture("upper_flap_mid_drag.png",ROUND7)
			cursor.queue_free()
	_left(false)
	await _fold_result("upper_flap_return")
	await _capture("upper_flap_folded.png",ROUND7)
	var folded := GeometryQA.mesh_corner(desk.sheet,Vector2.ZERO)
	_observed.upper_flap_target_error_mm = folded.distance_to(Vector3(target.x,Sheet.layer_height(2),target.y))*1000.
	_observed.upper_flap_base_error_mm = maxf(base_error,_white_base_error(tip))*1000.
	_check("upper_flap_returned",desk.stats.fold_count==2 and _observed.upper_flap_target_error_mm<.1)
	_check("upper_flap_white_base_intact",_observed.upper_flap_base_error_mm<=.5)

func _pullback_isolated(sheet: Sheet, fixed: Array) -> bool:
	# Check the plan used by the live preview and the actual rendered corners.
	var plan := sheet._cache
	if not desk.dragging or not sheet._temporary or plan.is_empty() or plan.moving.is_empty() \
			or plan.target.distance_to(desk.target)>Sheet.EPS:
		return false
	for item: Dictionary in plan.moving:
		if item.face.layer!=2:
			return false
	for face: Dictionary in fixed:
		if not plan.still.has(face) or not plan.untouched.has(face):
			return false
	return (GeometryQA.mesh_corner(sheet,Vector2.ZERO).distance_to(Vector3(0,Sheet.layer_height(1),0))<.0001
			and GeometryQA.mesh_corner(sheet,Vector2.DOWN).distance_to(Vector3(-.39,0,.39))<.0001
			and GeometryQA.mesh_corner(sheet,Vector2.ONE).distance_to(Vector3(.39,0,.39))<.0001)

func _flap_unfold() -> void:
	await _tap(KEY_N)
	var sheet: Sheet = desk.sheet
	var corner := Vector2(.39,-.39)
	await _fold("pullback_left",Vector2(-.39,-.39),Vector2.ZERO)
	await _fold("pullback_right",corner,Vector2.ZERO)
	var fixed: Array = []
	for face: Dictionary in sheet.faces:
		if face.layer<2:
			fixed.append(face.duplicate(true))
	if not _check("pullback_setup",sheet.folds.size()==2 and fixed.size()==2 and not desk.mirror
			and GeometryQA.mesh_corner(sheet,Vector2.RIGHT).distance_to(Vector3(0,Sheet.layer_height(2),0))<.0001):
		return
	_move_to(_screen(Vector2.ZERO))
	await get_tree().process_frame
	_left(true)
	await get_tree().process_frame
	_check("pullback_pinch",desk.dragging and desk.start.length()<.0001 and desk._grip==Sheet.Grip.SURFACE)
	# Keep the mouse down from the first oblique pull through the entire
	# 55° -> 45° -> 35° arc, then retrace it to the original white corner.
	var path := PackedVector2Array()
	var radius := corner.length()
	for i in range(1,33):
		path.append(Vector2.from_angle(deg_to_rad(-55.))*radius*(i/32.))
	for i in range(1,41):
		path.append(Vector2.from_angle(deg_to_rad(-55.+i*.5))*radius)
	for i in range(1,20):
		path.append(Vector2.from_angle(deg_to_rad(-35.-i*.5))*radius)
	path.append(corner)
	var bad_frames := 0
	var max_jump := 0.0
	var last := Vector2.ZERO
	for i in path.size():
		_move_to(_screen(path[i]))
		await get_tree().process_frame
		var tip := GeometryQA.mesh_corner(sheet,Vector2.RIGHT)
		var xz := Vector2(tip.x,tip.z)
		if not _pullback_isolated(sheet,fixed) or not tip.is_finite() or xz.distance_to(desk.target)>.001:
			bad_frames += 1
		if i>=32:
			max_jump = maxf(max_jump,xz.distance_to(last))
		last = xz
		if i==31:
			var cursor := _cursor_overlay()
			await _capture("flap_pullback_angle.png",ROUND10)
			cursor.queue_free()
	_observed.round10 = {"drag_frames":path.size(),"bad_frames":bad_frames,"max_arc_jump_mm":max_jump*1000.}
	_check("pullback_only_right_flap",bad_frames==0)
	_check("pullback_smooth_arc",max_jump<.022 and last.distance_to(corner)<.0001)
	_left(false)
	await _fold_result("flap_unfold")
	await _capture("flap_unfolded_flat.png",ROUND10)
	var white := false
	for face: Dictionary in sheet.faces:
		if face.uvs.has(Vector2.RIGHT) and face.layer==0 and not face.flipped:
			white = true
	_check("flap_unfold_white_corner",white and sheet.folds.size()==3 and not sheet._temporary
			and GeometryQA.mesh_corner(sheet,Vector2.RIGHT).distance_to(Vector3(.39,0,-.39))<.0001)
	_check("flap_unfold_lower_intact",sheet.faces.has(fixed[0]) and sheet.faces.has(fixed[1]))
	var ink := sheet.crease_tex.get_image()
	var mid := Vector2i((Vector2(.75,.25)*(Sheet.RES-1)).round())
	_check("flap_unfold_crease",ink!=null and ink.get_pixelv(mid).r>.5)

func _plane_bridge_error() -> float:
	# On this plane the material centreline (u = .5) stays at x = 0.
	# Inspect the actual paper surface, excluding the extruded paper walls.
	var data: Array = desk.sheet.mesh_instance.mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var masks: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var error := 0.0
	var samples := 0
	for i in uvs.size():
		if masks[i].y==0. and absf(uvs[i].x-.5)<1.0e-7:
			error = maxf(error,absf(vertices[i].x))
			samples += 1
	return error if samples>=2 else INF

func _exaggerated_drag(a: Vector2, b: Vector2, paired: bool) -> void:
	var label := "exaggerated_mirror" if paired else "exaggerated_free"
	_move_to(_screen(a))
	await get_tree().process_frame
	_left(true)
	await get_tree().process_frame
	var live := true
	var last := a
	var max_jump := 0.0
	for i in range(1,25):
		_move_to(_screen(a.lerp(b,i/24.)))
		await get_tree().process_frame
		live = live and desk.dragging and desk.sheet._temporary and desk.target.is_finite()
		max_jump = maxf(max_jump,last.distance_to(desk.target))
		last = desk.target
	_observed[label+"_max_jump_mm"] = max_jump*1000.
	_check(label+"_continuous",live and max_jump<a.distance_to(b)/24.+.03 and desk.mirror==paired)
	if paired:
		# The nose is the first point the mirrored crease would cross.
		var limit := 2.*(Vector2(0,-.39)-a).dot(a.direction_to(b))
		var error := _plane_bridge_error()
		_observed.mirror_bridge_error_mm = error*1000.
		_check("plane_taut_limit",absf(last.distance_to(a)-limit)<.003 and error<.002)
	else:
		var tip := GeometryQA.mesh_corner(desk.sheet,Vector2.ZERO)
		_check("free_taut_tip",tip.is_finite() and Vector2(tip.x,tip.z).distance_to(last)<.002
				and last.x>.39 and last.y>.39)
	var cursor := _cursor_overlay()
	await _capture(label+"_taut.png",ROUND8)
	cursor.queue_free()
	_left(false)
	await _fold_result(label)
	_check(label+"_released",not desk.sheet.folds.is_empty() and desk.sheet.folds.back().mirror==paired
			and desk.sheet.folds.back().target.distance_to(last)<.002 and not desk.sheet._temporary)

func _widen_desk_view() -> void:
	# Keep the far corner and cursor above the bottom toolbar in the proof.
	_move_to(_screen(Vector2.ZERO))
	for i in 2:
		for pressed: bool in [true,false]:
			var event := InputEventMouseButton.new()
			event.position = _pointer
			event.global_position = _pointer
			event.button_index = MOUSE_BUTTON_WHEEL_DOWN
			event.pressed = pressed
			_send(event)
		await get_tree().process_frame
	await _until("free_wide_view",func(): return desk.distance>2.5 and absf(desk.distance_target-desk.distance)<.001)

func _forgiving_plane() -> void:
	# Start the menu flow on an empty desk after the upper-flap exercise.
	await _tap(KEY_N)
	await _click(desk.ui._buttons.picker)
	var item: Button = desk.ui._buttons["guide:0"]
	if not _check("plane_picker",item.is_visible_in_tree()):
		_observed.plane_picker_state = [desk.ui._menu_open,desk.ui._hover,desk.dragging,desk.tool]
		return
	await _click(item)
	_check("plane_selected",desk.guide==0 and desk.step==0 and desk.stats.fold_count==0)
	var corner := Vector2(-.39,-.39)
	var casual := Vector2(-.085,-.055)
	await _fold("plane_casual",corner,casual)
	var tip := GeometryQA.mesh_corner(desk.sheet,Vector2.ZERO)
	_check("plane_keeps_casual",desk.guide==0 and desk.step==1 and desk.stats.fold_count==1
			and desk.sheet.folds.back().target.distance_to(casual)<.002
			and tip.is_finite() and Vector2(tip.x,tip.z).distance_to(casual)<.002)
	await _tap(KEY_Z)
	_check("plane_undo_casual",desk.guide==0 and desk.step==0 and desk.stats.fold_count==0)
	_key(KEY_SHIFT,true)
	await _tap(KEY_Z)
	_key(KEY_SHIFT,false)
	_check("plane_redo_casual",desk.guide==0 and desk.step==1 and desk.stats.fold_count==1
			and desk.sheet.folds.back().target.distance_to(casual)<.002)
	await _tap(KEY_Z)
	await _fold("plane_first",corner,Vector2.ZERO)
	_check("plane_first_step",desk.guide==0 and desk.step==1 and desk.stats.fold_count==1)
	await _fold("plane_wrong",Vector2(.39,.39),Vector2(.15,.15))
	_check("plane_keeps_wrong_step",desk.guide==0 and desk.step==1 and desk.stats.fold_count==2)
	await _tap(KEY_Z)
	_check("plane_undo_wrong",desk.guide==0 and desk.step==1 and desk.stats.fold_count==1)
	await _click(desk.ui._buttons.picker)
	await _click(desk.ui._buttons["guide:0"])
	_check("plane_resume",desk.guide==0 and desk.step==1 and desk.stats.fold_count==1)
	await _fold("plane_second",Vector2(.39,-.39),Vector2.ZERO)
	_check("plane_wings_ready",desk.guide==0 and desk.step==2 and desk.stats.fold_count==2 and desk.mirror)
	await _tap(KEY_Z)
	_check("plane_undo_mirror_transition",desk.guide==0 and desk.step==1 and not desk.mirror)
	_key(KEY_CTRL,true)
	await _tap(KEY_Y)
	_key(KEY_CTRL,false)
	_check("plane_redo_mirror_transition",desk.guide==0 and desk.step==2 and desk.mirror and desk.stats.fold_count==2)
	await _exaggerated_drag(Vector2(-.39,0.),Vector2(.42,.22),true)
	_check("plane_complete",desk.guide==0 and desk.step==3 and desk.stats.fold_count==3 and not desk.mirror)
	await _until("plane_completion_prompt",func(): return desk.ui._toast_time<=0.)
	await _capture("forgiving_guide_complete.png",ROUND8)
	await _tap(KEY_N)
	_check("plane_fresh_free",desk.guide==-1 and desk.stats.fold_count==0 and not desk.mirror)
	await _widen_desk_view()
	await _exaggerated_drag(corner,Vector2(.72,.72),false)
	_check("free_extreme_commit",desk.guide==-1 and desk.stats.fold_count==1)
	await _tap(KEY_H)
	await _until("free_view_restored",func(): return absf(desk.distance-desk.DISTANCE)<.00001)

func _guide_departure() -> void:
	await _tap(KEY_N)
	await _click(desk.ui._buttons.picker)
	await _click(desk.ui._buttons["guide:0"])
	_check("guide_fresh_plane",desk.guide==0 and desk.step==0 and desk._guide_misses==0)
	# Both lower corners leave the guide's upper left grip untouched.
	await _fold("guide_miss_one",Vector2(.39,.39),Vector2(.16,.16))
	_check("guide_one_slip",desk.guide==0 and desk.step==0 and desk._guide_misses==1
			and desk.sheet.folds.size()==1 and desk.marks.mesh.get_surface_count()>0)
	await _fold("guide_miss_two",Vector2(-.39,.39),Vector2(-.16,.16))
	_move_to(_screen(Vector2(-.46,.1)))
	await _capture("guide_auto_freeform.png",ROUND9)
	_check("guide_two_slips_no_arrow",desk.guide==-1 and desk.sheet.folds.size()==2
			and desk.marks.mesh.get_surface_count()==0)
	await _tap(KEY_Z)
	_check("guide_undo_second_slip",desk.guide==0 and desk.step==0 and desk._guide_misses==1
			and desk.sheet.folds.size()==1 and desk.marks.mesh.get_surface_count()>0)
	await _tap(KEY_Z)
	_check("guide_undo_both_slips",desk.guide==0 and desk.step==0 and desk._guide_misses==0
			and desk.sheet.folds.is_empty() and not desk.mirror)
	_key(KEY_SHIFT,true)
	await _tap(KEY_Z)
	_key(KEY_SHIFT,false)
	_check("guide_redo_first_slip",desk.guide==0 and desk.step==0 and desk._guide_misses==1
			and desk.sheet.folds.size()==1)
	await _tap(KEY_Z)
	# A single off-step fold that removes the arrow origin must exit now.
	await _fold("guide_lost_anchor",Vector2(0,-.39),Vector2(0,.13))
	_check("guide_lost_anchor_no_arrow",desk.guide==-1 and desk.sheet.folds.size()==1
			and not _vertex(Vector2(-.39,-.39)) and desk.marks.mesh.get_surface_count()==0)
	await _tap(KEY_Z)
	_check("guide_undo_lost_anchor",desk.guide==0 and desk.step==0 and desk._guide_misses==0
			and desk.sheet.folds.is_empty() and desk.marks.mesh.get_surface_count()>0)

func _fine_corner(at: Vector2, delta: Vector2, count: int, metrics: Dictionary) -> void:
	var label := "fine_fold_%d"%count
	# Identify the exposed material before the drag. Follow the same UV in
	# the rendered mesh throughout, even as its layer index changes.
	var uv := Vector2.INF
	var highest := -1
	for f: Dictionary in desk.sheet.faces:
		for i in f.verts.size():
			if f.layer>highest and f.verts[i].distance_to(at)<.0005:
				highest=f.layer
				uv=f.uvs[i]
	if not _check(label+"_corner",uv.is_finite()):
		return
	_move_to(_screen(at))
	await RenderingServer.frame_post_draw
	_check(label+"_hover",desk.sheet._hover!=null and desk.sheet._hover.distance_to(at)<.0005
			and desk.sheet._hover_layer==highest)
	_left(true)
	await get_tree().process_frame
	var last := at
	var tracking := 0.0
	var jump := 0.0
	var live := true
	# Slight lateral hand motion enters and leaves the angle snap zone.
	for i in range(1,13):
		var t := i/12.0
		var wobble := delta.normalized().orthogonal()*.0018*sin(t*TAU)
		_move_to(_screen(at+delta*t+wobble))
		await get_tree().process_frame
		var tip := GeometryQA.mesh_corner(desk.sheet,uv)
		live = live and desk.dragging and desk.sheet._temporary and tip.is_finite()
		if tip.is_finite():
			var world: Vector3 = desk.sheet.mesh_instance.to_global(tip)
			tracking = maxf(tracking,desk.camera.unproject_position(world).distance_to(_pointer))
			var xz := Vector2(tip.x,tip.z)
			jump = maxf(jump,last.distance_to(xz)*1000.)
			last = xz
	_check(label+"_tracking",live and tracking<12. and last.distance_to(at+delta)<.001)
	_check(label+"_continuity",live and jump<=18.)
	var cursor: CanvasLayer
	if count==8:
		cursor = _cursor_overlay()
		await _capture("fine_multi_fold_mid_drag.png",ROUND9)
	_left(false)
	await _fold_result(label)
	var flat := GeometryQA.mesh_corner(desk.sheet,uv)
	var shift := last.distance_to(Vector2(flat.x,flat.z))*1000.
	_check(label+"_release",flat.is_finite() and shift<1. and desk.sheet.folds.size()==count
			and not desk.sheet._temporary and desk.sheet.top_height()<.008)
	metrics.finger_tracking_px = maxf(metrics.finger_tracking_px,tracking)
	metrics.max_step_jump_mm = maxf(metrics.max_step_jump_mm,jump)
	metrics.release_shift_mm = maxf(metrics.release_shift_mm,shift)
	if cursor:
		await _capture("fine_multi_fold_settled.png",ROUND9)
		cursor.queue_free()

func _fine_multi_fold() -> void:
	await _tap(KEY_N)
	# Fold the two long edges into thirds, halve that strip, double the
	# left end back by its closed spine, then taper its corners to a common point.
	var folds := [
		[Vector2(0,-.39),Vector2(0,.13)], [Vector2(0,.39),Vector2(0,-.13)],
		[Vector2(0,.13),Vector2(0,-.13)], [Vector2(-.39,0),Vector2(.13,0)],
		[Vector2(-.13,0),Vector2(-.065,-.065)], [Vector2(-.13,-.13),Vector2(-.065,-.065)]]
	for i in folds.size():
		var label := "dart_fold_%d"%(i+1)
		await _fold(label,folds[i][0],folds[i][1])
		if not _check(label+"_committed",desk.guide==-1 and desk.sheet.folds.size()==i+1):
			return
	var box := Rect2(desk.sheet.faces[0].verts[0],Vector2.ZERO)
	var highest := 0
	for f: Dictionary in desk.sheet.faces:
		highest = maxi(highest,f.layer)
		for p: Vector2 in f.verts:
			box = box.expand(p)
	var metrics := {"short_span_mm":box.size.y*1000.,"top_height_mm":desk.sheet.top_height()*1000.,
			"layers":highest+1,"finger_tracking_px":0.,"max_step_jump_mm":0.,"release_shift_mm":0.}
	_observed.round9 = metrics
	_check("dart_horizontal_stack",box.size.y<.18 and box.size.x>2.*box.size.y
			and highest>=7 and desk.sheet.top_height()<.008)
	await _fine_corner(Vector2(.39,0),Vector2(-.032,-.032),7,metrics)
	await _fine_corner(Vector2(.39,-.13),Vector2(-.032,.032),8,metrics)

func _overview() -> void:
	var original: Transform3D = desk.camera.transform
	await _tap(KEY_V)
	await _until("overview_in_motion",func(): return game.overview and game._pan>0. and game._pan<1.)
	await _until("overview_arrived",func(): return game.overview and game._pan==1.)
	_check("valley_view",not desk.ui.visible and not desk.marks.is_visible_in_tree()
			and not desk.camera.transform.is_equal_approx(original) and desk.audio._outdoors)
	await _tap(KEY_V)
	await _until("overview_return",func(): return not game.overview and game._pan==0. and desk.ui.visible)
	_check("desk_pose_restored",desk.camera.transform.is_equal_approx(original) and not desk.audio._outdoors
			and desk.marks.is_visible_in_tree())

func _capture(filename: String, directory := OUT) -> void:
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	if not _check("read_"+filename,frame!=null and frame.get_size()==RES):
		return
	if _check("save_"+filename,frame.save_png(directory+filename)==OK):
		_shots.append(filename)
		_shot_paths[filename] = directory+filename

func _assembly() -> bool:
	await _tap(KEY_3)
	var buttons: Dictionary = desk.ui._buttons
	var row := true
	var previous := Rect2()
	for id in ["kit_tank","kit_robot","kit_dragon"]:
		var button: Button = buttons.get(id)
		if button==null or not button.is_visible_in_tree() or button.disabled:
			row = false
			break
		var rect := button.get_global_rect()
		if previous.has_area():
			row = row and rect.position.x>previous.end.x and rect.position.y==previous.position.y
		previous = rect
	if not _check("three_kit_row",desk.tool=="assemble" and row):
		return false
	var center: Vector2 = buttons.kit_dragon.get_global_rect().get_center()
	_observed.kit_click_px = [center.x,center.y]
	await _click(buttons.kit_dragon)
	_move_to(Vector2(570,570))
	if not _check("dragon_kit_click",desk.tray.locked and desk.tray.parts.size()==2 and
			desk.stats.material_mix.fire>0. and desk.stats.material_mix.cardstock>0.):
		return false
	_check("dragon_appraisal",desk.ui._data.stats.predicted_form=="炽翼纸龙")
	await _until("panel_ready",func(): return desk.ui._toast_time<=0. and desk.ui._stamp_time<=0.,4500)
	await _capture("dragon_kit_panel.png")
	return true

func _play() -> void:
	await _tap(KEY_SPACE)
	_check("awaken_ceremony",game.mode=="breath")
	if not await _until("play_mode",func(): return game.mode=="play" and is_instance_valid(game.actor),8500):
		return
	var actor: Node = game.actor
	var id: String = game.soul.structure_id
	_observed.soul_name = game.soul.name
	_observed.locomotion = game.soul.locomotion
	_observed.action = game.soul.action
	_check("fire_dragon",game.soul.archetype=="dragon" and game.soul.name=="炽翼纸龙" and
		game.soul.locomotion=="GLIDE" and game.soul.action=="SHOOT_PELLET" and actor.pilot_enabled)
	await _until("in_flight",func(): return actor.age>.38 and actor.position.y>.2)
	_key(KEY_D,true)
	await _until("right_bank",func(): return actor.controlled and actor._heading.x>.39 and actor._bank<-.1)
	var prior: int = actor.shots
	# The action fires before the next steering tick. D stays down during
	# the two rendered frames of _tap, which can span several physics ticks.
	var launch_heading: Vector3 = actor._heading
	await _tap(KEY_SPACE)
	_key(KEY_D,false)
	if await _until("manual_shot",func(): return actor.shots>prior and actor._rope.get_child_count()>0,1400):
		var ball: RigidBody3D = actor._rope.get_child(0)
		var course := ball.linear_velocity.slide(Vector3.UP).normalized()
		_observed.heading_alignment = snappedf(course.dot(launch_heading),.001)
		_observed.shots = actor.shots
		_check("flap_and_fire",actor.controlled and actor._flap_speed>0. and actor.art._wing_impulse>0. and
			ball.fire and ball.has_node("BreathTrail") and _observed.heading_alignment>.98)
		await _until("fireball_clear",func(): return is_instance_valid(ball) and \
			ball.global_position.distance_to(actor.art.muzzle.global_position)>.50,1000)
		await _capture("dragon_firebreath.png")
	var previous_id := actor.get_instance_id()
	await _tap(KEY_G)
	_check("instant_relaunch",game.mode=="play" and is_instance_valid(game.actor) and
		game.actor.get_instance_id()!=previous_id and game.actor.shots==0 and game.actor.age<.5 and
		game.actor._rope.get_child_count()==0 and game.soul.structure_id==id)
	await _tap(KEY_E)
	var saved := Journal.new(true)
	_check("codex_pin_on_disk",game.codex.entries.size()==2 and game.codex.find_work(id)==0 and
			saved.find_work(id)==0 and saved.find_work(_lantern_id)==1)
	await _tap(KEY_TAB)
	_check("codex_open",game.drawer_open and get_tree().paused and game.hud._open and
		game.hud._entries.size()==2 and game.hud._entries[0].id==id and game.hud._entries[1].id==_lantern_id)
	await _capture("codex_dragon_emblem.png",ROUND5)
	await _tap(KEY_TAB)
	_check("codex_close",not game.drawer_open and not get_tree().paused and not game.hud._open)
	await _tap(KEY_TAB)
	if not await _recall_row(1,"lantern"):
		return
	_observed.recalled_lantern_folds = desk.sheet.folds.size()
	_check("recalled_lantern",desk.tool=="fold" and desk.sheet.visible and desk.sheet.folds.size()>=3 and
			desk.stats.predicted_form=="暖焰小灯笼")
	await _tap(KEY_TAB)
	if not await _recall_row(0,"dragon"):
		return
	_observed.recalled_dragon_parts = desk.tray.parts.size()
	_check("recalled_dragon",desk.tool=="assemble" and desk.tray.parts.size()==2 and desk.stats.predicted_form=="炽翼纸龙")
	_check("returned_to_desk",game.mode=="desk" and desk.ui.visible and not is_instance_valid(game.actor))
	_check("desk_interactive",desk.tool=="assemble" and desk.tray.visible and desk.tray.parts.size()==2 and
		not desk.dragging and not desk.tray.dragging and not desk.orbiting and not game.drawer_open and
		not game.overview and not get_tree().paused and desk.breath_left<=0. and not Input.is_key_pressed(KEY_D) and
		not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))

func _recall_row(index: int, label: String) -> bool:
	var item: Control = game.hud._hits["row:%d"%index]
	if not _check(label+"_recall_button",game.drawer_open and get_tree().paused and item.is_visible_in_tree()):
		return false
	var point := item.get_global_rect().get_center()
	_observed[label+"_recall_px"] = [point.x,point.y]
	await _click(item)
	return await _until(label+"_recall_desk",func(): return (not game.drawer_open and not game.hud._open and
			not get_tree().paused and game.mode=="desk" and desk.ui.visible and not is_instance_valid(game.actor)))

func _v2_layout(label: String, show_pills: bool) -> void:
	# Both CanvasLayers receive clicks. Check all simultaneous hitboxes, including
	# the valley and Codex links beside the dock, in the actual game viewport.
	var viewport := Rect2(Vector2.ZERO,Vector2(RES))
	var rects := {}
	var conflicts: Array[String] = []
	for controls: Dictionary in [desk.ui._buttons,game.hud._hits]:
		for id: String in controls:
			var item: Control = controls[id]
			if not item.is_visible_in_tree():
				continue
			var box := item.get_global_rect()
			if not box.has_area() or not viewport.encloses(box):
				conflicts.append(id)
			for other: String in rects:
				if box.intersects(rects[other]):
					conflicts.append(id+" / "+other)
			rects[id] = box
	for id: String in ["shape:a4","shape:square","grip:surface","grip:stack"]:
		if rects.has(id)!=show_pills:
			conflicts.append(id+" visibility")
	for id: String in ["fold","cut","assemble","sculpt"]:
		if not rects.has(id):
			conflicts.append("missing "+id)
	if show_pills:
		for id: String in ["mirror","flip","unfold_last","undo","unfold","fresh","store","awaken"]:
			if not rects.has(id):
				conflicts.append("missing "+id)
	_observed[label] = {"visible":rects.size(),"conflicts":conflicts}
	_check(label,conflicts.is_empty())

func _v2_settled(label: String) -> void:
	_move_to(Vector2(1400,440))
	await _until(label,func(): return (not desk._busy() and desk.iron_left<=0. and
			desk.ui._toast_time<=0. and desk.ui._stamp_time<=0.),4500)

func _v2_center_lock(label: String) -> void:
	var line: Dictionary = desk.aligned_line
	_check(label+"_gold_center",desk.dragging and desk._locked and not line.is_empty()
			and absf(line.a.x)<.001 and absf(line.b.x)<.001 and line.a.distance_to(line.b)>.12
			and desk.target.distance_to(Vector2(0,-.115))<.001 and desk.marks.mesh.get_surface_count()>0)

func _v2_alt_grip() -> void:
	_check("v2_alt_stack_drag",desk.dragging and not desk.stack_mode and
			desk.effective_grip()==Sheet.Grip.STACK and desk._grip==Sheet.Grip.STACK)

# A free square at the default workbench view. All pointer samples are
# fixed viewport pixels. The test does not query the mesh to aim a grab.
func _p3_exposed_edge_input() -> void:
	await _tap(KEY_H)
	if not await _p2_camera("p3_paper",false):
		return
	_move_to(Vector2(960,229))
	await get_tree().process_frame
	_left(true)
	_key(KEY_SHIFT,true)
	_move_to(Vector2(960,720))
	await get_tree().process_frame
	_left(false)
	_key(KEY_SHIFT,false)
	await _fold_result("p3_upper_lip")
	if not _check("p3_exposed_fixture",desk.sheet.folds.size()==1 and
			desk.sheet.folds.back().target.y>.35 and desk.sheet.folds.back().target.y<.385):
		return
	_move_to(Vector2(960,734))
	await get_tree().process_frame
	var hover: Variant = desk.hover_point
	var layer: int = desk.sheet._hover_layer
	_left(true)
	_check("p3_hover_equals_press",desk.dragging and hover is Vector2 and
			desk.start.distance_to(hover)<Sheet.EPS and layer==0 and absf(desk.start.y-.39)<.001)
	_move_to(Vector2(960,683))
	await get_tree().process_frame
	var stopped: Vector2 = desk.target
	var expected: float = 2.*(.39-desk.sheet.folds.back().target.y)-Sheet.COVER_GAP
	_check("p3_short_straightedge",desk.dragging and desk._locked and
			absf(desk.start.distance_to(stopped)-expected)<.001)
	_key(KEY_SHIFT,true)
	_check("p3_shift_no_magnet",not desk._locked and desk.target.distance_to(stopped)<.001)
	_key(KEY_SHIFT,false)
	_move_to(Vector2(960,645))
	await get_tree().process_frame
	_check("p3_overpull_stable",desk._locked and desk.target.distance_to(stopped)<.001)
	_left(false)
	await _fold_result("p3_landed")
	_check("p3_landed_above",desk.sheet.folds.size()==2 and
			desk.sheet.folds.back().target.distance_to(stopped)<.001 and
			desk.sheet.faces.size()==3 and desk.sheet.faces.back().layer>1)
	_observed.p3_lock_travel_mm = snappedf(1000.*(.39-stopped.y),.01)
	await _tap(KEY_N)
	await _tap(KEY_2)
	# No last motion before button-up, then a stale, very short motion.
	# Both snips must cross the edge and leave the centre intact.
	_move_to(Vector2(622,610))
	_left(true)
	_pointer = Vector2(843,770)
	_left(false)
	await get_tree().process_frame
	_check("p3_fast_snip",desk.sheet.cuts.size()==1 and not desk.sheet.last_trimmed_scraps.is_empty())
	_move_to(Vector2(1294,610))
	_left(true)
	_move_to(Vector2(1290,613))
	_pointer = Vector2(1077,770)
	_left(false)
	await get_tree().process_frame
	_check("p3_two_fast_snips",desk.sheet.cuts.size()==2 and not desk.sheet.last_trimmed_scraps.is_empty()
			and desk.sheet.grab(Vector2.ZERO)!=null and not desk.dragging)
	await _tap(KEY_N)

func _v2_airplane() -> bool:
	var buttons: Dictionary = desk.ui._buttons
	_v2_layout("v2_assembly_layout",false)
	await _tap(KEY_N)
	await _p3_exposed_edge_input()
	await _tap(KEY_F1)
	await _click(buttons.picker)
	_v2_layout("v2_picker_layout",false)
	await _click(buttons.picker)
	_v2_layout("v2_desk_layout",true)
	await _click(buttons["shape:a4"])
	if not _check("v2_select_a4",desk.tool=="fold" and desk.sheet.paper_shape=="a4" and desk.sheet.faces.size()==1):
		return false
	await _tap(KEY_Z)
	_check("v2_shape_undo",desk.sheet.paper_shape=="square")
	await _click(buttons["shape:a4"])
	await _click(buttons["grip:stack"])
	_check("v2_stack_pill",desk.stack_mode and desk.effective_grip()==Sheet.Grip.STACK)
	await _click(buttons["grip:surface"])
	_check("v2_surface_pill",not desk.stack_mode and desk.effective_grip()==Sheet.Grip.SURFACE)
	_key(KEY_ALT,true)
	await _drag(Vector2(-.278,0),Vector2(.278,0),_v2_alt_grip)
	_key(KEY_ALT,false)
	await _fold_result("v2_center")
	_check("v2_center_fold",desk.sheet.folds.size()==1 and desk.effective_grip()==Sheet.Grip.SURFACE)
	await _tap(KEY_U)
	await _until("v2_reference_open",func(): return not desk._busy())
	var marks: Array = desk.sheet.stamps
	if not _check("v2_reference_crease",desk.sheet.faces.size()==1 and desk.sheet.folds.is_empty()
			and not marks.is_empty() and absf(marks[0].a.x-.5)<.001 and absf(marks[0].b.x-.5)<.001
			and absf(marks[0].a.y-marks[0].b.y)>.999):
		return false
	for i in 2:
		var label := "v2_nose_%d"%i
		var corner := Vector2(-.278 if i==0 else .278,-.393)
		await _drag(corner,Vector2(0,-.115),_v2_center_lock.bind(label))
		await _fold_result(label)
		if not _check(label+"_fold",desk.sheet.folds.size()==i+1 and _vertex(Vector2(0,-.115))):
			return false
	await _tap(KEY_F)
	await _v2_settled("v2_flip_settled")
	var top: Dictionary = desk.sheet.faces[0]
	for face: Dictionary in desk.sheet.faces:
		if face.layer>top.layer:
			top = face
	_check("v2_turned_back",top.flipped and top.verts.size()>=5 and desk.sheet.stamps.size()>=3)
	await _capture("01_a4_flipped_back.png",V2)
	await _tap(KEY_G)
	_check("v2_g_stack",desk.stack_mode and desk.effective_grip()==Sheet.Grip.STACK)
	await _fold("v2_spine",Vector2(.278,.15),Vector2(-.278,.15))
	if not _check("v2_spine_halved",desk.sheet.folds.size()==3 and absf(desk.stats.projected_bounds.size.x-.278)<.001):
		return false
	for i in 2:
		await _tap(KEY_E)
		await _until("v2_turn_%d"%i,func(): return not desk._busy())
	await _tap(KEY_G)
	_check("v2_g_surface",not desk.stack_mode and desk.effective_grip()==Sheet.Grip.SURFACE)
	# Locate the two ends of the trailing edge on the turned sheet. Its bounds
	# center can change on the first 45-degree spin because the nose is tapered.
	var tip := GeometryQA.mesh_corner(desk.sheet,Vector2(0,1))
	var spine := GeometryQA.mesh_corner(desk.sheet,Vector2(.5,1))
	var bounds: Rect2 = desk.stats.projected_bounds
	if not _check("v2_horizontal",tip.is_finite() and spine.is_finite() and absf(tip.x-spine.x)<.001 and
			tip.x<bounds.get_center().x and tip.z<spine.z and
			bounds.size.distance_to(Vector2(.786,.278))<.001):
		return false
	var pinch_x := tip.x+signf(bounds.get_center().x-tip.x)*.19
	await _fold("v2_wing",Vector2(pinch_x,tip.z),Vector2(pinch_x,spine.z))
	var left := GeometryQA.mesh_corner(desk.sheet,Vector2(0,1))
	var right := GeometryQA.mesh_corner(desk.sheet,Vector2(1,1))
	_check("v2_only_upper_wing",desk.sheet.folds.size()==4 and absf(absf(left.z-right.z)-.278)<.002)
	await _v2_settled("v2_wing_ready")
	await _capture("02_a4_rotated_wing_fold.png",V2)
	if not await _launch("v2_airplane"):
		return false
	_observed.v2_airplane = [game.soul.archetype,game.soul.locomotion]
	_check("v2_plane_soul",game.soul.archetype=="plane" and game.soul.locomotion=="GLIDE" and game.actor.pilot_enabled)
	await _until("v2_airborne",func(): return (game.actor.age>.4 and game.actor.position.is_finite()
			and game.actor.position.y>.15 and game.actor.distance_m>.1))
	_check("v2_flight_errors",_log.errors==0 and _log.warnings==0)
	await _tap(KEY_E)
	var saved := Journal.new(true)
	_check("v2_a4_pin",saved.find_work(game.soul.structure_id)==0 and saved.recall(0).get("sheet",{}).get("paper_shape")=="a4")
	await _tap(KEY_TAB)
	if not await _recall_row(0,"v2_a4"):
		return false
	return _check("v2_a4_recalled",desk.tool=="fold" and desk.sheet.paper_shape=="a4" and desk.sheet.folds.size()==4
			and desk.sheet.half_extents.is_equal_approx(Vector2(.278,.393)) and desk.sheet.stamps.size()>=5)

func _v2_butterfly() -> void:
	await _click(desk.ui._buttons["shape:square"])
	_check("v2_square_stock",desk.sheet.paper_shape=="square" and desk.sheet.stamps.is_empty())
	await _fold("v2_butterfly_half",Vector2(-.39,0),Vector2(.39,0))
	await _tap(KEY_2)
	_v2_layout("v2_scissors_layout",true)
	# Cross the folded spine just beyond x=0 to detach both halves of the notch.
	await _drag(Vector2(.31,-.39),Vector2(-.02,-.118))
	_check("v2_two_ply_scrap",desk.tool=="cut" and desk.sheet.cuts.size()==1 and
			desk.sheet.cuts[0].segments.size()==2 and desk.sheet.last_trimmed_scraps.size()>=2)
	await _tap(KEY_U)
	await _v2_settled("v2_butterfly_ready")
	var area: float = desk.stats.silhouette_area
	_observed.v2_butterfly = {"area":area,"symmetry":desk.stats.symmetry}
	_check("v2_butterfly_symmetric",desk.sheet.folds.is_empty() and desk.sheet.cuts.size()==1 and
			desk.stats.symmetry>.98 and area>.49 and area<.56 and _vertex(Vector2(-.31,-.39)) and _vertex(Vector2(.31,-.39)))
	await _capture("03_symmetric_trim_cut.png",V2)
	await _tap(KEY_Z)
	_check("v2_undo_single_open",desk.sheet.folds.size()==1 and desk.sheet.cuts.size()==1)
	await _tap(KEY_R)
	await _until("v2_full_open",func(): return not desk._busy())
	_check("v2_full_open_keeps_cut",desk.sheet.folds.is_empty() and absf(desk.stats.silhouette_area-area)<.0001)
	await _tap(KEY_1)
	await _click(desk.ui._buttons["shape:a4"])
	await _click(desk.ui._buttons.picker)
	await _click(desk.ui._buttons["guide:0"])
	_check("v2_guide_square",desk.guide==0 and desk.sheet.paper_shape=="square")
	await _click(desk.ui._buttons.flip)
	_check("v2_flip_out_of_guide",desk.guide==-1 and desk.sheet.faces[0].flipped)
	await _tap(KEY_Z)
	_check("v2_flip_undo_guide",desk.guide==0 and desk.step==0 and not desk.sheet.faces[0].flipped)
	await _tap(KEY_N)
	await _v2_settled("v2_clean_desk")
	await _capture("04_v2_desk_ui.png",V2)

func _p2_camera(label: String, sculpt: bool) -> bool:
	var pose := Vector3(-40.,16.,2.02) if sculpt else Vector3(-64.,0.,desk.DISTANCE)
	return await _until(label+"_camera",func(): return (not desk._busy() and
			Vector3(desk.pitch,desk.yaw,desk.distance).distance_to(pose)<.035 and
			Vector3(desk.pitch_target,desk.yaw_target,desk.distance_target).is_equal_approx(pose)))

func _p2_orbit_glider() -> void:
	# Look across the standing wing rather than along its thin edge.
	var origin := Vector2(920,490)
	_move_to(origin)
	await get_tree().process_frame
	for down: bool in [true,false]:
		var button := InputEventMouseButton.new()
		button.position = _pointer
		button.global_position = _pointer
		button.button_index = MOUSE_BUTTON_RIGHT
		button.pressed = down
		button.button_mask = MOUSE_BUTTON_MASK_RIGHT if down else 0
		_send(button)
		await get_tree().process_frame
		if down:
			for i in range(1,11):
				_move_to(origin+Vector2(28.5*i,0),true)
				await get_tree().process_frame
	await _until("p2_wings_in_profile",func(): return not desk.orbiting and desk.yaw < -32.0)

func _p2_lift(label: String, at: Vector2, degrees: float, viewport_pixel := false) -> bool:
	# The drag is measured in screen pixels, including a deliberately off-centre
	# approach to the 90° detent. Release Shift without moving the pointer.
	var press := at if viewport_pixel else _screen(at)
	var requested := 87.5 if degrees==90. else degrees
	_move_to(press)
	await get_tree().process_frame
	_left(true)
	await get_tree().process_frame
	var pick: Dictionary = desk._sculpt_pick
	var hinge: int = pick.get("fold_id",0)
	for i in range(1,17):
		_move_to(press+Vector2.UP*(requested*2.2*i/16.))
		await get_tree().process_frame
	_check(label+"_hinge_badge",desk.dragging and hinge!=0 and desk.marks.visible and
			desk.marks.mesh.get_surface_count()>0 and absf(desk.ui._sculpt_angle-degrees)<.5)
	if degrees==90.:
		_key(KEY_SHIFT,true)
		await get_tree().process_frame
		_check(label+"_shift_free",absf(desk.ui._sculpt_angle-requested)<.5)
		_key(KEY_SHIFT,false)
		await get_tree().process_frame
		_check(label+"_detent",is_equal_approx(desk.ui._sculpt_angle,90.))
	_left(false)
	await get_tree().process_frame
	var box: AABB = desk.sheet.mesh_instance.mesh.get_aabb()
	var actual: float = desk.sheet.sculpt_angles.get(hinge,0.)
	_observed[label] = {"hinge":hinge,"angle":actual,"height_mm":box.size.y*1000.,"min_y_mm":box.position.y*1000.}
	return _check(label+"_lift",not desk.dragging and absf(actual-degrees)<.5 and desk.stats.sculpted_3d
			and desk.ui._sculpt_angle<0. and box.size.y>.10 and box.position.y>=-.005)

func _p2_fly(label: String) -> bool:
	if not await _launch(label):
		return false
	var art: Node = game.actor.art
	if not _check(label+"_glide",game.stats.sculpted_3d and game.actor.pilot_enabled and
			game.soul.locomotion=="GLIDE" and art._hull.size()==1):
		return false
	var piece: MeshInstance3D = art._hull[0]
	var bounds: AABB = piece.transform*piece.mesh.get_aabb()
	_observed[label+"_valley"] = {"form":game.soul.archetype,"height":bounds.size.y,"bottom":bounds.position.y}
	_check(label+"_exact_mesh",piece.mesh==desk.sheet.mesh_instance.mesh and art._wings.is_empty()
			and bounds.size.y>.10 and absf(bounds.position.y)<.001)
	return await _until(label+"_airborne",func(): return (game.actor.age>.85 and game.actor.position.is_finite()
			and game.actor.position.y>.15 and game.actor.distance_m>.1))

func _p2_butterfly() -> bool:
	await _click(desk.ui._buttons["guide:8"])
	if not _check("p2_butterfly_stock",desk.guide==8 and desk.step==0 and
			desk.sheet.paper_shape=="square" and desk.sheet.paper_type=="water"):
		return false
	await _fold("p2_butterfly_half",Vector2(-.39,0),Vector2(.39,0))
	await _tap(KEY_2)
	await _drag(Vector2(.31,-.39),Vector2(-.02,-.118))
	_check("p2_trim",desk.step==2 and desk.sheet.cuts.size()==1 and desk.sheet.last_trimmed_scraps.size()>=2)
	await _tap(KEY_U)
	await _until("p2_unfold_butterfly",func(): return not desk._busy())
	if not _check("p2_permanent_hinge",desk.guide==8 and desk.step==3 and desk.sheet.folds.is_empty()
			and not desk.sheet.stamps.is_empty() and desk.stats.symmetry>.98):
		return false
	await _tap(KEY_4)
	if not await _p2_camera("p2_butterfly",true):
		return false
	_v2_layout("p2_sculpt_layout",true)
	if not await _p2_lift("p2_butterfly",Vector2(.2,.1),55.):
		return false
	_check("p2_guide8_complete",desk.guide==8 and desk.step==4 and _observed.p2_butterfly.hinge<0)
	var angles: Dictionary = desk.sheet.sculpt_angles.duplicate()
	await _tap(KEY_Z)
	_check("p2_one_undo_per_drag",desk.sheet.sculpt_angles.is_empty() and desk.step==3 and desk.sheet.cuts.size()==1)
	_key(KEY_CTRL,true)
	_key(KEY_SHIFT,true)
	await _tap(KEY_Z)
	_key(KEY_SHIFT,false)
	_key(KEY_CTRL,false)
	_check("p2_sculpt_redo",desk.sheet.sculpt_angles==angles and desk.step==4)
	await _v2_settled("p2_butterfly_ready")
	await _capture("02_3d_sculpted_butterfly_desk.png",P2)
	if not await _p2_fly("p2_butterfly"):
		return false
	await _capture("03_3d_sculpted_butterfly_valley.png",P2)
	return await _return_to_desk("p2_butterfly")

func _p2_glider() -> void:
	var buttons: Dictionary = desk.ui._buttons
	await _tap(KEY_1)
	await _click(buttons.picker)
	await _click(buttons["guide:9"])
	if not await _p2_camera("p2_a4",false):
		return
	if not _check("p2_a4_stock",desk.guide==9 and desk.step==0 and
			desk.sheet.paper_shape=="a4" and desk.sheet.paper_type=="fire"):
		return
	await _fold("p2_reference",Vector2(.278,0),Vector2(-.278,0))
	await _tap(KEY_U)
	await _until("p2_reference_open",func(): return not desk._busy())
	_check("p2_guide9_crease",desk.step==2 and desk.sheet.folds.is_empty() and not desk.sheet.stamps.is_empty())
	await _fold("p2_left_corner",Vector2(-.278,-.393),Vector2(0,-.115))
	await _fold("p2_right_corner",Vector2(.278,-.393),Vector2(0,-.115))
	await _drag(Vector2(-.278,.1),Vector2(.278,.1),func(): _check("p2_spine_stack",desk._grip==Sheet.Grip.STACK))
	await _fold_result("p2_spine")
	for i in 2:
		await _tap(KEY_E)
		await _until("p2_turn_%d"%i,func(): return not desk._busy())
	if not _check("p2_guide9_horizontal",desk.guide==9 and desk.step==5 and desk.sheet.folds.size()==3
			and desk.stats.projected_bounds.size.distance_to(Vector2(.786,.278))<.001):
		return
	var tip := GeometryQA.mesh_corner(desk.sheet,Vector2.DOWN)
	var spine := GeometryQA.mesh_corner(desk.sheet,Vector2(.5,1))
	var fixed := GeometryQA.mesh_corner(desk.sheet,Vector2.ONE)
	if not _check("p2_wing_landmarks",tip.is_finite() and spine.is_finite() and fixed.is_finite()):
		return
	var x := tip.x+.19
	await _drag(Vector2(x,tip.z),Vector2(x,spine.z),func(): _check("p2_wing_surface",desk._grip==Sheet.Grip.SURFACE))
	await _fold_result("p2_wing1")
	if not _check("p2_upper_only",desk.guide==9 and desk.step==6 and desk.sheet.folds.size()==4 and
			absf(GeometryQA.mesh_corner(desk.sheet,Vector2.DOWN).z-spine.z)<.002 and
			absf(GeometryQA.mesh_corner(desk.sheet,Vector2.ONE).z-fixed.z)<.002):
		return
	await _tap(KEY_4)
	await _p2_camera("p2_first_wing",true)
	if not await _p2_lift("p2_wing1",Vector2(x,0),90.):
		return
	_check("p2_guide9_complete",desk.guide==9 and desk.step==7)
	await _tap(KEY_R)
	_check("p2_flat_preserves_folds",desk.sheet.sculpt_angles.is_empty() and desk.sheet.folds.size()==4)
	await _tap(KEY_Z)
	_check("p2_flat_undo",is_equal_approx(desk.sheet.max_sculpt_angle(),90.) and desk.sheet.folds.size()==4)
	await _tap(KEY_R)
	await _tap(KEY_1)
	await _tap(KEY_F)
	await _p2_camera("p2_wing_flip",false)
	var back := GeometryQA.mesh_corner(desk.sheet,Vector2.ONE)
	x = back.x-.19
	await _fold("p2_wing2",Vector2(x,back.z),Vector2(x,spine.z))
	if not _check("p2_wing2_after_flip",desk.sheet.folds.size()==5 and not desk.stack_mode and
			absf(GeometryQA.mesh_corner(desk.sheet,Vector2.ONE).z-spine.z)<.002):
		return
	await _tap(KEY_4)
	await _p2_camera("p2_second_wing",true)
	if not await _p2_lift("p2_wing2",Vector2(x,0),90.):
		return
	_check("p2_pick_second_wing",_observed.p2_wing2.hinge==desk.sheet._fold_steps.back().id)
	# Show the other face to the studio camera, then point the nose toward us.
	# When both leaves open away from their spine the broad horizontal wing
	# covers the old ray. Pinch the visible gold fuselage below the nose.
	await _tap(KEY_F)
	await _until("p2_show_opposite_wing",func(): return not desk._busy())
	for i in 2:
		await _tap(KEY_E)
		await _until("p2_nose_turn_%d"%i,func(): return not desk._busy())
	var exposed := Vector2(.075,-.12)
	if not await _p2_lift("p2_opposite",exposed,90.):
		return
	if not await _p2_lift("p2_fuselage",Vector2(939,547),80.,true):
		return
	var hinges: Array = desk.sheet._fold_steps
	var posed: AABB = desk.sheet.mesh_instance.mesh.get_aabb()
	_check("p2_three_hinges",desk.sheet.sculpt_angles.size()==3 and _observed.p2_opposite.hinge==hinges[3].id
			and _observed.p2_fuselage.hinge==hinges[2].id and posed.size.x>.22 and posed.size.z>.77)
	await _p2_orbit_glider()
	await _v2_settled("p2_glider_ready")
	await _capture("04_3d_sculpted_a4_glider_desk.png",P2)
	var angles: Dictionary = desk.sheet.sculpt_angles.duplicate()
	if not await _p2_fly("p2_a4"):
		return
	await _tap(KEY_E)
	var journal := Journal.new(true)
	var stored: Dictionary = journal.recall(0).get("sheet",{})
	_check("p2_a4_pin",journal.find_work(game.soul.structure_id)==0 and stored.get("paper_shape")=="a4"
			and stored.get("sculpt_angles",{})==angles)
	await _tap(KEY_TAB)
	if await _recall_row(0,"p2_a4"):
		_check("p2_recalled_3d",desk.sheet.paper_shape=="a4" and desk.sheet.sculpt_angles==angles and
				desk.sheet.folds.size()==5 and desk.stats.sculpted_3d and desk.sheet.mesh_instance.mesh.get_aabb().size.y>.10)

func _v2_p2_sculpt_and_master_feel() -> void:
	_v2_start_ms = Time.get_ticks_msec()
	var buttons: Dictionary = desk.ui._buttons
	await _tap(KEY_N)
	_v2_layout("p2_fold_layout",true)
	await _tap(KEY_2)
	_v2_layout("p2_cut_layout",true)
	await _tap(KEY_3)
	_v2_layout("p2_assembly_layout",false)
	await _click(buttons.sculpt)
	_check("p2_sculpt_dock",desk.tool=="sculpt")
	await _tap(KEY_1)
	await _v2_settled("p2_desk_ready")
	await _click(buttons.picker)
	_move_to(Vector2(1400,440))
	await get_tree().process_frame
	_v2_layout("p2_picker_layout",false)
	var visible := 0
	for i in 10:
		var button: Button = buttons.get("guide:%d"%i)
		if button!=null and button.is_visible_in_tree() and not button.disabled:
			visible+=1
	if not _check("p2_ten_guides",desk.catalog.size()==10 and visible==10):
		return
	await _capture("01_v2_p2_ui_and_guides.png",P2)
	if await _p2_butterfly():
		await _p2_glider()

func run(scene: Node) -> void:
	desk = scene
	game = desk.journey
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start_ms = Time.get_ticks_msec()
	OS.add_logger(_log)
	_sculpt_only = OS.get_cmdline_user_args().has("--qa-sculpt-only")
	_check("p2_output_directory",DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(P2))==OK)
	if _sculpt_only:
		if _check("gpu_display",DisplayServer.get_name()!="headless"):
			await RenderingServer.frame_post_draw
			await _v2_p2_sculpt_and_master_feel()
		_finish()
		return
	_check("output_directory",DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))==OK and
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROUND5))==OK and
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROUND6))==OK and
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROUND7))==OK and
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROUND8))==OK and
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROUND9))==OK and
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROUND10))==OK and
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(V2))==OK)
	if _check("gpu_display",DisplayServer.get_name()!="headless"):
		await _welcome()
		if not await _blank() or not await _lantern() or not await _spinner():
			_finish()
			return
		await _paper()
		await _upper_flap()
		await _flap_unfold()
		await _forgiving_plane()
		await _guide_departure()
		await _fine_multi_fold()
		await _overview()
		if await _assembly():
			await _play()
			if game.mode=="desk" and not game.drawer_open:
				_v2_start_ms = Time.get_ticks_msec()
				if await _v2_airplane():
					await _v2_butterfly()
					await _v2_p2_sculpt_and_master_feel()
	_finish()

func _legacy_shots() -> void:
	_check("two_screenshots",_shots.has("dragon_kit_panel.png") and _shots.has("dragon_firebreath.png"))
	var legacy_count := 0
	var phase_one_count := 0
	for path: String in _shot_paths.values():
		if path.begins_with(V2):
			phase_one_count += 1
		elif not path.begins_with(P2):
			legacy_count += 1
	_check("seventeen_screenshots",legacy_count==17 and _shots.has("mid_drag_wysiwyg.png")
			and _shots.has("after_release_wysiwyg.png") and _shots.has("upper_flap_mid_drag.png")
			and _shots.has("upper_flap_folded.png") and _shots.has("exaggerated_mirror_taut.png")
			and _shots.has("forgiving_guide_complete.png") and _shots.has("exaggerated_free_taut.png")
			and _shots.has("guide_auto_freeform.png") and _shots.has("fine_multi_fold_mid_drag.png")
			and _shots.has("fine_multi_fold_settled.png") and _shots.has("flap_pullback_angle.png")
			and _shots.has("flap_unfolded_flat.png"))
	_check("v2_four_screenshots",phase_one_count==4 and _shots.has("01_a4_flipped_back.png")
			and _shots.has("02_a4_rotated_wing_fold.png") and _shots.has("03_symmetric_trim_cut.png")
			and _shots.has("04_v2_desk_ui.png"))

func _finish() -> void:
	if _done:
		return
	_done = true
	OS.remove_logger(_log)
	_check("no_errors",_log.errors==0)
	_check("no_warnings",_log.warnings==0)
	if not _sculpt_only:
		_legacy_shots()
	_check("p2_four_screenshots",_shots.size()==(4 if _sculpt_only else 25) and
			_shots.has("01_v2_p2_ui_and_guides.png") and _shots.has("02_3d_sculpted_butterfly_desk.png") and
			_shots.has("03_3d_sculpted_butterfly_valley.png") and _shots.has("04_3d_sculpted_a4_glider_desk.png"))
	_check("no_stuck_states",_stuck.is_empty() and game.mode=="desk" and not get_tree().paused)
	var report := {"passed":_failures.is_empty(),"failures":_failures,"checks":_checks,"observed":_observed,
		"renderer":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),
		"resolution":[RES.x,RES.y],"duration_ms":Time.get_ticks_msec()-_start_ms,"screenshots":_shots,
		"screenshot_paths":_shot_paths,
		"events":_events,"keys":_keys,"final_mode":game.mode,"stuck_states":_stuck,"runtime_errors":_log.errors,
		"runtime_warnings":_log.warnings,"local_compiler":game.force_local}
	var reports := [P2+"player_sim_report.json"]
	if not _sculpt_only:
		reports.append_array([OUT+"player_sim_report.json",ROUND5+"round5_report.json",ROUND6+"round6_report.json",
				ROUND7+"round7_report.json",ROUND8+"round8_report.json",ROUND9+"round9_report.json",
				ROUND10+"round10_report.json",V2+"player_sim_report.json"])
	for path: String in reports:
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file!=null:
			file.store_string(JSON.stringify(report,"  "))
			file.close()
		else:
			_check("report_write_"+path,false)
	print("PLAYER_QA ",JSON.stringify({"passed":_failures.is_empty(),"failures":_failures,
		"finger_tracking_px":_observed.get("finger_tracking_px"),"max_step_jump_mm":_observed.get("max_step_jump_mm"),
		"checks":_checks.size(),"duration_ms":report.duration_ms,"events":_events}))
	desk.shutdown(0 if _failures.is_empty() else 1)
