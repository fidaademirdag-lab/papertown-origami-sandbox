extends Node3D
## The table, task lighting, brass registration marks and folded valley are all world geometry.
const MAT_TOP := 0.004
const SKY := preload("res://shaders/desk_sky.gdshader")
const WALNUT := preload("res://shaders/walnut.gdshader")
const LINEN := preload("res://shaders/linen.gdshader")
var _pal: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _motes: Array[MeshInstance3D] = []

func _ready() -> void:
	_rng.seed = 71103
	_lighting()
	_block(Vector3(0,-.046,.44), Vector3(3.88,.092,2.274), _procedural(WALNUT))
	_block(Vector3(0,-.055,-.699), Vector3(3.88,.035,.005), _color("ab723f"))
	_block(Vector3(0,.0008,.10),Vector3(1.247,.0025,1.127),_color("684327"))
	_block(Vector3(0,.002,.10),Vector3(1.24,.004,1.12),_procedural(LINEN))
	_scales()
	_desktop_moon()

func _lighting() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = _procedural(SKY)
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d0cfed")
	env.ambient_light_energy = .34
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .88
	env.tonemap_white = 5.8
	env.glow_enabled = true
	env.glow_intensity = .64
	env.glow_strength = .95
	env.glow_bloom = .035
	env.glow_hdr_threshold = 1.16
	env.ssao_enabled = true
	env.ssao_radius = .072
	env.ssao_intensity = 2.55
	env.ssao_power = 1.7
	env.ssao_detail = .72
	env.ssao_horizon = .04
	env.ssao_light_affect = .65
	env.ssao_ao_channel_affect = .5
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Cotton softbox"
	sun.light_color = Color("ffdfb5")
	sun.light_energy = .72
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 4.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = .012
	sun.shadow_normal_bias = .30
	sun.light_angular_distance = 2.4
	sun.shadow_blur = 1.25
	add_child(sun)
	sun.look_at(Vector3(.88,-1.05,.46),Vector3.UP)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-.629,.289,-.257)
	lamp.name = "Brass lamp"
	lamp.light_color = Color("ffdca2")
	lamp.light_energy = .49
	lamp.omni_attenuation = 1.28
	lamp.omni_range = 1.65
	lamp.shadow_enabled = true
	lamp.shadow_bias = .023
	lamp.shadow_normal_bias = .45
	lamp.light_size = .046
	lamp.shadow_blur = 1.55
	add_child(lamp)
	var rim := OmniLight3D.new()
	rim.name = "Lunar rim"
	rim.position = Vector3(.85,.72,-.68)
	rim.light_color = Color("8db8ff")
	rim.light_energy = .91
	rim.omni_range = 2.42
	rim.omni_attenuation = 1.20
	add_child(rim)
	var halo := OmniLight3D.new()
	halo.position = Vector3(.58,.132,-.60)
	halo.light_energy = .15
	halo.light_color = Color("ffdb8c")
	halo.omni_range = .33
	add_child(halo)

func _procedural(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	return m

func _color(hex: String, glow: float = 0.0) -> StandardMaterial3D:
	var key := hex+str(glow)
	if _pal.has(key):
		return _pal[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = .88
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow>0:
		m.emission_enabled = true
		m.emission = Color(hex)
		m.emission_energy_multiplier = glow
	_pal[key] = m
	return m

func _add_mesh(mesh: Mesh, p: Vector3, m: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = m
	node.position = p
	add_child(node)
	return node

func _block(p: Vector3,s: Vector3,m: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = s
	return _add_mesh(box,p,m)

func _scales() -> void:
	# Small, inked centimetre numerals. Mat grid and stitches are analytic in the yarn shader.
	for side in [-1,1]:
		for mark in range(1,11):
			var numeral := Label3D.new()
			numeral.text = str(mark*10).pad_zeros(2)
			numeral.font_size = 38
			numeral.pixel_size = .000345
			numeral.modulate = Color("ad9368")
			numeral.outline_size = 0
			numeral.rotation_degrees = Vector3(-90,0,0)
			numeral.position = Vector3(-.6+mark*.1,MAT_TOP+.00021,.10+side*.535)
			numeral.shaded = true
			numeral.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(numeral)

func _panel(points: PackedVector3Array, m: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,points.size()-1):
		for j in [0,i,i+1]:
			st.add_vertex(points[j])
	st.generate_normals()
	return _add_mesh(st.commit(),Vector3.ZERO,m)

func _desktop_moon() -> void:
	# A paper crescent folded down its spine and suspended just above the rail.
	var origin := Vector3(0.76, 0.14, -0.58)
	var plane := Basis(Vector3.RIGHT,deg_to_rad(-49.0))*Basis(Vector3.BACK,deg_to_rad(-20))
	var ivory := _color("ffe8a6",.96)
	var old_gold := _color("deb470",.68)
	var prev := PackedVector3Array()
	for i in range(19):
		var t := i/18.0
		var outer := lerpf(1.003,TAU-1.003,t)
		var inner := lerpf(1.50,TAU-1.50,t)
		var a := Vector3(cos(outer),sin(outer),0)*.089
		var b := Vector3(.043+cos(inner)*.0754,sin(inner)*.0754,0)
		var ridge := a.lerp(b,.49)+Vector3.BACK*.014*sin(t*PI)
		var row := PackedVector3Array([origin+plane*a,origin+plane*ridge,origin+plane*b])
		if i>0:
			_panel([prev[0],prev[1],row[1],row[0]],ivory)
			_panel([prev[1],prev[2],row[2],row[1]],old_gold)
		prev=row
	for pos in [Vector3(.71,.122,-.553),Vector3(.524,.06,-.567),Vector3(.75,.073,-.555)]:
		for j in range(4):
			var spin := plane*Basis(Vector3.BACK,j*PI*.5)
			_panel([pos+spin*Vector3(-.004,0,0),pos+spin*Vector3(0,.017,0),pos+spin*Vector3(.004,0,0)],ivory)
	for j in range(34):
		var p := Vector3(_rng.randf_range(-1.42,1.42),_rng.randf_range(-.13,.125),_rng.randf_range(-.871,-.582))
		var dust := _block(p,Vector3.ONE*_rng.randf_range(.0014,.0038),_color("ffdb9a",1.62))
		dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_motes.append(dust)

func _process(delta: float) -> void:
	var t := Time.get_ticks_msec()*.001
	for i in _motes.size():
		_motes[i].position.y += delta*.009*sin(.6*t+i*3.7)
		_motes[i].rotation.z += delta*.3

