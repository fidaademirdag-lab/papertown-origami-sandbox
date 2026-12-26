extends Node3D
const UP=Vector3.UP
const O=Vector3.ZERO
const V=Vector3.ONE
const TABLE=Vector3(-.65,.698,15.976)
const STONE=Vector3(-1.94,.731,1.76)
const LEAF_TREE_POS=Vector3(3.65,0.,2.25)
const LEAF_BENCH_POS=Vector3(2.22,.460,1.63)
# Front surface of 07, including the 10.8 degree lean and 7.5 mm half-thickness.
const MIRROR_CENTER=Vector3(4.02966,1.54582,12.76035)
const MIRROR_N=Vector3(-.94649,.187381,.26276)
const Furnishings=preload("res://scripts/furniture.gd")
var furniture={}
var mirror_glass:MeshInstance3D
var writing_top:Vector3
var cubby_top:Vector3
const TREE_SCALE=.815
var BRANCH_SOCKET=Vector3(-.132,1.575,.348)
var patterns={}
var moon_materials=[]
var window_moon
const ORIGAMI={
    "Pine":preload("res://assets/origami/01_Origami_Pine_Tree.glb"),
    "Clover":preload("res://assets/origami/02_Origami_FourLeaf_Clover.glb"),
    "Flower":preload("res://assets/origami/03_Origami_Glowing_Flower.glb"),
    "Selene":preload("res://assets/origami/04_Origami_Crescent_Moon.glb"),
    "Sheep":preload("res://assets/origami/07_Origami_Sheep.glb"),
    "LeafTree":preload("res://assets/origami/08B_Origami_Broadleaf_Tree_Full.glb"),
    "BigLeaf":preload("res://assets/origami/09A_Origami_Leaf_Single.glb"),
    "LilyPad":preload("res://assets/origami/10_Origami_Lotus_Leaf.glb"),
    "PaperScissors":preload("res://assets/origami/11_Origami_Scissors.glb"),
}
const GOLD=Color("ffad51")
const BLUE=Color("a4c7ff")
var meshes={}
var paper={}
var camera=Camera3D.new()
var haze_shader=ShaderMaterial.new()
var stage_cols=[]
var aureole
var env=Environment.new()
var sun=DirectionalLight3D.new()
var night=Node3D.new()
var inside=Node3D.new()
var glows=[]
var fire=[]
var flames
var fog=[]
var VPs=[]
var waters=[]
var tab
var skin
var lip
var moon
var sky_jewels:Node3D
var meadow=[]
var lambs=[]
var barrier=[]
var gate
var dock_gate
var entrance
var altar
var seedling
var leaf_tree_node
var leaf_bench_node
var leaf_bench_col
var hanging_leaves=[]
var leaf_base_rots=[]
var tree_branch
var paper_boat
const BOAT_LANE=2.22
const PAD_X=1.61
const LOTUS_LINE=.002
const RIVER_WIDTH=14.0
const PAD_COUNT=6
const PAD_SCALE=1.08
const TOWN_ANCHOR=Vector3(1.55,0.0,-14.0)
const PaperNPC=preload("res://scripts/paper_npc.gd")
var town_manifest:Dictionary={}
var town_knock_doors:Array=[]
var town_whitebox_root:Node3D
var town_colliders_root:Node3D
var town_gate_bell:Node3D
var town_gate_door_l:Node3D
var town_gate_door_r:Node3D
var town_gate_door_cols=[]
var school_door_l:Node3D
var school_door_r:Node3D
var school_door_cols=[]
var school_door_t=0.
var town_tower_bell:Node3D
var town_tower_rope:Node3D
var town_tower_door:Node3D
var town_dark_vines=[]
var town_origami_sun:Node3D
var town_npcs=[]
var npc_gatekeeper:Node3D
var npc_twin_sister:Node3D
var npc_twin_brother:Node3D
var npc_mark:Node3D
var npc_corner:Node3D
var school_corner_found=false
var school_violin_props=[]
var school_charred_vine_prop:Node3D
var town_gate_open=false
var town_gate_t=0.
var town_gate_bell_swing=0.
var town_gate_bell_phase=0.
var town_tower_bell_swing=0.
var town_tower_bell_phase=0.
var town_vines_cleared=false
var town_vines_t=0.
var town_dawn=false
var town_dawn_t=0.
var sfx_town_gate_bell:AudioStreamPlayer
var sfx_town_tower_bell:AudioStreamPlayer
# Skylight Building ("带天窗的楼") & Bell Tower dynamic nodes (loaded from town_layout_manifest.json)
var ANNEX_2F_BENCH=Vector3(12.80,14.14,-74.00)
var ANNEX_3F_BENCH=Vector3(12.20,17.34,-74.90)
var annex_1f_popup_steps=[]
var annex_1f_stair_col:StaticBody3D
var annex_1f_mist:MeshInstance3D
var annex_1f_light:OmniLight3D
var annex_2f_sound_prop:Node3D
var annex_2f_morning_chime:Node3D
var annex_2f_hatch:Node3D
var annex_2f_hatch_col:StaticBody3D
var roof_r05_journal_prop:Node3D
var tower_ground_blocker:StaticBody3D
var tower_skylight_blocker:StaticBody3D
var annex_sound_ring:MeshInstance3D
var annex_fire_swallow_fx:Node3D
var annex_fire_swallow_wings=[]
var north_forest_fog:MeshInstance3D
var annex_1f_lit=false
var annex_1f_reveal_t=0.
var annex_2f_unlocked=false
var annex_2f_hatch_t=0.
var annex_sound_ripple_t=0.
var fire_swallow_flight_t=-1.
var lily_pads=[]
var pad_dent=PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])
var lily_cols=[]
var lily_dip=[0.,0.,0.,0.,0.,0.]
var water_ripple
var held_mini_boat
var held_mini_pad
var held_scissors
var held_oar
var celadon_mat=StandardMaterial3D.new()
var town_lights=[]
var townlevel=0.
var tm=0.
var door
var day=0.
var light=0.
var plank=0.
var spread=0.
var arch=0.
var group=Node3D.new()
var clouds=[]
var bank=[]
var motes=[]
var moth=Node3D.new()
var home_lamp
var skylantern
var held_leaf
var legs=[]
var prop_light
var rng=RandomNumberGenerator.new()

func rand(a,b):return rng.randf_range(a,b)

func art_meshes(node):
    var parts=node.find_children("*","MeshInstance3D",true,false)
    if node is MeshInstance3D:parts.append(node)
    return parts

func prepare_patterns():
    for id in ORIGAMI:
        var model=ORIGAMI[id].instantiate()
        patterns[id]=model
        for part in art_meshes(model):
            for surface in part.mesh.get_surface_count():
                var material=part.mesh.surface_get_material(surface)
                if not material is StandardMaterial3D:continue
                if material.resource_name.begins_with("Glow_Stamen"):
                    material.emission_enabled=true
                    material.emission=Color("ffb955")
                    material.emission_energy_multiplier=2.34
                if id=="Selene":
                    material.emission_enabled=true
                    material.emission=Color("ffd48e")
                    var deep="Verso" in material.resource_name or "Outer" in material.resource_name
                    moon_materials.append([material,.32 if deep else 1.45])
        if id in ["Pine","Flower","Clover"]:
            for leaf in art_meshes(model):leaf.lod_bias=.63

func _exit_tree():
    for ob in patterns.values():ob.free()

func put(id,loc=O,sc=1.,owner_node=null,yaw=0.,layer=1):
    var item
    if patterns.has(id):
        item=patterns[id].duplicate(0)
    else:
        item=MeshInstance3D.new()
        item.mesh=meshes[id]
    if id=="PaperBranch":item.mesh=clean_oar(item.mesh)
    if id=="PaperBoat":item.mesh=lower_floor(item.mesh)
    item.name=id
    (self if owner_node==null else owner_node).add_child(item)
    item.position=loc
    item.rotation.y=yaw
    item.scale=sc if sc is Vector3 else V*sc
    if item is MeshInstance3D:item.layers=layer
    elif layer!=1:
        for part in art_meshes(item):part.layers=layer
    return item

func block(p,sz,rot=0.,layer=1):
    var obj=StaticBody3D.new()
    var c=CollisionShape3D.new()
    c.shape=BoxShape3D.new()
    c.shape.size=sz
    obj.add_child(c)
    obj.position=p
    obj.rotation.x=rot
    obj.collision_layer=layer
    add_child(obj)
    return c

func bulb(p,col,power,reach,parent=null,shadow=false):
    var l=OmniLight3D.new()
    l.position=p
    l.light_color=col
    l.light_energy=power
    l.omni_range=reach
    l.omni_attenuation=1.33
    l.shadow_enabled=shadow
    l.light_size=.16 if shadow else .0
    (self if parent==null else parent).add_child(l)
    return l

func setup_art():
    rng.seed=721031
    for n in [night,inside,group,moth,camera,sun]:add_child(n)
    camera.current=true
    camera.near=.031
    camera.far=240.
    celadon_mat.albedo_color=Color("6ec6ca")
    celadon_mat.roughness=.86
    celadon_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    var source=preload("res://assets/Valley.glb").instantiate()
    var colors={"Lamp":["ff982b",1.44],"Hot":["ffbe54",2.03],"Fire":["ff8e25",2.80],"Guide":["ffcd78",1.35],"Gold":["ff962d",4.25],"Silver":["adccff",1.16],"Moon":["e4f0ff",2.72],"Shell":["b3ffe0",1.19],"Star":["c4ddff",2.0]}
    for node in source.get_children():
        var mesh=node.mesh
        meshes[String(node.name)]=mesh
        for i in mesh.get_surface_count():
            var mat=mesh.surface_get_material(i)
            var key=String(mat.resource_name)
            if not paper.has(key):
                paper[key]=mat
                mat.cull_mode=BaseMaterial3D.CULL_DISABLED
                mat.roughness=.90
                mat.metallic=0.
                if key in colors:
                    mat.emission_enabled=true
                    mat.emission=Color(colors[key][0])
                    mat.emission_energy_multiplier=colors[key][1]
                    mat.albedo_color=Color(colors[key][0])*.5+Color(0,0,0,.5)
                elif key=="Mist":
                    mat.albedo_color=Color("435179")
            else:mesh.surface_set_material(i,paper[key])
    source.free()
    var we=WorldEnvironment.new()
    add_child(we)
    we.environment=env
    env.background_mode=Environment.BG_SKY
    env.sky=Sky.new()
    var skyshader=ShaderMaterial.new()
    skyshader.shader=preload("res://scripts/sky.gdshader")
    env.sky.sky_material=skyshader
    env.background_color=Color("101d38")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("859ddc")
    env.ambient_light_energy=.34
    env.tonemap_mode=Environment.TONE_MAPPER_ACES
    env.tonemap_exposure=1.05
    env.tonemap_white=4.
    env.ssao_enabled=true
    env.ssao_radius=.72
    env.ssao_intensity=2.4
    env.ssao_power=1.72
    env.glow_enabled=true
    env.glow_intensity=1.04
    env.glow_strength=.66
    env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
    env.glow_hdr_threshold=.86
    env.ssr_enabled=true
    env.ssr_max_steps=72
    env.fog_enabled=true
    env.volumetric_fog_enabled=true
    env.volumetric_fog_density=0.
    env.volumetric_fog_length=22.
    env.volumetric_fog_temporal_reprojection_enabled=false
    var roll=FogVolume.new()
    add_child(roll)
    roll.size=Vector3(64,6.4,38)
    roll.position=Vector3(0,.22,-7.0)
    haze_shader.shader=preload("res://scripts/mist.gdshader")
    roll.material=haze_shader
    env.fog_mode=Environment.FOG_MODE_DEPTH
    env.fog_light_color=Color("415785")
    env.fog_light_energy=.39
    env.fog_sky_affect=.08
    env.fog_density=.92
    sun.light_color=Color("b4ceff")
    sun.shadow_enabled=true
    sun.light_angular_distance=.71
    sun.rotation_degrees=Vector3(-52,-35,0)
    sun.directional_shadow_max_distance=115.
    sun.shadow_bias=.049
    prepare_patterns()
    setup_room()
    setup_valley()
    setup_river()
    setup_leaf_crossing()
    aureole=bulb(O,Color("ffe7b4"),.39,1.84)
    aureole.omni_attenuation=.53
    home_lamp=put("HandLamp")
    skylantern=put("SkyLamp")
    held_leaf=put("BigLeaf",O,1.)
    held_mini_boat=put("PaperBoat",O,.34)
    held_mini_pad=put("LilyPad",O,.25)
    held_scissors=put("PaperScissors",O,.82)
    held_oar=put("PaperBranch",O,.96)
    prop_light=bulb(O,GOLD,.54,6.0)
    prop_light.omni_attenuation=.61
    put("Body",O,1.,moth)
    for j in [0,2]:legs.append(put("Wing"+str(j),O,1.,moth))
    var mothlight=bulb(O,Color("ffc45b"),.32,2.5,moth)
    mothlight.omni_attenuation=.53
    for i in 22:motes.append(put("Dew",O,rand(.33,.91)))
    for obj in [moth,home_lamp,skylantern,held_leaf,held_mini_boat,held_mini_pad,held_scissors,held_oar,prop_light]:obj.hide()

func ramp(a,b,width,along_x):
    var delta=b-a
    var ang=atan2(delta.y,delta.slide(UP).length())
    var body=block((a+b)*.5,Vector3(width,.1,delta.length()),0,3).get_parent()
    body.rotation=Vector3(ang,PI*.5 if along_x else 0.,0.)
    body.position-=body.basis.y*.05

func furniture_box(id,center,size):
    var model=furniture[id]
    var shape=block(model.transform*center,size)
    var body=shape.get_parent()
    body.name="Solid_"+str(model.name)
    body.rotation.y=model.rotation.y
    return shape

func setup_room():
    for n in ["House","PaperDetails"]:put(n,O,1.,inside)
    put("Facade",O,1.,inside,0.,4)
    put("EastWall",O,1.,inside,0.,4)
    furniture=Furnishings.mount(inside)
    writing_top=furniture[5].transform*Vector3(0,.749,-.261245)
    cubby_top=furniture[4].transform*Vector3(0,.697,-.0164)
    mirror_glass=furniture[7].find_child("*Glass*silvered mirror*",true,false)
    door=put("Door",Vector3(-4.16,.083,12),1.,inside,0.,4)
    entrance=block(Vector3(-3.45,1.074,12),Vector3(1.424,2.16,.106))
    for j in [-1,1]:
        block(Vector3(j*4.72,3.,15.65),Vector3(.20,6.,7.52),0,3)
    for span in [[-4.72,-4.16],[-2.74,4.72]]:
        block(Vector3((span[0]+span[1])*.5,2.24,12),Vector3(span[1]-span[0],4.48,.20),0,3)
    block(Vector3(-3.45,3.28,12),Vector3(1.43,2.24,.20),0,3)
    block(Vector3(0,2.2,19.3),Vector3(9.5,4.4,.21),0,3)
    block(Vector3(-2.5,2.53,13.78),Vector3(4.3,.18,3.40),0,3)
    block(Vector3(-2.475,3.086,15.42),Vector3(4.28,.932,.086))
    block(Vector3(-.35,3.086,14.32),Vector3(.086,.932,2.21))
    block(Vector3(3.73,.36,12.71),Vector3(1.7,.72,1.22))
    ramp(Vector3(3.73,0,14.38),Vector3(3.73,.72,13.32),1.6,false)
    ramp(Vector3(2.88,.72,12.66),Vector3(-.35,2.62,12.66),1.12,true)
    ramp(Vector3(-3.45,0,11.10),Vector3(-3.45,.098,11.918),1.91,false)
    block(Vector3(-3.45,.047,12.013),Vector3(1.414,.094,.205))
    ramp(Vector3(-3.45,0.,12.39),Vector3(-3.45,.098,12.097),1.414,false)
    for i in 10:
        block(Vector3(2.88-(i+.5)*.323,1.19+(i+.5)*.19,13.235),Vector3(.324,1.132,.077))
    block(Vector3(2.926,.405,13.782),Vector3(.042,.842,.914))
    block(Vector3(4.511,.51,13.798),Vector3(.05,1.04,.961))
    block(Vector3(-2.424,.192,12.413),Vector3(.386,.385,.386))
    # Local metre bounds. Keep the desk chair and the headboard separate.
    furniture_box(1,Vector3(0,.499,0),Vector3(1.81,.998,.8485))
    furniture_box(2,Vector3(0,.495,0),Vector3(.844,.9901,.8641))
    furniture_box(3,Vector3(-.009765,.24875,0),Vector3(1.086,.4975,2.319))
    furniture_box(3,Vector3(-.009765,.748,-1.12),Vector3(1.133,.503,.079))
    furniture_box(4,Vector3(0,.3485,0),Vector3(.55,.697,.4828))
    furniture_box(5,Vector3(0,.3745,-.261245),Vector3(1.31,.749,.658))
    furniture_box(5,Vector3(0,.4035,.35725),Vector3(.414,.807,.466))
    furniture_box(6,Vector3(0,.5135,0),Vector3(1.086,1.027,.4148))
    furniture_box(7,Vector3(0,.823,0),Vector3(.652,1.646,.6621))
    furniture_box(8,Vector3(0,.8255,0),Vector3(1.915,1.651,.683))
    furniture_box(9,Vector3(0,.34,0),Vector3(1.257,.68,.689))
    # Fit the original Tongues as a group between the logs and the lintel.
    var firebox=Node3D.new()
    firebox.name="LivePaperFire"
    inside.add_child(firebox)
    firebox.position=furniture[8].position+Vector3(0,.218,.066)
    firebox.scale=V*.88
    for i in 7:
        fire.append(put("Tongue",Vector3((i-3)*.11,0,.062*cos(i*5.)),1.,firebox,i*.4))
    flames=bulb(Vector3(-1.15,.81,12.95),Color("ff9938"),3.25,6.2,inside,true)
    flames.omni_attenuation=.84
    for a in [[-2.74,4.34,14.76,"ffe0af",1.21,4.75],[-4.21,3.95,13.55,"c2d9ff",.58,3.1],
        [-.71,3.59,15.72,"ffc487",1.56,5.75],[2.79,2.53,13.8,"ffe6c7",1.25,4.75],
        [-2.99,1.85,13.31,"ffd199",.83,3.51],[.59,1.53,13.78,"ffd198",.68,3.78],
        [3.857,2.168,12.938,"ffdfbb",.155,1.225],[-.24,2.61,17.26,"ffe6c7",1.65,6.63],[-3.45,2.,11.41,"ffb85c",1.,3.87]]:
        bulb(Vector3(a[0],a[1],a[2]),Color(a[3]),a[4],a[5],inside)
    var mat=ShaderMaterial.new()
    mat.shader=preload("res://scripts/mirror.gdshader")
    mat.set_shader_parameter("plane",viewport_for(1))
    mirror_glass.material_override=mat

func viewport_for(mask):
    var v=SubViewport.new()
    v.size=Vector2i(1536,864)
    v.world_3d=get_viewport().world_3d
    v.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    v.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
    add_child(v)
    var c=Camera3D.new()
    v.add_child(c)
    c.cull_mask=mask
    c.current=true
    c.far=240.
    c.near=.023
    VPs.append([v,c])
    return v.get_texture()

func mirrors():
    for i in 2:
        var v=VPs[i][0]
        var c=VPs[i][1]
        var active=camera.position.z>11.7 and camera.position.x>-4.45 and (MIRROR_CENTER-camera.position).dot(-camera.basis.z)>0. if i==0 else camera.position.z<13.3
        v.render_target_update_mode=SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
        if not active:continue
        var n=MIRROR_N.normalized() if i==0 else UP
        var d=n.dot(MIRROR_CENTER) if i==0 else 0.
        c.position=camera.position-2*n*(camera.position.dot(n)-d)
        var f=(-camera.basis.z).bounce(n)
        var u=camera.basis.y.bounce(n)*(1. if i==0 else -1.)
        c.look_at(c.position+f,u)
        c.fov=camera.fov
        if i==0:c.near=maxf(.026,absf(camera.position.dot(n)-d)*.94)

func popup(obj,p,delay=0.):
    meadow.append([obj,p,obj.scale,-1.,delay])
    obj.hide()

func setup_valley():
    put("NearBank",O,1.,null,0.,2)
    put("FarBank",O,1.,null,0.,2)
    block(Vector3(0,-.51,11),Vector3(72,1.02,22))
    block(Vector3(0,-.5,-34.0),Vector3(88,1,40))
    for x in range(-4,5):
        for z in range(3):
            var p=Vector3(x*3.42,0,1.71+z*3.42)
            popup(put("Meadow",p,1.,null,0.,2),p)
    for i in 76:
        var p=Vector3(rand(-10.,10.),.0,rand(.34,10.96))
        if (p.z<2.95 and abs(p.x)<4.4) or abs(p.x)<1.05 or (p.x<-4.0 and p.z>9.2) or p.distance_to(STONE)<1.35 or p.distance_to(LEAF_TREE_POS)<1.75:continue
        popup(put("Clover" if rand(0.,1.)<.45 else "Flower",p,rand(.59,1.45),null,i*.83),p,.15)
    bulb(Vector3(-1.25,1.34,7.49),Color("ffdaab"),.63,3.82)
    for i in 12:
        var bed_pos=Vector3(-2.27+cos(i*2.4)*(.55+i*.093),0,7.72+sin(i*2.4)*.84)
        popup(put("Clover" if i%2 else "Flower",bed_pos,rand(.75,1.18),null,i*.9),bed_pos,.12)
    for i in 54:
        var front=i<39
        var x=rand(6.3,17.7)*(-1. if i%2 else 1.)
        var p=Vector3(x,0,rand(.2,16.9) if front else rand(-22.,-14.6))
        if front and i%4==0:p.x=rand(-7.2,-6.1)
        if not front and absf(p.x - 4.0) < 16.0:continue
        var obj=put("Pine",p,rand(.54,1.54),null,rand(-3.,3.))
        if front:popup(obj,p,.16)
        else:obj.reparent(night)
        if i%3==0:
            var hill=put("Hill",p,Vector3(3.1,1.38,2.77))
            if front:popup(hill,p)
            else:hill.reparent(night)
    for p in [Vector3(-1.44,0,8.5),Vector3(1.66,0,6.25),Vector3(-3.36,0,4.88)]:
        var g=put("Sheep",p,1.23,null,-.64 if p.x<0 else 2.69)
        var head=g.find_child("Origami_Sheep_Head",true,false)
        lambs.append(head)
        popup(g,p,.42)
    altar=Node3D.new()
    add_child(altar)
    altar.position=Vector3(STONE.x,0,1.65)
    put("Altar",O,1.,altar)
    popup(altar,altar.position,.13)
    seedling=block(altar.position+UP*.36,Vector3(.81,.72,.81))
    # Mount the latest Mountain-Foot Paper Town whitebox across the 14m river (no residual old lamps/altars)
    _mount_latest_paper_town()
    moon=put("Selene",Vector3(-14.5,20.5,-58.0),1.06,night)
    moon.rotation=Vector3(.02,-.58,.24)
    moon.scale=V*3.8
    window_moon=put("Selene",Vector3(-8.2,3.871,11.412),.24,inside,1.06)
    window_moon.rotation.z=.26
    sky_jewels=put("SkyJewels",O,1.,night)
    for i in 15:
        var p=Vector3(rand(-24,24),rand(7,15),rand(-36,-22))
        clouds.append([put("Cloud",p,rand(2.2,4.8)),p])
    for i in 100:
        var p=Vector3(rand(-14,14),rand(.05,1.41),rand(-15.5,10.4))
        bank.append([put("Dew",p,rand(.32,1.36)),p])

func _mvec(key:String,fallback:Vector3)->Vector3:
    if town_manifest.has(key):
        var a=town_manifest[key]
        if a is Array and a.size()>=3:
            return Vector3(float(a[0]),float(a[1]),float(a[2]))
    return fallback

func _town_is_no_collision(nm:String)->bool:
    if nm.begins_with("VIS_Steps_") or nm.begins_with("Water_") or nm.begins_with("Boat_"):return true
    if nm.begins_with("Gate_TreeBell") or nm.begins_with("Tower_GreatBell") or nm.begins_with("Tower_BellRope") or nm.begins_with("Tower_Upper_BellRope") or nm.begins_with("Tower_DarkVines"):return true
    if nm.begins_with("BellTree_") or nm.begins_with("GateTree_Crown") or nm.begins_with("Plaza_灌木") or nm.begins_with("Lamp_灯") or nm.begins_with("North_Forest_PineCrown"):return true
    if nm.begins_with("Annex_1F_PopupSteps") or nm.begins_with("Annex_2F_Chime") or nm.begins_with("Annex_2F_SoundPaperProp") or nm.begins_with("Annex_1F_EntryLantern"):return true
    if nm.begins_with("Roof_TornCalendar") or nm.begins_with("Roof_R05_FireSwallowJournal") or nm.begins_with("Roof_R06_OverturnedLamp"):return true
    if nm.begins_with("School_BookCart_Violin") or nm=="School_Window_CharredVine":return true
    if nm.begins_with("Sky_3F_SkylightFrame_") or nm.begins_with("Sky_3F_SkylightGlass_"):return true
    if nm.begins_with("SchoolEra4_"):
        for dec in ["亚麻窗帘","启事","门牌","校名","阁楼牌","纸","谱夹","粉笔","小提琴","成形纸琴","琴弓","黑板字"]:
            if dec in nm:return true
    if "_冠" in nm or "_窗_" in nm or "池水面" in nm or "中水面" in nm or "喷头" in nm:return true
    return false

func _add_town_trimesh(mi:MeshInstance3D)->StaticBody3D:
    if mi.mesh==null:return null
    var shape:=mi.mesh.create_trimesh_shape()
    if shape==null:return null
    shape.backface_collision=true
    var body:=StaticBody3D.new()
    body.name="TownCol_"+String(mi.name)
    body.collision_layer=3
    var cs:=CollisionShape3D.new()
    cs.shape=shape
    body.add_child(cs)
    town_colliders_root.add_child(body)
    body.global_transform=mi.global_transform
    return body

func _mount_latest_paper_town():
    if ResourceLoader.exists("res://assets/town_layout_manifest.json") or FileAccess.file_exists("res://assets/town_layout_manifest.json"):
        var parsed=JSON.parse_string(FileAccess.get_file_as_string("res://assets/town_layout_manifest.json"))
        if parsed is Dictionary:
            town_manifest=parsed
            ANNEX_2F_BENCH=_mvec("sky_2f_bench",ANNEX_2F_BENCH)
            ANNEX_3F_BENCH=_mvec("sky_3f_bench",ANNEX_3F_BENCH)
            if town_manifest.has("knock_doors") and town_manifest["knock_doors"] is Array:
                town_knock_doors=town_manifest["knock_doors"]
    var packed:PackedScene=load("res://assets/TownWhitebox.glb")
    if packed==null:
        push_warning("TownWhitebox.glb not found")
        return
    town_whitebox_root=packed.instantiate()
    town_whitebox_root.name="LatestMountainPaperTown"
    town_whitebox_root.position=_mvec("town_anchor",TOWN_ANCHOR)
    night.add_child(town_whitebox_root)
    town_colliders_root=Node3D.new()
    town_colliders_root.name="TownColliders"
    add_child(town_colliders_root)
    var lamp_budget:=0
    var col_count:=0
    for node in town_whitebox_root.find_children("*","MeshInstance3D",true,false):
        var mi:=node as MeshInstance3D
        if mi==null:continue
        var nm:=String(mi.name)
        if nm.begins_with("COL_"):
            var rcol=_add_town_trimesh(mi)
            if rcol!=null:
                col_count+=1
                if nm=="COL_Ramp_Annex_1F_2F":
                    annex_1f_stair_col=rcol
                    annex_1f_stair_col.collision_layer=0
                    annex_1f_stair_col.collision_mask=0
                elif nm=="COL_Tower_GroundDoorBlocker":
                    tower_ground_blocker=rcol
                elif nm=="COL_Tower_BelfryBlocker":
                    tower_skylight_blocker=rcol
            mi.visible=false
            continue
        if nm.begins_with("Water_") or nm.begins_with("Boat_"):
            mi.visible=false
            continue
        if not _town_is_no_collision(nm):
            var body_col=_add_town_trimesh(mi)
            if body_col!=null:
                col_count+=1
                if nm=="Gate_Door_L" or nm=="Gate_Door_R":
                    town_gate_door_cols.append(body_col)
                elif nm=="School_FrontDoor_L" or nm=="School_FrontDoor_R":
                    school_door_cols.append(body_col)
                elif nm=="Annex_2F_SkylightHatch":
                    annex_2f_hatch_col=body_col
        if nm=="Gate_Door_L":
            town_gate_door_l=mi
        elif nm=="Gate_Door_R":
            town_gate_door_r=mi
        elif nm=="School_FrontDoor_L":
            school_door_l=mi
        elif nm=="School_FrontDoor_R":
            school_door_r=mi
        elif nm=="Gate_TreeBell":
            town_gate_bell=mi
        elif nm=="Tower_GreatBell":
            town_tower_bell=mi
        elif nm=="Tower_BellRopeHandle" or nm=="Tower_BellRope":
            if town_tower_rope==null or nm=="Tower_BellRopeHandle":
                town_tower_rope=mi
        elif nm=="BellTower_门洞":
            town_tower_door=mi
        elif nm.begins_with("Tower_DarkVines"):
            town_dark_vines.append(mi)
        elif nm.begins_with("Annex_1F_PopupSteps"):
            mi.visible=false
            annex_1f_popup_steps.append(mi)
        elif nm=="Annex_2F_SoundPaperProp":
            annex_2f_sound_prop=mi
        elif nm=="Annex_2F_Chime_MorningSlot":
            mi.visible=false
            annex_2f_morning_chime=mi
        elif nm=="Annex_2F_SkylightHatch":
            annex_2f_hatch=mi
        elif nm=="Roof_R05_FireSwallowJournal":
            roof_r05_journal_prop=mi
        elif nm.begins_with("School_BookCart_Violin") or "成形纸琴" in nm:
            school_violin_props.append(mi)
        elif nm=="School_Window_CharredVine":
            school_charred_vine_prop=mi
        if "_窗_" in nm or nm.begins_with("Lamp_灯"):
            for s in mi.mesh.get_surface_count():
                var src_m:=mi.get_active_material(s)
                var em:StandardMaterial3D=src_m.duplicate() if src_m is StandardMaterial3D else StandardMaterial3D.new()
                em.albedo_color=Color("ffe5b4")
                em.emission_enabled=true
                em.emission=Color("ffbe68")
                em.emission_energy_multiplier=1.85 if nm.begins_with("Lamp_灯") else 1.45
                mi.set_surface_override_material(s,em)
            if nm.begins_with("Lamp_灯") and lamp_budget<12:
                lamp_budget+=1
                var lp:OmniLight3D=bulb(mi.position+Vector3(0,.25,0),GOLD,1.45,10.5,mi.get_parent())
                town_lights.append(lp)
        elif nm=="Tower_GreatBell":
            var tl:OmniLight3D=bulb(mi.position+Vector3(0,.2,0),Color("ffcf78"),3.4,18.0,mi.get_parent())
            town_lights.append(tl)
        elif nm=="Gate_TreeBell":
            var gl:OmniLight3D=bulb(mi.position+Vector3(0,-.3,0),Color("ffcf78"),1.65,9.5,mi.get_parent())
            town_lights.append(gl)
    # Smooth boarding ramp bridging far shoreline (y=0.0) & lotus Pad 5 edge up onto curved stone pier jetty (y=0.60)
    ramp(Vector3(1.55,0.0,-13.25),Vector3(1.55,0.60,-14.48),3.4,false)
    # Soft moonlit fill across the mountain-foot town silhouette so whitebox tiers read crisply from across the wide river
    var town_moon:OmniLight3D=bulb(Vector3(4.8,24.0,-52.0),Color("bccff8"),3.8,95.0,night)
    town_moon.omni_attenuation=0.68
    town_lights.append(town_moon)
    _build_town_origami_sun()
    _build_annex_puzzle_fx()
    _spawn_town_paper_npcs()
    print("TOWN_COLLIDERS ",col_count," NPCS ",town_npcs.size()," VINES ",town_dark_vines.size()," KNOCK_DOORS ",town_knock_doors.size())

func _build_annex_puzzle_fx():
    # 1. Skylight Building 1F Blank Paper Mist volume (World Iron Law 3: Unlit places revert to blank paper!)
    annex_1f_mist=MeshInstance3D.new()
    var bm:=BoxMesh.new()
    bm.size=_mvec("sky_1f_mist_size",Vector3(4.3,2.9,6.0))
    annex_1f_mist.mesh=bm
    var mist_mat:=StandardMaterial3D.new()
    mist_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    mist_mat.albedo_color=Color(0.95,0.93,0.89,0.78)
    mist_mat.emission_enabled=true
    mist_mat.emission=Color(0.92,0.90,0.85)
    mist_mat.emission_energy_multiplier=0.42
    mist_mat.roughness=0.95
    annex_1f_mist.material_override=mist_mat
    annex_1f_mist.position=_mvec("sky_1f_mist_center",Vector3(12.93,11.68,-79.40))
    add_child(annex_1f_mist)

    # Interior guiding warm lights (1F Porch Lantern, 1F Reveal Light, 2F Workbench, 3F Skylight Desk, Roof Chimney, Era 4 School Foyer & Classroom)
    bulb(_mvec("sky_1f_entry_lamp",Vector3(10.22,12.53,-77.08)),GOLD,1.85,8.2,night)
    annex_1f_light=bulb(_mvec("sky_1f_light",Vector3(12.93,12.58,-78.00)),Color("ffe2b2"),0.0,8.5,night)
    bulb(ANNEX_2F_BENCH+Vector3(0.0,1.4,-0.8),Color("ded6f8"),1.45,8.2,night)
    bulb(ANNEX_3F_BENCH+Vector3(0.0,1.4,-0.6),Color("ffe0aa"),1.65,8.2,night)
    bulb(_mvec("roof_journal",Vector3(18.30,15.465,-76.92))+Vector3(0.0,1.1,0.0),Color("ffbc62"),1.75,7.2,night)
    bulb(_mvec("school_light_foyer",Vector3(-4.72,15.94,-92.41)),Color("fff0d6"),1.45,10.5,night)
    bulb(_mvec("school_light_class",Vector3(3.08,15.94,-92.41)),Color("fff0d6"),1.55,11.0,night)

    # 2. Concentric Ivory-Gold Sound Ripple Ring for 2F 3-Chime Resonance!
    annex_sound_ring=MeshInstance3D.new()
    var ring_m:=TorusMesh.new()
    ring_m.inner_radius=0.35
    ring_m.outer_radius=0.45
    ring_m.rings=24
    ring_m.ring_segments=8
    annex_sound_ring.mesh=ring_m
    var ring_mat:=StandardMaterial3D.new()
    ring_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    ring_mat.albedo_color=Color(0.95,0.90,0.74,0.85)
    ring_mat.emission_enabled=true
    ring_mat.emission=Color(0.86,0.78,0.98)
    ring_mat.emission_energy_multiplier=1.6
    annex_sound_ring.material_override=ring_mat
    annex_sound_ring.position=_mvec("sky_2f_chime_rack",Vector3(10.95,15.03,-75.65))
    annex_sound_ring.rotation.z=PI*0.5
    annex_sound_ring.visible=false
    add_child(annex_sound_ring)

    # 3. Glowing Origami Fire Swallow ("破藤火燕") flight actor for Rooftop Balcony -> Bell Tower Belfry!
    annex_fire_swallow_fx=Node3D.new()
    annex_fire_swallow_fx.name="FireSwallowFlightFX"
    put("Body",O,1.45,annex_fire_swallow_fx)
    annex_fire_swallow_wings=[put("Wing0",O,1.45,annex_fire_swallow_fx),put("Wing2",O,1.45,annex_fire_swallow_fx)]
    var sw_light:OmniLight3D=bulb(O,Color("ffad42"),2.8,8.5,annex_fire_swallow_fx)
    sw_light.omni_attenuation=0.7
    annex_fire_swallow_fx.visible=false
    add_child(annex_fire_swallow_fx)

    # 4. Soft Blank-Paper Mist Curtain beyond the North Forest Archway (Chapter 3 entrance teaser!)
    north_forest_fog=MeshInstance3D.new()
    var nfm:=BoxMesh.new()
    nfm.size=Vector3(14.0,6.5,2.2)
    north_forest_fog.mesh=nfm
    var nfm_mat:=StandardMaterial3D.new()
    nfm_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    nfm_mat.albedo_color=Color(0.88,0.90,0.96,0.48)
    nfm_mat.emission_enabled=true
    nfm_mat.emission=Color(0.76,0.80,0.90)
    nfm_mat.emission_energy_multiplier=0.28
    north_forest_fog.material_override=nfm_mat
    north_forest_fog.position=_mvec("north_arch",Vector3(6.25,12.73,-110.5))+Vector3(0.0,2.8,-5.5)
    add_child(north_forest_fog)

func _build_town_origami_sun():
    town_origami_sun=Node3D.new()
    town_origami_sun.name="TownOrigamiSun"
    town_origami_sun.position=_mvec("origami_sun_base",Vector3(19.55,22.0,-122.0))
    town_origami_sun.visible=false
    add_child(town_origami_sun)
    var core_mat:=StandardMaterial3D.new()
    core_mat.albedo_color=Color("ffd76a")
    core_mat.emission_enabled=true
    core_mat.emission=Color("ffc854")
    core_mat.emission_energy_multiplier=2.3
    core_mat.roughness=0.58
    var core:=MeshInstance3D.new()
    var sph:=SphereMesh.new()
    sph.radius=5.2
    sph.height=10.4
    sph.radial_segments=12
    sph.rings=6
    core.mesh=sph
    core.material_override=core_mat
    town_origami_sun.add_child(core)
    var ray_mat:=StandardMaterial3D.new()
    ray_mat.albedo_color=Color("ffb946")
    ray_mat.emission_enabled=true
    ray_mat.emission=Color("ffa838")
    ray_mat.emission_energy_multiplier=1.65
    ray_mat.roughness=0.65
    for i in 12:
        var ray:=MeshInstance3D.new()
        var cone:=CylinderMesh.new()
        cone.top_radius=0.05
        cone.bottom_radius=1.12
        cone.height=4.4
        cone.radial_segments=4
        ray.mesh=cone
        ray.material_override=ray_mat
        var ang:=float(i)*TAU/12.0
        ray.position=Vector3(cos(ang)*7.4,sin(ang)*7.4,0.0)
        ray.rotation.z=ang-PI*0.5
        town_origami_sun.add_child(ray)

func _spawn_town_paper_npcs():
    npc_gatekeeper=PaperNPC.new()
    npc_gatekeeper.setup("gatekeeper","守门纸人","gatekeeper",_mvec("npc_gatekeeper_home",Vector3(8.15,3.0,-42.40)),0.0,true)
    add_child(npc_gatekeeper)
    town_npcs.append(npc_gatekeeper)

    # Twins & Mark sleep indoors during Eternal Night and step outside ONLY when Dawn arrives!
    npc_twin_sister=PaperNPC.new()
    npc_twin_sister.setup("twin_sister","双胞胎姐姐","twin_sister",_mvec("npc_twin_sister_dawn",Vector3(5.75,6.01,-52.60)),0.35,false)
    npc_twin_sister.visible=false
    add_child(npc_twin_sister)
    town_npcs.append(npc_twin_sister)

    npc_twin_brother=PaperNPC.new()
    npc_twin_brother.setup("twin_brother","双胞胎弟弟","twin_brother",_mvec("npc_twin_brother_dawn",Vector3(6.80,6.01,-52.80)),-0.35,false)
    npc_twin_brother.visible=false
    add_child(npc_twin_brother)
    town_npcs.append(npc_twin_brother)

    npc_mark=PaperNPC.new()
    npc_mark.setup("mark","Mark（马克）","mark",_mvec("npc_mark_dawn",Vector3(0.90,12.74,-87.10)),0.25,false)
    npc_mark.visible=false
    add_child(npc_mark)
    town_npcs.append(npc_mark)

    npc_corner=PaperNPC.new()
    npc_corner.setup("corner","小狗 Corner","corner",_mvec("npc_corner_hide",Vector3(3.60,12.74,-92.36)),-0.65,false)
    npc_corner.visible=false
    add_child(npc_corner)
    town_npcs.append(npc_corner)

func tick_town_world(dt:float,player_pos:Vector3,speaker_npc:Node3D):
    var open_goal:=1.0 if town_gate_open else 0.0
    if absf(town_gate_t-open_goal)>0.001:
        town_gate_t=move_toward(town_gate_t,open_goal,dt*1.05)
        var eo:=smoothstep(0.0,1.0,town_gate_t)
        if town_gate_door_l:town_gate_door_l.rotation.y=deg_to_rad(98.0*eo)
        if town_gate_door_r:town_gate_door_r.rotation.y=deg_to_rad(-98.0*eo)
    var school_goal:=1.0 if town_dawn else 0.0
    if absf(school_door_t-school_goal)>0.001:
        school_door_t=move_toward(school_door_t,school_goal,dt*0.95)
        var es:=smoothstep(0.0,1.0,school_door_t)
        if school_door_l:school_door_l.rotation.y=deg_to_rad(96.0*es)
        if school_door_r:school_door_r.rotation.y=deg_to_rad(-96.0*es)
    for sc in school_door_cols:
        if is_instance_valid(sc):
            var solid_school:int=0 if town_dawn else 3
            if sc.collision_layer!=solid_school:
                sc.collision_layer=solid_school
                sc.collision_mask=solid_school
    if town_gate_bell_swing>0.005 and town_gate_bell:
        town_gate_bell_phase+=dt*11.5
        town_gate_bell_swing=maxf(0.0,town_gate_bell_swing-dt*0.42)
        town_gate_bell.rotation.z=sin(town_gate_bell_phase)*0.42*town_gate_bell_swing
        town_gate_bell.rotation.x=cos(town_gate_bell_phase*0.7)*0.14*town_gate_bell_swing
    if town_tower_bell_swing>0.005 and town_tower_bell:
        town_tower_bell_phase+=dt*6.4
        town_tower_bell_swing=maxf(0.0,town_tower_bell_swing-dt*0.24)
        town_tower_bell.rotation.x=sin(town_tower_bell_phase)*0.52*town_tower_bell_swing
    var vine_goal:=1.0 if (town_vines_cleared or town_dawn) else 0.0
    if absf(town_vines_t-vine_goal)>0.001:
        town_vines_t=move_toward(town_vines_t,vine_goal,dt*1.35)
        var vs:=maxf(0.001,1.0-smoothstep(0.0,1.0,town_vines_t))
        for v in town_dark_vines:
            if is_instance_valid(v):
                v.scale=Vector3.ONE*vs
                v.visible=vs>0.02
    if town_vines_cleared or town_dawn:
        if tower_skylight_blocker!=null:
            tower_skylight_blocker.collision_layer=0
            tower_skylight_blocker.collision_mask=0
        if tower_ground_blocker!=null:
            tower_ground_blocker.collision_layer=0
            tower_ground_blocker.collision_mask=0
    # Animate Skylight Building 1F Blank-Paper Mist dissolve & Pop-up Stairs reveal
    if annex_1f_lit and annex_1f_reveal_t<1.0:
        annex_1f_reveal_t=minf(1.0,annex_1f_reveal_t+dt*1.15)
        var e1:=smoothstep(0.0,1.0,annex_1f_reveal_t)
        if annex_1f_mist:
            var mm:=annex_1f_mist.material_override as StandardMaterial3D
            if mm:mm.albedo_color.a=0.78*(1.0-e1)
            annex_1f_mist.visible=e1<0.98
        if annex_1f_light:annex_1f_light.light_energy=1.55*e1
        for st in annex_1f_popup_steps:
            if is_instance_valid(st):
                st.visible=true
                st.scale=Vector3(1.0,maxf(0.05,e1),1.0)
        if annex_1f_stair_col and e1>0.35:
            annex_1f_stair_col.collision_layer=3
            annex_1f_stair_col.collision_mask=3
    # Animate 2F Skylight Hatch opening & Sound Wave Ring expansion
    if annex_2f_unlocked and annex_2f_hatch_t<1.0:
        annex_2f_hatch_t=minf(1.0,annex_2f_hatch_t+dt*1.1)
        var eh:=smoothstep(0.0,1.0,annex_2f_hatch_t)
        if annex_2f_hatch:
            annex_2f_hatch.visible=eh<0.92
            annex_2f_hatch.position.y+=dt*0.85
        if annex_2f_hatch_col:
            annex_2f_hatch_col.collision_layer=0
            annex_2f_hatch_col.collision_mask=0
    if annex_sound_ripple_t>0.0 and annex_sound_ring:
        annex_sound_ripple_t=maxf(0.0,annex_sound_ripple_t-dt)
        var u_r:float=1.0-annex_sound_ripple_t/1.6
        annex_sound_ring.visible=annex_sound_ripple_t>0.01
        annex_sound_ring.scale=Vector3.ONE*lerpf(0.35,4.2,u_r)
        var rm:=annex_sound_ring.material_override as StandardMaterial3D
        if rm:rm.albedo_color.a=0.85*(1.0-u_r)
    # Animate Fire Swallow ("破藤火燕") swooping from Balcony -> Bell Tower Belfry!
    if fire_swallow_flight_t>=0.0 and annex_fire_swallow_fx:
        fire_swallow_flight_t+=dt
        var u_f:float=clampf(fire_swallow_flight_t/1.15,0.0,1.0)
        var p_from:Vector3=_mvec("sky_swallow_from",Vector3(10.65,20.97,-80.55))
        var p_to:Vector3=_mvec("sky_swallow_to",Vector3(7.965,21.17,-80.56))
        var p_cur:Vector3=p_from.lerp(p_to,smoothstep(0.0,1.0,u_f))+Vector3(0.0,0.85*sin(PI*u_f),0.25*sin(TAU*u_f))
        annex_fire_swallow_fx.visible=true
        annex_fire_swallow_fx.position=p_cur
        annex_fire_swallow_fx.rotation=Vector3(0.15*sin(u_f*PI),-PI*0.5,0.22*cos(u_f*TAU))
        for wi in annex_fire_swallow_wings.size():
            annex_fire_swallow_wings[wi].rotation.z=(0.35+0.68*sin(tm*28.0))*(2*wi-1)
        if u_f>=1.0:
            fire_swallow_flight_t=-1.0
            annex_fire_swallow_fx.visible=false
            town_vines_cleared=true
    var dawn_goal:=1.0 if town_dawn else 0.0
    if absf(town_dawn_t-dawn_goal)>0.001:
        town_dawn_t=move_toward(town_dawn_t,dawn_goal,dt*0.38)
    if town_origami_sun:
        town_origami_sun.visible=town_dawn_t>0.02
        if town_origami_sun.visible:
            var sd:=smoothstep(0.0,1.0,town_dawn_t)
            var sun_base:Vector3=_mvec("origami_sun_base",Vector3(19.55,22.0,-122.0))
            town_origami_sun.position=Vector3(sun_base.x,lerpf(sun_base.y,sun_base.y+30.0,sd),sun_base.z)
            town_origami_sun.scale=Vector3.ONE*lerpf(0.28,1.65,sd)
            town_origami_sun.rotation.z+=dt*0.18
    if town_dawn_t>0.005:
        var td:=smoothstep(0.0,1.0,town_dawn_t)
        env.sky.sky_material.set_shader_parameter("dawn",td)
        if sky_jewels:sky_jewels.visible=td<0.45
        if moon:moon.visible=td<0.62
        env.ambient_light_color=Color("859ddc").lerp(Color("f3e5d2"),td)
        env.ambient_light_energy=lerpf(env.ambient_light_energy,0.46,td)
        sun.light_color=Color("b4ceff").lerp(Color("ffe2b0"),td)
        sun.light_energy=lerpf(sun.light_energy,0.94,td)
        env.background_color=env.background_color.lerp(Color("7aa8d8"),td)
        env.fog_light_color=env.fog_light_color.lerp(Color("e9d2b5"),td)
        env.fog_light_energy=lerpf(env.fog_light_energy,0.24,td)
        env.fog_density=lerpf(env.fog_density,0.08,td)
    else:
        env.sky.sky_material.set_shader_parameter("dawn",0.0)
        if sky_jewels:sky_jewels.visible=true
        if moon:moon.visible=true
    for npc in town_npcs:
        if is_instance_valid(npc):
            if npc==npc_gatekeeper:
                npc.visible=(day>0.05) and town_gate_open
            elif npc==npc_corner:
                npc.visible=(day>0.05) and town_dawn and school_corner_found
            else:
                npc.visible=(day>0.05) and town_dawn
            if npc.visible:
                npc.tick(dt,player_pos,npc==speaker_npc)

func setup_river():
    put("Channel",O,1.,null,0.,2)
    put("Lookout",Vector3(2.22,0,0),1.,null,0.,2)
    block(Vector3(2.25,-.075,-1.142),Vector3(.92,.238,2.42))
    tab=put("Grab",O,1.,null,0.,8)
    tab.hide()
    var texture=viewport_for(1|4)
    skin=put("River",O,1.,null,0.,8)
    skin.custom_aabb=AABB(Vector3(-44,-.2,-14.4),Vector3(88,3,14.8))
    lip=put("Lip",O,1.,null,0.,8)
    lip.hide()
    for obj in [skin,lip,tab]:
        var m=ShaderMaterial.new()
        m.shader=preload("res://scripts/river.gdshader")
        m.set_shader_parameter("plane",texture)
        m.set_shader_parameter("ear",obj!=skin)
        m.set_shader_parameter("bend",0.)
        m.set_shader_parameter("span",0.)
        m.set_shader_parameter("river_width",RIVER_WIDTH)
        obj.set_surface_override_material(0,m)
        waters.append(m)
        obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    # Deep river bed so falling off the dock/shore drops Chloe cleanly into deep water (triggers drowning!)
    block(Vector3(0,-2.25,-7.0),Vector3(64,.20,14.4))
    # Only keep outer left/right valley map walls so open river water is freely fallable from shore/dock
    block(Vector3(21.5,1.24,-7.0),Vector3(4.0,3.5,14.5))
    barrier.append(block(Vector3(-21.5,1.24,-7.0),Vector3(4.0,3.5,14.5)))
    dock_gate=block(Vector3(2.22,1.24,-8.35),Vector3(2.85,3.5,11.45))
    dock_gate.disabled=true
    gate=block(Vector3(-.65,1.24,-7.0),Vector3(1.85,3.5,14.02))
    gate.disabled=true

func setup_leaf_crossing():
    leaf_tree_node=put("LeafTree",LEAF_TREE_POS,TREE_SCALE)
    for i in 6:
        var lf=leaf_tree_node.find_child("PluckLeaf_"+str(i),true,false)
        assert(lf!=null)
        hanging_leaves.append([lf,lf.position,true])
        leaf_base_rots.append(lf.rotation)
    tree_branch=leaf_tree_node.find_child("SnipBranch_Oar",true,false)
    BRANCH_SOCKET=tree_branch.global_position-LEAF_TREE_POS
    print("TREE socket=",BRANCH_SOCKET," leaves=",hanging_leaves.size())
    popup(leaf_tree_node,LEAF_TREE_POS,.18)
    block(LEAF_TREE_POS+UP*1.1,Vector3(.76,2.2,.76))
    bulb(LEAF_TREE_POS+Vector3(-.82,1.82,-.18),Color("ffe49c"),.62,3.8,leaf_tree_node)
    bulb(LEAF_TREE_POS+Vector3(-.15,2.95,-.05),Color("d9edff"),.78,4.6,leaf_tree_node)

    # 河岸矮平青石草稿压痕台 (Y = 0.460m)
    leaf_bench_node=Node3D.new()
    add_child(leaf_bench_node)
    leaf_bench_node.position=Vector3(LEAF_BENCH_POS.x,0.,1.52)
    put("LeafBench",O,1.,leaf_bench_node)
    popup(leaf_bench_node,leaf_bench_node.position,.14)
    leaf_bench_col=block(leaf_bench_node.position+UP*.23,Vector3(1.02,.46,1.02))

    paper_boat=put("PaperBoat",Vector3(BOAT_LANE,-.014,-3.02),1.62)
    paper_boat.hide()

    var pad_coords=[
        Vector3(PAD_X,LOTUS_LINE,-2.62),
        Vector3(1.54,LOTUS_LINE,-4.58),
        Vector3(1.64,LOTUS_LINE,-6.54),
        Vector3(1.56,LOTUS_LINE,-8.50),
        Vector3(1.63,LOTUS_LINE,-10.46),
        Vector3(1.58,LOTUS_LINE,-12.42),
    ]
    for i in pad_coords.size():
        var pd=put("LilyPad",pad_coords[i],PAD_SCALE,null,i*1.05)
        pd.hide()
        lily_pads.append([pd,pad_coords[i]])
        var col=block(pad_coords[i]-UP*.08,Vector3(1.44,.19,1.44))
        col.disabled=true
        lily_cols.append(col)

    water_ripple=put("WaterRipple",Vector3(2.22,.02,-2.60),1.)
    water_ripple.hide()

func atmosphere(dt,player_pos,lamp_world_pos=O,rowing=false):
    var interior=smoothstep(10.75,12.1,player_pos.z)
    var haze=clampf(1.-interior-day,0.,1.)
    var glow_pos:Vector3=(player_pos+UP*.61) if lamp_world_pos==O else lamp_world_pos
    env.volumetric_fog_enabled=day<.996 and player_pos.z<11.95
    haze_shader.set_shader_parameter("strength",.53*haze)
    haze_shader.set_shader_parameter("seconds",tm)
    haze_shader.set_shader_parameter("lit",light)
    haze_shader.set_shader_parameter("lamp_position",glow_pos)
    env.fog_depth_end=lerpf(145.,6.8+light*3.6,haze)
    env.fog_depth_begin=lerpf(22.,1.16+light*2.17,haze)
    env.fog_light_color=Color('394c78').lerp(Color('738bbb'),haze)
    env.fog_light_energy=.31+.314*haze
    env.fog_depth_curve=1.28
    env.fog_density=lerpf(.45,1.,haze)
    env.ambient_light_energy=.154-.061*day-.017*haze
    sun.light_energy=.028+day*.174
    night.visible=day>.014
    paper.Gold.emission_energy_multiplier=maxf(.85,2.68*day)
    window_moon.visible=interior>.6
    for mat in moon_materials:mat[0].emission_energy_multiplier=mat[1]*(.84+.36*day)
    env.sky.sky_material.set_shader_parameter("unveil",day)
    env.sky.sky_material.set_shader_parameter("dawn",smoothstep(0.0,1.0,town_dawn_t))
    env.background_color=Color("0b1225").lerp(Color("12203b"),day)
    for i in clouds.size():
        var q=clouds[i]
        q[0].visible=day<.98
        q[0].position=q[1]+Vector3(1.3*sin(tm*.32+i)+(1 if i%2 else -1)*day*31,day*6,0)
    for m in waters:m.set_shader_parameter("clock_s",tm)
    flames.light_energy=1.65+.19*sin(tm*7.)+.124*cos(tm*13.)
    for i in fire.size():
        fire[i].rotation.z=.154*sin(tm*6.4+i)
        fire[i].scale=Vector3(1.,.82+.35*cos(tm*6+i*2.1)+.19*sin(tm*11+i),1.)
    for a in meadow:
        if a[3]<0 and (day>.1 or (light>.1 and a[1].distance_to(glow_pos)<6.8)):
            a[3]=maxf(0.,tm)-.001+a[4]+.002
        if a[3]<0:continue
        var t=clampf((tm-a[3])/.84,0.,1.)
        var s=1.+2.34*pow(t-1.,3.)+1.34*pow(t-1.,2.)
        var ob=a[0]
        ob.visible=t>.003
        ob.scale=a[2]*Vector3(lerpf(.42,1.,s),maxf(.005,s),maxf(.01,s))
        ob.rotation.x=(1.-s)*1.32
    seedling.disabled=not altar.visible
    leaf_bench_col.disabled=not leaf_bench_node.visible
    # 枝头未摘的大纸叶仅绕叶柄根部插口 (0,0,0) 微幅摆动，位置严格锚定在小枝梢头绝不脱离！
    for i in hanging_leaves.size():
        var hl=hanging_leaves[i]
        if hl[2]:
            var br:Vector3=leaf_base_rots[i]
            hl[0].position=hl[1]
            hl[0].rotation=Vector3(br.x+.052*sin(tm*2.0+i),br.y+.038*cos(tm*1.7+i),br.z+.068*sin(tm*2.3+i*1.3))
    for i in lily_pads.size():
        var lp=lily_pads[i]
        if i==0 and rowing:
            pad_dent[0]=O
        elif lp[0].visible and not lily_cols[i].disabled:
            var target_dip=.032 if player_pos.distance_to(lp[1])<.78 else 0.
            lily_dip[i]=lerpf(lily_dip[i],target_dip,1.-exp(-dt*14.))
            lp[0].position=lp[1]+Vector3(0,.002*sin(tm*2.2+i*1.1)-lily_dip[i],0)
            pad_dent[i]=Vector3(lp[1].x,lp[1].z,lily_dip[i])
            lp[0].rotation.z=.014*sin(tm*1.9+i)
            lily_cols[i].get_parent().position=lp[0].position-UP*.072
    if lily_pads[0][0].visible:waters[0].set_shader_parameter("pad_dent",pad_dent)
    for i in lambs.size():
        var b=lambs[i]
        var eat=smoothstep(-.61,.32,sin(tm*1.16+i*1.73))
        b.rotation.z=-.072-eat*.931+.053*sin(tm*5.3)
        b.rotation.y=.23*sin(tm*2.13+i)
        b.position.y=.467-.046*eat
    for i in bank.size():
        var ob=bank[i]
        ob[0].visible=day>.24 or (light>.1 and ob[1].distance_to(glow_pos)<5.2)
        ob[0].position=ob[1]+Vector3(.31*sin(tm+i),.144*cos(tm*1.2+i),.33*sin(tm*.46+i))

# Rebuild the local shaft without the hanging twig. Keep the folded blade.
func clean_oar(src):
    var mesh=ArrayMesh.new()
    for i in src.get_surface_count():
        var arrays=src.surface_get_arrays(i)
        var pts=arrays[Mesh.ARRAY_VERTEX]
        var indices=arrays[Mesh.ARRAY_INDEX]
        var blade=PackedInt32Array()
        for j in range(0,indices.size(),3):
            if pts[indices[j]].z<.32:continue
            blade.append_array(indices.slice(j,j+3))
        if blade.is_empty():continue
        arrays[Mesh.ARRAY_INDEX]=blade
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
        var colour=celadon_mat.duplicate()
        colour.albedo_color=Color("b8e4cd" if i==5 else "57b6ad")
        mesh.surface_set_material(mesh.get_surface_count()-1,colour)
    var shaft=CylinderMesh.new()
    shaft.radial_segments=9
    shaft.height=1.24
    shaft.top_radius=.022
    shaft.bottom_radius=.017
    var st=SurfaceTool.new()
    st.append_from(shaft,0,Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,.009,.06)))
    st.set_material(src.surface_get_material(1))
    st.commit(mesh)
    return mesh

func water_tint(obj):
    for node in ([obj] if obj is MeshInstance3D else art_meshes(obj)):
        for i in node.mesh.get_surface_count():
            var mat=node.mesh.surface_get_material(i)
            if not mat is StandardMaterial3D:continue
            var m=mat.duplicate()
            m.emission_enabled=false
            m.albedo_color=Color(["81cfc1","5facab","94dcc2","427e80","c3e9ce"][i%5])
            if not m.normal_enabled:
                m.normal_enabled=true
                m.normal_texture=preload("res://assets/Valley_Cotton_Normal.png")
                m.normal_scale=.5
            node.set_surface_override_material(i,m)

# The imported ivory inset and triangular cover originally sat above the chine.
# Retain the original shell and folds. Lower only the interior platform.
const DECK_TOP=.060
func lower_floor(src):
    var result=ArrayMesh.new()
    for i in src.get_surface_count():
        var arrays=src.surface_get_arrays(i)
        var pts=arrays[Mesh.ARRAY_VERTEX]
        for j in pts.size():
            var p=pts[j]
            if p.y>.117 and p.y<.159 and absf(p.x)<.222 and absf(p.z)<.335:
                pts[j]=Vector3(.70*p.x,p.y-.155+DECK_TOP,.73*p.z)
        arrays[Mesh.ARRAY_VERTEX]=pts
        result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
        result.surface_set_material(i,src.surface_get_material(i))
    return result
