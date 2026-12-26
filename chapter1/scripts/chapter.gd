extends "res://scripts/valley.gd"
const Hero=preload("res://scripts/chloe_movement.gd")
var actor=Hero.new()
var hands=preload("res://scripts/hands.gd").new()
var pawn=CharacterBody3D.new()
var hull=CollisionShape3D.new()
var state="wake"
var t=0.
var seen=false
var door_gap=0.
var yaw=0.
var pitch=.213
var reach=3.23
var prev_yaw=0.
var jump_phase=0
var jump_t=0.
var on_stairs_idle=false
var chosen=0
var item=0
var manuals=[false,false,false]
var unread=[false,false,false]
var discovered=[false,false,false]
var book_open=false
var page_idx=0
var reveal=1.
var flash=0.
var flash_page=0
var equipped=0
var restore_slot=0
var fire_paper=false
var leaf_stock=0
var has_leaf:bool:
    get:return leaf_stock>0
var plucked=false
var books=preload("res://scripts/field_books.gd").new()
var held_paper
var previous_mouse=Input.MOUSE_MODE_CAPTURED
var jump_buffer=0.
var coyote=0.
var land_time=1.
var jump_origin_y=0.
var follow_y=0.
var mouse_orbit=false
var short_jump=false
const JUMP_SPEED=4.6
const GRAVITY_UP=12.65
var launch_speed=0.
var turning=0.
var bank_peak=0.
var jump_count=0
var leaf_item=0
var held_leaf_item=0
var has_oar=false
var boat_in_water=false
var boat_x=BOAT_LANE
var boat_rock=0.
var drown_pos=O
var drown_respawn=Vector3(2.22,.02,.55)
var drown_fade=0.
var pads_in_water=0
var raft_at_far=false
var sail_mode="boat"
var inflate_kind=0
var inflate_from=O
var inflate_to=O
var leaf_mode=false
var boat_at_far=false
var sail_from=O
var sail_to=O
var white=false
var clay=StandardMaterial3D.new()
var bench=TABLE
var pages=[]
var tip=Vector2(.145,-.126)
var last_tip=tip
var form=Node3D.new()
var ghost=Node3D.new()
var leaf_ghost=Node3D.new()
var spark=[]
var source_branch=0
var ember
var sheets=[]
var active=[]
var leaf_active=[]
var weight=0.
var carrying=false
var secured=false
var tried=false
var arrived=false
var remark=false
var stage=1
var looked=false
var message=""
var remaining=0.
var hint=""
var cue=""
var action_point=O
var ring=Vector2.ZERO
var speed=Vector2.ZERO
var rope=Vector2.ZERO
var accel=Vector2.ZERO
var last_held=O
var start=O
var start_yaw=0.
var fold_from=O
var turn=0.
var distance=0.
var guide=O
var climbing=false
var crouch=false
var placed_items:Array=[]
var active_transfer:Dictionary={}
var transfer_from=O
var transfer_to=O
var transfer_on_surface=false
var pickup_candidate_idx=-1
var auto=false
var audit=false
var testing=false
var movie=false
var route
var keys={}
var entry=1
var frame=0
var ready_cam=false
var wide=0.
var effects={}
var ambient=[]
var soundscape=preload("res://scripts/soundscape.gd").new()
var pop_sounded=false
var events=[]
var fps_log=[]
var ui=preload("res://scripts/ui.gd").new()
var workbench=preload("res://scripts/origami_bench/ch1_workbench_bridge.gd").new()
var fire_craft_tier="clean"
var fire_craft_buff=1.0
var fire_craft_name=""
var wood_craft_tier="clean"
var wood_craft_buff=1.0
var wood_craft_name=""
var scissors_unlocked=false
var _bench_refold_fire=false
var _bench_refold_wood=false
var _journal_from_bench=false
var qa_ch1_mode=false
var qa_move=O
var qa_sprint=false
var dialogue_lines=[]
var dialogue_idx=0
var dialogue_npc:Node3D=null
var dialogue_done_cb:Callable=Callable()
var talk_candidate_npc:Node3D=null
var knock_candidate_door:Dictionary={}
var town_gate_talked=false
var town_vines_inspected=false
var town_twins_talked=false
var town_mark_talked=false
var school_violin_inspected=false
var _npcs_snapped=false
var sound_paper_stock=0
var has_sound_chime=false
var has_school_sound_craft=false
var school_sound_craft_kind:String="sound_chime"
var school_sound_craft_name:String=""
var sound_craft_tier:String="clean"
var school_vine_clue_found:bool=false
var SCHOOL_ROUND_TABLE:Vector3=Vector3(4.48,13.47,-90.09)
var _ch2_reach_cap:float=5.5
var fire_swallow_unlocked=false
var annex_lamp_inspected=false
var north_arch_inspected=false
var _annex_dark_warn_cd=0.
var qargs=OS.get_cmdline_user_args()

const MIRROR=Vector3(MIRROR_CENTER.x,.72,MIRROR_CENTER.z)
const MIRROR_FACING=Vector3(-.963558185,0,.26749883)
const FIRE=Vector3(-1.15,0,13.85)
const DOOR=Vector3(-3.45,0,12)
const BED_EXIT=Vector3(-3.18,2.623,14.29)
const WAKE_END=212./24.
var sleep_body
var sleep_rig
var wake_anim
var quilt
var quilt_anim
var cut_rings=[]
var grip_fill
var leaf_goal=O

func play_manual(node,clip):
    var ap=node.get_node("AnimationPlayer")
    ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    ap.play(clip)
    ap.advance(0.)
    return ap

const WAKE_CUT=90./24.
var wake_head_meshes=[]
var wake_capture_frame=0
var wake_last_t=-1./24.
var wake_cameras=JSON.parse_string(FileAccess.get_file_as_string("res://scripts/wakeup_camera.json"))

func wake_view(seconds):
    var f=clampf(seconds*24.,0.,212.)
    var a=floori(f)
    var b=mini(a+1,89 if a<90 else 212)
    var shot=[]
    for i in 3:
        var u=wake_cameras[a][i]
        var v=wake_cameras[b][i]
        shot.append(Vector3(u[0],u[1],u[2]).lerp(Vector3(v[0],v[1],v[2]),f-a))
    shot.append(lerpf(wake_cameras[a][3],wake_cameras[b][3],f-a))
    return shot

func setup_bed(slot):
    quilt=preload("res://assets/origami/BedQuilt_WakeUp.glb").instantiate()
    inside.add_child(quilt)
    quilt.position=BED_EXIT
    quilt.scale=V*1.22
    quilt_anim=play_manual(quilt,"BedQuilt_WakeUp")
    if slot!=1:
        quilt_anim.seek(WAKE_END,true)
        if sleep_body!=null:
            sleep_body.hide()
            actor.actor.show()
        return
    # The two existing lights above the bed cast local contact shadows.
    for lamp in inside.get_children():
        if lamp is OmniLight3D and (lamp.position.distance_to(Vector3(-2.74,4.34,14.76))<.01 or lamp.position.distance_to(Vector3(-4.21,3.95,13.55))<.01):
            lamp.shadow_enabled=true
            lamp.light_size=.08
            lamp.shadow_bias=.015
            lamp.shadow_normal_bias=.16
            lamp.shadow_blur=1.45
    sleep_body=preload("res://assets/chloe_v2/Chloe_WakeUp_v2.glb").instantiate()
    pawn.add_child(sleep_body)
    sleep_body.scale=V*1.22
    sleep_rig=sleep_body.find_children("*","Skeleton3D",true,false)[0]
    wake_anim=play_manual(sleep_body,"Chloe_Bed_WakeUp")
    actor.actor.hide()
    sleep_body.show()
    for mesh in sleep_body.find_children("*","MeshInstance3D",true,false):
        if mesh.name.begins_with("Game_Hair_") or mesh.name.begins_with("Game_POV_Head"):
            wake_head_meshes.append(mesh)
            mesh.hide()
    assert(wake_head_meshes.size()==3)
    actor.actor.rotation.y=0.
    yaw=-PI
    pitch=.301
    reach=1.824
    print("WAKE ",sleep_rig.get_bone_count()," + ",quilt.find_children("*","Skeleton3D",true,false)[0].get_bone_count()," duration ",wake_anim.current_animation_length)

func waking(dt):
    if movie or "intro" in qargs:
        t=wake_capture_frame/24.
        dt=t-wake_last_t
        wake_last_t=t
    # Never let imported linear tracks cross the edit during a physics tick.
    var pov=t+0.000001<WAKE_CUT
    var sample_time=minf(t,89./24.) if pov else clampf(t,WAKE_CUT,WAKE_END)
    wake_anim.seek(sample_time,true)
    quilt_anim.seek(sample_time,true)
    sleep_body.show()
    # BED_EXIT includes the CharacterBody3D clearance over the top board.
    sleep_body.position.y=0. if pov else 2.620-BED_EXIT.y
    window_moon.position=Vector3(-8.2,5.46,11.55) if pov else Vector3(-8.2,3.87,12.045)
    for mesh in wake_head_meshes:
        mesh.visible=not pov
    if t>=1.25 and t-dt<1.25:say("……这里是哪里？",1.43)
    if t>=2.48 and t-dt<2.48:play("sfx_quilt_push",-5.0,1.0)
    if t>=3.42 and t-dt<3.42:play("sfx_paper_bend",-6.0,.96)
    if t>=4.12 and t-dt<4.12:play("sfx_quilt_settle",-6.5,1.0)
    if t>=4.30 and t-dt<4.30:say("怎么回事……为什么这里的东西都是纸做的？",2.66)
    if t+.000001>=WAKE_END:
        sleep_body.hide()
        actor.actor.show()
        actor.sample_at(0.)
        actor.actor.position.y=sleep_body.position.y
        actor.actor.rotation.y=0.
        pawn.position=BED_EXIT
        enter("free")

func eye_point():
    var idx=sleep_rig.find_bone("DEF-Head")
    var head_pose=sleep_rig.get_bone_global_pose(idx)
    var eye_local=sleep_rig.get_bone_global_rest(idx).affine_inverse()*Vector3(0,1.054,.098)
    return sleep_rig.to_global(head_pose*eye_local)

func fade_art(node,value):
    if node is GeometryInstance3D:node.transparency=value
    else:
        for mesh in art_meshes(node):mesh.transparency=value

func white_art(node):
    for mesh in art_meshes(node):
        if mesh!=mirror_glass:mesh.material_override=clay if white else null

const ISSUES=["","手提六角纸灯笼","暖光折纸灯蛾","折纸孔明灯","破藤火燕"]
const LEAF_ISSUES=["","折纸乌篷小船","瓦楞荷叶浮垫","锋利叶脉剪刀"]
const WORK=["unseal","paper","bend","peek","iron","undo","pop"]
const HINGES=[Vector3(.048,0,0),Vector3(0,0,.0799),Vector3(0,0,-.04675)]
const ANGLES=[1.98968,-.40145,-2.81004]
const PAD=[Vector2(.167,-.129),Vector2(-.153,.169),Vector2(-.17,-.146)]

func _ready():
    for arg in qargs:
        if arg.begins_with("start=") or arg.begins_with("entry="):entry=int(arg.get_slice("=",1))
    movie="film" in qargs
    testing="test" in qargs or ("bridge" in qargs and "both" in qargs)
    audit="audit" in qargs or OS.get_environment("MOON_ENTRY_TEST")=="1"
    qa_ch1_mode="--qa-ch1" in qargs or "--qa-ch2" in qargs
    auto=movie or testing or "stills" in qargs
    Engine.max_fps=120
    setup_art()
    SCHOOL_ROUND_TABLE=_mvec("school_round_table",SCHOOL_ROUND_TABLE)
    setup_player()
    var rim=bulb(Vector3(-.62,1.81,1.18),Color("ffe1bb"),.17,2.54,pawn)
    rim.omni_attenuation=.65
    setup_fold()
    books.create(self)
    held_paper=books.card(self,O,Vector3(.251,.005,.199),books.warm)
    held_paper.hide()
    setup_audio()
    sfx_town_gate_bell=AudioStreamPlayer.new()
    if ResourceLoader.exists("res://assets/audio/bell_gate_tree.wav"):
        sfx_town_gate_bell.stream=load("res://assets/audio/bell_gate_tree.wav")
    sfx_town_gate_bell.volume_db=-3.0
    add_child(sfx_town_gate_bell)
    sfx_town_tower_bell=AudioStreamPlayer.new()
    if ResourceLoader.exists("res://assets/audio/bell_tower_great.wav"):
        sfx_town_tower_bell.stream=load("res://assets/audio/bell_tower_great.wav")
    sfx_town_tower_bell.volume_db=-1.5
    add_child(sfx_town_tower_bell)
    var layer=CanvasLayer.new()
    layer.layer=12
    add_child(layer)
    layer.add_child(ui)
    ui.host=self
    ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(workbench)
    workbench.host_camera=camera
    workbench.asset_builder=Callable(self,"build_workbench_3d_asset")
    workbench.crafted.connect(_on_workbench_crafted)
    workbench.closed.connect(_on_workbench_closed)
    workbench.open_journal_requested.connect(_on_workbench_journal)
    if auto:
        route=load("res://scripts/tour.gd").new()
        route.init(self)
    elif not audit and not qa_ch1_mode:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
    spawn(entry)
    print("READY ENTRY ",entry," METHOD ",RenderingServer.get_current_rendering_method()," mirror=",VPs[0][0].size," river=",VPs[1][0].size)
    if "--qa-ch1" in qargs:
        var runner=load("res://scripts/qa_ch1_integrated.gd").new()
        add_child(runner)
        runner.call_deferred("run",self)
    elif "--qa-ch2" in qargs:
        var runner2=load("res://scripts/qa_ch2_npc_story.gd").new()
        add_child(runner2)
        runner2.call_deferred("run",self)

func setup_player():
    add_child(pawn)
    pawn.name="Chloe"
    pawn.add_child(hull)
    hull.shape=CapsuleShape3D.new()
    hull.shape.radius=.183
    hull.shape.height=1.32
    hull.position.y=.66
    pawn.floor_snap_length=.35
    pawn.floor_constant_speed=true
    pawn.safe_margin=.003
    pawn.floor_max_angle=deg_to_rad(56.)
    actor.attach(pawn)
    actor.actor.scale=V*1.22
    hands.setup(actor.rig)
    actor.set_up_gait(hands)
    hands.register_clip("Walk_Carry",actor.player.get_animation("Chloe_Walk_Carry"))
    hands.register_clip("Upstairs",actor.player.get_animation("Chloe_Upstairs"))
    hands.register_clip("Downstairs",actor.player.get_animation("Chloe_Downstairs"))
    actor.choose(Hero.IDLE)
    actor.actor.rotation.y=PI
    clay.albedo_color=Color("fdf8ed")
    clay.roughness=.79
    clay.cull_mode=BaseMaterial3D.CULL_DISABLED

func spawn(slot):
    pawn.position=BED_EXIT
    actor.actor.rotation.y=PI
    setup_bed(slot)
    for side in ["L","R"]:cut_rings.append(held_scissors.find_child("Origami_Scissors_Half_"+side,true,false))
    hands.form_bows(cut_rings)
    grip_fill=bulb(O,Color("ffedcf"),.0,1.08)
    grip_fill.hide()
    if slot>=2:
        stage=2
        state="free"
        pawn.position=Vector3(-1.15,.008,13.97)
    if slot>=3:
        door_gap=1.
        door.rotation.y=1.5
        entrance.disabled=true
        stage=4
        item=3
        discovered[0]=true
        manuals[0]=true
        equipped=1
        light=1.
        guide=STONE+UP
        pawn.position=Vector3(-1.94,.008,2.562)
        for a in meadow:a[3]=.001
        tm=2.
    if slot>=4:
        day=1.
        light=1.
        item=1
        remark=true
        stage=5
        pawn.position=Vector3(2.22,.008,2.35)
    if slot>=5:
        manuals[0]=true
        manuals[1]=true
        discovered[0]=true
        discovered[1]=true
        has_oar=true
        equipped=1
        arrived=true
        secured=true
        wide=0.
        pawn.position=_mvec("entry5_spawn",Vector3(5.70,3.00,-36.40))+Vector3(0.0,0.04,0.0)
        actor.actor.rotation.y=PI
        yaw=0.
        pitch=.18
        say("渡过青溪来到山底纸镇大门前——大门紧闭着，四周静悄悄的。",4.4)
    if not auto:guide=pawn.position+UP
    start=pawn.position
    start_yaw=actor.actor.rotation.y

func setup_fold():
    add_child(form)
    add_child(ghost)
    add_child(leaf_ghost)
    for i in 3:
        pages.append([put("Page"+str(i),O,1.,form),put("Flap"+str(i),HINGES[i],1.,form)])
    for i in 3:
        var tongue=put("Tongue",O,1.,form)
        tongue.hide()
        spark.append(tongue)
    ember=bulb(O,GOLD,.22,1.08,form)
    ember.omni_attenuation=.42
    ember.hide()
    for i in 8:sheets.append(put("Leaf",O,1.,form))
    for s in ["HandLamp","Body","SkyLamp","Wing0","Wing2"]:active.append(put(s,O,1.,ghost))
    for s in ["PaperBoat","LilyPad","PaperScissors"]:leaf_active.append(put(s,O,1.,leaf_ghost))
    for obj in leaf_active+[held_leaf,held_mini_boat,held_mini_pad,held_scissors,paper_boat]:water_tint(obj)
    for pad in lily_pads:water_tint(pad[0])
    form.hide()
    ghost.hide()
    leaf_ghost.hide()

func set_page_tint(is_leaf:bool):
    var override_m=books.cool if is_leaf else books.warm
    for pair in pages:
        for m in pair:
            for surface in m.mesh.get_surface_count():
                var mat=override_m if surface==0 else (books.crease if is_leaf else books.fire_crease)
                m.set_surface_override_material(surface,mat)
    for sh in sheets:
        for surface in sh.mesh.get_surface_count():
            sh.set_surface_override_material(surface,override_m if surface==0 else (books.crease if is_leaf else books.fire_crease))

func leaves_remaining()->int:
    var c=0
    for hl in hanging_leaves:
        if hl[2]:c+=1
    return c

func next_leaf_idx()->int:
    for i in hanging_leaves.size():
        if hanging_leaves[i][2]:return i
    return -1

func next_leaf_world_pos()->Vector3:
    var idx=next_leaf_idx()
    if idx<0:return LEAF_TREE_POS+Vector3(-.96,1.48,-.38)
    return hanging_leaves[idx][0].global_position

func is_two_hand_carry()->bool:
    return (equipped==1 and item==3) or (equipped==2 and held_leaf_item in [1,2])

func has_paper(i):
    if i==0:return fire_paper or item>0
    if i==1:return has_leaf or held_leaf_item>0
    return sound_paper_stock>0 or has_sound_chime or has_school_sound_craft

func slot_kind(slot):
    match slot:
        1:return ["firepaper" if fire_paper else "","lamp","moth","skylamp","fire_swallow"][item]
        2:return ["leaf" if has_leaf else "","mini_boat","mini_pad","scissors"][held_leaf_item]
        3:return "oar" if has_oar else ""
        4:
            if has_school_sound_craft:return school_sound_craft_kind
            if has_sound_chime:return "sound_chime"
            if sound_paper_stock>0:return "sound_paper"
            return ""
    return ""

func held_item_kind()->String:
    return slot_kind(equipped)

func equip(slot):
    if state not in ["free","in_boat"] or slot_kind(slot)=="":return
    equipped=0 if equipped==slot else slot
    if slot==1:page_idx=0
    elif slot==2:page_idx=1
    elif slot==4:page_idx=2
    refresh_light_state()
    play("sfx_ui_card_equip",-6.5,1.04 if equipped!=0 else .94)

func boat_dock_x()->float:
    return 2.22 if pads_in_water==0 else 2.96

func boat_dock_pos(far:bool=false)->Vector3:
    var bx:float=boat_x if boat_in_water else boat_dock_x()
    return Vector3(bx,-.014,-12.95 if far else (-3.02 if bx<2.5 else -2.86))

func _combined_local_aabb(node:Node3D,stop_root:Node3D)->AABB:
    var out:=AABB()
    var has_any:=false
    for mi in art_meshes(node):
        if mi.mesh==null:continue
        var a:AABB=mi.mesh.get_aabb()
        var xf:Transform3D=Transform3D.IDENTITY
        var cur:Node=mi
        while cur!=null and cur!=stop_root:
            if cur is Node3D:
                xf=(cur as Node3D).transform*xf
            cur=cur.get_parent()
        for ix in 2:
            for iy in 2:
                for iz in 2:
                    var pt:=xf*Vector3(a.position.x+a.size.x*ix,a.position.y+a.size.y*iy,a.position.z+a.size.z*iz)
                    if not has_any:
                        out=AABB(pt,Vector3.ZERO)
                        has_any=true
                    else:
                        out=out.expand(pt)
    return out

func build_workbench_3d_asset(archetype:String,prop:String)->Node3D:
    var wrapper:=Node3D.new()
    wrapper.name="BlenderOrigami_"+archetype
    var raw:Node3D=null
    var target_span:=0.52
    var is_water:=(prop=="wood")
    match archetype:
        "wood_scissors":
            raw=put("PaperScissors",O,1.,wrapper)
            target_span=0.58
            is_water=true
        "wood_pad","wood_shelter","wood_walker":
            raw=put("LilyPad",O,1.,wrapper)
            target_span=0.54
            is_water=true
        "wood_boat","wood_glider":
            raw=put("PaperBoat",O,1.,wrapper)
            target_span=0.60
            is_water=true
        "fire_lantern":
            raw=put("SkyLamp",O,1.,wrapper)
            target_span=0.50
            is_water=false
        "fire_moth","fire_swallow","fire_dragon","sound_frog","sound_moth","sound_chime","sound_bird":
            raw=Node3D.new()
            raw.name="OrigamiBird_"+archetype
            wrapper.add_child(raw)
            put("Body",O,1.,raw)
            put("Wing0",O,1.,raw)
            put("Wing2",O,1.,raw)
            target_span=0.54
            is_water=false
        "fire_handlamp":
            raw=put("HandLamp",O,1.,wrapper)
            target_span=0.50
            is_water=false
        _:
            if prop=="sound":
                raw=Node3D.new()
                raw.name="OrigamiSoundBell"
                wrapper.add_child(raw)
                put("Body",O,1.,raw)
                put("Wing0",O,1.,raw)
                put("Wing2",O,1.,raw)
                target_span=0.52
                is_water=false
            else:
                raw=put("PaperBoat" if is_water else "HandLamp",O,1.,wrapper)
                target_span=0.54
    if raw==null:
        wrapper.queue_free()
        return null
    if is_water:
        water_tint(raw)
        # Ensure crisp bright celadon matte paper under tabletop overhead light (never dark silhouette)
        for mi in art_meshes(raw):
            for s in mi.mesh.get_surface_count():
                var om=mi.get_surface_override_material(s)
                if om is StandardMaterial3D:
                    om.cull_mode=BaseMaterial3D.CULL_DISABLED
                    om.roughness=0.82
                    om.albedo_color=om.albedo_color.lightened(0.14)
    elif prop=="sound":
        for mi in art_meshes(raw):
            for s in mi.mesh.get_surface_count():
                var sm:=StandardMaterial3D.new()
                sm.albedo_color=Color("#ece6f8") if s%2==0 else Color("#c9bde6")
                sm.emission_enabled=true
                sm.emission=Color("#b2a4e2")
                sm.emission_energy_multiplier=0.45
                sm.roughness=0.80
                sm.cull_mode=BaseMaterial3D.CULL_DISABLED
                mi.set_surface_override_material(s,sm)
        var s_glow:OmniLight3D=bulb(Vector3(0,0.18,0),Color("cfc2f8"),0.85,1.8,wrapper)
        s_glow.omni_attenuation=0.72
    else:
        var warm_glow:OmniLight3D=bulb(Vector3(0,0.18,0),GOLD,0.75,1.8,wrapper)
        warm_glow.omni_attenuation=0.72
    if archetype=="wood_scissors":
        # Present user's Blender 11_Origami_Scissors angled gracefully toward the bench lens
        raw.rotation=Vector3(-0.34,0.35,0.0)
    elif archetype=="wood_boat":
        raw.rotation=Vector3(0.0,0.42,0.0)
    var aabb:=_combined_local_aabb(raw,wrapper)
    var max_dim:=maxf(0.001,maxf(aabb.size.x,maxf(aabb.size.y,aabb.size.z)))
    var sc:=target_span/max_dim
    raw.scale*=sc
    var c:=aabb.get_center()
    raw.position=Vector3(-c.x,-aabb.position.y,-c.z)*sc
    if archetype=="wood_scissors":
        raw.position.y+=0.055
    return wrapper

func journal(i,unlock=false):
    var was_open=book_open
    if not book_open:previous_mouse=Input.mouse_mode
    book_open=true
    page_idx=i
    reveal=0. if unlock else 1.
    flash=0.
    remaining=0.
    if not auto:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    if unlock:soundscape.play_manual_unlock(i==1)
    elif was_open:play("sfx_journal_flip",-6.5,1.0)
    else:play("sfx_journal_open",-6.0,1.0)
    log_event(("learn_" if unlock else "journal_")+str(i))

func close_book():
    book_open=false
    if reveal>=1.:unread[page_idx]=false
    remaining=0.
    reveal=1.
    if _journal_from_bench:
        _journal_from_bench=false
        workbench.ui.visible=true
        Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    elif not auto and not qa_ch1_mode:
        Input.mouse_mode=previous_mouse
    play("sfx_journal_close",-6.5,1.0)

func learn(i):
    manuals[i]=true
    unread[i]=true
    journal(i,true)

func store_sheet(i):
    if i==0:fire_paper=true
    else:leaf_stock+=1
    soundscape.play_paper_reward(i==1)
    if not discovered[i]:
        flash=3.6
        flash_page=i
        unread[i]=true
    else:say("已收入背包  ·  青溪阔叶纸 × "+str(leaf_stock) if i else "已收入背包  ·  暖焰原纸",1.6)
    discovered[i]=true
    page_idx=i
    log_event("stored_"+str(i))

func table_hint(is_water,where):
    var i=int(is_water)
    var name=kind_title(slot_kind(i+1))
    if not manuals[i]:
        return "铺上"+where+"自由折纸（寻获"+("《溪叶说明书》" if i else "《暖焰说明书》")+"解锁折谱）"
    if (held_leaf_item if i else item)>0:return "将【"+name+"】摊平在"+where+"重折   /   R"
    return "从背包取出【"+name+"】铺上"+where+"折纸"

func kind_title(k:String)->String:
    match k:
        "lamp":return "手提六角纸灯笼"
        "skylamp":return "暖月孔明灯"
        "leaf":return "青溪阔叶木纸"
        "firepaper":return "暖焰原纸"
        "moth":return ISSUES[2]
        "fire_swallow":return "破藤火燕"
        "mini_boat":return "折纸乌篷小船"
        "mini_pad":return "瓦楞荷叶浮垫"
        "scissors":return "锋利叶脉剪刀"
        "oar":return "树枝船桨"
        "sound_paper":return "残响声纸"
        "sound_chime":return school_sound_craft_name if (has_school_sound_craft and school_sound_craft_name!="") else "共鸣纸风铃"
        "sound_bird":return "传声纸雀"
        "sound_frog":return "鸣铃声蛙"
    return ""

func held_item_title()->String:
    return kind_title(held_item_kind())

func nearest_place_surface()->Dictionary:
    var p=pawn.position
    var surfaces=[
        {"name":"折纸茶几","center":TABLE,"spot":TABLE,"range":1.45,"base_y":0.},
        {"name":"手作书桌","center":writing_top,"spot":writing_top+Vector3(-.407,0,.078),"range":1.48,"base_y":0.},
        {"name":"床头边柜","center":cubby_top,"spot":cubby_top,"range":1.48,"base_y":2.62},
        {"name":"河岸石台","center":STONE,"spot":STONE+Vector3(-.26,.003,.16),"range":1.88,"base_y":0.},
        {"name":"青石草稿台","center":LEAF_BENCH_POS,"spot":LEAF_BENCH_POS+Vector3(.31,.003,-.14),"range":1.88,"base_y":0.},
    ]
    var best={}
    var best_d=INF
    for s in surfaces:
        if absf(p.y-float(s.base_y))>.55:continue
        var d:float=flat(s.center)
        if d<float(s.range) and d<best_d:
            best_d=d
            best=s
    return best

func put_down_short_label()->String:
    var surf=nearest_place_surface()
    if not surf.is_empty():return "放到"+String(surf.name)
    return "放到地上"

func item_rest_y_offset(k:String)->float:
    # Lowest imported vertex at the final prop scale and orientation.
    match k:
        "lamp":return .292
        "skylamp":return .237
        "oar":return .0279912
        "leaf":return .0060531
        "mini_boat":return .0020369
        "mini_pad":return 0.
        "scissors":return .0117001
    return .01

func spawn_world_item_mesh(k:String)->Dictionary:
    var mesh_id="HandLamp"
    var sc=1.0
    var has_glow=false
    match k:
        "lamp":mesh_id="HandLamp";sc=1.0;has_glow=true
        "skylamp":mesh_id="SkyLamp";sc=1.0;has_glow=true
        "leaf":mesh_id="BigLeaf";sc=1.
        "moth","fire_swallow":mesh_id="Body";has_glow=true
        "mini_boat":mesh_id="PaperBoat";sc=.34
        "mini_pad":mesh_id="LilyPad";sc=.25
        "scissors":mesh_id="PaperScissors";sc=.82
        "oar":mesh_id="PaperBranch";sc=.96
    var node=books.card(self,O,Vector3(.251,.005,.199),books.warm) if k=="firepaper" else put(mesh_id,O,sc)
    if k in ["moth","fire_swallow"]:
        for wing in ["Wing0","Wing2"]:put(wing,O,1.,node)
    if k in ["mini_boat","mini_pad","scissors","leaf"]:water_tint(node)
    if white:white_art(node)
    var l_node:OmniLight3D=null
    if has_glow:
        l_node=bulb(O,GOLD,.68,5.8,node)
        l_node.omni_attenuation=.65
    return {"kind":k,"title":kind_title(k),"node":node,"bulb":l_node}

func current_held_world_pos(k:String)->Vector3:
    match k:
        "lamp":return home_lamp.position
        "skylamp":return skylantern.position
        "leaf":return held_leaf.position
        "moth","fire_swallow":return moth.position
        "firepaper":return held_paper.position
        "mini_boat":return held_mini_boat.position
        "mini_pad":return held_mini_pad.position
        "scissors":return held_scissors.position
        "oar":return held_oar.position
    return pawn.position+UP*.78

func clear_held_kind(k:String)->void:
    match k:
        "lamp","skylamp","moth","fire_swallow":item=0
        "firepaper":fire_paper=false
        "leaf":leaf_stock-=1
        "mini_boat","mini_pad","scissors":held_leaf_item=0;leaf_item=0
        "oar":has_oar=false
    equipped=0
    refresh_light_state()

func grant_held_kind(k:String,swap_spot:Vector3=O,swap_surface:bool=false)->void:
    var slot=1 if k in ["lamp","moth","skylamp","firepaper","fire_swallow"] else (3 if k=="oar" else 2)
    if slot_kind(slot)!="" and (slot==1 or slot==3 or (held_leaf_item>0 and k!="leaf")):
        var old=slot_kind(slot)
        park_item_immediately(old,swap_spot,swap_surface)
        clear_held_kind(old)
    match k:
        "lamp","moth","skylamp","fire_swallow":item=["","lamp","moth","skylamp","fire_swallow"].find(k)
        "firepaper":fire_paper=true
        "leaf":leaf_stock+=1
        "mini_boat","mini_pad","scissors":
            held_leaf_item=["","mini_boat","mini_pad","scissors"].find(k)
            leaf_item=held_leaf_item
        "oar":has_oar=true
    equipped=slot
    refresh_light_state()

func park_item_immediately(k:String,spot:Vector3,on_surf:bool)->void:
    var d=spawn_world_item_mesh(k)
    d["pos"]=spot
    d["surface"]=on_surf
    var nd:Node3D=d.node
    nd.position=spot+UP*item_rest_y_offset(k)
    nd.rotation=Vector3(.03 if k=="oar" else 0.,actor.actor.rotation.y,0.)
    placed_items.append(d)

func refresh_light_state()->void:
    if item!=0:
        light=1. if equipped==1 else .38
        return
    for d in placed_items:
        if d.kind in ["lamp","skylamp"]:
            if pawn.position.distance_to(d.pos)<6.2:
                light=1.
                return
    light=0.

func active_lamp_world_pos()->Vector3:
    if item!=0:return pawn.position+UP*.65
    var best_p=pawn.position+UP*.65
    var best_d=INF
    for d in placed_items:
        if d.kind in ["lamp","skylamp"]:
            var dist=pawn.position.distance_to(d.pos)
            if dist<best_d:
                best_d=dist
                best_p=d.pos+UP*.35
    return best_p

func begin_put_down()->void:
    var k=held_item_kind()
    if k=="" or not pawn.is_on_floor() or jump_phase!=0 or state!="free":return
    var surf=nearest_place_surface()
    transfer_on_surface=not surf.is_empty()
    var count_near=0
    for existing in placed_items:
        if existing.pos.distance_to(surf.spot if transfer_on_surface else pawn.position)<.65:
            count_near+=1
    var ring_off=Vector3(cos(count_near*1.9),0,sin(count_near*1.9))*(.14*minf(count_near,3))
    if transfer_on_surface:
        transfer_to=surf.spot+ring_off
    else:
        var fwd=actor.actor.basis.z.normalized()
        var cand=pawn.position+fwd*.42+ring_off
        var ray=PhysicsRayQueryParameters3D.create(cand+UP*1.05,cand-UP*1.15,3,[pawn.get_rid()])
        var hit=get_world_3d().direct_space_state.intersect_ray(ray)
        var gy=hit.position.y if hit else pawn.position.y
        transfer_to=Vector3(cand.x,gy+.004,cand.z)
    transfer_from=current_held_world_pos(k)
    active_transfer=spawn_world_item_mesh(k)
    active_transfer["pos"]=transfer_to
    active_transfer["surface"]=transfer_on_surface
    active_transfer.node.position=transfer_from
    active_transfer.node.rotation=Vector3(0,actor.actor.rotation.y,0)
    clear_held_kind(k)
    enter("put_down")
    play("sfx_paper_touch",-9.5,.96)

func begin_pick_up(idx:int)->void:
    if idx<0 or idx>=placed_items.size() or not pawn.is_on_floor() or jump_phase!=0 or state!="free":return
    active_transfer=placed_items[idx]
    placed_items.remove_at(idx)
    transfer_from=active_transfer.node.position
    transfer_to=active_transfer.pos
    transfer_on_surface=bool(active_transfer.surface)
    enter("pick_up")
    play("sfx_paper_touch",-9.5,1.06)

func nearest_placed_item_idx(max_range:float=1.85)->int:
    var best_i=-1
    var best_d=max_range
    for i in placed_items.size():
        var d_xz=flat(placed_items[i].pos)
        var d_y=absf((pawn.position.y+.55)-placed_items[i].pos.y)
        if d_xz<best_d and d_y<1.35:
            best_d=d_xz
            best_i=i
    return best_i

func setup_audio():
    soundscape.setup(self)
    if entry>=3:soundscape.stinger_played["door"]=true
    if entry>=4:soundscape.stinger_played["lantern"]=true

func play(n,db=-5.,ratio=1.):
    soundscape.play(n,db,ratio)

func say(s,sec=4.1):
    message=s
    remaining=sec
    soundscape.play_dialogue_cue(seen)

func log_event(s):
    events.append({"s":snappedf(tm,.01),"action":s,"pos":[pawn.position.x,pawn.position.y,pawn.position.z],"item":item,"leaf_item":leaf_item})
    print("event ",s," ",snappedf(tm,.01)," ",pawn.position)

func enter(s):
    mouse_orbit=false
    state=s
    t=0.
    start=pawn.position
    start_yaw=actor.actor.rotation.y
    if s!="free":
        pawn.velocity=O
        jump_buffer=0.
        coyote=0.
    log_event(s)

func held(k):
    if auto:return keys.get(k,false)
    return Input.is_physical_key_pressed(k)

func press(k):
    if k==KEY_F9:
        white=not white
        for m in actor.actor.find_children("*","MeshInstance3D",true,false):m.material_override=clay if white else null
        for model in furniture.values():white_art(model)
        if sleep_body:white_art(sleep_body)
        white_art(quilt)
        for d in placed_items:white_art(d.node)
        log_event("White "+str(white))
        return
    if k==KEY_F1:ui.visible=not ui.visible
    if k==KEY_F5 and not auto:
        get_tree().reload_current_scene()
        return
    if book_open:
        if k in [KEY_TAB,KEY_B,KEY_ESCAPE]:close_book()
        elif k in [KEY_1,KEY_2,KEY_3]:journal(k-KEY_1)
        elif k==KEY_LEFT:journal((page_idx+2)%3)
        elif k==KEY_RIGHT:journal((page_idx+1)%3)
        return
    if state=="workbench":return
    if state=="dialogue":
        if k in [KEY_E,KEY_SPACE,KEY_ENTER]:
            advance_dialogue()
        elif k==KEY_ESCAPE:
            end_dialogue()
        return
    if state=="free" and k in [KEY_B,KEY_TAB] and jump_phase==0 and pawn.is_on_floor():
        journal(page_idx)
        return
    if k==KEY_ESCAPE:
        if state in ["peek","bend"]:
            weight=1. if state=="peek" else minf(1.,t/.86)
            enter("undo")
            play("sfx_paper_undo",-5.0,1.0)
            return
        if state in ["paper","unseal"]:
            equipped=restore_slot
            refresh_light_state()
            actor.actor.position=O
            form.hide();ghost.hide();leaf_ghost.hide()
            enter("free")
            return
        Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
        return
    if state=="wake":return
    if state=="paper":
        if k in [KEY_1,KEY_2,KEY_3]:
            chosen=k-KEY_1
            tip=PAD[chosen]
            play("sfx_paper_touch",-7.5,rand(.97,1.05))
        if k==KEY_R:
            tip=PAD[0]
            chosen=0
        if k==KEY_SPACE:
            turn=wrapf(ANGLES[chosen]-2.1293,-PI,PI)
            enter("bend")
            play("sfx_paper_bend",-4.0,1.0)
        return
    if k==KEY_R and state in ["peek","bend"]:
        weight=1. if state=="peek" else minf(1.,t/.86)
        enter("undo")
        play("sfx_paper_undo",-5.0,1.0)
        return
    if k==KEY_SPACE and state=="peek":
        pop_sounded=false
        enter("iron")
        play("sfx_paper_crease_iron",-3.0,1.0)
        return
    if state=="in_boat":
        if k in [KEY_1,KEY_2,KEY_3]:
            equip(k-KEY_1+1)
            return
        if k in [KEY_SPACE,KEY_S]:
            pawn.position=Vector3(1.55,.66,-14.85) if boat_at_far else Vector3(2.22,.05,-1.65)
            actor.actor.rotation=Vector3(0,PI if boat_at_far else 0.,0)
            actor.rig.reset_bone_poses()
            actor.choose(Hero.IDLE)
            play("sfx_jump_land_wood",-6.5,1.02)
            enter("free")
            return
        if k in [KEY_W,KEY_E]:
            if has_oar:
                sail_mode="boat"
                sail_from=boat_dock_pos(boat_at_far)
                sail_to=boat_dock_pos(not boat_at_far)
                remaining=0.
                equipped=3
                enter("sail")
                soundscape.play_oar_stroke()
                soundscape.trigger_stinger("river",.25)
            else:
                boat_rock=1.0
                play("sfx_hint_water",-5.5,.94)
                say("没有树枝船桨，纸船只能在原地轻轻晃动……按 Space 下船去阔叶树旁剪根细枝作桨吧。",4.4)
            return
        return
    if state!="free":return
    if k==KEY_SPACE and cue!="release":
        jump_buffer=.12
        return
    if jump_phase!=0 or not pawn.is_on_floor():return
    if k in [KEY_1,KEY_2,KEY_3,KEY_4]:
        if k==KEY_4 and not discovered[2]:return
        equip(k-KEY_1+1)
        return
    if k in [KEY_C,KEY_CTRL]:
        crouch=not crouch
        play("sfx_paper_touch",-11.5,.94 if crouch else 1.08)
        log_event("crouch_"+str(crouch))
        return
    if k==KEY_G:
        begin_put_down()
        return
    if k==KEY_R:
        if has_paper(1) and flat(LEAF_BENCH_POS)<1.88:work(LEAF_BENCH_POS)
        elif has_paper(0) and pawn.position.y<.32 and (flat(STONE)<1.84 or flat(TABLE)<1.6):
            work(STONE if flat(STONE)<1.84 else TABLE)
        return
    if k!=KEY_E and not (k==KEY_SPACE and cue=="release"):return
    match cue:
        "pickup_placed":
            begin_pick_up(pickup_candidate_idx)
        "mirror":
            seen=true
            enter("mirror")
            say("连楼梯和镜框都是纸折的……只有镜子里的我，还是真人。",5.2)
        "door":open_door()
        "fire_manual":learn(0)
        "leaf_manual":learn(1)
        "fire":
            equipped=0
            crouch=false
            remaining=0.
            enter("gather")
            play("sfx_gather_fire_wisps",-4.5,1.0)
        "refold":work(STONE if flat(STONE)<1.93 else TABLE)
        "release":
            equipped=0
            enter("fly")
            stage=4
            item=0
            refresh_light_state()
            fold_from=skylantern.position
            play("sfx_gather_fire_wisps",-7.0,.92)
            soundscape.trigger_stinger("lantern")
            remaining=0.
        "pluck_leaf":
            flash=0.
            remaining=0.
            plucked=false
            equipped=0
            leaf_goal=next_leaf_world_pos()
            enter("pluck_leaf")
            play("sfx_paper_touch",-9.0,1.02)
        "cut_branch":
            remaining=0.
            enter("cut_branch")
            play("sfx_paper_touch",-9.0,1.06)
        "fold_leaf":
            work(LEAF_BENCH_POS)
        "put_in_water":
            equipped=0
            inflate_kind=held_leaf_item
            held_leaf_item=0
            leaf_item=inflate_kind
            inflate_from=pawn.position+Vector3(0,.82,-.24)
            if inflate_kind==1:
                boat_x=boat_dock_x()
                inflate_to=boat_dock_pos(false)
            else:
                if boat_in_water and not boat_at_far and boat_x<2.5:
                    boat_x=2.96
                    paper_boat.position=boat_dock_pos(false)
                inflate_to=lily_pads[pads_in_water][1]
            remaining=0.
            enter("inflate_water")
            play("sfx_paper_touch",-8.0,1.08)
        "board_boat":
            remaining=0.
            boat_rock=0.45
            if has_oar:
                equipped=3
                say("已登上折纸乌篷小船！按 W / E 划桨渡河，按 Space 下船。",3.6)
            else:
                say("已登上折纸乌篷小船，但缺少树枝船桨划不动溪水……按 Space 下船，用青溪阔叶纸折把叶脉剪刀去树上剪枝作桨吧。",4.8)
            enter("in_boat")
            play("sfx_jump_land_wood",-7.0,.92)
        "paddle_raft":
            sail_mode="raft"
            sail_from=Vector3(PAD_X,LOTUS_LINE,-12.42 if raft_at_far else -2.62)
            sail_to=Vector3(PAD_X,LOTUS_LINE,-2.62 if raft_at_far else -12.42)
            remaining=0.
            equipped=3
            enter("sail")
            soundscape.play_oar_stroke()
            soundscape.trigger_stinger("river",.25)
        "raft_no_oar":
            play("sfx_hint_water",-5.5,1.0)
            say("当前溪面已铺 "+str(pads_in_water)+"/"+str(PAD_COUNT)+" 片浮叶——可继续摘叶铺齐 6 片浮桥踏叶过河，或折叶脉剪刀剪枝撑筏过河。",5.0)
        "ring_gate_bell":
            trigger_gate_bell()
        "talk_npc":
            if talk_candidate_npc!=null:
                trigger_npc_dialogue(talk_candidate_npc)
        "knock_door":
            trigger_knock_door()
        "clear_tower_vines":
            trigger_tower_vines()
        "ring_tower_bell":
            trigger_tower_bell()
        "pickup_sound_paper":
            trigger_pickup_sound_paper()
        "fold_annex_2f":
            work_town_bench(ANNEX_2F_BENCH,"annex_2f","sound","")
        "hang_morning_chime":
            trigger_hang_morning_chime()
        "inspect_roof_lamp":
            trigger_roof_lamp()
        "pickup_swallow_journal":
            trigger_pickup_swallow_journal()
        "fold_annex_3f":
            work_town_bench(ANNEX_3F_BENCH,"annex_3f","fire","plane")
        "launch_fire_swallow":
            trigger_launch_fire_swallow()
        "inspect_school_desk":
            trigger_school_desk()
        "resonate_school_desk":
            trigger_resonate_school_desk()
        "inspect_school_violin":
            trigger_school_violin()
        "fold_school_table":
            work_town_bench(SCHOOL_ROUND_TABLE,"school_table","sound","sound_chime")
        "inspect_school_table":
            trigger_school_table()
        "inspect_school_vine":
            trigger_school_vine()
        "inspect_north_arch":
            trigger_north_arch()

func flat(p):
    return (p-pawn.position).slide(UP).length()

func open_door():
    if door_gap<=0.:
        door_gap=.001
        play("sfx_door_latch_open",-4.0,1.0)
        soundscape.trigger_stinger("door",.45)
        log_event("door")

func _unhandled_input(e):
    if auto or audit or qa_ch1_mode:return
    if state=="workbench" and not book_open:return
    if e is InputEventKey and e.pressed and not e.echo:press(e.physical_keycode)
    if book_open and not (e is InputEventMouseButton):return
    if e is InputEventMouseButton and e.pressed:
        if state=="dialogue":
            if e.button_index==MOUSE_BUTTON_LEFT:
                advance_dialogue()
            return
        if e.button_index==MOUSE_BUTTON_LEFT and ui.visible and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and ui.click(e.position):return
        if book_open:return
        if e.button_index==MOUSE_BUTTON_LEFT:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
        if e.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:reach=clampf(reach+(.29 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -.29),1.5,5.5)
    if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
        if state in ["free","in_boat"]:
            if not arrived:wide=0.
            mouse_orbit=true
            yaw-=e.relative.x*.0034
            pitch=clampf(pitch+e.relative.y*.0026,-.835,1.078)
        elif state=="paper":tip=(tip+e.relative*.00042).clamp(Vector2(-.2,-.2),Vector2(.2,.2))

func interact(k,s,p):
    cue=k
    hint=s
    action_point=p

func p_inside():return pawn.position.z>12.08 and absf(pawn.position.x)<4.65

func on_lotus_pad()->bool:
    for i in pads_in_water:
        if pawn.position.distance_to(lily_pads[i][1])<.88:return true
    return false

func foot_surface()->String:
    if on_lotus_pad():return "lotus"
    if p_inside() or (absf(pawn.position.x+3.45)<1.05 and pawn.position.z>11.05 and pawn.position.z<12.15) or (absf(pawn.position.x-2.25)<.62 and pawn.position.z>-2.38 and pawn.position.z<.12):
        return "wood"
    return "grass"

func cues():
    cue=""
    hint=""
    pickup_candidate_idx=-1
    talk_candidate_npc=null
    knock_candidate_door={}
    if state!="free" or book_open or jump_phase!=0 or not pawn.is_on_floor():return
    # FIX BUG #6: Dropped items (especially Hand Lantern!) ALWAYS take priority when standing right beside them,
    # so Chapter 2 door/vine/NPC triggers NEVER block picking the lantern back up!
    pickup_candidate_idx=nearest_placed_item_idx(1.85)
    if pickup_candidate_idx>=0 and (held_item_kind()=="" or flat(placed_items[pickup_candidate_idx].pos)<1.35):
        var pi_top:Dictionary=placed_items[pickup_candidate_idx]
        interact("pickup_placed","拿起"+String(pi_top.title),pi_top.node.position+UP*.14)
        return
    # Chapter 2 Town Interactions (100% Manifest-Driven, Spoiler-Free!)
    if town_gate_bell and flat(town_gate_bell.global_position)<2.85 and absf(pawn.position.y-3.0)<2.4:
        interact("ring_gate_bell","摇响门前树上铜铃" if not town_gate_open else "再摇一次树上铜铃",town_gate_bell.global_position-UP*.35)
        return
    # Bell Tower Upper Belfry Ringing Rope (y ~ 19.62)
    var belf_pt:Vector3=_mvec("tower_belfry_ring",Vector3(8.215,19.62,-80.56))
    if pawn.position.y>18.6 and flat(belf_pt)<2.9:
        if town_vines_cleared:
            interact("ring_tower_bell","拉响白色钟楼大钟" if not town_dawn else "再次拉响晨钟",belf_pt+UP*1.15)
            return
    # Rooftop Balcony West Opening -> Launch Fire Swallow ("破藤火燕") across to Bell Tower Belfry!
    var balc_pt:Vector3=_mvec("sky_balcony_launch",Vector3(10.95,19.62,-80.55))
    if pawn.position.y>18.6 and not town_vines_cleared and flat(balc_pt)<2.5:
        if item==4:
            interact("launch_fire_swallow","放飞【破藤火燕】烧退钟楼黑藤",balc_pt+UP*1.25)
            return
        elif not fire_swallow_unlocked:
            interact("clear_tower_vines","查看缠住钟楼上层窗洞的藤蔓",balc_pt+UP*1.25)
            return
    # 3F Skylight Attic Stone Workbench (y ~ 16.58)
    if pawn.position.y>15.8 and pawn.position.y<18.8 and flat(ANNEX_3F_BENCH)<2.25:
        if fire_swallow_unlocked and not town_vines_cleared:
            interact("fold_annex_3f","在天窗石案折出【破藤火燕】",ANNEX_3F_BENCH+UP*.16)
        else:
            interact("clear_tower_vines","查看天窗下的折纸石案",ANNEX_3F_BENCH+UP*.16)
        return
    # Connected Roof B09 Chimney Half-Charred Journal & 《破藤火燕》 diagram!
    var rj_pt:Vector3=_mvec("roof_journal",Vector3(18.30,15.465,-76.92))
    if not fire_swallow_unlocked and pawn.position.y>14.5 and pawn.position.y<17.2 and flat(rj_pt)<2.4:
        interact("pickup_swallow_journal","拾取烟囱旁的半焦手札与折谱",rj_pt+UP*.22)
        return
    # South Bay Roof Overturned Kerosene Lamp clue
    var rl_pt:Vector3=_mvec("roof_lamp",Vector3(14.40,18.57,-73.85))
    if not annex_lamp_inspected and pawn.position.y>17.6 and pawn.position.y<19.5 and flat(rl_pt)<2.3:
        interact("inspect_roof_lamp","查看打翻的煤油纸灯与日历碎页",rl_pt+UP*.28)
        return
    # Skylight Building 2F Workbench & First Sound Paper + 3-Chime Resonance Bar (y ~ 13.38)
    var chime_pt:Vector3=_mvec("sky_2f_chime_rack",Vector3(10.95,15.03,-75.65))
    if pawn.position.y>12.6 and pawn.position.y<15.8:
        if sound_paper_stock==0 and not has_sound_chime and not annex_2f_unlocked and flat(ANNEX_2F_BENCH)<2.25:
            interact("pickup_sound_paper","拾取桌上破碎的纸铃残片",ANNEX_2F_BENCH+UP*.16)
            return
        elif sound_paper_stock>0 and flat(ANNEX_2F_BENCH)<2.25:
            interact("fold_annex_2f","在修补台试折【残响声属性原纸】",ANNEX_2F_BENCH+UP*.16)
            return
        elif not annex_2f_unlocked and flat(chime_pt)<2.35:
            if has_sound_chime:
                interact("hang_morning_chime","将【残响早钟纸铃】挂上三钟架",chime_pt)
            else:
                interact("hang_morning_chime","查看墙上缺了一枚的三铃木架",chime_pt)
            return
    # Bell Tower Ground Front Door (sealed by Dark Vines until Fire Swallow clears them; ZERO Tally Wall!)
    var tg_door:Vector3=_mvec("tower_ground_door",Vector3(7.965,10.18,-77.43))
    var tg_ring:Vector3=_mvec("tower_ground_ring",Vector3(8.215,10.18,-80.56))
    if pawn.position.z<-72.0 and pawn.position.y>9.3 and pawn.position.y<12.4:
        if not town_vines_cleared and flat(tg_door)<2.6:
            interact("clear_tower_vines","查看堵住钟楼大门的藤蔓",tg_door+UP*1.25)
            return
        elif town_vines_cleared and flat(tg_ring)<2.4:
            interact("ring_tower_bell","拉响白色钟楼大钟" if not town_dawn else "再次拉响晨钟",tg_ring+UP*1.25)
            return
    # Borrowed Era 4 Summit School: Closed & Knockable during Eternal Night; Open & Explorable at Dawn!
    var sch_door:Vector3=_mvec("school_door",Vector3(-0.92,12.74,-88.31))
    if not town_dawn and pawn.position.y>11.8 and flat(sch_door)<2.5:
        knock_candidate_door={
            "id":"school_front",
            "label":"山顶学堂木门",
            "night":"咚、咚……学堂大门从里面扣着，窗户暗暗的，没有人应门。",
            "dawn":"学堂木门已经推开了，可以直接走进去看看。",
        }
        interact("knock_door","敲门 · 山顶学堂木门",sch_door+UP*1.25)
        return
    if town_dawn and pawn.position.y>11.8:
        var sch_desk:Vector3=_mvec("school_mark_desk",Vector3(3.58,13.50,-92.36))
        var sch_vio:Vector3=_mvec("school_bookcart_violin",Vector3(2.83,13.10,-89.47))
        var sch_tbl:Vector3=SCHOOL_ROUND_TABLE
        var sch_vine:Vector3=_mvec("school_burnt_vine",Vector3(4.48,13.70,-95.78))
        if not school_violin_inspected and flat(sch_vio)<1.95:
            interact("inspect_school_violin","拾取并展开书车下层的纸折小提琴",sch_vio+UP*.12)
            return
        elif flat(sch_desk)<2.05 and not school_corner_found and has_school_sound_craft:
            var sc_lbl:String=school_sound_craft_name if school_sound_craft_name!="" else "共鸣纸风铃"
            interact("resonate_school_desk","摇响【%s】唤出课桌下的小狗 Corner"%sc_lbl,sch_desk+UP*.16)
            return
        elif flat(sch_vine)<2.25:
            interact("inspect_school_vine","查看后窗台上的焦黑藤蔓残迹",sch_vine+UP*.10)
            return
        elif npc_corner!=null and npc_corner.visible and flat(npc_corner.global_position)<1.65:
            talk_candidate_npc=npc_corner
            interact("talk_npc","与【%s】对话"%npc_corner.display_name,npc_corner.world_head_pos()+UP*.14)
            return
        elif flat(sch_tbl)<1.95:
            if manuals[2] or sound_paper_stock>0:
                interact("fold_school_table","在活动圆桌折制【声属性共鸣折纸】",sch_tbl+UP*.14)
            else:
                interact("inspect_school_table","查看活动圆桌上的手绘乐谱",sch_tbl+UP*.14)
            return
        elif flat(sch_desk)<1.95 and not school_corner_found:
            interact("inspect_school_desk","查看 Mark 的课桌与桌底动静",sch_desk+UP*.16)
            return
        elif flat(sch_desk)<1.75 and (npc_corner==null or not npc_corner.visible or flat(npc_corner.global_position)>1.65):
            interact("inspect_school_desk","查看 Mark 的课桌抽屉",sch_desk+UP*.16)
            return
    # North Forest Exit Archway cleanly behind School (Chapter 3 entrance!)
    var n_arch:Vector3=_mvec("north_arch",Vector3(6.25,12.73,-110.50))
    if pawn.position.z<-102.0 and flat(n_arch)<3.8:
        interact("inspect_north_arch","望向镇后山口外的密林小道",n_arch+UP*1.4)
        return
    # Visible Town Paper NPCs (Gatekeeper after bell; Twins & Mark ONLY after Dawn!)
    if pawn.position.z<-28.0:
        var near_npc:Node3D=null
        var best_nd:=2.75
        for npc in town_npcs:
            if not is_instance_valid(npc) or not npc.visible:continue
            var nd:float=flat(npc.global_position)
            if nd<best_nd and absf(pawn.position.y-npc.global_position.y)<1.8:
                best_nd=nd
                near_npc=npc
        if near_npc!=null:
            talk_candidate_npc=near_npc
            interact("talk_npc","与【%s】对话"%near_npc.display_name,near_npc.world_head_pos()+UP*.18)
            return
        # FIX BUG #3: Knockable resident doors throughout town ("没有人开门，大家都在沉睡")!
        var best_kd:Dictionary={}
        var best_kdist:=2.15
        for kd in town_knock_doors:
            var kp_arr=kd.get("pos",[0,0,0])
            var kp:=Vector3(float(kp_arr[0]),float(kp_arr[1]),float(kp_arr[2]))
            var kdist:float=flat(kp)
            if kdist<best_kdist and absf(pawn.position.y-kp.y)<1.45:
                best_kdist=kdist
                best_kd=kd
        if not best_kd.is_empty():
            knock_candidate_door=best_kd
            var dp_arr=best_kd.get("door_pt",best_kd.get("pos",[0,0,0]))
            var dp:=Vector3(float(dp_arr[0]),float(dp_arr[1]),float(dp_arr[2]))
            interact("knock_door","敲门 · "+String(best_kd.get("label","木门")),dp)
            return
    if flat(MIRROR)<1.24 and p_inside() and absf(pawn.position.y-.72)<.18:interact("mirror","端详镜子",MIRROR+UP*1.43)
    elif pawn.position.y<.35 and p_inside() and not manuals[0] and flat(books.FIRE_POS)<1.44 and pawn.position.x>-.08:
        interact("fire_manual","阅读并收录《暖焰折纸说明书》",books.FIRE_POS+UP*.1)
    elif pawn.position.y<.35 and flat(FIRE)<1.45 and day==0. and not has_paper(0) and p_inside() and not placed_items.any(func(d):return d.kind in ["lamp","moth","skylamp","firepaper"]):
        interact("fire","收集一簇【暖焰原纸】（存入背包）",Vector3(-1.15,.78,12.56))
    elif has_paper(0) and pawn.position.y<.35 and flat(TABLE)<1.6 and p_inside():
        interact("refold",table_hint(false,"茶几"),TABLE+UP*.19)
    elif not manuals[1] and flat(books.LEAF_POS)<1.19 and pawn.position.x<1.77:
        interact("leaf_manual","阅读并收录《溪叶折纸说明书》",books.LEAF_POS+UP*.1)
    elif pawn.position.y<.39 and flat(DOOR)<1.63 and door_gap<.01:interact("door","推开门",DOOR+UP*1.31)
    elif equipped==2 and held_leaf_item in [1,2] and flat(Vector3(2.28,0,-1.55))<1.85 and ((held_leaf_item==1 and not boat_in_water) or (held_leaf_item==2 and pads_in_water<PAD_COUNT)):
        if held_leaf_item==1:interact("put_in_water","将折纸乌篷小船放入溪水（吸水膨胀）",boat_dock_pos(false)+UP*.22)
        else:interact("put_in_water","将瓦楞荷叶浮垫投入溪水（吸水舒展 "+str(pads_in_water+1)+"/"+str(PAD_COUNT)+"）",lily_pads[pads_in_water][1]+UP*.18)
    elif equipped==2 and held_leaf_item==3 and not has_oar and flat(LEAF_TREE_POS+BRANCH_SOCKET)<2.32:
        interact("cut_branch","用锋利叶脉剪刀剪下细树枝（作船桨）",LEAF_TREE_POS+BRANCH_SOCKET)
    elif boat_in_water and ((not boat_at_far and flat(paper_boat.position)<2.35) or (boat_at_far and flat(paper_boat.position)<3.55)):
        if has_oar:interact("board_boat","登上乌篷小船返回北岸" if boat_at_far else "登上乌篷小船（持桨可划渡）",paper_boat.position+UP*.42)
        else:interact("board_boat","登上乌篷小船（缺少船桨）",paper_boat.position+UP*.42)
    elif pads_in_water>=1 and pads_in_water<PAD_COUNT and ((not raft_at_far and flat(Vector3(2.22,0,-1.85))<2.05) or (raft_at_far and flat(Vector3(1.6,0,-14.2))<2.85)):
        if has_oar:interact("paddle_raft","持树枝撑划浮叶返回北岸" if raft_at_far else "持树枝撑划单片浮叶筏渡河",lily_pads[0][0].position+UP*.22)
        else:interact("raft_no_oar","查看浮叶（已铺 "+str(pads_in_water)+"/"+str(PAD_COUNT)+"：续铺 6 片踏叶过河，或折剪剪枝撑筏）",lily_pads[0][0].position+UP*.22)
    elif leaves_remaining()>0 and (light>0. or day>.1) and flat(LEAF_TREE_POS+Vector3(-.75,0,-.2))<1.9 and (not has_paper(1) or pawn.position.x>2.82 or pawn.position.z>3.11):
        interact("pluck_leaf","摘取【青溪阔叶纸】（存入背包）",next_leaf_world_pos())
    elif has_paper(1) and flat(LEAF_BENCH_POS)<1.88:
        interact("fold_leaf",table_hint(true,"草稿台"),LEAF_BENCH_POS+UP*.12)
    elif has_paper(0) and flat(STONE)<1.84:
        if item==3 and equipped==1:interact("release","放飞孔明灯   /   R  重折",STONE+UP*.21)
        else:interact("refold",table_hint(false,"石台"),STONE+UP*.21)
    elif pickup_candidate_idx>=0:
        var pi2:Dictionary=placed_items[pickup_candidate_idx]
        interact("pickup_placed","拿起"+String(pi2.title),pi2.node.position+UP*.08)

func axis(a,b):return float(held(b))-float(held(a))

var last_foot_lock=false
var step_lift=0.

func tread(pos,uphill):
    if uphill==Vector3.LEFT:return .72+.19*clampi(ceili((2.88-pos.x)/.323),0,10)
    if uphill==Vector3.FORWARD:return .24*clampi(ceili((14.38-pos.z)*3./1.06),0,3)
    return .033*clampi(ceili((pos.z-11.097)/.277),0,3)

func ground_stairs(uphill,dt):
    var targets=[]
    var lowest=1.
    for side in [".L",".R"]:
        var heel=actor.rig.to_global(hands.pos("DEF-Foot"+side).origin)
        var toe=actor.rig.to_global(hands.pos("DEF-Toes"+side).origin)
        var facing=(toe-heel).slide(UP).normalized()
        var offset=O
        if on_stairs_idle and uphill!=Vector3.BACK:
            var step_len=.323 if uphill==Vector3.LEFT else 1.06/3.
            var edge=Vector3(2.88,0,14.38)
            var center=(heel+facing*.055-edge).dot(uphill)
            offset=uphill*clampf(.5*step_len-fposmod(center,step_len),-.079,.079)
        var dh=tread(heel+offset-facing*.042,uphill)+.106-heel.y
        var dtip=tread(toe+offset+facing*.039,uphill)+.061-toe.y
        var lift=maxf(dh,dtip)
        lowest=minf(lowest,lift)
        targets.append([side,heel,offset,lift])
    step_lift=move_toward(step_lift,clampf(lowest,-.055,.14),dt*.85)
    actor.actor.position.y=step_lift
    for goal in targets:
        var shift=goal[3] if on_stairs_idle else maxf(step_lift,goal[3])
        hands.plant_foot(goal[0],goal[1]+goal[2]+UP*shift)
    last_foot_lock=true

func motor(dt):
    if last_foot_lock:
        actor.rig.reset_bone_poses()
        last_foot_lock=false
    refresh_light_state()
    var dir=Vector3(axis(KEY_A,KEY_D),0,axis(KEY_W,KEY_S)).normalized().rotated(UP,yaw)
    if auto:dir=route.move
    elif qa_ch1_mode:dir=qa_move
    var p=pawn.position
    var fast=(held(KEY_SHIFT) or (qa_ch1_mode and qa_sprint)) and not crouch
    var uphill=O
    if p.x>-.37 and p.x<2.9 and p.z>=12.09 and p.z<13.26 and p.y>.61:uphill=Vector3.LEFT
    elif p.x>2.945 and p.x<4.52 and p.z>13.3 and p.z<14.38:uphill=Vector3.FORWARD
    elif absf(p.x+3.45)<.91 and p.z>11.12 and p.z<11.89:uphill=Vector3.BACK
    var in_stair_zone=uphill!=O
    var pace=1.48 if not fast else 3.42
    if is_two_hand_carry():pace=1.62 if not fast else 2.55
    if crouch:pace=.78
    hull.shape.height=.87 if crouch else 1.32
    hull.position.y=hull.shape.height*.5
    if door_gap<=0 and p.y<.45 and flat(DOOR)<1.19 and p.z>12 and dir.z<0:open_door()
    if light==0 and day==0. and p.z<8.55 and dir.z<0:
        dir.z*=smoothstep(7.4,8.56,p.z)
        if p.z<8.32 and remaining<.04:
            say("浓雾遮住了月亮，外面的路都消失在黑暗里了……回屋里找找或拿起照明的灯火吧。",4.6)
            looked=true
            log_event("darkness")
    if in_stair_zone:pace=minf(pace,1.86 if fast else 1.16)
    var grounded=pawn.is_on_floor()
    land_time+=dt
    if grounded and jump_phase==0:coyote=.11
    else:coyote=maxf(0.,coyote-dt)
    var launch=jump_buffer>0. and coyote>0. and jump_phase==0
    var hor=pawn.velocity.slide(UP)
    if launch:
        crouch=false
        jump_phase=2
        jump_t=0.
        jump_buffer=0.
        coyote=0.
        jump_count+=1
        jump_origin_y=p.y
        launch_speed=hor.length()
        short_jump=false
        play("sfx_jump_takeoff",-6.5,rand(.96,1.05))
        log_event("jump")
    jump_buffer=maxf(0.,jump_buffer-dt)
    var target=dir*pace
    if jump_phase==2 or not grounded:
        if dir.length_squared()>.001:
            hor=hor.move_toward(dir*maxf(pace,launch_speed*.86),dt*4.8)
        else:hor=hor.move_toward(O,dt*.74)
    else:
        var reverse=clampf(-hor.normalized().dot(dir),0.,1.)
        var accel=13.5+12.*reverse if target.length_squared()>.0001 else 16.5
        hor=hor.move_toward(target,dt*accel)
    var vy=pawn.velocity.y
    if launch:
        vy=JUMP_SPEED
    else:
        var gravity=GRAVITY_UP*(1.5 if vy<0. else 1.)
        if jump_phase==2:
            if not (held(KEY_SPACE) or qa_ch1_mode) and vy>.9:short_jump=true
            if absf(vy)<.9:gravity*=.68
            elif short_jump and vy>0.:gravity+=vy*6.4
        vy-=gravity*dt
    if jump_phase==2:jump_t+=dt
    pawn.velocity=hor+UP*vy
    pawn.move_and_slide()
    pawn.position=pawn.position.clamp(Vector3(-46.,-2.6,-124.0),Vector3(46.,38.0,22.0))
    if in_open_river():
        start_drowning()
        return
    if jump_phase==0 and not pawn.is_on_floor() and coyote<=0 and vy< -1.2:
        jump_phase=2
        jump_t=.22
        jump_origin_y=p.y
        launch_speed=hor.length()
    if jump_phase==2 and pawn.is_on_floor() and vy<0.:
        jump_phase=0
        jump_t=0.
        land_time=0.
        var surf_land=foot_surface()
        if surf_land=="lotus":play("sfx_step_lotus_pad",-4.5,.96)
        elif surf_land=="wood":play("sfx_jump_land_wood",-5.0,rand(.96,1.04))
        else:play("sfx_jump_land_grass",-5.0,rand(.96,1.04))
    var v_hor=pawn.velocity.slide(UP).length()
    var facing=actor.actor.rotation.y
    var aim=atan2(dir.x,dir.z) if dir.length_squared()>.001 else facing
    var diff=angle_difference(facing,aim)
    var reverse_turn=smoothstep(1.15,2.8,absf(diff))
    var limit=10.+6.*reverse_turn
    if turning*diff<0.:turning=0.
    turning=lerpf(turning,clampf(diff*15.,-limit,limit),1.-exp(-dt*(22.+18.*reverse_turn)))
    var spin=clampf(turning*dt,-absf(diff),absf(diff))
    actor.actor.rotation.y=facing+spin
    actor.actor.position=O
    on_stairs_idle=false
    if crouch and jump_phase==0:
        actor.choose(Hero.LOW_WALK if v_hor>.04 else Hero.CROUCH)
        actor.advance(dt)
    elif in_stair_zone and jump_phase==0 and land_time>=.19 and v_hor>.045:
        actor.choose(Hero.UPSTAIRS if pawn.velocity.dot(uphill)>=-.05 else Hero.DOWNSTAIRS)
        actor.advance(dt)
    else:
        actor.locomotion(hands,v_hor,dt,spin/dt,diff,jump_phase,jump_t,pawn.velocity.y,land_time)
        bank_peak=maxf(bank_peak,absf(actor.bank))
        if in_stair_zone and jump_phase==0 and land_time>=.19:
            on_stairs_idle=true
            hands.overlay_stair_idle_legs(actor.active_rig(),actor.actor.basis.z.dot(uphill)>=0.,.36)
    if in_stair_zone and jump_phase==0 and not crouch:ground_stairs(uphill,dt)
    else:
        step_lift=move_toward(step_lift,0.,dt*.9)
        actor.actor.position.y=step_lift
    distance+=p.slide(UP).distance_to(pawn.position.slide(UP))
    if distance>(.61 if fast else .426) and pawn.is_on_floor():
        var surf_step=foot_surface()
        soundscape.play_step(surf_step,fast,crouch)
        if surf_step=="lotus" and pads_in_water>=PAD_COUNT and pawn.position.z<-3.8:
            soundscape.trigger_stinger("river")
        distance=0.
    if (light>0 or day>.5) and p.z<1.35 and not remark:
        remark=true
        seen=true
        say("连溪流和树叶都是纸折的……只有水面映出的我还不是纸。",4.4)
    if p.z< -15.4 and not arrived:
        arrived=true
        if not (auto or audit or qa_ch1_mode):
            _leave_river_paper()
        log_event("finish")
        soundscape.trigger_stinger("river")
        remaining=0.
        wide=6.8

func _leave_river_paper(path: String = "user://river_paper.json") -> void:
    # Carry one reusable sheet into the town. A boat or pad can already be in the water.
    var source := "none"
    if held_leaf_item in [1, 2, 3]:
        source = ["", "boat", "lotus", "scissors"][held_leaf_item]
    elif leaf_stock > 0:
        source = "leaf"
    elif boat_at_far:
        source = "boat"
    elif raft_at_far or pads_in_water >= PAD_COUNT:
        source = "lotus"
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file:
        file.store_string(JSON.stringify({"format":"river_paper_v1", "source":source}))
        file.close()

func start_dialogue(npc:Node3D,lines:Array,done_cb:Callable=Callable())->void:
    if lines.is_empty():return
    dialogue_npc=npc
    dialogue_lines=lines
    dialogue_idx=0
    dialogue_done_cb=done_cb
    remaining=0.
    flash=0.
    crouch=false
    enter("dialogue")
    soundscape.play_dialogue_cue(true)

func advance_dialogue()->void:
    dialogue_idx+=1
    if dialogue_idx>=dialogue_lines.size():
        end_dialogue()
    else:
        soundscape.play_dialogue_cue(true)

func end_dialogue()->void:
    var cb:Callable=dialogue_done_cb
    dialogue_lines=[]
    dialogue_idx=0
    dialogue_npc=null
    dialogue_done_cb=Callable()
    enter("free")
    if cb.is_valid():
        cb.call()

func _snap_npcs_to_ground()->void:
    if _npcs_snapped:return
    _npcs_snapped=true
    var space:PhysicsDirectSpaceState3D=get_world_3d().direct_space_state
    for npc in town_npcs:
        if not is_instance_valid(npc):continue
        var p:Vector3=npc.global_position
        var lift_h:float=0.28 if npc==npc_corner else 4.0
        var q:=PhysicsRayQueryParameters3D.create(Vector3(p.x,p.y+lift_h,p.z),Vector3(p.x,p.y-2.5,p.z),3)
        var hit:Dictionary=space.intersect_ray(q)
        if not hit.is_empty():
            npc.global_position.y=float(hit.position.y)
            npc.home_pos=npc.global_position
            npc.target_pos=npc.global_position

func trigger_gate_bell()->void:
    town_gate_bell_swing=1.0
    town_gate_bell_phase=0.0
    if sfx_town_gate_bell and sfx_town_gate_bell.stream:
        sfx_town_gate_bell.play()
    else:
        play("sfx_paper_peek_chime",-3.0,0.88)
    if not town_gate_open:
        town_gate_open=true
        play("sfx_door_latch_open",-3.5,0.96)
        for b in town_gate_door_cols:
            if is_instance_valid(b):
                b.collision_layer=0
                b.collision_mask=0
        if npc_gatekeeper:
            npc_gatekeeper.is_sleeping=false
            npc_gatekeeper.visible=true
            var g_greet:Vector3=_mvec("npc_gatekeeper_greet",Vector3(6.65,3.0,-39.0))
            npc_gatekeeper.set_walk_target(Vector3(g_greet.x,npc_gatekeeper.global_position.y,g_greet.z))
        town_gate_talked=true
        var lines:Array=[
            {"speaker":"守门纸人","accent":Color("#3f5a7a"),"text":"哎哟……天还没亮呢，不在家睡觉，大清早敲什么树铃铛？"},
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"请问……现在几点了？这里什么时候才会天亮？"},
            {"speaker":"守门纸人","accent":Color("#3f5a7a"),"text":"几点？……刚才不是才敲完晚钟吗……咦？门闩怎么积了这么厚一层纸灰，连油灯都早烧干了！"},
            {"speaker":"守门纸人","accent":Color("#3f5a7a"),"text":"坏了坏了！我们纸人天生不懂时间，全靠山顶白色钟楼的【打钟人】敲晨钟唤太阳——他一直没敲钟，全镇人都还在屋里沉睡！"},
            {"speaker":"守门纸人","accent":Color("#3f5a7a"),"text":"小姑娘，大门给你推开了。我腿脚受潮爬不动高梯，请你沿着喷泉广场去山顶白钟楼看看打钟人怎么了吧！"},
        ]
        start_dialogue(npc_gatekeeper,lines,func():
            if npc_gatekeeper:
                var g_aside:Vector3=_mvec("npc_gatekeeper_aside",Vector3(10.05,3.0,-42.4))
                npc_gatekeeper.set_walk_target(Vector3(g_aside.x,npc_gatekeeper.home_pos.y,g_aside.z))
        )
    else:
        say("门前树上的铜铃清脆摇响，回声飘进沉睡的纸镇。",2.6)

func trigger_knock_door()->void:
    if knock_candidate_door.is_empty():return
    play("sfx_jump_land_wood",-3.5,1.18)
    get_tree().create_timer(0.18).timeout.connect(func():
        if is_inside_tree():play("sfx_jump_land_wood",-4.5,1.08)
    )
    var msg_txt:String=String(knock_candidate_door.get("dawn" if town_dawn else "night","咚、咚……无人应答，大家都还在沉睡。"))
    say(msg_txt,4.2)

func trigger_npc_dialogue(npc:Node3D)->void:
    if npc==npc_gatekeeper:
        if not town_dawn:
            # FIX BUG #1: Gatekeeper NEVER spoilers Bell Tower vines or fire lantern! Only knows his gatehouse observations!
            start_dialogue(npc,[
                {"speaker":"守门纸人","accent":Color("#3f5a7a"),"text":"门闩积了这么厚一层纸灰，看来夜晚停住好久了……镇里大家都还在自家屋里睡着呢。"},
                {"speaker":"守门纸人","accent":Color("#3f5a7a"),"text":"沿着喷泉广场的石阶一直往上就能看到山顶白色钟楼。我腿脚受潮爬不动，劳驾你去看看打钟人怎么还没敲晨钟吧！"},
            ])
        else:
            start_dialogue(npc,[
                {"speaker":"守门纸人","accent":Color("#3f5a7a"),"text":"太阳终于醒过来了！真是多亏了你啊，小姑娘！"},
                {"speaker":"守门纸人","accent":Color("#3f5a7a"),"text":"不过喷泉广场那对双胞胎姐弟哭得好厉害，说爸妈一夜之间不见了……你快去广场看看他们吧。"},
            ])
    elif npc==npc_twin_sister or npc==npc_twin_brother:
        town_twins_talked=true
        start_dialogue(npc,[
            {"speaker":"双胞胎姐姐","accent":Color("#b5644a"),"text":"天亮了！可是……爸爸妈妈不见了，床铺一整晚都是空的！"},
            {"speaker":"双胞胎弟弟","accent":Color("#467584"),"text":"夜里我做了噩梦，看见像黑藤蔓一样的影子爬进窗户把爸爸妈妈抓走了……结果醒来他们真的不见了！"},
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"别怕，我在钟楼门口也见到了那种黑色藤蔓——而且打钟人也不在钟楼里。"},
            {"speaker":"双胞胎姐姐","accent":Color("#b5644a"),"text":"山顶学堂里刚才还传出撞翻桌子的响声，只有 Mark 跑上去找他的小狗了……你能不能帮我们看看？"},
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"我这就上山顶学堂找 Mark，一定会查清楚真相、把爸爸妈妈和打钟人找回来！"},
        ])
    elif npc==npc_mark:
        town_mark_talked=true
        if not school_corner_found:
            start_dialogue(npc,[
                {"speaker":"Mark（马克）","accent":Color("#8f5532"),"text":"你就是刚才敲响钟楼大钟、唤醒太阳的人吗？我叫 Mark，一听见晨钟就赶紧跑上山顶学堂来了！"},
                {"speaker":"Mark（马克）","accent":Color("#8f5532"),"text":"大家都以为学堂里藏着可怕的东西，可我贴着门听见两声清脆的金属叮当——那是我的小狗 Corner 的项圈名牌！"},
                {"speaker":"Chloe","accent":Color("#b86636"),"text":"这么说，教室里的动静很可能是 Corner 被关在里面了。"},
                {"speaker":"Mark（马克）","accent":Color("#8f5532"),"text":"学堂大门我已经推开了！我平时把一把纸折小提琴藏在教室门边的书车架上，用声纸折出轻柔的铃音，说不定能把受惊的 Corner 唤出来。"},
            ])
        else:
            start_dialogue(npc,[
                {"speaker":"Mark（马克）","accent":Color("#8f5532"),"text":"太好了，Corner 平安无事！它刚才一直冲着教室后窗叫，后窗台上好像卡着一截被挣断的焦黑藤蔓。"},
                {"speaker":"Mark（马克）","accent":Color("#8f5532"),"text":"那些黑藤都是从学堂后方北侧森林山口那边钻过来的，你过去一定要当心。"},
            ])
    elif npc==npc_corner:
        play("sfx_paper_peek_chime",-4.0,1.38)
        start_dialogue(npc,[
            {"speaker":"小狗 Corner","accent":Color("#b87b2e"),"text":"汪！叮铃铃——（Corner 摇着折纸尾巴凑过来，蓝色纸项圈上的金属名牌发出清脆的响声。）"},
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"原来昨晚是你在教室里撞翻椅子、把爬进后窗的黑藤吓退了呀，真勇敢。"},
        ])

func trigger_tower_vines()->void:
    town_vines_inspected=true
    if pawn.position.y>18.6:
        start_dialogue(null,[
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"连钟楼上层的窗洞也被这种黑藤蔓死死缠住了……还是过不去。"},
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"咦？南边连着的低矮屋顶上，好像有盏倒在地上的纸灯和几张碎纸……"},
        ])
    elif pawn.position.y>15.8:
        start_dialogue(null,[
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"天窗下放着一张平整的石案，像是打钟人平时折纸用的工作台。"},
        ])
    else:
        # FIX BUG #5: Strictly NO solution spoiler! Pure natural observation matching user's exact direction.
        start_dialogue(null,[
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"这里为什么会有这种藤蔓？门也被堵死了，根本进不去……"},
        ])

func trigger_pickup_sound_paper()->void:
    sound_paper_stock=maxi(sound_paper_stock,1)
    discovered[2]=true
    unread[2]=true
    if annex_2f_sound_prop:annex_2f_sound_prop.visible=false
    soundscape.play_paper_reward(true)
    start_dialogue(null,[
        {"speaker":"Chloe","accent":Color("#b86636"),"text":"桌上散着一枚摔碎的纸铃残片，泛着微弱的淡紫纹路——摸起来像一张会轻声回响的【残响声纸】。"},
        {"speaker":"Chloe","accent":Color("#b86636"),"text":"可以就在这张修补台上试着把它重新折成纸铃。"},
    ])

func trigger_hang_morning_chime()->void:
    if not has_sound_chime:
        start_dialogue(null,[
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"木架上原本挂着三枚调音纸铃，最左边那枚早钟的钩子空着，上头的天窗木盖也紧紧卡住了。"},
        ])
        return
    has_sound_chime=false
    annex_2f_unlocked=true
    annex_sound_ripple_t=1.6
    if annex_2f_morning_chime:annex_2f_morning_chime.visible=true
    if sfx_town_gate_bell and sfx_town_gate_bell.stream:
        sfx_town_gate_bell.pitch_scale=1.18
        sfx_town_gate_bell.play()
    play("sfx_paper_peek_chime",-2.5,1.22)
    start_dialogue(null,[
        {"speaker":"Chloe","accent":Color("#b86636"),"text":"叮——三枚纸铃同时震响，一圈淡紫声波荡开，通往三楼天窗阁楼的木盖咔哒弹开了！"},
    ])

func trigger_roof_lamp()->void:
    annex_lamp_inspected=true
    start_dialogue(null,[
        {"speaker":"Chloe","accent":Color("#b86636"),"text":"一盏摔倒的煤油纸灯，旁边散落着几张匆忙撕碎的日历页……东边的木板通向隔壁带烟囱的屋顶。"},
    ])

func trigger_pickup_swallow_journal()->void:
    fire_swallow_unlocked=true
    fire_paper=true
    if roof_r05_journal_prop:roof_r05_journal_prop.visible=false
    soundscape.play_manual_unlock(false)
    start_dialogue(null,[
        {"speaker":"打钟人半焦手札","accent":Color("#c97c38"),"text":"“昨天天没等我敲晚钟就自己黑了……黑色的藤蔓不是从地里长出来的，是从绘本边缘‘合拢的折缝’里钻出来的。”"},
        {"speaker":"打钟人半焦手札","accent":Color("#c97c38"),"text":"“它们怕火，更怕晨钟——我把能飞出去烧断藤蔓的《破藤火燕》折法藏在烟囱边。谁还醒着，请帮我敲响那口钟吧！”"},
        {"speaker":"Chloe","accent":Color("#b86636"),"text":"收到了《破藤火燕》折谱和一张暖焰原纸！回去天窗下的石案把它折出来试试看吧。"},
    ])

func trigger_launch_fire_swallow()->void:
    item=1
    equipped=1
    fire_swallow_flight_t=0.0
    play("sfx_gather_fire_wisps",-2.5,1.18)
    play("sfx_paper_bend",-4.0,1.15)
    say("破藤火燕拖着暖金纸火飞入钟楼——缠住钟楼窗洞与大门的暗夜黑藤瞬间焦裂退散！",5.2)

func trigger_school_desk()->void:
    if not school_corner_found:
        play("sfx_paper_peek_chime",-5.0,1.35)
        start_dialogue(null,[
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"叮铃……课桌底下传来细微的金属名牌响声！Corner 正缩在桌底发抖，怎么叫也不敢出来。"},
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"先找到书车上的纸折小提琴，在旁边的活动圆桌上折一件【声属性共鸣折纸】，用柔和的铃音安抚它出来吧。"},
        ])
    else:
        start_dialogue(null,[
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"Mark 的课桌抽屉半拉着，里面留着半块纸饼干和几道细小的折纸爪印。"},
        ])

func trigger_resonate_school_desk()->void:
    var sch_desk:Vector3=_mvec("school_mark_desk",Vector3(3.58,13.50,-92.36))
    if annex_sound_ring:
        annex_sound_ring.position=sch_desk+UP*0.18
        annex_sound_ring.rotation=Vector3(PI*0.5,0.0,0.0)
    annex_sound_ripple_t=1.6
    school_corner_found=true
    play("sfx_paper_peek_chime",-2.5,1.26)
    if sfx_town_gate_bell and sfx_town_gate_bell.stream:
        sfx_town_gate_bell.pitch_scale=1.32
        sfx_town_gate_bell.play()
    if npc_corner:
        npc_corner.visible=true
        var c_found:Vector3=_mvec("npc_corner_found",Vector3(4.40,12.75,-92.20))
        npc_corner.set_walk_target(Vector3(c_found.x,npc_corner.global_position.y,c_found.z))
    if npc_mark:
        npc_mark.global_position=Vector3(2.15,12.75,-89.30)
        npc_mark.set_walk_target(Vector3(4.55,12.75,-91.45))
    var sc_lbl:String=school_sound_craft_name if school_sound_craft_name!="" else "共鸣纸风铃"
    start_dialogue(npc_corner,[
        {"speaker":"Chloe","accent":Color("#b86636"),"text":"轻轻摇响手中的【%s】，一圈清澈柔和的声波钻进了课桌底下——"%sc_lbl},
        {"speaker":"小狗 Corner","accent":Color("#b87b2e"),"text":"叮铃铃……汪！汪汪！（桌底的金属名牌跟着轻轻共鸣，一只黑白折纸小狗抖着耳朵钻了出来！）"},
        {"speaker":"Mark（马克）","accent":Color("#8f5532"),"text":"Corner！真的是你！吓死我了，我还以为你也被夜里的黑影带走了！"},
        {"speaker":"Mark（马克）","accent":Color("#8f5532"),"text":"咦……你看教室北面后窗的窗台上，卡着一截焦黑的藤蔓尖，Corner 昨晚一定是为了赶走爬窗的黑藤才撞翻了椅子。"},
    ])

func trigger_school_violin()->void:
    school_violin_inspected=true
    discovered[2]=true
    sound_paper_stock=maxi(sound_paper_stock,2)
    for vp in school_violin_props:
        if is_instance_valid(vp):
            vp.visible=false
    play("sfx_paper_peek_chime",-3.0,1.14)
    start_dialogue(null,[
        {"speaker":"Chloe","accent":Color("#b86636"),"text":"书车上层乐谱夹旁放着 Mark 藏起的折叠纸小提琴，琴身背面密密麻麻记着声波共鸣的折痕图谱！"},
        {"speaker":"Chloe","accent":Color("#b86636"),"text":"将琴匣里夹着的两张【残响声纸】与《声属性折纸说明书》收入了手账！去旁边的白色活动圆桌上折一件共鸣折纸吧。"},
    ],func():
        learn(2)
    )

func trigger_school_table()->void:
    start_dialogue(null,[
        {"speaker":"Chloe","accent":Color("#b86636"),"text":"白色圆形活动桌上铺着几页手抄晨曲乐谱，角落画着一只戴蓝色项圈的小狗简笔画。先去门边书车找找 Mark 说的纸折小提琴吧。"},
    ])

func trigger_school_vine()->void:
    school_vine_clue_found=true
    start_dialogue(null,[
        {"speaker":"Chloe","accent":Color("#b86636"),"text":"后窗台上卡着一截干枯卷曲的暗夜黑藤，断口处沾着北面松林特有的冷杉松脂气息。"},
        {"speaker":"Chloe","accent":Color("#b86636"),"text":"藤蔓退去的方向正对着学堂后方的北侧森林山口——打钟人和双胞胎姐弟失踪的父母，一定被带往那片密林深处了。"},
    ])

func trigger_north_arch()->void:
    north_arch_inspected=true
    start_dialogue(null,[
        {"speaker":"Chloe","accent":Color("#b86636"),"text":"镇后山口的石拱门外，一条幽静的林间小道延伸进被纸雾与黑藤笼罩的密林深处。"},
        {"speaker":"Chloe","accent":Color("#b86636"),"text":"带上暖焰火纸、青溪木纸与新掌握的残响声纸，就能沿着这条山路继续追查打钟人与镇民们的下落了。"},
    ])

func work_town_bench(p:Vector3,bkind:String,pref_mat:String,def_guide:String)->void:
    flash=0.
    crouch=false
    bench=p
    leaf_mode=false
    restore_slot=equipped
    equipped=0
    remaining=0.
    _bench_refold_fire=(pref_mat=="fire" and item>0 and not fire_paper)
    _bench_refold_wood=false
    var fire_avail=(1 if fire_paper else 0)+(1 if _bench_refold_fire else 0)
    if pref_mat=="fire" and fire_avail==0:fire_avail=1
    var sound_avail=maxi(sound_paper_stock,1 if pref_mat=="sound" else 0)
    enter("workbench")
    if not auto and not qa_ch1_mode:
        Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    workbench.open_bench({
        "bench_pos":p,
        "bench_kind":bkind,
        "preferred_material":pref_mat,
        "fire_available":fire_avail,
        "wood_available":leaf_stock,
        "sound_available":sound_avail,
        "fire_manual":manuals[0],
        "wood_manual":manuals[1],
        "sound_manual":manuals[2],
        "scissors_unlocked":scissors_unlocked,
        "fire_swallow_unlocked":fire_swallow_unlocked,
        "default_guide_id":def_guide,
        "is_refold":_bench_refold_fire,
    })

func tick_annex_1f_illumination(dt:float)->void:
    if annex_1f_lit:return
    _annex_dark_warn_cd=maxf(0.,_annex_dark_warn_cd-dt)
    var p:Vector3=pawn.position
    var b:Dictionary=town_manifest.get("sky_1f_bounds_godot",{"x_min":10.47,"x_max":15.39,"z_min":-83.35,"z_max":-72.95,"y_min":9.78,"y_max":13.08})
    if p.x>float(b.x_min) and p.x<float(b.x_max) and p.z>float(b.z_min) and p.z<float(b.z_max) and p.y>float(b.y_min) and p.y<float(b.y_max):
        var has_fire_light:bool=(equipped==1 and item in [1,2,3,4]) or light>0.55
        if has_fire_light:
            annex_1f_lit=true
            play("sfx_gather_fire_wisps",-4.0,1.06)
            play("sfx_paper_bend",-5.0,0.92)
            say("暖焰火光驱散了无光的空白纸雾，通往二楼的折叠木梯浮现了出来！",4.8)
        elif _annex_dark_warn_cd<=0.:
            _annex_dark_warn_cd=4.5
            say("屋里没有光，退成了一片空白纸雾……或许举起温暖的灯火能照亮这里。",3.8)

func trigger_tower_bell()->void:
    town_tower_bell_swing=1.0
    town_tower_bell_phase=0.0
    if sfx_town_tower_bell and sfx_town_tower_bell.stream:
        sfx_town_tower_bell.play()
    else:
        play("sfx_paper_peek_chime",-2.0,0.65)
    if not town_dawn:
        town_dawn=true
        soundscape.trigger_stinger("lantern",0.2)
        for npc in town_npcs:
            if is_instance_valid(npc):
                npc.is_sleeping=false
        start_dialogue(null,[
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"咚——白色钟楼的大钟响彻山谷，金色的折纸朝阳从山脊后层层展开，漫天夜色化作了清朗的晨空！"},
            {"speaker":"Chloe","accent":Color("#b86636"),"text":"整座纸镇终于从停滞的夜晚里醒来了……下去看看喷泉广场上的镇民和山顶学堂吧！"},
        ])
    else:
        say("浑厚的晨钟声在晴朗的山谷间回荡，温暖的晨光洒满整座纸镇。",3.6)

func in_open_river()->bool:
    var p:Vector3=pawn.position
    if p.z>-.35 or p.z<-13.70:
        return false
    # Safe on Lookout dock
    if p.x>1.65 and p.x<2.82 and p.z>-2.48 and p.y>-.10:
        return false
    # Safe on placed lily pads
    if on_lotus_pad() and p.y>-.16:
        return false
    # Safe on far boarding ramp leading onto Pier_木码头平台
    if p.z<-13.15 and p.x>-.3 and p.x<3.4 and p.y>-.06:
        return false
    return p.y<-.14

func start_drowning()->void:
    crouch=false
    jump_phase=0
    jump_t=0.
    drown_pos=Vector3(clampf(pawn.position.x,-16.,16.),-.98,clampf(pawn.position.z,-13.1,-1.05))
    drown_respawn=Vector3(1.55,.66,-14.85) if (pawn.position.z<-9.5 and secured) else Vector3(2.22,.02,.55)
    drown_fade=0.
    enter("drown")
    play("sfx_water_inflate",-2.2,.76)
    say("扑通！青溪深水太急了……呛水沉下去了！",2.45)

func work(p):
    var is_wood:bool=(p==LEAF_BENCH_POS)
    var i=int(is_wood)
    if not has_paper(i):return
    flash=0.
    crouch=false
    bench=p
    leaf_mode=is_wood
    restore_slot=equipped
    equipped=0
    remaining=0.
    _bench_refold_fire=(not is_wood and item>0)
    _bench_refold_wood=(is_wood and held_leaf_item>0)
    var fire_avail=(1 if fire_paper else 0)+(1 if _bench_refold_fire else 0)
    var wood_avail=leaf_stock+(1 if _bench_refold_wood else 0)
    var def_guide=""
    if is_wood:
        def_guide="scissors" if (not has_oar and not scissors_unlocked and held_leaf_item!=3) else ("boat" if not boat_in_water else "lotus_pad")
    elif p==STONE:
        def_guide="lantern"
    else:
        def_guide="handlamp" if item==0 else "lantern"
    enter("workbench")
    if not auto and not qa_ch1_mode:
        Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    workbench.open_bench({
        "bench_pos":p,
        "bench_kind":"leaf" if is_wood else ("stone" if p==STONE else "table"),
        "preferred_material":"wood" if is_wood else "fire",
        "fire_available":fire_avail,
        "wood_available":wood_avail,
        "fire_manual":manuals[0],
        "wood_manual":manuals[1],
        "scissors_unlocked":scissors_unlocked,
        "default_guide_id":def_guide,
        "is_refold":_bench_refold_wood if is_wood else _bench_refold_fire,
    })

func _craft_tier_tag(tier:String)->String:
    if tier=="artisan":return "金线名物 ×1.45"
    if tier=="quirky":return "稚拙活物 ×0.72"
    return "实用良品 ×1.0"

func _on_workbench_crafted(res:Dictionary)->void:
    scissors_unlocked=bool(res.get("scissors_unlocked",scissors_unlocked))
    var slot_out:int=int(res.get("ch1_slot",1))
    var item_out:int=int(res.get("ch1_item",1))
    var tier:String=str(res.get("craft_tier","clean"))
    var buff:float=float(res.get("buff_multiplier",1.0))
    var cname:String=str(res.get("name",kind_title(str(res.get("ch1_kind","")))))
    var badge_txt=_craft_tier_tag(tier)
    if slot_out==4:
        sound_paper_stock=int(res.get("sound_remaining",0))
        sound_craft_tier=tier
        discovered[2]=true
        if bench.distance_to(SCHOOL_ROUND_TABLE)<1.8 or manuals[2]:
            has_school_sound_craft=true
            school_sound_craft_kind=str(res.get("ch1_kind","sound_chime"))
            school_sound_craft_name=cname if cname!="" else "共鸣纸风铃"
            equipped=4
            say("折成【%s】（%s）！走到 Mark 的课桌旁按 E 轻轻摇响，用共鸣声波唤出小狗 Corner！"%[school_sound_craft_name,badge_txt],4.8)
        else:
            has_sound_chime=true
            say("自由折出【残响早钟纸铃】（%s）！走到西墙三钟架按 E 挂上去，共振打开三楼天窗！" % badge_txt,4.8)
    elif slot_out==2:
        leaf_stock=int(res.get("wood_remaining",leaf_stock))
        if not _bench_refold_fire:
            fire_paper=int(res.get("fire_remaining",1 if fire_paper else 0))>0
        held_leaf_item=item_out
        leaf_item=item_out
        wood_craft_tier=tier
        wood_craft_buff=buff
        wood_craft_name=cname
        equipped=2
        stage=5
        if item_out==1:say("折成【%s】（%s）！走到河岸栈桥按 E 放入溪水吸水膨胀。"%[cname,badge_txt],4.6)
        elif item_out==2:say("折成【%s】（%s）！到栈桥边按 E 投入溪水，铺齐 6 片荷叶即可踏叶过河。"%[cname,badge_txt],4.6)
        elif item_out==3:say("折成【%s】（%s），已解锁纸张剪裁！去阔叶纸树旁按 E 剪枝作桨。"%[cname,badge_txt],4.8)
    else:
        fire_paper=int(res.get("fire_remaining",0))>0
        if not _bench_refold_wood:
            leaf_stock=int(res.get("wood_remaining",leaf_stock))
        item=item_out
        fire_craft_tier=tier
        fire_craft_buff=buff
        fire_craft_name=cname
        equipped=1
        stage=3 if bench==TABLE else 4
        light=1.
        guide=bench+UP*.231
        if item_out==4:say("折成【%s】（%s）！走到三楼露台西侧护栏缺口按 E，放飞火燕穿窗烧退钟楼黑藤！"%[cname,badge_txt],5.0)
        elif item_out==3:say("折成【%s】（%s）！带到屋外河岸石台按 E 放飞，唤醒弯月与对岸纸镇。"%[cname,badge_txt],4.8)
        elif item_out==2:say("折成【%s】（%s）！跟着暖光灯蛾出门寻找河岸石台。"%[cname,badge_txt],4.5)
        else:say("折成【%s】（%s）！提灯照开夜雾，去寻找河岸石台吧。"%[cname,badge_txt],4.5)
    refresh_light_state()
    if not auto and not qa_ch1_mode:
        Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
    enter("free")

func _on_workbench_closed(info:Dictionary)->void:
    scissors_unlocked=bool(info.get("scissors_unlocked",scissors_unlocked))
    equipped=restore_slot
    refresh_light_state()
    if not auto and not qa_ch1_mode:
        Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
    enter("free")

func _on_workbench_journal(pg:int)->void:
    _journal_from_bench=true
    workbench.ui.visible=false
    journal(pg,false)

func place(to,rot,seconds=.67):
    var k=smoothstep(0.,seconds,t)
    pawn.position=start.lerp(to,k)
    actor.actor.rotation.y=lerp_angle(start_yaw,rot,k)

func ghost_mesh(j):
    if leaf_mode:
        for i in leaf_active.size():leaf_active[i].visible=(i==j)
    else:
        for i in active.size():active[i].visible=i==j or (j==1 and i>=3)

func paper_action(dt):
    form.show()
    form.position=bench+UP*.004
    form.rotation=O
    var low_bench=bench.y<.6
    var stand_z=.592 if low_bench else (.548 if bench==TABLE else .388)
    var a=Vector3(bench.x,.004,bench.z+stand_z)
    if bench==TABLE and start.z<15.3:
        # Approach around the left end before lining up behind the fold.
        var side=Vector3(-1.73,.018,14.98)
        var back=Vector3(-1.71,.018,16.451)
        pawn.position=start.lerp(side,smoothstep(0.,.58,t)).lerp(back,smoothstep(.58,1.28,t)).lerp(a,smoothstep(1.28,1.96,t))
        actor.actor.rotation.y=lerp_angle(start_yaw,PI,smoothstep(0.,1.67,t))
    else:place(a,PI,.78)
    var overhead_hands=state in ["paper","bend","peek","iron","undo"]
    actor.actor.position=Vector3(0,bench.y-.731,.388-stand_z) if overhead_hands else O
    actor.choose(Hero.CROUCH if (low_bench and not overhead_hands) else Hero.IDLE)
    actor.advance(dt)
    for i in pages.size():
        for m in pages[i]:m.visible=i==chosen
    for m in sheets:m.hide()
    ghost.hide()
    leaf_ghost.hide()
    ember.hide()
    for m in spark:m.hide()
    for i in active.size():active[i].transparency=0.
    for child in leaf_active:fade_art(child,0.)
    var active_ghost=leaf_ghost if leaf_mode else ghost
    var f=pages[chosen][1]
    var u=0.
    var theta=0.
    var kind="_B"+str(chosen)
    hands.fold_branch=chosen
    if state=="unseal":
        var v=smoothstep(.02,1.22,t)
        var k=smoothstep(.98,1.98,t)
        form.position=fold_from.lerp(bench+UP*.003,v)+UP*.38*sin(v*PI)
        form.rotation.y=(1.-v)*PI
        pages[chosen][0].visible=t>=1.98
        pages[chosen][1].visible=t>=1.98
        var unfold=smoothstep(.82,1.45,t)
        if t<1.45:
            if source_branch==0:
                accordion(1.)
                for strip in sheets:
                    strip.position*=.52
                    strip.scale=V*.52
                ember.visible=not leaf_mode
            elif source_branch>0:
                active_ghost.show()
                ghost_mesh(source_branch-1)
                active_ghost.position=form.position+UP*.15*(1.-unfold)
                active_ghost.scale=V*maxf(.003,(.45 if leaf_mode else 1.)*(1.-unfold))
        if unfold>.02 and t<1.98:
            accordion(1.-k)
            for leaf in sheets:
                var spread=lerpf(.52 if source_branch==0 else 0.,1.,unfold)
                leaf.position*=spread
                leaf.scale=V*spread
        if t>1.98:enter("paper")
    elif state=="paper":
        var prev_chosen=chosen
        var offset=Vector2(axis(KEY_A,KEY_D)+axis(KEY_LEFT,KEY_RIGHT),axis(KEY_W,KEY_S)+axis(KEY_UP,KEY_DOWN))
        tip=(tip+offset*dt*.39).clamp(Vector2(-.2,-.2),Vector2(.2,.2))
        var smallest=2.
        for i in 3:
            if tip.distance_to(PAD[i])<smallest:
                chosen=i
                smallest=tip.distance_to(PAD[i])
        if chosen!=prev_chosen:play("sfx_paper_touch",-9.0,rand(.97,1.05))
        last_tip=last_tip.lerp(tip,1.-exp(-dt*22.))
        hands.table([Vector2(-.185,.118),last_tip],Vector3(0,.731,.394))
    elif state in ["bend","peek","undo"]:
        u=clampf(t/.86,0.,1.) if state=="bend" else (weight*(1.-smoothstep(0.,.74,t)) if state=="undo" else 1.)
        form.rotation.y=-turn*smoothstep(.045,.34,u*.86)
        theta=62.*smoothstep(.48,.86,u*.86)
        var rev=state=="undo"
        hands.apply_pose(hands.layer(("Fold_Restore" if rev else "Fold_TurnAndHalf")+kind,24.*(1.-u if rev else u)),"restore" if rev else "turn",.064)
        if u*24>=13:hands.contact_pads(chosen,u*24)
        if state=="bend" and t>=.86:
            enter("peek")
            play("sfx_paper_peek_chime",-7.5,1.0)
        if state=="peek":
            active_ghost.show()
            ghost_mesh(chosen)
            active_ghost.position=bench+Vector3(.008,.11,-.04)
            if not leaf_mode and chosen==0:active_ghost.position.y+=.113
            var g_sc=[.42,.26,.78][chosen] if leaf_mode else .65
            active_ghost.scale=V*g_sc
            active_ghost.rotation.y=sin(tm)*.87
            for m in (leaf_active if leaf_mode else active):fade_art(m,.58)
        if state=="undo" and t>.76:enter("paper")
    elif state in ["iron","pop"]:
        var k=smoothstep(0.,.18,t) if state=="iron" else 1.
        theta=62.+116.*k
        form.rotation.y=-turn
        hands.apply_pose(hands.layer("Fold_CloseAndIron"+kind,24. if state=="pop" else minf(t*24.,24.)),"press",0.)
        if state=="iron" and t>1.08:
            enter("pop")
            play("sfx_paper_bend",-6.0,1.12)
        if state=="pop":
            var tick=clampi(int(t/.221),0,5)
            var w=float(tick)/5.
            if tick>0:
                pages[chosen][0].hide()
                f.hide()
                if tick<5:
                    accordion(w)
                    for leaf in sheets:
                        var factor=1.-.89*smoothstep(.39,.84,w)
                        leaf.scale=V*factor
                        leaf.position*=factor
            if tick>=3:
                if not pop_sounded:
                    pop_sounded=true
                    soundscape.play_origami_pop(leaf_mode)
                active_ghost.show()
                ghost_mesh(chosen)
                var h_off=[.11,.08,.09][chosen] if leaf_mode else [.27,.093,.19][chosen]
                var f_sc=[.48,.30,.92][chosen] if leaf_mode else 1.0
                active_ghost.position=bench+UP*(.008+h_off*w)
                active_ghost.scale=Vector3(w,maxf(.04,w*w),w)*f_sc
                active_ghost.rotation.y=.12
            if t>1.69:
                actor.actor.position=O
                form.hide()
                ghost.hide()
                leaf_ghost.hide()
                if leaf_mode:
                    if source_branch==0:leaf_stock-=1
                    equipped=2
                    held_leaf_item=chosen+1
                    leaf_item=held_leaf_item
                    stage=5
                    if chosen==0:say("折出了一只掌心小叶舟并捧在手里！走上河岸栈桥按 E 把它放入溪水吸水膨胀吧。",4.5)
                    elif chosen==1:say("折出了一片掌心瓦楞浮叶拿在手里！去栈桥边按 E 投入溪水，一叶可吸水膨胀为一片大浮叶。",4.6)
                    elif chosen==2:say("折出了一把锋利叶脉剪刀握在右手！去阔叶纸树旁按 E 剪下一根细树枝当船桨吧。",4.5)
                else:
                    fire_paper=false
                    equipped=1
                    item=chosen+1
                    stage=3 if bench==TABLE else 4
                    light=1.
                    guide=bench+UP*.231
                yaw=0.
                pitch=.211
                enter("free")
    f.basis=Basis(UP,ANGLES[chosen])*Basis(Vector3.RIGHT,-deg_to_rad(theta))



func accordion(k):
    var p=Vector3(0,.003,-.198*(1.-k))
    for i in 4:
        var theta=k*(-1.17 if i%2==0 else 1.17)
        for j in 2:
            var leaf=sheets[i*2+j]
            leaf.show()
            leaf.scale=V
            leaf.rotation=Vector3(theta,0,k*(1.-2*j)*-.86)
            leaf.position=p+leaf.basis.x*(j-.5)*.2
        p+=Basis(Vector3.RIGHT,theta).z*.1

func lights(dt):
    var in_leaf_work=(state in WORK and leaf_mode)
    var in_fire_work=(state in WORK and not leaf_mode)
    var allow_carry_overlay=state in ["free","in_boat"] and (jump_phase==0 or is_two_hand_carry())
    var drowning:bool=(state=="drown")
    var sk:Skeleton3D=actor.active_rig()
    home_lamp.visible=(not drowning and item==1 and equipped==1 and not in_fire_work and state!="sail")
    skylantern.visible=(not drowning and item==3 and equipped==1 and not in_fire_work) or state=="fly"
    held_leaf.visible=(not drowning and equipped==2 and has_leaf and held_leaf_item==0) or (state=="pluck_leaf" and plucked)
    held_mini_boat.visible=(not drowning and equipped==2 and held_leaf_item==1 and not in_leaf_work)
    held_mini_pad.visible=(not drowning and equipped==2 and held_leaf_item==2 and not in_leaf_work)
    held_scissors.visible=(not drowning and equipped==2 and held_leaf_item==3 and not in_leaf_work) or state=="cut_branch"
    held_oar.visible=not drowning and has_oar and (equipped==3 or state=="cut_branch") and not (state in WORK)
    prop_light.visible=item!=0 or state=="fly"
    if state!="fly":
        prop_light.light_energy=(.54 if equipped==1 else .18)*fire_craft_buff
        prop_light.omni_range=8.4*clampf(.82+.28*fire_craft_buff,.85,1.35)
    if item>0 and equipped!=1:prop_light.position=pawn.position+UP*.65
    held_paper.visible=not drowning and fire_paper and equipped==1
    if held_paper.visible:
        held_paper.position=hands.overlay_on(sk,"Walk_Carry",4.,".R",.89) if allow_carry_overlay else sk.to_global(hands.key_pinch_local_on(sk))
        held_paper.rotation=Vector3(.38,actor.actor.rotation.y,.06)
    var p=pawn.position
    var heading=actor.actor.basis.z.normalized()
    var two_hand_mid=O
    if allow_carry_overlay and is_two_hand_carry():
        var breath_f=6.+6.*sin(tm*2.4)
        two_hand_mid=hands.overlay_two_hand_carry(sk,breath_f,1.)
    if home_lamp.visible:
        var pinch_r=O
        if allow_carry_overlay:
            pinch_r=hands.overlay_on(sk,"Chime_Sway_5Way",0.,".R",1.)
        else:
            pinch_r=sk.to_global(hands.key_pinch_local_on(sk))
        home_lamp.position=pinch_r
        var v=(home_lamp.position-last_held)/maxf(.001,dt)
        var push=Vector2(v.z,-v.x).limit_length(2.)*.088
        push.x+=clampf((yaw-prev_yaw)*3.1,-.32,.32)
        speed+=(push*43.-ring*49.-speed*4.3+(rope-ring)*9.)*dt
        accel+=((ring-rope)*72.-accel*3.1)*dt
        ring=(ring+speed*dt).limit_length(.61)
        rope=(rope+accel*dt).limit_length(.82)
        home_lamp.rotation=Vector3(rope.x,yaw,rope.y)
        prop_light.position=home_lamp.position-UP*.16
        last_held=home_lamp.position
    elif item==1:
        prop_light.position=p+UP*.95
    if item==3 and equipped==1 and not in_fire_work:
        var hold_pt=two_hand_mid if two_hand_mid!=O else (p+heading*.24+UP*.84)
        skylantern.position=hold_pt+heading*.055+UP*.152
        skylantern.rotation=Vector3(0,actor.actor.rotation.y,0)
        prop_light.position=skylantern.position
    if held_mini_boat.visible:
        var hold_pt=two_hand_mid if two_hand_mid!=O else (p+heading*.24+UP*.82)
        held_mini_boat.position=hold_pt+heading*.072+UP*.032
        held_mini_boat.rotation=Vector3(.05*sin(tm*3.0),actor.actor.rotation.y+PI*.5,.04*cos(tm*2.6))
    if held_mini_pad.visible:
        var hold_pt=two_hand_mid if two_hand_mid!=O else (p+heading*.24+UP*.82)
        held_mini_pad.position=hold_pt+heading*.082+UP*.042
        held_mini_pad.rotation=Vector3(.16,actor.actor.rotation.y,.05*sin(tm*2.9))
    if held_scissors.visible and state!="cut_branch":
        if jump_phase==2:
            held_scissors.global_transform=sk.global_transform*sk.get_bone_global_pose(hands.bones["DEF-Wrist.R"])*hands.tool_local()
        else:
            if allow_carry_overlay:hands.overlay_on(sk,"Walk_Carry",4.,".R",1.)
            hands.hold_scissors(sk,held_scissors,cut_rings,-.16)
    if held_leaf.visible:
        var l_hold=O
        if allow_carry_overlay and not is_two_hand_carry():
            l_hold=hands.overlay_on(sk,"Walk_Carry",4.,".L",.62)
        else:
            var l_wrist=sk.find_bone("DEF-Wrist.L")
            l_hold=sk.to_global(sk.get_bone_global_pose(l_wrist).origin)
        held_leaf.position=hands.rig.to_global(hands.pos("DEF-Finger_Index2.L").origin) if state=="pluck_leaf" else l_hold+heading*.04
        held_leaf.rotation=Vector3(.24,actor.actor.rotation.y+PI+.14,.14*sin(tm*2.8))
    if held_oar.visible:
        if state=="sail":
            # 两个握点均取自同一根桨柄，拉桨时宽叶在左舷外入水。
            var cycle=t*TAU/1.76
            var pull=sin(cycle)
            var recover=maxf(0.,-pull)
            var facing=actor.actor.global_basis.orthonormalized()
            var shaft=facing*Vector3(.62+.14*recover,-.87,.42*cos(cycle)-.09).normalized()
            var blade_x=shaft.cross(heading).normalized()
            var grip=p+facing*Vector3(.025,1.08+.092*recover,.264+.048*cos(cycle)-.051*pull)
            var shaft_scale=1.071 if sail_mode=="boat" else 1.033
            var wood=Basis(blade_x,shaft.cross(blade_x),shaft).scaled(V*shaft_scale)
            held_oar.global_transform=Transform3D(wood,grip-wood*Vector3(0,.002,-.509))
            hands.overlay_two_hand_carry(sk,4.+4.*pull,1.)
            var upper_pin=hands.reach_pin(".R",grip,1.)
            var lower_grip=held_oar.to_global(Vector3(0,.018,-.193))
            var lower_pin=hands.reach_pin(".L",lower_grip,1.)
            if auto and frame%20==0:print("OAR ",sail_mode," gaps ",upper_pin.distance_to(grip)," ",lower_pin.distance_to(lower_grip)," tip_y ",held_oar.to_global(Vector3(0,0,.87)).y)
        else:
            var l_oar=O
            if allow_carry_overlay and not is_two_hand_carry() and not held_leaf.visible:
                l_oar=hands.overlay_on(sk,"Walk_Carry",2.,".L",.55)
            else:
                var lw=sk.find_bone("DEF-Wrist.L")
                l_oar=sk.to_global(sk.get_bone_global_pose(lw).origin)
            held_oar.scale=V*.96
            var hand_oar_pos=l_oar+actor.actor.basis.x.normalized()*.037-UP*.016
            if state=="cut_branch":
                var catch_u=smoothstep(.68,1.18,t)
                var branch_origin=tree_branch.global_position
                held_oar.position=branch_origin.lerp(hand_oar_pos,catch_u)
            else:
                held_oar.position=hand_oar_pos
            held_oar.rotation=Vector3(-.56,actor.actor.rotation.y,.18)
    moth.visible=(item in [2,4] and equipped==1) or day>.85
    if moth.visible:
        var target=O
        if item==4 and equipped==1:target=p+heading*.55+UP*1.12
        elif day>.85:target=Vector3(2.22,1.18,1.5) if not secured and not boat_in_water and pads_in_water==0 else Vector3(1.2,1.8,-16.8)
        elif p.z>12.82:target=Vector3(-3.45,1.35,12.48)
        elif p.z>4.3:target=Vector3(-1.2,1.19,p.z-2.38)
        else:target=STONE+UP*.57
        if item==2 and equipped==1 and p.z>12 and guide.distance_to(Vector3(-3.45,1.35,12.48))<1.11:open_door()
        guide=guide.lerp(target,1.-exp(-dt*1.58))
        moth.position=guide+Vector3(.416*cos(tm*1.64),.142*sin(tm*3.3),.286*sin(tm*1.64))
        moth.rotation=Vector3(.31*sin(tm*3.2),.63*cos(tm*1.64),.1)
        for i in 2:legs[i].rotation.z=(.257+.77*sin(tm*24.))*(2*i-1)
        if item==2 and equipped==1:prop_light.position=moth.position
    for i in motes.size():
        var a=motes[i]
        a.visible=moth.visible or state=="fly"
        if not a.visible:continue
        var k=fposmod(tm+i*.079,1.48)
        if k<dt*1.2 or a.position==O:a.position=(skylantern.position if state=="fly" else moth.position)+Vector3(rand(-.08,.08),0,rand(-.068,.068))
        a.position+=Vector3(.098*sin(tm*5.+i),-.18,.031)*dt
        a.scale=V*maxf(.01,1.-k/1.48)
    if paper_boat.visible and state not in ["sail","inflate_water","in_boat"]:
        paper_boat.position.y=-.014+.007*sin(tm*2.3)
        paper_boat.rotation.z=.035*sin(tm*1.9)
        paper_boat.rotation.x=.025*cos(tm*2.4)
    prev_yaw=yaw

func action(dt):
    match state:
        "wake":waking(dt)
        "gather":
            var target=Vector3(-1.15,.63,12.58)
            var dir=target-pawn.position
            actor.actor.rotation.y=lerp_angle(start_yaw,atan2(dir.x,dir.z),smoothstep(0.,.24,t))
            actor.choose(Hero.IDLE)
            actor.rig.reset_bone_poses()
            actor.advance(dt)
            var lift=smoothstep(.01,.31,t)*(1.-smoothstep(.45,.65,t))
            hands.overlay_on(actor.rig,"Walk_Carry",5.,".R",lift)
            var palm=hands.reach_pin(".R",pawn.position+actor.actor.global_basis.orthonormalized()*Vector3(-.14,.94,.359),lift,null,-.5)
            books.gather(self,palm)
            if t>=.42 and t-dt<.42:
                play("sfx_paper_bend",-6.5,1.1)
            if t>=.65:
                store_sheet(0)
                enter("free")
        "put_down":
            var dur=.58 if transfer_on_surface else .72
            var look_ang=atan2(transfer_to.x-pawn.position.x,transfer_to.z-pawn.position.z)
            actor.actor.rotation.y=lerp_angle(start_yaw,look_ang,smoothstep(0.,.22,t))
            var k_kind:String=active_transfer.kind
            var rest_pos=transfer_to+UP*item_rest_y_offset(k_kind)
            if transfer_on_surface:
                actor.choose(Hero.IDLE)
                actor.advance(dt)
                hands.set_height(transfer_to.y)
                var f_desk=27.-13.*smoothstep(0.,.32,t)-14.*smoothstep(.34,dur,t)
                hands.apply_pose(hands.layer("Desk_PickPlace",f_desk),"place_surf",.08)
            else:
                var crouch_in=t<.40
                actor.choose(Hero.CROUCH if crouch_in else Hero.IDLE)
                actor.advance(dt)
                var sk_p=actor.active_rig()
                var w_arm=sin(PI*clampf(t/dur,0.,1.))
                hands.overlay_two_hand_carry(sk_p,0.,w_arm,.85)
            var u_drop=smoothstep(0.,.36,t)
            active_transfer.node.position=transfer_from.lerp(rest_pos,u_drop)
            active_transfer.node.rotation=Vector3((.03 if k_kind=="oar" else 0.)*u_drop,actor.actor.rotation.y,0.)
            if t>=.36 and t-.36<dt*1.2:
                play("sfx_item_place",-5.5,1.0)
            if t>=dur:
                active_transfer.node.position=rest_pos
                placed_items.append(active_transfer)
                active_transfer={}
                actor.actor.position=O
                refresh_light_state()
                enter("free")
        "pick_up":
            var dur=.58 if transfer_on_surface else .72
            var look_ang=atan2(transfer_to.x-pawn.position.x,transfer_to.z-pawn.position.z)
            actor.actor.rotation.y=lerp_angle(start_yaw,look_ang,smoothstep(0.,.22,t))
            var k_kind:String=active_transfer.kind
            var sk_u:Skeleton3D=actor.active_rig()
            var hand_goal=pawn.position+actor.actor.basis.z.normalized()*.24+UP*.82
            if transfer_on_surface:
                actor.choose(Hero.IDLE)
                actor.advance(dt)
                hands.set_height(transfer_to.y)
                var f_up=14.*smoothstep(0.,.28,t)+13.*smoothstep(.30,dur,t)
                hands.apply_pose(hands.layer("Desk_PickPlace",f_up),"pick_surf",.08)
                hand_goal=actor.rig.to_global(hands.key_pinch_local())+UP*.05
            else:
                var crouch_down=t<.38
                actor.choose(Hero.CROUCH if crouch_down else Hero.IDLE)
                actor.advance(dt)
                sk_u=actor.active_rig()
                var w_reach=sin(PI*clampf(t/dur,0.,1.))
                hand_goal=hands.overlay_two_hand_carry(sk_u,0.,maxf(.35,w_reach),1.-smoothstep(.30,dur,t))
            if t>=.30:
                var u_lift=smoothstep(.30,dur,t)
                active_transfer.node.position=transfer_from.lerp(hand_goal,u_lift)
            if t>=.30 and t-.30<dt*1.2:
                play("sfx_item_pickup",-5.5,1.0)
            if t>=dur:
                var old_node:Node3D=active_transfer.node
                var k_grant:String=active_transfer.kind
                var sp_pos:Vector3=active_transfer.pos
                var sp_surf:bool=bool(active_transfer.surface)
                old_node.queue_free()
                active_transfer={}
                grant_held_kind(k_grant,sp_pos,sp_surf)
                actor.actor.position=O
                enter("free")
        "mirror":
            place(MIRROR+MIRROR_FACING*.785+Vector3(.040125,.004,.144534),1.84159)
            actor.choose(Hero.IDLE)
            actor.advance(dt)
            if t>4.74:
                stage=2 if item==0 and stage<3 else stage
                enter("free")
        "fly":
            actor.choose(Hero.IDLE)
            actor.advance(dt)
            var u=smoothstep(.04,4.97,t)
            if t<.61:
                hands.apply_pose(hands.layer("Desk_PickPlace",27.-15.*smoothstep(.02,.59,t)),"release",.24)
            skylantern.position=fold_from.lerp(Vector3(-3.2,13.8,-28.0),u)+Vector3(.45*sin(u*6.28),1.15*sin(PI*u),0)
            prop_light.position=skylantern.position
            prop_light.light_energy=(2.+11.*sin(smoothstep(3.54,5.82,t)*PI))*clampf(fire_craft_buff,.9,1.45)
            day=smoothstep(3.98,6.18,t)
            if t>7.85:
                stage=5
                wide=5.2
                pitch=.082
                yaw=0.
                enter("free")
        "pluck_leaf":
            var lf_world=leaf_goal
            var dir_from_tree=(lf_world-LEAF_TREE_POS).slide(UP)
            if dir_from_tree.length()<.1:dir_from_tree=Vector3(-1,0,-.4)
            var pick_spot=lf_world.slide(UP)+dir_from_tree.normalized()*.32+UP*.008
            var look_ang=atan2(lf_world.x-pick_spot.x,lf_world.z-pick_spot.z)
            pick_spot-=Basis(UP,look_ang).x*.122
            place(pick_spot,look_ang,.45)
            actor.choose(Hero.IDLE)
            actor.rig.reset_bone_poses()
            actor.advance(dt)
            var lift=smoothstep(.09,.56,t)*(1.-smoothstep(.73,1.21,t))
            var base_palm=hands.palm_space(".L")
            hands.overlay_on(actor.rig,"Walk_Carry",5.,".L",lift)
            hands.prepare_grip(".L",hands.sample("Chime_Sway_5Way",0),".R",lift,base_palm)
            var touch=hands.reach_pin(".L",lf_world,lift,null,.75)
            if auto and t>=.62 and t-dt<.62:print("PLUCK ",lf_world," pinch=",touch," gap=",touch.distance_to(lf_world))
            if t>.68 and not plucked:
                plucked=true
                var li=next_leaf_idx()
                if li>=0:
                    hanging_leaves[li][2]=false
                    hanging_leaves[li][0].hide()
                play("sfx_pluck_leaf",-4.0,rand(.97,1.04))
            if t>1.22:
                actor.rig.reset_bone_poses()
                actor.advance(0.)
                stage=5
                store_sheet(1)
                enter("free")
        "cut_branch":
            var br_world=tree_branch.to_global(Vector3(-.169,-.033,.086))
            var cut_spot=br_world.slide(UP)+Vector3(.116,.008,.459)
            place(cut_spot,PI+.44,.38)
            actor.choose(Hero.IDLE)
            actor.rig.reset_bone_poses()
            actor.advance(dt)
            var reach_cut=smoothstep(.07,.48,t)*(1.-smoothstep(.76,1.22,t))
            var dir_cut=Vector3(-.337,.718,-.610).normalized()
            hands.overlay_on(actor.rig,"Walk_Carry",4.,".R",1.)
            var close=smoothstep(.535,.659,t)
            var blade=lerpf(-.16,hands.OPEN,smoothstep(.12,.45,t))
            blade=lerpf(blade,hands.CLOSE,close)
            blade=lerpf(blade,-.16,smoothstep(.743,1.086,t))
            var edge=hands.snip(held_scissors,cut_rings,br_world,dir_cut,reach_cut,blade)
            if auto and t>=.62 and t-dt<.62:print("SNIP ",br_world," edge=",edge," gap=",edge.distance_to(br_world))
            if t>.66 and t-dt<=.66:play("sfx_scissors_snip",-2.8,1.0)
            if t>.68 and not has_oar:
                has_oar=true
                tree_branch.hide()
                play("sfx_item_pickup",-6.0,.95)
                say("咔嚓！剪下细长纸枝握在手中（3 号栏·船桨）！现在可直接登船划渡，或回草稿台按 R 重折叶舟。",4.8)
            if t>1.25:
                equipped=3
                actor.rig.reset_bone_poses()
                actor.advance(0.)
                enter("free")
        "inflate_water":
            place(Vector3(2.22,.008,-1.52),PI,.32)
            actor.choose(Hero.IDLE)
            actor.advance(dt)
            hands.set_height(.731)
            hands.apply_pose(hands.layer("Desk_PickPlace",27.-18.*smoothstep(.02,.52,t)),"toss",.10)
            var target_node:Node3D=paper_boat if inflate_kind==1 else lily_pads[pads_in_water][0]
            var small_sc=.34 if inflate_kind==1 else .25
            var full_sc=1.62 if inflate_kind==1 else PAD_SCALE
            target_node.show()
            if t<.48:
                var u_arc=smoothstep(0.,.48,t)
                target_node.position=inflate_from.lerp(inflate_to,u_arc)+UP*(.32*sin(PI*u_arc))
                target_node.scale=V*small_sc
            else:
                if t-.48<dt*1.1:
                    play("sfx_water_inflate",-3.2,1.0 if inflate_kind==1 else 1.05)
                var u_sw=clampf((t-.48)/.86,0.,1.)
                var elastic=1.+1.65*pow(u_sw-1.,3.)+.65*pow(u_sw-1.,2.)
                target_node.position=inflate_to+UP*(.02*sin(u_sw*PI*3.))
                target_node.scale=V*lerpf(small_sc,full_sc,elastic)
                water_ripple.show()
                water_ripple.position=Vector3(inflate_to.x,.02,inflate_to.z)
                water_ripple.scale=Vector3(lerpf(.35,2.45,u_sw),maxf(.05,1.-u_sw),lerpf(.35,2.45,u_sw))
                water_ripple.rotation.y=u_sw*1.8
            if t>1.42:
                water_ripple.hide()
                target_node.position=inflate_to
                target_node.scale=V*full_sc
                if inflate_kind==1:
                    boat_in_water=true
                    boat_at_far=false
                    if has_oar:say("掌心小叶舟已在栈桥正前方吸水膨胀浮稳！走近按 E 登船划桨渡河。",4.5)
                    else:say("掌心小叶舟已在栈桥正前方吸水膨胀浮稳！按 E 可先上船体验，折把叶脉剪刀去树上剪枝作桨即可划走。",4.8)
                else:
                    lily_cols[pads_in_water].disabled=false
                    pads_in_water+=1
                    if pads_in_water>=PAD_COUNT:
                        dock_gate.disabled=true
                        secured=true
                        say("第 6 片瓦楞荷叶浮垫已铺齐！无需船桨，直接踏着 6 片荷叶跳过青溪登上对岸纸镇木码头吧！",4.8)
                    elif has_oar:
                        say("青溪阔叶纸舒展成了浮叶（"+str(pads_in_water)+"/"+str(PAD_COUNT)+"）！可直接按 E 用树枝撑划浮叶过河，或继续摘叶铺满 6 片浮桥。",4.8)
                    else:
                        say("一叶舒展一垫（已铺 "+str(pads_in_water)+"/"+str(PAD_COUNT)+" 片）！继续摘叶铺满 6 片浮桥，或折叶脉剪刀剪枝撑筏过河。",4.8)
                enter("free")
        "sail":
            var sail_dur=5.8/clampf(lerpf(.86,1.28,clampf((wood_craft_buff-.72)/.73,0.,1.)),.85,1.28)
            var u=smoothstep(0.,sail_dur,t)
            var vessel:Node3D=paper_boat if sail_mode=="boat" else lily_pads[0][0]
            var y_stand=DECK_TOP*vessel.scale.y if sail_mode=="boat" else .037
            vessel.position=sail_from.lerp(sail_to,u)+UP*((.007 if sail_mode=="boat" else .002)*sin(t*5.2))
            vessel.rotation=Vector3(.032*sin(t*4.4),PI if (sail_mode=="boat" and sail_to.z>sail_from.z) else 0.,.036*cos(t*3.7))
            if sail_mode=="raft":
                lily_pads[0][1]=Vector3(vessel.position.x,LOTUS_LINE,vessel.position.z)
                lily_cols[0].get_parent().position=vessel.position-UP*.08
            pawn.position=vessel.to_global(Vector3(0,y_stand,.02)/vessel.scale)
            actor.actor.basis=vessel.basis.orthonormalized()*Basis(UP,PI if sail_mode=="boat" or sail_to.z<sail_from.z else 0.)*Basis.from_scale(V*1.22)
            actor.rig.reset_bone_poses()
            actor.choose(Hero.IDLE)
            actor.advance(dt)
            actor.row(hands,t*TAU/1.76,sail_mode=="boat")
            if int((t+1.52)/1.76)>int((t-dt+1.52)/1.76) and u>.05 and u<.94:soundscape.play_oar_stroke()
            if t>sail_dur+.18:
                actor.rig.reset_bone_poses()
                actor.advance(0.)
                actor.actor.rotation=Vector3(0,PI if sail_to.z<sail_from.z else 0.,0)
                var reached_far=(sail_to.z<-8.0)
                if sail_mode=="boat":boat_at_far=reached_far
                else:raft_at_far=reached_far
                secured=true
                pawn.position=Vector3(1.55,.66,-14.85) if reached_far else Vector3(2.15,.01,-.42)
                yaw=0. if reached_far else PI
                pitch=.12
                enter("free")
        "in_boat":
            boat_rock=move_toward(boat_rock,0.,dt*1.55)
            var base_pos:Vector3=boat_dock_pos(boat_at_far)
            var rock_s:float=boat_rock*sin(t*13.0)
            paper_boat.position=base_pos+UP*(.008*sin(tm*2.3)+.014*absf(rock_s))
            paper_boat.rotation=Vector3(.026*cos(tm*2.4)+.045*rock_s,PI if boat_at_far else 0.,.036*sin(tm*1.9)+.115*rock_s)
            var y_deck:float=DECK_TOP*paper_boat.scale.y
            pawn.position=paper_boat.to_global(Vector3(0,y_deck,.02)/paper_boat.scale)
            actor.actor.basis=paper_boat.basis.orthonormalized()*Basis(UP,PI)*Basis.from_scale(V*1.22)
            actor.rig.reset_bone_poses()
            actor.choose(Hero.IDLE)
            actor.advance(dt)
            actor.bend(hands,.036,true)
        "drown":
            # Real Blender-authored water-flailing/swimming struggle cycle chest-deep in the river, then sink & respawn
            var sink_k:float=smoothstep(1.55,2.35,t)
            var bob:float=.055*sin(t*7.8)*(1.-sink_k*.65)
            var y_water:float=lerpf(-1.02,-1.52,sink_k)+bob
            var drift_x:float=.09*sin(t*3.2)
            pawn.position=Vector3(drown_pos.x+drift_x,y_water,drown_pos.z+.06*cos(t*2.6))
            actor.actor.rotation=Vector3(0.,lerp_angle(start_yaw,0.,smoothstep(0.,.45,t)),0.)
            actor.actor.position=O
            actor.choose(Hero.WATER)
            actor.advance(dt*1.18)
            var rip_u:float=fposmod(t,.56)/.56
            water_ripple.show()
            water_ripple.position=Vector3(pawn.position.x,.024,pawn.position.z)
            water_ripple.scale=Vector3(lerpf(.42,2.15,rip_u),maxf(.08,1.-rip_u),lerpf(.42,2.15,rip_u))
            water_ripple.rotation.y=t*2.2
            if (t>=.55 and t-dt<.55) or (t>=1.15 and t-dt<1.15) or (t>=1.70 and t-dt<1.70):
                play("sfx_water_inflate",-5.5,rand(.74,.92))
            drown_fade=smoothstep(1.55,2.32,t)
            if t>=2.55:
                water_ripple.hide()
                drown_fade=0.
                pawn.position=drown_respawn
                actor.actor.rotation=Vector3(0.,PI,0.)
                actor.choose(Hero.IDLE)
                actor.advance(0.)
                yaw=0.
                pitch=.18
                say("好险……退回岸边了，青溪深水会淹人，乘乌篷船或踏荷叶浮桥过河吧。",4.2)
                enter("free")
        "dialogue":
            if dialogue_npc!=null and is_instance_valid(dialogue_npc):
                var d_to:Vector3=dialogue_npc.global_position-pawn.position
                var face_npc:float=atan2(d_to.x,d_to.z)
                actor.actor.rotation.y=lerp_angle(actor.actor.rotation.y,face_npc,1.-exp(-dt*10.))
            elif action_point!=O and flat(action_point)>0.12 and flat(action_point)<6.0:
                var d_ap:Vector3=action_point-pawn.position
                var face_ap:float=atan2(d_ap.x,d_ap.z)
                actor.actor.rotation.y=lerp_angle(actor.actor.rotation.y,face_ap,1.-exp(-dt*9.))
            actor.choose(Hero.IDLE)
            actor.advance(dt)
        "workbench":
            # Step Chloe neatly outside the overhead lens FOV (works cleanly on ground floor, Skylight 2F/3F & School Classroom!)
            var floor_y:float=(bench.y-.76) if bench.y>2.0 else .01
            var side_stand:Vector3
            if bench==ANNEX_2F_BENCH or bench==ANNEX_3F_BENCH:
                side_stand=Vector3(bench.x,floor_y,bench.z-1.25)
                place(side_stand,0.0,.42)
            elif bench.distance_to(SCHOOL_ROUND_TABLE)<1.2:
                side_stand=Vector3(bench.x-1.15,12.75,bench.z+0.25)
                place(side_stand,PI*0.5,.42)
            else:
                var side_off_x:float=-(1.36 if bench==LEAF_BENCH_POS else 1.08)
                side_stand=Vector3(bench.x+side_off_x,floor_y,bench.z+.12)
                place(side_stand,PI*.5,.42)
            actor.choose(Hero.IDLE)
            actor.advance(dt)

func _in_manifest_box(p:Vector3,key:String)->bool:
    if not town_manifest.has(key):return false
    var b:Dictionary=town_manifest[key]
    return p.x>=float(b.x_min) and p.x<=float(b.x_max) and p.z>=float(b.z_min) and p.z<=float(b.z_max) and p.y>=float(b.y_min) and p.y<=float(b.y_max)

func _ch2_indoor_zone(p:Vector3)->String:
    if p.z>-68.0:return ""
    if _in_manifest_box(p,"sky_indoor_godot"):return "sky"
    if _in_manifest_box(p,"tower_indoor_godot"):return "tower"
    if _in_manifest_box(p,"school_indoor_godot"):return "school"
    return ""

func lens(dt):
    var p=pawn.position
    var center=p+UP*(.72 if crouch else .88)
    if state=="free" and ready_cam and (jump_phase==2 or land_time<.38):
        var dy=p.y-jump_origin_y
        var aim_y=p.y
        if jump_phase==2:
            var outside=maxf(0.,absf(dy)-.16)
            aim_y=jump_origin_y+signf(dy)*outside*lerpf(.55,1.,smoothstep(.95,1.9,outside))
        follow_y=lerpf(follow_y,aim_y,1.-exp(-dt*(10. if jump_phase==2 else 15.)))
        center.y+=follow_y-p.y
    else:
        follow_y=p.y
    var ch2_zone:String=_ch2_indoor_zone(p)
    var cap_goal:float=1.82 if ch2_zone in ["sky","tower"] else (2.35 if ch2_zone=="school" else 5.5)
    _ch2_reach_cap=lerpf(_ch2_reach_cap,cap_goal,1.-exp(-dt*8.0)) if ready_cam else cap_goal
    var eff_reach:float=minf(reach,_ch2_reach_cap)
    var back=Vector3(0,sin(pitch),cos(pitch)).rotated(UP,yaw)
    var eye=center+back*eff_reach
    var fov=60. if ch2_zone!="" else 55.
    var rate=12.
    var camera_up=UP
    if state in ["free","put_down","pick_up","in_boat"]:
        var ray=PhysicsRayQueryParameters3D.create(center,eye,2,[pawn.get_rid()])
        var hit=get_world_3d().direct_space_state.intersect_ray(ray)
        if hit:eye=center+back*maxf(.52,center.distance_to(hit.position)-.22)
        if ch2_zone=="school":
            eye.y=clampf(eye.y,13.10,16.72)
        elif p.z>12.05 and abs(p.x)<4.60:
            eye.y=maxf(eye.y,.263)
            eye.z=clampf(eye.z,12.22,18.98)
            eye.x=clampf(eye.x,-4.38,4.38)
            eye.y=minf(eye.y,5.97-.626*absf(eye.z-15.65))
            if eye.x<-.28 and eye.z<15.6 and p.y<.85:eye.y=minf(eye.y,2.24)
            if p.y>2.2:eye.y=maxf(eye.y,2.84)
        else:eye.y=maxf(eye.y,.204)
        if p.z<11.99 and eye.z>11.71 and absf(eye.x)<4.65 and absf(p.x+3.45)>.69:eye.z=11.71
        if state=="free" and wide>0. and not arrived and p.z<3.12:
            if held(KEY_W) or held(KEY_A) or held(KEY_S) or held(KEY_D):wide=0.
            else:
                eye=Vector3(-.35,2.15,2.45)
                center=Vector3(2.6,4.6,-32.0)
                fov=64.
                rate=3.8
        if state=="free" and arrived and wide>0.:
            if held(KEY_W) or held(KEY_A) or held(KEY_S) or held(KEY_D):wide=0.
            else:
                eye=Vector3(1.8,2.6,-14.8)
                center=Vector3(4.8,6.2,-38.5)
                fov=60.
                rate=3.2
    if state=="gather":
        center=p+actor.actor.basis.z.normalized()*.26+UP*.91
        eye=center+Vector3(-1.28,.37,.18)
        fov=54.
        rate=16.
    if state=="wake":
        var shot=wake_view(t+.000001)
        eye=shot[0]
        center=shot[1]
        camera_up=shot[2]
        fov=shot[3]
    if state=="mirror":
        eye=Vector3(2.227344,2.048,12.77293)
        center=MIRROR_CENTER+Vector3(.05885,.045,.21198)
        fov=lerpf(58.,47.,smoothstep(.0,2.1,t))
        rate=5.
    if state=="workbench":
        center=bench+Vector3(0.,.01,.03)
        eye=bench+Vector3(0.,.96,.44)
        fov=40.
        rate=9.5
    if state in WORK:
        center=bench+Vector3(0,.004,0)
        eye=center+Vector3(0,2.26,0)
        camera_up=Vector3.FORWARD
        fov=15.6
        rate=18.
        if state=="unseal" and t<1.26:
            var k=smoothstep(.62,1.26,t)
            var side_off=Vector3(-.92,.62,.74) if bench.y<.6 else Vector3(.853,.434,.689)
            center=(form.position+UP*.09*(1.-k)).lerp(bench+Vector3(0,.004,0),k)
            eye=center+side_off.lerp(Vector3(0,2.26,0),k)
            camera_up=UP.lerp(Vector3.FORWARD,k).normalized()
            fov=lerpf(48.,15.6,k)
        if state=="pop":
            var closeup=smoothstep(.28,.95,t)
            center+=UP*([.11,.08,.09][chosen]*closeup if leaf_mode else [.136,.093,.189][chosen]*closeup)
            eye=eye.lerp(bench+Vector3(.46,.52,-.64),closeup)
            camera_up=Vector3.FORWARD.lerp(UP,closeup).normalized()
            fov=lerpf(15.6,44.,closeup)
    if state=="fly":
        var k=smoothstep(2.2,6.05,t)
        center=(skylantern.position-UP*.123).lerp(Vector3(2.6,4.6,-32.0),k)
        eye=Vector3(-1.31,1.22,3.313).lerp(Vector3(-.35,2.15,2.45),k)
        fov=lerpf(52.,64.,k)
        rate=4.6
    grip_fill.omni_range=1.08
    grip_fill.visible=state in ["cut_branch","pluck_leaf"]
    if grip_fill.visible:
        var anchor=leaf_goal if state=="pluck_leaf" else tree_branch.global_position
        grip_fill.position=anchor+(Vector3(-.452,.06,-.264) if state=="pluck_leaf" else Vector3(.324,.061,.317))
        grip_fill.light_energy=.195*smoothstep(.04,.365,t)*(1.-smoothstep(.84,1.21,t))
    if state=="free" and p.z<11.5 and day<.5 and item and equipped!=1:
        grip_fill.visible=true
        grip_fill.omni_range=2.3
        grip_fill.position=p+actor.actor.basis.orthonormalized()*Vector3(-.42,1.49,.85)
        grip_fill.light_energy=.39
    if state=="pluck_leaf":
        center=leaf_goal+Vector3(-.046,-.137,.08)
        eye=center+Vector3(-.46,-.102,.018)
        fov=66.8
        rate=11.
    if state=="cut_branch":
        center=tree_branch.global_position+Vector3(-.115,-.127,.241)
        eye=center+Vector3(.971,.135,-.115)
        fov=34.
        rate=13.
    if state=="inflate_water":
        center=inflate_to+Vector3(0,.22,.35)
        eye=Vector3(.38,1.52,.15)
        fov=54.
        rate=7.
    if state=="dialogue":
        if dialogue_npc!=null and is_instance_valid(dialogue_npc):
            var p_mid:Vector3=(p+dialogue_npc.global_position)*0.5+UP*1.05
            var axis_vec:Vector3=(dialogue_npc.global_position-p).slide(UP)
            if axis_vec.length()<0.1:axis_vec=Vector3.FORWARD
            var fwd_d:Vector3=axis_vec.normalized()
            var right_d:Vector3=fwd_d.cross(UP).normalized()
            center=p_mid
            eye=p_mid-fwd_d*2.35+right_d*1.65+UP*0.42
            var d_ray=PhysicsRayQueryParameters3D.create(center,eye,3,[pawn.get_rid()])
            var d_hit=get_world_3d().direct_space_state.intersect_ray(d_ray)
            if d_hit:eye=center+(eye-center).normalized()*maxf(1.2,center.distance_to(d_hit.position)-.25)
            grip_fill.visible=true
            grip_fill.position=p_mid+right_d*0.95+UP*0.85
            grip_fill.omni_range=5.5
            grip_fill.light_energy=1.35
            fov=48.
            rate=7.5
        else:
            var has_ap:bool=action_point!=O and p.distance_to(action_point)<6.5
            center=(p+UP*.98).lerp(action_point,0.36) if has_ap else (p+UP*1.02)
            var fwd_s:Vector3=((action_point-p).slide(UP)) if has_ap else actor.actor.basis.z
            if fwd_s.length()<0.08:fwd_s=Vector3.FORWARD
            fwd_s=fwd_s.normalized()
            var right_s:Vector3=fwd_s.cross(UP).normalized()
            var dist_back:float=1.68 if ch2_zone!="" else 2.05
            var cand_r:Vector3=center-fwd_s*dist_back+right_s*1.12+UP*0.48
            var cand_l:Vector3=center-fwd_s*dist_back-right_s*1.12+UP*0.48
            var sp_st:=get_world_3d().direct_space_state
            var hr:Dictionary=sp_st.intersect_ray(PhysicsRayQueryParameters3D.create(center,cand_r,3,[pawn.get_rid()]))
            var hl:Dictionary=sp_st.intersect_ray(PhysicsRayQueryParameters3D.create(center,cand_l,3,[pawn.get_rid()]))
            var clr_r:float=center.distance_to(hr.position) if not hr.is_empty() else cand_r.distance_to(center)
            var clr_l:float=center.distance_to(hl.position) if not hl.is_empty() else cand_l.distance_to(center)
            var best_cand:Vector3=cand_r if clr_r>=clr_l else cand_l
            var best_hit:Dictionary=hr if clr_r>=clr_l else hl
            eye=center+(best_cand-center).normalized()*maxf(1.05,center.distance_to(best_hit.position)-.24) if not best_hit.is_empty() else best_cand
            if ch2_zone=="school":eye.y=clampf(eye.y,13.15,16.70)
            fov=52.
            rate=7.0
    if fire_swallow_flight_t>=0.0:
        # Cinematic wide shot framing Balcony, Fire Swallow soaring across gap, & Bell Tower Belfry!
        var sf:Vector3=_mvec("sky_swallow_from",Vector3(10.65,20.97,-80.55))
        var st_p:Vector3=_mvec("sky_swallow_to",Vector3(7.965,21.17,-80.56))
        center=(sf+st_p)*0.5
        eye=center+Vector3(4.2,2.2,6.2)
        fov=54.
        rate=10.5
    if state=="drown":
        grip_fill.visible=true
        grip_fill.position=Vector3(pawn.position.x-.85,1.25,pawn.position.z+1.15)
        grip_fill.omni_range=3.8
        grip_fill.light_energy=1.15
        center=Vector3(drown_pos.x,.22,drown_pos.z)
        eye=Vector3(drown_pos.x-1.45,1.18,drown_pos.z+2.25)
        fov=52.
        rate=7.5
    if state=="sail":
        grip_fill.visible=true
        grip_fill.position=p+actor.actor.global_basis.orthonormalized()*Vector3(.44,1.65,1.06)
        grip_fill.omni_range=3.25
        grip_fill.light_energy=.98
        var vessel_pos=paper_boat.position if sail_mode=="boat" else lily_pads[0][0].position
        center=vessel_pos+Vector3(.35,1.05,-4.8)
        eye=vessel_pos+Vector3(-2.65,1.62,2.85)
        fov=60.
        rate=5.2
    if state=="free" and t<.22 and equipped==1 and (item==1 or item==3) and flat(bench)<.896:
        eye=p+Vector3(1.142,1.236,-.746)
        center=p+Vector3(.13,.946,-.183)
        fov=48.
    if auto and route.shot.size()>0:
        eye=route.shot[0]
        center=route.shot[1]
        fov=route.shot[2]
        rate=route.shot[3]
        camera_up=UP
    var xf=Transform3D(Basis.IDENTITY,eye).looking_at(center,camera_up)
    var blend=1.-exp(-dt*rate) if ready_cam and state!="wake" else 1.
    var direct=state in ["free","in_boat"] and not auto and wide<=0. and (mouse_orbit or t>.38)
    camera.transform=xf if direct or state=="wake" else camera.transform.interpolate_with(xf,blend)
    camera.fov=lerpf(camera.fov,fov,blend)
    ready_cam=true
    camera.set_cull_mask_value(3,not (p.z<12.34 and eye.z>11.78 and absf(p.x+3.45)<.76))
    mirrors()

func _physics_process(dt):
    frame+=1
    tm+=dt
    t+=dt
    wide=maxf(0.,wide-dt)
    remaining=maxf(0.,remaining-dt)
    if door_gap>0.:
        door_gap=minf(door_gap+dt*1.52,1.)
        door.rotation.y=1.6*smoothstep(0.,1.,door_gap)
        entrance.disabled=door_gap>.64
    if auto:route.advance(dt)
    books.tick(self)
    if book_open:
        reveal=minf(1.,reveal+dt/.65)
        if reveal>=1.:unread[page_idx]=false
        pawn.velocity=O
        soundscape.tick(dt,pawn.position,p_inside(),door_gap,day,state)
        cues()
        ui.queue_redraw()
        if auto:route.observe()
        return
    flash=maxf(0.,flash-dt)
    if state=="free":motor(dt)
    elif state in WORK:paper_action(dt)
    else:action(dt)
    lights(dt)
    aureole.visible=(state in WORK and not leaf_mode) or state=="workbench"
    if state=="workbench":
        var is_water_bench:bool=(workbench.sheet.paper_type=="wood")
        var is_sound_bench:bool=(workbench.sheet.paper_type=="sound")
        aureole.light_color=Color("d6c9f6") if is_sound_bench else (Color("dff4ee") if is_water_bench else Color("ffe6b8"))
        aureole.light_energy=(.78 if is_sound_bench else (.68 if is_water_bench else (.82+.10*sin(tm*3.4))))
        aureole.omni_range=2.6
        aureole.position=bench+Vector3(.12,.78,.18)
    else:
        aureole.light_color=Color("ffe7b4")
        aureole.light_energy=.21+.052*sin(tm*3.4)
        aureole.omni_range=1.84
        aureole.position=bench+Vector3(.064,.732,-.071)
    atmosphere(dt,pawn.position,active_lamp_world_pos(),state=="sail" and sail_mode=="raft")
    _snap_npcs_to_ground()
    tick_annex_1f_illumination(dt)
    var active_speaker:Node3D=null
    if state=="dialogue" and dialogue_idx<dialogue_lines.size():
        var sp_name:String=str(dialogue_lines[dialogue_idx].get("speaker",""))
        if sp_name=="双胞胎姐姐" and npc_twin_sister!=null:
            active_speaker=npc_twin_sister
        elif sp_name=="双胞胎弟弟" and npc_twin_brother!=null:
            active_speaker=npc_twin_brother
        elif sp_name.begins_with("Mark") and npc_mark!=null:
            active_speaker=npc_mark
        elif ("Corner" in sp_name or sp_name.begins_with("小狗")) and npc_corner!=null:
            active_speaker=npc_corner
        elif sp_name!="Chloe" and dialogue_npc!=null:
            active_speaker=dialogue_npc
    tick_town_world(dt,pawn.position,active_speaker)
    lens(dt)
    cues()
    soundscape.tick(dt,pawn.position,p_inside(),door_gap,day,state)
    ui.queue_redraw()
    if auto:route.observe()
    if "intro" in qargs:
        if frame==544:stop_audio()
        if frame>=568:get_tree().quit()
    if audit and frame>120 and frame%6==0:fps_log.append(Engine.get_frames_per_second())
    if audit and frame==342:stop_audio()
    if audit and frame==360:
        print("STATUS viewport=",get_viewport().size," glow=",env.glow_enabled," SSAO=",env.ssao_enabled," SSR=",env.ssr_enabled," bodies=",PhysicsServer3D.get_process_info(PhysicsServer3D.INFO_ACTIVE_OBJECTS))
        print("ENTRY_TEST ",entry," ",JSON.stringify(fps_log))
        get_tree().quit()

func _process(_dt):
    if state=="wake" and (movie or "intro" in qargs):
        if wake_capture_frame in [0,30,55,89,90,102,104,170,211]:
            print("WAKE_CAPTURE ",wake_capture_frame," ",t," ",wake_anim.current_animation_position," ",camera.position)
        wake_capture_frame+=1
    if auto and route!=null and route.pending.size()>0:
        var names=route.pending.duplicate()
        route.pending.clear()
        await RenderingServer.frame_post_draw
        var img=get_viewport().get_texture().get_image()
        for n in names:
            if n.begins_with("sequence/"):img.save_jpg("res://dev/stills/"+n+".jpg",.96)
            else:img.save_png("res://dev/stills/"+n+".png")

func _exit_tree():
    stop_audio()
    super._exit_tree()

func stop_audio():
    soundscape.stop_all()
    for n in get_children():
        if n is AudioStreamPlayer:
            n.stop()
            n.stream=null
    ambient.clear()
    effects.clear()

