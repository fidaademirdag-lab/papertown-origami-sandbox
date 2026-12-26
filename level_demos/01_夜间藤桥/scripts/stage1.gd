extends "res://scripts/waterway.gd"
var vines=[]
var braid=[]
var floors=[]
var hook
var stair
var stairbody
var flame
var fly
var sky=false
var released=false
var latched=false
var progress=0.
var since=0.
var arc
var fear=[0.,0.]
var woven_stock={}
func weave(a,b,r,c,deck):
	if not woven_stock.has(c):
		var mat=folded(Color(c))
		mat.shader=preload("res://shaders/woven.gdshader")
		woven_stock[c]=mat
	return rod(a,b,r,woven_stock[c],deck)
func lit_root(j):
	var anchor=Vector3(1.63*(-1. if j==0 else 1.),.066,0.)
	var power=0.
	var sources=[hero.watch_light,flame if sky else null]
	for body in lamps:sources.append(body.get_child(0))
	for light in sources:
		if not is_instance_valid(light) or not light.is_active or not light.is_visible_in_tree():continue
		var d=light.global_position.distance_to(anchor)
		if d<light.effective_range:
			power=maxf(power,1.-smoothstep(.82,light.effective_range+.23,d))
	if carried==2:power=maxf(power,1.-smoothstep(.93,2.18,prop.global_position.distance_to(anchor)))
	return power
func ripple(dt):
	for j in 2:
		fear[j]=lerpf(fear[j],lit_root(j),1.-exp(-dt*8.5))
	for mat in woven_stock.values():
		mat.set_shader_parameter("root_left",fear[0])
		mat.set_shader_parameter("root_right",fear[1])
func set_up():
	chapter=1
	title="夜间藤桥"
	objective="前往峡谷对岸亮着灯的高屋。"
	controls="提灯在手，T 开合灯罩，G 放下。走回灯旁按 G 拿起。\n孔明灯拿在手里时，E 会立即放飞。放飞后无法回收。\n火纸不能放进背包。值夜亭能补给用掉的火纸。\n木纸能折绿蛙、荷叶和船。在河岸按 E 放船或荷叶入水，它们会落进急流。"
	green=true
	checkpoint=Vector3(-8.25,.02,0)
	carried=1
	pitch=.25
	cam_dist=15.7
	landscape(true,1)
	platform(-14.,-6.,0.,0.,5.,-5.,"#c49b70","#575375")
	platform(-1.55,1.55,0.,0.,3.8,-5.,"#ccbbac","#646987")
	platform(6.,14.,0.,0.,5.,-5.,"#bfa680","#555e76")
	platform(7.,14.,5.40,0.,4.9,0.,"#d6a370","#735668")
	for side in [-1.,1.]:
		rail(side*6.15,side*13.2,-2.36,5.40 if side>0 else 0.)
		var ground=5.34 if side>0. else -.06
		for data in [[7.95,4.66,3.97],[12.82,3.95,5.23],[13.21,1.25,3.12]]:
			pine_tree(Vector3(side*data[0],ground,-data[1]),data[2])
		for j in 3:bush(Vector3(side*(11.77+.57*j),ground+.06,1.76),.88)
		var sx=side*1.4
		var wire=stem([Vector3(sx,-.145,0),Vector3(side*6.2,-.145,0)],.135)
		wire.grow_speed=3.85
		wire.retract_speed=7.5
		vines.append(wire)
		var deck=group(Vector3(sx,-.115,0))
		braid.append(deck)
		for track in [-1,1]:
			for r in 29:
				var q=r*.17
				var o=q+.172
				var z=track*.8
				weave(Vector3(side*q,.054*sin(q*8.),z),Vector3(side*o,.054*sin(o*8.),z),.082,"#654974",deck)
				weave(Vector3(side*q,.04*cos(q*8.),z+.07*sin(q*8.)),Vector3(side*o,.04*cos(o*8.),z+.07*sin(o*8.)),.037,"#c98fa0",deck)
		for r in 33:
			var q=r*.147
			weave(Vector3(side*q,0,-.8),Vector3(side*(q+.1),0,.8),.076,["#806280","#544667","#58476b"][r%3],deck)
		floors.append(C.blocker(self,"WovenBridge",Vector3(side*3.77,-.096,0),Vector3(4.7,.14,1.74),1))
		for r in 2:
			var col=Vector3(side*(1.29 if r==0 else 6.21),0.,-1.28)
			box(col+Y*.35,Vector3(.21,.76,.21),elm)
			lamp(col+Y*.89,self,.68)
	house(Vector3(-10.67,0,-1.47),1.31)
	house(Vector3(9.83,5.40,-1.71),1.41)
	marker(Vector3(7.68,5.40,-.56))
	C.lamp(self,"Hearth",Vector3(-9.93,1.28,.76),Color("#ff8b3a"),2.6,4.)
	for side in [-1.,1.]:
		for z in [-1.18,1.18]:
			box(Vector3(side*6.23,.54,z),Vector3(.27,1.09,.27),mat_wood_paper,0,self,.025)
		for j in 3:box(Vector3(side*(6.35+j*.35),.026,0),Vector3(.33,.07,2.02),mat_wood_paper,0,self,.018)
	for j in 3:hoop(Vector3(0,.015+j*.014,0),.97-j*.13,.015,"#b48963")
	for j in 7:box(Vector3(-.8+.26*j,.024,0),Vector3(.019,.012,1.62),"#a28267")
	for p in [Vector3(1.01,.106,.94),Vector3(1.01,.106,-.94)]:box(p,Vector3(.44,.23,.16),elm)
	# Dispatch frame, built behind the path so that the overhead live tip is visible.
	for x in [.28,6.95]:
		rod(Vector3(x,-.16,-1.53),Vector3(x,8.82,-1.53),.13,sepia)
		rod(Vector3(x,7.43,-1.53),Vector3(x+(1.15 if x<1 else -1.15),8.54,-1.53),.095,pale)
	box(Vector3(3.56,8.52,-1.54),Vector3(7.29,.24,.27),elm)
	rod(Vector3(1.,8.52,-1.59),Vector3(1.,8.52,.25),.11,pale)
	for j in 10:
		var pos=Vector3(.55+j*.69,8.45,-1.5)
		var s=group(pos)
		poly([Vector3.ZERO,Vector3(.36,0,0),Vector3(.19,-.42,0)],["#eed491","#dc6753","#7bc6b6"][j%3],s)
	hook=stem([Vector3(1.06,8.62,0),Vector3(1.04,6.83,0),Vector3(.87,5.81,0),Vector3(1.28,5.66,0),Vector3(1.61,6.11,0)],.121,true)
	stone(Vector3(-7.36,.005,-1.29))
	stone(Vector3(0.,.01,1.178))
	# A deep-cut river with folded, overlapping strata and a bridge pier anchored below.
	for side in [-1.,1.]:
		var face=side*6.
		# The front of the cliffs is a set of folded retaining walls, cut at different depths.
		for j in 3:
			var h=[-2.04,-3.17,-4.31][j]
			var x=side*[7.53,10.14,12.60][j]
			var half=(h-foot_y)*.5
			var z=[3.74,4.02,4.42][j]
			var trim=mat_plinth if j%2==0 else mat_stone_trim
			box(Vector3(x,foot_y+half,z),Vector3(2.8,half*2.,1.45),trim,0,self,.086)
			box(Vector3(x,h-.06,z),Vector3(2.94,.27,1.52),mat_cream_wall,0,self,.035)
			pine_tree(Vector3(x+side*.27,h+.08,z+.06),2.83-j*.23)
			if j!=1:pine_tree(Vector3(x-side*.77,h+.07,z+.34),1.54)
		for x in [6.46,10.44,13.62]:
			var p=Vector3(side*x,-.48,3.31)
			box(p-Y*2.49,Vector3(.46,5.02,.44),mat_stone_trim,0,self,.042)
			box(p-Y*.28,Vector3(.78,.37,.62),mat_plinth,0,self,.045)
		for z in [-4.82,-1.96,1.77]:
			var p=Vector3(side*5.92,-.38,z)
			box(p-Y*2.54,Vector3(.47,5.09,.57),mat_stone_trim,0,self,.044)
			box(p-Y*1.06,Vector3(.61,.25,.69),mat_plinth,0,self,.035)
		for z in [-1.32,1.32]:
			rod(Vector3(face,.02,z),Vector3(face+side*.67,-2.6,z),.084,sepia)
			rod(Vector3(face,.02,z),Vector3(face-side*.55,-.25,z),.078,elm)
	# The stone pier makes the actual drop legible even at table scale.
	for y in [-.43,-.67,-3.79,-4.52]:
		box(Vector3(0,y,0),Vector3(3.29,.13,3.96),mat_stone_trim,0,self,.03)
	for j in 7:
		var x=-4.76+1.39*j
		if absf(x)<1.95:continue
		rod(Vector3(x,-4.946,1.3),Vector3(x+.13,-4.946,3.82),.022,"#86c9d8")
	hook.retract_speed=3.6
	hook.grow_speed=1.45
	stair=group(Vector3(7.10,5.40,0))
	var len=Vector3(6.20,5.40,0).length()
	for z in [-.76,.76]:
		box(Vector3(-len/2.,-.115,z),Vector3(len,.23,.13),sepia,0,stair)
		box(Vector3(-len/2.,.026,z),Vector3(len,.035,.16),pale,0,stair)
	for j in 26:
		var plank=box(Vector3(-(j+.5)*len/26.,-.035,0),Vector3(len/26.-.012,.12,1.6),pale if j%2 else elm,0,stair)
		plank.rotation.z=-.42
	stair.rotation.z=-.103
	stair.scale.x=(6.2/Vector2(6.2,5.4).length())
	stairbody=C.ramp(self,"Ramp",Vector3(.90,.01,0),Vector3(6.78,5.424,0),1.72,.44)
	stairbody.collision_layer=0
	arc=group()
	for j in 10:
		var unit=peak(Vector3(0,.53*j,0),.06,.036,lit,4,arc)
	arc.visible=false
func ground_at(pos):
	return absf(pos.x)<1.48 or absf(pos.x)>6.07
func focus():
	var x=clampf(hero.position.x*.68+1.58,-4.9,5.42)
	return Vector3(x,2.52+maxf(0.,hero.position.y)*.57,0)
func stage_use():
	if carried!=2:return false
	sky=true
	fly=group(hero.position+Y*.94)
	flying_lantern(fly,1.51)
	flame=Light.new()
	flame.effective_range=2.12
	flame.light_id="SkyLantern"
	fly.add_child(flame)
	C.lamp(fly,"Glow",Vector3.ZERO,Color("#ffb64a"),4.,4.5)
	equip(0)
	sound("sfx_origami_pop_fire")
	return true
func stage_step(dt):
	water_step(dt)
	ripple(dt)
	arc.visible=carried==2
	if arc.visible:arc.position=hero.position+Y*1.3
	if sky:
		fly.position.y+=dt*1.46
		fly.rotation.y+=dt*.42
		if fly.position.y>10.7:
			sky=false
			fly.queue_free()
			if not released:feedback("灯越过了屋脊。起点的值夜亭里还有火纸。",4.)
	for j in 2:
		var strand=vines[j]
		var d=srclight(j)
		strand.withdraw_to=.55 if d else -1.
		var reach=clampf((strand.current_length-.44*strand.curl_amount)/4.8,.015,1.)
		braid[j].scale.x=reach
		floors[j].get_child(0).shape.size.x=reach*4.80
		floors[j].position.x=(1.4+reach*2.4)*(-1. if j==0 else 1.)
	if not released and hook.current_length<hook.max_length-1.14:
		released=true
		sound("sfx_door_latch_open")
	if released and not latched:
		progress=minf(1.,progress+dt*.88)
		stair.rotation.z=lerpf(-.103,atan2(5.4,6.2),smoothstep(0.,1.,progress))
		stair.scale.x=lerpf((6.2/Vector2(6.2,5.4).length()),1.,smoothstep(0.,1.,progress))
		if progress>=1.:
			latched=true
			stairbody.collision_layer=1
			sound("sfx_jump_land_wood")
			sound("sfx_paper_crease_iron")
	if hero.grounded and absf(hero.position.x)<1.25:checkpoint=Vector3(0,.02,0)
	if hero.grounded and hero.position.x< -6.12:checkpoint=Vector3(-8.25,.02,0)
	if hero.grounded and hero.position.x>7.96 and hero.position.y>5.25:succeed()
func srclight(j):
	if not sky:return false
	return fly.position.distance_to(Vector3(-1.38 if j==0 else 1.38,-.06,0))<2.48
func hazard():return hero.position.y< -4.95
func hint():
	if latched:return "木梯的下端已经扣在石墩上了。"
	if fire_mode==0 and not sky:return "值夜亭的炉火没有熄灭，可以回去取纸。"
	if placed.visible:return "回到灯边按 G 拿起提灯。铺上石台，还可以重新折。"
	if hero.position.x < -1.62:return "试试让提灯的光照不到脚下，看看藤尖会往哪里走。"
	return "头顶那株藤兜着梯子。怎样从石墩上把光送到它身边？"

func can_refill():
	return near(Vector3(-10.,0,.67),1.75)
func still_water():return false
func on_fast_bank():
	var p=hero.position
	return absf(p.x)<6.93 and p.y<1.1
func rapid_course():
	var p=hero.position
	var sign_x=1. if p.x>0. else -1.
	var x=sign_x*clampf(absf(p.x),2.13,5.34)
	var start=Vector3(x,-4.91,maxf(1.28,p.z+.56))
	return [start,Vector3(x-sign_x*.41,start.y,4.99)]
