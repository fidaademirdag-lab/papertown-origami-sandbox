extends Node3D
## Physical tabletop and its four reusable objectives. No dependency on a
## particular soul or sample kit: craft contact is supplied by LivingOrigami.
const Fold := preload("res://scripts/arena_papercraft.gd")
const Landmark := preload("res://scripts/arena_landmarks.gd")
const BRAZIER := Vector3(0,1.35,-12.2)
const CHIME := Vector3(-4.1,2.25,-8.7)
const SWITCH := Vector3(4.35,.03,-8.3)
const CRATE_HOME := Vector3(3.4,.28,-7.2)
const WALL := Vector3(4.1,0,-5.6)
const BLOCK_SIZE := Vector3(.63,.40,.48)
const STEP_TOP := [.42,.92,1.48]
const GROUND := 1
const TOY := 2
const CRAFT := 4

var objectives := {"lighthouse_lit":false,"chime_rung":false,"wall_breached":false,"switch_activated":false}
var blocks_displaced := 0
var ripple_count := 0
var blocks: Array[RigidBody3D] = []
var crate: RigidBody3D
var valley: Node3D

var _sound: Node
var _mat := Fold.fibre_material()
var _homes: Array[Vector3] = []
var _base := StaticBody3D.new()
var _hinge := Node3D.new()
var _pendulum := Node3D.new()
var _flame: MeshInstance3D
var _beacon: MeshInstance3D
var _coal_light: OmniLight3D
var _chime_light: OmniLight3D
var _switch_light: OmniLight3D
var _switch_cap: MeshInstance3D
var _embers: CPUParticles3D
var _bursts: Array[CPUParticles3D] = []
var _time := 0.0
var _unfold := 0.0
var _theta := .0
var _swing_speed := .0
var _clatter_wait := .0
var _clatter_voice := 0
var _contact_frames := 0

func setup(sound: Node) -> void:
	_sound = sound
	name = "Diorama"
	valley = load("res://scripts/paper_valley.gd").new()
	valley.name = "MoonlitValley"
	add_child(valley)
	_base.name = "PaperAndWalnut"
	_base.collision_layer = GROUND
	_base.collision_mask = TOY|CRAFT
	add_child(_base)
	# Crease-free contiguous landing deck, recessed stream bed and two banks.
	_floor(Vector3(0,.005,.44),3.88,2.275)
	_floor(Vector3(0,0,-1.44),13.6,1.52)
	_floor(Vector3(0,-.24,-7.4),4.6,10.4)
	for s: float in [-1.,1.]:
		_floor(Vector3(4.55*s,0,-7.4),4.5,10.4)
	_floor(Vector3(0,0,-13.7),13.6,2.2)
	_floor(Vector3(0,.02,-11.9),1.7,1.4)
	_left_bank()
	_lighthouse()
	_workyard()
	reset()

func _shape(body: PhysicsBody3D, at: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = at
	body.add_child(collider)

func _floor(top: Vector3, x: float, z: float, thick := .32) -> void:
	_shape(_base,top-Vector3.UP*thick*.5,Vector3(x,thick,z))

func _lamp(parent: Node3D, at: Vector3, hex: String, energy: float, radius: float) -> OmniLight3D:
	var node := OmniLight3D.new()
	node.position = at
	node.light_color = Color(hex)
	node.omni_range = radius
	node.light_energy = energy
	node.omni_attenuation = 1.22
	parent.add_child(node)
	return node

func _left_bank() -> void:
	var stair := Fold.new()
	for i in 3:
		var h: float = STEP_TOP[i]
		_floor(Vector3(-4.15,h,-4.2-i*2.2),3.3,2.2,h+.02)
		Landmark.terrace(stair,i,h,0.0 if i==0 else STEP_TOP[i-1])
	stair.finish(self,_mat,"ThreeCorrugatedSteps")
	var timber := Fold.new()
	Landmark.gate(timber,false)
	var arch := timber.finish(self,_mat,"EavesOfTheBells")
	arch.position = Vector3(CHIME.x,1.48,CHIME.z)
	_pendulum.name = "BellHinge"
	_pendulum.position = arch.position+Vector3.UP*1.53
	add_child(_pendulum)
	var chimes := Fold.new()
	Landmark.wind_chime(chimes)
	chimes.finish(_pendulum,_mat,"GoldenWindChime")
	_chime_light = _lamp(self,CHIME+Vector3(.13,.2,.46),"ffc467",.38,1.70)

func _lighthouse() -> void:
	var tower := Fold.new()
	Landmark.lighthouse(tower)
	var center := Vector3(0,.02,BRAZIER.z)
	tower.finish(self,_mat,"Watchtower").position = center
	var windows := Fold.new()
	Landmark.beacon(windows)
	_beacon = windows.finish(self,_mat,"LitLanternRoom")
	_beacon.position = center
	var fire := Fold.new()
	Landmark.fire(fire)
	_flame = fire.finish(self,_mat,"FoldedFlames")
	_flame.position = BRAZIER+Vector3.UP*.046
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_coal_light = _lamp(self,BRAZIER+Vector3(0,.36,-.08),"ffad49",0,4.85)
	_embers = _sparkles(BRAZIER+Vector3.UP*.22,true)

func _toy(title: String, at: Vector3, size: Vector3, kg: float, variant: int, parcel := false) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = title
	body.position = at
	body.mass = kg
	body.collision_layer = TOY
	body.collision_mask = GROUND|TOY|CRAFT
	body.continuous_cd = true
	body.contact_monitor = true
	body.max_contacts_reported = 6
	body.linear_damp = .42 if parcel else .17
	body.angular_damp = 1.1 if parcel else .24
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = .48 if parcel else .53
	body.physics_material_override.bounce = .018 if parcel else .08
	body.body_entered.connect(_thud.bind(body))
	_shape(body,Vector3.ZERO,size)
	var paper := Fold.new()
	Landmark.carton(paper,size,variant,parcel)
	paper.finish(body,_mat,"FoldedCarton")
	add_child(body)
	return body

func _workyard() -> void:
	for row in 3:
		var n := 4 if row==0 else 3
		for j in n:
			var at := WALL+Vector3((j-(n-1)*.5)*.65,.201+.401*row,0.)
			_homes.append(at)
			blocks.append(_toy("Block%02d"%blocks.size(),at,BLOCK_SIZE,.24,j+row*2))
	crate = _toy("Parcel",CRATE_HOME,Vector3.ONE*.54,.58,1,true)
	var plate := Fold.new()
	Landmark.plinth(plate)
	plate.finish(self,_mat,"BrassPlinth").position = Vector3(SWITCH.x,0,SWITCH.z)
	var cap := Fold.new()
	Landmark.switch_cap(cap)
	_switch_cap = cap.finish(self,_mat,"BrassPressureSwitch")
	_switch_cap.position = Vector3(SWITCH.x,.011,SWITCH.z)
	_switch_light = _lamp(self,SWITCH+Vector3.UP*.23,"ffc76c",.52,1.49)
	_hinge.name = "LanternHinge"
	_hinge.position = Vector3(SWITCH.x,.001,SWITCH.z-1.15)
	add_child(_hinge)
	var festive := Fold.new()
	Landmark.gate(festive,true)
	festive.finish(_hinge,_mat,"NewYearGate")
	for s: float in [-1.,1.]:
		_lamp(_hinge,Vector3(.66*s,1.16,.181),"ff9650",.91,2.16)

func _thud(_other: Node, body: RigidBody3D) -> void:
	if _clatter_wait>0. or body.linear_velocity.length_squared()+body.angular_velocity.length_squared()*.025<.095:
		return
	_clatter_wait = .057
	_clatter_voice = (_clatter_voice+1)%4
	_fx("sfx_step_wood_%02d"%(_clatter_voice+1),-11.,.90+.052*_clatter_voice)

func _fx(clip: String, gain: float, pitch := 1.) -> void:
	if is_instance_valid(_sound):
		_sound.play_fx(clip,gain,pitch)

func _restore(body: RigidBody3D, at: Vector3) -> void:
	# Reset can also arrive from frame_post_draw. Send the transform before
	# the next physics sync, even when the previous collision was still active.
	body.freeze = true
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.transform = Transform3D(Basis.IDENTITY,at)
	body.force_update_transform()
	body.freeze = false
	body.sleeping = false

func reset() -> void:
	for key in objectives:
		objectives[key] = false
	_time = 0.
	_theta = 0.
	_swing_speed = 0.
	_pendulum.rotation = Vector3.ZERO
	_clatter_wait = .38
	_contact_frames = 0
	_hinge.visible = false
	_unfold = 0.
	_switch_cap.position.y = .011
	_switch_light.light_energy = .52
	_chime_light.light_energy = .38
	_embers.emitting = false
	_embers.visible = false
	_flame.visible = false
	_beacon.visible = false
	_coal_light.light_energy = 0.
	blocks_displaced = 0
	ripple_count = 0
	for i in blocks.size():
		_restore(blocks[i],_homes[i])
	_restore(crate,CRATE_HOME)
	for burst in _bursts:
		burst.queue_free()
	_bursts.clear()
	valley.reset()

func ripple(at: Vector3) -> void:
	ripple_count += 1
	valley.ripple(at)

func ignite() -> void:
	if objectives.lighthouse_lit:
		return
	objectives.lighthouse_lit = true
	_beacon.visible = true
	_flame.visible = true
	_embers.visible = true
	_embers.emitting = true
	valley.light_town()
	_sparkles(BRAZIER)
	_fx("mus_stinger_02_lantern_unveil",-6.)

func ring_chime() -> void:
	if objectives.chime_rung:
		return
	objectives.chime_rung = true
	_swing_speed = 3.6
	_chime_light.light_energy = 1.42
	_sparkles(CHIME)
	_fx("sfx_manual_unlock_water",-6.)
	_fx("sfx_paper_peek_chime",-5.,1.16)

func press_switch() -> void:
	if objectives.switch_activated:
		return
	objectives.switch_activated = true
	_hinge.visible = true
	_animate_gate(0.)
	_sparkles(SWITCH+Vector3.UP*.25)
	_fx("sfx_door_latch_open",-6.)
	_fx("mus_stinger_03_river_crossing",-8.)

func blast(at: Vector3, impulse: float) -> void:
	# Apply the pressure wave off-centre. Impact torque and all subsequent
	# contact impulses are resolved by the physics engine, including rams.
	for i in blocks.size():
		var block := blocks[i]
		var arm := block.position-at
		var distance := arm.length()
		var falloff := 1.0-smoothstep(.10,1.64,distance)
		if falloff<=0.:
			continue
		var force := (arm+Vector3(0,.49,-.18)).normalized()*falloff*impulse
		var offset := Vector3(.067 if i%2 else -.052,.074,.091)
		block.apply_impulse(force,offset)
	_sparkles(at)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(crate):
		return
	_clatter_wait = maxf(0.,_clatter_wait-delta)
	var n := 0
	for i in blocks.size():
		if blocks[i].position.distance_squared_to(_homes[i])>.45*.45:
			n += 1
	blocks_displaced = maxi(blocks_displaced,n)
	if n>=4 and not objectives.wall_breached:
		objectives.wall_breached = true
		_sparkles(WALL+Vector3.UP*.45)
	if not objectives.switch_activated:
		var gap := crate.position-SWITCH
		var contact := Vector2(gap.x,gap.z).length_squared()<=.47*.47 and gap.y>=.13 and gap.y<=.37
		_contact_frames = _contact_frames+1 if contact else 0
		if _contact_frames>=2:
			press_switch()
	if objectives.chime_rung:
		# Semi-implicit Euler, projected pendulum length 0.56 m.
		_swing_speed -= delta*(17.5*sin(_theta)+1.13*_swing_speed)
		_theta += _swing_speed*delta
		_pendulum.rotation = Vector3(_theta*.37,0,_theta)

func _animate_gate(delta: float) -> void:
	_unfold = minf(1.,_unfold+delta/.87)
	_switch_cap.position.y = lerpf(.011,-.017,smoothstep(.0,.15,_unfold))
	_switch_light.light_energy = .52+sin(_unfold*PI)*1.44
	var pop := 1.-pow(1.-_unfold,3.)+.109*sin(_unfold*TAU)*sin(_unfold*PI)
	_hinge.rotation.x = -.5*PI*(1.-pop)
	_hinge.scale = Vector3(.28+.72*smoothstep(.0,.8,_unfold),.18+.82*pop,1.)

func _process(delta: float) -> void:
	_time += delta
	if objectives.lighthouse_lit:
		var glow := sin(_time*13.37)*.08+sin(_time*7.51)*.136
		_coal_light.light_energy = 2.21+glow*1.8
		_flame.scale = Vector3(1.-glow*.39,1.+glow,1.)
		_flame.rotation.y = _time*1.53
	if objectives.chime_rung:
		_chime_light.light_energy = move_toward(_chime_light.light_energy,.58,1.79*delta)
	if objectives.switch_activated and _unfold<1.:
		_animate_gate(delta)

func _sparkles(at: Vector3, continual := false) -> CPUParticles3D:
	var puff := CPUParticles3D.new()
	puff.name = "BrazierEmbers" if continual else "PaperConfetti"
	puff.emitting = false
	puff.position = at
	puff.amount = 49 if continual else 66
	puff.lifetime = 1.34 if continual else 1.03
	puff.one_shot = not continual
	puff.explosiveness = 0. if continual else .92
	puff.randomness = .33
	puff.direction = Vector3.UP
	puff.spread = 19. if continual else 78.
	puff.initial_velocity_min = .48 if continual else 1.11
	puff.initial_velocity_max = 1.17 if continual else 3.22
	puff.gravity = Vector3(.17,.27,0) if continual else Vector3(0,-4.48,0)
	puff.angular_velocity_min = -351.
	puff.angular_velocity_max = 351.
	puff.scale_amount_min = .19
	puff.scale_amount_max = 1.1
	puff.scale_amount_curve = Curve.new()
	puff.scale_amount_curve.add_point(Vector2(0.,1.))
	puff.scale_amount_curve.add_point(Vector2(.63,.72))
	puff.scale_amount_curve.add_point(Vector2(1.,0.))
	var card := BoxMesh.new()
	card.size = Vector3(.014,.038,.007) if continual else Vector3(.024,.057,.012)
	var sparkle := StandardMaterial3D.new()
	sparkle.albedo_color = Color("ffde8c")
	sparkle.emission_enabled = true
	sparkle.emission = Color("ffad47")
	sparkle.emission_energy_multiplier = 3.4
	card.material = sparkle
	puff.mesh = card
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puff)
	if not continual:
		_bursts.append(puff)
		puff.finished.connect(_finish_burst.bind(puff))
		puff.emitting = true
	return puff

func _finish_burst(puff: CPUParticles3D) -> void:
	_bursts.erase(puff)
	puff.queue_free()

