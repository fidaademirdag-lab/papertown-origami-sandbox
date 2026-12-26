extends RefCounted
var play
var tick=0
var started=false
var passed=true
var testing=false
var shots=""
func attach(scene):
	play=scene
	shots=OS.get_environment("DEMO_SHOTS")
func frame():
	tick+=1
	if tick==2:
		run()
	if tick>7350:
		print("QA_TIMEOUT")
		play.get_tree().quit(2)
func wait(n):
	for i in n:await play.get_tree().physics_frame
func check(condition,word):
	if not condition:passed=false
	print(("OK " if condition else "FAILED "),word," | ",play.hero.position,"  ",play.carried)
func take(k):
	play.press(k)
func shot(tag):
	if shots=="" or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var im=play.get_viewport().get_texture().get_image()
	im.save_png(shots.path_join(str(3+play.variant if play.variant else play.chapter)+"_"+tag+".png"))
func walk(x,z=0.,n=550):
	var last=100.
	for j in n:
		var dp=Vector3(x,0,z)-play.hero.position
		dp.y=0
		if dp.length()<.12:break
		if play.won:break
		play.walk_test=dp.normalized()
		if j%75==73:
			if dp.length()>last-.03:break
			last=dp.length()
		await wait(1)
	play.walk_test=Vector3.ZERO
	await wait(17)
func run():
	await wait(38)
	var notes=play.ui.get_child(0)
	for label in notes.get_children():
		if label is Label:check(label.position.x+label.get_combined_minimum_size().x+6.<notes.size.x,"HUD fit")

	await shot("start")
	play.press(KEY_TAB)
	await shot("book")
	check(play.shade.visible and play.get_tree().paused,"open notebook")
	play.press(KEY_TAB)
	check(not play.shade.visible and not play.get_tree().paused,"close notebook")
	var sliders=play.tools_body.get_children().filter(func(it):return it is HSlider)
	sliders[0].value=.082
	check(absf(play.mat_cream_wall.get_shader_parameter("bump_strength")-.082)<.001,"slider linked to paper")
	sliders[0].value=play.paper_raise
	take(KEY_V)
	play.fold_button.pressed.emit()
	check(not play.tools_body.visible,"collapse panel")
	play.views[1].pressed.emit()
	await wait(56)
	await shot("follow")
	play.view(2)
	await wait(56)
	await shot("detail")
	play.view(1 if play.variant else 0)
	await wait(67)
	match play.chapter:
		1:await one()
		2:await two()
		3:await three()
	check(play.won,"FINISH")
	await wait(7)
	await shot("end")
	print("QA_CLEAR" if passed else "QA_FAIL")
	play.get_tree().quit(0 if passed else 2)
func make(n,tag="",cancel=false):
	var pose=play.camera.global_transform
	var before=play.carried
	take(KEY_E if play.world_action().size()>0 and play.world_action()[0]=="desk" else KEY_R)
	check(play.folding and play.get_tree().paused,"stone opens")
	if not play.folding:return
	for i in 6:
		if play.table_ui.picks[play.table_ui.choice]==n:break
		take(KEY_RIGHT)
	await wait(22)
	check(play.camera.global_transform.is_equal_approx(pose),"exact camera held")
	if tag!="":await shot(tag)
	if cancel:
		take(KEY_ESCAPE)
		check(not play.folding and play.carried==before and play.camera.global_transform.is_equal_approx(pose),"cancel keeps inventory and camera")
		return
	take(KEY_E)
	await wait(45)
	check(not play.folding and play.carried==n and not play.get_tree().paused,"one press produces "+str(n))
func one():
	await make(2,"fire",true)
	take(KEY_2)
	check(play.carried==1 and play.green,"cannot swap lit lamp for wood")
	await make(2)
	check(not play.sky,"no automatic launch")
	take(KEY_E)
	check(play.sky and play.carried==0,"E launch")
	await wait(426)
	check(play.fire_mode==0 and not play.sky and not play.latched,"wrong launch spent")
	await walk(-9.88,.33)
	take(KEY_E)
	check(play.fire_mode==1 and play.carried==9,"unfolded fire in hand")
	play.walk_test=Vector3.BACK
	await wait(131)
	play.walk_test=Vector3.ZERO
	check(play.hero.position.distance_to(play.checkpoint)<.28 and play.carried==9,"5 m fall recovery")
	await walk(-7.63,.04)
	await make(1)
	await walk(-9.48,.45)
	take(KEY_G)
	check(play.placed.visible and play.carried==0,"G drops lamp")
	await shot("pickup")
	await walk(-7.63,.04)
	take(KEY_2)
	check(play.carried==7,"wood stock for night")
	await make(6,"boat")
	await make(4,"wood")
	await make(3)
	take(KEY_2)
	check(play.carried==3 and not play.green,"folded model only in hand")
	await walk(4.69)
	var base_y=play.hero.position.y
	var apex=0.
	play.walk_test=Vector3.RIGHT
	take(KEY_SPACE)
	for frame_id in 88:
		await wait(1)
		apex=maxf(apex,play.hero.position.y-base_y)
	play.walk_test=Vector3.ZERO
	print("QA_FROG_APEX ",apex)
	check(apex>3.48 and apex<3.72 and play.hero.position.x<7. and not play.won and not play.latched,"direct high jump blocked")
	await walk(-9.53,.43)
	take(KEY_E)
	check(play.carried==3 and play.placed.visible,"cannot retrieve fire over frog")
	await walk(-8.31,.66)
	take(KEY_G)
	await walk(-9.53,.43)
	take(KEY_G)
	check(play.carried==1 and play.ground.size()==1,"recover lamp only after putting frog on floor")
	await walk(-6.32)
	await wait(60)
	check(play.vines[0].current_length<4.,"light shortens near strand")
	take(KEY_T)
	await wait(100)
	check(play.vines[0].current_length>4.66,"bridge restored")
	await walk(0)
	check(absf(play.hero.position.x)<.25,"center stone")
	await walk(1.51,.0)
	take(KEY_T)
	await wait(45)
	check(play.fear[1]>.3 and play.vines[1].current_length>4.43,"root bends but stays anchored")
	play.view(2)
	play.zoom=.65
	play.pitch=.49
	await wait(53)
	await shot("root")
	take(KEY_T)
	await wait(43)
	check(play.fear[1]<.03,"root unfolds")
	await shot("restored")
	await walk(0)
	play.view(0)
	await wait(67)
	await make(2,"sky")
	await shot("release")
	take(KEY_E)
	await wait(117)
	await shot("light")
	await wait(225)
	check(play.latched,"latch")
	await shot("path")
	take(KEY_BACKSPACE)
	await wait(14)
	check(play.latched and play.hero.position.distance_to(play.checkpoint)<.31,"recover keeps stair")
	await walk(8.7)
func frog():
	play.walk_test=Vector3.RIGHT
	take(KEY_SPACE)
	await wait(68)
	play.walk_test=Vector3.ZERO
	await wait(24)
func climb():
	take(KEY_E)
	play.walk_test=Vector3.RIGHT
	var attempts=0
	await wait(4)
	while not play.hero.action.is_empty() and attempts<390:
		attempts+=1
		await wait(1)
	play.walk_test=Vector3.ZERO
	await wait(24)
func operate(direction,frames,until_dark=false):
	play.walk_test=direction
	for i in frames:
		await wait(1)
		if until_dark and play.darkness:break
	play.walk_test=Vector3.ZERO
	await wait(4)
func crank_test():
	var cave=play.chapter==2
	var w=-.94 if cave else -1.96
	var z=-.92 if cave else -1.04
	var pad_x=1.1 if cave else -1.24
	var pad_z=-.62 if cave else .84
	if not cave:
		play.view(1)
		play.pitch=.24
		play.zoom=1.13
	await walk(pad_x,pad_z)
	if cave:take(KEY_E)
	else:check(not play.set_mount(true),"distant mount requires lowering")
	check(not play.mounted and play.carried==4,"attachment refused at height")
	if play.winching:take(KEY_E)
	await walk(w,z)
	take(KEY_E)
	check(play.winching,"grasp at wheel")
	var save=play.hero.position
	await operate(Vector3.BACK,197)
	check(play.hero.position.distance_to(save)<.06 and play.level<.01,"lower, stay at wheel")
	await shot("lower")
	take(KEY_E)
	await walk(pad_x,pad_z)
	take(KEY_E)
	await wait(6)
	check(play.mounted and not play.darkness,"mount at waist")
	await shot("rack")
	take(KEY_E)
	check(not play.mounted and play.carried==4,"remove at waist")
	take(KEY_E)
	await walk(w,z)
	take(KEY_E)
	check(play.winching,"reengage wheel")
	await operate(Vector3.FORWARD,215)
	await operate(Vector3.RIGHT if cave else Vector3.LEFT,79 if cave else 70)
	check(play.level>.99 and not play.darkness and not play.can_touch(),"beyond sunlight")
	await shot("high")
	await operate(Vector3.BACK,212,true)
	print("QA_SHADOW ",play.socket," angle=",play.rot," lines=",play.blocked)
	check(play.darkness,"intercept rays on moving leaf")
	await shot("shade")
	take(KEY_E)
	if not cave:play.view(0)
	check(not play.winching and play.mounted and play.darkness,"release leaves ratchet engaged")
func two():
	var frog_first=play.variant==2 and "--frog-first" in OS.get_cmdline_user_args()
	check(play.slot_item(2)==7 and play.slot_item(3)==8 and play.carried==0,"one wood, one dark at spawn")
	await make(5,"ink")
	take(KEY_2)
	check(play.carried==5 and play.green and not play.black,"hand blocks stock shortcut")
	await walk(-11.6,.18)
	await shot("entry")
	await walk(-5.75,.07)
	play.view(1)
	await wait(48)
	await shot("inside")
	take(KEY_C)
	await wait(53)
	await shot("panorama")
	await walk(7.57,play.vine_start.z)
	await climb()
	check(play.incident and play.hero.position.y<4.14,"bright vine repels")
	await wait(56)
	await walk(4.69,.94)
	take(KEY_G)
	check(play.carried==0 and play.floor_item(5),"leave black frog by path")
	await walk(-5.76,.19)
	await make(3 if frog_first else 4,"first_frog" if frog_first else "lotus")
	check(not play.green and play.slot_item(2)==0,"the fold spends raw wood")
	if frog_first:
		await walk(.07,2.31)
		take(KEY_G)
	else:
		await walk(-5.83,2.17)
		take(KEY_E)
		await wait(74)
		check(play.floating_form(4) and not play.green and play.carried==0,"leaf opens on water")
		await shot("still")
	if play.variant==2:
		await walk(6.11,1.04)
		play.view(1)
		play.zoom=.68
		play.pitch=.23
		play.angle=-.29
		await wait(55)
		check(play.at_shoot() and play.world_action()[0]=="pluck","harvest is reachable on foot")
		await shot("harvest")
		take(KEY_E)
		check(play.harvested and play.slot_item(2)==7 and play.carried==0,"vine replenishes slot 2, no free model")
		await wait(37)
		await shot("picked")
		take(KEY_E)
		check(play.info.text=="绿木库已满" and play.green,"second pluck refused while full")
		play.view(0)
		await walk(-5.76,.19)
		await make(4 if frog_first else 3,"second_sheet")
		if frog_first:
			await walk(-5.83,2.17)
			take(KEY_E)
			await wait(76)
		else:
			await walk(.07,2.31)
			take(KEY_G)
			await walk(-5.83,2.17)
	take(KEY_E)
	check(play.wet and play.carried==4,"retrieve open leaf")
	play.view(2)
	if play.variant==1:
		await crank_test()
	else:
		await walk(.07,.59)
		take(KEY_E)
		check(play.carried==4 and not play.mounted,"cannot reach from below")
		await walk(.07,2.31)
		await wait(135)
		check(play.can_spring() and play.carried==4 and play.wet,"stand on frog with lotus")
		await shot("spring")
		play.walk_test=-Vector3.BACK
		take(KEY_SPACE)
		await wait(35)
		await shot("jump")
		await wait(24)
		play.walk_test=Vector3.ZERO
		await wait(23)
		check(play.hero.position.y>3.01 and play.can_touch() and play.carried==4,"land on small stone carrying leaf")
		take(KEY_E)
		await wait(16)
		check(play.mounted and not play.darkness and play.winching and play.carried==0,"clip leaf to rock hinge")
		await shot("rack")
		take(KEY_E)
		take(KEY_R)
		check(not play.mounted and play.carried==4 and play.wet,"recover from clamp")
		take(KEY_E)
		await operate(Vector3.RIGHT,82,true)
		print("QA_SHADOW ",play.rot," ",play.blocked)
		check(play.darkness and play.blocked==5,"five shafts occluded")
		await shot("shade")
		take(KEY_E)
		await walk(.35,1.15)
		await wait(37)
	await walk(4.69,.94)
	take(KEY_G)
	check(play.carried==5 and play.mounted,"take black frog from ground")
	play.view(1)
	await walk(5.71,play.vine_start.z)
	for i in [1,2,3,4]:
		play.angle=-.37+i*PI*.5
		await wait(17)
		if i==2:await shot("reverse")
		if i==4:await shot("shadows")
	await walk(7.63,play.vine_start.z)
	take(KEY_E)
	play.walk_test=Vector3.RIGHT
	await wait(146)
	await shot("climbing")
	await wait(180)
	play.walk_test=Vector3.ZERO
	await wait(25)
	check(play.hero.position.y>9.21 and play.hero.position.x>8.64,"single climb to summit")
	await shot("flag")
	await walk(12.84,-.68)
func three():
	await walk(-7.87,-.2)
	take(KEY_G)
	check(play.placed.visible and not play.green,"G put down at moving wheel")
	take(KEY_E)
	check(play.placed.visible and play.carried==0,"E cannot pick up lamp")
	take(KEY_G)
	check(play.carried==1 and not play.placed.visible,"retrieve beside wheel")
	await walk(-3.95,-.15)
	await wait(118)
	check(play.braked and play.loaded,"lamp compresses coil")
	await walk(-7.7,-.1)
	await wait(90)
	check(play.speed>.4 and not play.sprouted,"unshaded release fails")
	await walk(-3.74,-.19)
	take(KEY_G)
	await wait(113)
	check(play.loaded and play.placed.visible,"leave lamp on")
	await walk(-7.83,-.12)
	await wait(24)
	await shot("pluck")
	take(KEY_E)
	check(play.green and play.slot_item(2)==7 and play.carried==0,"collect wheel leaf")
	take(KEY_E)
	check(play.info.text=="绿木库已满" and play.world_action()[0]=="pluck","wheel keeps E prompt and shows full")
	await shot("wheel")
	await walk(-8.36,.51)
	await make(6,"boat")
	await walk(-.84,.06)
	play.view(0)
	await wait(60)
	check(play.world_action()[0]=="water","boat prompt at marked riverbank")
	await shot("bank")
	play.view(1)
	play.pitch=.49
	play.angle=-.37
	play.zoom=.86
	await wait(66)
	take(KEY_E)
	await wait(39)
	check(play.afloat.size()==1 and play.afloat[0].form==6 and play.afloat[0].running and not play.green,"paper boat washed downstream")
	await shot("current")
	await wait(27)
	await shot("swept")
	await wait(87)
	check(play.afloat.is_empty() and play.carried==0,"boat leaves stream")
	await walk(-7.83,-.12)
	take(KEY_E)
	await walk(-8.36,.51)
	await make(4,"lotus")
	play.view(2)
	play.pitch=.36
	play.zoom=1.24
	await walk(-10.98,.57)
	take(KEY_E)
	await wait(37)
	check(play.afloat.size()==1 and play.afloat[0].running and not play.green,"wheel current takes folded lotus")
	await shot("rush")
	await wait(117)
	check(play.afloat.is_empty() and not play.green,"leaf available at wheel")
	await walk(-7.83,-.12)
	take(KEY_E)
	await walk(-8.36,.51)
	await make(4)
	await walk(-5.88,1.04)
	take(KEY_E)
	await wait(74)
	check(play.floating_form(4) and not play.green,"still water holds lotus")
	await shot("still")
	await walk(-7.83,-.12)
	take(KEY_E)
	check(play.green and play.floating_form(4),"raw refills while lotus on water")
	await shot("restock")
	await walk(-8.36,.51)
	await make(6)
	await walk(-7.83,-.12)
	take(KEY_E)
	check(play.green and play.carried==6 and play.slot_item(2)==7,"raw goes into stock with boat in hand")
	take(KEY_2)
	check(play.carried==6 and play.green,"number key cannot overwrite boat")
	await walk(-5.88,1.04)
	play.interact_water("recover")
	check(play.carried==6 and play.floating_form(4),"cannot take lotus while carrying boat")
	await shot("blocked")
	await walk(-5.95,-.45)
	take(KEY_G)
	check(play.floor_item(6) and play.carried==0,"boat stays on stone road")
	await walk(-5.88,1.04)
	take(KEY_E)
	check(play.wet and play.carried==4 and play.green,"recover lotus alongside raw paper")
	await crank_test()
	await walk(-3.52,-.44)
	take(KEY_T)
	await wait(174)
	check(play.sprouted,"rebound complete")
	await shot("black")
	take(KEY_E)
	check(play.slot_item(3)==8 and play.green,"raw dark paper, separate from wood")
	take(KEY_3)
	check(play.carried==8,"number key cannot craft")
	take(KEY_R)
	check(not play.folding,"no remote stone")
	await walk(-8.38,.41)
	await shot("refold")
	await make(5,"fold")
	check(play.green and not play.black and play.carried==5,"dark folded without spending wood")
	await walk(-3.11,-.39)
	take(KEY_E)
	check(play.black and play.green and play.carried==5,"two raw stocks, one held frog")
	take(KEY_2)
	take(KEY_3)
	check(play.carried==5,"full hands reject both shortcut keys")
	await shot("fullhand")
	await walk(-1.36)
	await climb()
	check(play.hero.position.x>5.1,"frog arrived")
	await walk(7.1)
