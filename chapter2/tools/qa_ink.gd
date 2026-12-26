extends SceneTree
const L=preload("res://scripts/landmarks.gd")
var main
var g
var fog
var failures=[]
var count=0
func _initialize():
	call_deferred("audit")
func frames(n):
	for _i in n:await physics_frame
func check(condition,test):
	count+=1
	if not condition:failures.append(test)
	print("INK ",count," ",("PASS " if condition else "FAIL "),test)
func press(code):
	for v in [true,false]:
		var evt=InputEventKey.new()
		evt.keycode=code
		evt.physical_keycode=code
		evt.pressed=v
		Input.parse_input_event(evt)
		await frames(2)
func snap(tag):
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	var path="res://verification/"+tag+".png"
	print("SHOT ",tag," ",img.save_png(path)," at ",main.cam.lens.global_position)
func view_from(eye,focus,fov,tag):
	main.cam.held=true
	main.cam.pose(eye,focus,fov)
	await frames(4)
	await snap(tag)
	main.cam.held=false
func look(pt,direction):
	main.player.place(pt,direction.x+PI)
	main.cam.cancel()
	main.cam.yaw=direction.x
	main.cam.pitch=direction.y
	main.cam.just_started=true
	await frames(14)
func audit():
	main=load("res://scenes/FullTown.tscn").instantiate()
	root.add_child(main)
	g=main.game
	g.qa=true
	g.simulation=true
	fog=main.plants.fog
	await frames(26)
	check(not main.guidance and g.speech.is_empty() and g.shade_action()=="合上灯罩","no forced hints on arrival")
	await snap("arrival")
	await press(KEY_T)
	check(not main.player.shade_open and g.speech.is_empty() and g.shade_action()=="打开灯罩","T close, no caption")
	await snap("closed")
	await press(KEY_T)
	await press(KEY_E)
	await press(KEY_F)
	await press(KEY_1)
	check(main.player.shade_open and g.speech.is_empty() and not main.guidance,"no answer on empty E, F, select")
	await press(KEY_G)
	check(main.guidance and main.board.status_left<=0 and g.speech.is_empty(),"G requests visual guide only")
	await press(KEY_G)
	await look(Vector3(4.65,7.63,-31.05),Vector2(.416,.665))
	await snap("looking_up")
	await view_from(Vector3(6.3,9.2,-27.05),Vector3(1.1,15.4,-38.35),75.,"street")
	await view_from(Vector3(9.4,14.31,-53.1),Vector3(2.6,17.63,-38.5),71.,"hill")
	await view_from(Vector3(12.6,21.32,-16.7),Vector3(3.2,16.72,-38.5),61.,"vista")
	check(fog.cleared_count==0 and fog.volume.visible and not g.has("home"),"hand lamp cannot clear mist or open cottage")
	if "--quick" in OS.get_cmdline_user_args():
		await stop()
		return
	await look(Vector3(4.65,7.63,-31.05),Vector2(.416,.665))
	await press(KEY_TAB)
	await press(KEY_E)
	await frames(16)
	check(main.board.journal and not main.board.manuals[1],"uncollected page")
	await snap("sealed")
	await press(KEY_TAB)
	await look(Vector3(-.74,7.63,-37.81),Vector2(.81,-.1))
	check(g.focus.get("id","")=="launch" and g.focus.get("label","")=="折纸","local verb only")
	check(not g.plants.low_leaf.visible and not g.act("leaf"),"no floating clue before launch")
	await snap("socket")
	await press(KEY_E)
	await frames(40)
	var b=main.desk.station
	check(b.is_open and b.qa_run_guide("lantern"),"lantern recipe")
	b.qa_trigger_awaken()
	await frames(92)
	for j in 170:
		if g.has("launched"):break
		await frames(1)
	check(g.has("launched") and g.shade_action()=="","T removed when lantern launches")
	await frames(75)
	check(not g.plants.low_leaf.visible and not g.act("leaf"),"no pickup while lifting")
	await snap("lifting")
	await frames(84)
	await snap("midway")
	await frames(180)
	check(fog.cleared_count==6 and g.has("shaft") and not fog.volume.visible,"six probes clear, no fog remains")
	await frames(368)
	check(g.plants.low_leaf.visible,"only clear air reveals the leaf")
	await look(Vector3(4.65,7.63,-31.05),Vector2(.416,.665))
	check(g.has("home") and g.speech.is_empty(),"latch with no caption")
	await snap("revealed")
	await view_from(Vector3(6.3,9.2,-27.05),Vector3(1.1,15.4,-38.35),75.,"clear")
	var finished=g.snapshot()
	g.preset(2)
	check(fog.volume.visible and fog.cleared_count==0,"restart restores volume")
	g.restore(finished)
	check(not fog.volume.visible and g.shade_action().is_empty(),"cleared save remains clear")
	var old=g.parse_save("user://courtyard_checkpoint.json")
	if not old.is_empty():
		check(g.restore(old) and g.has("shaft")==old.tower_shaft_cleared and fog.volume.visible!=old.tower_shaft_cleared,"existing courtyard save loads")
	await stop()
func stop():
	print("INK RESULT ",count," failures ",failures)
	main.stop_playback()
	main.queue_free()
	await frames(8)
	quit(0 if failures.is_empty() else 1)
