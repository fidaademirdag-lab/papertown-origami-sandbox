extends "res://scripts/shade.gd"
# Two independent routes through an openable cross section of the same paper mountain.
const HEIGHT=9.35
const LIP=8.45
const LEDGE=3.07
const SIDE=Vector3(.35,0.,-1.53)
var incident=false
var roofs=[]
var curtains=[]
var steps=[]
var fireflies=[]
var cliff
var saddle
var source
var at_vine
var entry
var glowing_vines=[]
var crest
var shale
var trail
var flint
var appeared=false
var rim_rock
var profile=[]
var summit_fade=0.
var rock_fade=0.
var cliff_fade=0.
var shimmer=[]
var hawser_height=0.
var lookout
var outside_edges=[]
func build_cave():
	chapter=2
	stage_no=2
	rng.seed=41039 if variant==1 else 90271
	title="岩隙升降架" if variant==1 else "侧岩旋叶架"
	objective="穿过溪边的洞口，爬到山顶红旗下。"
	controls="右键拖动可环看一周。滚轮拉近，中键看全景，C 切换视角。\n"
	controls+=("到手轮旁按 E 握住。W/S 升降，A/D 调角，再按 E 松手。\n叶夹要降到手边才能装叶、取叶。" if variant==1 else "到绿藤旁按 E 摘嫩叶。按 G 把绿蛙放在矮岩前，站在旁边按方向和空格跳。\n在岩架旁按 E 扣上荷叶。A/D 旋转，E 松手或再握，R 取回。")
	controls+="\n静水里可以放船和荷叶，荷叶展开后空手按 E 捞起。\n黑蛙抓住垂藤后，W 或 D 攀爬，S 或 A 后退，空格松开。"
	green=true
	black=true
	checkpoint=Vector3(-16.55,.04,0.)
	night=false
	foot_y=-1.68
	palette()
	paper_lamp=ink("#ffdc98",1.22)
	lit=ink("#ffca75",1.57)
	_build_environment_and_camera()
	daylight(false)
	# The camera removes the near wall for the cutaway. Keep its shadow on the stream.
	for i in 7:
		var hood=box(Vector3(-1.69,7.33+.44*sin(i*1.8),-6.6+i*2.15),Vector3(20.8+1.8*sin(i*2.54),.68,2.66),mat_plinth)
		hood.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		hood.rotation.z=.076*sin(i*1.72)
	board_at=Vector3(-1.59,4.09,-.38)
	board_dist=38.66
	board_pitch=.32
	board_yaw=-.285
	detail_at=Vector3(.65,4.68,-.65) if variant==1 else Vector3(.71,3.61,-.53)
	detail_dist=19.32 if variant==1 else 17.44
	detail_name="叶架特写"
	cam_dist=16.98
	shale=["#4b536b","#535e77","#676c85","#434c64","#596779"] if variant==1 else ["#515675","#5c6380","#636784","#484865","#606887"]
	flint=["#898996","#a09892","#b1a69a","#969598"]
	trail=["#d1b897","#e4ceb1","#d8bd9c","#e4d6bd","#c5aa91"]
	# Walkable stone and the water share a single datum.
	bank_and_stream()
	mountain()
	lit_rift()
	tall_shelf()
	stone(Vector3(-15.76,.002,-1.24),true)
	stone(Vector3(-5.64,.002,-1.25),true)
	# Each stand has a reachable control at the same height as its user.
	if variant==1:
		apparatus(Vector3(-.94,0,-1.97),Vector3(1.10,1.08,-1.37),Vector3(1.10,11.74,-1.37))
		C.blocker(self,"Timber",Vector3(-.94,5.85,-1.97),Vector3(.47,11.7,.21),1)
	else:
		side_shelf()
		var lever_seat=SIDE+Vector3(.63,0.,-.13)
		apparatus(lever_seat+Y*LEDGE,lever_seat+Y*(LEDGE+1.13),lever_seat+Y*(LEDGE+1.13),false)
	probe_sun()
	add_details()
	for node in [cliff,rim_rock,saddle]:
		if node!=null:profile.append(node.find_children("*","MeshInstance3D",true,false))
	for k in 9:
		var rear=Vector3(-10.95+k*2.24,-.06,-5.92+sin(k*.51))
		crag(rear,Vector3(1.13,.66+.38*cos(k*.83),1.27),shale[k%5])
		if k%2==0:bush(rear+X*.97+Y*.12,.94)
		elif k%3==0:pine_tree(rear+Y*.42,2.51)
func shore(x):
	return 2.72+.30*sin(.49*x+.75)+.19*sin(x*.87)+.16*cos(x*.37+variant)
func still_water():
	var p=hero.position
	return absf(p.y)<.45 and p.z>shore(p.x)-1.08 and p.x> -19.98 and p.x<8.47
func shore_for_float(x):return shore(x)+.77
func water_edge():
	var x=clampf(hero.position.x,-19.26,8.18)
	return Vector3(x,.02,shore(x)+.77)
func strip_mesh(rows,mat,tag,par=self):
	var surf=SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,rows.size()):
		var pieces=[rows[i-1][0],rows[i][0],rows[i][1],rows[i-1][1]]
		for k in [0,1,2,0,2,3]:
			var pt=pieces[k]
			surf.set_uv(Vector2(pt.x,pt.z+pt.y))
			surf.add_vertex(pt)
	surf.generate_normals()
	return C.mesh(par,tag,Vector3.ZERO,surf.commit(),mat)
func bank_and_stream():
	var bottom_tray=group(Vector3(-1.45,foot_y,0))
	_add_paper_block(bottom_tray,"BoundBook",Vector3(0,-.26,0),Vector3(37.41,.48,15.79),ink("#694539"),0)
	_add_paper_block(bottom_tray,"TanSpine",Vector3(0,-.09,0),Vector3(37.55,.074,15.91),ink("#cf9961"),0)
	_add_paper_block(bottom_tray,"PaperEdge",Vector3(0,-.016,0),Vector3(37.3,.14,15.68),mat_riverbed,0)
	var stream=[]
	var outer=[]
	var lips=[]
	var stone_road=[]
	var back_road=[]
	var rear=[]
	var lower_road=[]
	for i in 73:
		var x=-19.65+.50*i
		var z=shore(x)
		var side=6.07+.58*sin(x*.57)
		stream.append([Vector3(x,-.014,z-.09),Vector3(x,-.014,side+.1)])
		outer.append([Vector3(x,-.12,side),Vector3(x,-.12,7.64)])
		lips.append([Vector3(x,-.02,z),Vector3(x,-1.62,z)])
		stone_road.append([Vector3(x,.0,-5.77),Vector3(x,.0,z)])
		back_road.append([Vector3(x,-.05,-7.74),Vector3(x,-.05,-5.69)])
		rear.append([Vector3(x,-1.61,7.64),Vector3(x,-.11,7.64)])
		lower_road.append([Vector3(x,-1.61,-7.72),Vector3(x,-.04,-7.72)])
		if i in range(56):
			var edge=shore(x+.25)
			C.blocker(self,"CurvingBank",Vector3(x+.25,-.48,(-4.14+edge)*.5),Vector3(.503,.96,edge+4.14),1)
		if i%9==2:
			still_ring(Vector3(x,-.01,z+1.16),rng.randf_range(.21,.43))
		# Small chalk cliffs line the far bank. Leave an open, continuous shoreline.
		if i%2==0:
			var p=Vector3(x,-1.61,side+.63)
			var h=1.88+rng.randf_range(-.08,.61)
			crag(p,Vector3(rng.randf_range(.91,1.52),h,1.26),flint[rng.randi()%4])
			if i%8==0:bush(p+Y*h,rng.randf_range(.73,1.53))
		if i%4==2:
			var spot=Vector3(x,-.02,side-.71)
			for j in 3:
				var lily=lotus(self,rng.randf_range(.11,.34))
				lily.position=spot+Vector3(rng.randf_range(-.6,.6),.026,rng.randf_range(-.34,.42))
				lily.rotation.y=rng.randf_range(0.,TAU)
				lily.scale.y=.29
				lily.material_override=ink("#75b787" if j==0 else "#426e60",.06)
			if i%8==2:blossom(spot+Y*.012)
	strip_mesh(stone_road,ink("#b7a996"),"SlateTrail")
	strip_mesh(stream,water_paper(false,true),"UndergroundSpring")
	strip_mesh(lips,mat_stone_trim,"ShoreCut")
	strip_mesh(outer,ink("#656a72"),"FarBank")
	strip_mesh(rear,mat_stone_trim,"BankFace")
	strip_mesh(back_road,mat_plinth,"Moraine")
	strip_mesh(lower_road,mat_stone_trim,"EndFold")
	for x in [-19.63,16.32]:
		box(Vector3(x,-.81,(-7.74+shore(x))*.5),Vector3(.048,1.59,shore(x)+7.74),mat_plinth)
		box(Vector3(x,-.83,4.46),Vector3(.052,1.59,3.82),mat_riverbed)
		box(Vector3(x,-.86,6.91),Vector3(.074,1.57,1.5),mat_stone_trim)
	# Flat tessellated paving, laid in an arc about the foot of the mechanism.
	for j in 33:
		var x=-18.95+j*.832
		var z=.09+.43*sin((x+.43)*.54)+.41*exp(-pow(x/4.,2.))
		var p=Vector3(x,-.087,z)
		crag(p,Vector3(rng.randf_range(.65,.85),.106+rng.randf()*.012,rng.randf_range(.74,1.14)),trail[rng.randi()%5],self,7,.75)
		if j%3==1:crag(p+Vector3(.13,.0,.89),Vector3(.4,.103,.4),trail[2],self,6)
		if j%3==0:
			var bank=Vector3(x,-.17,shore(x)+.02)
			crag(bank,Vector3(.39,.28,.26),flint[j%4])
			if j%6==0:bush(bank+Y*.204,.63)
	C.blocker(self,"BackWall",Vector3(-5.62,5.,-4.08),Vector3(28.3,10.,.29),1)
func blossom(p):
	for i in 7:
		var theta=TAU*i/7.
		var stem_tip=Vector3(cos(theta),1.62,sin(theta))*.13
		var petal=peak(p+stem_tip*.11,.26,.081,ink("#f6aba7" if i%2 else "#ffdad0",.21),5)
		petal.basis=Basis(Quaternion(Y,stem_tip.normalized()))
		petal.position=p+stem_tip*.57
	peak(p,.21,.092,lit,6)
func mountain():
	# Six stone ribs of unequal span. Each runs from the rear wall across the path.
	# The half facing the orbiting viewer opens as on a sectional model.
	var xs=[-12.35,-10.15,-7.6,-4.94,-2.14,.20,3.34,5.1,8.67]
	var hs=[7.72,8.62,9.77,11.13,11.68,11.89,11.42,11.73,10.79]
	for side in [-1,1]:
		var backdrop=group()
		curtains.append([backdrop,side])
		for i in range(xs.size()-1):
			var x=(xs[i]+xs[i+1])*.5
			var wide=(xs[i+1]-xs[i])*.5
			var h=(hs[i]+hs[i+1])*.5
			var deep=6.53 if side<0 else 7.09
			var col=shale[rng.randi()%shale.size()]
			crag(Vector3(x,-1.56,side*deep),Vector3(wide+1.45,h+1.49,1.77),col,backdrop,8,.85)
			for j in 3:
				var gap=x+wide*(j-1)*.72
				var span=h*rng.randf_range(.30,.86)
				crag(Vector3(gap,-.18,side*(deep-1.02)),Vector3(wide*.81,span,.94),shale[rng.randi()%5],backdrop,6,.51)
				if j==0:
					for n in 4:
						var b=Vector3(gap+n*.37,-.17,side*(deep-1.91))
						peak(b,rng.randf_range(.34,1.69),rng.randf_range(.19,.51),shale[n],5,backdrop)
			# The ceiling parts at the shaft that carries the tall elevator.
			if variant==1 and i in [4,5]:continue
			var wing=group(Vector3.ZERO,backdrop)
			var depth0=deep-.7
			var depth1=-.1
			var pos=[]
			for j in 5:
				var f=float(j)/4.
				var z=lerpf(depth0,depth1,f)
				var dh=[-3.41,-1.6,-.61,-.11,.05][j]
				pos.append([Vector3(xs[i]-.33,hs[i]+dh,z*side),Vector3(xs[i+1]+.33,hs[i+1]+dh,(z+.15)*side)])
			strip_mesh(pos,ink(shale[(i+1)%5]),"Vault",wing)
			for j in 4:
				var pt=(pos[j][0]+pos[j+1][1])*.5
				var piece=crag(pt-Y*.28,Vector3(wide+1.13,1.25+rng.randf()*.78,1.36),shale[(j+i+2)%5],wing,6,.64)
				piece.rotation.z=rng.randf_range(-.18,.16)
				if j==1:
					for k in 3:
						var root=pt+Vector3(.58*k-.7,-.015,.23*k)
						var h0=rng.randf_range(.72,1.78)
						var spike=peak(root-Y*h0,h0,h0*.23,shale[(k+i)%5],6,wing)
						spike.rotation.x=PI
			roofs.append([wing,x,h,side])
	if variant==1:
		for side in [-1,1]:
			var sill=group()
			crag(Vector3(.41,10.61,side*4.89),Vector3(4.01,1.47,1.40),shale[2],sill,7)
			for i in 3:drape(Vector3(.46+i*1.05,10.89,side*3.94),1.48+.41*i,sill)
			curtains.append([sill,side])
	for side in [-1,1]:
		var surround=group()
		var mouth=Vector3(-12.19,0.,6.11*side)
		for j in 3:
			var rock=mouth+Vector3(-.91*j,-1.49,.21*side)
			var h=8.45-j*2.12
			crag(rock,Vector3(2.06,h,1.82),flint[(j+2)%4],surround,7,.48)
			if j==2:pine_tree(rock+Y*h,2.13,surround)
		outside_edges.append([surround,side])
	# Heavy rock collar spanning the actual entry, viewed obliquely from the trail.
	entry=group()
	for layer in 2:
		var center=Vector3(-11.73+layer*.78,0,0)
		var edge=[]
		for j in 13:
			var theta=PI*j/12.
			var edge_y=sin(theta)*(6.69+.29*layer)+.025
			edge.append(center+Vector3(.09*cos(theta*5.)+.29*cos(theta),edge_y,5.13*cos(theta)))
		for j in 12:
			var a=edge[j]
			var b=edge[j+1]
			var u=a+(a-center).normalized()*(1.1+rng.randf()*.32)
			var v=b+(b-center).normalized()*(1.1+rng.randf()*.32)
			var zone=group(Vector3.ZERO,entry)
			var tint=flint[(j+layer+1)%4] if layer==0 else shale[(j+1)%4]
			poly([a,b,v,u],tint,zone)
			poly([a,u,u+X*.88,a+X*.88],tint,zone)
			poly([a,b,b+X*.86,a+X*.86],shale[(j+layer)%4],zone)
			poly([u,v,v+X*.86,u+X*.86],tint,zone)
			poly([a+X*.86,u+X*.86,v+X*.86,b+X*.86],shale[(j+2)%5],zone)
			if j in [2,8,9]:
				drape((a+b)*.5+X*.14,rng.randf_range(.67,1.79),zone)
			steps.append([zone,(a+b)*.5])
	C.lamp(self,"Daylight",Vector3(-14.52,4.52,.61),Color("#ffda9c"),.42,7.81)
	C.lamp(self,"BlueBounce",Vector3(-10.37,2.,2.41),Color("#7de7ef"),.42,4.73)
func drape(from,length,par):
	var prev=from
	var count=maxi(4,int(length/.24))
	var seed0=rng.randf()*TAU
	for j in range(1,count+1):
		var p=from+Vector3(sin(j*.71+seed0)*.18,-length*j/count,cos(j*.51+seed0)*.12)
		rod(prev,p,.029,"#43695d",par)
		if j%2==0:twig(p,.37,PI+(.87 if j%4==0 else -.62),par,"#719357" if j%3 else "#46815f")
		prev=p
func lit_rift():
	# The high split slab is deep in the back-left wall, away from the player's smaller perch.
	source=Vector3(-6.14,6.39,-3.35) if variant==1 else Vector3(-6.36,5.46,-3.88)
	rim_rock=group()
	var root=Vector3(source.x,-.19,source.z-.92)
	crag(root,Vector3(2.03,source.y-.74,1.73),shale[1],rim_rock,8,.66)
	crag(root+Vector3(-.73,source.y+1.19,-.26),Vector3(2.12,3.66,1.73),shale[2],rim_rock,6,.73)
	for i in [-1,1]:
		var item=crag(root+Vector3(i*1.81,-.16,-.04),Vector3(1.38,source.y+2.65,1.32),shale[2 if i>0 else 4],rim_rock,6,.63)
		item.rotation.z=-i*.037
	# Narrow, uneven slits between overhanging sheets give each shaft its own origin.
	var edge=[Vector3(-1.43,-1.28,0),Vector3(-.43,-.61,0),Vector3(-.88,-.32,.12),Vector3(.02,-.11,.16),Vector3(-.22,.34,.13),Vector3(.69,1.19,.14),Vector3(.74,1.6,0)]
	for i in 6:
		var a=source+edge[i]
		var b=source+edge[i+1]
		var width=Vector3(.13 if i%2 else .21,.063,.019)
		poly([a,b,b+width,a+width],ink("#ffcf85",.78),rim_rock)
		var ridge=Vector3(.08,.094,.14)
		var cut_point=a.lerp(b,.57)+ridge
		poly([a,cut_point,a-X*.74+Z*.1],shale[(i+2)%5],rim_rock)
		poly([a+width,b+width,b+X*.94+Z*.13],shale[(i+3)%5],rim_rock)
		poly([a,b,b-X*1.8-Z*.22,a-X*1.76-Z*.22],shale[(i+1)%5],rim_rock)
		poly([a+width,b+width,b+X*1.74-Z*.65,a+X*1.81-Z*.65],shale[i%5],rim_rock)
	C.lamp(rim_rock,"Split",source+Z*.64,Color("#ffcf79"),2.23,3.1)
	C.blocker(self,"UnscalableStone",Vector3(source.x,5.,-3.25),Vector3(3.79,10.,2.),1)
	drape(Vector3(source.x-1.96,7.7,-2.92),2.65,rim_rock)
	drape(Vector3(source.x-2.27,7.53,-2.96),1.32,rim_rock)
func probe_sun():
	at_vine=Vector3(7.88,3.1,.48) if variant==1 else Vector3(7.88,2.8,1.15)
	var gaps=[Vector3(-.74,-1.09,.14),Vector3(-.39,-.54,-.19),Vector3(.28,-.06,.27),Vector3(.17,.35,.09),Vector3(.66,1.21,.25)]
	var land=[Vector3(.06,-.84,-.36),Vector3(-.03,-.45,.05),Vector3(.04,.01,.12),Vector3(.01,.49,-.14),Vector3(.12,.93,.41)]
	for i in 5:
		var start=source+gaps[i]
		sun_line(start,at_vine+land[i],[.117,.205,.132,.191,.083][i])
		rod(start-X*.19,start+X*.04,.081,ink("#ffdb9f",.81),rim_rock)
		var mist=shaft(start,at_vine+land[i],.41 if i%2 else .32)
		mist.material_override=ShaderMaterial.new()
		mist.material_override.shader=preload("res://shaders/motes.gdshader")
		shimmer.append(mist)
	# Secondary light through the mouth falls on the water instead of the climb.
	for j in 3:
		var start=Vector3(-11.33-.22*j,5.42+j*.36,2.78+j*.21)
		var end=Vector3(-7.43+j*.49,.07,3.72+j*.43)
		shaft(start,end,[.29,.16,.09][j],entry)
		C.lamp(entry,"Silver",end+Y*.18,Color("#ffde92"),.24,1.4)
func side_shelf():
	saddle=group()
	crag(SIDE-Y*.31,Vector3(2.73,2.95,2.13),shale[2],saddle,10,.81)
	crag(SIDE+Y*2.14,Vector3(2.43,.81,1.94),flint[3],saddle,9,.87)
	crag(SIDE+Y*2.8,Vector3(2.22,.27,1.78),trail[3],saddle,10,.95)
	var body=StaticBody3D.new()
	body.name="SmallRock"
	add_child(body)
	body.position=SIDE
	var vertices=PackedVector3Array()
	for i in 10:
		var theta=TAU*i/10.
		for h in [0.,LEDGE]:vertices.append(Vector3(2.1*cos(theta),h,1.65*sin(theta)))
	var solid=CollisionShape3D.new()
	solid.shape=ConvexPolygonShape3D.new()
	solid.shape.points=vertices
	body.add_child(solid)
	for i in 3:
		bush(SIDE+Vector3(1.41,LEDGE,-.63+.45*i),.78,saddle)
	# Small copper braces are wedged into the shelf, far from the luminous fissure.
	for j in [-1.,1.]:
		box(SIDE+Vector3(.63+.29*j,3.01,-.13),Vector3(.092,.16,1.29),sepia,0,saddle,.023)
		rod(SIDE+Vector3(.63+.29*j,2.98,.48),SIDE+Vector3(.63+.29*j,3.19,.48),.06,pale,saddle)
	var stamp=hoop(SIDE+Vector3(-.31,LEDGE+.015,.75),.42,.023,"#b0804b",saddle)
	C.lamp(saddle,"Perch",SIDE+Vector3(-1.,3.62,.92),Color("#ffdc98"),.93,2.94)
func tall_shelf():
	var z=.48 if variant==1 else 1.15
	vine_start=Vector3(7.67,.01,z)
	cliff=group()
	crest=group(Vector3.ZERO,cliff)
	var top=Vector3(12.19,HEIGHT,-1.53)
	C.blocker(self,"Summit",Vector3((LIP+16.25)*.5,HEIGHT*.5,-1.39),Vector3(16.25-LIP,HEIGHT,8.34),1)
	_add_paper_block(cliff,"Limestone",Vector3(12.36,3.80,-1.38),Vector3(7.68,10.64,8.32),ink("#83808a"),0)
	_add_paper_block(crest,"Ledge",top-Y*.151,Vector3(7.61,.304,8.62),mat_cream_wall,0)
	for i in 6:
		var x=8.53+i*1.43
		var h=[8.29,6.73,8.94,7.24,5.66,5.23][i]
		crag(Vector3(x,-1.5,3.04),Vector3(1.13,h+1.41,.88),shale[(i+1)%5],cliff,7,.76)
		if i in [1,4]:pine_tree(Vector3(x,h-.1,3.04),2.53,cliff)
		var p=Vector3(8.94,-.93,2.45-i*1.59)
		if absf(p.z-z)<1.1:continue
		crag(p,Vector3(1.07,10.,1.21),flint[i%4],cliff)
	for i in 5:
		var pos=Vector3(8.41,1.43+i*1.71,z)
		var strip=box(pos,Vector3(.073,.09,3.41),ink("#aba09a"),0,cliff)
		strip.rotation.x=.08*sin(i*2.79)
	for i in 4:
		var p=Vector3(10.51+i*1.61,HEIGHT,-3.85+sin(i*2.)*.86)
		pine_tree(p,2.51+rng.randf_range(.16,1.46),crest)
		bush(p+Z*.71,1.21,crest)
	for i in 7:
		var p=Vector3(9.4+i*.83,HEIGHT,2.04+sin(i)*.31)
		bush(p,.76+rng.randf()*.52,crest)
	rail(10.26,15.1,-2.34,HEIGHT)
	marker(Vector3(12.84,HEIGHT,-.68)).reparent(crest)
	# Loose hanging runners, each with its own curve, tip length and leaves.
	for i in 5:
		var hanging=[-1.13,-.55,.0,.46,1.05][i]
		var last=[3.39,1.14,.12,2.11,4.14][i]
		var line=[Vector3(9.87+.16*i,HEIGHT+.04,z+hanging*1.3-.34),Vector3(8.62,HEIGHT+.085,z+hanging),Vector3(8.19,HEIGHT-.22,z+hanging)]
		for j in 13:
			var t=float(j+1)/13.
			var height=lerpf(HEIGHT-.23,last,t)
			var dx=.16*sin(i*1.49+t*9.)
			line.append(Vector3(7.99+dx,height,z+hanging*(1.-.33*t)+.14*sin(7.12*t+i*2.1)))
		var runner=stem(line,.094 if i==2 else .047+.013*(i%2),true,true)
		runner.leaf_scale=1.21 if i in [0,4] else 1.39
		runner.leaf_spacing=.44+.181*(i%3)
		glowing_vines.append(runner)
	bush(Vector3(7.99,0,z-.67),1.04)
	bush(Vector3(7.92,0,z+.61),.84)
	C.lamp(self,"GreenFolds",Vector3(7.15,5.78,z+.25),Color("#bee988"),.6,3.27)
	C.lamp(self,"Foothold",Vector3(7.06,1.5,z-.64),Color("#efc890"),.54,3.12)
	C.lamp(crest,"Sunrise",Vector3(11.,12.,.32),Color("#ffda8c"),.42,5.4)
func add_details():
	# Repeated lamps and the bright top of the desks mark a continuous way into the cave.
	for x in [-18.97,-15.53,-13.25, -10.7,-8.36,-4.17,-2.44,3.59,5.91,7.12]:
		var p=Vector3(x,0,-3.05+rng.randf()*.44)
		if x<-12.:
			pine_tree(p,3.04+rng.randf()*1.34)
			pine_tree(p-X*.31-Z*1.59,3.83+rng.randf()*1.57)
		for j in 3:bush(p+Vector3(j*.39,.0,.43*sin(j)),rng.randf_range(.68,1.48))
	for x in [-17.77,-13.24,-9.88,-4.28,3.76,5.39 if variant==2 else 6.76]:
		var pt=Vector3(x,.0,-1.69 if x< -2. else -1.16)
		var h=1.24 if x< -11. else .86
		box(pt+Y*.15,Vector3(.39,.3,.39),sepia)
		rod(pt+Y*.16,pt+Y*h,.099,elm)
		lamp(pt+Y*h,self,.96)
		C.lamp(self,"TrailLamp",pt+Vector3(0,h,.22),Color("#ffad5b"),.54 if x> -11. else .17,2.97)
		bush(pt-X*.41,.78)
		bush(pt+X*.28-Z*.31,.81)
	for x in [-9.32,-4.14,1.98,6.13]:
		var source0=Vector3(x,.56,shore(x)+1.15)
		C.lamp(self,"Grotto",source0,Color("#6be6e4"),.24,3.92)
	for j in 39:
		var p=Vector3(rng.randf_range(-11.,7.31),rng.randf_range(.46,7.39),rng.randf_range(-2.37,3.78))
		var mote=peak(p,.077,.025,ink("#ffda8a",.94),4)
		fireflies.append([mote,p,j*1.77])
	for j in range(8):
		var theta=j*.532
		var pt=Vector3(-10.65+2.41*j,.0,-2.67+sin(theta*3.)*.72)
		if absf(pt.x-source.x)<1.56:continue
		for k in 5:
			var p=pt+Vector3(.44*cos(k*2.),0,.28*sin(k*3.34))
			var h=rng.randf_range(.13,.39)
			rod(p,p+Y*h,.027,"#e7cfaf")
			peak(p+Y*h,h*.63,h*.59,ink("#e98e57" if k%2 else "#f1c578",.3),7)
	lookout=C.lamp(self,"PlayerRim",Vector3.ZERO,Color("#ffeabf"),.65,2.35)
func view(n):
	super.view(n)
	if n==1:
		angle=-.37
		pitch=.32
	if n==2:
		angle=-.22 if variant==1 else -.55
		pitch=.26 if variant==1 else .38
func focus():
	var p=hero.position
	if winching:
		cam_dist=23.97 if lifting else 16.31
		return Vector3(1.1,5.84 if lifting else 3.61,-.52)
	var t=smoothstep(-13.,-4.,p.x)
	var v=smoothstep(3.,8.6,p.y)
	cam_dist=lerpf(lerpf(17.49,20.35,t),14.17,v)
	var x=lerpf(minf(8.67,p.x+3.12),p.x+1.22,smoothstep(-8.,1.,p.x))
	return Vector3(x,maxf(2.28+t*1.56,p.y+1.37),p.z*.58-.09)
func soften(k,prior,hide,dt):
	var val=move_toward(prior,.91 if hide else 0.,dt*7.2)
	if val!=prior:
		for item in profile[k]:item.transparency=val
	return val
func focus_camera(dt):
	if lifting:
		hawser_height=move_toward(hawser_height,1. if winching or (level>.74 and mounted) else .0,dt*2.33)
		detail_at.y=4.58+1.23*hawser_height
		detail_dist=19.48+4.63*hawser_height
	super.focus_camera(dt)
	var facing=(camera.position-follow).normalized()
	var p=hero.position+Y*.9
	var player_face=(camera.position-p).normalized()
	var front=facing.z
	for wall in curtains:
		wall[0].visible=wall[1]*front<.018
	for row in roofs:
		var v=(camera.position-Vector3(row[1],row[2],0)).normalized()
		row[0].visible=(facing.y<.51 or absf(row[1]-p.x)>5.) and (v.z*row[3]<.12)
	for item in outside_edges:
		item[0].visible=item[1]*front<.14
	for item in steps:
		var q=item[1]
		var skip=player_face.dot(q-p)>0. and (q-p).cross(player_face).length()<1.94
		if q.z>.92 and front>.32 and p.x> -14.2 and (view_mode!=0 or p.x< -8.6):skip=true
		if q.z< -1.14 and front<-.32 and absf(p.x+11.73)<4.8:skip=true
		if p.x> -10.4 and facing.x<-.71:skip=true
		if q.z>2.67 and front>.53 and view_mode==0 and absf(p.x+11.73)<3.4:skip=true
		item[0].visible=not skip
	if is_instance_valid(cliff):
		var occludes=facing.x>.13 and p.x<LIP and p.y<HEIGHT and camera.position.x>8.28
		if occludes:
			var sight=p+(camera.position-p)*((8.55-p.x)/maxf(.01,camera.position.x-p.x))
			occludes=absf(sight.z+1.4)<5.08 and sight.y<10.15
		summit_fade=soften(0,summit_fade,occludes,dt)
	if is_instance_valid(saddle):
		var center=SIDE+Y*1.73
		rock_fade=soften(2,rock_fade,p.y<3. and (center-p).dot(player_face)>.4 and (center-p).cross(player_face).length()<2.24,dt)
	var slab=source-Y*.67
	cliff_fade=soften(1,cliff_fade,(slab-p).dot(player_face)>.0 and (slab-p).cross(player_face).length()<3.71,dt)
func stage_use():
	if manipulate():return true
	if carried==5 and near(vine_start,1.43,.65):
		var z=vine_start.z
		grip([Vector3(7.56,.49,z),Vector3(7.67,2.06,z+.09),Vector3(7.6,4.67,z-.06),Vector3(7.77,7.63,z+.07),Vector3(8.01,HEIGHT+.14,z-.04),Vector3(8.99,HEIGHT+.14,z-.26)])
		return true
	return false
func stage_take():return take_mount()
func stage_step(dt):
	beams(dt)
	for i in shimmer.size():shimmer[i].transform=sample_lines[i][2].transform
	var p=hero.position
	lookout.position=p+Vector3(-.31,1.71,.59)
	for row in fireflies:
		var phase=elapsed*.6+row[2]
		row[0].position=row[1]+Vector3(sin(phase*1.31)*.34,.42*cos(phase),sin(phase*.46)*.28)
		row[0].scale=Vector3.ONE*(.64+.33*sin(phase*2.21))
	if hero.action=="climb" and not darkness:
		for ray in sample_lines:
			if ray[3].visible and p.y>ray[1].y-.58 and p.y<ray[1].y+.49:
				incident=true
				hero.break_grip("sunlight")
				feedback("藤上的亮斑让黑蛙松开了爪。")
				sound("sfx_paper_undo",-18.)
				break
	if hero.grounded:
		if p.x>8.75 and p.y>9.24:
			checkpoint=Vector3(9.31,HEIGHT+.047,vine_start.z)
			if near(Vector3(12.84,HEIGHT,-.68),1.65):succeed()
		elif p.x> -6.21 and absf(p.y)<.07:checkpoint=Vector3(-5.77,.03,.06)
		if not appeared and p.x> -11.7:
			appeared=true
			if hero.position.x< -10.:feedback("溪边的石路通向垂藤。",2.4)
func hazard():return hero.position.y< -1.14
func hint():
	if hero.position.y>9.1:return "沿着石沿走到红旗下。"
	if not mounted:
		if floating_form(4):return "腾出手，回到刚才的岸边捞起荷叶。"
		if carried!=4:return "在石台折荷叶，走近溪边试试。拿着别的模型时，先按 G 放下。"
		if not wet:return "把荷叶放到溪水里，等它展开再捞起。"
		return "E 握住手轮，S 降下叶夹，E 松手。走到叶夹旁再装荷叶。"
	if not darkness:
		return "站在矮岩上调转叶面，看看藤上的亮斑。" if variant==2 else "把叶面转直，再缓缓升降。升到洞顶会错过光线。"
	if carried!=5:
		if black:return "回石台把暗纸折成黑蛙，叶架会保持原位。"
		return "按 G 拿起地上的黑蛙，走到藤蔓旁。"
	return "拿着黑蛙，走到垂藤下按 E 抓住，按住 W 或 D 爬到顶。"
