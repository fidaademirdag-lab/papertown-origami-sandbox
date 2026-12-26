extends SceneTree
const L=preload("res://scripts/landmarks.gd")
const R=preload("res://scripts/itinerary.gd")
var h
var g
var p
var b
func _initialize():call_deferred("run")
func wait(n):
	for i in n:await physics_frame
func snap(id):
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	print("SNAP ",id," ",img.get_size()," ",img.save_png("res://verification/"+id+".png"))
func at(pt,yaw:float,pitch:float):
	p.place(pt,yaw+PI)
	h.cam.cancel()
	h.cam.yaw=yaw
	h.cam.pitch=pitch
	h.cam.just_started=true
	g.speech_left=0.
	await wait(14)
	g.refresh()
func fold(guide:String):
	print("FOLD ",guide," ",b.is_open," idx ",b.guide)
	if not b.is_open:return
	print("DONE ",b.qa_run_guide(guide)," ",b.sheet.folds.size())
	b.qa_trigger_awaken()
	await wait(82)
	if b.is_open:b.close_without_craft()
func run():
	h=load("res://scenes/FullTown.tscn").instantiate()
	root.add_child(h)
	g=h.game
	g.simulation=true
	p=h.player
	b=h.desk.station
	await wait(22)
	g.preset(3)
	g.help_time=0.
	await at(R.BY_BOOK,0.,-.18)
	await snap("01_desk")
	h._perform("E")
	await wait(61)
	await snap("02_frog_book")
	if h.board.journal:h._toggle_journal()
	await at(R.BY_FIRE,1.48,-.21)
	await snap("03_hearth")
	h._perform("E")
	await at(Vector3(12.1,7.67,-39.55),0.,-.15)
	h._perform("E")
	await wait(34)
	await snap("04_table")
	await fold("green_frog")
	h._perform("E")
	await wait(32)
	await snap("05_ink")
	await fold("frog")
	print("FROGS ",g.has("gf"),g.has("bf"))
	await at(Vector3(8.93,10.65,-38.53),1.4,-.23)
	await snap("06_cross")
	await at(Vector3(6.05,10.86,-38.98),1.39,-.17)
	await snap("06_bridge")
	g.preset(4)
	g.help_time=0.
	await at(R.ART,0.,-.2)
	h._perform("E")
	await wait(58)
	await snap("07_fire_book")
	if h.board.journal:h._toggle_journal()
	await at(L.CINDER+Vector3.UP*.04,.58,-.24)
	await snap("08_chimney")
	await at(R.ART,0.,-.2)
	h._perform("E")
	await wait(34)
	await snap("09_fire_table")
	await fold("plane")
	await at(Vector3(-.93,10.81,-38.52),-2.72,-.12)
	g.selected=4
	h._perform("F")
	await wait(22)
	await snap("10_aim")
	h.thrower.request_fire()
	await wait(16)
	await snap("11_release")
	await wait(116)
	print("HIT ",h.plants.knots.Flight2.is_burned)
	await at(Vector3(-.72,10.83,-38.13),1.81,.005)
	await snap("12_off")
	h._perform("E")
	await wait(54)
	await snap("13_on")
	print("WALL ",h.plants.wall.is_open)
	h._perform("E")
	await wait(22)
	print("WALL ",h.plants.wall.is_open)
	g.preset(2)
	await at(Vector3(-.46,7.65,-37.56),-.51,-.17)
	await snap("14_carry")
	h._perform("E")
	await wait(34)
	await snap("15_cradle")
	await fold("lantern")
	print("LANTERN ",g.has("launched"))
	await wait(135)
	h.stop_playback()
	await create_timer(.2,true,false,true).timeout
	h.queue_free()
	await wait(5)
	quit()
