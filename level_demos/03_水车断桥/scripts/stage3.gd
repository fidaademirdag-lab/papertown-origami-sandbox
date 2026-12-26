extends "res://scripts/shade.gd"
var wheel
var brake
var ivy
var ripe
var greens
var chute
var axle
var vent_fly
var vent_light
var speed=.91
var braked=false
var loaded=false
var burst=false
var sprouted=false
var stalled=false
var tension=0.
var lever=0.
var natural=1.57
var bounce_lost=false
var mark
var spot
var shone=false
var fall
var streams=[]
var gleam
var display=0.
func set_up():
	chapter=3
	title="水车断桥"
	objective="越过被踩断的桥，抵达对岸的检修台。"
	controls="提灯在手时 T 开合灯罩，G 放下。放下或放飞后，左岸值守灯能补火纸。\n停下水车可摘绿叶，藤蔓长成后可摘暗叶。折完就能再采一张原纸。\n船和荷叶都可下水。静水里空手按 E 捞回，急流会冲走它们。\n手轮旁 E 握住或松开，W/S 升降，A/D 调角。黑蛙抓藤后按 W 或 D 前进。"
	checkpoint=Vector3(-6.12,.02,.04)
	carried=1
	cam_dist=16.05
	pitch=.26
	landscape(false,3)
	daylight(true)
	platform(-14.,-.7,0.,0.,6.,-5.,"#b19572","#537879")
	platform(4.9,13.7,2.63,0.,5.3,-5.,"#91ae73","#636d78")
	sea.position.y=-.985
	sea.material_override=water_paper(true)
	rush_lines(Vector3(2.10,-.89,-.79),5.62,11.,61)
	rush_lines(Vector3(-11.57,-.19,2.82),1.94,4.34,22)
	basin=Vector3(-5.88,.045,2.16)
	# A rounded shore follows the rock ring, without a rectangular mesh poking past it.
	var bay=SurfaceTool.new()
	bay.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 18:
		var a=PI*j/18.
		var b=PI*(j+1)/18.
		var left=Vector3(-5.87+1.775*cos(a),.016,1.59+2.62*sin(a))
		var right=Vector3(-5.87+1.775*cos(b),.016,1.59+2.62*sin(b))
		for point in [Vector3(-5.87,.016,1.59),left,right]:bay.add_vertex(point)
	for point in [Vector3(-7.645,.016,1.138),Vector3(-4.095,.016,1.138),Vector3(-4.095,.016,1.59),Vector3(-7.645,.016,1.138),Vector3(-4.095,.016,1.59),Vector3(-7.645,.016,1.59)]:bay.add_vertex(point)
	bay.generate_normals()
	C.mesh(self,"StillInlet",Vector3.ZERO,bay.commit(),water_paper())
	for i in 14:
		var t=PI*i/13.
		var p=Vector3(-5.87+1.87*cos(t),-.36,1.59+2.69*sin(t))
		crag(p,Vector3(.61,.50+.19*randf(),.59),["#8c8a84","#b9af9d","#999692"][i%3])
		if i in [2,4,10,12]:bush(p+Y*.51,.89)
	for i in [-1,1]:
		crag(Vector3(-5.87+i*1.7,-.18,1.28),Vector3(.49,.34,.46),"#aaa18d")
		still_ring(Vector3(-5.87+i*.86,.016,2.67),.24)
	C.lamp(self,"Eddy",Vector3(-5.92,.83,2.89),Color("#7ceed5"),.15,2.73)
	for i in 4:
		var pad=Vector3(-6.69+i*.36,.05,3.22+sin(float(i)*1.94)*.21)
		var lotus_pad=lotus(self,.20+randf()*.14)
		lotus_pad.position=pad
		lotus_pad.scale.y=.25
	marker(Vector3(6.9,2.63,-.66))
	house(Vector3(8.79,2.59,-3.85),1.9)
	pine_tree(Vector3(12.01,2.57,-3.48),5.74)
	pine_tree(Vector3(12.83,2.63,.21),3.04)
	pine_tree(Vector3(5.85,2.57,-4.81),4.25)
	pine_tree(Vector3(-13.19,-.06,-4.76),5.71)
	pine_tree(Vector3(-9.96,-.06,-5.26),4.62)
	for j in 4:
		bush(Vector3(10.34+float(j)*.67,2.63,1.84),.98)
		bush(Vector3(-10.26+.27*j,0.,1.9),.74)
	rail(-13.8,-.94,-2.85)
	rail(5.2,11.7,-2.46,2.63)
	for j in 20:
		var x=-12.8+.624*j
		box(Vector3(x,.005,.0),Vector3(.59,.032,1.11),["#bb865c","#c99967","#d5a778"][j%3])
	for j in 3:
		if j==1:continue
		var a=-13.84 if j==0 else -10.53
		var b=-12.64 if j==0 else -9.41
		rail(a,b,2.68)
	# Overhead broken roadway. Back edge stays behind the camera-facing cutaway.
	for bank in [[-14.,.36],[1.95,7.91]]:
		var a=bank[0]
		var b=bank[1]
		var amount=ceili((b-a)/.52)
		for j in amount:
			var u=lerpf(a,b,(j+.5)/amount)
			if absf(u-1.15)<1.98:
				var d=absf(u-1.15)
				var tier=box(Vector3(u,5.66-.18*(1.92-d),-.74),Vector3(.49,.21,2.08),pale if j%2==0 else elm)
				tier.rotation.z=signf(u-1.15)*(.23 if d<1.4 else .13)
				tier.rotation.x=rng.randf_range(-.34,.28)
			else:box(Vector3(u,5.66,-.74),Vector3(.5,.23,2.08),elm if j%2 else pale)
		for z in [-1.53,.09]:
			box(Vector3((a+b)/2.,5.35,z),Vector3(b-a,.27,.22),sepia)
		rail(a,b,-1.65,5.75)
	for x in [-12.1,-4.5,6.12]:
		box(Vector3(x,2.,-1.6),Vector3(.38,6.8,.32),sepia)
		for signx in [-1.,1.]:
			rod(Vector3(x,3.74,-1.6),Vector3(x+signx*1.5,5.33,-1.6),.128,elm)
		for j in 3:box(Vector3(x,3.03+j*.142,-1.6),Vector3(.41,.068,.37),pale)
	for r in [-1.,1.]:
		var plank=box(Vector3(1.14+r*.82,5.14,-.36),Vector3(.28,1.06,1.35),mat_wood_paper)
		plank.rotation.z=r*.39
		plank.rotation.x=.19
		box(Vector3(1.16+r*.93,6.11,-1.6),Vector3(.14,.98,.15),elm)
		rod(Vector3(1.17+r*.93,6.56,-1.6),Vector3(1.18+r*.54,6.20,-1.56),.06,sepia)
	for j in 11:
		var pos=Vector3(-1.03+.74*rng.randf(),5.39,rng.randf_range(-1.58,.14))
		rod(pos,pos+Vector3(rng.randf_range(.23,.85),-.52,0),.057,pale)
	build_wheel()
	stone(Vector3(-8.46,.004,1.58),true)
	marker(Vector3(-13.53,0.,-.5))
	vine_start=Vector3(-1.47,.02,.05)
	ivy=stem([Vector3(-4.07,.04,-.71),Vector3(-3.73,1.18,-.64),Vector3(-3.25,1.36,-.58),Vector3(-2.22,.91,-.42),Vector3(.16,.92,-.09),Vector3(2.11,1.41,0),Vector3(3.46,1.92,0),Vector3(4.96,2.52,0)],.183,false)
	# The ratchet, rebound and sunlight are solved here. The original component draws the coiling paper.
	ivy.set_physics_process(false)
	ivy.current_length=natural
	ivy.curl_amount=.12
	ivy.enable_tendrils=false
	var branch=Vector3(-3.27,1.11,-.66)
	ripe=group(branch)
	for j in 3:
		twig(Vector3.ZERO,1.09-j*.18,(j-1)*.95,ripe,"#594275")
	rod(Vector3.ZERO,Y*1.04,.024,"#f8bae6",ripe)
	ripe.hide()
	mark=hoop(Vector3(-3.86,.056,-.72),.56,.027,pale)
	spot=C.lamp(self,"Coil",Vector3(-3.9,1.54,-.3),Color("#ffa750"),.1,2.8)
	gleam=C.lamp(self,"Ink",Vector3(-3.14,1.46,-.25),Color("#dda1fa"),.0,2.05)
	apparatus(Vector3(-1.94,0,-2.04),Vector3(-.98,1.10,.17),Vector3(3.24,4.01,.17))
	for k in [-1.,0.,1.]:
		sun_line(Vector3(1.21+k*.26,5.53,-.26+k*.21),Vector3(1.19+k*.37,1.2,.14+k*.29),.163 if k!=0. else .208)
func build_wheel():
	axle=Vector3(-9.32,1.85,-1.54)
	wheel=group(axle)
	for z in [-.44,.44]:
		for r in [1.94,2.135]:
			var tire=hoop(Z*z,r,.11,elm if r<2. else sepia,wheel)
			tire.rotation.x=PI*.5
		for j in 12:
			var phi=TAU*j/12.
			var f=Vector3(cos(phi),sin(phi),0)
			rod(Z*z,f*2.+Z*z,.093,pale if j%2 else elm,wheel)
			rod(f*.44+Z*z,(f*1.22).rotated(Z,.5)+Z*z,.051,sepia,wheel)
	for j in 24:
		var phi=TAU*j/24.
		var f=Vector3(cos(phi),sin(phi),0)
		var board=box(f*2.15,Vector3(.47,.115,1.07),pale if j%2 else elm,0,wheel)
		board.rotation.z=phi+.15
		rod(f*2.+Z*.42,f*2.+Z*.66,.043,gold,wheel)
	rod(Z*-.89,Z*1.07,.33,sepia,wheel,10)
	rod(Z*.98,Z*1.16,.22,elm,wheel,8)
	for j in 2:
		rod(axle+Z*.87,axle+Vector3((-1 if j else 1)*.76,-1.9,.93),.128,elm)
	greens=group(Vector3.ZERO,wheel)
	for j in 24:
		var phi=TAU*j/24.
		var f=Vector3(cos(phi),sin(phi),0)
		var g=Vector3(cos(phi+TAU/24.),sin(phi+TAU/24.),0)
		rod(f*2.139+Z*.69,g*2.139+Z*.69,.062,pine,greens)
		twig(f*2.139+Z*.69,.58 if j%3 else .74,phi-1.38,greens,"#90ba43" if j%2 else "#4f9a48")
	brake=group(Vector3(-5.95,1.9,-.63))
	rod(Vector3(-1.22,0,0),Vector3(2.52,0,0),.113,"#a34a33",brake)
	box(Vector3(-1.12,0,0),Vector3(.32,.57,.38),elm,0,brake)
	box(Vector3(2.44,0,0),Vector3(.38,.39,.4),pale,0,brake)
	rod(brake.position-Z*.48-Y*1.89,brake.position-Z*.48+Y*.23,.15,sepia)
	rod(brake.position-Z*.62,brake.position+Z*.14,.16,pale)
	for j in 8:
		var v=Vector3(-11.57+rng.randf_range(-.18,.18),-1.3,-1.56+.12*j)
		streams.append(rod(v,v+Vector3(-.13,6.56,0),.12,"#97e2df99"))
	box(Vector3(-12.36,5.12,-1.57),Vector3(1.67,.26,1.08),elm)
	for j in 9:streams.append(hoop(Vector3(-11.57+rng.randf_range(-.72,.69),-.24,rng.randf_range(.71,2.54)),.14,.018,"#b5fbff"))
func focus():
	return Vector3(clampf(hero.position.x*.87+1.22,-6.77,7.45),clampf(2.6+hero.position.y*.58,2.5,4.5),0.)
func hazard():return hero.position.y<-.82
func ground_at(p):
	if absf(p.x+11.575)<.965 and absf(p.z)>.55:return false
	if absf(p.x+5.87)<1.77 and p.z>1.14:return false
	return p.x<-.7 or p.x>4.9
func can_pluck():
	return near(Vector3(-7.57,0,-.78),1.47) or near(Vector3(-9.22,0,-.57),1.64)
func harvest_point(action):
	if action=="ink" and sprouted and not black:return ripe.to_global(Vector3(.01,.82,.07))
	if action!="pluck" or green or absf(speed)>.06:return null
	# Aim at the nearest real leaf on the stationary wheel.
	var target=hero.position+Y*1.12
	var best=INF
	var point=null
	for child in greens.get_children():
		if child is MeshInstance3D:continue
		var tip=child.to_global(Vector3(0,.32,.08))
		var d=tip.distance_squared_to(target)
		if d<best:
			point=tip
			best=d
	return point
func stage_take():
	if can_pluck():
		if green:feedback("绿木库已满")
		elif absf(speed)>.06:feedback("轮缘还在转，叶柄抓不稳。")
		elif stash_raw(7):
			greens.scale=Vector3(.91,.91,1.)
			create_tween().tween_property(greens,"scale",Vector3.ONE,.77)
		return true
	if sprouted and near(ripe.position,1.48,1.54):
		if stash_raw(8):ripe.scale=Vector3.ONE*.16
		return true
	return take_mount()
func stage_use():
	if carried==2:
		if hero.position.z<.62 and hero.position.z> -2.12:
			feedback("头顶是桥板。挪到开阔处再放飞。")
			return true
		vent_fly=group(hero.position+Y*1.01)
		flying_lantern(vent_fly,1.4)
		vent_light=Light.new()
		vent_light.effective_range=2.12
		vent_fly.add_child(vent_light)
		C.lamp(vent_fly,"Glow",Vector3.ZERO,Color("#ffb64a"),3.2,4.)
		equip(0)
		sound("sfx_origami_pop_fire")
		return true
	if manipulate():return true
	if carried==5:
		if near(vine_start,1.57) and ivy.current_length>ivy.max_length-.15 and darkness:
			grip([Vector3(-1.33,1.08,-.25),Vector3(.16,1.09,-.09),Vector3(2.11,1.58,0),Vector3(3.46,2.09,0),Vector3(4.57,2.78,0),Vector3(5.47,2.78,0)])
		else:feedback("黑蛙试着伸出前爪。")
		return true
	return false
func stage_step(dt):
	if is_instance_valid(vent_fly):
		vent_fly.position.y+=1.55*dt
		vent_fly.rotation.y+=dt*.44
		if vent_fly.position.y>9.1:
			vent_fly.queue_free()
			vent_fly=null
			feedback("孔明灯已经飞远。靠近左岸的值守灯可以补领火纸。",3.3)
	beams(dt)
	var old=ivy.current_length
	var tip=ivy._path_3d.to_global(ivy._path_3d.curve.sample_baked(minf(natural,old)))+Y*.075
	var from_lamp=hero.watch_light.sample_point(tip,get_world_3d().direct_space_state).lit if carried==1 else false
	if carried==2:from_lamp=prop.global_position.distance_to(tip)<2.04
	if is_instance_valid(vent_fly):from_lamp=from_lamp or vent_light.sample_point(tip,get_world_3d().direct_space_state).lit
	for body in lamps:
		from_lamp=from_lamp or body.get_child(0).sample_point(tip,get_world_3d().direct_space_state).lit
	var was=braked
	if from_lamp and not sprouted:
		if burst:burst=false
		ivy.current_length=move_toward(old,.34,dt*3.6)
		if ivy.current_length<.38:
			tension=minf(1.,tension+dt*1.67)
			if tension>=.99 and not loaded:
				loaded=true
				sound("sfx_paper_crease_iron")
		else:tension=0.
	else:
		if loaded and not sprouted:
			loaded=false
			burst=true
			stalled=false
			sound("sfx_origami_pop_water")
		tension=0.
		var limit=natural
		if sprouted:limit=ivy.max_length if darkness else 5.12
		if burst:limit=ivy.max_length if darkness else 5.12
		if sprouted and from_lamp:limit=.34
		ivy.current_length=move_toward(old,limit,dt*(4.22 if burst else 2.12))
		if burst and not darkness and ivy.current_length>=5.11:
			stalled=true
			burst=false
			sound("sfx_paper_undo")
		if burst and ivy.current_length>=ivy.max_length-.034:
			burst=false
			sprouted=true
			ripe.show()
			ripe.scale=Vector3.ONE*.005
			sound("sfx_paper_peek_chime")
	if sprouted:ripe.scale=ripe.scale.lerp(Vector3.ONE,minf(1.,dt*6.))
	var curl=ivy.curl_amount
	ivy.curl_amount=move_toward(curl,1. if from_lamp else (.43 if not darkness and sprouted else 0.),dt*3.45)
	if absf(ivy.curl_amount-curl)>.0001 or absf(ivy.current_length-old)>.0001 or elapsed<.07:
		ivy._rebuild_vine_mesh()
	ivy._shader_mat.set_shader_parameter("lit_intensity",.76 if from_lamp else .0)
	ivy._shader_mat.set_shader_parameter("curl_intensity",ivy.curl_amount)
	braked=ivy.current_length<1.08
	lever=move_toward(lever,1. if braked else 0.,dt*3.58)
	brake.rotation.z=lerpf(-.131,-.54,lever)
	if was!=braked:sound("sfx_door_latch_open")
	speed=move_toward(speed,0. if braked else .91,dt*1.33)
	wheel.rotation.z-=dt*speed
	spot.light_energy=tension*(.93+.22*sin(11.*elapsed))
	gleam.light_energy=.85 if sprouted else 0.
	mark.scale=Vector3.ONE*(1.+.08*tension*sin(elapsed*14.))
	for j in range(8,streams.size()):
		streams[j].scale=Vector3.ONE*(.86+.4*sin(elapsed*5.+j))
	if hero.action=="climb" and (not darkness or ivy.current_length<ivy.max_length-.25):
		hero.break_grip("light")
	if hero.grounded and hero.position.x>6.48 and hero.position.y>2.48:succeed()
func hint():
	if sprouted:
		if carried==5:return "拿着黑蛙走到近岸的藤身旁按 E，按住 W 或 D 爬过河。"
		if black:return "先腾出手，到石台把暗纸折成黑蛙。"
		return "刹杆下方长出了深紫色的新叶，按 E 摘下。"
	if fire_mode==0:return "左岸木栈道尽头的值守灯能补火纸。"
	if carried==9:return "把火纸带到石台，折一盏提灯。"
	if mounted:
		if not darkness:return "桥板之间漏进了光。升降并转动荷叶，让叶影盖住藤尖的去路。"
		if not loaded:return "让提灯把藤卷紧，等根部发亮后再释放它。"
		return "移开藤根旁的灯，或者按 T 合上灯罩。"
	if floating_form(4):return "腾出手，回到静水湾捞起荷叶。"
	if carried==4:
		if not wet:return "把荷叶放进栈道旁的静水湾，等它展开，再捞起。"
		return "在手轮前按 E 握住，按 S 降到岸边，松手后去叶夹旁装叶。"
	if green:return "到水车旁的石台折荷叶，手里的其他模型要先放下。"
	if not braked:return "顺着轮缘的长刹杆找下去，什么东西正顶住它？"
	if lamps.is_empty():return "你一走，光也跟着走。提灯可以留在地上。"
	return "水车慢下来了，去轮缘边按 E 摘叶。"
func stage_action():
	var main=super.stage_action()
	if sprouted and near(ripe.position,1.34,1.54) and (hero.position.x< -2.58 or main.is_empty()):return ["ink","摘暗叶"]
	if not main.is_empty():return main
	if can_pluck() and (hero.position.z<.29 or desk_id()<0 or recipes().is_empty()):return ["pluck","摘绿叶"]
	return []
func still_water():
	var p=hero.position
	return absf(p.y)<.5 and p.z>.12 and absf(p.x+5.87)<2.33 and p.z<3.94
func water_edge():
	return Vector3(clampf(hero.position.x,-6.98,-4.76),.043,clampf(hero.position.z+.66,1.84,3.17))
func on_fast_bank():
	var p=hero.position
	# Full length of both banks, including the rear end of the wheel race and the high bank.
	if absf(p.y-2.63)<.47:return p.x<6.02 and p.x>4.48
	if absf(p.y)>.48:return false
	return (p.x> -1.82 and p.x<-.32) or absf(p.x+11.575)<1.67
func can_refill():
	return near(Vector3(-13.35,0,-.5),1.68)
