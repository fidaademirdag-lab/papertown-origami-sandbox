extends Node3D
const L = preload("res://scripts/landmarks.gd")
const C = preload("res://scripts/paper_craft.gd")
const V = preload("res://scripts/origami_vine.gd")
const Strong = preload("res://scripts/strong_light_source.gd")
const FX = preload("res://scripts/ch2_vfx_and_props.gd")
const SHELL = preload("res://scripts/town_shell.gd")
const Ivy=preload("res://scripts/tower_ivy.gd")
var ivy:=Ivy.new()
const CLIMB := [Vector3(4.46,10.87,-39.29),Vector3(6.52,10.92,-38.88),Vector3(7.49,11.38,-38.78),Vector3(7.60,13.44,-38.73),Vector3(7.96,14.6,-38.33),Vector3(8.52,16.36,-38.06),Vector3(9.75,16.28,-38.04)]
var town: SHELL
var vines := {}
var knots := {}
var sun: Strong
var daylight: DirectionalLight3D
var lantern: FX.SkyLanternActor
var fog: FX.BlackFogSystem
var wall: FX.WallLampShutter
var wave: FX.BellSoundwaveVFX
var notch: Node3D
var walker:CharacterBody3D
var bell_shape:TriangleMesh
var branch: V
var paper: Node3D
var low_leaf: Node3D
var spare_green: Node3D
var bell_age := -1.0
var rope_age := 0.0
var blocked_age := 0.0
var base_rope: Vector3
var lit_shot: FX.FireSwallowVFX
var ink_cleared := false
var sparks: Array[MeshInstance3D] = []
var age := 0.0
var aperture: Node3D
var door_shoot: V
var cross_vine: V
var gate_vine: V
var growth_released:=false
var growth_delay:=0.
var bent_latch:=false
# Measured in the 2F opening. The final growing end is behind the inner return of the jamb.
const BRAID:=[Vector3(-1.54,11.06,-35.93),Vector3(-1.34,11.08,-35.70),
	Vector3(-.92,11.05,-35.60),Vector3(-.53,11.16,-35.62),Vector3(-.27,11.37,-35.74),
	Vector3(-.63,11.58,-35.71),Vector3(-1.05,11.84,-35.59),Vector3(-1.36,11.72,-35.54),
	Vector3(-1.48,11.50,-35.59),Vector3(-1.22,11.36,-35.64),Vector3(-.82,11.53,-35.55),
	Vector3(-.59,11.91,-35.53),Vector3(-.26,12.07,-35.68),Vector3(-.44,12.33,-35.74),
	Vector3(-.85,12.19,-35.65),Vector3(-1.25,12.07,-35.56),Vector3(-1.40,12.35,-35.69),
	Vector3(-1.16,12.55,-35.70),Vector3(-.83,12.69,-35.65),Vector3(-.48,12.58,-35.73),Vector3(.57,12.54,-35.94)]


func build(shell: SHELL):
	town=shell
	name="PaperEcology"
	_setup_sun()
	_vines()
	add_child(ivy)
	ivy.build()
	_shaft()
	_belfry()
	_fire()
	reset()

func _setup_sun():
	sun=Strong.new()
	sun.name="MorningSunlightStrong"
	sun.light_id="MorningSunlightStrong"
	sun.light_kind=Strong.LightKind.DIRECTIONAL
	sun.occluder_collision_mask=2
	sun.light_color=Color("#ffe0ae")
	sun.light_energy=1.35
	sun.is_active=false
	daylight=DirectionalLight3D.new()
	daylight.name="Light3D"
	daylight.shadow_enabled=true
	daylight.directional_shadow_max_distance=102.0
	daylight.directional_shadow_blend_splits=true
	daylight.shadow_bias=.032
	daylight.shadow_normal_bias=.58
	daylight.light_angular_distance=.56
	daylight.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.add_child(daylight)
	add_child(sun)
	sun.look_at(-L.SUN,Vector3.UP)

func plant(id: String, points: Array, green:=false, width:=0., radius:=.085, stem_base:=.28) -> V:
	var vine := V.new()
	vine.name=id
	vine.vine_id=id
	vine.position=points[0]
	vine.paper_style=V.PaperStyle.GREEN_VINE if green else V.PaperStyle.BLACK_VINE
	vine.immune_to_light=green
	vine.enable_bridge_collision=width>0
	vine.bridge_width=width
	vine.stem_radius=radius
	vine.leaf_scale=1.29 if green else (1.0 if width>0 else 1.16)
	vine.leaf_spacing=.235 if width>0 else .31
	vine.grow_speed=1.30
	vine.retract_speed=1.98
	vine.min_length=stem_base
	vine.light_lookahead=.065
	if width>0:
		vine.rest_tip_curl=0.0
		vine.curl_zone_min=.065
		vine.curl_zone_max=.73
	else:
		vine.curl_zone_max=.89
	var path:=Path3D.new()
	path.name="Spine"
	path.curve=Curve3D.new()
	path.curve.bake_interval=.05
	for pos: Vector3 in points:
		path.curve.add_point(pos-vine.position)
	vine.max_length=path.curve.get_baked_length()
	vine.initial_length=vine.max_length
	vine.add_child(path)
	add_child(vine)
	vines[id]=vine
	return vine

func ratio(id: String) -> float:
	return vines[id].get_growth_ratio()

func _vines():
	gate_vine=plant("Vine_Flight1",BRAID,false,0,.139,.13)
	gate_vine.stable_tip=true
	gate_vine.retract_speed=2.48
	town.build_braid(BRAID)
	# A younger tip trails down the lip of the south stair, outside the load-bearing braid.
	var scout:=plant("Vine_SouthTip",[Vector3(-1.36,11.06,-35.64),Vector3(-1.43,10.96,-34.56),Vector3(-.15,10.96,-34.32),Vector3(.65,10.57,-34.35),Vector3(1.40,10.09,-34.37),Vector3(2.05,9.63,-34.34),Vector3(2.61,9.17,-34.44),Vector3(3.28,8.73,-34.55),Vector3(3.66,8.28,-34.74)],false,0,.066)
	scout.stable_tip=true
	var bridge:=plant("Vine_CrossAlley",[Vector3(4.36,10.74,-39.3),Vector3(5.12,10.80,-39.17),Vector3(6.28,10.72,-38.94),Vector3(7.24,10.63,-38.73),Vector3(7.98,10.58,-38.60)],false,.88,.118)
	bridge.retract_speed=2.38
	bridge.grow_speed=1.48
	cross_vine=bridge
	# The folded side leaves and their supporting span follow the growing tip.
	bridge._bridge_body.collision_layer=9
	bridge.bridge_origin_distance=.03
	bridge.bridge_vertical_offset=.006
	door_shoot=plant("Vine_ThroughLatch",[Vector3(7.98,10.58,-38.60),Vector3(8.40,10.88,-38.53),Vector3(8.96,10.77,-38.11),Vector3(9.02,10.78,-36.08),Vector3(9.14,11.55,-35.70),Vector3(9.23,11.40,-35.35),Vector3(9.28,10.09,-34.96),Vector3(9.47,9.67,-34.76),Vector3(10.40,9.37,-34.70),Vector3(10.53,8.84,-34.69)],false,0,.054,.085)
	door_shoot.stable_tip=true
	door_shoot.grow_speed=2.9
	door_shoot.retract_speed=3.9
	plant("Vine_TowerCreep",[Vector3(3.91,7.61,-35.39),Vector3(3.91,8.18,-35.34),Vector3(3.6,9.8,-35.26),Vector3(3.94,10.66,-35.25),Vector3(3.59,11.75,-35.26),Vector3(3.81,12.71,-35.28),Vector3(3.44,13.29,-35.31)],false,0,.081)
	plant("Vine_UnderPorchEave",[Vector3(11.19,9.77,-34.11),Vector3(11.91,9.87,-34.06),Vector3(12.54,9.75,-34.01),Vector3(13.34,9.87,-34.05)],false,0,.062)
	var sprout=plant("Vine_CottageGreen",[L.POT+Vector3.UP*.41,Vector3(14.06,8.30,-34.96),Vector3(13.90,8.58,-34.88),L.GREEN,Vector3(13.33,9.14,-34.82)],true,0,.041)
	sprout.leaf_scale=.81
	spare_green=C.group(self,"FreshLeaf",L.GREEN)
	_make_leaf(spare_green,Color("#8adc60"))
	spare_green.rotation.z=-.35
	spare_green.scale=Vector3.ONE*.77
	plant("Vine_LowLeaf",[Vector3(-1.54,7.61,-36.17),Vector3(-1.46,8.31,-36.34),Vector3(-1.30,8.72,-36.43),L.LEAF],false,0,.049)
	low_leaf=C.group(self,"MatureBlackLeaf",L.LEAF)
	_make_leaf(low_leaf,Color("#5b377e"))
	low_leaf.hide()
	var twig: Array=CLIMB.slice(1)
	for i in twig.size(): twig[i]-=Vector3.UP*.1
	branch=plant("Vine_ChimneyBranch",twig,false,0,.065)
	branch.grow_speed=2.1
	for stem in [cross_vine,branch,door_shoot]:
		stem.initial_length=stem.min_length
		stem.growth_unlocked=false
		stem.hide()

func _cascade(dt:float):
	if ink_cleared and not growth_released:
		growth_delay+=dt
		growth_released=growth_delay>=.69
	for id in ["Vine_Flight1","Vine_SouthTip","Vine_TowerCreep","Vine_LowLeaf","Vine_UnderPorchEave"]:
		vines[id].mist_protected=not growth_released
	cross_vine.growth_unlocked=growth_released
	cross_vine.visible=growth_released
	cross_vine._bridge_body.collision_layer=9 if growth_released else 0
	# A branch cannot outlive its point of attachment. Lost spans do not leave floating branches.
	for stem:V in [branch,door_shoot]:
		var has_node:=growth_released and cross_vine.current_length>=(2.23 if stem==branch else cross_vine.max_length-.05)
		stem.visible=has_node
		stem.growth_unlocked=has_node and not (stem==door_shoot and bent_latch)
		if not has_node and stem.current_length>stem.min_length:
			stem.reset_vine(stem.min_length)
		if stem==door_shoot and bent_latch:
			stem.withdraw_to=stem.min_length
			if stem.current_length<stem.min_length+.02:stem.hide()
	if door_shoot.growth_unlocked and door_shoot.get_growth_ratio()>=.994:
		bent_latch=true
		town.open("home")
	if walker:
		var q:=walker.global_position
		# Only halt extension. A lit braid continues to recoil, even here.
		gate_vine.growth_unlocked=not (q.y>9.42 and q.y<12.87 and q.x> -1.97 and q.x<.26 and q.z> -36.29 and q.z< -35.01)
	town.sync_gate(gate_vine.current_length-gate_vine.min_length)

func restore_growth(opened:bool):
	growth_released=ink_cleared
	bent_latch=opened
	_cascade(0.)


func _make_leaf(parent: Node3D, color: Color):
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	C.Geometry.append_origami_leaf(st,Vector3.ZERO,Vector3.RIGHT,Vector3.UP,Vector3.BACK,.46,.31,1,1,0)
	C.mesh(parent,"Leaf",Vector3.ZERO,st.commit(),C.mat(color,.20))
	C.ring(parent,"Pick",Vector3.ZERO,.23,.008,C.mat(Color("#f6c565"),1.12))

func _shaft():
	fog=FX.BlackFogSystem.new()
	fog.name="BlackInkMist"
	fog.position=Vector3(L.CRADLE.x,7.6,L.CRADLE.z)
	add_child(fog)
	fog.build_tower_fog()
	fog.all_fog_cleared.connect(func(): ink_cleared=true)
	lantern=FX.SkyLanternActor.new()
	lantern.name="SkyLantern"
	lantern.end_y=23.85
	lantern.fog_system=fog
	lantern.ascend_speed=2.14
	add_child(lantern)
	aperture=C.group(self,"LanternSocket",L.CRADLE+Vector3.UP*.024)
	C.ring(aperture,"MatchingPaperClasp",Vector3.ZERO,.199,.021,C.mat(Color("#ffcc73"),1.28))

func lift_lantern():
	if not ink_cleared and not lantern.is_ascending:
		lantern.launch(L.CRADLE+Vector3.UP*.23)
		aperture.hide()

func _knot(id: String, pos: Vector3, radius: float, size: Vector3):
	var k:=FX.DryKnotActor.new()
	k.knot_radius=radius
	k.name="DryKnot_"+id
	k.knot_id=id
	k.blocker_size=size
	k.position=pos
	add_child(k)
	knots[id]=k

func _belfry():
	_knot("Flight2",L.F2_KNOT,.54,Vector3(.65,1.72,1.22))
	_knot("Flight3",L.F3_KNOT,.55,Vector3(1.33,1.68,.87))
	_knot("BellBack",L.CLAPPER,.248,Vector3.ZERO)
	base_rope=town.rope.position
	wave=FX.BellSoundwaveVFX.new()
	add_child(wave)
	notch=C.group(self,"YokeMoonTrack",L.YOKE+Vector3(.58,.015,.17))
	var silvery:=C.mat(Color("#9bdfff"),1.35)
	C.arc(notch,Vector3.ZERO,Vector3(.144,0,0),.026,silvery,PI*.42,PI*1.58,22)

func _fire():
	wall=FX.WallLampShutter.new()
	wall.name="Tower2FWallLamp"
	bell_shape=town.bell.mesh.generate_triangle_mesh()
	wall.position=L.LAMP
	wall.rotation.y=PI*.5
	add_child(wall)
	wall.aim_at_world(Vector3(-.68,11.95,-35.69))
	paper=C.group(self,"FireSwallowBlueprint",L.DRAWING+Vector3.UP*.06)
	paper.rotation.x=-.18
	C.box(paper,"Drawing",Vector3.ZERO,Vector3(.55,.017,.36),C.cardstock(Color("#f5e5b6")))
	var bird:=preload("res://scripts/luminous_paper.gd").swallow(.29)
	bird.position=Vector3.UP*.062
	bird.rotation.y=.43
	paper.add_child(bird)
	C.lamp(paper,"Glow",Vector3.UP*.27,Color("#ffc763"),.85,2.3)
	C.box(self,"ChimneyStep",L.CINDER-Vector3.UP*.066,Vector3(1.57,.128,.89),C.cardstock(Color("#c9a982")),3)
	var puff:=C.mat(Color(.9,.81,.65,.44),.35)
	for i in 7:
		var sm:=SphereMesh.new()
		sm.radius=.135
		sm.height=.174
		sm.radial_segments=6
		sm.rings=3
		var m:=C.mesh(self,"Smoke",L.FLUE,sm,puff)
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sparks.append(m)

func reset():
	bell_age=-1.
	blocked_age=0.
	rope_age=0.
	ink_cleared=false
	growth_released=false
	growth_delay=0.
	bent_latch=false
	door_shoot.withdraw_to=-1.
	town.rope.position=base_rope
	town.bell.rotation.x=0
	town.clapper.rotation.x=0
	sun.is_active=false
	wall.set_open(false)
	ivy.reload()
	notch.hide()
	paper.show()
	low_leaf.hide()
	spare_green.hide()
	aperture.show()
	lantern.is_ascending=false
	lantern.light_source.is_active=false
	lantern.hide()
	fog.reset_fog()
	for knot in knots.values():
		knot.restore()
	for vine in vines.values():
		vine.reset_vine(vine.initial_length)
	_cascade(0.)
	if is_instance_valid(lit_shot):
		lit_shot.queue_free()
		lit_shot=null
	for r in wave._rings:
		r.node.queue_free()
	wave._rings.clear()

func restore_shaft():
	ink_cleared=true
	aperture.hide()
	fog.restore_clear()

func restore_burned(id: String):
	var knot: FX.DryKnotActor=knots[id]
	knot.is_burned=true
	knot.visible=false
	if knot._blocker:
		knot._blocker.collision_layer=0

func tug():
	rope_age=.54
	notch.show()
	if not knots.BellBack.is_burned:
		blocked_age=.65
		knots.BellBack._spawn_ash_burst()
		return false
	sun.is_active=true
	bell_age=0.
	wave.emit_chime(L.YOKE-Vector3.UP*.83)
	return true

func _physics_process(dt: float):
	if not town:return
	_cascade(dt)
	ivy.update(dt,not growth_released,sun.is_active)
	if rope_age>0.0:
		rope_age=maxf(0,rope_age-dt)
		town.rope.position=base_rope-Vector3.UP*.2*sin(PI*rope_age/.54)
	if blocked_age>0.0:
		blocked_age=maxf(0,blocked_age-dt)
		town.clapper.rotation.x=sin(blocked_age*43.)*.03*blocked_age
	if bell_age>=0.:
		bell_age+=dt
		var magnitude:=exp(-bell_age*.31)
		town.bell.rotation.x=sin(bell_age*4.51)*.55*magnitude
		town.clapper.rotation.x=sin(bell_age*5.75)*-.76*magnitude
		if bell_age>=1.44 and bell_age-dt<1.44:
			wave.emit_chime(L.YOKE-Vector3.UP*1.05)
		if bell_age>14:
			bell_age=-1.
			town.clapper.rotation.x=0.
			town.bell.rotation.x=0.

func _process(dt: float):
	age+=dt
	for i in sparks.size():
		var t:=fmod(age*.46+i/7.,1.)
		sparks[i].position=L.FLUE+Vector3(.77*t+t*.19*sin(t*9.+age),t*2.08,.135*cos(i*3.+age))
		sparks[i].scale=Vector3.ONE*(.66+sin(PI*t)*.83)*smoothstep(0.,.08,1.-t)

func chimney_path(returning: bool) -> Array:
	var way:=CLIMB.slice(1)
	if returning:way.reverse()
	var legs: Array=[]
	for i in range(1,way.size()):
		var v: Vector3=way[i]
		legs.append([v,maxf(.31,v.distance_to(way[i-1])*.49),0.])
	return legs

