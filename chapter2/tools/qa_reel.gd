extends "res://tools/qa_controls.gd"
# This capture harness uses the game input handlers. Cuts skip walking between scenes.
var rolling=false
var reel:FileAccess
var frames:=0
func record_frame():
	if rolling and Engine.get_physics_frames()%2==0:
		var img=root.get_texture().get_image()
		reel.store_buffer(img.save_jpg_to_buffer(.974))
		frames+=1
func cut(pos,yaw,pitch):
	rolling=false
	print("CUT ",frames," ",p.position," ",g.goal_key)
	g.speech_left=0.
	g.help_time=0.
	await at(pos,yaw,pitch)
	await wait(10)
	rolling=true
func run():
	if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().is_empty():
		quit(1)
		return
	reel=FileAccess.open(OS.get_cmdline_user_args()[-1],FileAccess.WRITE)
	if not reel:
		quit(1)
		return
	h=load("res://scenes/FullTown.tscn").instantiate()
	root.add_child(h)
	g=h.game
	g.qa=true
	g.simulation=true
	p=h.player
	b=h.desk.station
	await wait(23)
	RenderingServer.frame_post_draw.connect(record_frame)
	g.preset(3)
	await cut(R.BY_FIRE,1.48,-.21)
	await tap(KEY_E)
	await wait(65)
	for i in 47:
		h.cam.yaw=lerpf(1.48,1.19,smoothstep(0.,46.,i))
		await wait(1)
	await cut(R.BY_BOOK,0.,-.16)
	await wait(36)
	await tap(KEY_E)
	await wait(148)
	await tap(KEY_TAB)
	await wait(26)
	await cut(R.BY_DESK,0.,-.16)
	await tap(KEY_E)
	await wait(52)
	for i in 3:
		await drag_one()
		await wait(16)
	await tap(KEY_SPACE)
	await wait(84)
	print("FOLDS ",g.has("green")," ",g.has("gf")," ",g.has("bf"))
	await cut(L.MAT,atan2(1.,.455),-.105)
	await wait(15)
	await tap(KEY_SPACE)
	await wait(93)
	await cut(R.WINDOW,1.39,-.205)
	await wait(7)
	key(KEY_W)
	await wait(151)
	key(KEY_W,false)
	await wait(16)
	await cut(Vector3(6.62,7.65,-36.10),0.,.37)
	key(KEY_F)
	await wait(38)
	key(KEY_F,false)
	for i in 75:
		h.cam.pitch=lerpf(.37,-.56,smoothstep(18.,69.,i))
		await wait(1)
	await wait(34)
	print("FORK ",p.grounded," ",p.position)
	rolling=false
	g.preset(4)
	await cut(L.FORK,-1.53,.14)
	await wait(17)
	await tap(KEY_E)
	key(KEY_W)
	await wait(86)
	key(KEY_W,false)
	await wait(18)
	key(KEY_W)
	await wait(121)
	key(KEY_W,false)
	await cut(L.CINDER+Vector3.UP*.04,.58,-.24)
	await wait(67)
	await tap(KEY_E)
	await wait(30)
	rolling=false
	await at(R.ART)
	await tap(KEY_E)
	await wait(37)
	await tap(KEY_TAB)
	await wait(15)
	await tap(KEY_E)
	await wait(29)
	if b.is_open:
		b.qa_run_guide("plane")
		b.qa_trigger_awaken()
	await wait(82)
	print("THROW ",g.has("swallow")," ",g.selected)
	await cut(Vector3(-.93,10.81,-38.52),-2.72,-.12)
	await wait(12)
	await tap(KEY_F)
	await wait(41)
	mouse(Vector2(700,500),true)
	await wait(2)
	mouse(Vector2(700,500),false)
	await wait(136)
	print("HIT ",h.plants.knots.Flight2.is_burned)
	await cut(Vector3(-.72,10.83,-38.13),1.81,.005)
	await wait(32)
	await tap(KEY_E)
	await wait(98)
	print("LAMP ",h.plants.wall.is_open)
	await tap(KEY_E)
	await wait(72)
	rolling=false
	RenderingServer.frame_post_draw.disconnect(record_frame)
	reel.close()
	print("END ",frames," ",h.plants.wall.is_open)
	h.stop_playback()
	await create_timer(.2,true,false,true).timeout
	h.queue_free()
	await wait(10)
	quit()
