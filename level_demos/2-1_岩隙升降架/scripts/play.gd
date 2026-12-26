extends "res://scripts/world.gd"
var chapter=1
var variant=0
func level_code():
	return "2-"+str(variant) if variant else "0"+str(chapter)
var title=""
var objective=""
var checkpoint=Vector3.ZERO
var carried=0
var lit_open=true
var empty_lamp:Node3D
var placed:Node3D
var learned={}
var placed_light
var prop
# Stocks are unconsumed paper only. A folded object has one owner: hand, floor, water or clamp.
const FIRE=[1,2,9]
const WOOD=[3,4,6]
const MODELS=[3,4,5,6]
var green=false
var black=false
var wet=false
var lamps=[]
var ground=[]
var spring=null
var fire_mode:int:
	get:return 1 if carried in FIRE else (2 if not lamps.is_empty() else 0)
var mounted=false
var won=false
var clock=0.
var zoom=1.
var angle=0.
var pitch=.30
var follow=Vector3.ZERO
var time_note=0.
var notice
var info
var details
var shade
var victory
var ui
var caption
var controls=""
var time_turn=0.
var events=[]
var pilot=null
var walk_test=Vector3.ZERO
var cam_dist=13.8
var view_mode=0
var toolkit
var fold_button
var tools_body
var dist=30.
var views=[]
var paper_grain=.049
var paper_raise=.004
var paper_edge=.26
var pan=false
var aim_home=Vector2.ZERO
var guide
func stop_orbit():
	pan=false
	if variant and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		get_viewport().warp_mouse(aim_home)
func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree():stop_orbit()
func _exit_tree():
	stop_orbit()
const Satchel=preload("res://scripts/satchel.gd")
const TableUI=preload("res://scripts/press_table.gd")
var selected_items=["空手","提灯","孔明灯","绿蛙","荷叶","黑蛙","纸船","木纸","暗纸","火纸"]
var icons=["","lamp","skylamp","sound_frog","mini_pad","sound_frog","mini_boat","leaf","sound_paper","firepaper"]
var satchel
var table_ui
var folding=false
var hud_before=true
func _ready():
	set_up()
	if night:paper_raise=.048
	add_child(camera)
	camera.current=true
	camera.fov=38.
	camera.far=130.
	hero=Hero.new()
	add_child(hero)
	hero.place(checkpoint,.5*PI)
	if variant:
		hero.frog_green.scale=Vector3(1.58,1.08,1.58)
		hero.frog_green.position.y=-.03
		hero.frog_black.scale=Vector3(1.22,.92,1.22)
	hero.sound.connect(footstep)
	hero.lost_grip.connect(func(_id):feedback("爪垫松开了。"))
	empty_lamp=group()
	empty_lamp.hide()
	placed=empty_lamp
	hero.watch_light.effective_range=2.3
	equip(carried)
	hud()
	satchel=Satchel.new()
	satchel.host=self
	ui.add_child(satchel)
	var layer=CanvasLayer.new()
	layer.layer=5
	add_child(layer)
	table_ui=TableUI.new()
	table_ui.host=self
	layer.add_child(table_ui)
	view(1 if variant else 0)
	follow=board_at
	dist=board_dist
	focus_camera(1.)
	if "--pilot" in OS.get_cmdline_user_args():
		var runner=load("res://tests/pilot.gd")
		pilot=runner.new()
		pilot.attach(self)
	else:
		sound("amb_night_wind_paper_leaves" if night else "amb_creek_flow",-22.,true)
func set_up():pass
func stage_step(_dt):pass
func stage_take():return false
func stage_use():return false
func shade_place():return false
func turn(_dir):return false
func hazard():return hero.position.y<checkpoint.y-3.55
func ground_at(_pos):return true
func allow_drop():return ground_at(hero.position)
func hint():return "观察地形和光线。"
func focus():return hero.position+Y*1.6
func view(n):
	view_mode=n
	angle=[board_yaw,-.20,-.298][n]
	pitch=[board_pitch,.30,.31][n]
	zoom=1.
	for j in views.size():
		views[j].modulate=Color("#ffe2a0" if j==n else "#f1efef")
func focus_camera(dt):
	var target=[board_at,focus(),detail_at][view_mode]
	var wanted=[board_dist,cam_dist,detail_dist][view_mode]
	var speed=1.-exp(-dt*5.8)
	follow=follow.lerp(target,speed)
	dist=lerpf(dist,wanted*zoom,speed)
	var back=Vector3(sin(angle)*cos(pitch),sin(pitch),cos(angle)*cos(pitch))
	camera.position=follow+back*dist
	camera.look_at(follow,Y)
func make_text(parent,pos,size,words,font_size=21,col="#fff4da",align=0):
	var t=Label.new()
	parent.add_child(t)
	t.position=pos
	t.size=size
	t.text=words
	t.horizontal_alignment=align
	t.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_color",Color(col))
	t.add_theme_color_override("font_shadow_color",Color("#11152284"))
	t.add_theme_constant_override("shadow_offset_y",2)
	t.add_theme_font_size_override("font_size",font_size)
	t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return t
func panel(parent,pos,size,tint):
	var p=Panel.new()
	parent.add_child(p)
	p.position=pos
	p.size=size
	var s=StyleBoxFlat.new()
	s.bg_color=Color(tint)
	s.set_corner_radius_all(9)
	s.set_border_width_all(1)
	s.border_color=Color("#948477")
	p.add_theme_stylebox_override("panel",s)
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return p
func ui_button(owner_node,pos,extent,label,callback):
	var btn=Button.new()
	owner_node.add_child(btn)
	btn.position=pos
	btn.size=extent
	btn.text=label
	btn.focus_mode=Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size",16)
	for k in ["normal","hover","pressed"]:
		var block=StyleBoxFlat.new()
		block.bg_color=Color({"normal":"#1c1c27","hover":"#484455","pressed":"#695846"}[k])
		block.set_corner_radius_all(4)
		btn.add_theme_stylebox_override(k,block)
	btn.pressed.connect(callback)
	return btn
func paper_knob(row,label,param,high,initial):
	var y=91.+row*56.
	var slider=HSlider.new()
	var val=make_text(tools_body,Vector2(214,y),Vector2(50,23),"%.3f"%initial,14,"#ffdb8c",2)
	make_text(tools_body,Vector2(14,y),Vector2(196,23),label,14,"#d8d9e0")
	tools_body.add_child(slider)
	slider.position=Vector2(14,y+24)
	slider.size=Vector2(249,20)
	slider.focus_mode=Control.FOCUS_NONE
	slider.max_value=high
	slider.step=.002
	slider.value=initial
	slider.scrollable=false
	slider.value_changed.connect(func(value):
		val.text="%.3f"%value
		for m in papers:
			m.set_shader_parameter(param,value)
	)
func show_rack():
	tools_body.visible=not tools_body.visible
	fold_button.text="收起" if tools_body.visible else "展开"
	toolkit.size.y=270. if tools_body.visible else 47.
func hud():
	ui=CanvasLayer.new()
	add_child(ui)
	var head=panel(ui,Vector2(26,21),Vector2(390,71),"#222330d4")
	make_text(head,Vector2(15,4),Vector2(360,33),"牧月纸镇 · %s  %s"%[level_code(),title],18,"#fff2d9")
	make_text(head,Vector2(15,32),Vector2(360,31),objective,15,"#f4ead8")
	if variant:
		guide=make_text(ui,Vector2(40,96),Vector2(436,28),"右键拖动  360° 环视      滚轮  缩放      C  切换视角",15,"#fff2d9")
		guide.add_theme_constant_override("outline_size",4)
		guide.add_theme_color_override("font_outline_color",Color("#2325379a"))
	toolkit=panel(ui,Vector2(1235,17),Vector2(280,270),"#222330f0")
	make_text(toolkit,Vector2(14,6),Vector2(192,33),"视角与纸质感调节",17,"#fff2d9")
	fold_button=ui_button(toolkit,Vector2(220,9),Vector2(46,29),"收起",show_rack)
	tools_body=Control.new()
	toolkit.add_child(tools_body)
	tools_body.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var names=["全景视角","跟随角色",detail_name]
	for j in 3:
		views.append(ui_button(tools_body,Vector2(12+j*86,48),Vector2(82,32),names[j],view.bind(j)))
	paper_knob(0,"纸纤维凹凸质感","bump_strength",.18,paper_raise)
	paper_knob(1,"折痕亮边锐度","crease_highlight_strength",1.,paper_edge)
	paper_knob(2,"纸张颗粒","grain_strength",.21,paper_grain)
	show_rack()
	notice=panel(ui,Vector2(308,658),Vector2(920,49),"#222330dd")
	info=make_text(notice,Vector2(8,0),Vector2(904,48),"",18,"#fff2d2",1)
	notice.hide()
	shade=panel(ui,Vector2(0,0),Vector2(1536,864),"#08112391")
	var m=panel(shade,Vector2(346,105),Vector2(844,654),"#f7f4eefc")
	make_text(m,Vector2(49,27),Vector2(700,65),"手账     /     "+title,32,"#9d5029")
	details=make_text(m,Vector2(49,100),Vector2(757,449),"",19,"#393342")
	details.add_theme_constant_override("line_spacing",9)
	make_text(m,Vector2(49,573),Vector2(734,46),"Tab  继续       H  看线索       F5  重玩       F10  隐藏界面       Esc  退出",17,"#81593e")
	shade.hide()
	victory=panel(ui,Vector2(428,285),Vector2(680,207),"#252535f4")
	make_text(victory,Vector2(20,19),Vector2(640,45),"牧 月 纸 镇     /     %s    ·    通 关"%level_code(),19,"#ffc877",1)
	make_text(victory,Vector2(20,63),Vector2(640,73),title,38,"#fff2d4",1)
	caption=make_text(victory,Vector2(20,147),Vector2(640,36),"",19,"#bfdbdc",1)
	victory.hide()
func sound(id,db=-12.,loop=false):
	if pilot!=null or DisplayServer.get_name()=="headless":return
	var snd=AudioStreamPlayer.new()
	var path="res://assets/audio/"+id+(".wav" if id.begins_with("bell_") else ".ogg")
	if not ResourceLoader.exists(path):return
	snd.stream=load(path)
	snd.volume_db=db
	if loop:snd.finished.connect(snd.play)
	else:snd.finished.connect(snd.queue_free)
	add_child(snd)
	snd.play()
func footstep(k):
	var names={"land":"jump_land_wood","leap":"jump_takeoff","grass1":"step_wood_01","grass2":"step_wood_03","wood1":"step_wood_02","wood2":"step_wood_04"}
	if k in names:sound("sfx_"+names[k],-15.)
func feedback(word,t=2.7):
	var width=clampf(info.get_theme_font("font").get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+54.,186.,998.)
	notice.position.x=roundf(768.-width*.5)
	notice.size.x=width
	info.size.x=width-16.
	time_note=t
	info.text=word
	notice.show()
func near(pt:Vector3,r=1.48,dy=1.16):
	var sep=hero.position-pt
	return absf(sep.y)<dy and Vector2(sep.x,sep.z).length()<r
func succeed():
	if won:return
	stop_orbit()
	won=true
	sound("bell_gate_tree",-8.)
	caption.text="用时 %02d:%02d       F5  再试一次       Esc  退出"%[int(clock/60.),int(clock)%60]
	victory.show()
	notice.hide()
	ui.show()
	hero.velocity=Vector3.ZERO
func recover(msg="回到最近的落脚处。"):
	hero.place(checkpoint,.5*PI)
	walk_test=Vector3.ZERO
	if view_mode==1:follow=focus()
	feedback(msg,2.1)
func equip(n,opened=false):
	wet=n==4 and opened
	carried=n
	if is_instance_valid(prop):
		prop.visible=false
		prop.queue_free()
	prop=group(Vector3(0,.95,.49),hero.model)
	hero.watch.visible=n==1
	hand_shade()
	hero.watch_light.is_active=n==1 and lit_open
	if n==2:
		flying_lantern(prop,.83)
		var l=Light.new()
		prop.add_child(l)
		l.effective_range=2.04
		C.lamp(prop,"PaperLight",Vector3.ZERO,Color("#ffad51"),1.6,2.6)
	if n==4:lotus(prop,.34 if not wet else .59)
	if n==6:
		var model=C.mesh(prop,"Upriver",Vector3.ZERO,BOAT,null)
		model.rotation.y=PI*.5
		model.scale=Vector3.ONE*.56
	if n in [7,8,9]:
		var sheet=box(Vector3.ZERO,Vector3(.36,.018,.44),{7:"#98c675",8:"#564674",9:"#ef9861"}[n],0,prop)
		sheet.rotation.x=1.06
	if n in [3,5]:
		C.mesh(prop,"FoldedFrog",Vector3.ZERO,G.build_origami_frog(.41),ink("#8bc757" if n==3 else "#5a446e",.22))
func active_slot():
	if carried in FIRE:return 1
	if carried==7:return 2
	if carried==8:return 3
	return -1
func slot_item(slot):
	if slot==1 and carried in FIRE:return carried
	if slot==2 and green:return 7
	if slot==3 and black:return 8
	return 0
func hand_blocked():
	if carried==0:return false
	if carried in [7,8]:feedback("先按 %d 收回%s。"%[active_slot(),selected_items[carried]])
	elif carried==2:feedback("手上有孔明灯，先到开阔处放飞。")
	elif carried==9:feedback("火纸要拿在手上，先到石台折成灯。")
	else:feedback("先按 G 放下手上的"+selected_items[carried]+"。")
	return true
func select_slot(slot):
	if won or folding or shade.visible or not hero.grounded or not hero.action.is_empty():return
	if slot==active_slot() and carried in [7,8]:
		equip(0)
		sound("sfx_ui_card_equip")
		return
	if hand_blocked():return
	var item=slot_item(slot)
	if slot==1:
		if can_refill():refill()
		else:feedback("火纸只能手持，请到火源旁领取。")
	elif item:
		equip(item)
		sound("sfx_ui_card_equip")
	elif slot==2:feedback("木纸库为空。" + ("到绿藤下摘嫩叶。" if variant==2 else ""))
	else:feedback("暗纸库为空。")
func stash_raw(kind):
	# A plucked leaf goes straight to its own stock. It never equips over the held object.
	if kind==7 and green:
		feedback("绿木库已满")
		return false
	if kind==8 and black:
		feedback("暗纸库已满")
		return false
	learned["pluck" if kind==7 else "ink"]=true
	if kind==7:green=true
	else:black=true
	feedback("已收入一张木纸。" if kind==7 else "已收入一张暗纸。",1.9)
	sound("sfx_pluck_leaf",-15.)
	return true
func desk_id():
	if not hero.grounded or not hero.action.is_empty():return -1
	var best=-1
	var closest=1.68
	for i in desks.size():
		var dp=hero.position-desks[i]
		var dist_xz=Vector2(dp.x,dp.z).length()
		if absf(dp.y)<.65 and dist_xz<closest:
			closest=dist_xz
			best=i
	return best
func recipes():
	if carried in FIRE:return [1,2]
	# Re-fold only the piece in hand. Another stock cannot replace it at the desk.
	if carried in WOOD or carried==7:return [3,4,6]
	if carried in [5,8]:return [5]
	var list=[]
	if green:list.append_array([3,4,6])
	if black:list.append(5)
	return list
func lock_scene(state):
	process_mode=Node.PROCESS_MODE_ALWAYS
	for node in get_children():
		if node is Node3D:node.process_mode=Node.PROCESS_MODE_PAUSABLE
	get_tree().paused=state
	stop_orbit()
	events.clear()
	walk_test=Vector3.ZERO
func open_table():
	var idx=desk_id()
	if idx<0:
		feedback("需要一处平整的折纸石台。",1.7)
		return
	var opts=recipes()
	if opts.is_empty():
		feedback("没有能铺开的纸。")
		return
	if folding:return
	folding=true
	hud_before=ui.visible
	ui.hide()
	notice.hide()
	time_note=0.
	hero.velocity=Vector3.ZERO
	lock_scene(true)
	table_ui.open_at(idx,opts)
	sound("sfx_paper_touch")
func sheet_note():
	if carried in MODELS or carried in [1,2]:return "    ·    重折手上的"+selected_items[carried]
	if carried==9:return "    ·    手持火纸"
	return "    ·    用一张原纸"
func close_table(n):
	if not folding:return
	var valid=table_ui.active_desk==desk_id() and n in recipes()
	table_ui.hide()
	folding=false
	lock_scene(false)
	ui.visible=hud_before
	if n==0 or not valid:return
	if n in WOOD and not carried in WOOD:green=false
	elif n==5 and carried!=5:black=false
	elif n==1 and carried!=1:lit_open=true
	equip(n)
	sound("sfx_origami_pop_fire" if n in [1,2] else "sfx_origami_pop_water")
	satchel.queue_redraw()

func lotus(par,sz=1.):
	return C.mesh(par,"FoldedLeaf",Vector3.ZERO,OrigamiGeom.build_origami_lotus_canopy(sz),mat_lotus)
func hand_shade():
	hero.fold_shade(carried==1 and lit_open)
	var body=hero.watch.get_node_or_null("LanternBody/Lantern")
	if body:body.material_override=paper_lamp if lit_open else ink("#785644")
func cover():
	if carried==1:
		lit_open=not lit_open
		hand_shade()
	elif lamp_reachable():
		set_lamp(placed,not placed_light.is_active)
	else:
		feedback("灯不在手边。")
		return
	sound("sfx_paper_crease_iron",-19.)
func set_lamp(body,on):
	var light=body.get_child(0)
	light.is_active=on
	var core=body.get_child(1)
	core.scale=Vector3.ONE*(1.22 if on else .62)
	core.get_child(0).material_override=paper_lamp if on else ink("#785644")
func nearest_lamp():
	var best=INF
	for body in lamps:
		var d=hero.position.distance_squared_to(body.position)
		if d<best:
			best=d
			placed=body
			placed_light=body.get_child(0)
func leave_lamp(where):
	var body=group(where)
	var source=Light.new()
	source.effective_range=2.38
	source.light_id="GroundLamp"
	body.add_child(source)
	source.position=Y*.36
	source._light_node=C.lamp(source,"Light3D",Vector3.ZERO,Color("#ffc76d"),1.92,3.1)
	source.light_color=Color("#ffbd68")
	source.light_energy=1.62 if chapter==3 else 2.32
	lamp(Y*.36,body,1.22)
	set_lamp(body,lit_open)
	lamps.append(body)
	nearest_lamp()
	equip(0)
	sound("sfx_item_place")
func lamp_reachable():return not lamps.is_empty() and near(placed.position,1.34)
func recover_lamp():
	if not lamp_reachable() or hand_blocked():return
	lit_open=placed_light.is_active
	placed_light.is_active=false
	learned["pickup"]=true
	lamps.erase(placed)
	placed.hide()
	# Keep an empty sentinel for scenes which refer to the last lamp.
	if lamps.is_empty():
		placed.queue_free()
		placed=empty_lamp
		placed_light=null
	else:
		placed.queue_free()
		nearest_lamp()
	equip(1)
	sound("sfx_item_pickup")
func refill():
	if not can_refill() or hand_blocked():return
	lit_open=true
	equip(9)
	feedback("取得火纸。拿到石台折成灯。")
	sound("sfx_acquire_fire_paper")
func model_at(n,root,opened):
	if n==4:
		var leaf_mesh=lotus(root,.85 if opened else .46)
		leaf_mesh.position.y=.073
	elif n==6:
		var boat=C.mesh(root,"PaperBoat",Vector3.ZERO,BOAT,null)
		boat.scale=Vector3.ONE*.99
		boat.position.y=-boat.get_aabb().position.y+.015
	else:
		C.mesh(root,"PaperFrog",Y*.06,G.build_origami_frog(.73),ink("#77ba48" if n==3 else "#584373",.12))
func floor_item(form=0,reach=1.29):
	var chosen=null
	var best=reach
	for item in ground:
		if form and item.get_meta("form")!=form:continue
		var dp=hero.position-item.position
		var d=Vector2(dp.x,dp.z).length()
		if absf(dp.y)<.61 and d<best:
			chosen=item
			best=d
	return chosen
func drop_point():
	# Set the object down just in front of the shoes, on a supported patch of the same floor.
	var forward=hero.model.basis.z
	var space=get_world_3d().direct_space_state
	for turn_angle in [0.,1.25,-1.25,PI]:
		var pos=hero.position+forward.rotated(Y,turn_angle)*.59
		if not ground_at(pos):continue
		var query=PhysicsRayQueryParameters3D.create(pos+Y*1.04,pos-Y*.13,1)
		var hit=space.intersect_ray(query)
		if hit.is_empty() or absf(hit.position.y-hero.position.y)>.12 or hit.normal.y<.94:continue
		var clear=true
		for item in lamps+ground:
			if item.position.distance_to(hit.position)<.62:
				clear=false
				break
		if clear:return hit.position
	return hero.position
func drop():
	if carried not in MODELS and carried!=1:
		hand_blocked()
		return
	if not allow_drop():
		feedback("这里站不稳，请走回石路。")
		return
	if floor_item(0,.51) or (lamp_reachable() and placed.position.distance_to(hero.position)<.5):
		feedback("这里已经放了东西，挪开一步再放。")
		return
	var spot=drop_point()
	learned["drop"]=true
	if carried==1:
		leave_lamp(spot)
		return
	var model=group(spot+Y*.024)
	model.set_meta("form",carried)
	model.set_meta("open_leaf",wet)
	model_at(carried,model,wet)
	model.rotation.y=hero.model.rotation.y
	ground.append(model)
	if variant==2 and carried==3:feedback("绿蛙留在脚边。拿着荷叶也能踩它跳上矮岩。",3.1)
	equip(0)
	sound("sfx_item_place",-16.)
func pick_floor():
	var model=floor_item()
	if not model or hand_blocked():return
	learned["pickup"]=true
	ground.erase(model)
	equip(model.get_meta("form"),model.get_meta("open_leaf"))
	model.queue_free()
	sound("sfx_item_pickup",-16.)
func jump_from_ground(frog):
	# A grounded frog stays at the launch point. It is never added to the player's hand.
	spring=frog
	leap()
	var tween=create_tween()
	tween.tween_property(frog,"scale",Vector3(1.36,.56,1.36),.055)
	tween.tween_property(frog,"scale",Vector3(.86,1.45,.86),.095)
	tween.tween_property(frog,"scale",Vector3.ONE,.23)
func can_spring():
	if not hero.grounded or not hero.action.is_empty() or carried==3:return false
	return floor_item(3,1.04)!=null
func at_handle():return false
func stage_action():return []
func ledge_water():return false
func still_water():return false
func can_refill():return false
func water_offer():return []
func interact_water(_action):pass
# The G prompt and the G action choose the very same object, even beside a desk or a vine.
func ground_offer():
	if not hero.grounded or not hero.action.is_empty() or folding or won:return []
	if carried in MODELS or carried==1:
		if allow_drop():return ["drop","放下"+selected_items[carried],hero]
		return []
	if carried!=0:return []
	var obj=floor_item()
	if lamp_reachable() and (not obj or hero.position.distance_squared_to(placed.position)<=hero.position.distance_squared_to(obj.position)):
		return ["lamp","拿起提灯",placed]
	if obj:return ["floor","拿起"+selected_items[obj.get_meta("form")],obj]
	return []
func handle_ground():
	if carried:
		drop()
		return
	var offer=ground_offer()
	if offer.is_empty():return
	if offer[0]=="lamp":recover_lamp()
	else:pick_floor()
func harvest_point(_action):return null
func world_action():
	if not hero.grounded or not hero.action.is_empty() or folding or won:return []
	if carried==2:return ["launch","放飞孔明灯"]
	var desk=desk_id()
	var specific=stage_action()
	if carried in [1,9]:
		if specific.size() and specific[0] in ["pluck","ink"]:return specific
		if desk>=0:return ["desk","在石台上铺纸"]
		return []
	if specific.size() and specific[0] in ["grip","mount","unmount"]:return specific
	var water=water_offer()
	if water.size() and water[0]=="recover" and carried==0:return water
	if water.size() and water[0]=="water" and (specific.is_empty() or specific[0]!="winch" or not close_to_crank()):return water
	if specific.size():return specific
	if can_refill():return ["refill","领取火纸"]
	if desk>=0 and not recipes().is_empty():return ["desk","在石台上铺纸"]
	if carried==3:return ["leap","绿蛙跳跃"]
	if carried in [7,8]:return ["bag","收回"+selected_items[carried]]
	return []
func close_to_crank():return false
func prompt_parts():
	if won or folding or shade.visible:return []
	if not hero.action.is_empty():return [["W / D","攀爬"],["S / A","后退"],["空格","松开"]]
	if not hero.grounded:return []
	var act=world_action()
	var parts=[]
	var action=act[0] if act.size() else ""
	if action=="leap":parts.append(["空格","绿蛙跳跃"])
	elif action!="":parts.append(["E",act[1]])
	var ground_option=ground_offer()
	if ground_option.size():parts.append(["G",ground_option[1]])
	var alt=water_offer()
	if alt.size() and alt[0]=="water" and action!="water":parts.append(["F",alt[1]])
	elif action!="refill" and can_refill() and carried==0:parts.append(["F","领取火纸"])
	if carried==1 or (lamp_reachable() and not carried in FIRE):
		var on=lit_open if carried==1 else placed_light.is_active
		parts.append(["T","合罩" if on else "开罩"])
	if desk_id()>=0 and not recipes().is_empty() and action!="desk":parts.append(["R","石台折纸"])
	if can_spring():parts.append(["空格","踩绿蛙跳跃"])
	return parts
func leap():
	var dir=walk_test if pilot!=null else movement()
	if dir.length()<.1:dir=hero.model.basis.z
	hero.leap_forward(dir)
func interact_here():
	var act=world_action()
	if act.is_empty():
		if carried==9:feedback("带着火纸到石台上折灯。")
		return
	match act[0]:
		"desk":open_table()
		"launch","grip","soak","mount":stage_use()
		"pluck","ink","unmount":stage_take()
		"refill":refill()
		"recover","water":interact_water(act[0])
		"bag":select_slot(active_slot())

func press(k):
	if k==KEY_F5:
		get_tree().paused=false
		get_tree().reload_current_scene()
		return
	if folding:
		table_ui.input_key(k)
		return
	if k==KEY_ESCAPE:
		if won or shade.visible:get_tree().quit()
		else:book()
		return
	if won:return
	if k in [KEY_TAB,KEY_B]:
		book()
		return
	if k==KEY_H:
		if shade.visible:book()
		ui.show()
		feedback(hint(),6.8)
		return
	if shade.visible:return
	if k in [KEY_F10,KEY_F1]:ui.visible=not ui.visible
	if k==KEY_C:view([2,0,1][view_mode] if variant else (view_mode+1)%3)
	if k==KEY_V:show_rack()
	if k==KEY_BACKSPACE:
		recover()
		return
	if not hero.action.is_empty():
		if k==KEY_SPACE:hero.release_vine()
		return
	if k==KEY_SPACE:
		if can_spring():jump_from_ground(floor_item(3,1.04))
		elif carried==3 and hero.grounded:leap()
		else:hero.request_jump()
		return
	if not hero.grounded:return
	match k:
		KEY_1,KEY_2,KEY_3:select_slot(k-KEY_1+1)
		KEY_G:handle_ground()
		KEY_F:
			var offer=water_offer()
			var act=world_action()
			if not offer.is_empty() and offer[0]=="water" and (act.is_empty() or act[0]!="water"):interact_water("water")
			elif can_refill():refill()
		KEY_T:
			if carried==1 or (placed.visible and lamp_reachable()):cover()
		KEY_E:interact_here()
		KEY_Q,KEY_R:
			if at_handle():turn(1 if k==KEY_R else -1)
			elif k==KEY_R:open_table()
func book():
	ui.show()
	shade.visible=not shade.visible
	details.text="WASD  走动     Shift  跑     空格  跳     E  交互     G  拿起或放下地面物品\n1  火纸（手持）     2  木纸     3  暗纸     木纸和暗纸各存一张\n按 2 或 3 取出原纸，再按同键收回。拿其他物品前先放下手里的模型。\n石台旁按 E 或 R 铺纸，← → 选折法，E 折好，Esc 取消。\n\n"+controls+"\n\nC  切换视角    鼠标右键旋转    滚轮远近    V  调节面板\n退格键返回落脚处，保留现场布置。"
	lock_scene(shade.visible)
	satchel.queue_redraw()
	sound("sfx_journal_open" if shade.visible else "sfx_journal_close")
func _input(event):
	if pilot!=null:return
	var keydown=event is InputEventKey and event.pressed and not event.echo
	if folding:
		get_viewport().set_input_as_handled()
		if keydown:press(event.keycode)
		elif event is InputEventMouseButton:table_ui.pointer(event)
		return
	if keydown and event.keycode in [KEY_F5,KEY_ESCAPE,KEY_TAB,KEY_B,KEY_H,KEY_F10,KEY_F1]:
		press(event.keycode)
		return
	if shade.visible or won:return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if event.pressed:
				pan=true
				if variant and DisplayServer.get_name()!="headless":
					aim_home=event.position
					Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			else:stop_orbit()
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and ui.visible and satchel.hit(event.position):
			get_viewport().set_input_as_handled()
			return
		if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:zoom=maxf(.5,zoom-.085)
		if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:zoom=minf(1.4,zoom+.085)
		if event.pressed and event.button_index==MOUSE_BUTTON_MIDDLE:view(0)
	if event is InputEventMouseMotion and pan:
		angle=wrapf(angle-event.relative.x*.005,-PI,PI) if variant else clampf(angle-event.relative.x*.005,-1.05,1.05)
		pitch=clampf(pitch+event.relative.y*.004,.04,.77)
	if keydown:events.append(event.keycode)
func movement():
	if pilot!=null:return walk_test
	var dx=float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))
	var dz=float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))
	var axis=Vector3(dx,0,dz).normalized()
	return axis.rotated(Y,angle-[board_yaw,-.37,-.22 if variant==1 else -.55][view_mode]) if variant and hero.action.is_empty() else axis
func _physics_process(dt):
	if shade.visible or folding:return
	if pilot!=null:pilot.frame()
	if won or folding or shade.visible:return
	clock+=dt
	time_note-=dt
	if time_note<=0:notice.hide()
	var batch=events.duplicate()
	events.clear()
	for k in batch:
		press(k)
		if folding or shade.visible:return
	var dir=movement()
	if not hero.action.is_empty():hero.climb_input=clampf(dir.x-dir.z,-1.,1.)
	hero.drive(dt,dir,hero.RUN if Input.is_key_pressed(KEY_SHIFT) else hero.JOG,Input.is_key_pressed(KEY_CTRL))
	if hazard():recover()
	nearest_lamp()
	if spring:
		if hero.green_launch:
			hero.frog_green.hide()
			hero.model.position.y=0.
		else:spring=null
	prop.visible=(not hero.green_launch or spring!=null) and hero.action==""
	if variant and hero.green_launch and not spring:hero.model.position.y=.219
	if variant and guide:guide.visible=clock<13.5 or tools_body.visible
	stage_step(dt)
	breathe(dt)
	focus_camera(dt)
	satchel.queue_redraw()
