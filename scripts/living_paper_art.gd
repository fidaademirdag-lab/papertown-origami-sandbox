extends Node3D
## Independent pose rig for the original stack. The desk never shares mutable
## geometry or shader parameters with the creature flying around the valley.
const Folds := preload("res://scripts/living_folds.gd")
const Trim := preload("res://scripts/folded_trim.gd")
const GOLD := Color("ffc764")
const CYAN := Color("8ae3d4")
const VERMILION := Color("e26d45")

var muzzle: Node3D
var height := .2
var radius := .22

var _rig := Node3D.new()
var _body := Node3D.new()
var _stock := Trim.stock()
var _mode: String
var _gold: bool
var _water: bool
var _quirky: bool
var _blank: bool
var _sculpted: bool
var _wing_color: Color
var _accent: Color
var _size: Vector3
var _bottom := 0.
var _time := 0.
var _steps := 0.
var _recoil := 0.
var _swell := 1.
var _gaze := 0.
var _eyes: Array[Node3D] = []
var _wings: Array[Node3D] = []
var _fins: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _barrel: Node3D
var _barrel_rest: Vector3
var _tip: Vector3
var _tail: Vector3
var _corners: Array[Vector3] = []
var _smoke: CPUParticles3D
var _aura: OmniLight3D
var _lantern_paper: StandardMaterial3D
var _tassel: Node3D
var _belt: MultiMesh
var _length: float
var _travel := 0.
var _pennant: Node3D
var _trails: Array[Dictionary] = []
var _ribbon := ImmediateMesh.new()
var _ribbon_ink := ShaderMaterial.new()
var _hull: Array[MeshInstance3D] = []
var _fibers: CPUParticles3D
var _wing_impulse := 0.

func setup(nodes: Array, stats: Dictionary, soul: Dictionary) -> void:
	_mode = soul.locomotion
	_gold = stats.craft_tier=="artisan"
	_quirky = stats.craft_tier=="quirky"
	_sculpted = bool(stats.get("sculpted_3d", false)) and nodes.size() == 1
	_blank = not _sculpted and _mode=="GLIDE" and stats.part_count==1 and stats.fold_count==0 and stats.cut_count==0
	_water = stats.material_mix.water>.5
	_accent = CYAN if _water else VERMILION
	_wing_color = GOLD if _gold else _accent
	add_child(_rig)
	_rig.add_child(_body)
	var parts: Array = soul.get("living_parts",[])
	var treads := "paper_treads" in parts or _mode=="TREAD_ROLL"
	var legs := "paper_legs" in parts or _mode in ["HOP","BIPED_WALK"]
	_bottom = .135 if treads else (.158 if legs else .0)
	_clone_paper(nodes,float(stats.get("primary_yaw",0.)))
	_body.position.y = _bottom
	if _blank or _mode=="HOVER_LIFT":
		# Look back over the trailing edge at the player.
		_body.rotation.y = PI+.36
	height = _bottom + _size.y
	radius = clampf(maxf(.42*_size.x, .29*_size.z), .105, .255)
	if treads:
		_make_treads()
	if legs:
		_make_legs()
	if "paper_eyes" in parts or _mode in ["GLIDE","HOP","BIPED_WALK","FLOAT_SWIM"]:
		_make_eyes(soul.get("archetype","")=="dragon")
	if _sculpted and _mode=="GLIDE":
		# Streamers follow the player's real wingtips.
		for tip in _corners:
			_trails.append({"anchor":_joint(_body,tip),"points":[]})
	elif not _sculpted and ("paper_wings" in parts or (_mode=="GLIDE" and int(stats.get("fold_count",0))>0)):
		_make_wings()
	if _mode=="SPIN_WHIRL":
		_spinner_hub()
	var dragon: bool = _mode=="GLIDE" and soul.get("archetype","")=="dragon"
	if dragon:
		_dragon_crest()
	if "paper_fins" in parts or _mode=="FLOAT_SWIM":
		_make_fins()
	if _mode=="FLOAT_SWIM":
		_make_sail()
	if dragon:
		if soul.action=="SHOOT_PELLET":
			_ember_breath()
	elif "paper_cannon" in parts or (soul.action=="SHOOT_PELLET" and _mode=="TREAD_ROLL"):
		_make_cannon()
	elif soul.action=="SHOOT_PELLET":
		muzzle = _joint(_body,_tip+Vector3.FORWARD*.028)
	if _mode=="HOVER_LIFT" or soul.get("archetype","")=="lantern":
		_light_lantern(true)
	elif soul.action=="LIGHT_AURA":
		_light_lantern(false)
	if _mode=="BIPED_WALK":
		_mail_satchel()
	if legs or treads:
		_make_dust()
	if _gold and _trails.is_empty():
		_trails.append({"anchor":_joint(_body,Vector3(0,_size.y*.44,_tail.z)),"points":[]})
	if not _trails.is_empty():
		_make_ribbons()
	if _gold:
		_fibers = _make_motes(_body,Vector3(0,_size.y*.44,_tail.z),false)
		_fibers.emitting = false
	height = maxf(.11,height)
	if not _sculpted:
		_rig.scale.y = .52

func _clone_paper(nodes: Array, yaw: float) -> void:
	var unyaw := Transform3D(Basis(Vector3.UP,-yaw),Vector3.ZERO)
	var canopy := not _sculpted and _mode=="HOVER_LIFT" and nodes.size()==1
	var pieces: Array[MeshInstance3D] = []
	var box := AABB()
	for original in nodes:
		var source: MeshInstance3D = original.mesh_instance
		var mesh := source.mesh
		if not _blank and not _sculpted:
			mesh = Folds.new().inflate(mesh,_mode,nodes.size()>1)
		var piece := _mesh(_body,mesh,source.material_override.duplicate())
		piece.transform = unyaw * original.transform * source.transform
		if canopy:
			# Fit the real folded shade over the octagon without hiding its windows.
			piece.transform = piece.transform.scaled(Vector3.ONE*.60)
		var mat: ShaderMaterial = piece.material_override
		mat.set_shader_parameter("breath",0.)
		mat.set_shader_parameter("iron_progress",-1.)
		var part_box := piece.transform*mesh.get_aabb()
		box = part_box if pieces.is_empty() else box.merge(part_box)
		pieces.append(piece)
		_hull.append(piece)
	_size = box.size
	var offset := box.get_center()
	offset.y = box.position.y
	if canopy:
		offset.y -= .115
		_size.y += .115
	_tip = Vector3(0,0,INF)
	_tail = Vector3(0,0,-INF)
	_corners = [Vector3(INF,0,0),Vector3(-INF,0,0)]
	# Find real extremal points, not corners of an axis-aligned bounding box.
	for piece in pieces:
		piece.position -= offset
		var vertices: PackedVector3Array = piece.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			var p := piece.transform * vertex
			if p.z<_tip.z:
				_tip = p
				_barrel = piece
			if p.z>_tail.z:
				_tail = p
			if p.x<_corners[0].x:
				_corners[0] = p
			if p.x>_corners[1].x:
				_corners[1] = p
	if nodes.size()==1:
		_barrel = null
	elif _barrel:
		_barrel_rest = _barrel.position

func _mesh(parent: Node3D, geometry: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = geometry
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(instance)
	return instance

func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = pos
	parent.add_child(joint)
	return joint

func _socket_point(target: Vector3) -> Vector3:
	# Free folds can leave an empty notch or a very high ridge where an eye
	# would normally sit. Seat it on the highest actual leaf under that point.
	var point := Vector3(target.x,-INF,target.z)
	var nearest := Vector3.ZERO
	var minimum := INF
	var ray := Vector3(target.x,_size.y+.2,target.z)
	for piece in _hull:
		var data: Array = piece.mesh.surface_get_arrays(0)
		var p: PackedVector3Array = piece.transform * data[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for q in p:
			var dist := Vector2(q.x-target.x,q.z-target.z).length_squared()
			if dist<minimum:
				nearest = q
				minimum = dist
		for i in range(0,ix.size(),3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(ray,Vector3.DOWN,
					p[ix[i]],p[ix[i+1]],p[ix[i+2]])
			if hit!=null and hit.y>point.y:
				point = hit
	return point if point.y>-INF else nearest

func _make_eyes(dragon := false) -> void:
	var robot := _mode=="BIPED_WALK"
	var span := minf(.072,_size.x*.16)
	var y := _size.y*(.85 if robot else .8)
	var z := -_size.z*(.54 if robot else (.17 if _mode=="GLIDE" else .30))
	if dragon:
		span = minf(span,.052)
		z = -_size.z*.345
	var sockets := [Vector3(-span,y,z),Vector3(span,y,z)]
	if not robot:
		for i in 2:
			sockets[i] = _socket_point(sockets[i])+Vector3.UP*.045
		if not _quirky:
			var brow := maxf(sockets[0].y,sockets[1].y)
			sockets[0].y = brow
			sockets[1].y = brow
	var support := Trim.new()
	for i in 2:
		var side := float(2*i-1)
		var socket: Vector3 = sockets[i]
		var root := _joint(_body,socket)
		_eyes.append(root)
		# Tiny diagonal pleats at each temple hold a folded white eye card.
		var lower := socket+Vector3(0,-.046,.014)
		support.panel([lower+Vector3(-.042,0,0),lower+Vector3(.042,0,0),
				socket+Vector3(.03*side,.028,0),socket+Vector3(0,.006,-.018)],Trim.BRASS)
		var face := Trim.new()
		var center := Vector3(0,0,-.022)
		var horizontal := Vector3.RIGHT*.044
		var vertical := Vector3.UP*.050
		face.polygon(center,horizontal,vertical,Trim.INK,10)
		face.polygon(center+Vector3.FORWARD*.001,horizontal*.89,vertical*.90,Color("fff4da"),10)
		var ink := center+Vector3(-side*.006,.002,-.002)
		face.polygon(ink,horizontal*.47,vertical*.65,Trim.INK,9)
		face.polygon(ink+Vector3(.007,.014,-.001),horizontal*.16,vertical*.15,Color.WHITE,6)
		# Fold the backs of the sockets into little hoods, visible from chase.
		var back := center+Vector3.BACK*.002
		face.fan([back-horizontal,back+vertical,back+horizontal,back-vertical],
			back+Vector3.BACK*.061,Trim.HEM,_accent)
		face.polygon(back, horizontal*1.015,vertical*1.015,_accent,10)
		var eye_stock := _stock.duplicate() as StandardMaterial3D
		eye_stock.metallic_specular = .05
		eye_stock.normal_enabled = false
		eye_stock.emission_enabled = false
		_mesh(root,face.finish(),eye_stock)
		# Rose cheek crease just below the rim.
		support.panel([socket+Vector3(side*.03,-.044,-.008),socket+Vector3(side*.063,-.041,.002),
				socket+Vector3(side*.041,-.055,0)],VERMILION)
		height = maxf(height,_bottom+socket.y+.051)
	_mesh(_body,support.finish(),_stock)

func _mail_satchel() -> void:
	# A folded red seal and overlapping flap make the back readable in chase view.
	var card := Trim.new()
	var p := Vector3(0,_size.y*.48,_size.z*.49+.01)
	var x := Vector3.RIGHT * minf(.115,_size.x*.27)
	var y := Vector3.UP * minf(.085,_size.y*.19)
	var pleat := p+Vector3.BACK*.045
	card.fan([p-x-y,p+x-y,p+x+y,p-x+y],pleat,Trim.BRASS,Trim.HEM)
	card.panel([p-x+y,p+x+y,pleat-y*.24+Vector3.BACK*.004],Color("fff1d3"))
	card.polygon(pleat+Vector3.BACK*.007,Vector3.RIGHT*.023,Vector3.UP*.023,VERMILION,7)
	card.polygon(pleat+Vector3.BACK*.008,Vector3.RIGHT*.012,Vector3.UP*.013,GOLD,4)
	# A small pleated bow at the collar, on the other side of the sheet.
	var collar := Vector3(0,_size.y*.625,-_size.z*.55)
	for side: float in [-1.,1.]:
		var end := collar+Vector3.RIGHT*.081*side
		card.fan([collar,end+Vector3.UP*.037,end-Vector3.UP*.037],
				collar+Vector3(.048*side,0,-.028),VERMILION,Trim.BACK)
	card.polygon(collar+Vector3.FORWARD*.012,Vector3.RIGHT*.023,Vector3.UP*.023,GOLD,6)
	_mesh(_body,card.finish(),_stock)

func _make_legs() -> void:
	var hop := _mode=="HOP"
	for side: float in [-1.,1.]:
		var pivot := Vector3(side*minf(.192,_size.x*.26),_bottom,.12 if hop else 0.)
		var leg := _joint(_rig,pivot)
		var boot := _joint(_rig,Vector3(pivot.x,0,pivot.z))
		_legs.append(leg)
		_feet.append(boot)
		var fold := Trim.new()
		var half_width := Vector3.RIGHT * (.053 if hop else .044)
		var last := Vector3.ZERO
		for step in 6:
			var point := Vector3(.007*side*step,-(_bottom-.027)*(step+1)/6.,.049 if step%2==0 else -.042)
			fold.panel([last-half_width,last+half_width,point+half_width,point-half_width],
					Trim.HEM if step%2==0 else Trim.BRASS)
			last = point
		_mesh(leg,fold.finish(),_stock)
		var foot := Trim.new()
		var ankle := Vector3(.034*side,.055,0)
		var w := .079 if hop else .066
		foot.fan([Vector3(-w,.006,.046),Vector3(w,.006,.046),Vector3(w*1.2,.004,-.102),
				Vector3(.015*side,.017,-.15),Vector3(-w*1.2,.004,-.102)],ankle,_accent,Trim.BACK)
		foot.panel([Vector3(-w,.008,-.091),Vector3(0,.019,-.133),Vector3(w,.008,-.091),ankle],Trim.HEM)
		_mesh(boot,foot.finish(),_stock)

func _make_wings() -> void:
	for i in 2:
		var side := float(2*i-1)
		var joint := _joint(_body,_corners[i])
		_wings.append(joint)
		var wing := Trim.new()
		var tip := Vector3(.145*side,.026,.111)
		var edge := Vector3(.038*side,-.006,.152)
		var ridge := Vector3(.062*side,.042,.074)
		wing.fan([Vector3(-.04*side,0,-.034),tip,edge,Vector3(-.034*side,.002,.056)],
				ridge,_wing_color,Trim.HEM)
		wing.panel([tip,tip.lerp(edge,.25),ridge+Vector3.UP*.002],_accent)
		_mesh(joint,wing.finish(),_stock)
		_trails.append({"anchor":_joint(joint,tip),"points":[]})

func _spinner_hub() -> void:
	# Four creased vanes meet at a brass paper fastener above the slit ends.
	var hub := Trim.new()
	var center := _socket_point(Vector3.ZERO)+Vector3.UP*.009
	var span := minf(.17,minf(_size.x,_size.z)*.24)
	for i in 4:
		var along := Vector3.RIGHT.rotated(Vector3.UP,PI*.5*i)*span
		var across := along.rotated(Vector3.UP,PI*.5)
		var point := center+along+across*.23+Vector3.UP*.012
		var ridge := center+along*.53+across*.16+Vector3.UP*.052
		hub.panel([center,point,ridge],_accent if i%2==0 else GOLD)
		hub.panel([center,ridge,center+across*.51+Vector3.UP*.015],Trim.HEM if i%2==0 else Trim.BRASS)
	hub.fan([center+Vector3.RIGHT*.029,center+Vector3.BACK*.029,center+Vector3.LEFT*.029,
			center+Vector3.FORWARD*.029],center+Vector3.UP*.046,GOLD,Trim.BRASS)
	_mesh(_body,hub.finish(),_stock).name = "PinwheelHub"

func _dragon_crest() -> void:
	# Two folded horns spring from the eye mounts; a forked tassel continues
	# the actual tail of the cardstock sheet, including asymmetrical builds.
	var crest := Trim.new()
	for i in _eyes.size():
		var side := float(2*i-1)
		var root := _eyes[i].position+Vector3(side*.016,-.01,.022)
		var horn := root+Vector3(side*.065,.139,.121)
		crest.fan([root+Vector3(-.026,0,0),root+Vector3(.026,0,0),horn,
			root+Vector3(-.018*side,.035,.077)],root+Vector3(side*.014,.062,.051),VERMILION,Trim.BRASS)
		crest.panel([horn,root.lerp(horn,.67)+Vector3(.017*side,.004,0),
			root.lerp(horn,.65)+Vector3(-.008*side,.001,.014)],Trim.HEM)
	var tip := _tail+Vector3(.032,.06,.205)
	var root := _tail-Vector3.BACK*.024
	crest.fan([root-Vector3.RIGHT*.031,root+Vector3.RIGHT*.031,
		tip+Vector3(.053,.029,-.022),tip-Vector3.BACK*.064,tip-Vector3.RIGHT*.062],
		_tail+Vector3(.007,.083,.095),VERMILION,Trim.BRASS)
	_mesh(_body,crest.finish(),_stock)

func _make_ribbons() -> void:
	_ribbon_ink.shader = preload("res://shaders/wing_ribbon.gdshader")
	_ribbon_ink.set_shader_parameter("paper",Color("78f0e2") if _water else Color("ffd05e"))
	var ribbon := _mesh(self,_ribbon,_ribbon_ink)
	ribbon.name = "CrossedPaperRibbons"
	ribbon.top_level = true
	ribbon.transform = Transform3D.IDENTITY
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _fin_socket(side: float) -> Vector3:
	# Intersect the cloned (inflated, unyawed, centered) hull, not its AABB.
	var z := _size.z*.12
	var edge := Vector3.ZERO
	var extent := -INF
	for piece in _hull:
		var data: Array = piece.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = piece.transform * data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for i in range(0,indices.size(),3):
			for j in 3:
				var a := vertices[indices[i+j]]
				var b := vertices[indices[i+(j+1)%3]]
				if absf(a.z-b.z)<.000001 or (a.z-z)*(b.z-z)>0.:
					continue
				var point := a.lerp(b,clampf((z-a.z)/(b.z-a.z),0.,1.))
				if point.x*side>extent:
					edge = point
					extent = point.x*side
	if extent==-INF:
		edge = _socket_point(Vector3(0,0,z))
	# The hinge sits two centimetres inside the real gunwale; the neck overlaps it.
	var hinge := _socket_point(edge-Vector3.RIGHT*side*.02)
	return hinge-Vector3.UP*.001

func _make_fins() -> void:
	for side: float in [-1.,1.]:
		var joint := _joint(_body,_fin_socket(side))
		joint.name = "HullFinLeft" if side<0. else "HullFinRight"
		_fins.append(joint)
		var paddle := Trim.new()
		var far := Vector3(.208*side,-.07,.086)
		var mid := far*.65+Vector3(0,.052,-.009)
		var shoulder := Vector3(.064*side,.017,.033)
		paddle.fan([Vector3(-.026*side,-.002,-.021),shoulder-Vector3.BACK*.024,mid,
				shoulder+Vector3.BACK*.021,Vector3(-.026*side,-.002,.021)],
				Vector3(.016*side,.025,.009),Trim.HEM,Trim.BRASS)
		paddle.fan([shoulder,far+Vector3(0,.005,-.082),far,
				far+Vector3(-.042*side,.022,.05)],mid,Trim.HEM,_accent)
		paddle.panel([far,far+Vector3(0,.005,-.082),mid+Vector3.UP*.002],GOLD)
		_mesh(joint,paddle.finish(),_stock)
		# The folded rowlock stays on the rim as the blade sweeps through it.
		var lock := Trim.new()
		var pin := joint.position
		lock.fan([pin+Vector3(-.034,0.,0.),pin+Vector3(0.,0.,-.035),
				pin+Vector3(.034,0.,0.),pin+Vector3(0.,0.,.035)],pin+Vector3.UP*.037,_accent,Trim.BRASS)
		_mesh(_body,lock.finish(),_stock)
	var tail := _joint(_body,_tail)
	_fins.append(tail)
	var fan := Trim.new()
	fan.fan([Vector3(0,0,-.05),Vector3(-.107,.062,.089),Vector3(0,.046,.066),
			Vector3(.105,.07,.091)],Vector3(0,.075,.033),_accent,Trim.HEM)
	_mesh(tail,fan.finish(),_stock)

func _make_sail() -> void:
	# One triangular scrap folded over a narrow mast, two different paper backs.
	var sail := Trim.new()
	var top := Vector3(.027,.356,.028)
	var heel := Vector3(-.015,.084,0)
	var clew := Vector3(-.226,.103,.058)
	var batten := Vector3(-.081,.161,.111)
	sail.panel([Vector3(-.018,0,0),Vector3(.002,0,0),top+Vector3.RIGHT*.01,top-Vector3.RIGHT*.01],Trim.BRASS)
	sail.fan([top,heel,clew],batten,Trim.HEM,Color("fff3ce"))
	sail.panel([clew,heel,heel.lerp(batten,.22)+Vector3.BACK*.002,clew.lerp(batten,.22)+Vector3.BACK*.002],_accent)
	var jib := Vector3(.194,.096,-.077)
	sail.fan([heel,top-Vector3.UP*.058,jib],Vector3(.063,.146,.023),_accent,Color("317f83"))
	sail.panel([top,top+Vector3(.112,-.012,.026),top-Vector3.UP*.059],VERMILION)
	_mesh(_body,sail.finish(),_stock)
	height = maxf(height,_bottom+top.y)

func _make_treads() -> void:
	var half := clampf(_size.z*.305,.13,.231)
	var rim := .069
	_length = 4.*half+TAU*rim
	_belt = MultiMesh.new()
	_belt.transform_format = MultiMesh.TRANSFORM_3D
	var count := ceili(_length/.054)
	_belt.instance_count = count
	var link := Trim.new()
	var x := Vector3.RIGHT*.062
	var z := Vector3.BACK*_length/count*.5
	var ridge := Vector3.UP*.012
	link.panel([-x-z, x-z, x+ridge,-x+ridge],Trim.BRASS)
	link.panel([-x+ridge,x+ridge,x+z,-x+z],Trim.BACK)
	link.panel([x-z,x+ridge,x+z],Trim.HEM)
	link.panel([-x-z,-x+ridge,-x+z],Trim.HEM)
	_belt.mesh = link.finish()
	for side: float in [-1.,1.]:
		var span := minf(.25,_size.x*.42)
		var pivot := _joint(_rig,Vector3(side*span,.083,_size.z*.085))
		var band := MultiMeshInstance3D.new()
		band.multimesh = _belt
		band.material_override = _stock
		pivot.add_child(band)
		var trim := Trim.new()
		var u := Vector3.UP*rim*.92
		var v := Vector3.BACK*half
		for wall: float in [-1.,1.]:
			var offset := Vector3.RIGHT*.055*wall
			trim.panel([offset-u-v,offset+u-v,offset+u+v,offset-u+v],Trim.INK)
			for j in 4:
				var axle := offset+v*(j/1.5-1.)+Vector3.RIGHT*.001*wall
				trim.polygon(axle,u,Vector3.BACK*rim*.92,Trim.BACK)
				var wheel := axle+Vector3.RIGHT*.002*wall
				trim.polygon(wheel,u*.83,Vector3.BACK*rim*.77,Trim.BRASS)
				trim.polygon(wheel+Vector3.RIGHT*.001*wall,u*.36,Vector3.BACK*rim*.33,Trim.INK,6)
				trim.polygon(wheel+Vector3.RIGHT*.002*wall,u*.18,Vector3.BACK*rim*.16,GOLD,6)
		_mesh(pivot,trim.finish(),_stock)
	_move_treads(0.)

func _move_treads(distance: float) -> void:
	_travel = fposmod(_travel+distance,_length)
	var rim := .069
	var half := (_length-TAU*rim)/4.
	for i in _belt.instance_count:
		var p := fposmod(_travel+i*_length/_belt.instance_count,_length)
		var angle := 0.
		var center := Vector3.ZERO
		# One racetrack, traversed with constant path speed on both arcs.
		if p < 2.*half:
			center = Vector3(0,-rim,p-half)
		elif p < _length*.5:
			angle = -(p-2.*half)/rim
			center = Vector3(0,-rim*cos(angle),half-rim*sin(angle))
		elif p < _length*.5+2.*half:
			angle = -PI
			center = Vector3(0,rim,half-(p-_length*.5))
		else:
			angle = -PI-(p-_length*.5-2.*half)/rim
			center = Vector3(0,-rim*cos(angle),-half-rim*sin(angle))
		_belt.set_instance_transform(i,Transform3D(Basis(Vector3.RIGHT,angle),center))

func _ember_breath() -> void:
	# The leading folded sheet is the snout. It must not slide back like a barrel.
	_barrel = null
	muzzle = _joint(_body,_tip)
	muzzle.name = "EmberBreath"
	var coal := SphereMesh.new()
	coal.radius = .014
	coal.height = .024
	coal.radial_segments = 5
	coal.rings = 2
	var glow := StandardMaterial3D.new()
	glow.albedo_color = GOLD
	glow.emission_enabled = true
	glow.emission = Color("ff7529")
	glow.emission_energy_multiplier = 3.2
	_mesh(muzzle,coal,glow)
	_aura = OmniLight3D.new()
	_aura.position = Vector3.FORWARD*.022
	_aura.omni_range = .18
	_aura.light_energy = .018
	_aura.light_color = Color("ff8035")
	muzzle.add_child(_aura)
	var sparks := _make_motes(muzzle,Vector3.ZERO,true)
	sparks.local_coords = true
	sparks.emission_box_extents = Vector3.ONE*.009
	sparks.direction = Vector3(.0,.65,-1.).normalized()
	sparks.initial_velocity_min = .10
	sparks.initial_velocity_max = .25
	sparks.lifetime = .52
	sparks.scale_amount_max = 1.65

func _make_cannon() -> void:
	var collar: Node3D
	# Centring the aperture on the end cross-section avoids a muzzle which
	# appears glued onto a single corner of an angled origami barrel.
	if _barrel:
		var barrel_mesh := _barrel as MeshInstance3D
		var local_box := barrel_mesh.mesh.get_aabb()
		collar = _joint(_barrel,Vector3(local_box.get_center().x,local_box.get_center().y,local_box.position.z))
	else:
		collar = _joint(_body,_tip)
	var cuff := Trim.new()
	for i in 10:
		var a := Vector2.from_angle(i*TAU/10.)
		var b := Vector2.from_angle((i+1)*TAU/10.)
		var outer := Vector3(a.x,a.y,0)*.046
		var next := Vector3(b.x,b.y,0)*.046
		cuff.panel([outer,next,next*.73+Vector3.BACK*.088,outer*.73+Vector3.BACK*.088],
				Trim.BRASS if i%2==0 else _accent)
	cuff.polygon(Vector3.FORWARD*.001,Vector3.RIGHT*.042,Vector3.UP*.042,Trim.INK,10)
	_mesh(collar,cuff.finish(),_stock)
	var ring := TorusMesh.new()
	ring.outer_radius = .047
	ring.inner_radius = .031
	ring.rings = 12
	ring.ring_segments = 6
	var shine := StandardMaterial3D.new()
	shine.albedo_color = Trim.HEM
	shine.emission_enabled = true
	shine.emission = CYAN if _water else Color("ff962c")
	shine.emission_energy_multiplier = 3.25
	var ring_node := _mesh(collar,ring,shine)
	ring_node.rotation.x = PI*.5
	muzzle = _joint(collar,Vector3.FORWARD*.028)
	_aura = OmniLight3D.new()
	_aura.omni_range = .46
	_aura.light_color = CYAN if _water else Color("ff8330")
	_aura.light_energy = .22
	muzzle.add_child(_aura)
	if _mode=="TREAD_ROLL" and _gold:
		# A swallowtail carved from the same fire-paper offcut as the muzzle.
		_pennant = _joint(_body,Vector3(_size.x*.16,.092,_size.z*.224))
		var flag := Trim.new()
		var peak := Vector3(.019,.224,.022)
		flag.panel([Vector3.ZERO,Vector3.RIGHT*.012,peak+Vector3.RIGHT*.012,peak],Trim.BRASS)
		flag.fan([peak,peak+Vector3(.154,-.011,.042),peak+Vector3(.102,-.052,.04),
				peak+Vector3(.142,-.10,.05),peak+Vector3.DOWN*.091],
				peak+Vector3(.064,-.038,-.011),_accent,Color("be4834"))
		var stamp := peak+Vector3(.052,-.044,.017)
		flag.polygon(stamp,Vector3.RIGHT*.029,Vector3.UP*.032,GOLD,4)
		_mesh(_pennant,flag.finish(),_stock)

func _light_lantern(basket: bool) -> void:
	var light := OmniLight3D.new()
	light.name = "LanternLight" if basket else "WarmAura"
	light.omni_range = 4. if basket else 3.2
	light.light_energy = 2.6 if basket else 1.05
	light.light_color = Color("ffb357")
	light.position = Vector3(0,-.034,0) if basket else Vector3(0,-.10,.08)
	_body.add_child(light)
	if _aura==null:
		_aura = light
	if not basket:
		_make_motes(_body,Vector3(0,-.03,.08),true)
		return
	light.omni_attenuation = .95
	var fringe := Trim.new()
	var frame := Trim.new()
	var lamp := Color("ffd985")
	for i in 8:
		var angle := i*PI*.25
		var ray := Vector3(cos(angle),0,sin(angle))
		var neck := ray*.119+Vector3.UP*.197
		var corner := ray*.159+Vector3.UP*.115
		var foot := ray*.145+Vector3.DOWN*.057
		var hem := ray*.096+Vector3.DOWN*.094
		var top := corner.rotated(Vector3.UP,PI*.25)
		var bottom := foot.rotated(Vector3.UP,PI*.25)
		var edge := hem.rotated(Vector3.UP,PI*.25)
		fringe.panel([neck,neck.rotated(Vector3.UP,PI*.25),top,corner],Color("f19445"))
		fringe.fan([corner,top,bottom,foot],(corner+top+bottom+foot)*.267,
				lamp if i%2==0 else Color("ffbd63"), Color("f99c4b"))
		fringe.panel([foot,bottom,edge,hem],Color("ec7435"))
		frame.panel([hem,edge,Vector3.DOWN*.152],Trim.BRASS if i%2==0 else VERMILION)
		# Narrow red ribs and folded hems leave most of each amber pane luminous.
		var seam := ray*.002
		var lip := ray.rotated(Vector3.UP,PI*.5)*.005
		frame.panel([corner+seam-lip,corner+seam+lip,foot+seam+lip,foot+seam-lip],Color("ba442e"))
		for pair: Array in [[corner,top],[foot,bottom]]:
			var a: Vector3 = pair[0]
			var b: Vector3 = pair[1]
			var band := Vector3.UP*.009
			frame.panel([a*1.02,b*1.02,b*1.02+band,a*1.02+band],VERMILION)
	_lantern_paper = Trim.stock()
	_lantern_paper.emission_enabled = true
	_lantern_paper.emission = Color("ffba57")
	_lantern_paper.emission_energy_multiplier = .42
	var basket_mesh := _mesh(_body,fringe.finish(),_lantern_paper)
	basket_mesh.name = "OctagonalLanternBasket"
	_mesh(_body,frame.finish(),_stock).name = "FoldedRibs"
	var embers := _make_motes(_body,Vector3(0.,-.04,0.),true)
	embers.local_coords = true
	embers.amount = 18
	embers.emission_box_extents = Vector3(.24,.045,.22)
	embers.initial_velocity_min = .15
	embers.initial_velocity_max = .36
	embers.scale_amount_max = 2.1
	_make_tassel()

func _make_tassel() -> void:
	_tassel = _joint(_body,Vector3.DOWN*.152)
	_tassel.name = "LanternTassel"
	var trim := Trim.new()
	# Two folded halves make a diamond knot. The three streamers share its hem.
	var knot := Vector3.DOWN*.032
	var rim := [knot+Vector3.RIGHT*.028,knot+Vector3.BACK*.024,
			knot+Vector3.LEFT*.028,knot+Vector3.FORWARD*.024]
	trim.fan(rim,Vector3.ZERO,GOLD,Trim.BRASS)
	trim.fan(rim,Vector3.DOWN*.060,VERMILION,Color("ac392a"))
	for side in [-1.,0.,1.]:
		var neck := Vector3(side*.011,-.051,0.)
		var tip := Vector3(side*.045,-.184+absf(side)*.036,side*.012)
		var edge := Vector3(.014,0.,-.008*side)
		var ridge := neck.lerp(tip,.58)+Vector3.BACK*.014
		trim.fan([neck-edge*.6,neck+edge*.6,tip+edge,tip-edge],ridge,
				GOLD if side==0. else VERMILION,Trim.BRASS if side==0. else Color("b43a27"))
	_mesh(_tassel,trim.finish(),_stock)

func _make_motes(parent: Node3D, at: Vector3, embers: bool) -> CPUParticles3D:
	var motes := CPUParticles3D.new()
	motes.name = "EmberMotes" if embers else "GoldenPaperFibers"
	motes.local_coords = false
	motes.amount = 9 if embers else 36
	motes.lifetime = 1.4 if embers else .85
	motes.position = at
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(.08,.025,.065)
	motes.direction = Vector3.UP
	motes.spread = 48.
	motes.initial_velocity_min = .025 if embers else .035
	motes.initial_velocity_max = .09 if embers else .15
	motes.gravity = Vector3(0,.025,0)
	motes.angle_max = 180.
	motes.angular_velocity_min = -55.
	motes.angular_velocity_max = 55.
	motes.scale_amount_min = .45
	var fade := Gradient.new()
	fade.set_color(0,Color("ffd05e"))
	fade.set_color(1,Color(1.,.72,.26,0.))
	fade.add_point(.35,Color("fff2c4"))
	motes.color_ramp = fade
	var paper := QuadMesh.new()
	paper.size = Vector2(.008,.004) if embers else Vector2(.024,.006)
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	ink.emission_enabled = true
	ink.emission = Color("ffd05e")
	ink.emission_energy_multiplier = .55 if embers else 1.2
	paper.material = ink
	motes.mesh = paper
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(motes)
	return motes

func _make_dust() -> void:
	_smoke = CPUParticles3D.new()
	_smoke.emitting = false
	_smoke.local_coords = false
	_smoke.amount = 28
	_smoke.lifetime = .46
	_smoke.direction = Vector3(.1,1.,.64)
	_smoke.spread = 59.
	_smoke.initial_velocity_min = .12
	_smoke.initial_velocity_max = .52
	_smoke.gravity = Vector3(0,-1.25,0)
	_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_smoke.emission_box_extents = Vector3(_size.x*.43,.01,.04)
	_smoke.position = Vector3(0,.053,_size.z*.31)
	_smoke.scale_amount_min = .35
	_smoke.angle_max = 180.
	_smoke.angular_velocity_max = 150.
	var fleck := QuadMesh.new()
	fleck.size = Vector2(.023,.012)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Trim.HEM
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fleck.material = mat
	_smoke.mesh = fleck
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_smoke)

func perform_action() -> void:
	_recoil = 1.

func flap_boost() -> void:
	_wing_impulse = 1.

func animate(delta: float, velocity: Vector3, grounded: bool, coil: float, bank: float, wet: bool) -> void:
	_time += delta
	var speed := Vector2(velocity.x,velocity.z).length()
	_steps += delta*minf(15.,speed*6.8)
	_recoil = move_toward(_recoil,0.,delta*3.5)
	var kick := sin(sqrt(1.-_recoil)*PI)*_recoil
	var overshoot := 1.-.48*cos(15.*_time)*exp(-6.9*_time)
	_swell = lerpf(_swell,1.25 if wet and _water else 1.,1.-exp(-4.8*delta))
	_rig.scale = Vector3(1.+.12*coil,overshoot*(1.-.22*coil),1.+.08*coil)*_swell
	if _sculpted:
		# Keep every hinge rigid even during the first breath.
		_rig.scale = Vector3.ONE * _swell
	_rig.rotation.z = bank+(.094*sin(10.7*_time) if _quirky else 0.)
	_rig.rotation.x = .024*sin(3.7*_time)
	_body.position = Vector3(0,_bottom,.03*kick)
	match _mode:
		"GLIDE":
			_rig.rotation.x = clampf(atan2(velocity.y,maxf(speed,.5))*.52,-.48,.44)
			if _blank:
				_rig.rotation.x += .10*sin(_time*7.8)
				_rig.rotation.z += .13*sin(_time*4.3)
		"HOVER_LIFT":
			_body.position.y += .021*sin(_time*3.4)+.024*kick
			# The lamp lights the valley. A short pulse also reaches the outside of the paper.
			_lantern_paper.emission_energy_multiplier = .42+kick*1.15
			var drift := _body.global_basis.inverse()*velocity
			var breeze := Vector3(.10*sin(_time*2.1)+.07*drift.z,0.,
					.16*sin(_time*2.7)-.15*drift.x)
			_tassel.rotation = _tassel.rotation.lerp(breeze,1.-exp(-6.*delta))
		"BIPED_WALK":
			_rig.rotation.z += sin(_steps)*.085
			_body.position.y += absf(sin(_steps))*.029
			_rig.rotation.x -= minf(.14,speed*.065)+.11*kick
		"HOP":
			_body.position.y -= .066*coil
			_rig.rotation.x += clampf(velocity.y*.08,-.32,.24)
		"TREAD_ROLL":
			_rig.rotation.x += .068*kick
		"FLOAT_SWIM":
			_rig.rotation.z += .06*sin(_time*3.6)
		"STATIC_STRUCT":
			_rig.rotation = Vector3.ZERO
	if _sculpted:
		var breath := sin(_time * 4.8)
		_rig.rotation.x += 0.014 * breath
		_rig.rotation.z += (0.023 + 0.08 * _wing_impulse) * sin(_time * 6.2)
		_rig.position.y = 0.004 * (1.0 - breath)
		if _mode == "GLIDE":
			# During take-off and landing keep the low, banked edge clear.
			var drop := 0.5 * (absf(_rig.basis.x.y) * _size.x + absf(_rig.basis.z.y) * _size.z)
			_rig.position.y += maxf(0.0, drop - (0.0 if grounded else maxf(0.0, global_position.y)))
	if _belt:
		_move_treads(delta*speed)
	if _pennant:
		_pennant.rotation.y = -.36+sin(_time*8.)*.16
	if _smoke:
		_smoke.emitting = grounded and speed>.3 and not wet
	if _aura:
		if _mode=="HOVER_LIFT":
			_aura.light_energy = 2.45+kick*2.2+.22*sin(_time*4.2)
		elif _aura.get_parent()==_body:
			_aura.light_energy = 1.05+kick*1.6
		elif _mode=="GLIDE":
			_aura.light_energy = .018+kick*.095+.006*sin(_time*7.)
		else:
			_aura.light_energy = .19+kick*2.5+.06*sin(_time*5.)
		if _barrel:
			_barrel.position = _barrel_rest+Vector3.BACK*kick*.048
	if not _eyes.is_empty():
		_gaze = lerpf(_gaze,clampf(bank,-.35,.35),1.-exp(-10.*delta))
		var blink := 1.-.96*(1.-smoothstep(.012,.086,absf(fposmod(_time,3.1)-2.45)))
		for eye in _eyes:
			eye.scale.y = blink
			eye.rotation.y = _gaze + .085*sin(2.1*_time)
	for i in _legs.size():
		var phase := sin(_steps+i*PI)
		var hop := _mode=="HOP"
		var stride := clampf(speed,.0,1.)
		var boot := _feet[i]
		var leg := _legs[i]
		boot.position.y = .035*(1.-coil) if hop and not grounded else maxf(0.,cos(_steps+i*PI))*.082*stride
		boot.position.z = .155+clampf(velocity.y*.036,-.1,.15) if hop else -.095*phase*stride
		boot.rotation.x = -.12*phase if not hop else .3*coil
		leg.position.y = _body.position.y
		var gap := leg.position - boot.position - Vector3.UP*.034
		leg.rotation.x = atan2(gap.z,gap.y)
		leg.scale.y = maxf(.16,gap.length()/(_bottom-.027))
	for i in _wings.size():
		var flap := .21*sin(_time*9.)+.28*kick
		flap += sin((1.-_wing_impulse)*TAU)*.78*_wing_impulse
		_wings[i].rotation.z = flap*(2*i-1)+bank*.33
	_wing_impulse = move_toward(_wing_impulse,0.,delta*2.6)
	for i in _fins.size():
		var sweep := sin(_time*10.+i*PI)
		_fins[i].rotation.y = sweep*.41
		_fins[i].rotation.z = sweep*.29
	if not _trails.is_empty():
		var trailing := velocity.length()>.12 if _gold else not grounded and speed>1.
		_paint_ribbons(trailing)
		if _fibers:
			_fibers.emitting = trailing

func _paint_ribbons(active: bool) -> void:
	_ribbon.clear_surfaces()
	for trail in _trails:
		var history: Array = trail.points
		var start: Vector3 = trail.anchor.global_position
		var lifetime := .48 if _gold else .29
		while history.size()>0 and _time-history[0].t>lifetime:
			history.pop_front()
		# Keep the head fixed to the live wing between history samples.
		if active:
			if history.size()>1 and _time-history[-2].t<.016:
				history.pop_back()
			if history.is_empty() or start.distance_squared_to(history[-1].point)>.000001:
				history.append({"t":_time,"point":start})
		if history.size()>48:
			history.pop_front()
		if history.size()<2:
			continue
		# Two perpendicular strips share the same world-space path. One reads
		# from above; the second keeps its width in the low chase camera.
		for plane in 2:
			_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for i in history.size():
				var record: Dictionary = history[i]
				var weight := 1.-clampf((_time-record.t)/lifetime,0.,1.)
				var before: Vector3 = history[maxi(0,i-1)].point
				var after: Vector3 = history[mini(history.size()-1,i+1)].point
				var tangent := (after-before).normalized()
				var across := tangent.cross(Vector3.UP).normalized()
				if across.length_squared()<.1:
					across = Vector3.RIGHT
				var axis := across if plane==0 else across.cross(tangent).normalized()
				var half := axis*(.042 if _gold else .026)*weight
				_ribbon.surface_set_uv(Vector2(0.,weight))
				_ribbon.surface_add_vertex(record.point-half)
				_ribbon.surface_set_uv(Vector2(1.,weight))
				_ribbon.surface_add_vertex(record.point+half)
			_ribbon.surface_end()
