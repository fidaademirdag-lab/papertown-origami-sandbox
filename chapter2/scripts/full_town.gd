extends Node3D
const L=preload("res://scripts/landmarks.gd")
const C=preload("res://scripts/paper_craft.gd")
const Shell=preload("res://scripts/town_shell.gd")
const Plants=preload("res://scripts/ecology.gd")
const School=preload("res://scripts/school.gd")
const Canal=preload("res://scripts/canal.gd")
const Chloe=preload("res://scripts/chloe.gd")
const Chapter=preload("res://scripts/chapter.gd")
const Journey=preload("res://scripts/qa_full_town_journey.gd")
const Air=preload("res://scripts/atmosphere.gd")
const Camera=preload("res://scripts/camera_rig.gd")
const Audio=preload("res://scripts/soundscape.gd")
const Album=preload("res://scripts/photo_session.gd")
const HUDBoard=preload("res://scripts/hud_canvas.gd")
const Traces=preload("res://scripts/fold_traces.gd")
const Wayfinding=preload("res://scripts/wayfinding.gd")
const Desk=preload("res://scripts/desk_session.gd")
const Throw=preload("res://scripts/throw_session.gd")
var desk:Desk
var thrower:Throw
const Forms=preload("res://scripts/folded_tools.gd")
var props:Forms
var last_mouse:=Input.MOUSE_MODE_VISIBLE
var board: HUDBoard
var previews: Traces
var guidance:=false
var inputs: Array=[]
var completing:=0.
var shot_test:=OS.get_environment("CH2_GAMEPLAY_PREVIEW")=="1"
var bookmarks:=OS.get_environment("RUN_CH2_BOOKMARK_QA")=="1"
var next_bookmark:=0
var auto_test:=OS.get_environment("RUN_CH2_AUTO_QA")=="1"
var recording:=false
var captures:=0
var path_views: Array=[]
var path_labels: Array=[]
var audit_marks: Array=[]
var occlusion_count:=0
var camera_checks:=0
var closest_lens:=INF
var worst_sequence:=0
var current_sequence:=0
var last_audit:=""
var bookmark_ledger: Array=[]
var bookmark_errors:=0
var cam: Camera
var atmosphere: Air
var audio: Audio
var hud:CanvasLayer
var album:Album
enum Mode { PLAY_CHLOE, DIRECTOR, FREE_ORBIT }
var mode:=Mode.PLAY_CHLOE
var town:=Shell.new()
var plants:=Plants.new()
var school:=School.new()
var canal:=Canal.new()
var player:=Chloe.new()
var game:=Chapter.new()
var journey:=Journey.new()
var qa:=OS.get_environment("RUN_CH2_FULL_QA")=="1"
var photos:=OS.get_environment("CAPTURE_CH2_TOWN_SHOTS")=="1"
var headless:=DisplayServer.get_name()=="headless"
var finished:=false
var _is_daytime:bool:
	get:return game._is_daytime
var dawn:=0.

func _ready():
	seed(241225)
	add_child(town)
	town.build()
	add_child(plants)
	plants.build(town)
	add_child(school)
	school.build()
	add_child(canal)
	canal.build(town,plants)
	add_child(player)
	add_child(game)
	plants.walker=player
	if not (qa or bookmarks or auto_test or photos):
		var path:=OS.get_data_dir().path_join("Godot/app_userdata/牧月纸镇 · 草稿纸屋/river_paper.json")
		game.river_source=Chapter.river_paper(path)
	game.bind(town,plants,school,canal,player)
	add_child(journey)
	journey.bind(game)
	journey.completed.connect(_on_complete)
	game.qa=qa or bookmarks
	game.simulation=photos or auto_test
	if not headless:
		atmosphere=Air.new()
		add_child(atmosphere)
		atmosphere.build(town,plants,canal)
		cam=Camera.new()
		add_child(cam)
		cam.build(game)
		journey.arrived_at.connect(cam.showcase)
		previews=Traces.new()
		add_child(previews)
		previews.build(game)
		if not photos:
			audio=Audio.new()
			add_child(audio)
			audio.build()
			game.sound.connect(audio.play)
			_build_ui()
	if bookmarks:
		journey.test_presets=true
		_begin(1,false)
	elif auto_test:
		if audio:audio.set_mute(true)
		_begin(1,true)
	elif qa:
		journey.start(1,true,true)
	elif photos:
		if headless:
			push_error("Forward+ viewport required for screenshots")
			get_tree().quit(1)
			return
		album=Album.new()
		add_child(album)
		album.call_deferred("run",self)
	elif "--cottage" in OS.get_cmdline_user_args():
		game.preset(3)
		game.last_safe=Vector3(11.62,7.66,-37.47)
		player.place(game.last_safe)
		game.manual=true
		game.help_time=8.
		if cam:
			cam.center()
			cam.yaw=.063
			cam.pitch=-.18
		print("COTTAGE_START ",player.position)
	elif "--twins" in OS.get_cmdline_user_args():
		game.preset(2)
		game.last_safe=Vector3(4.65,7.63,-31.05)
		player.place(game.last_safe)
		game.manual=true
		if cam:
			cam.center()
			cam.yaw+=deg_to_rad(15.)
			cam.pitch=deg_to_rad(-1.5)

		print("TWINS_START watch=",player.watch.visible," position=",player.position)
	print("CH2_READY | ",Mode.keys()[mode]," | 4.7.2 | ",ProjectSettings.globalize_path("user://"))

func _physics_process(dt: float):
	if finished:return
	if next_bookmark>0:
		var next:=next_bookmark
		next_bookmark=0
		_begin(next,false)
	if board and (board.journal or desk.active):return
	if not inputs.is_empty():
		for id in inputs.duplicate():_perform(id)
		inputs.clear()
	if board and (board.journal or desk.active):return
	if journey.playing:
		journey.tick(dt)
	elif mode==Mode.PLAY_CHLOE and cam and not photos and not (board and board.ended):
		_drive_player(dt)
	else:
		player.drive(dt,Vector3.ZERO,0)
	game.tick(dt)
	if board:props.update_prop(dt)
	if _is_daytime:
		dawn=move_toward(dawn,1.,dt/2.38)
		town.set_day(dawn)
	else:
		dawn=0.
		town.set_day(0.)

func _process(dt: float):
	if not headless and cam:
		atmosphere.light(dawn)
		atmosphere.paper_light(player.global_position)
		atmosphere.flecks.global_position=player.global_position+Vector3.UP*2.8
		if not (board and (board.journal or desk.active)):
			if thrower and thrower.active:thrower.camera()
			else:
				cam.update(dt,journey)
				if thrower and thrower.returning:thrower.return_camera(dt)
		if audio:audio.mix_ambience(dt,player.global_position,dawn)
		if auto_test and journey.playing:
			_camera_audit()
		if board:
			board.nav=Wayfinding.next(game)
			board.guides=guidance
			previews.aim_direction=_leap_dir()
			previews.update(cam,not desk.active and not thrower.active and not board.quiet and not board.journal and not board.ended and mode!=Mode.FREE_ORBIT,guidance and mode==Mode.PLAY_CHLOE,board.nav)
			if completing>0.:
				completing-=dt
				if completing<=0.:
					board.ended=true
					Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _on_complete(ok: bool):
	if bookmarks:
		bookmark_ledger.append("F%d %s  checks=%d  walked=%.2f" % [journey.beat,"PASS" if ok else "FAIL",journey.assertions,journey.walker.walked])
		if not ok:bookmark_errors+=1
		if journey.beat<9:
			next_bookmark=journey.beat+1
		else:
			finished=true
			var saved:=FileAccess.open("res://verification/bookmarks.txt",FileAccess.WRITE)
			saved.store_string("\n".join(bookmark_ledger)+"\n")
			saved.close()
			print("BOOKMARKS ",bookmark_ledger)
			get_tree().quit(bookmark_errors)
	elif auto_test:
		finished=true
		print("DIRECTOR_END success=",ok," rear_exit=",game.has("rear")," bank=",game.has("far")," shots=",captures," camera_checks=",camera_checks," occluded=",occlusion_count," longest=",worst_sequence," closest=",closest_lens)
		_end_recording.call_deferred(ok)
	elif qa:
		finished=true
		get_tree().quit(0 if ok else 1)

func _build_ui():
	hud=CanvasLayer.new()
	hud.name="PapercraftHUD"
	add_child(hud)
	board=HUDBoard.new()
	hud.add_child(board)
	board.setup(self)
	board.command.connect(_on_command)
	game.cue.connect(func(id):
		if id=="finish":completing=3.45
	)
	game.recovered.connect(func(_id):
		cam.center()
	)
	game.checkpoint_written.connect(func(_path):
		if game.complete:board.note("已记录第二章进度")
	)
	desk=Desk.new()
	add_child(desk)
	desk.setup(self)
	thrower=Throw.new()
	add_child(thrower)
	thrower.setup(self)
	props=Forms.new()
	player.add_child(props)
	props.setup(self)
	if shot_test:_previews.call_deferred()

func _previews():
	game.simulation=true
	for i in 5:
		match i:
			1:
				board.journal=true
			2:
				board.journal=false
				_switch(1)
				game.preset(3)
				player.place(L.MAT+Vector3.UP*.05,PI/2.)
				game.flag("home")
				game.flag("green")
				game.flag("frog")
				game.act("fold_green")
				cam.center()
				cam.yaw=.95
			3:
				_switch(0)
				game.preset(5)
				player.place(Vector3(-.94,10.81,-37.57),0.)
				cam.center()
			4:
				game.preset(9)
				cam.center()
				dawn=1.
				player.place(Vector3(9.16,16.07,-83.5),-2.32)
				cam.yaw=.69
				cam.pitch=-.44
		for j in (285 if i==4 else 42):await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		var im:=get_viewport().get_texture().get_image()
		im.save_png("res://verification/hud_%d.png"%i)
		im.resize(960,576,Image.INTERPOLATE_LANCZOS)
		im.save_png("res://verification/hud_small_%d.png"%i)
	get_tree().quit()

func _on_command(id: String):
	if id.begins_with("m") and id.length()==2:
		_switch(id.right(1).to_int())
	elif id.begins_with("b") and id.length()==2:
		_begin(id.right(1).to_int(),false)
	elif id.begins_with("f") and id.length()==2:
		inputs.append("tool"+id.right(1))
	else:
		match id:
			"auto":
				if journey.playing and journey.autoplay:
					journey.stop()
					cam.cancel()
					board.note("已停止，按 F11 可切换视角")
				else:_begin(1,true)
			"journal","resume":_toggle_journal()
			"guide":
				guidance=not guidance
			"free_home":cam.free_at(Vector3(0,6.,-32.),74.)
			"restart":_new_game()
			"safe":
				if board.journal:_toggle_journal()
				_switch(0)
				var at:=game.last_safe
				if game.has("bank") and not game.has("far"):at=L.NEAR
				if game.has("loft") and not game.has("cross"):at=L.LOFT
				game.recover("手账",at)
			"hide_end":
				board.ended=false
				_switch(0)
			"save","load":_files(id)
			"sound":
				audio.set_mute(not audio.muted)
				board.note("声音已关闭" if audio.muted else "声音已开启")

func pause_world(stop:bool):
	for obj in [town,plants,player,canal,school]:
		obj.process_mode=Node.PROCESS_MODE_DISABLED if stop else Node.PROCESS_MODE_INHERIT

func open_page(idx:int,learned:bool):
	if not board.journal:_toggle_journal(false)
	board.switch_page(idx,learned)

func _toggle_journal(sound:=true):
	board.journal=not board.journal
	inputs.clear()
	if board.journal:
		last_mouse=Input.mouse_mode
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		cam.aim=false
		cam.orbiting=false
		board.quiet=false
		if sound:audio.play("journal_open")
	else:
		Input.mouse_mode=last_mouse
		if desk.active:desk.station.ui.visible=true
		audio.play("journal_close")
	pause_world(board.journal or desk.active)

func _switch(new_mode: int):
	if thrower:thrower.finish_view()
	if journey.playing:journey.stop()
	mode=clampi(new_mode,0,2) as Mode
	game.manual=mode==Mode.PLAY_CHLOE
	if game.manual:game.directing=false
	if cam:
		cam.enter(mode)
		cam.aim=false
	if board:
		board.ended=false
		board.quiet=false
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	inputs.clear()

func _begin(i: int, auto: bool):
	if board and board.journal:_toggle_journal()
	_switch(Mode.DIRECTOR)
	completing=0
	journey.start(i,auto,bookmarks,true)
	if cam:
		cam.center()
		cam.aimed_recently=0.
	dawn=1. if i>5 else 0.

func _new_game():
	if board.journal:_toggle_journal()
	_switch(0)
	completing=0.
	game.reset()
	dawn=0.
	cam.center()
	board.note("已重新开始")

func _files(id: String):
	if id=="save":
		if game.directing or journey.playing or player.action!="" or plants.lantern.is_ascending or is_instance_valid(plants.lit_shot) or not player.grounded:
			board.note("请在落脚后保存，演绎不会覆盖手动进度")
			return
		for k in plants.knots.values():
			if k._burning:
				board.note("暂时无法保存")
				return
		if game.save_to(game.save_path(true)):board.note("进度已经写入手账")
	else:
		var d:=game.parse_save(game.save_path(true))
		if d.is_empty():d=game.parse_save(game.save_path())
		if d.is_empty():
			board.note("还没有可读取的进度")
			return
		if board.journal:_toggle_journal()
		_switch(0)
		completing=0
		game.restore(d)
		cam.center()
		dawn=1. if _is_daytime else 0.
		board.note("已读档")

func _drive_player(dt: float):
	if thrower.active:
		player.drive(dt,Vector3.ZERO,0.)
		thrower.tick(dt)
		return
	if player.action in ["chimney","return"]:
		var axis:=float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S))
		player.climb_input=axis if player.action=="chimney" else -axis
		player.drive(dt,Vector3.ZERO,0.)
		if not plants.branch.visible or plants.branch.get_growth_ratio()<.85:player.release_vine()
		return
	var move:=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	var turn:=float(Input.is_key_pressed(KEY_Q))-float(Input.is_key_pressed(KEY_R))
	var i:=game.active_stand()
	if absf(turn)>.01 and (i<0 or game.selected!=5 or canal.stands[i].paper==""):cam.turn(turn*dt*2.28,0.)
	if move.length_squared()>.03 and cam.cue_time>.22:
		cam.cancel()
	var want_crouch:=Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C)
	var pace:=Chloe.RUN if (Input.is_key_pressed(KEY_SHIFT) and not want_crouch) else Chloe.WALK
	player.drive(dt,cam.walk_vector(move),pace,want_crouch)
	if thrower.returning:thrower.follow_through(dt)

func _perform(id: String):
	if id=="fire" and thrower.active:
		thrower.request_fire()
		return
	if board.journal or desk.active or thrower.active:return
	if player.action!="" and id in ["E","Space"]:
		player.release_vine()
		return
	if player.action!="" or mode!=Mode.PLAY_CHLOE:return
	if id.begins_with("tool"):
		cam.aim=false
		game.select(id.right(1).to_int())
		return
	match id:
		"E":
			game.refresh()
			var key:String=game.focus.get("id","")
			if key in Desk.FOLDS:
				desk.open(key)
				return
			if game.interact():
				match key:
					"frog":open_page(1,true)
					"hearth":board.note("火纸  +1",.95)
					"blueprint":open_page(2,true)
					"harvest":open_page(3,true)
		"T":game.shade()
		"F":
			if game.selected==4 and game.has("swallow"):thrower.begin()
			else:
				var knew_leaf:=game.has("harvest")
				game.jump_or_tool(_leap_dir(),false)
				if not knew_leaf and game.has("harvest"):open_page(3,true)
		"Space":game.jump_or_tool(_leap_dir(),true)
		"Q","R":
			if game.selected==5 and game.active_stand()>=0:game.stand("turn",1 if id=="R" else -1)

func _leap_dir()->Vector3:
	var move:=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	return cam.walk_vector(move) if move.length()>.1 else cam.forward()

func _unhandled_input(event: InputEvent):
	if not cam or not board or qa:return
	if thrower.active:
		thrower.control(event)
		return
	if board.journal:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_ESCAPE,KEY_TAB,KEY_B,KEY_H:_toggle_journal()
				KEY_Q,KEY_LEFT:board.switch_page(board.page_idx-1)
				KEY_E,KEY_RIGHT:board.switch_page(board.page_idx+1)
				KEY_K:
					if not desk.active:_files("save")
				KEY_L:
					if not desk.active:_files("load")
		return
	if desk.active:return
	if event is InputEventKey:
		var key: int=event.keycode
		if not event.pressed:
			if key==KEY_F and cam.aim:
				cam.aim=false
				if not board.journal and game.selected==2:inputs.append("F")
			return
		if event.echo:return
		if key in [KEY_ESCAPE,KEY_H,KEY_TAB,KEY_B]:
			if board.journal:_toggle_journal()
			elif key==KEY_ESCAPE:
				if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
				elif cam.cue_length>0:cam.cancel()
				else:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			else:_toggle_journal()
			return
		if board.journal:return
		if key>=KEY_F1 and key<=KEY_F9:
			_begin(key-KEY_F1+1,false)
			return
		match key:
			KEY_F10:board.quiet=not board.quiet
			KEY_F11:_switch((mode+1)%3)
			KEY_M:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
			KEY_G:_on_command("guide")
			KEY_K:_files("save")
			KEY_L:_files("load")
			KEY_HOME:
				if mode==Mode.FREE_ORBIT:cam.free_at(Vector3(0,6.,-32.),74.)
				else:cam.center()
			KEY_ENTER:
				if mode==Mode.DIRECTOR:_on_command("auto")
		if mode==Mode.DIRECTOR and key>=KEY_1 and key<=KEY_9:
			_begin(key-KEY_1+1,false)
		if mode!=Mode.PLAY_CHLOE or board.ended:return
		if key>=KEY_1 and key<=KEY_5:inputs.append("tool"+str(key-KEY_1+1))
		match key:
			KEY_E:inputs.append("E")
			KEY_T:inputs.append("T")
			KEY_SPACE:inputs.append("Space")
			KEY_Q:inputs.append("Q")
			KEY_R:inputs.append("R")
			KEY_F:
				cam.cancel()
				if game.selected==2 and game.has("gf"):cam.aim=true
				else:inputs.append("F")
	elif not board.journal and event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				# A fast F and click can both arrive before the next physics tick.
				if event.pressed and "F" in inputs:inputs.append("fire")
			MOUSE_BUTTON_RIGHT:cam.orbiting=event.pressed
			MOUSE_BUTTON_MIDDLE:cam.panning=event.pressed
			MOUSE_BUTTON_WHEEL_UP:cam.zoom(-1.)
			MOUSE_BUTTON_WHEEL_DOWN:cam.zoom(1.)
	elif not board.journal and event is InputEventMouseMotion:
		cam.mouse(event.relative)

func stop_playback():
	for kind in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for source in find_children("*",kind,true,false):
			source.stop()
			source.stream=null

func _notification(what: int):
	if what==NOTIFICATION_WM_CLOSE_REQUEST:stop_playback()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and cam:
		if thrower and thrower.active:thrower.cancel()
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		cam.orbiting=false
		cam.aim=false

func _camera_audit():
	if not cam:return
	var p:=player.global_position+Vector3.UP*1.27
	var eye:=cam.lens.global_position
	if cam.cue_length<=0. and player.action=="" and eye.distance_to(p)>.7:
		camera_checks+=1
		var h:=C.cast(p,eye,get_world_3d(),19)
		if not h.is_empty() and h.position.distance_to(p)>.15:
			occlusion_count+=1
			current_sequence+=1
			worst_sequence=maxi(worst_sequence,current_sequence)
			if last_audit!=str(h.collider.name):
				print("SIGHT ",journey.beat," ",p," ",eye," ",h.collider.name)
				last_audit=h.collider.name
		else:
			current_sequence=0
		closest_lens=minf(closest_lens,cam.view_distance)
	var key:="%02d_%s" % [journey.beat,game.goal_key]
	if cam.cue_time>.28 and cam.cue_id!="":
		key+="_"+cam.cue_id
		if cam.cue_id=="lantern" and cam.cue_time>1.6:key+="_rise"
	elif player.action!="" and player.leg_time>.15:
		key+="_"+player.action
	elif player.action=="" and journey.walker.active:
		key+="_"+str(int(round(player.position.y/1.55)))
	if not key in audit_marks and not recording:
		audit_marks.append(key)
		_record(key)

func _record(tag: String):
	recording=true
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	img.resize(320,192,Image.INTERPOLATE_BILINEAR)
	path_views.append(img)
	path_labels.append(tag)
	captures+=1
	recording=false

func _end_recording(ok: bool):
	await get_tree().process_frame
	if not headless:
		await RenderingServer.frame_post_draw
		for k in ceili(path_views.size()/12.):
			var out:=Image.create(1280,576,false,path_views[0].get_format())
			for i in mini(12,path_views.size()-12*k):
				out.blit_rect(path_views[k*12+i],Rect2i(0,0,320,192),Vector2i(320*(i%4),192*floori(i/4.)))
			out.save_png("res://verification/route_%d.png"%k)
		var manifest:=FileAccess.open("res://verification/camera_audit.txt",FileAccess.WRITE)
		manifest.store_string("\n".join(path_labels))
		manifest.close()
	get_tree().quit(0 if ok else 1)
