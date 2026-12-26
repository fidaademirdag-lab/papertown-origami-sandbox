extends RefCounted
## 主骨架与服装修形的原始片段共用 24 fps 时钟。
const SOURCE := preload("res://assets/chloe_v2/Chloe_Movement_v2.glb")
const Bridge := preload("res://scripts/chloe_motion_join.gd")
const IDLE := &"Chloe_Idle"
const WALK := &"Chloe_Walk"
const JOG := &"Chloe_Jog"
const RUN := &"Chloe_Run"
const UPSTAIRS := &"Chloe_Upstairs"
const DOWNSTAIRS := &"Chloe_Downstairs"
const JUMP_START := &"Chloe_Jump_Start"
const JUMP_AIR := &"Chloe_Jump_Air"
const JUMP_LAND := &"Chloe_Jump_Land"
const JUMP := &"Chloe_Jump_Full"
const CROUCH := &"Chloe_Crouch_Idle"
const LOW_WALK := &"Chloe_Crouch_Fwd"
const PICK := &"Chloe_Crouch_Pick_Place"
const CARRY := &"Chloe_Walk_Carry"
const WATER := &"Chloe_Water_Struggle"
const LEG_RATIO := 50.40 / 58.80
const STRIDE := .74 * LEG_RATIO
const DIST := {
    WALK: STRIDE,
    JOG: 1.19 * LEG_RATIO,
    RUN: 1.4 * LEG_RATIO,
    LOW_WALK: .504 * LEG_RATIO,
    CARRY: .802 * LEG_RATIO,
    UPSTAIRS: .62 * LEG_RATIO,
    DOWNSTAIRS: .62 * LEG_RATIO,
}
const LIBRARY := [IDLE,WALK,JOG,RUN,UPSTAIRS,DOWNSTAIRS,JUMP_START,JUMP_AIR,JUMP_LAND,JUMP,CROUCH,LOW_WALK,PICK,CARRY]
const AUX := {CROUCH:preload("res://assets/chloe_v2/Chloe_Aux11_v2.glb"),LOW_WALK:preload("res://assets/chloe_v2/Chloe_Aux12_v2.glb"),PICK:preload("res://assets/chloe_v2/Chloe_Aux13_v2.glb"),CARRY:preload("res://assets/chloe_v2/Chloe_Aux15_v2.glb")}
const STANDALONE_AUX := {WATER:preload("res://assets/chloe_v2/Chloe_Water_v2.glb")}
var skins := {}
var skin_rigs := {}
var special: AnimationPlayer
var delay := 0.

var actor: Node3D
var rig: Skeleton3D
var player: AnimationPlayer
var entry: Skeleton3D
var to_cart: Bridge
var take_home: Dictionary
var current := &""
var travel := Vector3.ZERO

func attach(parent: Node3D) -> void:
    actor = SOURCE.instantiate()
    parent.add_child(actor)
    rig = actor.find_children("*","Skeleton3D",true,false)[0]
    player = actor.get_node("AnimationPlayer")
    player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    assert(player.get_animation_list().size()==LIBRARY.size())
    for label in LIBRARY:
        assert(player.has_animation(label))
        if label in DIST or label in [IDLE,CROUCH]:
            player.get_animation(label).loop_mode = Animation.LOOP_LINEAR
    for label in AUX:
        var skin:Node3D = AUX[label].instantiate()
        actor.add_child(skin)
        skin.hide()
        skins[label]=skin
        skin_rigs[label]=skin.find_children("*","Skeleton3D",true,false)[0]
        var ap:AnimationPlayer = skin.get_node("AnimationPlayer")
        ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
        ap.get_animation(label).loop_mode=player.get_animation(label).loop_mode
    for label in STANDALONE_AUX:
        var skin:Node3D = STANDALONE_AUX[label].instantiate()
        actor.add_child(skin)
        skin.hide()
        skins[label]=skin
        skin_rigs[label]=skin.find_children("*","Skeleton3D",true,false)[0]
        var ap:AnimationPlayer = skin.get_node("AnimationPlayer")
        ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
        ap.get_animation(label).loop_mode=Animation.LOOP_LINEAR
    assert(rig.get_bone_count() == 106 and rig.find_bone("DEF-SleeveSwing.R") >= 0)
    print("MOVEMENT ",SOURCE.resource_path," ",rig.get_bone_count()," bones ",player.get_animation_list())

func active_rig() -> Skeleton3D:
    if not rig.visible and skin_rigs.has(current):
        return skin_rigs[current]
    return rig

func choose(label: StringName) -> void:
    if driving:
        driving=false
        current=&""
        rig.reset_bone_poses()
    if current == label and actor.visible: return
    actor.show()
    if STANDALONE_AUX.has(label):
        current = label
        travel = actor.global_position
        for item in skins.values(): item.hide()
        rig.hide()
        skins[label].show()
        special = skins[label].get_node("AnimationPlayer")
        special.play(label, 0.)
        special.advance(0.)
        delay = 0.
        return

    var phase := -1.
    if current in DIST and label in DIST:
        phase = player.current_animation_position/player.current_animation_length
    var blend := .15 if current!=&"" and label!=PICK and current!=PICK else 0.
    player.play(label,blend)
    if phase>=0.: player.advance(phase*player.current_animation_length)
    player.advance(0.)
    current = label
    travel = actor.global_position
    special=null
    for item in skins.values(): item.hide()
    rig.show()
    if skins.has(label):
        special=skins[label].get_node("AnimationPlayer")
        special.play(label,0.)
        delay=blend
        sync_skin(0.)

func sync_skin(dt:float) -> void:
    if special==null:return
    delay-=dt
    special.seek(player.current_animation_position,true)
    if current==CROUCH or current==LOW_WALK:
        var cloth:Skeleton3D=skin_rigs[current]
        for i in range(12):
            for band in [1,2]:
                var bone=cloth.find_bone("DEF-CH-Skirt-%02d-%d"%[i,band])
                var rest_origin=cloth.get_bone_rest(bone).origin
                var room=smoothstep(.044,.09,absf(rest_origin.x))
                var q=cloth.get_bone_pose_position(bone)
                q.x+=signf(rest_origin.x)*room*(.043 if band==1 else .028)
                var front=smoothstep(.005,.067,rest_origin.z)
                q.y+=front*(.052 if band==1 else .062)
                q.z+=front*(.032 if band==1 else .026)
                cloth.set_bone_pose_position(bone,q)
    if delay<=0.:
        rig.hide()
        skins[current].show()

func sample_at(sec:float) -> void:
    if STANDALONE_AUX.has(current) and special != null:
        special.seek(sec,true)
        return
    player.seek(sec,true)
    delay=0.
    sync_skin(0.)

# Normalized distance at each 24 fps frame, derived from the V2 sole contact
# path. The first and last keys preserve the distance of a full stride.
const RUN_DISTANCE := [0,0.07010296,0.12769134,0.19787984,0.26964633,0.32723471,0.38482309,0.44241146,0.49999984,0.57010301,0.62769139,0.69787984,0.76964649,0.82723487,0.88482324,0.94241162,1]
const JOG_DISTANCE := [0,0.04836048,0.09591096,0.14311071,0.19034753,0.23817736,0.28676703,0.33702262,0.37776729,0.41851196,0.45925663,0.5000013,0.548359,0.59590952,0.64310918,0.69034603,0.73817596,0.7867656,0.83702131,0.87776598,0.91851066,0.95925533,1]
func distance_to_time(keys:Array, elapsed:float, cycles:float, duration:float) -> float:
    var n := keys.size()-1
    var f := clampf(elapsed/duration,0.,1.)*n
    var a := mini(n-1,floori(f))
    var travel_fraction := lerpf(keys[a],keys[a+1],f-a)+cycles
    var phase := fposmod(travel_fraction,1.)
    var slot := clampi(keys.bsearch(phase)-1,0,n-1)
    var target := slot+inverse_lerp(keys[slot],keys[slot+1],phase)
    return maxf(0.,(floorf(travel_fraction)+target/n)*duration-elapsed)

func advance(delta: float) -> void:
    if STANDALONE_AUX.has(current) and special != null:
        travel = actor.global_position
        special.advance(delta)
        return
    var amount := delta
    if current in DIST:
        var dist := (actor.global_position - travel).slide(Vector3.UP).length()
        if current == UPSTAIRS or current == DOWNSTAIRS:
            dist = (actor.global_position - travel).length() * .72
        var duration := player.get_animation(current).length
        var cycles := dist / (float(DIST[current]) * actor.global_basis.x.length())
        amount = cycles * duration
        if current == RUN or current == JOG:
            var distances := RUN_DISTANCE if current == RUN else JOG_DISTANCE
            amount = distance_to_time(distances,player.current_animation_position,cycles,duration)
    travel = actor.global_position
    player.advance(amount)
    sync_skin(amount)

# Both feet use the same normalized contact clock. Track interpolation reads
# the GLB resource directly, leaving the playback cursor and transitions alone.
var phi=0.
var breathing=0.
var bank=0.
var lean=0.
var lead=0.
var hem=Vector2.ZERO
var previous_speed=0.
var driving=false
var min_cadence=.55
var air_weight=0.
var omega_y=0.
var flight_frame=0.

func set_up_gait(h):
    for id in [IDLE,WALK,JOG,RUN,JUMP_START,JUMP_AIR,JUMP_LAND]:
        h.register_clip(String(id),player.get_animation(id))

func normalized_frame(id,phase):
    if id==WALK:return phase*32.
    var keys=JOG_DISTANCE if id==JOG else RUN_DISTANCE
    var j=clampi(keys.bsearch(phase)-1,0,keys.size()-2)
    return float(j)+inverse_lerp(keys[j],keys[j+1],phase)

func stride(h,v,dt):
    var lo=IDLE
    var hi=WALK
    var w=smoothstep(0.,1.48,v)
    var length=STRIDE
    if v>=2.45:
        lo=JOG
        hi=RUN
        w=smoothstep(2.45,3.42,v)
        length=lerpf(DIST[JOG],DIST[RUN],w)
    elif v>=1.48:
        lo=WALK
        hi=JOG
        w=smoothstep(1.48,2.45,v)
        length=lerpf(STRIDE,DIST[JOG],w)
    breathing=fposmod(breathing+dt*24.,60.)
    var cadence=maxf(min_cadence,v/(length*actor.global_basis.x.length()))
    if v>.001:phi=fposmod(phi+cadence*dt,1.)
    var a=h.track(String(lo),breathing if lo==IDLE else normalized_frame(lo,phi))
    var b=h.track(String(hi),normalized_frame(hi,phi))
    return h.blend(a,b,w)

# Some CloudRig bones are independent roots. Move the shoulder caps, palm
# roots, hair and head in the same reference frame as the chest.
func torso(h,pitch,roll,yaw):
    var pivot=h.pos("DEF-Spine").origin
    var neck=h.pos("DEF-Head").origin
    var spin=Basis(Vector3.UP,yaw*.18)*Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,pitch)
    var nod=Basis(Vector3.UP,yaw*.17)*Basis(Vector3.RIGHT,-pitch*.36)
    for i in rig.get_bone_count():
        if rig.get_bone_parent(i)>=0:continue
        var n=h.names[i]
        var face=n=="DEF-Head" or "Hair-" in n
        if not (face or n in ["DEF-Spine","DEF-Neck"] or n in h.arm):continue
        var xf=rig.get_bone_pose(i)
        if face:
            xf.origin=neck+nod*(xf.origin-neck)
            xf.basis=nod*xf.basis
        xf.origin=pivot+spin*(xf.origin-pivot)
        xf.basis=spin*xf.basis
        rig.set_bone_pose(i,xf)

func bend(h,depth,on_deck=false):
    if depth<=.000001:return
    var soles=[]
    for side in [".L",".R"]:
        var heel=h.pos("DEF-Foot"+side).origin
        if on_deck:
            var sg=1. if side==".L" else -1.
            heel=Vector3(sg*.079,.086,sg*.056-.028)
        soles.append(rig.to_global(heel))
    for i in rig.get_bone_count():
        if rig.get_bone_parent(i)<0:
            rig.set_bone_pose_position(i,rig.get_bone_pose_position(i)-Vector3.UP*(depth/1.22))
    h.plant_foot(".L",soles[0])
    h.plant_foot(".R",soles[1])

func cloth(h,dt,v,weight):
    var desired=Vector2(bank*.16,.012*minf(v,3.42))
    hem=hem.lerp(desired,1.-exp(-dt*9.))
    for i in 12:
        var bone=h.bones["DEF-CH-Skirt-%02d-2"%i]
        var base=rig.get_bone_rest(bone).origin
        var side=signf(base.x)*smoothstep(.008,.1,absf(base.x))
        var front=smoothstep(-.04,.1,base.z)
        var sway=sin(phi*TAU+base.x*6.)*minf(v,3.42)
        var p=rig.get_bone_pose_position(bone)
        p+=Vector3(hem.x+side*hem.y*.22+.002*sway,.002*sway,front*hem.y*.29+.002*sway)*weight
        rig.set_bone_pose_position(bone,p)

func locomotion(h,v,dt,omega,lead_angle,phase,age,vy,land_age):
    if not driving:
        special=null
        for skin in skins.values():skin.hide()
        actor.show()
        rig.show()
        driving=true
        h.mode=""
    var ground=stride(h,v,dt)
    var ratio=clampf(v/3.42,0.,1.)
    var accel=clampf((v-previous_speed)/dt/13.5,-1.,1.)
    previous_speed=v
    omega_y=lerpf(omega_y,omega,1.-exp(-dt*14.))
    bank=lerpf(bank,clampf(-omega_y*.024*ratio,-.148353,.148353),1.-exp(-dt*13.))
    lean=lerpf(lean,deg_to_rad(clampf(3.5*ratio+4.8*accel,-2.5,6.5)),1.-exp(-dt*13.))
    lead=lerpf(lead,clampf(lead_angle,-1.05,1.05),1.-exp(-dt*16.))
    current=IDLE if v<.01 else (WALK if v<1.965 else (JOG if v<2.935 else RUN))
    var pose=ground
    air_weight=0.
    if phase==2:
        # Start and Air share the push-off boundary key. Never loop back
        # to a tucked knee when falling from a higher surface.
        air_weight=smoothstep(0.,.067,age)
        if age<=dt*1.1:flight_frame=0.
        if age<5./24. and vy>0.:
            current=JUMP_START
            pose=h.track(String(current),age*24.)
        else:
            current=JUMP_AIR
            var rising=clampf(age*24.-5.,0.,5.)
            var descending=5.+8.*smoothstep(.0,5.15,-vy)
            var target=rising if vy>0. else descending
            flight_frame=move_toward(flight_frame,target,dt*42.)
            pose=h.track(String(current),flight_frame)
        pose=h.blend(ground,pose,air_weight)
    elif land_age<.375:
        current=JUMP_LAND
        var speed=smoothstep(.15,3.42,v)
        var recovery=lerpf(.375,.19,speed)
        air_weight=1.-smoothstep(.065,recovery,land_age)
        pose=h.blend(ground,h.track(String(current),minf(9.,land_age*24.)),air_weight)
    else:
        flight_frame=0.
    h.apply_pose(pose,"locomotion",.095)
    # Jump keys already carry the torso, sleeve and two skirt rings.
    var grounded=1.-air_weight
    if grounded>0.:
        torso(h,lean*grounded,bank*grounded,lead*grounded)
        cloth(h,dt,v,grounded)

func row(h,cycle,boat):
    bend(h,.049+.014*cos(cycle),true)
    torso(h,deg_to_rad(6.5+6.3*cos(cycle)),.027*sin(cycle),.47*sin(cycle))
    if boat:cloth(h,1./60.,.4,1.)




