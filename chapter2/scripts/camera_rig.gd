extends Node3D
const L=preload("res://scripts/landmarks.gd")
const C=preload("res://scripts/paper_craft.gd")
const Chapter=preload("res://scripts/chapter.gd")
const WALK_MASK:=19
var game: Chapter
var lens:=Camera3D.new()
var arm:=SpringArm3D.new()
var end:=Marker3D.new()
var yaw:=0.
var pitch:=deg_to_rad(-20.)
var free_yaw:=0.
var free_pitch:=-.46
var inspection:=Vector3.ZERO
var dist:=9.
var outdoor:=4.50
var mode:=0
var aim:=false
var orbiting:=false
var panning:=false
var aimed_recently:=0.
var look_lerp:=0.
var anchor:=Vector3.ZERO
var spring_len:=4.5
var cue_id:=""
var cue_time:=0.
var cue_length:=0.
var manual_capture:=false
var cut_to:=false
var immersive:=false
var arm_goal:=4.5
var room:=false
var just_started:=true
var held:=false
var director_view:=false
var tight:=false
var look_override:=Vector3.ZERO
var margin:=.09
var pan_goal:=Vector3.ZERO
var view_distance:=0.
var scene_since:=0.

func build(session: Chapter):
	game=session
	name="StoryCamera"
	arm.name="ChloeSpringArm"
	arm.spring_length=4.5
	arm.collision_mask=WALK_MASK
	var sphere:=SphereShape3D.new()
	sphere.radius=.086
	arm.shape=sphere
	arm.margin=.047
	add_child(arm)
	arm.add_excluded_object(game.player.get_rid())
	end.name="SafeLensPosition"
	arm.add_child(end)
	lens.name="PlayerCamera"
	lens.fov=40.
	lens.near=.029
	lens.far=425.
	add_child(lens)
	lens.current=true
	anchor=game.player.global_position+Vector3.UP*1.14
	lens.position=anchor+Vector3.BACK*4.5
	game.cue.connect(start_cue)

func forward() -> Vector3:
	return -Basis.from_euler(Vector3(pitch,yaw,0)).z

func walk_vector(input: Vector2) -> Vector3:
	return Basis(Vector3.UP,yaw)*Vector3(input.x,0,input.y).limit_length()

func enter(new_mode: int):
	cancel()
	orbiting=false
	panning=false
	if new_mode==2:
		var eye:=-lens.global_basis.z
		free_yaw=lens.rotation.y
		free_pitch=clampf(lens.rotation.x,-1.48,1.48)
		dist=maxf(3.4,lens.position.distance_to(game.player.position))
		inspection=lens.position+eye*dist
	elif mode==2 or new_mode==0:
		center()
	mode=new_mode

func center():
	cancel()
	anchor=game.player.global_position+Vector3.UP*1.14
	yaw=game.player.model.rotation.y+PI
	pitch=deg_to_rad(-20.)
	outdoor=4.5
	just_started=true
	dist=9.

func cancel():
	cue_id=""
	cue_time=0.
	cue_length=0.
	director_view=false

func turn(dx: float,dy: float):
	cancel()
	aimed_recently=2.55
	if mode==2:
		free_yaw+=dx
		free_pitch=clampf(free_pitch+dy,-1.49,1.43)
	else:
		yaw+=dx
		pitch=clampf(pitch+dy,-1.32,1.15)

func mouse(move: Vector2):
	if panning and mode==2:
		inspection+=(-lens.global_basis.x*move.x+lens.global_basis.y*move.y)*dist*.00147
	elif orbiting or Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		turn(-move.x*.0037,-move.y*.0033)

func zoom(sign_dir: float):
	if mode==2:
		dist=clampf(dist*pow(1.15,sign_dir),.27,164.)
	else:outdoor=clampf(outdoor+sign_dir*.42,2.3,6.65)

func _free(dt: float):
	var input:=Vector3(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_SPACE))-float(Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_CTRL)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	var basis_f:=Basis.from_euler(Vector3(free_pitch,free_yaw,0))
	var rate:=21. if Input.is_key_pressed(KEY_SHIFT) else 7.
	inspection+=(basis_f.x*input.x+Vector3.UP*input.y+basis_f.z*input.z).limit_length()*dt*rate
	lens.global_transform=Transform3D(basis_f,inspection+basis_f.z*dist)
	lens.fov=49.
	game.player.set_fade(0.)

func free_at(center_point: Vector3, distance:=22.):
	free_pitch=-.52
	free_yaw=-.28
	inspection=center_point
	dist=distance

func pose(at: Vector3, at_target: Vector3, fov: float):
	lens.fov=fov
	lens.global_position=at
	lens.look_at(at_target,Vector3.UP)
	game.player.set_fade(0.)

func start_cue(id: String):
	if mode==2 or held or id not in ["lantern","lamp","dawn","smoke","corner","blocked","finish","green","alley"]:return
	cue_id=id
	cue_time=0.
	cue_length={"lantern":10.85,"lamp":2.45,"dawn":4.5,"smoke":1.65,"corner":3.1,"blocked":1.65,"finish":5.67,"green":2.8,"alley":2.54}[id]
	director_view=true

func showcase(id: String):
	if held or mode!=1:return
	if id in ["plaza","street","canal","green","dog","alley"]:
		cue_id=id
		cue_time=0.
		cue_length={"plaza":1.28,"street":1.47,"canal":1.28,"green":1.35,"dog":1.25,"alley":1.15}[id]
		director_view=true

func _sequence(dt: float) -> bool:
	if cue_length<=0.:return false
	cue_time+=dt
	if cue_time>cue_length:
		cancel()
		return false
	var t:=smoothstep(0.,cue_length,cue_time)
	var p:=game.player.global_position
	match cue_id:
		"lantern":
			if cue_time<1.05:
				pose(Vector3(-1.33,8.70,-37.01),game.plants.lantern.global_position,53.)
			elif cue_time<4.8:
				pose(Vector3(5.48,11.2+cue_time,-28.0),Vector3(2.83,13.78,-36.0),61.)
			elif cue_time<6.4:
				pose(Vector3(-.12,21.65,-36.20),Vector3(1.12,22.62,-38.34),59.)
			elif cue_time<8.95:
				pose(Vector3(5.71,12.44+t*.49,-34.35),Vector3(5.90,11.22,-38.56),48.)
			else:pose(Vector3(11.18,9.44,-37.21),Vector3(10.13,9.07,-34.54),58.)
		"smoke":pose(Vector3(3.69,11.79,-39.22),L.FLUE-Vector3.UP*.19,46.)
		"lamp":pose(Vector3(.04,12.01,-32.32),Vector3(-.9,11.88,-35.64),48.)
		"dawn":
			if cue_time<3.24:
				pose(Vector3(-1.035,22.68,-36.34).lerp(Vector3(-.29,22.83,-35.91),t),Vector3(1.45,22.26,-38.42),63.)
			else:pose(Vector3(8.43,11.68,-27.47),Vector3(6.75,10.37,-35.36),55.)
		"blocked":pose(Vector3(2.16,22.43,-40.51),Vector3(1.15,23.08,-38.48),47.)
		"corner","dog":pose(Vector3(-7.06,12.13,-58.81),Vector3(-6.43,11.78,-60.27),53.)
		"finish":pose(Vector3(7.39+t,17.02,-90.9),Vector3(5.50,16.24,-95.44),48.)
		"plaza":pose(Vector3(-.65,7.21,1.25),Vector3(.53,10.41,-17.58),49.)
		"street":pose(Vector3(-1.57,9.8,-24.91),Vector3(4.4,13.25,-37.33),66.)
		"green":pose(Vector3(14.28,9.78,-34.96),Vector3(11.45,9.55,-37.58),64.)
		"alley":pose(Vector3(5.99,12.26,-34.14),Vector3(6.,11.3,-38.82),49.)
		"canal":pose(Vector3(-1.22,22.54,-79.72),Vector3(6.5,15.64,-87.39),58.)
		_:return false
	return true

func _fold_camera():
	var p:=game.player.position
	if game.player.action!="" and not orbiting and not aim:
		match game.player.action:
			"chimney","return":
				pose(Vector3(5.80,16.86,-33.05),p+Vector3.UP*.55,51.)
				return true
	return false

func _direct_walk(dt: float, journey):
	var p:=game.player.position
	if journey.walker.active and aimed_recently<=0:
		var d: Vector3=journey.along
		yaw=lerp_angle(yaw,atan2(-d.x,-d.z),1.-exp(-4.06*dt))
		pitch=lerpf(pitch,deg_to_rad(-15.),1.-exp(-3.4*dt))
	if p.z< -82.54 and p.z> -85.84 and journey.beat==8 and aimed_recently<=0:
		if p.x>6.8:
			pose(Vector3(11.02,21.70,-81.17),Vector3(6.46,15.75,-87.42),57.)
			return true
		if p.x<3.65:
			pose(Vector3(3.78,18.49,-81.60),Vector3(2.12,15.95,-84.04),56.)
			return true
	return false

func update(dt: float, journey):
	if held:return
	aimed_recently=maxf(0,aimed_recently-dt)
	if mode==2:
		_free(dt)
		return
	if game.player.action!="" and cue_id in ["green","alley","smoke"]:cancel()
	if _sequence(dt):return
	if aimed_recently<=0. and _fold_camera():return
	if mode==1 and journey.playing and _direct_walk(dt,journey):return
	var player:=game.player
	var pos:=player.global_position
	var tower:=pos.x> -2.1 and pos.x<4.33 and pos.y>=7.33 and pos.z< -35.28 and pos.z> -41.72
	var cottage:=pos.x>8.14 and pos.x<17.21 and pos.z< -34.19 and pos.z> -41.72
	var alley:=pos.x>4.16 and pos.x<8.69 and pos.z< -36.51 and pos.z> -40.7 and pos.y<13.
	var school_room:=pos.z< -57.25 and pos.z> -68.36 and pos.x<2.31 and pos.x> -18.49
	room=tower or cottage or alley
	var target_fov:=40.
	arm_goal=outdoor
	if room:
		arm_goal=1.87 if tower else (2.08 if cottage else 1.51)
		target_fov=66. if tower or alley else 61.
	elif school_room:
		arm_goal=2.96
		target_fov=51.
	elif pos.z< -82.:
		target_fov=49.
	if aim:
		target_fov=maxf(38.,target_fov-8.)
		arm_goal=minf(arm_goal,2.15)
	var goal:=pos+Vector3.UP*(1.18 if room else (1.12 if school_room else 1.06))
	if aim:goal+=Vector3.UP*.17
	elif room and game.selected in [2,3] and game.available(game.selected):goal.y-=.24
	anchor.x=goal.x
	anchor.z=goal.z
	anchor.y=goal.y if just_started or absf(anchor.y-goal.y)>.85 else lerpf(anchor.y,goal.y,1.-exp(-21.*dt))
	var rot:=Basis.from_euler(Vector3(pitch,yaw,0))
	arm.global_transform=Transform3D(rot,anchor)
	arm.spring_length=lerpf(arm.spring_length,arm_goal,1.-exp(-7.7*dt))
	var desired:=arm.spring_length
	# The SpringArm follows on the physics tick. Sweep the new frame too, so a
	# mouse flick cannot leave the view one frame behind a close wall.
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=arm.shape
	q.transform=Transform3D(Basis.IDENTITY,anchor)
	q.motion=rot.z*desired
	q.collision_mask=WALK_MASK
	q.margin=.008
	var sweep:=get_world_3d().direct_space_state.cast_motion(q)
	var safe:=desired
	if not sweep.is_empty() and sweep[0]<1.:
		safe=maxf(.005,desired*sweep[0]-.039)
	if not just_started and arm.get_hit_length()>.001:
		safe=minf(safe,arm.get_hit_length()+.018)
	tight=safe<.92
	if just_started:spring_len=safe
	else:spring_len=minf(safe,lerpf(spring_len,safe,1.-exp(-8.1*dt)))
	if spring_len<1.52:
		target_fov=maxf(69.,target_fov)
	lens.fov=target_fov if just_started else lerpf(lens.fov,target_fov,1.-exp(-9.7*dt))
	lens.global_transform=Transform3D(rot,anchor+rot.z*spring_len)
	player.set_fade(1.-smoothstep(.173,.721,spring_len))
	view_distance=spring_len
	just_started=false
