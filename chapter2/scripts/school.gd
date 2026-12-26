extends Node3D
const C=preload("res://scripts/paper_craft.gd")
const L=preload("res://scripts/landmarks.gd")
const NPC=preload("res://scripts/paper_npc.gd")
const FLOOR:=11.232
const DOORSTEP:=Vector3(-8.55,11.233,-58.98)
const AT_DESK:=Vector3(-7.73,11.234,-60.36)
const NOSE:=Vector3(-6.07,11.232,-60.70)
const PUP:=Vector3(-6.18,11.232,-60.07)
var oak:=C.cardstock(Color("#9f6345"))
var dark:=C.cardstock(Color("#754531"))
var honey:=C.cardstock(Color("#d09a62"))
var board:=C.cardstock(Color("#305955"))
var sage:=C.cardstock(Color("#68978a"))
var trim:=C.cardstock(Color("#dfbc89"))
var ivory:=C.cardstock(Color("#ffeac0"))
var red:=C.cardstock(Color("#b94f37"))
var chalk:=C.mat(Color("#fff1cc"),.14)
var brass:=C.mat(Color("#d9a450"),.05,.62)
var npcs: Dictionary={}
var dog: NPC
var mark: NPC
var stool: Node3D
var packet: Node3D
var drawer_bag: Node3D
var crumbs: Array[Node3D]=[]
var resolved:=false
var reveal_time:=-1.
var drawer: Node3D
var day:=false
var visitor:=false
var stool_block: StaticBody3D
var hint_light: OmniLight3D
var desk_count:=0
var bag_pivot: Node3D
var event_cam:=false

func build():
	name="SchoolAndNeighbors"
	_architecture()
	_interior()
	_actors()
	_mischief()
	reset()

func _span(id: String, x1: float,x2: float,y1: float,y2: float,z1: float,z2: float, m: Material):
	return C.box(self,id,Vector3(x1+x2,y1+y2,z1+z2)*.5,Vector3(x2-x1,y2-y1,z2-z1),m,19)

func _architecture():
	var white:=C.cardstock(Color("#f0eadd"))
	var stone:=C.cardstock(Color("#c6b8a8"))
	# The central gable was a second full-depth solid. Keep the exact high volume,
	# return ends and projecting base while cutting a continuous glazed vestibule below.
	_span("SchoolWest",-18.61,-18.39,11.20,16.67,-68.53,-58.13,white)
	_span("SchoolNorth",-18.39,2.19,11.20,16.67,-68.53,-68.31,white)
	_span("SouthL",-18.39,-10.46,11.20,16.67,-58.35,-58.13,white)
	_span("SouthR",-5.96,2.19,11.20,16.67,-58.35,-58.13,white)
	_span("GableAbove",-10.46,-5.96,14.75,19.75,-69.73,-57.36,white)
	_span("GableNorth",-10.46,-5.96,11.55,14.75,-69.73,-68.53,white)
	for xs in [[-10.46,-9.02],[-7.40,-5.96]]:
		_span("Plinth",xs[0],xs[1],11.23,11.55,-58.35,-57.36,stone)
		_span("GableLeg",xs[0],xs[1],11.55,14.75,-58.35,-57.36,white)
	_span("GableLintel",-9.02,-7.40,13.53,14.75,-58.35,-57.36,white)
	_span("EastNorth",1.97,2.19,11.2,16.67,-68.31,-65.74,white)
	_span("EastSouth",1.97,2.19,11.2,16.67,-64.04,-58.35,white)
	_span("EastLintel",1.97,2.19,13.55,16.67,-65.74,-64.04,white)
	_span("BeamCeiling",-18.39,1.97,14.65,14.74,-68.31,-58.35,ivory)
	_span("Floor",-18.39,1.97,11.20,FLOOR,-68.31,-58.35,trim)
	# Rear passage is open at both ends, with the east exit always operable in daylight.
	_span("BlackboardPartition",-14.62,-5.04,11.23,14.65,-66.19,-66.01,white)
	_span("CorridorPier",-3.45,-3.22,11.23,14.65,-63.80,-58.35,white)
	for x in [-9.065,-7.355]:
		C.box(self,"EntryJamb",Vector3(x,12.39,-57.32),Vector3(.09,2.32,.12),oak)
	C.box(self,"Transom",Vector3(-8.21,13.57,-57.32),Vector3(1.84,.11,.14),dark)
	C.box(self,"EnamelSchoolSign",Vector3(-8.21,14.04,-57.306),Vector3(1.65,.49,.08),board)
	C.lettering(self,"SchoolName",Vector3(-8.21,14.04,-57.26),"山 底 学 堂",.205,Color("#ffe0ad"))
	for i in 28:
		var z:=-58.535-i*.352
		var tint:=trim if i%4!=0 else C.cardstock(Color("#d7af7e"))
		C.box(self,"Floorboard",Vector3(-8.21,FLOOR+.002,z),Vector3(20.31,.004,.347),tint)
	for x in [-17.6,-14.17,-11.23,-8.21,-5.19,-2.15,.86]:
		C.box(self,"CrossBeam",Vector3(x,14.52,-63.3),Vector3(.17,.23,9.98),dark)
	for z in [-58.46,-63.22,-66.27,-68.14]:
		C.box(self,"LongBeam",Vector3(-8.21,14.49,z),Vector3(20.33,.24,.16),oak)
	for x in [-15.70,-11.95,-4.47,-.72]:
		var center:=Vector3(x,13.02,-58.402)
		C.box(self,"RicePaperGlass",center,Vector3(1.36,1.43,.05),C.mat(Color("#ffda94"),1.35))
		for i in [-1,0,1]:
			C.box(self,"Muntin",center+Vector3(i*.69,0,-.04),Vector3(.052,1.51,.08),dark)
			C.box(self,"Mullion",center+Vector3(0,i*.728,-.04),Vector3(1.43,.059,.086),oak)
		C.box(self,"Sill",center+Vector3(0,-.747,-.095),Vector3(1.6,.087,.26),honey)
		C.lamp(self,"WindowGlow",center+Vector3(0,0,-.58),Color("#ffc379"),1.4,5.)
	for z in [-66.,-68.25]:
		C.box(self,"Skirt",Vector3(-9.83,11.66,z+.036),Vector3(9.6,.84,.07),sage)
		C.box(self,"Trim",Vector3(-9.83,12.09,z+.071),Vector3(9.62,.076,.08),oak)
	for x in [-16.27,-9.53,-3.12,.37]:
		C.lamp(self,"PaperBounce",Vector3(x,13.64,-63.23),Color("#ffe9ca"),1.28,7.5)
		C.lamp(self,"HallLight",Vector3(x,13.25,-67.13),Color("#ffe4b6"),.9,5.51)

func _interior():
	var chalkboard:=C.group(self,"Chalkboard",Vector3(-9.78,13.02,-65.884))
	C.box(chalkboard,"Wood",Vector3.ZERO,Vector3(5.98,1.85,.11),oak)
	C.box(chalkboard,"Slate",Vector3(0,0,.062),Vector3(5.80,1.68,.03),board)
	C.box(chalkboard,"ChalkShelf",Vector3(0,-.86,.116),Vector3(5.98,.06,.198),honey)
	C.lettering(chalkboard,"Lesson",Vector3(-1.35,.13,.084),"今天的手工课\n\n对折　展开　沿线压平",.21,Color("#fff3c9"))
	for j in 3:
		var x:=.28+j*.935
		var pt:=Vector3(x,.085,.09)
		var a:=pt+Vector3(-.28,-.28,0)
		var b:=pt+Vector3(.28,-.28,0)
		var c:=pt+Vector3(.28,.28,0)
		var d:=pt+Vector3(-.28,.28,0)
		for pair in [[a,b],[b,c],[c,a] if j>0 else [c,d],[d,a] if j<2 else [b,pt]]:
			C.beam(chalkboard,"FoldLine",pair[0],pair[1],.011,chalk,5)
		if j==1:C.beam(chalkboard,"Line",c,d,.01,chalk,5)
		if j<2:C.lettering(chalkboard,"Arrow",pt+Vector3(.47,0,0),"→",.16,Color("#ffe1a6"))
	for x in [-13.43,-10.49,L.DESK.x]:
		for z in [-63.84,L.DESK.z]:
			_desk(Vector3(x,FLOOR,z),x==L.DESK.x and z==L.DESK.z)
	for x in [-17.87,-3.81]:
		var shelf:=C.group(self,"OakBookcase",Vector3(x,FLOOR,-61.1))
		shelf.rotation.y=PI*.5 if x< -10 else -PI*.5
		C.box(shelf,"Spine",Vector3(0,1.,-.153),Vector3(3.29,2.,.09),dark)
		C.blocker(shelf,"BookcaseBody",Vector3(0,1.,0),Vector3(3.32,2.,.42),19)
		for j in 5:
			C.box(shelf,"Shelf",Vector3(0,.075+j*.47,0),Vector3(3.4,.065,.4),honey)
			if j==4:break
			for i in 15:
				var h:=.25+(.063*((i*13+j)%3))
				C.box(shelf,"Spine",Vector3(-1.48+i*.208,.11+j*.47+h/2,0),Vector3(.18,h,.24),[red,ivory,board,trim,sage][(i*3+j)%5])
	for z in [-60.3,-64.85]:
		for x in [-12.04,-6.58]:
			var cord:=Vector3(x,14.46,z)
			C.beam(self,"Cord",cord,cord-Vector3.UP*.57,.018,dark)
			C.mesh(self,"Shade",cord-Vector3.UP*.63,C.Geometry.build_origami_sky_lantern(.19,.28),C.mat(Color("#ffcd76"),1.25))
			C.lamp(self,"Light",cord-Vector3.UP*1.01,Color("#ffe1ad"),.95,4.43)
	var arrow:=C.group(self,"RearWay",Vector3(1.91,13.11,-63.15))
	arrow.rotation.y=-PI*.5
	C.box(arrow,"Sign",Vector3.ZERO,Vector3(1.46,.41,.06),board)
	C.lettering(arrow,"Text",Vector3(0,0,.04),"←　后 廊",.195,Color("#fff3d3"))

func _desk(at: Vector3, special: bool):
	desk_count+=1
	var desk:=C.group(self,"MarkDesk" if special else "StudentDesk",at)
	for x in [-.595,.595]:
		for z in [-.286,.286]:
			C.box(desk,"Leg",Vector3(x,.35,z),Vector3(.088,.70,.088),oak)
		C.box(desk,"Strut",Vector3(x,.17,0),Vector3(.076,.072,.622),honey)
	C.box(desk,"Fascia",Vector3(0,.598,-.32),Vector3(1.19,.20,.062),dark)
	C.box(desk,"Top",Vector3(0,.741,0),Vector3(1.45,.084,.857),honey,0,.015)
	C.box(desk,"Edge",Vector3(0,.694,.406),Vector3(1.42,.028,.042),dark)
	C.blocker(desk,"DeskContact",Vector3(0,.39,0),Vector3(1.33,.78,.76),3)
	var slide:=C.group(desk,"LowDrawer",Vector3(0,0,.253 if special else 0.))
	C.box(slide,"Tray",Vector3(0,.424,0),Vector3(1.088,.045,.694),oak)
	for side in [-1.,1.]:
		C.box(slide,"Side",Vector3(side*.529,.542,0),Vector3(.038,.199,.70),dark)
	C.box(slide,"DrawerFront",Vector3(0,.526,.34),Vector3(1.097,.198,.053),oak)
	C.box(slide,"Pull",Vector3(0,.54,.39),Vector3(.23,.044,.071),brass)
	var ink := C.mat(Color("#364354"))
	var book:=C.group(desk,"Notebook",Vector3(-.16,.796,-.005))
	book.rotation.y=-.27 if special else .098
	C.box(book,"Cover",Vector3.ZERO,Vector3(.47,.033,.315),red if special else sage)
	C.box(book,"Pages",Vector3.UP*.022,Vector3(.456,.022,.303),ivory)
	for i in 5:
		C.box(book,"Ink",Vector3(-.081,.034,-.093+.038*i),Vector3(.18,.002,.006),ink)
	C.beam(book,"Pencil",Vector3(.25,.037,-.12),Vector3(.38,.037,.095),.012,brass,6)
	var chair:=C.group(desk,"CrookedChair" if special else "Chair",Vector3(.74 if special else 0.,0,.76))
	chair.rotation.y=-.65 if special else .02
	for x in [-.209,.209]:
		C.box(chair,"Leg",Vector3(x,.21,-.19),Vector3(.053,.42,.053),dark)
		C.box(chair,"Back",Vector3(x,.43,.19),Vector3(.053,.86,.053),dark)
	C.box(chair,"Seat",Vector3(0,.431,0),Vector3(.54,.068,.47),honey)
	C.box(chair,"BackRest",Vector3(0,.783,.193),Vector3(.514,.188,.055),oak)
	C.blocker(chair,"ChairContact",Vector3(0,.42,0),Vector3(.482,.84,.44),1)
	if special:
		drawer=slide
		C.box(desk,"Badge",Vector3(-.39,.64,.418),Vector3(.332,.104,.018),ivory)
		C.lettering(desk,"Mark",Vector3(-.39,.643,.431),"马 克",.071,Color("#674335"))
		C.mesh(desk,"PaperBird",Vector3(.32,.842,.00),C.Geometry.build_origami_swallow(.27),preload("res://scripts/luminous_paper.gd").guide())

func _npc(id: String, who: String, role: String, point: Vector3, yaw: float) -> NPC:
	var person:=NPC.new()
	add_child(person)
	person.setup(id,who,role,point,yaw)
	npcs[id]=person
	return person

func _actors():
	_npc("watch","守夜纸人","gatekeeper",L.WATCH,-.88)
	_npc("linen","晾纸人","binder",L.RESIDENT,.28)
	_npc("dye","染纸人","dyer",Vector3(4.81,10.2,-50.31),-1.85)
	mark=_npc("mark","马克","mark",L.MARK,1.38)
	dog=_npc("corner","Corner","corner",NOSE,PI)

func _bag(parent: Node3D, at: Vector3) -> Node3D:
	var bag:=C.group(parent,"BittenSnackBag",at)
	var wrap:=C.mat(Color("#c7502b"))
	C.box(bag,"WaxPaper",Vector3.ZERO,Vector3(.149,.168,.064),wrap,0,.011)
	for j in 5:
		var tab:=Vector3(-.060+j*.03,.083,.0)
		if j<3:
			C.box(bag,"Crimp",tab,Vector3(.03,.025,.056),ivory).rotation.z=.26
		C.box(bag,"Crimp",Vector3(tab.x,-.08,.0),Vector3(.03,.017,.065),ivory)
	C.box(bag,"Band",Vector3(0,0,.033),Vector3(.151,.057,.003),ivory)
	C.beam(bag,"Seal",Vector3(0,0,.034),Vector3(0,0,.038),.022,red,6)
	return bag

func _mischief():
	packet=_bag(dog._body_pivot,Vector3(.0,.237,.271))
	packet.rotation=Vector3(-.27,.07,-.14)
	drawer_bag=_bag(drawer,Vector3(.228,.546,.18))
	drawer_bag.rotation.x=-.65
	hint_light=C.lamp(self,"DeskGlow",Vector3(-6.13,11.92,-59.76),Color("#ffc28b"),.72,3.67)
	stool=C.group(self,"LightPaperStool",Vector3(-6.64,FLOOR+.205,-60.17))
	stool.rotation=Vector3(.1,.35,1.49)
	for x in [-.146,.146]:
		for z in [-.127,.127]:
			C.box(stool,"StoolLeg",Vector3(x,.012,z),Vector3(.039,.32,.039),oak)
	C.box(stool,"StoolSeat",Vector3(0,.19,0),Vector3(.396,.053,.38),sage)
	stool_block=C.blocker(stool,"TippedStool",Vector3.ZERO,Vector3(.39,.41,.383),1)
	var crumb:=C.mat(Color("#b36731"))
	var paw:=C.mat(Color("#956045"))
	var rng:=RandomNumberGenerator.new()
	rng.seed=1193
	for i in 41:
		var t:=rng.randf()
		var pos:=Vector3(-8.08,FLOOR+.023,-58.49).lerp(Vector3(-6.12,FLOOR+.023,-60.54),t)
		pos.x+=rng.randf_range(-.33,.28)
		pos.z+=rng.randf_range(-.3,.3)
		var m:=C.box(self,"Crumb",pos,Vector3(.045,.027,.039)*rng.randf_range(.51,1.31),crumb if i%4 else ivory)
		m.rotation.y=rng.randf()*PI
		m.rotation.z=rng.randf()*.44
		crumbs.append(m)
	for i in 5:
		var a:=Vector3(-7.7,FLOOR+.009,-58.94).lerp(Vector3(-6.03,FLOOR+.009,-60.1),i*.225)
		a.x+=.068 if i%2 else -.068
		C.beam(self,"Paw",a,a+Vector3.UP*.003,.033,paw,6)
		for j in 3:
			var p:=a+Vector3(.013+j*.026,0,-.058+j*.018)
			C.beam(self,"Pad",p,p+Vector3.UP*.004,.013,paw,6)
	for i in 6:
		var page:=C.box(self,"LoosePage",Vector3(-5.62+.44*sin(i*1.4),FLOOR+.009+i*.002,-60.24+.66*cos(i*1.6)),Vector3(.21,.004,.31),ivory if i%3 else red)
		page.rotation.y=i*1.58

func _put(n: NPC, pos: Vector3):
	n.position=pos
	n.target_pos=pos
	n.is_moving=false

func reset():
	_put(mark,L.MARK)
	_put(dog,NOSE)
	stool.position=Vector3(-6.64,FLOOR+.205,-60.17)
	stool_block.collision_layer=1
	drawer.position.z=.253
	visitor=false
	resolved=false
	reveal_time=-1.
	toggle_day(false)
	packet.hide()
	drawer_bag.show()
	dog.hide()

func toggle_day(lit: bool):
	day=lit
	npcs.linen.visible=lit
	npcs.dye.visible=lit
	mark.visible=lit
	npcs.watch.visible=not lit

func invite():
	visitor=true
	_put(mark,DOORSTEP)
	mark.rotation.y=2.37
	dog.show()

func reveal(instant:=false):
	resolved=true
	dog.show()
	stool_block.collision_layer=0
	packet.show()
	drawer_bag.hide()
	if instant:
		reveal_time=3.
		stool.position=Vector3(-6.95,FLOOR+.205,-59.87)
		drawer.position.z=.354
		_put(dog,PUP)
		_put(mark,AT_DESK)
		dog.rotation.y=-.66
		mark.rotation.y=1.45
	else:
		reveal_time=0.
		dog.set_walk_target(PUP)

func tick(dt: float, chloe: Vector3, speaker: String):
	if reveal_time>=0.0:
		reveal_time+=dt
		stool.position=Vector3(-6.64,FLOOR+.205,-60.17).lerp(Vector3(-6.95,FLOOR+.205,-59.87),smoothstep(0,.39,reveal_time))
		drawer.position.z=lerpf(.253,.354,smoothstep(0,.33,reveal_time))
		if reveal_time>.47 and reveal_time-dt<=.47:
			mark.set_walk_target(AT_DESK)
	for id in npcs:
		var npc:NPC=npcs[id]
		if npc.visible:
			var look:=chloe
			if id=="mark" and visitor:look=dog.global_position
			if id=="corner":
				look=mark.global_position if resolved else Vector3.ZERO
			npc.tick(dt,look,speaker==id)
