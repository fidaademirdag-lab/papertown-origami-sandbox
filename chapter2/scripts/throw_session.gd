extends Node3D
const C=preload("res://scripts/paper_craft.gd")
const Flight=preload("res://scripts/swallow_flight.gd")
const SHOT_FOV:=58.
const RELEASE_FRAME:=.153*24.
const BLEND_SECONDS:=.57
var host
var bird:Node3D
var dots:Array[MeshInstance3D]=[]
var active:=false
var fire_requested:=false
var age:=0.
var preview:Dictionary
var previous_mouse:int

# The camera outlives the hand action. Walking and looking remain available.
var returning:=false
var follow_age:=0.
var hold_time:=0.
var blend_time:=0.
var shot:Node3D
var start_pos:Vector3
var start_look:Vector2
var eye_local:Transform3D
var eye_fov:float
var gold:=C.mat(Color("#ffd478"),.97)
var fire:=C.mat(Color("#ffba47"),1.58)
var ivory:=C.mat(Color("#fff5d8"),.62)

func setup(controller):
	host=controller
	bird=preload("res://scripts/luminous_paper.gd").swallow(.272)
	add_child(bird)
	C.lamp(bird,"HandGlow",Vector3.UP*.09,Color("ffda91"),.48,1.16)
	for i in 17:
		var m=SphereMesh.new()
		m.radius=.022
		m.height=.044
		m.radial_segments=10
		m.rings=5
		var dot=C.mesh(self,"FlightPreview",Vector3.ZERO,m,ivory)
		dot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dots.append(dot)
	hide()

func _near_leaves(shoot:bool):
	for vine in host.plants.ivy.runners+host.plants.vines.values():
		vine._shader_mat.set_shader_parameter("shoulder_view",shoot)

func begin():
	if active or not host.game.has("swallow") or is_instance_valid(host.plants.lit_shot):return
	var cam=host.cam
	cam.cancel()
	cam.orbiting=false
	cam.aim=false
	cam.pitch=clampf(cam.pitch,-1.04,1.1)
	previous_mouse=Input.mouse_mode
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	returning=false
	shot=null
	active=true
	_near_leaves(true)
	age=0.
	fire_requested=false
	preview={}
	show()
	for dot in dots:dot.hide()

func request_fire():
	if active:fire_requested=true

func control(event):
	if not active or fire_requested:return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE,KEY_F,KEY_T]:cancel()
	elif event is InputEventMouseMotion:
		host.cam.yaw-=event.relative.x*.003
		host.cam.pitch=clampf(host.cam.pitch-event.relative.y*.0024,-1.04,1.1)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:request_fire()
			MOUSE_BUTTON_RIGHT:cancel()

func tick(dt:float):
	if not active:return
	var body=host.player
	var cam=host.cam
	age+=dt
	body.model.rotation.y=cam.yaw+PI
	var dir:Vector3=cam.forward()
	var sk:Skeleton3D=body.actor.active_rig()
	var arm:Vector3=body.position+Vector3.UP*1.28
	var hand=body.hands
	var release_pose:Dictionary=hand.track("Plane_Throw_Release",RELEASE_FRAME)
	var nose:Vector3=hand.overlay_pose_on(sk,release_pose,".R",1.,false)+Vector3.UP*.034
	# Resolve the last mouse motion at the physics boundary, including a quick tap.
	preview=Flight.solve(host.plants,nose,dir,arm)
	if fire_requested:
		if Flight.launch(host.plants,preview):
			host.game.sound.emit("fire")
			camera()
			_leave_aim(host.plants.lit_shot)
		else:
			host.game.say("","空间不足",1.2)
			cancel()
		return
	var pitch:float=cam.pitch
	var xy:=Vector2(.55,1.+pitch/deg_to_rad(16. if pitch>=0 else 10.))
	var pose:Dictionary=hand.lattice("Plane_Aim_Grid",xy)
	var grip:Vector3=hand.overlay_pose_on(sk,pose,".R",smoothstep(0.,.20,age),false)+Vector3.UP*.034
	bird.global_transform=Transform3D(Basis.looking_at(dir,Vector3.UP)*Basis(Vector3.RIGHT,.105),grip)
	var count:int=clampi(ceili(preview.range/.225),4,15) if preview.range>.075 else 0
	for i in dots.size():
		var dot:=dots[i]
		dot.visible=i<count and age>.12
		if not dot.visible:continue
		var t:float=pow((i+1.)/count,1.15)
		dot.global_position=preview.from.lerp(preview.control,t).lerp(preview.control.lerp(preview.end,t),t)
		dot.material_override=(fire if i==count-1 else gold) if preview.target!="" else ivory
		dot.scale=Vector3.ONE*((1.58 if i==count-1 else 1.)*(1.+.12*sin(age*8.-i*.54)))

func follow_through(dt:float):
	if follow_age>=.32:return
	follow_age+=dt
	var body=host.player
	body.hands.overlay_on(body.actor.active_rig(),"Plane_Throw_Release",RELEASE_FRAME+follow_age*24.,".R",1.-smoothstep(.055,.32,follow_age))

func camera():
	var cam=host.cam
	var body=host.player
	var dir:Vector3=cam.forward()
	var rot:=Basis(Vector3.UP,cam.yaw)
	var shoulder:Vector3=body.position+Vector3.UP*1.41
	var eye:Vector3=shoulder+rot.x*.54+Vector3.UP*.495-dir*1.70
	var hit:=C.cast(shoulder,eye,get_world_3d(),19)
	if not hit.is_empty():eye=hit.position+eye.direction_to(shoulder)*.096
	# Keep the view independent of wrist animation and changes in the hit surface.
	var focus:Vector3=shoulder+rot.x*.30+dir*1.55-Vector3.UP*.085
	if eye.distance_to(shoulder)<.75:
		var side:Vector3=shoulder+rot.x*.48+Vector3.UP*.13
		if C.cast(shoulder,side,get_world_3d(),19).is_empty():
			eye=side-dir*.08
	body.set_fade(1. if eye.distance_to(shoulder)<.32 else 0.)
	cam.lens.global_position=eye
	if eye.distance_to(focus)>.01:cam.lens.look_at(focus,Vector3.UP)
	cam.lens.fov=SHOT_FOV

func cancel():
	if active:_leave_aim(null)

func _pivot()->Transform3D:
	var cam=host.cam
	return Transform3D(Basis.from_euler(Vector3(cam.pitch,cam.yaw,0)),host.player.global_position+Vector3.UP*1.41)

func _leave_aim(projectile:Node3D):
	var cam=host.cam
	active=false
	fire_requested=false
	hide()
	host.inputs.clear()
	Input.mouse_mode=previous_mouse
	shot=projectile
	follow_age=0. if shot else .32
	start_pos=host.player.global_position
	start_look=Vector2(cam.pitch,cam.yaw)
	eye_local=_pivot().affine_inverse()*cam.lens.global_transform
	eye_fov=cam.lens.fov
	hold_time=(.84 if preview.target!="" else .50) if shot else 0.
	blend_time=0.
	returning=true

func finish_view():
	if not returning:return
	returning=false
	shot=null
	_near_leaves(false)

func return_camera(dt:float):
	# The regular spring arm still updates underneath, including wall clearance.
	var cam=host.cam
	var body=host.player
	var moved:float=body.global_position.distance_to(start_pos)
	if cam.mode!=0 or cam.cue_length>0. or moved>1.75:
		finish_view()
		return
	var look:=Vector2(cam.pitch,cam.yaw)
	if moved>.025 or look.distance_to(start_look)>.002 or cam.orbiting or cam.aim or body.action!="":
		hold_time=0.
	if hold_time>0.:
		# Count the linger from actual impact, not from the click.
		if not is_instance_valid(shot):hold_time=maxf(0.,hold_time-dt)
	else:
		blend_time+=dt
	if blend_time>=BLEND_SECONDS:
		finish_view()
		return
	var t:=smoothstep(0.,BLEND_SECONDS,blend_time)
	var pivot:=_pivot()
	var lens:Camera3D=cam.lens
	var pose:Transform3D=(pivot*eye_local).interpolate_with(lens.global_transform,t)
	var origin:Vector3=pivot.origin.lerp(cam.anchor,t)
	if t>0. and pose.origin.distance_to(origin)>.04:
		var hit:=C.cast(origin,pose.origin,get_world_3d(),19)
		if not hit.is_empty():
			pose.origin=hit.position+hit.position.direction_to(origin)*.04
	lens.global_transform=pose
	lens.fov=lerpf(eye_fov,lens.fov,t)
	body.set_fade(1.-smoothstep(.173,.721,origin.distance_to(pose.origin)))
