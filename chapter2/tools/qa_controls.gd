extends SceneTree
const L=preload("res://scripts/landmarks.gd")
const R=preload("res://scripts/itinerary.gd")
var h
var g
var p
var b
var failures=[]
var n:=0
func _initialize():call_deferred("run")
func wait(ticks):
	for i in ticks:await physics_frame
func check(ok,title:String,m=""):
	n+=1
	print("PASS " if ok else "FAIL ",n," ",title," ",m)
	if not ok:failures.append(title)
func key(code,down=true):
	var ev=InputEventKey.new()
	ev.keycode=code
	ev.physical_keycode=code
	ev.pressed=down
	Input.parse_input_event(ev)
func tap(code):
	key(code)
	await wait(2)
	key(code,false)
	await wait(2)
func at(pos,yaw:=0.,pitch:=-.16):
	p.place(pos,PI+yaw)
	h.cam.cancel()
	h.cam.just_started=true
	h.cam.yaw=yaw
	h.cam.pitch=pitch
	await wait(10)
func mouse(at_pt,down,button:=MOUSE_BUTTON_LEFT):
	var ev=InputEventMouseButton.new()
	ev.position=at_pt
	ev.button_index=button
	ev.pressed=down
	root.push_input(ev,true)
func move(a,bp):
	var ev=InputEventMouseMotion.new()
	ev.position=bp
	ev.relative=bp-a
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(ev,true)
func project(point):
	return h.cam.lens.unproject_position(b.stage_root.to_global(Vector3(point.x,b.LEVEL+b.sheet.top_height(),point.y)))
func drag_one():
	var step=b.current_step()
	if step.is_empty():return
	var start=project(step.a)
	var end=project(step.b)
	mouse(start,true)
	await wait(3)
	var prev=start
	for i in 12:
		var now=start.lerp(end,(i+1.)/12.)
		move(prev,now)
		prev=now
		await wait(1)
	mouse(end,false)
	await wait(16)
func snap(tag):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://verification/"+tag+".png")
func throw_check(pt:Vector3, yaw:float, pitch:float, knot:String):
	await at(pt,yaw,pitch)
	await tap(KEY_4)
	await tap(KEY_F)
	await wait(21)
	var path=h.thrower.preview
	check(path.get("target")==knot,knot+" seen from shoulder", [path.get("from"),path.get("end"),path.get("part")])
	mouse(Vector2(700,500),true)
	mouse(Vector2(700,500),false)
	await wait(113)
	check(h.plants.knots[knot].is_burned,knot+" ignited on contact")
func run():
	h=load("res://scenes/FullTown.tscn").instantiate()
	h.headless=false
	root.add_child(h)
	g=h.game
	g.qa=true
	g.simulation=true
	p=h.player
	b=h.desk.station
	await wait(16)
	g.preset(3)
	await at(L.MAT)
	await tap(KEY_E)
	check(not b.is_open and not g.has("gf"),"floor has no origami action")
	await at(R.BY_BOOK)
	await tap(KEY_E)
	check(g.has("frog") and h.board.journal and h.board.page_idx==1,"manual opens illustrated frog page")
	await tap(KEY_TAB)
	check(g.has("green") and g.papers.green=="绿叶纸","carried river paper")
	await at(Vector3(12.06,7.68,-39.32))
	await tap(KEY_E)
	await wait(28)
	check(b.is_open and b.sheet.paper_type=="wood" and b.guide>=0,"E at desk opens origami stage")
	await tap(KEY_F3)
	check(b.sheet.paper_type=="sound" and b.catalog[b.guide].id=="frog","black and green use same desk")
	await tap(KEY_ESCAPE)
	check(not b.is_open and g.papers.ink=="黑叶" and g.papers.green=="绿叶纸","cancel preserves both sheets")
	await tap(KEY_E)
	await wait(26)
	await tap(KEY_TAB)
	check(h.board.journal and not b.ui.visible,"read manual at desk")
	await tap(KEY_ESCAPE)
	check(b.ui.visible and b.is_open and not h.board.journal,"resume sheet")
	await tap(KEY_SPACE)
	check(b.is_open and not g.has("gf") and b.breath_left==0.,"blank sheet can't grant frog")
	if b.is_open:
		await drag_one()
		check(b.step==1,"drag corner with actual mouse input",b.step)
		await tap(KEY_Z)
		check(b.step==0,"undo a crease",b.step)
		await wait(20)
		for i in 3:
			await drag_one()
			check(b.step==i+1,"fold "+str(i+1),b.step)
		await tap(KEY_SPACE)
		await wait(48)
		await snap("16_awaken")
		await wait(44)
		check(g.has("gf") and not b.is_open and not g.has("bf"),"Space turns only the chosen sheet into a frog")
	if b.is_open:b.close_without_craft()
	if not g.has("gf"):g.act("fold_green")
	await at(L.MAT, -PI*.5)
	var yaw=atan2(1.,.455)
	h.cam.yaw=yaw
	g.selected=2
	await tap(KEY_SPACE)
	await wait(66)
	check(p.grounded and g.has("loft") and p.position.distance_to(L.LOFT)<1.4,"aimed free green jump",p.position)
	await at(L.MAT,-PI*.5)
	await tap(KEY_SPACE)
	await wait(83)
	check(p.grounded and p.position.x>14.9 and p.position.y>10.52 and p.position.distance_to(L.LOFT)>4.,"same takeoff, alternate landing on the stowed stair",p.position)
	await at(L.MAT,yaw)
	await tap(KEY_SPACE)
	key(KEY_S)
	await wait(45)
	key(KEY_S,false)
	await wait(43)
	check(p.position.y<8.4,"air steering can miss the loft",p.position)
	await at(Vector3(6.62,7.65,-36.10),0.,-.2)
	key(KEY_F)
	await wait(21)
	check(h.cam.aim and p.grounded,"green frog preview leaves takeoff to the player")
	key(KEY_F,false)
	await wait(70)
	check(p.grounded and not g.has("bf") and p.position.distance_to(L.FORK)<.66,"jump from alley onto the live span without a black frog",p.position)
	await at(R.WINDOW,1.39)
	key(KEY_W)
	await wait(152)
	key(KEY_W,false)
	await wait(6)
	check(not g.has("bf") and p.grounded and g.has("cross") and p.position.x<4.6 and p.position.y>10.6,"walk across with no black frog",p.position)
	h.cam.yaw=1.39-PI
	key(KEY_W)
	await wait(152)
	key(KEY_W,false)
	await wait(6)
	check(not g.has("bf") and p.grounded and p.position.x>8. and p.position.y>10.52,"return on foot",p.position)
	await at(L.FORK,1.39)
	await tap(KEY_E)
	check(p.action=="","no vertical climb without black frog")
	g.preset(4)
	await at(L.FORK)
	await tap(KEY_E)
	key(KEY_W)
	await wait(72)
	key(KEY_W,false)
	await wait(4)
	var mid:Vector3=p.position
	await wait(27)
	check(p.action=="chimney" and mid.y>11.7 and mid.distance_to(p.position)<.01,"release W to hang",mid)
	key(KEY_S)
	await wait(15)
	key(KEY_S,false)
	await wait(4)
	check(p.position.y<mid.y-.2,"S slides down",p.position)
	await tap(KEY_E)
	check(p.action=="","release branch with E")
	g.preset(4)
	g.act("blueprint")
	check(g.fire_sheets==1,"tower bookmark carries a hearth sheet")
	g.act("fold_fire")
	await at(Vector3(-.93,10.81,-38.52),PI*.5,0.)
	await tap(KEY_F)
	await wait(22)
	mouse(Vector2(700,500),true,MOUSE_BUTTON_RIGHT)
	await wait(4)
	mouse(Vector2(700,500),false,MOUSE_BUTTON_RIGHT)
	check(not h.thrower.active and not is_instance_valid(h.plants.lit_shot),"right button cancels aim")
	await tap(KEY_F)
	await wait(22)
	check(h.thrower.preview.get("target")=="" and h.thrower.preview.get("part")!="","wall intercepts preview",h.thrower.preview.get("part"))
	mouse(Vector2(700,500),true)
	await wait(2)
	check(is_instance_valid(h.plants.lit_shot),"mouse down launches with no drag or release")
	mouse(Vector2(700,500),false)
	await wait(91)
	check(not h.plants.knots.Flight2.is_burned and not h.thrower.active and g.has("swallow"),"miss leaves knot intact, swallow reusable")
	await at(Vector3(-.93,10.81,-38.52),-2.72,-.12)
	await tap(KEY_F)
	await wait(20)
	check(h.thrower.active and not is_instance_valid(h.plants.lit_shot),"F raises, F release does not shoot")
	check(h.thrower.preview.get("target")=="Flight2","contact before click")
	await snap("17_aim")
	var preview_end:Vector3=h.thrower.preview.end
	var aim_pose:Transform3D=h.cam.lens.global_transform
	mouse(Vector2(700,500),true)
	mouse(Vector2(700,500),false)
	await wait(2)
	var live=h.plants.lit_shot
	check(is_instance_valid(live) and preview_end.distance_to(live.p2)<.015,"tap follows the preview")
	mouse(Vector2(700,500),true)
	await wait(12)
	mouse(Vector2(700,500),false)
	check(is_instance_valid(live) and live==h.plants.lit_shot,"second click does not duplicate the swallow")
	await wait(25)
	check(aim_pose.is_equal_approx(h.cam.lens.global_transform),"view remains steady during firelight")
	await wait(84)
	check(h.plants.knots.Flight2.is_burned,"first knot burned")
	await at(R.LAMP)
	await tap(KEY_E)
	await wait(362)
	check(h.plants.wall.is_open and h.town.flight1_blocker.collision_layer==0,"lamp opens stair",h.plants.gate_vine.current_length)
	await at(Vector3(-.91,10.83,-35.82))
	await tap(KEY_E)
	await wait(86)
	check(not h.plants.wall.is_open and h.town.flight1_blocker.collision_layer==0 and p.grounded,"closed lamp at threshold waits for feet to clear",p.position)
	await at(R.LAMP)
	await wait(143)
	var snap1=g.snapshot()
	check(not h.plants.wall.is_open and h.town.flight1_blocker.collision_layer==1 and not snap1.wall_lamp_shutter,"lamp off regrows braid",h.plants.gate_vine.current_length)
	await tap(KEY_E)
	await wait(350)
	check(h.plants.wall.is_open and h.town.flight1_blocker.collision_layer==0 and g.has("burned_Flight2"),"turn back on, knots remain burned")
	g.restore(snap1)
	await wait(9)
	check(not h.plants.wall.is_open and not g.has("shutter"),"restore closed state")
	await throw_check(Vector3(4.69,14.04,-37.72),.104,-.27,"Flight3")
	await throw_check(R.NW,-2.322,.407,"BellBack")
	await at(R.PULL)
	await tap(KEY_E)
	await wait(12)
	check(not h.plants.wall.is_open and g._is_daytime,"a closed shortcut never disables the bell")
	g.preset(8)
	await at(Vector3(2.63,15.34,-83.84))
	await tap(KEY_5)
	await tap(KEY_F)
	check(g.has("harvest") and h.board.journal and h.board.page_idx==3,"harvest with F collects the leaf manual as with E")
	if h.board.journal:await tap(KEY_TAB)
	await tap(KEY_E)
	await wait(31)
	await snap("18_lotus")
	check(b.is_open and b.qa_run_guide("lotus_pad"),"lotus recipe")
	b.qa_trigger_awaken()
	await wait(85)
	check(g.has("lotus") and g.dry_leaf()!="" and g.folded_leaf()!="","lotus consumed exactly one of two")
	print("CONTROLS TOTAL ",n," FAIL ",failures)
	h.stop_playback()
	await create_timer(.2,true,false,true).timeout
	h.queue_free()
	await wait(10)
	quit(int(not failures.is_empty()))
