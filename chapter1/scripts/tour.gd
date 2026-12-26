extends RefCounted
var g
var tasks=[]
var idx=0
var elapsed=0.
var move=Vector3.ZERO
var shot=[]
var samples={}
var previous=""
var pending=[]
var finish=false
var miny=1.
var maxy=0.
var frameid=0
var trace=[]
var seen_states={}
var seen_steps={}
var peak_dips=[0.,0.,0.,0.]
var bridge=false
var checks={}
var min_gap=INF
var elbow_min=180.
var elbow_max=0.
var max_dip=0.
var air_checks=0
var flowing=0
var wrist_max=0.
var grip_gap=0.
var deck_gap=0.
var leg_samples=0
var curled=[90.,0.]
var hinge_min=1.
var air_sides=0
var apex=0.
var held_until=0.
func check(tag,valid):
    if not checks.has(tag) or not valid:checks[tag]=valid
    if not valid:print("CHECK_FAIL ",tag)


func init(host):
    g=host
    tasks=[
        ["wait",8.96,"wake"],["walk",-.985,14.967,"to_edge"],["wait",1.1,"overview"],
        ["walk",-1.52,14.32,"bedside"],["walk",-1.29,12.69,"top"],
        ["walk",3.407,12.702,"down"],["wait",.45,"landing"],
        ["key",KEY_E],["wait",4.96,"mirror"],
        ["walk",1.29,12.685,"climb"],["wait",1.1,"stair_idle_check"],
        ["walk",-.87,12.68,"up"],["walk",3.477,12.749,"down"],
        ["walk",3.48,14.73,"short_down"],["walk",3.48,12.931,"short_up"],
        ["walk",3.48,14.648,"short_down"],
        ["walk",-.59,14.211,"lounge"],["walk",-.227,13.964,"fire"],
        ["wait",1.45,"hearth"],["key",KEY_E],["wait",.76,"embers"],["wait",2.42,"fire_card"],
        ["walk",-.68,14.94,"locked_table"],["key",KEY_E],["wait",3.58,"grey_fire"],["key",KEY_TAB],
        ["walk",.52,14.12,"to_manual"],["walk",.55,13.82,"desk"],["wait",1.25,"study"],
        ["key",KEY_E],["wait",2.65,"unlocked_fire"],["key",KEY_B],
        ["walk",-.63,14.9,"back_table"],["key",KEY_E],["wait",2.25,"open"],
        ["key",KEY_3],["wait",.30,"choose_sky_indoor"],
        ["key",KEY_SPACE],["wait",1.05,"sky_peek_indoor"],
        ["key",KEY_SPACE],["wait",3.05,"sky_done_indoor"],
        ["wait",1.05,"carry_idle_check"],["key",KEY_SPACE],["wait",1.1,"carry_jump_check"],
        ["key",KEY_G],["wait",1.05,"put_down_table_check"],
        ["key",KEY_C],["wait",.95,"crouch_toggle_on_check"],
        ["key",KEY_C],["wait",.65,"crouch_toggle_off_check"],
        ["key",KEY_E],["wait",1.05,"pick_up_table_check"],
        ["walk",-.83,17.73,"step_away"],["walk",-3.43,17.724,"around_chair"],
        ["walk",-3.45,13.13,"doorway"],["key",KEY_E],["wait",.95,"push_door"],
        ["walk",-3.45,10.36,"out"],["walk",-2.95,8.42,"grass"],["wait",2.1,"meadow"],
        ["key",KEY_1],["wait",.34,"free_hands"],["run",2.93,"arc"],
        ["key",KEY_1],["walk",-1.93,2.52,"stone"],["key",KEY_E],["wait",8.4,"fly"],
        # 走向河畔全新弧面厚卡纸阔叶树：近景验收树干—主枝—小枝—叶柄零漂浮物理衔接！
        ["walk",1.95,2.55,"tree_closeup_walk"],["wait",1.15,"tree_connected_check"],
        # 摘叶 -> 矮草稿台折剪刀 -> 剪树枝 -> 重折浮叶划筏 -> 再摘叶折小船划船渡河通关
        ["walk",2.45,2.35,"to_tree1"],["key",KEY_E],["wait",1.45,"pluck1"],["wait",2.14,"leaf_card"],
        ["walk",2.22,2.43,"locked_bench"],["key",KEY_R],["wait",3.48,"grey_water"],["key",KEY_B],
        ["walk",1.16,2.39,"manual_river"],["wait",1.18,"lectern"],["key",KEY_E],
        ["wait",2.65,"unlocked_water"],["key",KEY_TAB],
        ["walk",2.22,2.43,"to_low_bench1"],["key",KEY_E],["wait",2.2,"low_open1"],
        ["key",KEY_3],["wait",.3,"sel_scissors"],["key",KEY_SPACE],["wait",1.05,"scisHalf"],["key",KEY_SPACE],["wait",2.95,"scissors_done"],
        ["walk",2.42,2.78,"to_branch"],["key",KEY_E],["wait",1.45,"snip_oar"],
        ["walk",2.22,2.43,"back_low_bench"],["key",KEY_R],["wait",2.2,"reopen_from_scissors"],
        ["key",KEY_2],["wait",.3,"sel_pad"],["key",KEY_SPACE],["wait",1.05,"padHalf"],["key",KEY_SPACE],["wait",2.95,"pad_done"],
        ["walk",1.16,2.39,"around_bench1a"],["walk",.46,1.75,"bypass"],["walk",.48,.59,"bypass"],["walk",2.22,0.35,"onto_dock1"],["walk",2.22,-1.50,"to_dock_pad"],["key",KEY_E],["wait",1.65,"inflate_pad1"],
        ["key",KEY_E],["wait",4.15,"paddle_single_raft"],
        ["wait",.35,"at_far_raft"],["key",KEY_E],["wait",4.15,"raft_return"],
        ["walk",0.48,0.65,"around_bench2a"],["walk",0.48,2.45,"around_bench2b"],["walk",2.45,2.35,"to_tree2"],["key",KEY_E],["wait",1.45,"pluck2"],
        ["walk",2.22,2.43,"to_low_bench2"],["key",KEY_E],["wait",2.2,"low_open2"],
        ["key",KEY_1],["wait",.3,"sel_boat"],["key",KEY_SPACE],["wait",1.05,"boatHalf"],["key",KEY_SPACE],["wait",2.95,"boat_done"],
        ["walk",1.16,2.39,"around_bench3a"],["walk",.46,1.75,"bypass"],["walk",.48,.59,"bypass"],["walk",2.22,0.35,"onto_dock2"],["walk",2.22,-1.50,"to_dock_boat"],["key",KEY_E],["wait",1.65,"inflate_boat"],
        ["key",KEY_E],["wait",4.15,"sailing_boat"],
        ["walk",0.0,-9.2,"town"],["wait",2.8,"end"],
    ]

    bridge="bridge" in g.qargs
    if bridge:
        if "direct" in g.qargs:
            var first=tasks.find(["wait",2.2,"low_open1"])+1
            var resume=tasks.find(["wait",2.2,"reopen_from_scissors"])+1
            tasks=tasks.slice(0,first)+tasks.slice(resume)
        var base=tasks.find(["wait",1.65,"inflate_pad1"])
        tasks.resize(base+1)
        for pad in range(2,5):
            tasks.append_array([
                ["walk",0.48,.65,"around"],["walk",0.48,2.45,"around"],["walk",2.44,2.39,"new_leaf"],
                ["key",KEY_E],["wait",1.45,"pluck"],["walk",2.22,2.43,"bench"],
                ["key",KEY_E],["wait",2.16,"open_leaf"],["key",KEY_2],["wait",.25,"pad"],
                ["key",KEY_SPACE],["wait",1.04,"crease"],["key",KEY_SPACE],["wait",2.95,"press"],
                ["walk",1.16,2.39,"detour"],["walk",.46,1.75,"bypass"],["walk",.48,.59,"bypass"],["walk",2.22,.35,"dock"],["walk",2.22,-1.52,"wet"],
                ["key",KEY_E],["wait",1.71,"lotus_"+str(pad)]])
        if "both" in g.qargs:
            tasks.append_array([
                ["walk",.48,.65,"around"],["walk",.48,2.45,"around"],["walk",2.44,2.39,"new_leaf"],
                ["key",KEY_E],["wait",1.45,"pluck"],["walk",2.22,2.43,"bench"],
                ["key",KEY_E],["wait",2.16,"open_leaf"],["key",KEY_1],["wait",.25,"boat"],
                ["key",KEY_SPACE],["wait",1.04,"crease"],["key",KEY_SPACE],["wait",2.95,"press"],
                ["walk",1.16,2.39,"detour"],["walk",.46,1.75,"bypass"],["walk",.48,.59,"bypass"],
                ["walk",2.22,.35,"dock"],["walk",2.22,-1.52,"wet"],["key",KEY_E],["wait",1.71,"inflate_boat"],["key",KEY_E],["wait",4.15,"sailing_boat"],
                ["key",KEY_E],["wait",4.15,"sail_return"],["walk",2.22,-1.52,"wet"]])
        for i in 4:
            var p=g.lily_pads[i][1]
            tasks.append_array([["walk",p.x,p.z,"step_on_pad"],["wait",.3,"dip"]])
        tasks.append_array([["walk",2.18,-7.54,"far"],["walk",0.,-9.25,"town"],["wait",1.65,"end"]])

func mark(s):
    if not samples.has(s):
        samples[s]=[frameid,g.tm]
        if ("stills" in g.qargs or g.movie) and (not bridge or s=="checks/09_four_pads" or ("both" in g.qargs and s.begins_with("10_"))):pending.append(s)

func advance(dt):
    if finish:return
    frameid+=1
    g.keys[KEY_SPACE]=g.tm<held_until
    move=Vector3.ZERO
    shot=[]
    if idx>=tasks.size():
        var direct=bridge and "direct" in g.qargs
        var passed=g.arrived and g.has_oar!=direct and g.pads_in_water>0 and (g.boat_at_far if not bridge else g.pads_in_water==4 and peak_dips.min()>.017)
        for name in ["wake","mirror","paper","bend","put_down","pick_up","fly","pluck_leaf","cut_branch","inflate_water"]:
            if direct and name=="cut_branch":continue
            if not seen_states.has(name):passed=false
        for name in ["Chloe_Upstairs","Chloe_Downstairs","stair_idle","crouch","jump"]:
            if not seen_steps.has(name):passed=false
        check("hand",air_sides>30 and wrist_max<=16. and curled[0]>2. and curled[1]<50.)
        for clip in ["Chloe_Jump_Start","Chloe_Jump_Air","Chloe_Jump_Land"]:
            check(clip,seen_steps.has(clip))
        if not bridge or "both" in g.qargs:check("deck",leg_samples>200 and deck_gap<.002 and grip_gap<.006)
        check("elbow",hinge_min>.92 and elbow_min>4. and elbow_max<145. and elbow_max-elbow_min>20.)
        check("air",air_checks>20 and g.jump_count>=3 and max_dip>.051 and g.bank_peak>.045 and flowing>0)
        if not bridge or "both" in g.qargs:check("clearance",min_gap>1.35 and min_gap<INF)
        print("POSE hinge=",hinge_min," height=",apex," wrist=",wrist_max," fingers=",curled," deck_gap_m=",deck_gap," grip_gap_m=",grip_gap," samples=",leg_samples)
        print("FEATURES ",checks," elbow_deg=",elbow_min,"..",elbow_max," clear=",min_gap," bank=",rad_to_deg(g.bank_peak)," dip=",max_dip," jumps=",g.jump_count," air=",air_checks," flowing=",flowing)
        passed=passed and checks.size()>=9 and not checks.values().has(false)
        print("STEPS ",seen_steps," pads=",g.pads_in_water," dip=",peak_dips," flames=",g.fire.size()," sparks=",g.spark.size())
        done(passed and g.fire.size()==7 and g.spark.size()==3)
        return
    var task=tasks[idx]
    var tag=task[-1]
    var p=g.pawn.position
    elapsed+=dt
    var step=false
    if task[0]=="run":
        g.keys[KEY_SHIFT]=elapsed>.24
        move=Vector3(.96,0,-.28).normalized() if elapsed<.49 else Vector3(-.23,0,-.97).normalized()
        if elapsed>2.24:move=Vector3(-1,0,0)
        if elapsed>2.68:move=Vector3.ZERO
        for at in [.76,1.53]:
            if elapsed>=at and elapsed-dt<at:
                held_until=g.tm+.46
                g.keys[KEY_SPACE]=true
                g.press(KEY_SPACE)
        if elapsed>.09:mark("checks/arc0")
        if elapsed>.632:mark("checks/arc1")
        if g.jump_count==2 and g.jump_phase==2 and g.actor.current==g.Hero.JUMP_START and g.jump_t>=.027:mark("checks/arc2")
        if elapsed>.8 and g.jump_phase==2 and g.jump_count==2:
            if g.pawn.velocity.y<2.65:mark("checks/arc3")
            if g.pawn.velocity.y<.24:mark("checks/arc4")
            if g.pawn.velocity.y< -2.21:mark("checks/arc5")
        if g.land_time<.06 and g.land_time>.012 and elapsed>1.42:mark("checks/arc6")
        if elapsed>2.51 and g.jump_count==3 and g.land_time>.10 and g.jump_phase==0:mark("checks/arc7")
        if "motion" in g.qargs and frameid%3==0:mark("checks/motion%02d"%roundi(elapsed*60.))
        step=elapsed>task[1]
    elif task[0]=="walk":
        if tag=="down" and p.x>1.03 and p.x<1.2:mark("checks/03_down")
        if tag=="climb" and p.x<2.07 and p.x>1.88:mark("checks/03_up")
        var d=Vector3(task[1]-p.x,0,task[2]-p.z)
        var len=d.length()
        if elapsed<dt*1.1 and len>2.35:g.keys[KEY_SHIFT]=true
        if len<1.06:g.keys[KEY_SHIFT]=false
        if len<.115:step=true
        else:
            move=d.normalized()
            if len<.34:move*=clampf(len*3.4,.32,1.)
        if elapsed>9.5:
            print("STUCK ",task,p," state ",g.state," cue ",g.cue)
            done(false)
            return
        g.yaw=lerp_angle(g.yaw,atan2(-d.x,-d.z),1.-exp(-dt*4.2))
    elif task[0]=="wait":
        step=elapsed>task[1]
        var e=elapsed
        match tag:
            "wake":
                if e>1.36:mark("01a_wakeup_1st_person_papercraft_ceiling")
                if e>3.22:mark("checks/01a_fpv_push_quilt")
                if e>4.02:mark("01b_wakeup_3rd_person_push_quilt_and_look_around")
                if e>3.79:mark("checks/01b_release")
                if e>4.39:mark("checks/01b_swing")
                if e>5.98:mark("checks/01b_sitting")
                if e>8.12:mark("checks/01b_stand")
                if "sequence" in g.qargs and frameid%6==0:mark("sequence/%04d"%frameid)
            "overview":
                if e>.87:mark("01c_2f_loft_free_control_overlooking_1f")
            "mirror":
                if e>2.45:mark("02_stair_landing_realtime_mirror_reflection")
            "stair_idle_check":
                if e>.78:mark("03_indoor_stair_bidirectional_climb_and_idle")
            "embers":
                if e>.355:mark("checks/gather")
            "fire_card":
                check(tag,g.fire_paper and g.state=="free" and g.equipped==0 and g.flash>0.)
                if e>.65:mark("checks/fire_card")
            "grey_fire","grey_water","unlocked_fire","unlocked_water":
                var i=int(tag.ends_with("water"))
                check(tag,g.book_open and g.page_idx==i and g.has_paper(i) and g.manuals[i]==tag.begins_with("unlocked"))
                if e>.9:mark("checks/"+tag)
            "study","lectern":
                if e>.96:mark("checks/"+tag)
            "leaf_card":
                check(tag,g.leaf_stock==1 and g.state=="free" and g.equipped==0 and g.flash>0.)
                if e>.72:mark("checks/leaf_card")
            "free_hands":check(tag,g.equipped==0 and g.item==3 and g.light>0. and g.light<1.)
            "low_open1":check(tag,g.leaf_mode and not g.books.cool.emission_enabled)
            "hearth":
                if e>.94:mark("04_1f_fireplace_old_7tongues_and_nimucrafts_living")
            "open":
                if e>2.12:mark("checks/fire_table")
            "carry_idle_check":
                if e>.69:mark("checks/05_hold")
            "carry_jump_check":
                if e>.27:mark("checks/05_air")
            "crouch_toggle_on_check":
                if e>.71:mark("05_carry_jump_putdown_crouch_on_coffee_table")
            "meadow":
                if e>1.82:mark("06_meadow_new_clover_glowflower_komatsu_sheep_pine")
            "fly":
                if e>7.12:mark("07_sky_open_accordion_crescent_moon_and_town")
            "tree_connected_check":
                if e>.93:mark("08_accordion_broadleaf_tree_and_rabbitear_leaves")
            "pluck1":
                if e>.59:mark("checks/08_grasp")
            "sel_scissors":
                if e>.13:mark("checks/water_table")
            "snip_oar":
                if e>.524:mark("09_origami_scissors_snip_branch_and_lotus_pad")
                if e>.655:mark("checks/09_closed")
            "inflate_pad1":
                if e>1.19:mark("checks/09_lotus")
            "lotus_4":
                if e>1.54:mark("checks/09_four_pads")
            "paddle_single_raft":
                if e>2.:mark("checks/10_raft")
            "sailing_boat":
                if e>2.19:mark("10_row_across_reflective_river_complete")
                if "motion" in g.qargs and frameid%6==0:mark("checks/row%03d"%roundi(e*60.))
            "end":
                if e>1.26:mark("checks/10_finish")
    elif task[0]=="key":
        if task[1]==KEY_E:g.keys[KEY_E]=true
        print("INPUT ",idx," ",task[1]," ",g.state," ",g.cue," ",g.chosen)
        if task[1]==KEY_SPACE and g.state=="free":
            held_until=g.tm+.46
            g.keys[KEY_SPACE]=true
        g.press(task[1])
        step=true
    else:
        g.keys[KEY_E]=false
        step=true
    if tag is String:
        camera_plan(tag,p)
        previous=tag
    if step:
        if tag is String:print("STEP ",tag," ",p," ",g.state," ",g.cue," ",g.actor.current," stair=",g.on_stairs_idle)
        idx+=1
        elapsed=0.
        g.keys[KEY_SHIFT]=false
        g.keys[KEY_E]=false

func camera_plan(tag,p):
    match tag:
        "study":
            shot=[Vector3(-.19,1.56,13.53),Vector3(.63,.76,12.68),43.,10.]
        "lectern":
            shot=[Vector3(-.13,1.34,2.43),Vector3(1.28,.52,1.54),43.,10.]
        "arc","free_hands":
            shot=[p.slide(Vector3.UP)+Vector3(1.93,1.06+p.y*.69,-2.65),p.slide(Vector3.UP)+Vector3(0,.806+p.y*.69,0),46.,36.]
        "embers","fire_card":
            shot=[Vector3(-1.91,1.32,14.23),Vector3(-.52,.81,13.64),49.,20.]
        "overview":
            shot=[Vector3(1.587,4.953,14.372),Vector3(-1.17,2.253,15.427),65.,8.]
        "climb","down":
            shot=[Vector3(3.653,2.424,13.131),Vector3(p.x,p.y+.716,12.67),62.,12.]
        "stair_idle_check","up":
            shot=[Vector3(2.96,3.363,15.511),Vector3(1.402,2.296,12.76),49.,10.]
        "lounge","hearth","fire":
            shot=[Vector3(-.446,2.4,19.123),Vector3(-.381,.893,14.335),66.,12.]
        "carry_jump_check":
            shot=[Vector3(-2.19,1.621,18.21),Vector3(-.52,1.091,16.21),56.,14.]
        "carry_idle_check","put_down_table_check","pick_up_table_check","crouch_toggle_on_check","crouch_toggle_off_check":
            shot=[Vector3(-2.524,1.556,18.136),Vector3(-.518,.477,16.21),53.,12.]
        "meadow":
            shot=[Vector3(.33,.891,7.021),Vector3(-2.041,.626,8.403),53.,8.]
        "tree_closeup_walk","tree_connected_check":
            shot=[Vector3(1.39,1.493,4.983),Vector3(3.36,1.691,2.327),52.,12.]
        "lotus_4":
            shot=[Vector3(4.82,2.95,.07),Vector3(2.11,.16,-3.92),54.,10.]
        "sailing_boat":
            shot=[p+Vector3(-1.72,2.21,maxf(-3.22,-7.12-p.z)),p+Vector3(-.94,.52,.24),50.,10.]
        "end":
            shot=[Vector3(-.04,1.15,-7.5),Vector3(1.79,3.22,-14.7),68.,3.]

# Observe the real split elbow segments and finger paths on each physics
# tick. Metric rotation excludes the elbow flexion, measured in skin space.
var joint_checks={}
func record_peak(key,value):
    joint_checks[key]=maxf(joint_checks.get(key,0.),value)

func check_elbow(side,tag):
    var a="DEF-UpperArm"+side
    var b="DEF-Forearm"+side
    var w="DEF-Wrist"+side
    var h=g.hands
    var upper=h.pos(a+".001").basis*h.rest_bone(a+".001").basis.inverse()
    var lower=h.pos(b).basis*h.rest_bone(b).basis.inverse()
    var relative=(lower*upper.inverse()).orthonormalized().get_rotation_quaternion()
    var arm=(h.pos(b).origin-h.pos(a).origin).normalized()
    var fore=(h.pos(w).origin-h.pos(b).origin).normalized()
    var q=(Quaternion(arm,fore).inverse()*relative).normalized()
    var twist=absf(wrapf(2.*atan2(Vector3(q.x,q.y,q.z).dot(arm),q.w),-PI,PI))
    record_peak(tag+"_twist_deg",rad_to_deg(twist))
    record_peak(tag+"_bend_deg",rad_to_deg(arm.angle_to(fore)))
    var name=tag+"_ticks"
    joint_checks[name]=joint_checks.get(name,0)+1

func finger_distance(digit,center):
    var h=g.hands
    var a=h.pos("DEF-Finger_"+digit+"2.R").origin
    var b=h.pos("DEF-Finger_"+digit+"3.R")
    var p=h.rig.to_local(center)
    var end=b*Vector3(0,.022,0)
    var d=minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p,a,b.origin)),p.distance_to(Geometry3D.get_closest_point_to_segment(p,b.origin,end)))
    return d*h.rig.global_basis.x.length()*1000.

func check_contacts():
    match g.state:
        "pluck_leaf":
            check_elbow(".L","leaf_L")
            if g.t>.58 and g.t<.675:
                var p=g.hands.pos("DEF-Wrist.L")*g.hands.hand_offset(".L")
                record_peak("leaf_gap_mm",g.leaf_goal.distance_to(g.actor.rig.to_global(p))*1000.)
        "cut_branch":
            check_elbow(".R","shear_R")
            if g.t>=.50 and g.t<.68:
                var pins=g.hands.shear_contacts
                record_peak("thumb_center_mm",finger_distance("Thumb",pins.thumb))
                record_peak("middle_center_mm",finger_distance("Middle",pins.middle))
                record_peak("blade_offset_mm",pins.edge.distance_to(g.tree_branch.to_global(Vector3(-.169,-.033,.086)))*1000.)
                record_peak("angle_open_deg",rad_to_deg(g.cut_rings[0].rotation.y))
                record_peak("angle_closed_abs_deg",-rad_to_deg(g.cut_rings[0].rotation.y))
        "sail":
            check_elbow(".L",g.sail_mode+"_L")
            check_elbow(".R",g.sail_mode+"_R")

func observe():
    check_contacts()
    if g.jump_phase==2:
        apex=maxf(apex,g.pawn.position.y-g.jump_origin_y)
        if g.jump_t<.02:check("immediate_launch",g.pawn.velocity.y>4. and g.pawn.position.y>g.jump_origin_y)
    if g.land_time<.15 and g.actor.current==g.Hero.JUMP_LAND:
        max_dip=maxf(max_dip,(.59-g.hands.pos("DEF-Spine").origin.y)*1.22)
    if g.land_time<.15 and g.pawn.velocity.slide(Vector3.UP).length()>2.5:flowing+=1
    if g.jump_phase!=0:
        air_checks+=1
        check("no_air_prompts",g.cue=="" and g.hint=="")
        if g.equipped==0 and g.actor.air_weight>.999:
            for side in [".L",".R"]:
                var a=g.hands.pos("DEF-UpperArm"+side).origin
                var b=g.hands.pos("DEF-Forearm"+side).origin
                var c=g.hands.pos("DEF-Wrist"+side).origin
                var angle=rad_to_deg((b-a).angle_to(c-b))
                elbow_min=minf(elbow_min,angle)
                elbow_max=maxf(elbow_max,angle)
                var hinge=(b-a).cross(c-b).normalized()
                hinge_min=minf(hinge_min,hinge.dot(g.hands.pos("DEF-UpperArm"+side).basis.x.normalized()))
                air_sides+=1
                var wrist=g.hands.pos("DEF-Finger_Middle1"+side).origin-c
                wrist_max=maxf(wrist_max,rad_to_deg(wrist.angle_to(c-b)))
                for digit in ["Thumb","Index","Middle","Ring","Pinky"]:
                    for j in [2,3]:
                        var id=g.hands.bones["DEF-Finger_"+digit+str(j)+side]
                        var flex=g.actor.rig.get_bone_rest(id).basis.orthonormalized().get_rotation_quaternion().angle_to(g.actor.rig.get_bone_pose_rotation(id))
                        curled=[minf(curled[0],rad_to_deg(flex)),maxf(curled[1],rad_to_deg(flex))]
    if g.state=="sail" and g.sail_mode=="boat":
        for side in [".L",".R"]:
            var foot=g.actor.rig.to_global(g.hands.pos("DEF-Foot"+side).origin)
            var boot_y=g.paper_boat.to_local(foot).y
            deck_gap=maxf(deck_gap,absf((boot_y-g.DECK_TOP)*1.62-.086*1.22))
            var palm=g.hands.pos("DEF-Wrist"+side)*g.hands.hand_offset(side)
            var pin=g.held_oar.to_global(Vector3(0,.018,-.193) if side==".L" else Vector3(0,.002,-.509))
            grip_gap=maxf(grip_gap,g.actor.rig.to_global(palm).distance_to(pin))
            leg_samples+=1
    if g.paper_boat.visible and g.boat_in_water and (g.state=="sail" or min_gap==INF):
        var lo=INF
        for vertex in g.paper_boat.mesh.get_faces():lo=minf(lo,g.paper_boat.to_global(vertex).x)
        for i in g.pads_in_water:
            var pad=g.lily_pads[i][0]
            for node in g.art_meshes(pad):
                for v in node.mesh.get_faces():min_gap=minf(min_gap,lo-node.to_global(v).x)
    seen_states[g.state]=true
    seen_steps[String(g.actor.current)]=true
    if g.on_stairs_idle:seen_steps["stair_idle"]=true
    if "feet" in g.qargs and frameid%8==0 and g.pawn.position.x<2.76 and g.pawn.position.x>-.26 and g.pawn.position.z<13.2 and g.pawn.position.z>12.1:
        var feet=[]
        for side in [".L",".R"]:
            var ank=g.actor.rig.to_global(g.hands.pos("DEF-Foot"+side).origin)
            var toe=g.actor.rig.to_global(g.hands.pos("DEF-Toes"+side).origin)
            var step_h=.72+.19*ceil((2.88-ank.x)/.323)
            feet.append([snappedf(ank.x,.001),snappedf(ank.y-step_h-.105,.001),snappedf(toe.y-(.72+.19*ceil((2.88-toe.x)/.323))-.06,.001)])
        print("FOOT ",g.actor.current," ",feet)
    if g.jump_phase==2:seen_steps["jump"]=true
    if g.crouch:seen_steps["crouch"]=true
    for i in 4:peak_dips[i]=maxf(peak_dips[i],g.lily_dip[i])
    if frameid%6==0:
        var p=g.pawn.position
        miny=minf(miny,p.y)
        maxy=maxf(maxy,p.y)
        trace.append([frameid,g.state,p.x,p.y,p.z])

func save(name):
    var folder="res://dev/final_closeout/"
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
    var f=FileAccess.open(folder+name+".json",FileAccess.WRITE)
    f.store_string(JSON.stringify({"trace":trace,"success":g.arrived,"events":g.events,"samples":samples,"miny":miny,"maxy":maxy,"leaf_item":g.leaf_item}, " "))
    f.close()

func done(ok):
    finish=true
    print("CONTACT_STATS ",JSON.stringify(joint_checks))
    print("RESULT ",ok," arrived=",g.arrived," leaf_item=",g.leaf_item)
    save(("both" if "both" in g.qargs else "direct" if "direct" in g.qargs else "bridge") if bridge else ("film" if g.movie else "walk"))
    g.stop_audio()
    await g.get_tree().create_timer(.25).timeout
    g.get_tree().quit(0 if ok else 1)

