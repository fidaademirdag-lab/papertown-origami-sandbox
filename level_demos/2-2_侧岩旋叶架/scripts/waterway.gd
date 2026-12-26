extends "res://scripts/play.gd"
# The same piece of paper moves between the bag, a floating object and the clamp.
const WATER_SURFACE=preload("res://shaders/creek.gdshader")
var basin=Vector3.ZERO
var eddies=[]
var foam=[]
class FloatPaper:
	var model:Node3D
	var form:int
	var start:Vector3
	var origin:Vector3
	var end:Vector3
	var running:bool
	var open:bool
	var age=0.
	var fall=0.
	var ripples=[]
	var wake=[]
var afloat=[]
var die_cut={}
func water_paper(rapid=false,across=false):
	var key=Vector2i(int(rapid),int(across))
	if not die_cut.has(key):
		var mat=ShaderMaterial.new()
		mat.shader=WATER_SURFACE
		mat.set_shader_parameter("rush",float(rapid))
		mat.set_shader_parameter("turn",float(across))
		if stage_no==2:mat.set_shader_parameter("rest",Color("#41aaaa"))
		die_cut[key]=mat
	return die_cut[key]
func still_ring(p,size):
	for j in 2:
		var ring=hoop(p+Y*.029,size,.009,ink("#abe5d7",.15))
		eddies.append([ring,randf()*.1+j*.5])
func rush_lines(center,width,depth,count):
	for k in count:
		var at=center+X*rng.randf_range(-width*.47,width*.47)
		var g=group(at)
		var q=rng.randf_range(.18,.72)
		var white=ink("#dcf7ed",.28) if k%4 else ink("#73cce1",.32)
		for signx in [-1,1]:
			var v=Vector3(.036*signx,.024,0)
			poly([-Z*q,v,Z*q*.44],white,g)
		if k%3==0:
			rod(X*.12-Z*.11,X*.09+Z*.21,.015,white,g)
		foam.append([g,at,depth,rng.randf(),rng.randf_range(2.86,4.62)])
func still_water():
	return near(basin,1.72)
func on_fast_bank():
	return false
func water_edge():
	return basin
func nearest_float():
	var found=null
	var radius=1.96
	for piece in afloat:
		if piece.running or piece.age-piece.fall<.61:continue
		var d=hero.position.distance_to(piece.origin)
		if d<radius:
			found=piece
			radius=d
	return found
func floating_form(n):
	for piece in afloat:
		if piece.form==n and not piece.running:return true
	return false
func water_offer():
	if not hero.grounded or hero.action!="":return []
	if carried in [4,6] and (on_fast_bank() or still_water()):
		return ["water","把"+selected_items[carried]+("放入水流" if on_fast_bank() else "放上水面")]
	var piece=nearest_float()
	if piece:return ["recover","捞起"+("展开的荷叶" if piece.form==4 else "纸船")]
	return []
func interact_water(action):
	if action=="water" and carried in [4,6]:
		if on_fast_bank() or still_water():put_in_water(on_fast_bank())
	elif action=="recover":
		var piece=nearest_float()
		if piece==null or hand_blocked():return
		afloat.erase(piece)
		equip(piece.form,piece.form==4)
		piece.model.queue_free()
		sound("sfx_item_pickup",-16.)
func rapid_course():
	var p=hero.position
	if p.x< -8.:
		var a=Vector3(-11.57,-.225,clampf(p.z+.46,.97,3.53))
		return [a,Vector3(-11.62,a.y,5.01)]
	var left=p.x<2.1
	var b=Vector3(-.01 if left else 4.21,-.927,clampf(p.z+.18,-2.89,3.38))
	return [b,Vector3(1.18 if left else 3.08,b.y,5.18)]
func put_in_water(rapid):
	if carried not in [4,6]:return
	var piece=FloatPaper.new()
	piece.form=carried
	piece.open=wet
	piece.running=rapid
	piece.start=prop.global_position
	if rapid:
		var path=rapid_course()
		piece.origin=path[0]
		piece.end=path[1]
	else:
		piece.origin=water_edge()
		# Float a little to the side if a previous object is still moored here.
		for other in afloat:
			if not other.running and other.origin.distance_to(piece.origin)<.64:
				piece.origin.x+=.64 if hero.position.x<basin.x else -.64
				if chapter==3:piece.origin.x=clampf(piece.origin.x,-7.06,-4.68)
				else:piece.origin.z=shore_for_float(piece.origin.x)
	piece.model=group(piece.start)
	piece.fall=clampf(sqrt(maxf(.08,piece.start.y-piece.origin.y)*2./15.5),.27,.95)
	var surface=group(Vector3.ZERO,piece.model)
	model_at(piece.form,surface,true)
	for j in 2:
		var ring=hoop(Vector3.ZERO,.42+j*.21,.019,ink("#c3f4eb",.22),piece.model)
		ring.hide()
		piece.ripples.append(ring)
	if rapid:
		for side in [-1,1]:
			for k in 3:
				var tail=rod(Vector3(.19*side,0,-.23),Vector3(side*(.21+.10*k),0,-.62-.25*k),.028,ink("#cff6ff",.36),piece.model)
				tail.hide()
				piece.wake.append(tail)
	afloat.append(piece)
	equip(0)
	sound("sfx_item_place",-18.)
func shore_for_float(_x):return water_edge().z
func water_step(dt):
	for item in eddies:
		var t=fposmod(elapsed*.34+item[1],1.)
		item[0].scale=Vector3(.3+t,maxf(.015,sin(PI*t)),.31+t)
		item[0].visible=t>.025 and t<.95
	for item in foam:
		var t=fposmod(item[3]+elapsed*item[4]/item[2],1.)
		item[0].position=item[1]+Vector3(.059*sin(9.*t),.032*sin(27.*t),item[2]*(t-.5))
		item[0].scale=Vector3.ONE*maxf(.01,smoothstep(.0,.16,t)*smoothstep(0.,.16,1.-t))
	for index in range(afloat.size()-1,-1,-1):
		var piece=afloat[index]
		piece.age+=dt
		var age=piece.age-piece.fall
		var mesh=piece.model
		var shape=mesh.get_child(0)
		var leaf=piece.form==4
		var start_size=(.7 if piece.open else .4) if leaf else .57
		if age<0.:
			var u=piece.age/piece.fall
			mesh.position=piece.start.lerp(piece.origin,u)
			mesh.position.y+=4.*u*(1.-u)*(.19+maxf(0.,piece.start.y-piece.origin.y)*.20)
			shape.scale=Vector3.ONE*start_size
			shape.rotation.y=PI*.5*(1.-u)
			continue
		if age<dt:
			sound("sfx_water_inflate",-18.)
		for j in 2:
			var ring=piece.ripples[j]
			var wave=clampf((age-j*.11)/.62,0.,1.)
			ring.visible=wave>0. and wave<1.
			ring.scale=Vector3.ONE*(.32+wave*1.61)
		shape.scale=Vector3.ONE*lerpf(start_size,1.05 if leaf else 1.28,smoothstep(.0,.56,age))
		if not piece.running:
			mesh.position=piece.origin+Y*(.036+.018*sin(age*3.))
			shape.rotation.y=-.43+.23*sin(age*.82)
			shape.rotation.x=.038*sin(age*2.)
		else:
			var duration=clampf(piece.origin.distance_to(piece.end)/3.42,.81,2.44)
			var u=minf(age/duration,1.)
			var current=u*(.61+.39*u)
			mesh.position=piece.origin.lerp(piece.end,current)+Vector3(.1*sin(7.*u),.046+.051*sin(14.*age),0.)
			for tail in piece.wake:tail.visible=age>.08 and u<.92
			shape.rotation.z=.23*sin(u*22.)
			shape.rotation.y=age*(3.63 if leaf else 1.05)
			shape.rotation.x=.082*sin(9.*age)+.93*smoothstep(.8,1.,u)
			mesh.position.y-=.82*smoothstep(.84,1.,u)
			mesh.scale=Vector3.ONE*maxf(.001,1.-smoothstep(.91,1.,u))
			if u>=1.:
				if time_note<=0.:feedback(selected_items[piece.form]+"被急流冲走了。",1.8)
				mesh.queue_free()
				afloat.remove_at(index)
# Creased boulders: each ring is staggered so folded planes catch different amounts of light.
func crag(at,extent,clr,par=self,sides=8,cut=.68):
	var mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim=[]
	var waist=[]
	var crown=[]
	var middle=Vector3(rng.randf_range(-.16,.16),0,rng.randf_range(-.15,.15))
	for i in sides:
		var angle0=TAU*(i+.07*rng.randf())/sides
		var edge=Vector3(cos(angle0),0,sin(angle0))
		rim.append((edge*rng.randf_range(.88,1.08)-Y*.015)*extent)
		waist.append((edge.rotated(Y,.09)*rng.randf_range(.78,1.06)+Y*rng.randf_range(.39,.74))*extent)
		crown.append((edge*cut+middle+Y)*extent)
	for j in sides:
		var n=(j+1)%sides
		var triangles=[[rim[j],waist[j],rim[n]],[waist[j],waist[n],rim[n]],[waist[j],crown[j],waist[n]],[waist[n],crown[j],crown[n]],[crown[j],middle*extent+Y*extent.y,crown[n]],[rim[n],Vector3.ZERO,rim[j]]]
		for tri in triangles:
			for k in [0,2,1]:
				var pt=tri[k]
				mesh.set_uv(Vector2(pt.x,pt.y+pt.z))
				mesh.add_vertex(pt)
	mesh.generate_normals()
	return C.mesh(par,"Slate",at,mesh.commit(),ink(clr) if clr is String else clr)
