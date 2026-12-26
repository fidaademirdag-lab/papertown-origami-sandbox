extends Node3D
const Shell=preload("res://scripts/town_shell.gd")
const Plants=preload("res://scripts/ecology.gd")
const Canal=preload("res://scripts/canal.gd")
const SKY=preload("res://shaders/valley_sky.gdshader")
const WATER=preload("res://shaders/stream.gdshader")
var env:=Environment.new()
var moon:=DirectionalLight3D.new()
var fill:=DirectionalLight3D.new()
var sky_mat:=ShaderMaterial.new()
var town: Shell
var plants: Plants
var previous:=-1.
var flecks: GPUParticles3D

func build(shell: Shell, ecology: Plants, canal: Canal):
	name="FoldedSky"
	town=shell
	plants=ecology
	var world:=WorldEnvironment.new()
	world.name="ValleyAir"
	sky_mat.shader=SKY
	env.sky=Sky.new()
	env.sky.sky_material=sky_mat
	env.sky.radiance_size=Sky.RADIANCE_SIZE_128
	env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_white=4.9
	env.glow_enabled=true
	env.glow_intensity=.355
	env.glow_bloom=.045
	env.glow_hdr_threshold=1.17
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssao_enabled=true
	env.ssao_radius=.81
	env.ssao_intensity=1.48
	env.ssao_power=1.28
	env.ssao_detail=.62
	env.fog_enabled=true
	env.fog_sky_affect=.092
	env.fog_aerial_perspective=.27
	env.adjustment_enabled=true
	env.adjustment_saturation=1.08
	env.adjustment_contrast=1.024
	world.environment=env
	add_child(world)
	moon.name="Moonlight"
	moon.light_color=Color("#96afff")
	moon.shadow_enabled=true
	moon.directional_shadow_max_distance=86.
	moon.directional_shadow_blend_splits=true
	moon.shadow_normal_bias=.60
	moon.shadow_bias=.038
	moon.light_angular_distance=1.35
	moon.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)
	moon.look_at(Vector3(.51,-1.,-.77),Vector3.UP)
	fill.name="DiffuseHorizon"
	fill.light_color=Color("#91bcff")
	fill.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill.light_specular=.16
	add_child(fill)
	fill.look_at(Vector3(-.4,-.43,.78),Vector3.UP)
	var water:=ShaderMaterial.new()
	water.shader=WATER
	canal.water.material_override=water
	for n in town.meshes:
		if String(n).begins_with("Water_") or "水面" in n or "水帘" in n:
			town.meshes[n].material_override=water
	_dust()
	light(0.)

var home_mix:=0.

func paper_light(at:Vector3):
	# Fade to the first house's softer light through the doorway and the loft.
	var wall:=maxf(absf(at.x-12.80)-3.6,absf(at.z+37.90)-2.91)
	var f:=1.-smoothstep(.0,.93,maxf(wall,absf(at.y-8.68)-1.22))
	if is_equal_approx(f,home_mix):return
	home_mix=f
	env.glow_intensity=lerpf(.355,1.04,f)
	env.glow_strength=lerpf(1.,.66,f)
	env.glow_hdr_threshold=lerpf(1.17,.86,f)
	env.glow_bloom=lerpf(.045,0.,f)
	env.ssao_radius=lerpf(.81,.72,f)
	env.ssao_intensity=lerpf(1.48,2.4,f)
	env.ssao_power=lerpf(1.28,1.72,f)
	env.ssao_light_affect=.35*f

func light(fraction: float):
	if is_equal_approx(previous,fraction):return
	previous=fraction
	var f:=smoothstep(0,1,fraction)
	sky_mat.set_shader_parameter("dawn",f)
	env.ambient_light_color=Color("#7589bd").lerp(Color("#d3dbed"),f)
	env.ambient_light_energy=lerpf(.42,.49,f)
	env.tonemap_exposure=lerpf(.82,.75,f)
	env.fog_light_color=Color("#3e497e").lerp(Color("#ffdcad"),f)
	env.fog_light_energy=lerpf(.64,.87,f)
	env.fog_density=lerpf(.0075,.004,f)
	moon.light_energy=lerpf(.415,.06,f)
	moon.shadow_enabled=f<.95
	fill.light_energy=lerpf(.115,.13,f)
	plants.daylight.light_energy=1.31*maxf(.02,f)
	town.set_day(f)
	flecks.amount_ratio=lerpf(.83,.43,f)

func _dust():
	flecks=GPUParticles3D.new()
	flecks.name="PaperFlecks"
	flecks.amount=145
	flecks.lifetime=6.8
	flecks.preprocess=2.3
	flecks.visibility_aabb=AABB(Vector3(-17,-8,-17),Vector3(34,17,34))
	var props:=ParticleProcessMaterial.new()
	props.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	props.emission_box_extents=Vector3(9.2,4.2,9.2)
	props.direction=Vector3(.61,.04,.27)
	props.spread=70.
	props.initial_velocity_min=.16
	props.initial_velocity_max=.49
	props.angular_velocity_min=-68
	props.angular_velocity_max=103
	props.gravity=Vector3(-.03,-.033,-.015)
	props.scale_min=.49
	props.scale_max=1.1
	flecks.process_material=props
	var flake:=BoxMesh.new()
	flake.size=Vector3(.016,.004,.024)
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("#efcd8d")
	mat.emission_enabled=true
	mat.emission=Color("#ffce85")
	mat.emission_energy_multiplier=1.45
	flake.material=mat
	flecks.draw_pass_1=flake
	flecks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flecks)
