extends Node
## Run with the real Forward+ renderer: Godot --path . -- --qa-m1
## Gestures use the same snap solver, animated release and analyzer as pointer input.
const GeometryQA := preload("res://scripts/qa_geometry.gd")
const Sheet := preload("res://scripts/paper_sheet.gd")
const Guides := preload("res://scripts/origami_guides.gd")
const Analyzer := preload("res://scripts/origami_analyzer.gd")
const RuntimeLog := preload("res://scripts/qa_runtime_log.gd")
const DIRECTORY := "res://qa_shots/m1/"
const RESOLUTION := Vector2i(1920,1080)
var desk: Node
var failures: Array[String] = []
var frames: Array = []
var captures := {}
var fps := 0.0
var stress: Dictionary = {}
var _start_ms: int
var _done := false
var _errors := RuntimeLog.new()
var _check_count := 0
var _passed_guides := 0
var _passed_kits := 0

func _check(result: bool,reason: String) -> void:
	_check_count+=1
	if not result and not failures.has(reason):
		failures.append(reason)
		print("M1_CHECK_FAILED ",reason)

func _process(_delta: float) -> void:
	if not _done and _start_ms>0 and Time.get_ticks_msec()-_start_ms>105000:
		_done=true
		print("M1_QA ",JSON.stringify({"passed":false,"reason":"GPU capture watchdog","shots":frames.size()}))
		desk.shutdown(2)

func _wait(frames_to_render := 3) -> void:
	for i in frames_to_render:
		await RenderingServer.frame_post_draw

func _idle() -> void:
	var deadline := Time.get_ticks_msec()+4000
	while desk.commit_left>0.0 or desk.iron_left>0.0 or desk.reverse_left>0.0:
		if Time.get_ticks_msec()>deadline:
			_check(false,"Fold animation timeout")
			break
		await get_tree().process_frame
	await _wait(2)

func _stats() -> Dictionary:
	var result: Dictionary=desk.stats.duplicate(true)
	result.erase("projected_bounds")
	return result

func _shot(id: String) -> void:
	await _wait(4)
	var pic := get_viewport().get_texture().get_image()
	if pic==null or pic.is_empty():
		_check(false,"Empty GPU readback "+id)
		return
	_check(pic.get_size()==RESOLUTION,"Incorrect output dimensions "+id+" "+str(pic.get_size()))
	var path := DIRECTORY+id+".png"
	var result := pic.save_png(path)
	_check(result==OK,"PNG export "+id)
	if result!=OK:
		return
	var reopened := Image.load_from_file(path)
	_check(reopened!=null and reopened.get_size()==RESOLUTION,"PNG readback "+id)
	if reopened!=null:
		var paper := reopened.get_pixel(960,510)
		var mat := reopened.get_pixel(581,598)
		var distinct := absf(paper.r-mat.r)+absf(paper.g-mat.g)+absf(paper.b-mat.b)
		_check(distinct>.014,"Blank capture "+id)
	frames.append(id+".png")
	captures[id]=_stats()
	print("M1_SHOT ",id," ",str(pic.get_size())," tier=",desk.stats.craft_tier," symmetry=%.4f"%desk.stats.symmetry)

func _gesture(a: Vector2,b: Vector2,free := false) -> void:
	var ok: bool=desk.begin_gesture(a,free)
	_check(ok,"Grab "+str(a))
	if not ok:
		return
	desk.move_gesture(b,free)
	desk.release_gesture()
	await _idle()

func _curl_measurement() -> void:
	desk.view(-18.,-49.,1.78,true)
	_check(desk.begin_gesture(Vector2(-.39,-.39)),"First corner")
	desk.move_gesture(Vector2.ZERO,false,1.0)
	await _wait(7)
	var begin := Time.get_ticks_usec()
	const N := 55
	for i in N:
		desk.move_gesture(Vector2.ZERO,false,.48+.17*sin(TAU*i/N))
		await RenderingServer.frame_post_draw
	var elapsed := Time.get_ticks_usec()-begin
	fps=N*1000000.0/maxi(1,elapsed)
	_check(is_finite(fps) and fps>0,"GPU frame timer")
	desk.move_gesture(Vector2.ZERO,false,1.0)
	var bounds: AABB=desk.sheet.mesh_instance.mesh.get_aabb()
	_check(bounds.size.y>.025 and desk._locked,"Curled paper must arch and snap")
	var tip := GeometryQA.mesh_corner(desk.sheet,Vector2.ZERO)
	_check(tip.is_finite() and Vector2(tip.x,tip.z).length()<.002,"Held corner must track the center")
	_check(tip.y>=0.0 and tip.y<.015,"Held corner must stay close to the mat")
	await _shot("02_mid_curl_fold")
	desk.move_gesture(Vector2(-.02,-.02))
	desk.release_gesture()
	await _idle()
	_check(desk.step==1 and desk.sheet.folds.size()==1 and desk.sheet.folds.back().target==Vector2.ZERO
			and desk.sheet.stamps.back().gold,"In-zone guided press finishes at golden target")

func _swallow() -> Dictionary:
	desk.view(0.,-62.,1.86,true)
	desk.select_guide(4)
	for i in 6:
		var g: Dictionary=desk.current_step()
		if g.is_empty():
			_check(false,"Missing swallow gesture "+str(i+1))
			break
		await _gesture(g.a,g.b)
		_check(desk.guide==4 and desk.step==i+1,"Swallow step "+str(i+1))
	var result: Dictionary=desk.sheet.snapshot()
	var gold := 0
	for mark in result.stamps:
		if mark.gold:
			gold+=1
	_check(desk.stats.fold_count==6 and desk.stats.craft_tier=="artisan" and desk.stats.symmetry>.98 and gold>=6,"Gold swallow")
	await _shot("03_artisan_plane_gold")
	return result

func _crooked() -> void:
	desk.action("fresh")
	desk.view(-7.,-61.,1.90,true)
	await _gesture(Vector2(-.39,-.39),Vector2(-.003234,-.094828),true)
	await _gesture(Vector2(.39,-.39),Vector2(.276358,.19436),true)
	await _gesture(Vector2(-.39,.39),Vector2(.360266,-.117111),true)
	_check(desk.stats.craft_tier=="quirky" and desk.stats.fold_count==3 and desk.stats.symmetry<.62,"Asymmetric freeform")
	await _shot("04_crooked_ugly_plane")

func _slits() -> void:
	desk.action("fresh")
	desk.action("water")
	desk.action("cut")
	desk.view(6.,-57.,1.93,true)
	for x: float in [-.09,.09]:
		await _gesture(Vector2(x,.39),Vector2(x,-.03),true)
	desk.action("fold")
	await _gesture(Vector2(-.39,.39),Vector2(-.435,-.09),true)
	await _gesture(Vector2(.39,.39),Vector2(.18,-.035),true)
	_check(desk.stats.cut_count==2 and desk.stats.fold_count==2 and desk.sheet.faces.size()>=5,"Cut-and-fold")
	await _shot("05_kirigami_cut_and_fold")

func _tank() -> void:
	desk.view(-9.,-55.,2.16,true)
	desk.action("kit_tank")
	await get_tree().create_timer(2.27).timeout
	var mix: Dictionary=desk.stats.material_mix
	_check(desk.tray.parts.size()==5 and mix.cardstock>0.0 and mix.fire>0.0,"Mixed assembly")
	_check(desk.stats.symmetry>=.88 and desk.stats.tier_name=="金线名物","Rotated tank symmetry")
	_check(absf(desk.stats.cavity-.679173)<.00001,"Tank cavity calibration")
	_check(desk.tray.locked and not desk.tray.parts.is_empty() and desk.tray.parts.back().tilt==28,"Barrel angle and tab")
	await _shot("06_mixed_tank_assembly")

func _unfold(previous: Dictionary) -> void:
	desk.action("fold")
	desk.sheet.restore(previous)
	desk.refresh()
	desk.view(0.,-67.,1.945,true)
	# Add a freehand valley fold to the aligned pattern. The reopened sheet
	# must show plain white fibre beside the earlier metallic lines.
	await _gesture(Vector2(0,-.39),Vector2(.087,.125),true)
	_check(desk.sheet.folds.size()==7 and not desk.sheet.stamps.back().gold,"White crease before R")
	var before: PackedByteArray=desk.sheet.crease_tex.get_image().get_data()
	desk.action("unfold")
	await _wait(2)
	_check(desk.reverse_left>0.0 and desk.marks.mesh.get_surface_count()==0,"No ink during reverse replay")
	await _idle()
	_check(desk.sheet.faces.size()==1 and desk.sheet.folds.is_empty(),"Flat sheet after R")
	var after: PackedByteArray=desk.sheet.crease_tex.get_image().get_data()
	_check(before==after and after.size()==512*512*2 and not desk.sheet.stamps.is_empty(),"Crease canvas retained by R")
	var white := 0
	var gold := 0
	for i in range(0,after.size(),2):
		if after[i]>96 and after[i+1]<4:
			white+=1
		if after[i+1]>32:
			gold+=1
	_check(white>100 and gold>100,"R and G crease coverage")
	await _shot("07_unfold_permanent_creases")

func _replay_recipe(sheet: Sheet,label: String,steps: Array) -> bool:
	for i in steps.size():
		var g: Dictionary=steps[i]
		var stage := "%s step %d (%s)"%[label,i+1,g.text]
		if g.action=="store":
			sheet.reset_sheet(sheet.paper_type)
			continue
		if g.action=="unfold_last":
			var opened := sheet.unfold_last(false)
			_check(opened,stage+" did not open")
			if not opened:
				return false
			continue
		if g.action=="flip" or g.action=="rotate":
			for turn in g.get("turns",1):
				var angle := 45.0 if g.get("direction","right")=="right" else -45.0
				var moved := sheet.flip_over() if g.action=="flip" else sheet.rotate_paper(angle)
				_check(moved,stage+" could not turn the stock")
				if not moved:
					return false
				sheet.finish_motion()
			if not g.has("next_fold"):
				continue
			g=g.next_fold
		if g.action=="sculpt":
			var pick := sheet.sculpt_pick(g.a)
			var lifted: bool = not pick.is_empty() and sheet.set_sculpt_angle(pick.fold_id,g.angle)==g.angle \
				and sheet.mesh_instance.mesh.get_aabb().size.y>.05
			_check(lifted,stage+" could not raise the hinge")
			if not lifted:
				return false
			continue
		if g.action not in ["fold","cut"]:
			continue
		if g.has("material"):
			sheet.set_paper_type(g.material)
		var ok: bool
		if g.action=="fold":
			var tip := sheet.clamp_drag_target(g.a,g.b,g.mirror,g.grip)
			var unchanged := tip.distance_to(g.b)<=Sheet.EPS
			_check(unchanged,stage+" clamped from %s to %s"%[g.b,tip])
			if not unchanged:
				return false
			ok=sheet.commit_fold(g.a,g.b,1.0,g.mirror,g.grip)
		else:
			ok=sheet.cut_segment(g.a,g.b,g.get("trim",false))
		_check(ok,stage+" rejected")
		if not ok:
			return false
	return true

func _recipe_checks() -> void:
	# Kits normally commit directly. Exercise pointer limits on their folds too.
	const CAVITIES := {"boat":.279187, "lantern":.207590, "swallow":.317060, "spring_frog":.328142}
	var sheet := Sheet.new()
	sheet.visible=false
	add_child(sheet)
	for entry: Dictionary in desk.catalog:
		sheet.reset_sheet(entry.get("material","fire"),entry.get("shape","square"))
		if _replay_recipe(sheet,entry.name,entry.steps):
			_passed_guides+=1
			if CAVITIES.has(entry.id):
				var stats := Analyzer.analyze([sheet.snapshot()])
				_check(absf(stats.cavity-CAVITIES[entry.id])<.00001,entry.name+" cavity calibration")
	for id: String in ["tank","robot","dragon"]:
		var plans := Guides.kit_steps(id)
		var passed := not plans.is_empty()
		for i in plans.size():
			var part: Dictionary=plans[i]
			sheet.reset_sheet(part.paper_type,"square")
			if not _replay_recipe(sheet,"%s kit part %d"%[id,i+1],part.steps):
				passed=false
		if passed:
			_passed_kits+=1
	sheet.free()
	desk.action("kit_dragon")
	_check(desk.stats.craft_tier=="artisan" and absf(desk.stats.cavity-.424666)<.00001,
			"Dragon kit tier and cavity calibration")
	_check(_passed_guides==10 and _passed_kits==3,"Eight original guides, both showcases and three kits retain exact targets")

func _guide_history_checks() -> void:
	var material: String=desk.sheet.paper_type
	desk.select_guide(5)
	# Take the reflected side, 10 cm away from the nominal start.
	var corner := Vector2(.29,-.39)
	var tip := Vector2(.08,-.24)
	await _gesture(corner,tip)
	_check(desk.guide==5 and desk.step==1 and not desk.mirror and desk.sheet.folds.size()==1
			and desk.sheet.folds.back().start.distance_to(corner)<.0001
			and desk.sheet.folds.back().target.distance_to(tip)<.0001,"Casual mirrored grab retains both endpoints")
	desk.action("mirror")
	desk.action("unfold")
	var flat_step: int=desk.step
	var flat_mirror: bool=desk.mirror
	_check(desk.guide==5 and desk.sheet.folds.is_empty(),"Unfold retains the active guide")
	desk.action("undo")
	_check(desk.guide==5 and desk.step==1 and desk.mirror and desk.stats.fold_count==1,
			"Undo unfold restores manual mirror override")
	desk.action("redo")
	_check(desk.guide==5 and desk.step==flat_step and desk.mirror==flat_mirror and desk.sheet.folds.is_empty(),
			"Redo unfold restores the flat guide state")

	desk.action("fresh")
	desk.select_guide(5)
	for i in 4:
		var g: Dictionary=desk.catalog[5].steps[i]
		await _gesture(g.a,g.b)
	_check(desk.guide==5 and desk.step==4 and desk.tool=="cut","Frog guide reaches slit")
	await _gesture(Vector2(0,.155),Vector2(0,.05))
	_check(desk.guide==5 and desk.step==5 and desk.tool=="fold" and desk.stats.cut_count==1,
			"Short same-direction slit advances to fold")
	desk.action("undo")
	_check(desk.guide==5 and desk.step==4 and desk.tool=="cut" and desk.stats.cut_count==0,
			"Undo slit restores scissors and prompt")
	desk.action("redo")
	_check(desk.guide==5 and desk.step==5 and desk.tool=="fold" and desk.stats.cut_count==1,
			"Redo slit restores fold tool and next prompt")
	desk.action("fresh")
	desk.action(material)

func _interaction_checks() -> void:
	# Exercise restoration, unlocking, tilt and real magnetic docking without
	# injecting synthetic shape labels into the analyzer.
	desk.action("undo")
	_check(desk.stats.fold_count==7,"Undo unfold")
	desk.action("redo")
	_check(desk.stats.fold_count==0,"Redo unfold")
	desk.action("fresh")
	_check(desk.sheet.stamps.is_empty(),"Fresh canvas")
	desk.select_guide(0)
	var a := Vector2(-.39,-.39)
	_check(desk.begin_gesture(a),"Micro drag grab")
	# Slide past the outside of a corner along a ray with no hinge. The
	# projected pull should shorten smoothly, then vanish on backtracking.
	desk.move_gesture(a+Vector2(-.08,.06),true)
	desk.move_gesture(a+Vector2(-.05,0),true)
	_check(desk.target.distance_to(a+Vector2(-.032,.024))<.0001 and desk.sheet._temporary,
			"Unsupported corner pull projects onto the last valid direction")
	desk.move_gesture(a,true)
	_check(desk.target==a and not desk.sheet._temporary and not desk._locked,
			"Returning to the pinch clears the projected curl")
	desk.move_gesture(a.move_toward(Vector2.ZERO,.008))
	desk.release_gesture()
	_check(not desk.sheet._temporary and desk.commit_left==0. and desk.sheet.folds.is_empty(),"Cancel 8 mm wiggle")
	_check(desk.begin_gesture(a),"Guided press grab")
	var free_tip := Vector2(.004,-.003)
	desk.move_gesture(free_tip,true)
	_check(desk.target==free_tip and not desk._locked,"Shift bypasses guide and angle")
	var near_goal := a.normalized()*.052
	desk.move_gesture(near_goal)
	desk.release_gesture()
	_check(desk.commit_left>0. and desk.target.distance_to(near_goal)<.0001,"No hard jump at 52 mm")
	await _idle()
	_check(desk.step==1 and desk.sheet.folds.size()==1 and desk.sheet.folds.back().target.distance_to(near_goal)<.0001
			and desk.sheet.stamps.back().gold,"52 mm earns accurate credit outside the magnet without moving the fold")
	await _guide_history_checks()
	desk.select_guide(0)
	await _gesture(Vector2(.39,.39),Vector2(.1,.15),true)
	_check(desk.guide==0 and desk.step==0 and desk.stats.fold_count==1,"Wrong corner retains first guide step")
	desk.action("undo")
	_check(desk.guide==0 and desk.step==0 and desk.stats.fold_count==0,"Undo wrong corner restores first step")
	desk.action("cancel")
	_check(desk.guide==-1,"Esc explicitly exits the guide")
	desk.tray.clear()
	desk.action("store")
	_check(desk.tray.parts.size()==1 and desk.sheet.folds.is_empty(),"Store and replenish")
	desk.action("water")
	desk.action("store")
	desk.action("assemble")
	if desk.tray.parts.size()==2:
		var pa: Vector3=desk.tray.parts[0].position
		var pb: Vector3=desk.tray.parts[1].position
		desk.tray.start_drag(1,Vector2(pb.x,pb.z))
		desk.move_gesture(Vector2(pa.x+.005,pa.z))
		desk.release_gesture()
		_check(desk.tray.locked,"Magnetic connector on drag")
		for op in ["left","right","tilt","tilt","tilt","up","down","smaller","larger"]:
			desk.action(op)
		_check(desk.tray.parts[1].tilt==90,"Upright part")
		desk.action("delete")
		desk.action("undo")
		_check(desk.tray.parts.size()==2,"Deleted part restoration")
	desk.action("kit_robot")
	_check(desk.tray.parts.size()==4 and desk.stats.cut_count>0 and desk.stats.material_mix.water>0,"Robot kit")
	_check(desk.stats.symmetry>=.88 and desk.stats.tier_name=="金线名物","Upright robot symmetry")
	_check(absf(desk.stats.cavity-.953107)<.00001,"Robot cavity calibration")
	desk.action("awaken")
	await get_tree().create_timer(.4).timeout
	_check(desk.breath_left>0. and not desk._breath_records.is_empty()
			and not desk.marks.is_visible_in_tree(),"Awakening preview without marks")
	if not desk._breath_records.is_empty():
		var motion: Dictionary=desk._breath_records.front()
		_check(motion.node.transform.origin.distance_to(motion.original.origin)>.02,"Living lift")
	desk.journey.command("recall")
	await get_tree().create_timer(.45).timeout
	desk.view(55.,-99.,.70,true)
	_check(desk.yaw==35.0 and desk.pitch==-82.0 and desk.distance>=1.1,"Camera clamps")
	desk.action("view")
	_check(desk.yaw_target==0.0 and desk.pitch_target==-64.0,"Camera reset")

func run(scene: Node) -> void:
	desk=scene
	OS.add_logger(_errors)
	_start_ms=Time.get_ticks_msec()
	_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY))==OK,"Create screenshot directory")
	if DisplayServer.get_name()=="headless":
		_check(false,"--qa-m1 requires a display and GPU")
	else:
		desk.select_guide(0)
		await _wait(10)
		await _shot("01_desk_initial")
		await _curl_measurement()
		var swallow := await _swallow()
		await _crooked()
		await _slits()
		await _tank()
		await _unfold(swallow)
		await _interaction_checks()
		_recipe_checks()
	stress=GeometryQA.run(self)
	_check(stress.passed,"Geometry: "+str(stress.failures))
	_check(frames.size()==7,"Seven PNGs")
	OS.remove_logger(_errors)
	_check(_errors.errors==0,"Godot runtime errors")
	_check(_errors.warnings==0,"Godot runtime warnings")
	var result := {"passed":failures.is_empty(),"failures":failures,"fps":snappedf(fps,.01),
		"check_count":_check_count,"runtime_errors":_errors.errors,"runtime_warnings":_errors.warnings,
		"renderer":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),
		"resolution":[1920,1080],"shots":frames,"stress":stress,
		"guides_passed":_passed_guides,"kits_passed":_passed_kits,
		"duration_ms":Time.get_ticks_msec()-_start_ms}
	print("M1_QA ",JSON.stringify(result))
	result["captures"]=captures
	var out := FileAccess.open(DIRECTORY+"metrics.json",FileAccess.WRITE)
	if out!=null:
		out.store_string(JSON.stringify(result,"  "))
		out.close()
	else:
		_check(false,"Metrics output")
	_done=true
	desk.shutdown(0 if failures.is_empty() else 1)

