extends Node3D
## The stand transforms steer real mesh occluders. No stand state is read by a vine.
const C=preload("res://scripts/paper_craft.gd")
const L=preload("res://scripts/landmarks.gd")
const Plants=preload("res://scripts/ecology.gd")
const Shell=preload("res://scripts/town_shell.gd")
const Vine=preload("res://scripts/origami_vine.gd")
const FOLD_SCALE:=2.4
const ROOT:=Vector3(5.26,13.7,-86.39)
const LIP:=Vector3(5.26,15.205,-85.76)
const GOAL:=Vector3(5.26,15.205,-91.025)
const STANDS:=[Vector3(7.93,17.32,-84.7),Vector3(9.49,18.61,-84.44)]
const CENTERS:=[Vector3(5.31,17.32,-85.63),Vector3(5.344,18.61,-85.64)]
const WHEEL_STEPS:=24
const START_ANGLES:=[-2,2]
var plants: Plants
var town: Shell
var vine: Vine
var green: Vine
var stands: Array[Dictionary]=[]
var shade: MeshInstance3D
var natural_body: StaticBody3D
var bath: MeshInstance3D
var dip: MeshInstance3D
var dip_age:=-1.
var sprig: Node3D
var direction_preview: Node3D
var water: MeshInstance3D
var end_print: Node3D
var age:=0.
var ripple: Array[MeshInstance3D]=[]
var arm_mat:=C.cardstock(Color("#936039"))
var twine:=C.mat(Color("#d6a452"),.09,.42)
var ink:=C.mat(Color("#65dbce"),.54)
var leaf_mat:=C.mat(Color.WHITE)
var landed:=[false,false]
var tips: Array[MeshInstance3D]=[]
var water_y:=14.03

func build(shell: Shell,ecology: Plants):
	town=shell
	plants=ecology
	name="Canal"
	leaf_mat.vertex_color_use_as_albedo=true
	leaf_mat.roughness=.86
	_natural()
	_root()
	_soak()
	_stairs()
	for i in 2:
		_make_stand(i)
	_forest()
	reset()

func _natural():
	# Re-angle the approved folded broad leaf about its supporting branch so that
	# the projected span in this morning light covers just the first ~1.8 metres.
	# Use the same transformed triangles for light queries and rendering.
	var original:=town.natural
	var verts:=original.global_transform*original.mesh.get_faces()
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in verts:
		var u:=Vector3(p.x-6.0,p.y-16.79,p.z+86.75)
		var v:=Vector3((u.x-u.z)*.96,u.y*.21,(u.x+u.z)*.361)
		st.add_vertex(v)
	st.generate_normals()
	var anchor:=Vector3(5.305,17.061,-84.20)
	original.mesh=st.commit()
	original.global_transform=Transform3D(Basis.IDENTITY,anchor)
	original.material_override=C.cardstock(Color("#8eae5a"))
	shade=original
	natural_body=town._trimesh(original,2)
	var stalk:=C.cardstock(Color("#588546"))
	C.beam(self,"LeafVein",anchor+Vector3(0,.11,1.),anchor+Vector3(0,.105,-.91),.027,stalk,6)
	C.beam(self,"ArchingStem",Vector3(7.33,17.3,-85.42),Vector3(6.26,17.52,-84.38),.058,stalk,6)
	C.beam(self,"ArchingStem",Vector3(6.26,17.52,-84.38),anchor,.048,stalk,6)

func _root():
	var elbow:=Vector3(5.26,14.91,-86.34)
	var root_length:=ROOT.distance_to(elbow)+elbow.distance_to(LIP)
	vine=plants.plant("Vine_CanalBridge",[ROOT,elbow,LIP,GOAL],false,1.28,.116,root_length)
	vine.bridge_origin_distance=root_length
	vine.retract_speed=2.23
	vine.grow_speed=1.11
	vine.light_lookahead=.05
	vine.leaf_spacing=.229
	vine.leaf_scale=1.23
	vine.curl_zone_max=.54
	green=plants.plant("Vine_CanalGreen",[Vector3(1.64,15.18,-83.57),Vector3(1.82,15.67,-83.8),Vector3(1.68,16.05,-84.19),Vector3(2.17,16.43,-84.31),Vector3(1.90,16.76,-84.77)],true,0,.085)
	green.leaf_scale=1.9
	sprig=C.group(self,"HarvestableSprig",L.CANAL_GREEN)
	for i in 2:
		var tip:=town.first("Canal_近岸可采叶"+str(i+1))
		tip.show()
		tips.append(tip)
		tip.reparent(sprig,true)
		tip.material_override=C.cardstock(Color("#76ab4d"))

func _stairs():
	var stone:=C.cardstock(Color("#c5b7a8"))
	var pale:=C.cardstock(Color("#e9dfce"))
	for i in 5:
		var h:=.168*(i+1)
		var x:=7.21+.334*i
		C.box(self,"HighStandStep",Vector3(x,15.21+h*.5,-83.15),Vector3(.336,h,1.24),stone,2)
		C.box(self,"LightEdge",Vector3(x,15.21+h-.02,-83.15),Vector3(.339,.045,1.25),pale,2)
	C.ramp(self,"HighStandRamp",Vector3(7.035,15.21,-83.15),Vector3(8.72,16.05,-83.15),1.24)
	C.box(self,"TopLanding",Vector3(9.28,15.60,-83.15),Vector3(1.21,.9,1.24),stone,3)
	C.box(self,"LandingCap",Vector3(9.28,16.033,-83.15),Vector3(1.222,.04,1.24),pale)
	C.box(self,"Retaining",Vector3(9.81,15.95,-83.19),Vector3(.139,.76,1.14),stone,3)

func _soak():
	var glaze:=C.mat(Color("#527d80"))
	var stream:=C.mat(Color("#78cdd3"),.18)
	stream.roughness=.24
	C.box(self,"ShallowStep",L.SOAK-Vector3.UP*.057,Vector3(.91,.16,.66),glaze,1)
	bath=C.box(self,"ShallowWater",L.SOAK+Vector3.UP*.035,Vector3(.81,.033,.55),stream)
	for i in [-1,1]:
		C.box(self,"Rim",L.SOAK+Vector3(i*.442,.044,0),Vector3(.056,.123,.68),arm_mat)
		C.box(self,"Rim",L.SOAK+Vector3(0,.044,i*.317),Vector3(.89,.123,.053),arm_mat)
	C.beam(self,"Bamboo",Vector3(2.19,15.48,-85.11),Vector3(2.60,15.455,-84.64),.051,arm_mat)
	C.beam(self,"Trickle",Vector3(2.60,15.455,-84.64),L.SOAK,.028,stream,5)
	dip=C.mesh(self,"LotusUnfold",L.SOAK+Vector3.UP*.12,_lotus_mesh(),leaf_mat)
	dip.hide()
	var creek:=C.mat(Color("#468f9a"),.066)
	creek.roughness=.32
	water=C.box(self,"CanalSurface",Vector3(6.21,water_y,-88.09),Vector3(23.0,.052,6.21),creek)
	var foam:=C.mat(Color(.67,.96,.98,.54),.2)
	for i in 30:
		var mi:=C.ring(self,"BrokenRipple",Vector3.ZERO,.106,.007,foam)
		mi.scale=Vector3(2.3,1,.68)
		ripple.append(mi)

func soak():
	dip_age=0.
	dip.show()
	dip.scale=Vector3.ONE

func _lotus_mesh() -> ArrayMesh:
	# Unit = folded pattern size. Only water changes this scale to 2.4.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center:=Vector3(0,-.043,0)
	var dark:=Color("#217663")
	var mid:=Color("#56a96c")
	var light:=Color("#abd66e")
	var vein:=Color("#d1de82")
	for i in 24:
		var a:=TAU*i/24.
		var b:=TAU*(i+1)/24.
		var one:=Vector3(cos(a),0,sin(a))
		var two:=Vector3(cos(b),0,sin(b))
		var ridge:=i%2==0
		var tip1:=one*(.524 if ridge else .48)+Vector3.UP*(.035 if ridge else -.008)
		var tip2:=two*(.48 if ridge else .524)+Vector3.UP*(-.008 if ridge else .035)
		var p1:=one*.262+Vector3.UP*(.019 if ridge else -.028)
		var p2:=two*.262+Vector3.UP*(-.028 if ridge else .019)
		C.Geometry.add_flat_tri(st,center,p1,p2,vein,mid if ridge else dark,dark if ridge else mid)
		C.Geometry.add_flat_quad(st,p1,tip1,tip2,p2,mid if ridge else dark,light if ridge else mid,mid if ridge else light,dark if ridge else mid)
		if ridge:
			C.Geometry.add_flat_tri(st,center+Vector3.UP*.009,tip1+Vector3.UP*.005,p1+two*.021+Vector3.UP*.003,vein,vein,light)
	return st.commit()

func _make_stand(i: int):
	var base: Vector3=STANDS[i]
	var delta: Vector3=CENTERS[i]-base
	var name_tag:="High" if i else "Low"
	var pivot:=C.group(self,name_tag+"ShadePivot",base)
	var arm:=C.group(pivot,"FoldingBracket")
	C.beam(arm,"Rod",Vector3.ZERO,delta,.042,arm_mat)
	C.beam(arm,"Brace",Vector3.DOWN*.57,delta*.64,.032,arm_mat)
	C.beam(arm,"BrassAxis",Vector3.UP*.16,Vector3.DOWN*.11,.089,twine)
	C.beam(arm,"LotusPin",delta+Vector3.DOWN*.14,delta+Vector3.UP*.15,.061,twine)
	var leaf:=C.mesh(pivot,name_tag+"SoakedLotus",delta,_lotus_mesh(),leaf_mat)
	leaf.scale=Vector3.ONE*FOLD_SCALE
	# Bake expansion into the collider, with the rigid parent rotating both pieces.
	var tri:=ConcavePolygonShape3D.new()
	tri.set_faces(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*FOLD_SCALE),Vector3.ZERO)*leaf.mesh.get_faces())
	tri.backface_collision=true
	var body:=C.solid(pivot,name_tag+"ShadeOccluder",delta,tri,2)
	var preview:=C.group(self,name_tag+"Projection")
	for j in 22:
		var a:=TAU*j/22.
		var b:=a+.18
		var p1:=Vector3(cos(a),0,sin(a))*1.17
		var p2:=Vector3(cos(b),0,sin(b))*1.17
		C.beam(preview,"Arc",p1,p2,.012,ink,5).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var socket:=C.ring(self,"Collar",base-Vector3.UP*(1.25 if i else 1.),.157,.017,twine)
	stands.append({"arm":arm,"pivot":pivot,"leaf":leaf,"body":body,"preview":preview,"socket":socket,"angle":START_ANGLES[i],"paper":"","id":name_tag})

func _forest():
	end_print=C.group(self,"ForestEdge",L.FAR)
	var stain:=C.mat(Color("#795744"))
	for i in 3:
		var g:=C.group(end_print,"HalfMoonHeel",Vector3(.17 if i%2==1 else -.17,.002,-.13+i*.48))
		g.rotation.y=deg_to_rad(11.0)
		var shoe:=C.beam(g,"Toe",Vector3(0,0,-.11),Vector3(0,.009,-.11),.091,stain,9)
		shoe.scale.z=1.5
		var heel:=C.group(g,"HeelCut")
		heel.rotation.x=-PI*.5
		C.arc(heel,Vector3(0,-.072,.005),Vector3(.062,0,0),.026,stain,-.32,PI+.15,9)
	var path:=C.group(self,"ForestMist",Vector3(5.77,16.72,-98.34))
	for i in 6:
		var q:=QuadMesh.new()
		q.size=Vector2(8.2+i,3.+i*.52)
		var m:=ShaderMaterial.new()
		m.shader=preload("res://shaders/black_ink_mist.gdshader")
		m.set_shader_parameter("mist_color",Color(.61,.78,.76,.34))
		m.set_shader_parameter("opacity_mul",.58)
		m.set_shader_parameter("time_offset",i*2.17)
		var puff:=C.mesh(path,"Mist",Vector3(1.82*sin(i*3.),i*.47,-i*1.1),q,m)
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func reset():
	for i in stands.size():
		stands[i].angle=START_ANGLES[i]
		stands[i].paper=""
		update(i)
		stands[i].preview.hide()
		tips[i].show()
	dip.hide()
	dip_age=-1.
	sprig.show()

func update(i: int):
	var s: Dictionary=stands[i]
	var used:=not str(s.paper).is_empty()
	s.pivot.rotation.y=TAU*int(s.angle)/WHEEL_STEPS
	s.pivot.visible=used
	s.body.collision_layer=2 if used else 0
	s.preview.visible=used
	var pos: Vector3=s.leaf.global_position
	var projected:=pos-L.SUN*(pos.y-15.287)
	s.preview.position=Vector3(projected.x,15.345,projected.z)
	s.socket.material_override=ink if used else twine

func place(i: int, paper_id: String):
	stands[i].paper=paper_id
	update(i)

func rotate_leaf(i: int, dir: int):
	stands[i].angle=posmod(stands[i].angle+dir+12,24)-12
	update(i)

func retrieve(i: int) -> String:
	var paper_id: String=stands[i].paper
	stands[i].paper=""
	update(i)
	return paper_id

func describe() -> Array:
	var result: Array=[]
	for s in stands:
		var p: Vector3=s.leaf.global_position
		result.append({"paper":s.paper,"angle":s.angle,"degrees":s.angle*15,"position":[p.x,p.y,p.z],"id":s.id})
	return result

func load_stands(data: Array):
	for i in mini(data.size(),stands.size()):
		stands[i].angle=int(data[i].angle)
		stands[i].paper=data[i].paper
		update(i)

func _process(dt: float):
	age+=dt
	if dip_age>=0.:
		dip_age+=dt
		dip.position.y=L.SOAK.y+.13+.24*smoothstep(.2,1.05,dip_age)
		dip.scale=Vector3.ONE*lerpf(1.,FOLD_SCALE,smoothstep(.12,.91,dip_age))
		dip.rotation.y=dip_age*.44
		if dip_age>1.22:
			dip.hide()
			dip_age=-1.
	for i in ripple.size():
		var x:=fposmod(i*3.57-age*.77,19.)-3.71
		var z:=-85.83-fposmod(i*4.317,4.66)
		ripple[i].position=Vector3(x,water_y+.046+.012*sin(age*2.+i),z)
		ripple[i].scale.x=2.15+1.32*sin(i*2.4+age*1.5)
