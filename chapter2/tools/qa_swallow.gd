extends "res://tools/qa_controls.gd"

var movie:FileAccess
var recording:=false
var samples:=0
var lens:Camera3D
const HERE=Vector2(650,370)

func capture():
	if not recording or not movie:return
	if samples%2==0:
		movie.store_buffer(root.get_texture().get_image().save_jpg_to_buffer(.965))
	samples+=1

func frame(tag):
	if not tag.is_empty():
		root.get_texture().get_image().save_png("res://verification/swallow_"+tag+".png")

func aim(pos:Vector3,y:float,tilt:float):
	await at(pos,y,tilt)
	await tap(KEY_4)
	await tap(KEY_F)
	await wait(28)
	await RenderingServer.frame_post_draw

func track_shot(label:String,tag:String,hold:bool=false):
	var from:Transform3D=lens.global_transform
	var initial_fov:float=lens.fov
	var last_pose:=from
	var last_fov:=initial_fov
	var delta_pos:=0.
	var delta_angle:=0.
	var delta_fov:=0.
	var shake:=0.
	var clipped:=0
	var wrist_span:=0.
	var started:=false
	var hit_frame:=-1
	var burn_frame:=-1
	var return_frame:=-1
	var count:=0
	var landing:Vector3=h.thrower.preview.end
	var expected=h.thrower.preview.target
	print("PATH ",label," ",expected," ",h.thrower.preview.part," ",h.thrower.preview.range)
	check(expected==tag,label+" target")
	mouse(HERE,true)
	if not hold:mouse(HERE,false)
	for i in 210:
		await RenderingServer.frame_post_draw
		if not started and is_instance_valid(h.plants.lit_shot):
			started=true
			check(i<=1,label+" press latency <= 1 frame",i)
			check(landing.distance_to(h.plants.lit_shot.p2)<.015,label+" uses preview endpoint")
		if not started:continue
		var live=is_instance_valid(h.plants.lit_shot)
		if i<21:
			var sk:Skeleton3D=p.actor.active_rig()
			var w:Transform3D=p.hands.rig_global_on(sk,"DEF-Wrist.R")
			var index:Transform3D=p.hands.rig_global_on(sk,"DEF-Finger_Index1.R")
			wrist_span=maxf(wrist_span,w.origin.distance_to(index.origin))
		if live:
			if not lens.is_position_in_frustum(h.plants.lit_shot.global_position):clipped+=1
			count+=1
		elif hit_frame<0:hit_frame=i
		if tag!="" and h.plants.knots[tag].is_burned and burn_frame<0:burn_frame=i
		var cur:=lens.global_transform
		var dist:=cur.origin.distance_to(from.origin)
		var turn:float=from.basis.z.angle_to(cur.basis.z)
		var fov:float=absf(lens.fov-initial_fov)
		if live or (tag!="" and burn_frame<0) or (hit_frame>=0 and i-hit_frame<26):
			shake=maxf(shake,maxf(dist,maxf(turn,fov)))
		if return_frame<0 and (dist>.0005 or turn>.0005 or fov>.001):return_frame=i
		delta_pos=maxf(delta_pos,cur.origin.distance_to(last_pose.origin))
		delta_angle=maxf(delta_angle,rad_to_deg(last_pose.basis.z.angle_to(cur.basis.z)))
		delta_fov=maxf(delta_fov,absf(lens.fov-last_fov))
		last_pose=cur
		last_fov=lens.fov
		if i==11 or i==57 and tag=="":frame(label+"_flight"+str(i))
		if hit_frame>=0 and i==hit_frame+15:frame(label+"_hit")
		if return_frame>=0 and i==return_frame+15 and label=="tower":frame(label+"_back")
		if started and not h.thrower.returning and hit_frame>=0:
			await wait(24)
			break
	if hold:mouse(HERE,false)
	check(started and hit_frame>0 and count>=19,label+" flight shown",count)
	check(shake<.0001,label+" fixed throughout flight and ignition",shake)
	check(clipped==0,label+" projectile stays in frame",clipped)
	check(wrist_span<.16,label+" wrist and palm stay together",wrist_span)
	check(return_frame>maxi(burn_frame,hit_frame+25),label+" return after impact",[hit_frame,burn_frame,return_frame])
	check(tag=="" or burn_frame>hit_frame,label+" ignition complete")
	check(delta_pos<.20 and delta_angle<3.5 and delta_fov<2.,label+" smooth return",[delta_pos,delta_angle,delta_fov])
	check(not h.thrower.active and not h.thrower.returning and not is_instance_valid(h.plants.lit_shot),label+" no repeat")
	h.cam.center()

func run():
	h=load("res://scenes/FullTown.tscn").instantiate()
	root.add_child(h)
	g=h.game
	g.qa=true
	g.simulation=true
	p=h.player
	b=h.desk.station
	lens=h.cam.lens
	await wait(20)
	g.preset(4)
	g.act("blueprint")
	check(g.fire_sheets==1,"tower bookmark carries a hearth sheet")
	g.act("fold_fire")
	var pos:=Vector3(-.93,10.81,-38.52)
	await at(pos,-2.72,-.12)
	g.help_time=0.
	h.open_page(2,false)
	await wait(48)
	await RenderingServer.frame_post_draw
	frame("book")
	await tap(KEY_TAB)
	await wait(10)
	var args=OS.get_cmdline_user_args()
	if "--clip" in args:
		movie=FileAccess.open(args[-1],FileAccess.WRITE)
		RenderingServer.frame_post_draw.connect(capture)
	await tap(KEY_4)
	recording=true
	await wait(28)
	await tap(KEY_F)
	await wait(30)
	await RenderingServer.frame_post_draw
	frame("aim")
	await wait(48)
	await track_shot("tower","Flight2",true)
	recording=false
	if movie:
		RenderingServer.frame_post_draw.disconnect(capture)
		movie.close()
		print("CAPTURE ",samples)
	await aim(Vector3(4.69,14.04,-37.72),.104,-.27)
	await track_shot("gallery","Flight3")
	await aim(R.NW,-2.322,.407)
	await track_shot("bell","BellBack")
	var street:=Vector3(.12,7.65,-29.20)
	await aim(street,-PI*.5,.38)
	check(h.thrower.preview.range>10.45,"full original reach",h.thrower.preview.range)
	await track_shot("long","")
	await aim(street,-PI*.5,.38)
	mouse(HERE,true)
	mouse(HERE,false)
	await wait(10)
	var initial_yaw:float=h.cam.yaw
	mouse(HERE,true,MOUSE_BUTTON_RIGHT)
	move(HERE,HERE+Vector2(24,0))
	mouse(HERE,false,MOUSE_BUTTON_RIGHT)
	key(KEY_W)
	var start=p.position
	await wait(13)
	key(KEY_W,false)
	check(is_instance_valid(h.plants.lit_shot) and absf(h.cam.yaw-initial_yaw)>.05 and p.position.distance_to(start)>.15,"manual look and movement during flight")
	await wait(110)
	await tap(KEY_F)
	await wait(15)
	await tap(KEY_ESCAPE)
	await wait(39)
	check(not h.thrower.active and not h.thrower.returning and not is_instance_valid(h.plants.lit_shot),"escape cancels and settles")
	key(KEY_F)
	# key() is buffered by Input, mouse() goes straight to the viewport.
	Input.flush_buffered_events()
	mouse(HERE,true)
	mouse(HERE,false)
	key(KEY_F,false)
	await wait(3)
	check(is_instance_valid(h.plants.lit_shot),"F and click together",[h.thrower.active,h.thrower.preview.get("part")])
	await wait(143)
	print("SWALLOW TOTAL ",n," FAIL ",failures)
	h.stop_playback()
	h.queue_free()
	await wait(10)
	quit(int(not failures.is_empty()))
