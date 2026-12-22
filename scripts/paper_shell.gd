extends RigidBody3D
## A low-mass folded pellet. The impulse is released only on impact.
const BEACON := Vector3(0,1.35,-12.2)
const Trim := preload("res://scripts/folded_trim.gd")
var arena: Node
var force: float
var fire: bool
var lifetime := 2.8
var _spent := false
var _burst: Callable
var _plume: MeshInstance3D

func launch(world: Node, origin: Vector3, direction: Vector3, dna: Dictionary, incendiary: bool, burst: Callable) -> void:
	arena = world
	_burst = burst
	fire = incendiary
	force = float(dna.cannon_impulse)*.25
	var tiny: bool = dna.buff_multiplier<1.
	var r := .038 if tiny else .083*sqrt(dna.buff_multiplier)
	if tiny:
		force *= .43
		lifetime = .65
	position = origin
	mass = .036 if tiny else .14
	gravity_scale = 1.0 if tiny else .21
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.
	linear_velocity = direction.normalized() * (2.6 if tiny else 6.1+1.37*dna.buff_multiplier)
	angular_velocity = Vector3(4,9,4)
	collision_layer = 8
	collision_mask = 3
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	var ball := SphereShape3D.new()
	ball.radius = r
	var shape := CollisionShape3D.new()
	shape.shape = ball
	add_child(shape)
	var paper := MeshInstance3D.new()
	var core := SphereMesh.new()
	core.radius = r
	core.height = 2.*r
	core.radial_segments = 8
	core.rings = 3
	paper.mesh = core
	var mat := StandardMaterial3D.new()
	var color := Color("ff913f") if fire else Color("69ecfb")
	mat.albedo_color = Color("fff6c7")
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 4.8
	paper.material_override = mat
	add_child(paper)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.9
	light.omni_range = 1.2
	add_child(light)
	if fire and dna.locomotion=="GLIDE":
		light.light_energy = .4
		light.omni_range = .76
		mat.albedo_color = Color("ef631e")
		mat.emission = Color("ff8324")
		mat.emission_energy_multiplier = 4.
		_flame_trail(r)
	body_entered.connect(_on_hit)

func _flame_trail(radius: float) -> void:
	# Folded tongues follow the velocity independently of the spinning pellet.
	var folds := Trim.new()
	for i in 7:
		var side := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/7.)
		var next := side.rotated(Vector3.BACK,TAU/7.)
		var tip := (Vector3.BACK*(4.15 if i%2==0 else 2.65)+side*.74)*radius
		var ridge := (Vector3.BACK*1.35+(side+next)*.35)*radius
		folds.panel([side*radius,next*radius,ridge],Color("ffb735"))
		folds.panel([side*radius,ridge,tip],Color("ff5925"))
		folds.panel([next*radius,tip,ridge],Color("ff862b"))
	_plume = MeshInstance3D.new()
	_plume.name = "BreathTrail"
	_plume.mesh = folds.finish()
	_plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var firelight := StandardMaterial3D.new()
	firelight.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	firelight.vertex_color_use_as_albedo = true
	firelight.cull_mode = BaseMaterial3D.CULL_DISABLED
	_plume.material_override = firelight
	add_child(_plume)
	_plume.global_basis = Basis.looking_at(linear_velocity,Vector3.UP)
	# Leave glowing scraps in world space so the tail follows the ballistic arc.
	var flame := CPUParticles3D.new()
	flame.local_coords = false
	flame.amount = 28
	flame.lifetime = .135
	flame.spread = 180.
	flame.initial_velocity_min = .1
	flame.initial_velocity_max = 1.25
	flame.gravity = Vector3.UP*2.4
	flame.angle_max = 180.
	flame.angular_velocity_max = 210.
	flame.scale_amount_min = .42
	flame.scale_amount_curve = Curve.new()
	flame.scale_amount_curve.add_point(Vector2(0.,1.))
	flame.scale_amount_curve.add_point(Vector2(1.,.06))
	var heat := Gradient.new()
	heat.set_color(0,Color("ffb435"))
	heat.set_color(1,Color(1.,.19,.03,0.))
	flame.color_ramp = heat
	var scrap := QuadMesh.new()
	scrap.size = Vector2(.38,.21)*radius
	var ink := StandardMaterial3D.new()
	ink.vertex_color_use_as_albedo = true
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	scrap.material = ink
	flame.mesh = scrap
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)

func _physics_process(delta: float) -> void:
	lifetime -= delta
	if _plume and linear_velocity.slide(Vector3.UP).length_squared()>.001:
		_plume.global_basis = Basis.looking_at(linear_velocity,Vector3.UP)
	if fire and global_position.distance_to(BEACON)<.57:
		arena.ignite()
		_on_hit(null)
	elif lifetime<=0.0 or global_position.y<-.4:
		queue_free()

func _on_hit(_body: Node) -> void:
	if _spent:
		return
	_spent = true
	var hit := global_position
	if fire and hit.distance_to(BEACON)<.84:
		arena.ignite()
	arena.blast(hit,force)
	if _burst.is_valid():
		_burst.call(hit,46,"blast")
	queue_free()
