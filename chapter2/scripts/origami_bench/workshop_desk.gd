extends Node3D
## The table, task lighting, brass registration marks and folded valley are all world geometry.
const MAT_TOP := 0.004
const SKY := preload("res://shaders/origami_bench/desk_sky.gdshader")
const WALNUT := preload("res://shaders/origami_bench/walnut.gdshader")
const LINEN := preload("res://shaders/origami_bench/linen.gdshader")
var _pal: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _motes: Array[MeshInstance3D] = []

func _ready() -> void:
	_rng.seed = 71103
	_lighting()
	_block(Vector3(0,-.046,.44), Vector3(3.88,.092,2.274), _procedural(WALNUT))
	_block(Vector3(0,-.055,-.699), Vector3(3.88,.035,.005), _color("d7d1c7"))
	_block(Vector3(0,.0008,.10),Vector3(1.247,.0025,1.127),_color("cbc4ba"))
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
	env.ambient_light_color = Color("dcd8eb")
	env.ambient_light_energy = .42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .84
	env.tonemap_white = 5.8
	env.glow_enabled = true
	env.glow_intensity = .38
	env.glow_strength = .82
	env.glow_bloom = .02
	env.glow_hdr_threshold = 1.24
	env.ssao_enabled = true
	env.ssao_radius = .072
	env.ssao_intensity = 2.45
	env.ssao_power = 1.7
	env.ssao_detail = .72
	env.ssao_horizon = .04
	env.ssao_light_affect = .62
	env.ssao_ao_channel_affect = .5
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Cotton softbox"
	sun.light_color = Color("fff0dc")
	sun.light_energy = .66
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 4.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = .012
	sun.shadow_normal_bias = .30
	sun.light_angular_distance = 2.6
	sun.shadow_blur = 1.30
	add_child(sun)
	sun.look_at(Vector3(.88,-1.05,.46),Vector3.UP)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-.629,.289,-.257)
	lamp.name = "Brass lamp"
	lamp.light_color = Color("ffe6bc")
	lamp.light_energy = .36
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
	rim.light_color = Color("c2cff2")
	rim.light_energy = .52
	rim.omni_range = 2.42
	rim.omni_attenuation = 1.20
	add_child(rim)
	var halo := OmniLight3D.new()
	halo.position = Vector3(.58,.132,-.60)
	halo.light_energy = .06
	halo.light_color = Color("ffe6bd")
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
	m.roughness = .92
	m.metallic = 0.0
	m.normal_enabled = true
	m.normal_texture = preload("res://assets/origami_bench_tex/Valley_Cotton_Normal.png")
	m.normal_scale = 0.55
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(4.5, 4.5, 4.5)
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
	# Clean whitebox thick-paper work pad: intentionally omits cluttered centimetre ruler numerals.
	pass

func _panel(points: PackedVector3Array, m: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,points.size()-1):
		for j in [0,i,i+1]:
			st.add_vertex(points[j])
	st.generate_normals()
	return _add_mesh(st.commit(),Vector3.ZERO,m)

func _desktop_moon() -> void:
	# Subtle folded matte whitebox cotton-paper crescent resting above the rear edge (zero sparkles).
	var origin := Vector3(0.76, 0.14, -0.58)
	var plane := Basis(Vector3.RIGHT,deg_to_rad(-49.0))*Basis(Vector3.BACK,deg_to_rad(-20))
	var ivory := _color("f1ece2",.12)
	var old_gold := _color("dfd8cb",.05)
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

func _process(delta: float) -> void:
	var t := Time.get_ticks_msec()*.001
	for i in _motes.size():
		_motes[i].position.y += delta*.009*sin(.6*t+i*3.7)
		_motes[i].rotation.z += delta*.3

