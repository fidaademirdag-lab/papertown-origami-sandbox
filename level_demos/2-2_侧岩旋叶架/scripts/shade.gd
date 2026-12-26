extends "res://scripts/waterway.gd"
# Moving hardware and sunlight share the same 3-D transforms as their visible meshes.
var rack=Vector3.ZERO
var leafpivot:Node3D
var shutter:StaticBody3D
var handle
var rot=0.
var sample_lines=[]
var darkness=false
var vine_start=Vector3.ZERO
var socket=Vector3.ZERO
var bottom=Vector3.ZERO
var top_stop=Vector3.ZERO
var carriage
var hinge
var link_a
var link_b
var cable
var winching=false
var lifting=true
var level=.78
var high_speed=3.25
var lever_angle=0.
var sparkle
var wheel_light
var last_move=-10.
var blocked=0
var blade
var grip_weight=0.
var contact_time=0.
var holdoff=0.
var fingers=Vector3.ZERO
var bar_r=.55
func connecting(bar,a,b):
	var y=a.direction_to(b)
	var z=(X if absf(y.x)<.89 else -Z).cross(y).normalized()
	bar.basis=Basis(y.cross(z),y,z)
	bar.scale.y=a.distance_to(b)/bar.mesh.height
	bar.position=(a+b)/2.
func apparatus(foot,lower,upper,movable=true):
	lifting=movable
	rack=foot
	bottom=lower
	top_stop=upper
	level=.83 if movable else 0.
	rot=0. if chapter==2 else 1.44
	high_speed=3.44 if chapter==2 else 1.49
	carriage=group()
	hinge=group()
	var end_y=upper.y+.42
	if movable:
		for dx in [-.18,.18]:
			var flank=rack+X*dx
			box(flank+Y*(end_y*.5),Vector3(.166,end_y,.19),elm,0,self,.02)
			box(flank+Y*.28,Vector3(.25,.56,.28),sepia)
			for j in [0,1]:
				box(flank+Y*(.43+j*.11),Vector3(.26,.037,.29),pale)
		rod(rack+Y*.16,rack+Y*end_y,.058,"#573e34")
		box(rack+Y*end_y,Vector3(.77,.17,.41),pale,0,self,.025)
		for i in range(2,int(end_y)):
			box(rack+Vector3(-.2,i,.115),Vector3(.24 if i%2==0 else .15,.043,.047),ink("#edc783",.28))
		var pulley=hoop(rack+Y*(end_y-.14)+Z*.16,.198,.059,sepia)
		pulley.rotation.x=PI*.5
		rod(pulley.position-Z*.24,pulley.position+Z*.09,.082,gold)
		cable=rod(Vector3.ZERO,Y,.027,"#edd4a3")
		box(Vector3.ZERO,Vector3(.63,.48,.43),sepia,0,carriage,.041)
		for j in [-1,1]:box(Y*(j*.16),Vector3(.65,.053,.45),pale,0,carriage)
		link_a=rod(Vector3.ZERO,Y,.096,elm)
		link_b=rod(Vector3.ZERO,Y,.057,pale)
	else:
		box(rack+Y*.16,Vector3(.52,.32,.52),sepia,0,self,.04)
		for i in [-1,1]:
			rod(rack+X*(i*.32),lower-X*.12*i,.073,elm)
			rod(rack+Z*(i*.3),lower-Y*.23,.051,pale)
	var axle_center=rack+Y*1.01+Z*.4 if movable else lower+Vector3(-.49,-.39,.42)
	rod(rack+Y*.83,axle_center,.115,sepia)
	handle=group(axle_center)
	var radius=.55 if movable else .31
	bar_r=radius
	var collar=hoop(Vector3.ZERO,radius,.078 if movable else .057,ink("#c57e38",.12),handle)
	collar.rotation.x=PI/2.
	var ring=hoop(Z*.042,radius-.072,.016,ink("#ffda87",.28),handle)
	ring.rotation.x=PI/2.
	for j in 3:
		var h=Vector3(cos(PI*j/3.),sin(PI*j/3.),0)*radius
		rod(-h,h,.041,pale,handle)
		for sgn in [-1,1]:rod(h*sgn-Z*.02,h*sgn+Z*.09,.052,ink("#fce4a8",.15),handle)
	rod(-Z*.18,Z*.131,.115,sepia,handle)
	rod(Z*.13,Z*.18,.093,"#edaf59",handle)
	rod(X*radius,X*radius+Z*.33,.077,"#b1492e",handle)
	rod(X*radius+Z*.31,X*radius+Z*.39,.086,ink(gold,.34),handle)
	wheel_light=C.lamp(self,"CrankBrass",axle_center+Z*.49,Color("#ffc368"),.74,1.94)
	leafpivot=group()
	blade=lotus(leafpivot,1.67 if chapter==2 else 1.42)
	blade.material_override=ink("#77ba53",.095)
	shutter=StaticBody3D.new()
	leafpivot.add_child(shutter)
	shutter.collision_layer=0
	shutter.collision_mask=0
	var slab=ConcavePolygonShape3D.new()
	slab.backface_collision=true
	slab.set_faces(blade.mesh.get_faces())
	var shape=CollisionShape3D.new()
	shape.shape=slab
	shutter.add_child(shape)
	leafpivot.hide()
	hoop(Vector3.ZERO,.274,.039,pale,hinge)
	for sgn in [-1,1]:
		rod(Z*(sgn*.29),Z*(sgn*.38)+Y*.11,.048,elm,hinge)
		rod(-Y*.06,X*(sgn*.37),.035,gold,hinge)
	rod(-Y*.21,Vector3.ZERO,.081,sepia,hinge)
	sparkle=C.lamp(hinge,"LeafPin",Y*.11,Color("#ffcb80"),.42,.96)
	adjust_hardware()
func adjust_hardware():
	socket=bottom.lerp(top_stop,level)
	if lifting:
		carriage.position=Vector3(rack.x,socket.y,rack.z)
		connecting(link_a,carriage.position,socket-Y*.036)
		connecting(link_b,carriage.position-Y*.56,socket-Y*.05)
		connecting(cable,carriage.position+Z*.21+X*.12,Vector3(rack.x+.12,top_stop.y+.27,rack.z+.21))
	handle.rotation.z=lever_angle if lifting else rot
	leafpivot.position=socket
	leafpivot.rotation.z=rot
	hinge.position=socket
	hinge.rotation.z=rot
	shutter.force_update_transform()
func sun_line(a,b,r):
	if chapter==3:
		# Rays through the broken boards follow the same angle as the sun.
		a=b-Vector3(-.005,-1.,.092)*(a.y-b.y)
	var beam=shaft(a,b,r if chapter==2 else .39)
	var hit=group(b)
	if chapter==3:
		beam.material_override.shader=preload("res://shaders/noon_dust.gdshader")
		sample_lines.append([a,b,beam,hit])
		return
	var dot=peak(-Y*.048,.12,r*.72,lit,6,hit)
	var glow=hoop(Y*.008,.115,.016,lit,hit)
	if chapter==2:glow.rotation.z=PI*.5
	C.lamp(hit,"Sunfleck",Y*.08,Color("#ffc260"),.52,1.42)
	sample_lines.append([a,b,beam,hit])
func beams(dt):
	water_step(dt)
	holdoff=maxf(0.,holdoff-dt)
	if winching:crank(dt)
	grip_pose(dt)
	var count=0
	for ray in sample_lines:
		var hit=C.cast(ray[0],ray[1],get_world_3d(),2)
		var end=ray[1]
		if not hit.is_empty():
			end=hit.position
			count+=1
		ray[2].position=(ray[0]+end)*.5
		ray[2].scale.y=ray[0].distance_to(end)/ray[0].distance_to(ray[1])
		ray[3].visible=hit.is_empty()
	blocked=count
	var was=darkness
	darkness=mounted and blocked==sample_lines.size()
	if darkness and not was:sound("sfx_paper_peek_chime",-16.)
	sparkle.light_energy=.1 if mounted else .32+.07*sin(elapsed*2.3)
	wheel_light.light_energy=.57 if winching else .32
func can_touch():
	return (not lifting or socket.y-bottom.y<.42) and near(socket-Y*1.06,1.32,.53) and hero.grounded
func by_wheel():
	return near(handle.position-Y*(1.01 if lifting else .68),1.28,.52) and hero.grounded
func set_mount(state):
	if not can_touch() or state==mounted:return false
	if state and (carried!=4 or not wet):return false
	if not state and hand_blocked():return false
	mounted=state
	leafpivot.visible=state
	shutter.collision_layer=2 if state else 0
	shutter.force_update_transform()
	contact_time=.42
	fingers=socket
	equip(0 if state else 4,not state)
	sound("sfx_item_place" if state else "sfx_item_pickup")
	return true
func take_mount():
	return set_mount(false)
func manipulate():
	if carried==4 and can_touch():
		if not wet:feedback("荷叶还卷着，叶柄扣不住。")
		elif set_mount(true) and not lifting:hold(true)
		return true
	return false
func grip(points):
	var path=[]
	var origin=hero.position
	for p in points:
		path.append([p,maxf(.21,p.distance_to(origin)/2.1),.0])
		origin=p
	hero.start_path("climb",path)
	sound("sfx_paper_bend")
func hold(state):
	if state:
		if not by_wheel() and (lifting or not can_touch()):return
		if not lifting and not mounted:return
		hero.velocity=Vector3.ZERO
		hero.jump_buffer=0.
		var aim=handle.position-hero.position
		hero.model.rotation.y=atan2(aim.x,aim.z)
	if not state and winching and pilot==null:holdoff=.14
	winching=state
	sound("sfx_item_pickup" if state else "sfx_item_place",-18.)
func crank(dt):
	if not hero.grounded or (not by_wheel() and (lifting or not can_touch())):
		hold(false)
		return
	var up=-walk_test.z if pilot!=null else float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S))
	var twist=walk_test.x if pilot!=null else float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))
	var old=level
	var prior=rot
	if lifting:
		level=clampf(level+dt*up*high_speed/(top_stop.y-bottom.y),0.,1.)
	var clearance=asin(clampf((socket.y-.14)/(1.69 if chapter==2 else 1.42),0.,1.))
	var bound=minf(PI*.5,clearance) if lifting else PI*.5
	rot=clampf(rot+twist*dt*1.24,-bound,bound)
	lever_angle-=(level-old)*(top_stop.y-bottom.y)*1.8+(rot-prior)
	if prior!=rot or old!=level:
		adjust_hardware()
		if elapsed-last_move>.32:
			sound("sfx_paper_touch",-25.)
			last_move=elapsed
# The character keeps both feet planted and reaches successive spokes on the rotating rim.
func grip_pose(dt):
	grip_weight=move_toward(grip_weight,1. if winching else .0,dt*6.5)
	contact_time=maxf(.0,contact_time-dt)
	if hero.green_launch or not hero.action.is_empty() or (grip_weight<=.0 and contact_time<=.0):return
	var rig=hero.actor.active_rig()
	if rig!=hero.hands.rig:return
	if winching:prop.visible=false
	var toward=handle.position-hero.position if grip_weight>.0 else fingers-hero.position
	hero.model.rotation.y=lerp_angle(hero.model.rotation.y,atan2(toward.x,toward.z),minf(dt*17.,1.))
	for side in [".L",".R"]:
		var use_weight=grip_weight if grip_weight>0 else sin(PI*contact_time/.42)*.94
		var signx=-1. if side==".L" else 1.
		if hero.position.z<handle.position.z:signx=-signx
		var target=fingers+X*signx*.067
		if grip_weight>.0:
			var u=handle.rotation.z
			var phase=u-roundf(u/(PI/3.))*(PI/3.)
			var step=sin(3.*phase)
			target=handle.position+Vector3(signx*bar_r*.65,.11+signx*bar_r*.33*step,.15)
		hero.hands.overlay_on(rig,"Chime_Sway_5Way",0.,side,use_weight)
		hero.hands.reach_pin(side,target,use_weight)
func movement():
	if winching:return Vector3.ZERO
	if holdoff>.0:
		if super.movement().length()>.0:return Vector3.ZERO
		holdoff=.0
	return super.movement()
func recover(msg="回到最近的落脚处。"):
	if winching:hold(false)
	super.recover(msg)
func select_slot(slot):
	if winching:return
	super.select_slot(slot)
func press(k):
	if winching and not shade.visible and not won:
		if k==KEY_E:
			hold(false)
			return
		if k in [KEY_1,KEY_2,KEY_3,KEY_SPACE,KEY_T,KEY_R,KEY_Q,KEY_G,KEY_F]:return
	if k==KEY_R and not shade.visible and not folding and not lifting and not winching and mounted and can_touch() and not won:
		set_mount(false)
		return
	super.press(k)
func interact_here():
	var act=world_action()
	if act.is_empty() and hero.grounded and not won:
		if carried==4 and near(bottom-Y*1.1,1.55,.52) and not can_touch():
			feedback("叶夹还太高，木柱下有个手轮。",2.2)
			return
		if variant==2 and near(rack-Y*3.07,2.97,.52):
			feedback("夹子卡在矮岩上，要站到岩顶才够得着。",2.2)
			return
	if act.size()>0:
		match act[0]:
			"winch":
				hold(true)
				return
	super.interact_here()
func close_to_crank():return by_wheel() and (hero.position-handle.position+Y*1.01).length()<.83
func stage_action():
	if carried==5 and near(vine_start,1.43,.65):return ["grip","抓住藤身"]
	if carried==4 and not mounted and can_touch():return ["mount","把荷叶扣上叶架"]
	if not lifting:
		if mounted and can_touch():return ["winch","握住转柄"]
	else:
		if mounted and can_touch() and (not by_wheel() or hero.position.distance_to(socket)<hero.position.distance_to(handle.position)):return ["unmount","取回荷叶"]
		if by_wheel():return ["winch","握住手轮"]
	return []
func prompt_parts():
	if won or folding or shade.visible:return []
	if winching:
		var note="已遮住" if darkness else "调角度"
		if lifting:
			if not mounted and socket.y-bottom.y<.42:return [["E","松手"],["W / S","升降"],["A / D","调角度"]]
			return [["W / S","升降"],["A / D",note],["E","松手"]]
		return [["A / D",note],["E","松手"]]
	var parts=super.prompt_parts()
	if parts.is_empty() and hero.grounded:
		if darkness and carried==0 and near(vine_start,1.72,.61) and black:parts.append(["H","查看暗纸线索"])
	if not lifting and mounted and can_touch() and not shade.visible and not won:parts.append(["R","取回荷叶"])
	return parts
func ledge_water():
	return still_water() or on_fast_bank()
