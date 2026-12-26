extends Node3D
const C=preload("res://scripts/paper_craft.gd")
const G=preload("res://scripts/origami_geometry.gd")
const Vine=preload("res://scripts/origami_vine.gd")
const Light=preload("res://scripts/strong_light_source.gd")
const Hero=preload("res://scripts/chloe.gd")
const Y=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
var hero: Hero
var camera=Camera3D.new()
var rng=RandomNumberGenerator.new()
var cache={}
var night=false
var elm="#966445"
var pale="#ca9970"
var pine="#357b6d"
var navy="#273044"
var sepia="#62433d"
var gold="#ffd079"
var paper="#f6e6c1"
var leaf="#69aa51"
var lit
var sea
const OrigamiGeom=preload("res://scripts/card_forms.gd")
const PAPER_SHADER=preload("res://shaders/origami_paper.gdshader")
var papers=[]
var table_air
var foot_y=-1.6
var stage_no=0
var board_at=Vector3.ZERO
var board_dist=29.
var board_pitch=.37
var board_yaw=-.35
var detail_at=Vector3.ZERO
var detail_dist=13.
var detail_name="桥头特写"
var paper_lamp
var elapsed=0.
func ink(hex,glow=0.):
	var key=str(hex)+"@"+str(glow)
	if not cache.has(key):
		cache[key]=C.mat(Color(hex),glow) if glow>0. or Color(hex).a<.999 else folded(Color(hex))
	return cache[key]
func folded(c):
	var new_paper=_make_paper_mat(c,c.darkened(.08),c.lightened(.27),c.darkened(.28),.045,.049)
	new_paper.set_shader_parameter("use_vertex_crease",false)
	return new_paper
func group(at=Vector3.ZERO,par=self):
	return C.group(par,"Fold",at)
func box(at,size,col,bits=0,par=self,bevel=0.):
	return C.box(par,"Layer",at,size,ink(col) if col is String else col,bits,bevel)
func rod(a,b,w,col,par=self,sides=6):
	return C.beam(par,"Strip",a,b,w,ink(col) if col is String else col,sides)
func hoop(at,r,t,col,par=self):
	return C.ring(par,"Binding",at,r,t,ink(col) if col is String else col)
func poly(pts,col,par=self):
	var surf=SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(1,pts.size()-1):
		for k in [0,j,j+1]:
			surf.set_uv(Vector2(pts[k].x,pts[k].y+pts[k].z))
			surf.add_vertex(pts[k])
	surf.generate_normals()
	return C.mesh(par,"Facet",Vector3.ZERO,surf.commit(),ink(col) if col is String else col)
func peak(p,h,r,col,sides=7,par=self):
	var shape=CylinderMesh.new()
	shape.top_radius=.01
	shape.bottom_radius=r
	shape.radial_segments=sides
	shape.height=h
	shape.rings=1
	return C.mesh(par,"Cut",p+Y*h*.5,shape,ink(col) if col is String else col)
func twig(p,sz,dir,par=self,clr="#71ac50"):
	var h=group(p,par)
	var a=Vector3(-.29,.56,.07)*sz
	var b=Vector3(.29,.56,.07)*sz
	var q=Vector3(.04,1.1,-.07)*sz
	var c=Vector3(0,.51,.22)*sz
	poly([Vector3.ZERO,a,c],clr,h)
	poly([c,a,q],Color(clr).lightened(.24).to_html(false),h)
	poly([Vector3.ZERO,c,b],Color(clr).darkened(.23).to_html(false),h)
	poly([q,b,c],clr,h)
	h.rotation.z=dir
	return h
func pine_tree(p,h,par=self):
	var tree=C.mesh(par,"Spruce",p,OrigamiGeom.build_origami_pine_tree(h,h*.295),mat_sage_pine)
	tree.rotation.y=rng.randf_range(-1.2,2.3)
	return tree
func bush(p,s=1.,par=self):
	var k=group(p,par)
	k.rotation.y=rng.randf_range(-.9,.9)
	for j in 5:
		twig(Vector3.ZERO,s*rng.randf_range(.33,.67),(j-2)*.55,k,["#458878","#658c56","#9db860"][j%3])
func platform(x1,x2,top,z,w,low=-5.,_tone="",_side=""):
	var x=(x1+x2)*.5
	var width=x2-x1
	var pier=width<3.2 and stage_no==1
	var lower=foot_y if low< -3. else low
	var thickness=top-lower
	var bank=group(Vector3(x,top,z))
	var center=Vector3(0,-thickness*.5,0)
	if stage_no==3 and top==0. and width>10.:
		for area in [[x1,-12.54],[-10.61,x2]]:
			platform(area[0],area[1],top,z,w)
		C.blocker(bank,"Watercourse",Vector3(0,-thickness*.5,0),Vector3(width,thickness,w),1)
		_add_paper_block(self,"DeepWater",Vector3(-11.575,foot_y+.57,-.83),Vector3(1.935,1.14,11.37),mat_riverbed,0)
		pool(Vector3(-11.575,-.29,-.83),1.97,11.37).material_override=water_paper(true)
		for xedge in [-12.61,-10.53]:
			box(Vector3(xedge,.05,1.78),Vector3(.13,.1,2.43),mat_wood_paper)
		return
	_add_paper_block(bank,"Bank",center,Vector3(width,thickness,w),mat_plinth,1)
	if pier:
		_add_paper_block(bank,"Rim",Vector3(0,-.102,0),Vector3(width+.16,.207,w+.14),mat_cream_wall,0)
		return
	# Closed construction in section. Only the walkable cap has collision.
	var back=-6.42
	var edge=z-w*.5
	var lip=.35 if low< -3. else .49
	var deep=thickness-lip
	if deep>.1:
		var setback=1.56 if stage_no==1 and low< -3. else (.22 if low< -3. else .34)
		var ext=4.78-z-w*.5-setback
		_add_paper_block(bank,"Frieze",Vector3(0,-lip-deep*.5,w*.5+ext*.5-.014),Vector3(width-.025,deep,ext+.024),mat_plinth if top<3. else mat_stone_trim,0)
		if top>2.:
			for j in range(2):
				var buttress=Vector3(width*(j-.5)*.72,-lip-deep*.5,4.8-setback)
				_add_paper_block(bank,"CornerFold",buttress,Vector3(.48,deep-.08,.34),mat_plinth,0)
				_add_paper_block(bank,"FoldCap",buttress+Y*(deep*.5-.13),Vector3(.64,.22,.48),mat_cream_wall,0)
	_add_paper_block(bank,"Back",Vector3(0,-thickness*.5-.03,(edge+back)*.5-z),Vector3(width-.013,thickness-.06,edge-back+.005),mat_plinth,0)
	if stage_no==3 and x1< -10. and x2> -1. and top==0.:
		# The mill's eddy opens directly into the bank.
		_add_paper_block(bank,"BankPath",Vector3(0,-.13,-.94),Vector3(width+.044,.261,4.15),mat_cream_wall,0)
		for pair in [[x1,-7.64],[-4.10,x2]]:
			_add_paper_block(bank,"Shore",Vector3((pair[0]+pair[1])*.5-x,-.13,2.07),Vector3(pair[1]-pair[0]+.03,.26,1.9),mat_cream_wall,0)
	else:
		_add_paper_block(bank,"PaperCap",Vector3(0,-.13,0),Vector3(width+.044,.261,w+.04),mat_cream_wall,0)
func ribbon(a,b,width,depth,col,par=self):
	var n=box((a+b)/2.,Vector3(a.distance_to(b),depth,width),col,0,par)
	n.rotation.z=atan2(b.y-a.y,b.x-a.x)
	return n
func rail(x1,x2,z,h=0.):
	var count=ceili(absf(x2-x1)/1.6)
	for j in count+1:
		var x=lerpf(x1,x2,float(j)/count)
		box(Vector3(x,h+.46,z),Vector3(.12,.97,.13),elm)
		box(Vector3(x,h+.93,z),Vector3(.19,.11,.18),pale)
	for hh in [.32,.77]:
		rod(Vector3(x1,h+hh,z),Vector3(x2,h+hh,z),.053,sepia)
var mat_plinth
var mat_cream_wall
var mat_stone_trim
var mat_terracotta
var mat_sage_pine
var mat_wood_paper
var mat_water
var mat_riverbed
var mat_lotus
func _make_paper_mat(
	col: Color,
	back_col: Color,
	crease_col: Color,
	valley_col: Color,
	grain: float = 0.048,
	bump: float = 0.048,
	backlight_col: Color = Color(0.95, 0.88, 0.68),
	backlight_str: float = 0.12
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ravine.gdshader") if night else PAPER_SHADER
	mat.set_shader_parameter("paper_color", col)
	mat.set_shader_parameter("back_paper_color", back_col)
	mat.set_shader_parameter("crease_highlight_color", crease_col)
	mat.set_shader_parameter("valley_shadow_color", valley_col)
	mat.set_shader_parameter("grain_strength", grain)
	mat.set_shader_parameter("bump_strength", bump if night else .004)
	mat.set_shader_parameter("backlight_tint", backlight_col)
	mat.set_shader_parameter("backlight_strength", backlight_str if night else .026)
	papers.append(mat)
	return mat


func _build_environment_and_camera() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	# Warm storybook dusk backdrop (soft twilight indigo + dusty apricot horizon)
	sky_mat.sky_top_color = Color(0.13, 0.16, 0.25)
	sky_mat.sky_horizon_color = Color(0.39, 0.33, 0.39)
	sky_mat.ground_bottom_color = Color(0.10, 0.11, 0.16)
	sky_mat.ground_horizon_color = Color(0.28, 0.24, 0.30)
	sky_mat.sky_curve = 0.20
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.60, 0.72)
	env.ambient_light_energy = 0.56
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.glow_enabled = true
	env.glow_intensity = 0.34
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.25
	env.ssao_enabled = true
	env.ssao_radius = 0.42
	env.ssao_intensity = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.28, 0.26, 0.34)
	env.fog_density = 0.0068
	table_air=env
	world_env.environment = env
	add_child(world_env)

	# Cool moonlight rim fill (non-strong-light ambiance — highlights paper fold planes cleanly)
	var moon := DirectionalLight3D.new()
	moon.name = "MoonlightRimFill"
	moon.light_color = Color(0.78, 0.86, 1.0)
	moon.light_energy = 0.64
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-40.0, 146.0, 0.0)
	add_child(moon)

	# Gentle warm front-left fill so dark mulberry paper folds remain readable in shadow
	var warm_fill := DirectionalLight3D.new()
	warm_fill.name = "WarmPaperFill"
	warm_fill.light_color = Color(1.0, 0.92, 0.80)
	warm_fill.light_energy = 0.30
	warm_fill.shadow_enabled = false
	warm_fill.rotation_degrees = Vector3(-26.0, -32.0, 0.0)
	add_child(warm_fill)


	moon.directional_shadow_max_distance=61.
	if night:
		moon.light_energy=.53
		moon.light_color=Color("#aebff7")
		warm_fill.light_energy=.174
		env.ambient_light_energy=.42
		env.fog_light_color=Color("#363557")
		sky_mat.ground_horizon_color=Color("#333250")
		sky_mat.sky_horizon_color=Color("#504263")
		env.glow_intensity=.52

func _add_paper_block(
	parent: Node3D,
	block_name: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	collision_layer_bits: int = 1,
	rot_deg: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = block_name
	body.position = pos
	body.rotation_degrees = rot_deg
	body.collision_layer = collision_layer_bits
	body.collision_mask = 0

	var mi := MeshInstance3D.new()
	mi.mesh = OrigamiGeom.build_faceted_paper_box(size, 0.028)
	mi.material_override = mat
	body.add_child(mi)

	if collision_layer_bits > 0:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		cs.shape = box
		body.add_child(cs)

	parent.add_child(body)
	return body


func palette():
	mat_plinth = _make_paper_mat(
		Color(0.86, 0.81, 0.72), Color(0.79, 0.73, 0.64),
		Color(0.96, 0.93, 0.86), Color(0.60, 0.54, 0.46), 0.048, 0.045
	)
	mat_cream_wall = _make_paper_mat(
		Color(0.93, 0.88, 0.80), Color(0.86, 0.80, 0.72),
		Color(0.99, 0.97, 0.92), Color(0.65, 0.59, 0.51), 0.046, 0.048
	)
	mat_stone_trim = _make_paper_mat(
		Color(0.78, 0.75, 0.69), Color(0.71, 0.67, 0.61),
		Color(0.91, 0.89, 0.84), Color(0.51, 0.48, 0.44), 0.052, 0.052
	)
	mat_terracotta = _make_paper_mat(
		Color(0.76, 0.43, 0.35), Color(0.67, 0.36, 0.29),
		Color(0.92, 0.68, 0.58), Color(0.47, 0.24, 0.19), 0.048, 0.048
	)
	mat_sage_pine = _make_paper_mat(
		Color(0.42, 0.58, 0.44), Color(0.35, 0.49, 0.37),
		Color(0.70, 0.82, 0.66), Color(0.24, 0.36, 0.26), 0.045, 0.045,
		Color(0.68, 0.84, 0.56), 0.18
	)
	mat_wood_paper = _make_paper_mat(
		Color(0.56, 0.42, 0.31), Color(0.47, 0.34, 0.25),
		Color(0.76, 0.62, 0.49), Color(0.34, 0.24, 0.18), 0.052, 0.048
	)
	mat_water = _make_paper_mat(
		Color(0.30, 0.56, 0.64), Color(0.24, 0.47, 0.55),
		Color(0.68, 0.88, 0.92), Color(0.16, 0.36, 0.43), 0.032, 0.025,
		Color(0.54, 0.82, 0.88), 0.20
	)
	mat_riverbed = _make_paper_mat(
		Color(0.20, 0.34, 0.40), Color(0.16, 0.28, 0.34),
		Color(0.32, 0.48, 0.54), Color(0.12, 0.22, 0.27), 0.04, 0.03
	)

	mat_lotus = _make_paper_mat(
		Color(0.28, 0.51, 0.30), Color(0.38, 0.61, 0.38),
		Color(0.74, 0.86, 0.62), Color(0.14, 0.29, 0.17), 0.048, 0.045,
		Color(0.58, 0.80, 0.40), 0.24
	)

func house(p,sc=1.,par=self):
	var wall_root := Node3D.new()
	wall_root.name = "ClockTowerPaperWall"
	wall_root.position = p
	wall_root.scale=Vector3.ONE*sc
	wall_root.rotation_degrees = Vector3(0.0, -10.0, 0.0)
	par.add_child(wall_root)

	_add_paper_block(wall_root, "TowerPlinth", Vector3(0.0, 0.18, 0.14), Vector3(3.65, 0.36, 1.15), mat_stone_trim, 0)
	_add_paper_block(wall_root, "TowerFacadeMain", Vector3(0.0, 1.72, 0.0), Vector3(3.15, 2.75, 0.72), mat_cream_wall, 0)
	_add_paper_block(wall_root, "ButtressLeft", Vector3(-1.35, 1.56, 0.34), Vector3(0.54, 2.42, 0.44), mat_stone_trim, 0)
	_add_paper_block(wall_root, "ButtressRight", Vector3(1.35, 1.56, 0.34), Vector3(0.54, 2.42, 0.44), mat_stone_trim, 0)
	_add_paper_block(wall_root, "MidCorniceLedge", Vector3(0.0, 1.94, 0.39), Vector3(3.30, 0.15, 0.28), mat_stone_trim, 0)
	_add_paper_block(wall_root, "WindowSill", Vector3(0.0, 2.24, 0.43), Vector3(0.88, 0.10, 0.22), mat_wood_paper, 0)
	_add_paper_block(wall_root, "WindowFrame", Vector3(0.0, 2.64, 0.37), Vector3(0.76, 0.72, 0.08), mat_wood_paper, 0)

	var roof_mi := MeshInstance3D.new()
	roof_mi.name = "TowerPaperRoof"
	roof_mi.mesh = OrigamiGeom.build_origami_gable_roof(3.55, 1.24, 0.92)
	roof_mi.material_override = mat_terracotta
	roof_mi.position = Vector3(0.0, 3.08, 0.04)
	wall_root.add_child(roof_mi)


	if night:
		box(Vector3(0,2.63,.419),Vector3(.59,.54,.027),paper_lamp,0,wall_root)
		box(Vector3(0,2.64,.447),Vector3(.049,.63,.049),mat_wood_paper,0,wall_root)
		box(Vector3(0,2.64,.447),Vector3(.69,.044,.049),mat_wood_paper,0,wall_root)
		box(Vector3(0,1.12,.39),Vector3(1.04,1.53,.09),mat_wood_paper,0,wall_root)
		box(Vector3(0,1.05,.49),Vector3(.82,1.4,.07),lit,0,wall_root)
		lamp(Vector3(0,1.47,.73),wall_root,.72)
	return wall_root
func lamp(p,par=self,sc=1.):
	var g=group(p,par)
	g.scale=Vector3.ONE*sc*1.19
	var mesh=CylinderMesh.new()
	mesh.top_radius=.155
	mesh.bottom_radius=.144
	mesh.height=.34
	mesh.radial_segments=6
	var core=C.mesh(g,"LanternCore",Vector3.ZERO,mesh,paper_lamp)
	core.cast_shadow=0
	for j in [1.,-1.]:
		var q=.37 if j>0. else .327
		var cap=box(Y*j*.193,Vector3(q,.082,q),ink("#96612b",.17),0,g,.024)
		cap.cast_shadow=0
	return g
func flying_lantern(par,sc=1.):
	var g=group(Vector3.ZERO,par)
	g.scale=Vector3.ONE*sc
	var paper_shade=ink("#ffad50",1.53)
	var skin=C.mesh(g,"SkyLantern",Vector3(0,-.32,0),G.build_origami_sky_lantern(.316,.70),paper_shade)
	skin.cast_shadow=0
	hoop(-Y*.319,.184,.029,sepia,g)
	hoop(Y*.235,.296,.014,elm,g)
	for z in [-1.,1.]:
		rod(Vector3(0,-.327,0),Vector3(0,-.314,z*.163),.011,elm,g)
	peak(-Y*.38,.16,.083,paper_lamp,6,g)
	return g
func marker(p):
	var g=group(p)
	box(Y*1.1,Vector3(.105,2.25,.105),elm,0,g)
	rod(Y*2.19-X*.23,Y*2.19+X*.92,.052,pale,g)
	lamp(Vector3(.64,1.82,0),g)
	C.lamp(g,"Candle",Vector3(.64,1.74,.08),Color("#ffb15b"),1.55 if night else .32,3.4)
	poly([Vector3(-.03,2.1,.02),Vector3(-.65,1.92,.02),Vector3(-.03,1.66,.02)],"#ed7246",g)
	return g
func stem(pts,rad,leaves=false,green=false,frac=1.):
	var n=Vine.new()
	n.position=pts[0]
	n.stem_radius=rad
	n.leaf_scale=1.28 if leaves else 0.
	n.leaf_spacing=.33
	n.immune_to_light=green
	n.stable_tip=true
	n.grow_speed=2.18
	n.retract_speed=3.45
	n.min_length=.24
	n.light_lookahead=.08
	if green:n.paper_style=1
	var line=Path3D.new()
	line.curve=Curve3D.new()
	for p in pts:line.curve.add_point(p-pts[0])
	n.initial_length=line.curve.get_baked_length()*frac
	n.max_length=line.curve.get_baked_length()
	n.add_child(line)
	add_child(n)
	return n
func water_paper(_rapid=false,_across=false):return mat_water
func pool(point:Vector3,w,d,_hex=""):
	return C.mesh(self,"FoldedRiver",point,OrigamiGeom.build_origami_water_plane(w,d,10,18),mat_water)
func shaft(a,b,r,par=self):
	var shape=CylinderMesh.new()
	shape.height=a.distance_to(b)
	shape.top_radius=r*.56
	shape.bottom_radius=r
	shape.radial_segments=14
	var lightbeam=ShaderMaterial.new()
	lightbeam.shader=BEAM_SHADER
	var m=C.mesh(par,"SunRibbon",(a+b)*.5,shape,lightbeam)
	m.basis=Basis(Quaternion(Y,b.direction_to(a)))
	m.cast_shadow=0
	return m
const BEAM_SHADER=preload("res://shaders/shaft.gdshader")
func landscape(sunset:bool,level:int):
	night=sunset
	stage_no=level
	rng.seed=1021
	palette()
	lit=ink("#ffbd62",1.92 if night else .99)
	paper_lamp=ink("#ffe09b",3.6 if night else .69)
	_build_environment_and_camera()
	var left=-14.
	var right=[14.,15.,13.7][level-1]
	var river=[[-6.,6.],[0.,0.],[-.7,4.9]][level-1]
	foot_y=[-5.53,-1.13,-1.54][level-1]
	board_at=[Vector3(.12,1.89,-.74),Vector3(.6,4.75,-1.15),Vector3(.31,1.14,-.95)][level-1]
	board_dist=[34.2,35.74,31.36][level-1]
	board_pitch=[.315,.298,.35][level-1]
	board_yaw=[-.323,-.29,-.385][level-1]
	detail_at=[Vector3(.45,3.58,0),Vector3(-1.59,5.17,0.),Vector3(-6.81,1.93,-.45)][level-1]
	detail_name=["桥头特写","洞穴特写","水车特写"][level-1]
	var width=right-left
	var plinth=group(Vector3((right+left)*.5,foot_y,-.76))
	_add_paper_block(plinth,"Tray",Vector3(0,-.21,0),Vector3(width+.94,.42,12.44),mat_wood_paper,0)
	if level!=2:
		var x=(river[0]+river[1])*.5
		var d=river[1]-river[0]
		_add_paper_block(self,"CanalBed",Vector3(x,foot_y+.207,-.79),Vector3(d+.012,.432,11.37),mat_riverbed,0)
		sea=pool(Vector3(x,foot_y+.53,-.79),d+.05,11.37)
func breathe(dt):
	elapsed+=dt

# Original chapter 1 stone piers. The narrow collision keeps the centerline of a path clear.
const STONE=preload("res://assets/table/Altar.res")
const DRAFT_STONE=preload("res://assets/table/LeafBench.res")
const BOAT=preload("res://assets/table/PaperBoat.res")
var desks=[]
var desk_sheets=[]
func stone(at,wide=false):
	var n=group(at)
	var shape=DRAFT_STONE if wide else STONE
	var mesh=C.mesh(n,"Stone",Vector3.ZERO,shape,null)
	mesh.scale=Vector3(1.06,1.63,1.06) if wide else Vector3(1.2,1.095,1.2)
	for j in shape.get_surface_count():
		var mat=shape.surface_get_material(j)
		var color={"Fold":"#887c73","Paper":"#b5ac9c","Snow":"#d3cab5","Celadon":"#91b5a9","Guide":"#f8d888"}[mat.resource_name]
		mesh.set_surface_override_material(j,ink(color,.52 if mat.resource_name=="Guide" else .0))
	var top=.767 if wide else .807
	C.blocker(n,"StoneCore",Y*(top*.5),Vector3(1.08,top,.95),1)
	# A thin sheet with one folded corner and a pair of crossed scored lines.
	var sample=group(Y*(top+.012),n)
	sample.rotation.y=.22
	var c=.332
	var p=[Vector3(-c,0,-c),Vector3(c,0,-c),Vector3(c,0,c*.44),Vector3(c*.44,0,c),Vector3(-c,0,c)]
	poly(p,ink("#fff1c8",.39),sample)
	var flap=Vector3(c*.38,.109,c*.39)
	poly([p[2],flap,p[3]],ink("#ecb45d",.25),sample)
	rod(p[0]+Y*.006,flap-Y*.1,.009,elm,sample)
	rod(p[1]+Y*.006,p[4]+Y*.006,.009,elm,sample)
	# A repeated diamond on the stone's front is visible from the ordinary play camera.
	var z=.729 if wide else .638
	var tag=group(Vector3(0,top*.6,z-.055),n)
	var pts=[Y*.177,X*.178,-Y*.179,-X*.178]
	poly(pts,ink("#ffd586",.29),tag)
	poly([pts[0],pts[1],Z*.053],ink("#fff3c6",.58),tag)
	poly([pts[1],pts[2],Z*.053],ink("#ca8257"),tag)
	C.lamp(n,"PaperGleam",Vector3(0,top+.24,.14),Color("#ffdf95"),.46,1.67)
	desks.append(at)
	desk_sheets.append(sample)
	return n

# Daylight is cast by a single sun. Cool skylight only fills faces turned away from it.
func daylight(mill:bool):
	var sun=get_node("MoonlightRimFill")
	var fill=get_node("WarmPaperFill")
	var env=table_air
	var sky=env.sky.sky_material
	sun.name="HighNoon" if mill else "WestSun"
	var travel=Vector3(-.005,-1.,.092) if mill else Vector3(.81,-1.,.41)
	sun.basis=Basis.looking_at(travel,Y)
	sun.light_color=Color("#fff3d8" if mill else "#ffdfa6")
	sun.light_energy=1.43 if mill else 1.86
	sun.light_angular_distance=.28 if mill else .88
	sun.shadow_blur=.72 if mill else 1.24
	sun.shadow_bias=.035
	sun.shadow_normal_bias=.68
	sun.shadow_opacity=1.
	sun.directional_shadow_max_distance=57. if mill else 70.
	sun.directional_shadow_blend_splits=true
	sun.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill.light_energy=.112 if mill else .077
	fill.light_color=Color("#d1e5ff")
	fill.rotation_degrees=Vector3(-26.,-33.,0.)
	env.ambient_light_color=Color("#a2bde6" if mill else "#8499cc")
	env.ambient_light_energy=.34 if mill else .30
	env.ambient_light_sky_contribution=0.
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.glow_intensity=.12 if mill else .29
	env.glow_bloom=.018
	env.glow_hdr_threshold=1.52
	env.tonemap_white=1.95 if mill else 1.4
	env.tonemap_exposure=.92 if mill else .98
	env.ssao_radius=.52
	env.ssao_intensity=1.63
	env.fog_sky_affect=.045
	env.fog_density=.0016 if mill else .0024
	env.fog_light_color=Color("#bfdbe7" if mill else "#7688ad")
	sky.sky_top_color=Color("#4f92c8" if mill else "#6088b0")
	sky.sky_horizon_color=Color("#82aacf" if mill else "#7d9bbd")
	sky.ground_horizon_color=sky.sky_horizon_color
	sky.ground_bottom_color=Color("#47769c" if mill else "#485b83")
	sky.ground_curve=.75
	for mat in papers:
		mat.set_shader_parameter("backlight_strength",.026)
		mat.set_shader_parameter("bump_strength",.004)
