extends Node3D
## Prop for the equipped form. The jump, climb and throw animations own their own props.
const C=preload("res://scripts/paper_craft.gd")
const Glow=preload("res://scripts/luminous_paper.gd")
const Hearth=preload("res://scripts/cottage.gd")
var hand_sheet:Node3D
var wisps:Node3D
var gathering:=1.
var host
var models:Dictionary={}
var equipped:=0
var age:=0.
var handover:=-1.
var start:=Vector3.ZERO
var hop_from:=Vector3.ZERO
var hop_to:=Vector3.ZERO
var hop_time:=1.
var hop_span:=.29
var last_pos:=Vector3.ZERO
var shadow:MeshInstance3D

static func frog(green:bool,span:float)->Node3D:
	var base:=Node3D.new()
	base.name="GreenFrog" if green else "InkFrog"
	var body:=C.mat(Color("66af43") if green else Color("41335e"),.17)
	var rim:=C.mat(Color("c1de69") if green else Color("ab91cb"),.23)
	var shade:=C.mat(Color("337454") if green else Color("271d44"),.2)
	var gold:=C.mat(Color("ffe0a2"),.38)
	var ink:=C.mat(Color("322335"))
	C.mesh(base,"FoldedBack",Vector3.ZERO,C.Geometry.build_origami_frog(span),body)
	for side in [-1.,1.]:
		var knee:=Vector3(side*.46,.24,.28)*span
		var foot:=Vector3(side*.38,.0,.56)*span
		var hip:=Vector3(side*.36,.14,-.08)*span
		var arm:=Vector3(side*.44,.0,-.34)*span
		var eye:=Vector3(side*.18,.247,-.275)*span
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [hip,knee,foot,hip,foot,arm,hip,arm,Vector3(0,.105,-.41)*span]:
			st.add_vertex(v)
		st.generate_normals()
		C.mesh(base,"HindPleat",Vector3.ZERO,st.commit(),shade)
		C.beam(base,"Ankle",knee,foot,.011*span,rim,4)
		C.beam(base,"Crease",knee,hip,.009*span,rim,4)
		C.beam(base,"Cheek",hip,Vector3(0,.20,-.58)*span,.012*span,rim,4)
		C.box(base,"Brow",eye,Vector3(.18,.182,.168)*span,body,0,.01).rotation.z=side*.58
		C.beam(base,"PaperEye",eye+Vector3(0,.04,-.035)*span,eye+Vector3(0,.06,-.096)*span,.062*span,gold)
		C.beam(base,"Pupil",eye+Vector3(0,.06,-.097)*span,eye+Vector3(0,.064,-.105)*span,.037*span,ink)
	C.beam(base,"Fold",Vector3(0,.206,-.58)*span,Vector3(0,.429,.06)*span,.008*span,rim,4)
	return base

static func swallow(span:float)->Node3D:
	return Glow.swallow(span)

func setup(controller):
	host=controller
	name="EquippedOrigami"
	_setup_fire_paper()
	models={2:frog(true,.458),3:frog(false,.458),4:swallow(.271)}
	for prop in models.values():
		add_child(prop)
		prop.hide()
	C.lamp(models[4],"ReflectedFire",Vector3.UP*.062,Color("ffd38a"),.76,1.38)
	shadow=C.beam(self,"PaperShadow",Vector3.ZERO,Vector3.UP*.002,.197,C.mat(Color("28132548")),12)
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.hide()

func _setup_fire_paper():
	hand_sheet=C.group(self,"WarmSheet")
	C.box(hand_sheet,"Leaf",Vector3.ZERO,Vector3(.251,.005,.199),Glow.sheet()).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	C.box(hand_sheet,"Crease",Vector3.UP*.003,Vector3(.002,.001,.198),Glow.guide())
	C.box(hand_sheet,"GiltEdge",Vector3(0,.003,.083),Vector3(.239,.001,.004),Glow.hot())
	C.lamp(hand_sheet,"Bounce",Vector3.UP*.05,Color("ffda83"),.47,.84)
	hand_sheet.hide()
	wisps=C.group(self,"HearthWisps")
	for i in 3:
		var flame:=MeshInstance3D.new()
		flame.mesh=preload("res://assets/Flame.res")
		flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wisps.add_child(flame)
	wisps.hide()
	host.game.sheet_taken.connect(func():gathering=0.)

func _carry_fire(dt:float):
	var p=host.player
	var g=host.game
	var carry:bool=g.selected==4 and g.fire_sheets>0 and not g.has("swallow")
	var free_hand:bool=p.action.is_empty() and not p.watch.visible and not host.thrower.active and not host.thrower.returning and not is_instance_valid(host.plants.lit_shot)
	if not free_hand or g.fire_sheets<=0 or (not carry and gathering>=1.):
		gathering=1.
		hand_sheet.hide()
		wisps.hide()
		return
	gathering=minf(1.,gathering+dt/.65)
	var u:=gathering
	var sk:Skeleton3D=p.actor.active_rig()
	var palm:Vector3=sk.to_global(p.hands.key_pinch_local_on(sk))
	if p.jump_phase==0 and (carry or not g.has("swallow")):
		if not p.actor.driving:p.actor.sample_at(p.actor.player.current_animation_position)
		var reach:=smoothstep(0.,.38,u)
		palm=p.hands.overlay_on(sk,"Walk_Carry",4.,".R",.89*reach)
		if sk==p.rig and p.velocity.length()<.3:
			var grip:Vector3=p.global_position+p.model.global_basis.orthonormalized()*Vector3(-.344,1.02,.294)
			palm=p.hands.reach_pin(".R",grip,reach*(1.-smoothstep(.0,.3,p.velocity.length())),null,-.5)
	wisps.visible=u<.83
	if wisps.visible:
		for i in 3:
			var f:Node3D=wisps.get_child(i)
			var v:=smoothstep(.042*i,.67+.035*i,u)
			var angle:=i*TAU/3.+v*5.4
			var fire:=Hearth.MANTEL+Vector3(.188,.64,.115*(1-i))
			f.global_position=fire.lerp(palm,v)+Vector3(.093*cos(angle),.162,.091*sin(angle))*sin(v*PI)
			f.rotation=Vector3(.06,angle,.24*sin(angle))
			f.scale=Vector3(.32,.48,.32)*maxf(.001,1.-smoothstep(.59,.83,u))
	var grow:=smoothstep(.53,.76,u)
	var tuck:=0. if carry else smoothstep(.79,1.,u)
	hand_sheet.visible=grow>.001 and tuck<.999
	var held:=Basis(Vector3.UP,p.model.rotation.y+(1.-grow)*PI)*Basis(Vector3.RIGHT,-.564)*Basis(Vector3.BACK,-.125)
	hand_sheet.global_position=(palm+held*Vector3(-.067,.01,.058)).lerp(p.global_position+Vector3.UP*.69,tuck)
	hand_sheet.global_basis=held
	hand_sheet.scale=Vector3.ONE*maxf(.001,grow*(1.-tuck))

func receive(at:Vector3):
	var slot:int=host.game.selected
	if slot not in models or not host.game.available(slot):return
	start=at+Vector3.UP*.083
	equipped=slot
	age=0.
	handover=0.
	last_pos=host.player.global_position
	hop_time=1.
	_show_only(slot)
	models[slot].global_position=start

func _show_only(slot:int):
	for id in models:models[id].visible=id==slot
	shadow.hide()

func update_prop(dt:float):
	_carry_fire(dt)
	var p=host.player
	var g=host.game
	var slot:int=g.selected
	if slot not in models or not g.available(slot) or not p.action.is_empty() or p.watch.visible \
			or p.frog_green.visible or p.frog_black.visible or host.thrower.active or is_instance_valid(host.plants.lit_shot) \
			or (slot==4 and host.thrower.returning):
		if equipped!=0:_show_only(0)
		equipped=0
		handover=-1.
		return
	var center:Vector3=p.global_position
	var new_slot:=equipped!=slot or center.distance_to(last_pos)>2.5
	if new_slot:
		age=0.
		handover=-1.
		hop_time=1.
		equipped=slot
	_show_only(slot)
	age+=dt
	last_pos=center
	var basis_cam:=Basis(Vector3.UP,host.cam.yaw)
	var body:Node3D=models[slot]
	if slot==4:
		_orbit(body,center,basis_cam)
	else:
		_follow(body,center,basis_cam,dt,new_slot)
	if handover>=0.:
		handover+=dt
		var t:=minf(handover/(.65 if slot==4 else .57),1.)
		var arc:Vector3=Vector3.UP*(.24 if slot==4 else .43)+basis_cam.x*.26
		body.global_position=start.lerp(body.global_position,t)+arc*(4.*t*(1.-t))
		body.rotation.x+=sin(PI*t)*.36
		if slot!=4:shadow.scale=Vector3.ONE*smoothstep(.52,1.,t)
		if t>=1.:handover=-1.

func _orbit(bird:Node3D,center:Vector3,view:Basis):
	# Keep the turning circle just outside the shoulder, banking towards the centre.
	var phase:=age*2.02
	var shoulder:=center+Vector3.UP*(1.28+.108*sin(phase*1.4))
	var radial:=view*Vector3(.74+.191*cos(phase),0,.277*sin(phase))
	var wall:=C.cast(shoulder,shoulder+radial.normalized()*(radial.length()+.237),get_world_3d(),2)
	if not wall.is_empty():
		radial=radial.limit_length(maxf(.335,shoulder.distance_to(wall.position)-.212))
	bird.global_position=shoulder+radial
	var forward:=view*Vector3(-.191*sin(phase),.05*cos(phase*1.4),.277*cos(phase))
	bird.global_basis=Basis.looking_at(forward.normalized(),Vector3.UP)*Basis(Vector3.FORWARD,.59+.18*sin(phase*2.))
	var flap:=.185*sin(age*10.5)
	var left:Node3D=bird.get_node("LeftWing")
	var right:Node3D=bird.get_node("RightWing")
	left.basis=Basis(left.get_meta("axis"),-flap)
	right.basis=Basis(right.get_meta("axis"),flap)

func _floor_spot(center:Vector3,view:Basis)->Vector3:
	var world:=get_world_3d()
	var hip:=center+Vector3.UP*.244
	for offset in [Vector3(.595,0,-.12),Vector3(-.595,0,-.12),Vector3(.41,0,-.388),Vector3(-.41,0,-.388),Vector3(0,0,.453)]:
		var d:Vector3=view*offset
		if not C.cast(hip,hip+d.normalized()*(d.length()+.194),world,2).is_empty():continue
		var floor_hit:=C.cast(hip+d,hip+d-Vector3.UP*.63,world,1)
		if not floor_hit.is_empty() and floor_hit.normal.y>.61:
			return floor_hit.position+Vector3.UP*.019
	return Vector3.INF

func _follow(body:Node3D,center:Vector3,view:Basis,dt:float,reset:bool):
	var dest:=_floor_spot(center,view)
	if not dest.is_finite():
		# Keep the sheet in the right hand on a narrow ledge or an ordinary jump.
		var sk:Skeleton3D=host.player.actor.active_rig()
		body.global_position=sk.to_global(host.player.hands.key_pinch_local_on(sk))+Vector3.DOWN*.144
		body.global_basis=view*Basis(Vector3.UP,.48)
		hop_time=1.
		hop_to=Vector3.INF
		return
	if reset or handover>=0. or not hop_to.is_finite() or hop_to.distance_to(dest)>1.46:
		hop_to=dest
		hop_from=dest
		hop_time=1.
	if hop_time>=1. and hop_to.distance_to(dest)>.19:
		hop_from=hop_to
		hop_to=dest
		hop_time=0.
		hop_span=.237 if host.player.velocity.length()>2. else .302
	if hop_time<1.:
		hop_time=minf(1.,hop_time+dt/hop_span)
		hop_to=hop_to.lerp(dest,1.-exp(-dt*15.))
	var jump:=4.*hop_time*(1.-hop_time)
	var floor_pos:=hop_from.lerp(hop_to,hop_time)
	body.global_position=floor_pos+Vector3.UP*(.127*jump)
	body.global_basis=view*Basis(Vector3.UP,2.34)*Basis(Vector3.RIGHT,jump*(.35-.68*hop_time))
	body.scale=Vector3(1.,1.+.027*sin(6.*age),1.)
	shadow.global_position=floor_pos-Vector3.UP*.003
	shadow.scale=Vector3.ONE*(1.-jump*.215)
	shadow.show()
