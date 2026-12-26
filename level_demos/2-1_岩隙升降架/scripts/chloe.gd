extends CharacterBody3D
## Chapter 2 Chloe controller powered by Chapter 1's V2 CloudRig gait, welded PALM_ROOTS,
## velocity-mapped non-looping jump, torso lean/bank/lead, skirt cloth, and Aux11..15 corrective skins.
const Hero = preload("res://scripts/chloe_movement.gd")
const Hands = preload("res://scripts/hands.gd")
const G = preload("res://scripts/origami_geometry.gd")
const C = preload("res://scripts/paper_craft.gd")
const L = preload("res://scripts/landmarks.gd")

const FoldedLight=preload("res://scripts/strong_light_source.gd")
var watch_light: FoldedLight
var lamp_glow: OmniLight3D
var lamp_crease: Node3D
var shade_open:=true
func fold_shade(opened:bool):
	shade_open=opened
	watch_light.is_active=opened
	lamp_glow.light_energy=.84 if opened else .23
	lamp_crease.visible=opened

const GRAVITY := 18.5
const GRAVITY_UP := 13.2
const FROG_GRAVITY := 18.5
const FROG_VY := 11.70
const FROG_SPEED := 3.24
var climb_input:=1.
var climb_from:=Vector3.ZERO
const JUMP_SPEED := 4.95
const WALK := 1.62
const JOG := 2.45
const RUN := 3.45
const CROUCH_SPEED := 0.82
const HEIGHT := 1.60
# Idle frame 0 skin measured with MeshInstance3D.bake_mesh_from_current_skeleton_pose().
const IDLE_TO_BIND := 1.56417 / 1.60
const RADIUS := 0.216
const GROUND_MARGIN := 0.004

signal sound(id: String)
signal arrived(id: String)
signal lost_grip(id: String)

var actor := Hero.new()
var hands := Hands.new()
var model: Node3D
var anim: AnimationPlayer
var rig: Skeleton3D
var meshes: Array[MeshInstance3D] = []
var frog_green: MeshInstance3D
var frog_black: MeshInstance3D
var watch: Node3D
var capsule: CapsuleShape3D
var hull_shape: CollisionShape3D

var air_time := 0.0
var coyote := 0.0
var step_meter := 0.0
var foot := false
var jump_buffer := 0.0
var jump_phase := 0
var land_age := 10.0
var launch_speed := 0.0
var short_jump := false
var turning := 0.0
var crouch := false
var on_stairs := false

var action := ""
var path := []
var leg := 0
var leg_time := 0.0
var start: Vector3
var travel := 0.0
var climbing := false
var green_launch := false
var last_obstacle := ""
var grounded := false
var had_jump := false
var fog_light: OmniLight3D
var coat_alpha := 0.0
var clip: String:
	get:
		return String(actor.current)

# Chapter 1 two-stage inertial pendulum state for right-hand WatchLight carry.
var watch_last_pos := Vector3.ZERO
var watch_prev_yaw := PI
var watch_ring := Vector2.ZERO
var watch_rope := Vector2.ZERO
var watch_ring_vel := Vector2.ZERO
var watch_rope_vel := Vector2.ZERO
var watch_ready := false

func _ready():
	name = "Chloe"
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(55.5)
	floor_snap_length = 0.34
	floor_constant_speed = true
	floor_block_on_wall = true
	safe_margin = GROUND_MARGIN
	max_slides = 8

	capsule = CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = HEIGHT
	hull_shape = CollisionShape3D.new()
	hull_shape.shape = capsule
	hull_shape.position.y = HEIGHT * 0.5
	add_child(hull_shape)

	actor.attach(self)
	model = actor.actor
	model.name = "Chloe_Movement_v2"
	rig = actor.rig
	anim = actor.player

	var crown := 0.0
	for mi: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).begins_with("Game_Hair_"):
			crown = maxf(crown, (mi.global_transform * mi.get_aabb()).end.y - global_position.y)
	# Scale Movement_v2 and all child Aux11..15 corrective skins uniformly to 1.60 m.
	var uniform_scale := HEIGHT / (crown * IDLE_TO_BIND)
	model.scale = Vector3.ONE * uniform_scale
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		meshes.append(mi)
		# Keep the animated skins opaque. Use a soft paper finish for local highlights.
		mi.layers=32
		for j in mi.mesh.get_surface_count():
			var src:=mi.get_active_material(j)
			if src is StandardMaterial3D:
				var mat:StandardMaterial3D=src.duplicate()
				mat.roughness=maxf(.81,mat.roughness)
				mat.metallic=0.
				mat.metallic_specular=.09
				mat.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED
				mi.set_surface_override_material(j,mat)

	hands.setup(rig)
	actor.set_up_gait(hands)
	hands.register_clip("Walk_Carry", anim.get_animation("Chloe_Walk_Carry"))
	hands.register_clip("Upstairs", anim.get_animation("Chloe_Upstairs"))
	hands.register_clip("Downstairs", anim.get_animation("Chloe_Downstairs"))
	actor.choose(Hero.IDLE)
	model.rotation.y = PI

	frog_green = C.mesh(self, "GreenFrog", Vector3.UP * 0.06, G.build_origami_frog(0.79), C.mat(Color("#69bc54"), 0.24))
	frog_black = C.mesh(self, "BlackFrog", Vector3.UP * 0.06, G.build_origami_frog(0.82), C.mat(Color("#21172f"), 0.16))
	var crease := C.mat(Color("#c1a0e5"), 0.52)
	for side in [-1.0, 1.0]:
		for edge in [
			[Vector3(0, 0.2, -0.58), Vector3(side * 0.36, 0.14, -0.08)],
			[Vector3(side * 0.36, 0.14, -0.08), Vector3(side * 0.46, 0.24, 0.28)],
			[Vector3(side * 0.46, 0.24, 0.28), Vector3(side * 0.38, 0.0, 0.56)],
			[Vector3(side * 0.36, 0.14, -0.08), Vector3(side * 0.44, 0.0, -0.34)]
		]:
			C.beam(frog_black, "PaperHem", edge[0] * 0.82, edge[1] * 0.82, 0.008, crease, 4)
	frog_green.hide()
	frog_black.hide()

	# Build WatchLight with local origin at the top wire hook so right-hand thumb-index pinch holds it cleanly.
	watch = C.group(self, "WatchLight", Vector3(-0.22, 0.96, 0.14))
	watch.scale = Vector3.ONE * uniform_scale
	var hook_offset := -Vector3(0.032, 0.212, -0.05)
	var body := C.group(watch, "LanternBody", hook_offset)
	var glow := C.mat(Color("#ffd87b"), 0.86)
	C.mesh(body, "Lantern", Vector3.ZERO, G.build_origami_sky_lantern(0.112, 0.185), glow)
	var wire := C.mat(Color("#804525"))
	C.beam(body, "Handle", Vector3.UP * 0.08, Vector3.UP * 0.215 + Vector3(0.032, 0, -0.05), 0.009, wire)
	C.ring(body, "Rim", Vector3.UP * 0.093, 0.067, 0.008, wire)
	C.ring(body, "Base", Vector3.DOWN * 0.077, 0.079, 0.009, wire)
	for i in 6:
		var radial := Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0))
		C.beam(body, "Wire", radial * 0.076 - Vector3.UP * 0.08, radial * 0.085 + Vector3.UP * 0.081, 0.003, wire)
	lamp_glow=C.lamp(body, "Diffused", Vector3.ZERO, Color("#ffb559"), 0.84, 2.45)
	lamp_crease=C.group(body,"FoldedShade",Vector3.ZERO)
	var glint:=C.mat(Color("#ffdf84"),1.6)
	for i in 6:
		var f:=TAU*i/6.
		C.beam(lamp_crease,"Fold",Vector3(.106*cos(f),-.038,.106*sin(f)),Vector3(.106*cos(f+PI/3.),.039,.106*sin(f+PI/3.)),.008,glint)
	watch_light=FoldedLight.new()
	watch_light.name="WatchPaperLight"
	watch_light.light_id="FoldedWatch"
	watch_light.effective_range=1.85
	watch_light.occluder_collision_mask=2
	body.add_child(watch_light)
	watch.hide()

	# Soft reflected light only. Neither the stowed paper nor this bounce is a puzzle emitter.
	fog_light = C.lamp(self, "PaperBounce", Vector3(0, 2.31, 0.06), Color("#ffe3c9"), 0.36, 2.6)
	fog_light.light_cull_mask=1
	lamp_glow.light_cull_mask=1
	var bounce:=C.lamp(self,"ReflectedPaper",Vector3(.65,2.55,.72),Color("#ffe0ba"),.68,4.6)
	bounce.light_cull_mask=32
	bounce.omni_attenuation=.66
	print("CHLOE_V2 | %.3f m | %d bones | %d move clips | %d aux skins" % [
		crown * model.scale.y * IDLE_TO_BIND,
		rig.get_bone_count(),
		anim.get_animation_list().size(),
		actor.skins.size()
	])

func set_fade(a: float):
	# Transparent skinned meshes lose depth ordering across the fringe, face and sleeves.
	var clipped:=a>.67
	if clipped!=(coat_alpha>.67):model.visible=not clipped
	coat_alpha=a

func place(at: Vector3, yaw := PI):
	action = ""
	path.clear()
	velocity = Vector3.ZERO
	global_position = at
	model.rotation.y = yaw
	model.position = Vector3.ZERO
	air_time = 0.0
	jump_buffer = 0.0
	coyote = 0.0
	jump_phase = 0
	land_age = 10.0
	launch_speed = 0.0
	short_jump = false
	turning = 0.0
	crouch = false
	on_stairs = false
	frog_green.hide()
	frog_black.hide()
	grounded = false
	green_launch = false
	climbing = false
	had_jump = false
	watch_ready = false
	watch_ring = Vector2.ZERO
	watch_rope = Vector2.ZERO
	watch_ring_vel = Vector2.ZERO
	watch_rope_vel = Vector2.ZERO
	actor.previous_speed = 0.0
	actor.bank = 0.0
	actor.lean = 0.0
	actor.lead = 0.0
	actor.omega_y = 0.0
	actor.locomotion(hands, 0.0, 1.0 / 60.0, 0.0, 0.0, 0, 0.0, 0.0, 10.0)
	_update_watch(1.0 / 60.0)

func _face(v: Vector3, dt: float):
	_turn_facing(v, dt)

func _turn_facing(v: Vector3, dt: float) -> Vector2:
	var facing := model.rotation.y
	var has_aim := v.x * v.x + v.z * v.z > 0.0004
	var aim := atan2(v.x, v.z) if has_aim else facing
	var diff := angle_difference(facing, aim)
	var reverse_turn := smoothstep(1.15, 2.8, absf(diff))
	var limit := 10.0 + 6.0 * reverse_turn
	if turning * diff < 0.0:
		turning = 0.0
	turning = lerpf(turning, clampf(diff * 15.0, -limit, limit), 1.0 - exp(-dt * (22.0 + 18.0 * reverse_turn)))
	var spin := clampf(turning * dt, -absf(diff), absf(diff))
	model.rotation.y = facing + spin
	frog_black.rotation.y = model.rotation.y + PI
	frog_green.rotation.y = model.rotation.y + PI
	return Vector2(spin / maxf(dt, 0.0001), diff)

func _update_watch(dt: float):
	if not watch or not watch.visible:
		watch_ready = false
		return
	var sk := actor.active_rig()
	var allow_overlay := action == "" and jump_phase == 0
	var pinch_r: Vector3
	if allow_overlay:
		if not actor.driving:
			actor.sample_at(actor.player.current_animation_position)
		pinch_r = hands.overlay_on(sk, "Chime_Sway_5Way", 0.0, ".R", 1.0)
	else:
		pinch_r = sk.to_global(hands.key_pinch_local_on(sk))
	watch.global_position = pinch_r
	var yaw_now := model.rotation.y
	if not watch_ready:
		watch_last_pos = pinch_r
		watch_prev_yaw = yaw_now
		watch_ring = Vector2.ZERO
		watch_rope = Vector2.ZERO
		watch_ring_vel = Vector2.ZERO
		watch_rope_vel = Vector2.ZERO
		watch_ready = true
	var hand_vel := (pinch_r - watch_last_pos) / maxf(0.001, dt)
	var push := Vector2(hand_vel.z, -hand_vel.x).limit_length(2.0) * 0.088
	push.x += clampf(angle_difference(watch_prev_yaw, yaw_now) * 3.1, -0.32, 0.32)
	watch_ring_vel += (push * 43.0 - watch_ring * 49.0 - watch_ring_vel * 4.3 + (watch_rope - watch_ring) * 9.0) * dt
	watch_rope_vel += ((watch_ring - watch_rope) * 72.0 - watch_rope_vel * 3.1) * dt
	watch_ring = (watch_ring + watch_ring_vel * dt).limit_length(0.61)
	watch_rope = (watch_rope + watch_rope_vel * dt).limit_length(0.82)
	watch.global_rotation = Vector3(watch_rope.x, yaw_now, watch_rope.y)
	watch_last_pos = pinch_r
	watch_prev_yaw = yaw_now

func request_jump():
	jump_buffer = 0.15

func leap_forward(dir: Vector3):
	if not grounded or not action.is_empty():
		return
	crouch = false
	var aim := Vector3(dir.x, 0, dir.z).normalized()
	velocity = aim * FROG_SPEED + Vector3.UP * FROG_VY
	launch_speed = FROG_SPEED
	green_launch = true
	frog_green.show()
	grounded = false
	had_jump = true
	jump_phase = 2
	short_jump = false
	coyote = 0.0
	air_time = 0.02
	sound.emit("leap")

func start_path(id: String, segments: Array):
	action = id
	climb_input=1.
	climb_from=global_position
	path = segments.duplicate()
	leg = 0
	leg_time = 0.0
	start = global_position
	climbing = false
	crouch = false
	jump_phase = 0
	velocity = Vector3.ZERO
	frog_green.hide()
	frog_black.show()
	sound.emit("leap")

static func point_on_arc(from: Vector3, to: Vector3, rise: float, u: float) -> Vector3:
	return from.lerp(to, u) + Vector3.UP * (4.0 * rise * u * (1.0 - u))

func break_grip(hit: String):
	last_obstacle = hit
	var prior := action
	place(global_position, model.rotation.y)
	lost_grip.emit(prior)

func release_vine():
	action=""
	path.clear()
	climbing=false
	frog_black.hide()
	grounded=false
	velocity=Vector3.ZERO
	jump_buffer=0.
	coyote=0.

func _drive_path(dt: float):
	if is_zero_approx(climb_input):
		actor.choose(Hero.CROUCH)
		actor.advance(dt)
		return
	if climb_input<0 and leg_time<=.0001:
		if leg==0:
			release_vine()
			return
		leg-=1
		leg_time=float(path[leg][1])
		start=path[leg-1][0] if leg>0 else climb_from
	var data: Array = path[leg]
	var dest: Vector3 = data[0]
	var seg_dur := maxf(0.05, float(data[1]))
	var u := clampf((leg_time + dt*climb_input) / seg_dur,0.,1.)
	var height: float = data[2]
	var next := point_on_arc(start, dest, height, u)
	var motion := next - global_position
	var turn_info := _turn_facing(dest - start, dt)
	climbing = true
	if climbing:
		actor.choose(Hero.LOW_WALK)
	else:
		var arc_vy := ((dest.y - start.y) + 4.0 * height * (1.0 - 2.0 * u)) / seg_dur
		var seg_v := Vector2(dest.x - start.x, dest.z - start.z).length() / seg_dur
		actor.locomotion(hands, seg_v, dt, turn_info.x, turn_info.y, 2, leg_time, arc_vy, 10.0)
	var contact := move_and_collide(motion, false, 0.002)
	if contact:
		var normal := contact.get_normal()
		# A frog can brush the landing on the final portion of its leap.
		if normal.y > 0.63 and motion.y <= 0.012:
			move_and_collide(contact.get_remainder().slide(normal), false, 0.002)
		elif motion.length() > 0.001:
			var obstacle: String = contact.get_collider().name
			print("FROG_CONTACT ", action, " ", leg, " ", global_position, " ", obstacle)
			release_vine()
			return
	if climbing:
		actor.advance(dt)
	_update_watch(dt)
	leg_time = u*seg_dur
	if u >= 1.0:
		if global_position.distance_to(dest) > 0.16:
			release_vine()
			return
		leg += 1
		start = global_position
		leg_time = 0.0
		if leg >= path.size():
			var prior := action
			action = ""
			path.clear()
			climbing = false
			frog_green.hide()
			frog_black.hide()
			land_age = 0.0
			jump_phase = 0
			grounded = false
			velocity = Vector3.ZERO
			sound.emit("land")
			arrived.emit(prior)

func _step_small_lip(horizontal: Vector3):
	# Test head, front and floor before stepping over a short seam, never pass through a wall.
	if not grounded or jump_phase != 0 or horizontal.length_squared() < 0.000001:
		return
	var obstacle := KinematicCollision3D.new()
	if not test_move(global_transform, horizontal, obstacle, 0.003):
		return
	if obstacle.get_normal().y > 0.59:
		return
	var rise := Vector3.UP * 0.184
	if test_move(global_transform, rise):
		return
	var above := global_transform.translated(rise)
	var advance := horizontal.normalized() * maxf(horizontal.length(), 0.065)
	if test_move(above, advance):
		return
	var down := KinematicCollision3D.new()
	if test_move(above.translated(advance), -rise - Vector3.UP * 0.035, down, 0.002) and down.get_normal().y > 0.6:
		var amount := rise.y + down.get_travel().y
		if amount > 0.009:
			move_and_collide(Vector3.UP * (amount + 0.004), false, 0.002)

func drive(dt: float, direction: Vector3, speed: float, want_crouch := false):
	if action != "":
		_drive_path(dt)
		return
	crouch = want_crouch and grounded and jump_phase == 0
	var prev := global_position
	var pace := CROUCH_SPEED if crouch else speed
	if on_stairs and grounded and not crouch and speed <= RUN + 0.05:
		pace = minf(pace, 2.08 if speed > WALK + 0.2 else 1.28)
	var target := direction * pace
	var hor := Vector3(velocity.x, 0.0, velocity.z)
	if green_launch:
		if direction.length_squared()>.001:
			hor=hor.move_toward(direction*maxf(FROG_SPEED,pace),dt*10.)
		velocity.x=hor.x
		velocity.z=hor.z
	else:
		if not grounded or jump_phase == 2:
			if direction.length_squared() > 0.001:
				hor = hor.move_toward(direction * maxf(pace, launch_speed * 0.86), dt * 7.2)
			else:
				hor = hor.move_toward(Vector3.ZERO, dt * 1.1)
		else:
			var cur_dir := hor.normalized() if hor.length_squared() > 0.0001 else Vector3.ZERO
			var reverse := clampf(-cur_dir.dot(direction), 0.0, 1.0)
			var braking := target.length() < hor.length() - 0.04
			var accel := (26.5 if braking else (16.5 + 11.5 * reverse))
			hor = hor.move_toward(target, dt * accel)
		velocity.x = hor.x
		velocity.z = hor.z

	land_age += dt
	if grounded and jump_phase == 0:
		coyote = 0.11
		air_time = 0.0
	else:
		air_time += dt
		coyote = maxf(0.0, coyote - dt)

	var launch := jump_buffer > 0.0 and coyote > 0.0 and jump_phase == 0
	if launch:
		crouch = false
		coyote = 0.0
		grounded = false
		jump_phase = 2
		air_time = 0.0
		launch_speed = hor.length()
		short_jump = false
		velocity.y = JUMP_SPEED
		jump_buffer = 0.0
		had_jump = true
		sound.emit("leap")
	else:
		if green_launch or (grounded and jump_phase == 0):
			velocity.y -= GRAVITY * dt
		else:
			var grav := GRAVITY_UP * (1.5 if velocity.y < 0.0 else 1.0)
			if jump_phase == 2 and absf(velocity.y) < 0.9:
				grav *= 0.68
			velocity.y -= grav * dt
	jump_buffer = maxf(0.0, jump_buffer - dt)

	var planar := Vector3(velocity.x, 0.0, velocity.z)
	_step_small_lip(planar * dt)
	move_and_slide()
	travel += global_position.distance_to(prev)

	var on_floor_now := is_on_floor()
	if jump_phase == 0 and not on_floor_now and coyote <= 0.0 and velocity.y < -1.25:
		jump_phase = 2
		air_time = 0.22
		launch_speed = planar.length()
	if on_floor_now and (not grounded or (jump_phase == 2 and velocity.y <= 0.05)):
		if had_jump or jump_phase == 2 or air_time > 0.20:
			sound.emit("land")
			land_age = 0.0
		jump_phase = 0
		air_time = 0.0
		had_jump = false
		green_launch = false
		frog_green.hide()
	grounded = on_floor_now

	var real_vel := get_real_velocity()
	var v := Vector2(real_vel.x, real_vel.z).length()
	var floor_n := get_floor_normal() if grounded else Vector3.UP
	var steep_slope := grounded and (floor_n.y < 0.915 or (v > 0.14 and absf(real_vel.y) > maxf(0.55, v * 0.42)))
	on_stairs = steep_slope

	var aim_vec := direction if direction.length_squared() > 0.0004 else planar
	var turn_info := _turn_facing(aim_vec, dt)
	model.position = Vector3.ZERO

	if crouch and jump_phase == 0:
		actor.choose(Hero.LOW_WALK if v > 0.045 else Hero.CROUCH)
		actor.advance(dt)
	elif steep_slope and jump_phase == 0 and land_age >= 0.19 and v > 0.06 and v < 2.55:
		actor.choose(Hero.UPSTAIRS if real_vel.y >= -0.02 else Hero.DOWNSTAIRS)
		actor.advance(dt)
	else:
		actor.locomotion(hands, v, dt, turn_info.x, turn_info.y, jump_phase, air_time, velocity.y, land_age)
		if steep_slope and jump_phase == 0 and land_age >= 0.19 and v <= 0.06:
			var uphill_dir := Vector3(-floor_n.x, 0.0, -floor_n.z)
			if uphill_dir.length_squared() > 0.0004:
				hands.overlay_stair_idle_legs(actor.active_rig(), model.basis.z.dot(uphill_dir.normalized()) >= 0.0, 0.36)

	_update_watch(dt)

	if v > 0.35 and grounded:
		step_meter += v * dt
		var threshold := 0.52 if crouch else (0.74 if v < 2.35 else 1.14)
		if step_meter >= threshold:
			foot = not foot
			step_meter = 0.0
			var wood := (global_position.z < -33.0 and global_position.z > -41.35) or global_position.z < -57.0
			sound.emit(("wood" if wood else "grass") + ("1" if foot else "2"))
