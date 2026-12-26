extends Node
## All outputs are images read back from the Godot Forward+ viewport.
const L=preload("res://scripts/landmarks.gd")
const R=preload("res://scripts/itinerary.gd")
const NAMES:=[
	"01_gate_watchman_and_fountain_occlusion",
	"02_midstreet_twintowers_and_lantern_vine",
	"03_cottage_frog_jump_and_alley_traverse",
	"04_belfry_circular_rail_and_dawn_bell",
	"05_school_classroom_corner_dog_and_shoeprints",
	"06_canal_broken_bridge_lotus_shadow_vine"]
const SHOTS:=[
	[Vector3(-.45,7.25,1.64),Vector3(.15,9.95,-18.5),58.],
	[Vector3(-1.18,8.68,-26.72),Vector3(4.1,14.65,-38.20),77.],
	[Vector3(6.27,12.57,-34.51),Vector3(6.21,11.28,-38.95),46.],
	[Vector3(-.54,23.01,-35.73),Vector3(1.42,22.08,-38.52),71.],
	[Vector3(-7.48,12.25,-58.54),Vector3(-6.68,11.94,-60.72),59.],
	[Vector3(-3.24,20.49,-83.04),Vector3(6.56,15.77,-88.22),57.]]
var main
var rig
var hero
var game
var plants
var only:=""
var preview:=false
var count:=0
var insert: CanvasLayer
var skip:=false
var overlays:=[]

func run(host):
	main=host
	game=main.game
	rig=main.cam
	hero=game.player
	plants=game.plants
	only=OS.get_environment("CH2_ONLY_SHOTS")
	preview=OS.get_environment("CH2_DRAFT")=="1"
	WindowSet()
	rig.held=true
	if main.hud:main.hud.visible=false
	await ticks(4)
	for i in 6:
		if only!="" and not str(i+1) in only:continue
		await scene(i)
	await ticks(3)
	print("CH2_VIEWPORT_CAPTURED ",count)
	get_tree().quit(0)

func WindowSet():
	var w:=get_window()
	w.size=Vector2i(1600,960)
	w.content_scale_size=Vector2i(1600,960)
	w.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	w.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND

func ticks(n: int):
	for k in n:await get_tree().physics_frame

func frame_image() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func take(id: String, final:=true):
	await ticks(3)
	var image:=await frame_image()
	var folder:="screenshots" if final and not preview else "verification"
	var path:="res://"+folder+"/"+id+".png"
	print("GODOT_VIEW ",id," ",image.get_size()," | ",hero.position," | ",hero.clip," | ",plants.ratio("Vine_CrossAlley")," ",plants.ratio("Vine_CanalBridge"))
	if image.get_size()!=Vector2i(1600,960) or image.save_png(path)!=OK:
		push_error("Invalid viewport capture "+id)
		get_tree().quit(1)
		return
	var small:=image.duplicate() as Image
	small.resize(800,480,Image.INTERPOLATE_LANCZOS)
	small.save_png("res://verification/look_"+id.left(2)+".png")
	if final:count+=1

func set_pose(i: int):
	var data=SHOTS[i]
	rig.pose(data[0],data[1],data[2])

func scene(i: int):
	game.preset([2,2,4,5,7,9][i])
	game.directing=true
	game.simulation=true
	set_pose(i)
	match i:
		0:
			hero.place(Vector3(-1.85,5.125,-3.91),PI-.17)
			await ticks(18)
		1:
			hero.place(Vector3(-.96,7.625,-32.15),PI-.22)
			await ticks(41)
		2:
			hero.place(L.FORK+Vector3.UP*.025,PI*1.5)
			await ticks(8)
			game.act("branch")
			await ticks(54)
		3:
			plants.restore_burned("Flight3")
			plants.restore_burned("BellBack")
			hero.place(Vector3(3.13,20.84,-38.03),-1.66)
			await ticks(4)
			game.interact()
			await ticks(105)
		4:
			game.town.open("front",true,true)
			game.flag("front")
			game.flag("inside")
			game.entered=true
			game.school.invite()
			hero.place(Vector3(-7.10,11.26,-60.92),.87)
			await ticks(9)
			game.interact()
			main.dawn=1.
			await ticks(103)
		5:
			main.dawn=1.
			hero.place(Vector3(4.49,15.28,-85.36),PI-.48)
			var k:=0
			while plants.ratio("Vine_CanalBridge")<.998 and k<345:
				k+=1
				await ticks(1)
			hero.place(Vector3(5.26,15.44,-87.96),PI-.04)
			await ticks(13)
	await take(NAMES[i])
