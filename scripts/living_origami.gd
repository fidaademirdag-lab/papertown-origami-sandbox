extends CharacterBody3D
## A single collision body carries the original paper. Guidance steers and
## requests actions through the same forces, jumps and cooldowns as a player.
const Shell := preload("res://scripts/paper_shell.gd")
const LIGHTHOUSE := Vector3(0.,1.35,-12.2)
const CHIME := Vector3(-4.10,2.25,-8.70)
const WALL := Vector3(4.1,.57,-5.6)
const SWITCH := Vector3(4.35,0.,-8.30)
const HOPS := [Vector3(-2.18,0,-1.75),Vector3(-4.08,.42,-4.18),Vector3(-4.1,.92,-6.4),Vector3(-4.1,1.48,-8.68)]
const APRON := [Vector3(0,0,-1.02),Vector3(2.65,0,-1.78)]
const GRAVITY := 9.81
const WATER := -.055

var stats: Dictionary
var soul: Dictionary
var arena: Node
var audio: Node
var art: Node3D
var age := 0.0
var distance_m := 0.0
var max_height := 0.0
var live_distance := 0.0
var live_height := 0.0
var pilot_enabled := true
var yaw_drift := 0.0
var lateral_drift := 0.0
var thermal := false
var wet := false
var landed := false
var double_jumps := 0
var shots := 0
var pushes := 0
var finished := false
var controlled := false
var _origin := Vector3.ZERO
var _burst: Callable
var _move := ""
var _action := ""
var _gold := false
var _bank := 0.
var _coil := 0.
var _heading := Vector3.FORWARD
var _speed := 0.
var _steer := Vector3.ZERO
var _manual_time := 0.
var _action_queued := false
var _reload := 0.
var _wake := 0.
var _boost := 0.
var _footfall := 0.
var _waypoint := 0
var _charge := 0.
var _charge_age := 0.
var _jump_goal := Vector3.ZERO
var _jump_time := 0.
var _jump_speed := 0.
var _jumping := false
var _double_ready := false
var _paddle := false
var _oar_wait := 0.
var _spin_return := false
var _old_ground := false
var _recoil := Vector3.ZERO
var _hit_wait := 0.
var _radius := .19
var _balance_sign := 1.
var _rope := Node3D.new()
var _flap_wait := 0.
var _flap_speed := 0.
var _flight_trim := 0.
var _trajectory: MeshInstance3D
var _trajectory_mesh := ImmediateMesh.new()

func setup(nodes: Array, geometry: Dictionary, dna: Dictionary, world: Node, sound: Node, burst: Callable) -> void:
	stats = geometry
	soul = dna
	arena = world
	audio = sound
	_burst = burst
	_move = soul.locomotion
	_action = soul.action
	_gold = stats.craft_tier=="artisan"
	_balance_sign = signf(stats.balance) if absf(stats.balance)>.002 else (-1. if soul.quirk=="wobble_left" else 1.)
	art = load("res://scripts/living_paper_art.gd").new()
	add_child(art)
	art.setup(nodes,stats,soul)
	var bounds: AABB
	for i in nodes.size():
		var box: AABB = nodes[i].transform*nodes[i].mesh_instance.mesh.get_aabb()
		bounds = box if i==0 else bounds.merge(box)
	var center := bounds.get_center()
	position = Vector3(center.x,.016,center.z)
	_origin = position
	floor_snap_length = .055
	safe_margin = .001
	collision_layer = 4
	collision_mask = 3
	_radius = clampf(art.radius,.125,.245)
	if _move=="BIPED_WALK":
		_radius = minf(_radius,.184)
	var hit := CollisionShape3D.new()
	var tall := clampf(art.height,.105,.71)
	if _move=="STATIC_STRUCT":
		var support := BoxShape3D.new()
		support.size = Vector3(maxf(.22,bounds.size.x),tall,maxf(.22,bounds.size.z))
		hit.shape = support
	else:
		var cylinder := CylinderShape3D.new()
		cylinder.radius = _radius
		cylinder.height = tall
		hit.shape = cylinder
	hit.position.y = tall*.5
	add_child(hit)
	add_child(_rope)
	_make_trajectory()
	match _move:
		"GLIDE":
			_speed = 3.10+.98*sqrt(soul.lift)
			velocity = Vector3(0,1.55+.52*minf(soul.lift,1.16),-_speed)
		"TREAD_ROLL","BIPED_WALK","STATIC_STRUCT":
			velocity = Vector3(0,1.32,-2.6)
		"SPIN_WHIRL":
			velocity.y = 4.1
		"FLOAT_SWIM":
			velocity.z = -2.65

func _process(delta: float) -> void:
	art.animate(delta,velocity,is_on_floor(),_coil,_bank,wet)

func request_action() -> void:
	_action_queued = true

func _read_pilot() -> Vector3:
	return Vector3(int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-
		int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),0,
		int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-
		int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))).normalized()

func _physics_process(dt: float) -> void:
	age += dt
	_wake -= dt
	_hit_wait -= dt
	_reload = maxf(0.,_reload-dt)
	_boost = maxf(0.,_boost-dt)
	_manual_time = maxf(0.,_manual_time-dt)
	_flap_wait = maxf(0.,_flap_wait-dt)
	_flap_speed = move_toward(_flap_speed,0.,dt*1.8)
	_steer = _read_pilot() if pilot_enabled else Vector3.ZERO
	var use := _action_queued
	if not _steer.is_zero_approx() or (use and pilot_enabled):
		_manual_time = 1.12
		finished = false
	controlled = _manual_time>0.
	_action_queued = false
	if use:
		if _move=="GLIDE" and controlled:
			_flap()
		_do_action()
	match _move:
		"GLIDE": _fly(dt)
		"HOP": _hop(dt,use)
		"TREAD_ROLL","BIPED_WALK": _motor(dt)
		"FLOAT_SWIM": _swim(dt)
		"HOVER_LIFT": _levitate(dt)
		"SPIN_WHIRL": _spin(dt)
		"STATIC_STRUCT": _unfold(dt)
	var incoming := velocity
	move_and_slide()
	_collisions(incoming)
	position.x = clampf(position.x,-6.4,6.4)
	position.z = clampf(position.z,-14.24,.54)
	_measure()
	_water_contact()
	_objectives()
	if _move!="SPIN_WHIRL":
		rotation.y = lerp_angle(rotation.y,atan2(-_heading.x,-_heading.z),1.-exp(-13.*dt))
	_old_ground = is_on_floor()
	_update_trajectory(dt)

func _measure() -> void:
	var offset := position-_origin
	live_distance = Vector2(offset.x,offset.z).length()
	live_height = maxf(0.,offset.y)
	distance_m = maxf(distance_m,live_distance)
	max_height = maxf(max_height,live_height)
	lateral_drift = maxf(lateral_drift,absf(offset.x))
	yaw_drift = maxf(yaw_drift,absf(rad_to_deg(atan2(_heading.x,-_heading.z))))

func _flat(to: Vector3) -> Vector3:
	return Vector3(to.x-position.x,0.,to.z-position.z)

func _drive(direction: Vector3, speed: float, dt: float, response := 12.) -> void:
	if direction.length_squared()>.0001:
		_heading = direction.normalized()
	var desired := direction.limit_length(1.0)*speed
	velocity.x = move_toward(velocity.x,desired.x,response*dt)
	velocity.z = move_toward(velocity.z,desired.z,response*dt)

func _fly(dt: float) -> void:
	if landed:
		velocity.y = -1.
		_drive(_steer,1.55,dt)
		_bank = move_toward(_bank,0.,dt*1.6)
		return
	var crooked := 1.-float(stats.symmetry)
	var yaw_speed := _balance_sign*(crooked*.82+absf(stats.balance)*.92)
	var steer := 0.
	if controlled:
		# Aircraft controls are relative to the nose; W/S never turns it back.
		steer = -_steer.x*1.55
	_flight_trim = lerpf(_flight_trim,-_steer.z if controlled else 0.,1.-exp(-4.*dt))
	_heading = _heading.rotated(Vector3.UP,(steer-yaw_speed)*dt).normalized()
	# Positive Z roll lowers the left wing. Match the signed manual turn.
	var roll := steer-yaw_speed if controlled else yaw_speed
	_bank = lerpf(_bank,clampf(roll*.52+crooked*.37*sin(age*9.),-.78,.78),1.-exp(-7.*dt))
	var airspeed := _speed+_flap_speed-_flight_trim*.08
	# Lift varies quadratically with relative air speed. A stalled, banked
	# wing loses lift. The throw, balance and wing loading are all local.
	var support := 7.79+(minf(soul.lift,1.20)-1.)*2.05
	var lift := support*pow(airspeed/_speed,2.)*cos(_bank*.69)
	velocity.y += (minf(11.,lift)-GRAVITY+_flight_trim*1.15)*dt
	velocity.x = _heading.x*airspeed
	velocity.z = _heading.z*airspeed
	if not controlled and _action=="SHOOT_PELLET" and position.z< -4.2 and shots==0:
		_do_action()
	if not thermal and soul.lift>1.10 and absf(position.z+6.5)<.16 and Vector2(position.x,position.y-.9).length()<.95:
		thermal = true
		velocity.y += 1.29
		_burst.call(position,46,"thermal")
		audio.play_fx("sfx_paper_peek_chime",-8.,1.22)
	if age>.2 and velocity.y<=0. and (is_on_floor() or (_in_creek() and position.y<=WATER+.012)):
		landed = true
		finished = true
		velocity = Vector3.ZERO
		audio.play_fx("sfx_jump_land_grass",-14.)

func _flap() -> void:
	if _flap_wait>0.:
		return
	_flap_wait = .56
	_flap_speed = 1.65
	velocity.y += .64
	landed = false
	finished = false
	art.flap_boost()
	_burst.call(position+Vector3.UP*.12,22,"thermal")
	audio.glide_flap()

func _hop(dt: float, use: bool) -> void:
	_jump_time += dt
	if is_on_floor() and _jumping and _jump_time>.15:
		_jumping = false
		_double_ready = false
		audio.play_fx("sfx_step_lotus_pad",-9.)
		_burst.call(position,12,"tab")
	if not _jumping:
		velocity.y = -1.
		_drive(Vector3.ZERO,0,dt,30.)
		if _waypoint<HOPS.size() and _flat(HOPS[_waypoint]).length()<.39 and position.y>=HOPS[_waypoint].y-.05:
			_waypoint += 1
		var limit := 4 if _gold else 3
		if _charge<=0. and (use or not _steer.is_zero_approx() or (not controlled and _waypoint<limit)):
			_charge = .22
			_charge_age = 0.
		if _charge<=0.:
			finished = true
			return
		_charge_age += dt
		var holding := controlled and pilot_enabled and (Input.is_key_pressed(KEY_F) or Input.is_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
		_charge = maxf(0.,.22-_charge_age)
		if holding and _charge_age<.75:
			_charge = maxf(.001,_charge)
		_coil = clampf(_charge_age/(.75 if holding else .22),0.,1.)
		var manual := controlled or use or _waypoint>=limit
		var facing := _steer if not _steer.is_zero_approx() else _heading
		_jump_goal = position+facing*2.45 if manual else HOPS[_waypoint]
		_heading = _flat(_jump_goal).normalized()
		if _charge<=0.:
			_jump_time = 0.
			_jumping = true
			_double_ready = _gold
			_leap(_hop_launch_vertical(),false)
	else:
		_coil = move_toward(_coil,0.,dt*13.)
		velocity.y -= GRAVITY*dt
		if not _steer.is_zero_approx():
			_drive(_steer,3.65*sqrt(soul.jump),dt,9.)
		elif not controlled and velocity.y<1.55 and _flat(_jump_goal).dot(_heading)>.035:
			# A terrace lip can cancel forward speed just before the feet
			# clear it. Extend the legs over the edge as the spring uncoils.
			_drive(_heading,_jump_speed,dt,42.)
		if _double_ready and _jump_time>.18 and (use or (not controlled and _waypoint==3 and velocity.y<.55)):
			_double_ready = false
			double_jumps += 1
			_leap(3.48,true)
		_bank = sin(_jump_time*7.)*(.044+.38*(1.-stats.symmetry))*_balance_sign

func _leap(vertical: float, extra: bool) -> void:
	velocity = _leap_velocity(vertical,extra)
	_jump_speed = Vector2(velocity.x,velocity.z).length()
	_heading = Vector3(velocity.x,0.,velocity.z).normalized()
	audio.play_fx("sfx_jump_takeoff",-7.,1.19 if extra else 1.)
	if extra:
		_burst.call(position,54,"thermal")
		audio.play_fx("sfx_manual_unlock_water",-12.,1.2)

func _leap_velocity(vertical: float, extra: bool) -> Vector3:
	var gap := _flat(_jump_goal)
	var apex := vertical*vertical-2.*GRAVITY*(_jump_goal.y-position.y)
	var flight := (vertical+sqrt(maxf(.2,apex)))/GRAVITY
	if _gold and _waypoint==3 and not extra:
		flight += .51
	var speed := minf(4.85*sqrt(soul.jump),gap.length()/maxf(.2,flight-.012))
	var heading := gap.normalized().rotated(Vector3.UP,_balance_sign*.6*(1.-stats.symmetry))
	return heading*speed+Vector3.UP*vertical

func _hop_launch_vertical() -> float:
	return 3.28*sqrt(soul.jump)+.055+.55*clampf((_charge_age-.22)/.53,0.,1.)

func _motor(dt: float) -> void:
	var tank := _move=="TREAD_ROLL"
	var speed: float = (1.55+.82*soul.power) if tank else (1.53+.94*soul.power)
	velocity.y -= GRAVITY*dt
	if is_on_floor():
		velocity.y = -.42
	if controlled:
		_drive(_steer,speed,dt)
	elif _waypoint<2:
		var delta := _flat(APRON[_waypoint])
		_drive(delta.normalized(),speed,dt,21.)
		if delta.length()<.16:
			_waypoint += 1
	elif tank:
		_approach_wall(speed,dt)
	else:
		_approach_crate(speed,dt)
	velocity += _recoil
	_recoil = _recoil.move_toward(Vector3.ZERO,dt*4.)
	if not tank and is_on_floor() and Vector2(velocity.x,velocity.z).length()>.42:
		_footfall -= dt
		if _footfall<=0.:
			_footfall = .23
			audio.play_fx("sfx_step_wood_%02d"%(1+floori(age*4.)%4),-15.,1.14)
	_bank = sin(age*8.)*.12*(1.-soul.stability)

func _approach_wall(speed: float, dt: float) -> void:
	var target := _flat(Vector3(4.10,0,-3.52))
	if target.length()>.15 and not arena.objectives.wall_breached:
		_drive(target.normalized(),minf(speed,target.length()*5.),dt)
		return
	_drive(Vector3.ZERO,0.,dt)
	_heading = _flat(WALL).normalized()
	if arena.objectives.wall_breached:
		finished = true
	elif absf(wrapf(rotation.y-atan2(-_heading.x,-_heading.z),-PI,PI))<.12:
		_do_action()

func _approach_crate(speed: float,dt: float) -> void:
	var box: Vector3 = arena.crate.global_position
	var axis := Vector3(SWITCH.x-box.x,0.,SWITCH.z-box.z).normalized()
	if arena.objectives.switch_activated:
		# Turn back to the maker as the lanterns rise.
		if not finished:
			velocity.y = 1.45
		_heading = Vector3(-.78,0,.63).normalized()
		finished = true
		_drive(Vector3.ZERO,0.,dt)
		return
	var behind := box-axis*.615
	var point := Vector3(2.50,0,-6.23) if _waypoint==2 else behind
	var target := _flat(point)
	if _waypoint<=3 and target.length()<.098:
		_waypoint += 1
	if _waypoint<=3:
		_drive(target.normalized(),minf(speed,target.length()*7.),dt,22.)
	else:
		# Correct lateral slip by keeping the hands on the crate's back face.
		var to_box := _flat(box)
		var side := to_box-axis*to_box.dot(axis)
		_drive((axis+side*5.).normalized(),minf(1.52,to_box.length()*2.9),dt)
		if to_box.length()<.695:
			_do_action()
		elif to_box.length()>.91:
			_waypoint = 3

func _in_creek() -> bool:
	return absf(position.x)<2.3 and position.z< -2.2 and position.z> -12.6 and not (absf(position.x)<.83 and position.z< -11.16)

func _swim(dt: float) -> void:
	var to_pier := _flat(Vector3(0,0,-10.99))
	var pace := 1.6+1.13*float(soul.power)+.8*_boost
	var direction := _steer if controlled else to_pier.normalized()
	if not controlled and to_pier.length()<.16:
		finished = true
		direction = Vector3.ZERO
	_drive(direction,pace,dt)
	if wet and Vector2(velocity.x,velocity.z).length()>.35:
		_oar_wait -= dt
		if _oar_wait<=0.:
			audio.play_fx("sfx_oar_stroke_%02d"%randi_range(1,3),-15.5,randf_range(.95,1.05))
			_oar_wait += .58
	if not _paddle and position.z< -1.07:
		_paddle = true
		velocity.y = 2.18
		audio.play_fx("sfx_jump_takeoff",-13.)
	if _in_creek() and (wet or position.y<WATER+.022):
		var wave := WATER+.021+.026*sin(age*4.+position.z*1.6)
		velocity.y += ((wave-position.y)*86.-velocity.y*12.)*dt
	else:
		velocity.y -= GRAVITY*dt

func _levitate(dt: float) -> void:
	var target := _flat(LIGHTHOUSE+Vector3.BACK*.42)
	var dir := _steer if controlled else target.normalized()
	if not controlled and target.length()<.22:
		finished = true
		dir = Vector3.ZERO
	_drive(dir,1.95+.62*soul.power,dt,4.)
	var hover := 1.26+.09*sin(age*3.4)+.44*_boost
	velocity.y += ((hover-position.y)*12.-velocity.y*5.1)*dt
	_bank = .083*sin(age*3.)

func _spin(dt: float) -> void:
	rotation.y += dt*(8.+5.*soul.power+_boost*6.)
	# Circle back along the opposite bank before reaching the end of the creek.
	if position.z< -10.8:
		_spin_return = true
	elif position.z> -1.5:
		_spin_return = false
	var side := -1. if _spin_return else 1.
	var lane := side*1.24+.47*sin(age*1.92)
	var course := Vector3(clampf(lane-position.x,-.86,.86),0.,-side)
	# A gust by itself should carry the spinner forward even during manual control.
	_drive(course if _steer.is_zero_approx() else _steer,1.78+.36*_boost,dt,5.)
	var height: float = .67+.38*soul.lift+.12*sin(age*3.4)+.36*_boost
	velocity.y += ((height-position.y)*15.-velocity.y*5.4)*dt
	_bank = .2*sin(age*6.7)

func _unfold(dt: float) -> void:
	velocity.y -= GRAVITY*dt
	_drive(_steer if controlled else (Vector3.FORWARD if position.z> -1.62 else Vector3.ZERO),1.56,dt)
	if is_on_floor() and age>.4 and not controlled and position.z<=-1.62 and not finished:
		finished = true
		_do_action()
		audio.play_fx("sfx_item_place",-9.)

func _do_action() -> void:
	if _reload>0.:
		return
	art.perform_action()
	_reload = .56
	match _action:
		"SHOOT_PELLET":
			var shot := _shot_solution()
			var at: Vector3 = shot.origin
			var aim: Vector3 = shot.direction
			var shell := Shell.new()
			_rope.add_child(shell)
			shell.top_level = true
			shell.launch(arena,at,aim,soul,_move=="GLIDE" or stats.material_mix.fire>=stats.material_mix.water,_burst)
			shots += 1
			if _move=="GLIDE":
				# Breathe with each wingbeat, even when taking over just after the first shot.
				_reload = _flap_wait
			else:
				_recoil = -_heading*.48
				_reload = 1.01
			_burst.call(at,19,"blast")
			audio.play_fx("sfx_origami_pop_fire",-7.,1.3 if soul.buff_multiplier<1. else .93)
		"PUSH_CARRY":
			_reload = .115
			_push(1.04,false)
		"LIGHT_AURA":
			_boost = 1.20
			audio.play_fx("sfx_paper_peek_chime",-9.5,1.26)
			audio.play_fx("sfx_hint_fire",-18.)
			_burst.call(position+Vector3.UP*.2,28,"thermal")
		"CUT_DASH":
			_boost = .71
			if landed:
				landed = false
				velocity.y = 1.2
			if _move!="GLIDE":
				velocity += _heading*2.6
			_burst.call(position,19,"thermal")
			audio.play_fx("sfx_scissors_snip",-8.)
		"WATER_EXPAND":
			_boost = 1.25
			audio.play_fx("sfx_water_inflate",-9.)
			if _in_creek():
				arena.ripple(position)
		"WIND_BLOW":
			_push(1.48,true)
			if _move=="SPIN_WHIRL":
				_boost = 1.1
				velocity.y = maxf(velocity.y,3.15)
				_burst.call(position+Vector3.UP*.16,26,"thermal")
			else:
				if _move!="HOP":
					velocity.y += .94
				_burst.call(position+_heading*.19,24,"thermal")
			audio.play_fx("sfx_paper_touch",-10.,.79)

func _shot_solution() -> Dictionary:
	# Share the exact muzzle/aim with the preview, including tiny pellet physics.
	var at: Vector3 = art.muzzle.global_position if is_instance_valid(art.muzzle) else global_position+Vector3.UP*.31+_heading*.34
	var aim := (_heading+Vector3.UP*.12).normalized()
	if _move=="GLIDE" and controlled:
		# Follow the climbing or diving nose as well as the player's turn.
		aim = (_heading*(_speed+_flap_speed)+Vector3.UP*velocity.y).normalized()
	if not controlled:
		if _move=="TREAD_ROLL" and not arena.objectives.wall_breached:
			aim = (WALL+Vector3.UP*.05-at).normalized()
		elif _move=="GLIDE" or _flat(LIGHTHOUSE).normalized().dot(_heading)>.96:
			var time: float = at.distance_to(LIGHTHOUSE)/(6.1+1.37*soul.buff_multiplier)
			aim = (LIGHTHOUSE+Vector3.UP*1.03*time*time-at).normalized()
	var tiny: bool = soul.buff_multiplier<1.
	var world_gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity",9.8))
	return {"origin":at,"direction":aim,
		"velocity":aim*(2.6 if tiny else 6.1+1.37*soul.buff_multiplier),
		"gravity":world_gravity*(1. if tiny else .21),"lifetime":.65 if tiny else 2.8,
		"radius":.038 if tiny else .083*sqrt(soul.buff_multiplier)}

func _make_trajectory() -> void:
	_trajectory = MeshInstance3D.new()
	_trajectory.name = "GoldenPaperAim"
	_trajectory.mesh = _trajectory_mesh
	_trajectory.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("ffe5a1")
	material.emission_enabled = true
	material.emission = Color("ffd579")
	material.emission_energy_multiplier = 1.7
	_trajectory.material_override = material
	add_child(_trajectory)
	_trajectory.top_level = true
	_trajectory.global_transform = Transform3D.IDENTITY
	_trajectory.visible = false

func _update_trajectory(dt: float) -> void:
	_trajectory_mesh.clear_surfaces()
	var hopping := _move=="HOP" and _charge>0. and not _jumping
	_trajectory.visible = controlled and (_action=="SHOOT_PELLET" or hopping)
	if not _trajectory.visible:
		return
	var point := global_position
	var preview_velocity := Vector3.ZERO
	var gravity := GRAVITY
	var duration := 1.25
	var radius := _radius
	if hopping:
		preview_velocity = _leap_velocity(_hop_launch_vertical(),false)
	else:
		var shot := _shot_solution()
		point = shot.origin
		preview_velocity = shot.velocity
		gravity = shot.gravity
		duration = minf(1.8,shot.lifetime)
		radius = shot.radius
	var step := maxf(.001,dt)
	var count := ceili(duration/step)
	var every := maxi(1,roundi((.048 if hopping else .026)/step))
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 3
	query.exclude = [get_rid()]
	_trajectory_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in count:
		if hopping and index>0 and not _steer.is_zero_approx():
			var desired := _steer*3.65*sqrt(soul.jump)
			preview_velocity.x = move_toward(preview_velocity.x,desired.x,step*9.)
			preview_velocity.z = move_toward(preview_velocity.z,desired.z,step*9.)
		if not hopping or index>0:
			preview_velocity.y -= gravity*step
		var next := point+preview_velocity*step
		# The bottom of the simulated body meets terrain before its centre.
		var offset := Vector3.ZERO if hopping else Vector3.DOWN*radius
		query.from = point+offset
		query.to = next+offset
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			_trajectory_dot(hit.position-offset,.025)
			break
		point = next
		if index%every==0:
			_trajectory_dot(point,lerpf(.018,.009,float(index)/maxf(1.,count)))
	_trajectory_mesh.surface_end()

func _trajectory_dot(point: Vector3, radius: float) -> void:
	# An eight-faced fleck reads as a folded gold paper dot from every view.
	var top := point+Vector3.UP*radius
	var bottom := point-Vector3.UP*radius
	var ring := [point+Vector3.RIGHT*radius,point+Vector3.BACK*radius,
		point+Vector3.LEFT*radius,point+Vector3.FORWARD*radius]
	for index in 4:
		_trajectory_mesh.surface_add_vertex(top)
		_trajectory_mesh.surface_add_vertex(ring[index])
		_trajectory_mesh.surface_add_vertex(ring[(index+1)%4])
		_trajectory_mesh.surface_add_vertex(bottom)
		_trajectory_mesh.surface_add_vertex(ring[(index+1)%4])
		_trajectory_mesh.surface_add_vertex(ring[index])

func _push(reach: float, gust: bool) -> void:
	var bodies: Array = arena.blocks.duplicate()
	bodies.append(arena.crate)
	for body: RigidBody3D in bodies:
		var offset := _flat(body.position)
		if offset.length()>reach or absf(body.position.y-position.y)>1.05 or _heading.dot(offset.normalized())<.43:
			continue
		var direction := _heading
		if body==arena.crate and not controlled and _move=="BIPED_WALK":
			direction = Vector3(SWITCH.x-body.position.x,0.,SWITCH.z-body.position.z).normalized()
		var desired := direction*minf(2.52,1.27*soul.power+.26)
		var correction := desired-Vector3(body.linear_velocity.x,0.,body.linear_velocity.z)
		if gust:
			correction = (offset.normalized()+Vector3.UP*.4)*soul.power*2.2
		body.apply_central_impulse(correction*body.mass)
		pushes += 1
		if pushes%4==1:
			audio.play_fx("sfx_item_place",-13.)

func _collisions(incoming: Vector3) -> void:
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		var other := contact.get_collider()
		if other is RigidBody3D and other in arena.blocks and incoming.length()>1.15 and _hit_wait<=0.:
			_hit_wait = .16
			arena.blast(contact.get_position(),incoming.length()*soul.power*.52)
			_burst.call(contact.get_position(),17,"blast")
		elif _move=="BIPED_WALK" and controlled and is_on_wall() and _old_ground and contact.get_normal().y<.2:
			velocity.y = 3.72*sqrt(soul.power)
			audio.play_fx("sfx_jump_takeoff",-11.)

func _water_contact() -> void:
	var touching := _in_creek() and position.y<WATER+(.115 if wet else .038)
	if touching:
		if not wet:
			if _move=="FLOAT_SWIM":
				_do_action()
			else:
				audio.play_fx("sfx_step_lotus_pad",-7.)
			_wake = 0.
		if _wake<=0. and (not wet or velocity.length()>.25):
			arena.ripple(position)
			_wake = .27
		if _move=="GLIDE" and landed:
			position.y = WATER+.01*sin(age*4.)
	wet = touching

func _objectives() -> void:
	if not arena.objectives.lighthouse_lit:
		var gap := _flat(LIGHTHOUSE).length()
		var burning: bool = stats.material_mix.fire>0. and _move=="GLIDE" and position.y>.71 and gap<1.01
		var lantern := _action=="LIGHT_AURA" and position.distance_to(LIGHTHOUSE)<1.86
		var dock: bool = _move=="FLOAT_SWIM" and stats.material_mix.water>.45 and absf(position.x)<.99 and position.z<=-10.81
		if burning or lantern or dock:
			arena.ignite()
	if not arena.objectives.chime_rung and _move in ["HOP","GLIDE","BIPED_WALK"]:
		if (position+Vector3.UP*art.height*.66).distance_to(CHIME)<.83:
			arena.ring_chime()
	if not arena.objectives.switch_activated and is_on_floor() and _flat(SWITCH).length()<.41 and stats.material_mix.cardstock>=.5 and stats.rigidity>.45:
		arena.press_switch()
