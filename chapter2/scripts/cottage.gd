extends Node3D
## The original Chapter 1 cardstock set, mounted in the V4E cottage.
const C=preload("res://scripts/paper_craft.gd")
const L=preload("res://scripts/landmarks.gd")
const SOFA=preload("res://assets/furniture/01_Origami_Loveseat_Sofa.glb")
const DESK=preload("res://assets/furniture/05_Origami_Writing_Desk_Set.glb")
const BOOKCASE=preload("res://assets/furniture/06_Origami_Sliding_Bookcase.glb")
const FIREPLACE=preload("res://assets/furniture/08_Origami_Cardstock_Fireplace.glb")
const MATTE=preload("res://assets/furniture/01_Origami_Pine_Tree_Sizing_Matte.png")
const MATTE_MEAN=224.221795/255.
const MANTEL=Vector3(9.168,7.65,-38.98)
const WRITING_TOP=Vector3(12.22,8.399,-40.73)
var manual:Node3D
var plant:Node3D
var papers:={}
var ivory:=C.cardstock(Color("efe7d6"))
var paper:=C.cardstock(Color("f7f4ec"))
var snow:=C.cardstock(Color("faf8f2"))
var fold:=C.cardstock(Color("e4dac6"))

func _mount(scene:PackedScene,at:Vector3,yaw:=0.,size:=Vector3.ONE)->Node3D:
	var model:Node3D=scene.instantiate()
	model.name=scene.resource_path.get_file().get_basename()
	model.position=at
	model.rotation.y=yaw
	model.scale=size
	for kind in ["AnimationPlayer","Light3D","Camera3D"]:
		for node in model.find_children("*",kind,true,false):node.free()
	for part in model.find_children("*","MeshInstance3D",true,false):
		if String(part.name).begins_with("Tongue_"):
			part.free()
			continue
		for j in part.mesh.get_surface_count():
			var src=part.mesh.surface_get_material(j)
			if not src is StandardMaterial3D or src.roughness_texture or src.roughness>MATTE_MEAN:continue
			if not papers.has(src):
				var m=src.duplicate()
				m.roughness_texture=MATTE
				m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				m.roughness=src.roughness/MATTE_MEAN
				papers[src]=m
			part.set_surface_override_material(j,papers[src])
	add_child(model)
	return model

func furnish():
	name="CottageInterior"
	_paper_floor()
	var sofa:=_mount(SOFA,Vector3(9.275,7.65,-36.917),PI*.5)
	C.blocker(sofa,"Seat",Vector3(0,.307,0),Vector3(1.81,.614,.8485))
	C.blocker(sofa,"Back",Vector3(0,.806,-.297),Vector3(1.81,.384,.246))
	C.lamp(sofa,"SoftFirelight",Vector3(.24,1.55,.89),Color("ffe4bd"),.72,3.36)
	_hearth()
	_writing_set()
	_bookcase()

func _hearth():
	var mantel:=_mount(FIREPLACE,MANTEL,PI*.5)
	C.blocker(mantel,"Fireplace",Vector3(0,.8255,0),Vector3(1.915,1.651,.683))
	# Six stepped courses of the Chapter 1 folded flue, up to this loft.
	var h:float=(10.42-MANTEL.y-1.651)/6.
	for k in 6:
		var w:=1.34-k*.093
		for i in 5:
			C.box(mantel,"Course",Vector3((i-2)*w/5.,1.651+(k+.5)*h,-.024-k*.019),
				Vector3(w/5.-.004,h,.60-k*.041),[ivory,paper,fold,paper][(k+i)%4],0,.004)

func _writing_set():
	var size:=Vector3(1.225,1.,1.225)
	var pos:=WRITING_TOP-Vector3(0,.749,-.261245)*size
	var desk:=_mount(DESK,pos,0.,size)
	plant=C.group(desk,"DeskPlant")
	var chair:=C.group(desk,"WritingChair")
	for part in desk.find_children("*","MeshInstance3D",true,false):
		if "Pot |" in part.name or "Plant |" in part.name:part.reparent(plant,true)
		elif "Desk chair |" in part.name:part.reparent(chair,true)
	chair.position=Vector3(.264,0,-.129)
	C.blocker(self,"Desk",pos+Vector3(0,.3745,-.261245)*size,Vector3(1.31,.749,.658)*size)
	C.blocker(self,"Chair",pos+(chair.position+Vector3(0,.4035,.35725))*size,Vector3(.414,.807,.466)*size)
	# The window vine grows from a larger copy of the desk's folded paper pot.
	var pot:=C.group(self,"WindowPlanter",L.POT)
	var planter:=C.group(pot,"FoldedSleeve")
	var bounds:=AABB()
	for part in plant.get_children():
		if not "Pot |" in part.name:continue
		var piece=part.duplicate()
		planter.add_child(piece)
		var box:AABB=piece.transform*piece.get_aabb()
		bounds=box if not bounds.has_volume() else bounds.merge(box)
	var factor:=.493/bounds.size.y
	planter.scale=Vector3.ONE*factor
	planter.position=-(bounds.get_center()-Vector3.UP*bounds.size.y*.5)*factor
	var contact:=CylinderShape3D.new()
	contact.radius=bounds.size.x*factor*.5
	contact.height=.493
	C.solid(pot,"PotRim",Vector3.UP*.2465,contact)
	C.lamp(pot,"WindowBounce",Vector3(-.372,.83,-.61),Color("ffebce"),.81,2.39)

func _bookcase():
	var size:=1.25
	var pos:=Vector3(L.BOOK.x,7.65,-40.982)
	_mount(BOOKCASE,pos,0.,Vector3.ONE*size)
	C.blocker(self,"Shelves",pos+Vector3.UP*.5135*size,Vector3(1.086,1.027,.4148)*size)
	C.lamp(self,"Books",pos+Vector3(.39,1.91,.95),Color("ffe4bc"),.84,3.67)
	manual=C.group(self,"FrogManual",pos+Vector3(.0,1.027*size+.207,.065))
	manual.rotation=Vector3(-.21,-.2,0)
	var cloth:=C.cardstock(Color("d6c9ac"))
	var gilt:=C.mat(Color("efca75"),.38)
	C.box(manual,"TextBlock",Vector3.ZERO,Vector3(.319,.388,.073),ivory)
	for z in [-.043,.043]:
		C.box(manual,"Cover",Vector3(0,0,z),Vector3(.342,.405,.017),cloth,0,.005)
	C.box(manual,"Spine",Vector3(-.16,0,.002),Vector3(.031,.41,.106),fold,0,.005)
	C.box(manual,"BookPlate",Vector3(.01,.01,.056),Vector3(.258,.325,.007),C.mat(Color("fff6db"),.16))
	C.box(manual,"Ribbon",Vector3(.092,-.143,.059),Vector3(.025,.091,.009),gilt)
	var frog:=C.mesh(manual,"Relief",Vector3(.009,.027,.066),C.Geometry.build_origami_frog(.214),C.mat(Color("638949"),.18))
	frog.rotation.x=PI*.5
	for i in 4:C.box(manual,"Stitch",Vector3(-.152,-.135+i*.09,.059),Vector3(.041,.008,.005),gilt)
	C.lamp(manual,"ReadingGlow",Vector3(.02,.11,.23),Color("ffde93"),.32,.88)

func _paper_floor():
	# Same paper colours and 13 cm repeat as Valley.PaperDetails, batched by stock.
	var stage:=C.group(self,"PaperFloor",Vector3(12.8,7.65,-37.9))
	var board:=C.cardstock(Color("f1eadc"))
	for j in 24:
		C.box(stage,"Board",Vector3(0,-.004,(j-11.5)*.28),Vector3(8.01,.014,.278),[ivory,board,ivory,ivory][j%4],0,.002)
	var rug:=C.group(self,"PaperWeave",Vector3(11.394,7.65,-37.968))
	C.box(rug,"Underlay",Vector3.UP*.007,Vector3(3.288,.006,2.25),fold)
	var tiles:=[[],[],[]]
	var fringe:=[]
	for i in 25:
		for j in 17:
			var weave:int=[0,1,2,1][(i+j)%4] if i>0 and i<24 and j>0 and j<16 else 0
			tiles[weave].append(Vector3((i-12)*.13,.0145,(j-8)*.13))
	for side in [-1,1]:
		for i in 59:fringe.append(Vector3((i-29)*.056,.0075,side*1.178))
	for k in 3:_weave(rug,tiles[k],Vector3(.128,.005,.128),[ivory,paper,snow][k])
	_weave(rug,fringe,Vector3(.032,.006,.103),snow)

func _weave(parent:Node3D,locations:Array,size:Vector3,stock:Material):
	var tile:=BoxMesh.new()
	tile.size=size
	tile.material=stock
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=tile
	batch.instance_count=locations.size()
	for i in locations.size():batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,locations[i]))
	var pieces:=MultiMeshInstance3D.new()
	pieces.multimesh=batch
	parent.add_child(pieces)
