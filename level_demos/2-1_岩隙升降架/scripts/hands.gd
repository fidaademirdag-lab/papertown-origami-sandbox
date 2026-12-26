extends RefCounted
# The source GLB uses the same bind matrices and local bone hierarchy as Movement.
# Authored clips provide the base. Contact overlays run after the 24 Hz sample.
const SOURCE=preload("res://assets/chloe_v2/Chloe_Interactions_v2.glb")
const Bridge=preload("res://scripts/chloe_motion_join.gd")
const PALM_ROOTS=["DEF-Finger_Thumb1","DEF-Finger_Index1","DEF-Finger_Middle1","DEF-Finger_Ring1","DEF-Finger_Pinky1","DEF-Finger_Index_Carpal","DEF-Finger_Middle_Carpal","DEF-Finger_Ring_Carpal","DEF-Finger_Pinky_Carpal"]
static var clips={}
static var cache={}
var rig:Skeleton3D
var names=[]
var bones={}
var arm={}
var palm_set={}
var leg_bones=[]
var skirt_bones=[]
var tips={}
var pads={}
var fold_branch=0
var squeeze=0.
var misses={}
var arms={}
var mode=""
var joiner
var height=0.
var landing={}
var previous={}

func register_clip(short_name:String, clip:Animation)->void:
    if clips.has(short_name):return
    var mapping=[]
    for i in clip.get_track_count():
        var key=String(clip.track_get_path(i)).get_slice(":",1)
        if key.begins_with("DEF-"):mapping.append([key,i,clip.track_get_type(i)])
    clips[short_name]=[clip,mapping]

func setup(s:Skeleton3D):
    rig=s
    if clips.is_empty():
        var src=SOURCE.instantiate()
        var ap=src.get_node("AnimationPlayer")
        for label in ap.get_animation_list():
            register_clip(String(label).trim_prefix("Chloe_"), ap.get_animation(label))
        src.free()
        print("V2 CloudRig ",clips.size()," interaction actions")
    for side in [".L",".R"]:
        for prefix in PALM_ROOTS:
            palm_set[prefix+side]=true
    for i in rig.get_bone_count():
        var n=String(rig.get_bone_name(i))
        names.append(n)
        bones[n]=i
        if "UpperArm" in n or "Forearm" in n or "Wrist" in n or "Finger_" in n or "Sleeve" in n or "Shoulder" in n:
            arm[n]=".R" if ".R" in n else ".L"
        if "Thigh" in n or "Shin" in n or "Foot" in n or "Toes" in n or "Hips" in n:
            leg_bones.append(n)
        if "CH-Skirt-" in n:
            skirt_bones.append(n)
    assert(names.size()==106)

func set_height(y):
    height=clampf((y-.731)/.05,0.,1.)

func sample(label,f):
    var node=clips[label]
    var a:Animation=node[0]
    f=clampi(f,0,roundi(a.length*24.))
    var key=label+":"+str(f)
    if cache.has(key):return cache[key]
    var values={}
    var time=f/24.
    for n in names:values[n]=rig.get_bone_global_rest(bones[n]) if rig.get_bone_parent(bones[n])<0 else rig.get_bone_rest(bones[n])
    var scales={}
    for row in node[1]:
        var n=row[0]
        var i=row[1]
        match row[2]:
            Animation.TYPE_POSITION_3D:values[n].origin=a.position_track_interpolate(i,time)
            Animation.TYPE_ROTATION_3D:values[n].basis=Basis(a.rotation_track_interpolate(i,time).normalized())
            Animation.TYPE_SCALE_3D:scales[n]=a.scale_track_interpolate(i,time)
    for n in scales:values[n].basis=values[n].basis.orthonormalized()*Basis.from_scale(scales[n])
    # Weld all 9 independent root carpals & metacarpals (parent < 0) into DEF-Wrist local space
    # so multi-corner grid blending never detaches or creases the wrist, palm heel, or fingers!
    for side in [".L",".R"]:
        var w_inv=pose_global(values,"DEF-Wrist"+side).affine_inverse()
        for prefix in PALM_ROOTS:
            var root=prefix+side
            values["_wl_"+root]=w_inv*values[root]
    cache[key]=values
    return values

func pose_global(pose:Dictionary,bname:String)->Transform3D:
    var xf:Transform3D=pose[bname]
    var p=rig.get_bone_parent(bones[bname])
    while p>=0:
        xf=pose[names[p]]*xf
        p=rig.get_bone_parent(p)
    return xf

func rig_global(bname:String)->Transform3D:
    return rig_global_on(rig,bname)

func rig_global_on(s:Skeleton3D,bname:String)->Transform3D:
    var idx:int=bones[bname]
    var xf:Transform3D=s.get_bone_pose(idx)
    var p=s.get_bone_parent(idx)
    while p>=0:
        xf=s.get_bone_pose(p)*xf
        p=s.get_bone_parent(p)
    return xf

func pad_space(pose,sign_value):
    for side in [".L",".R"]:
        for digit in ["Thumb","Index","Middle","Ring","Pinky"]:
            var name="DEF-Finger_"+digit
            var root=name+"1"+side
            var p=pose[name+"2"+side]*pose[name+"3"+side]*Vector3(0,.012,.0047)
            pose[root].origin+=sign_value*(pose[root].basis*p)

func blend(a,b,k):
    if k<=.00001:return a
    if k>=.99999:return b
    var result={}
    for n in a:result[n]=a[n].interpolate_with(b[n],k)
    return result

func track(label,f):
    var i=floori(f)
    var a=sample(label,i)
    if f-i<.00001:return a
    return blend(a,sample(label,i+1),f-i)

func layer(label,f):
    var a=track(label,f)
    if height<.00001 or not clips.has(label+"_High"):return a
    return blend(a,track(label+"_High",f),height)

func apply_pose(pose,label,sec=.085):
    if mode=="" and label=="table":sec=0.
    var switched=label!=mode
    if switched and sec>0:
        previous=Bridge.snapshot(rig)
    var out_pose:Dictionary=pose.duplicate()
    for side in [".L",".R"]:
        if out_pose.has("_wl_DEF-Finger_Index1"+side):
            var w_glob=pose_global(out_pose,"DEF-Wrist"+side)
            for prefix in PALM_ROOTS:
                var root=prefix+side
                out_pose[root]=w_glob*out_pose["_wl_"+root]
    var target_wl={}
    for side in [".L",".R"]:
        if out_pose.has("_wl_DEF-Finger_Index1"+side):
            var w_inv_out=pose_global(out_pose,"DEF-Wrist"+side).affine_inverse()
            for prefix in PALM_ROOTS:
                var root=prefix+side
                target_wl[root]=w_inv_out*out_pose[root]
    for n in names:rig.set_bone_pose(bones[n],out_pose[n])
    if switched:
        mode=label
        joiner=null
        if sec>0:
            joiner=Bridge.new()
            joiner.begin(previous,rig,sec)
    if joiner!=null and joiner.remaining>0:
        joiner.apply(Engine.time_scale/Engine.physics_ticks_per_second)
        for side in [".L",".R"]:
            if target_wl.has("DEF-Finger_Index1"+side):
                var w_now=rig_global("DEF-Wrist"+side)
                for prefix in PALM_ROOTS:
                    var root=prefix+side
                    rig.set_bone_pose(bones[root],w_now*target_wl[root])
    update_points()
    return tips[".R"]

func pos(n):
    return rig.get_bone_global_pose(bones[n])

func pad(side):
    var p=Vector3.ZERO
    for d in ["Index","Middle"]:
        p+=pos("DEF-Finger_"+d+"3"+side)*Vector3(0,.012,.0047)
    return p*.5

func local_pad(side):
    return Vector3(0,0,.782)+Basis(Vector3.UP,PI)*(pad(side)*1.22)

func update_points():
    for side in [".R",".L"]:
        tips[side]=local_pad(side)
        var digits={}
        for d in ["Index","Middle","Ring","Pinky","Thumb"]:
            var p=pos("DEF-Finger_"+d+"3"+side)*Vector3(0,.012,.0047)
            digits[d]=Vector3(0,0,.782)+Basis(Vector3.UP,PI)*(p*1.22)
        pads[side]=digits
        if side==".R":
            squeeze=0.
            if mode in ["turn","restore","press"]:
                var key="DEF-Finger_Index2.R"
                var open=sample("Fold_TurnAndHalf_B"+str(fold_branch),0)[key].basis.get_rotation_quaternion()
                var pinched=sample("Fold_TurnAndHalf_B"+str(fold_branch),24)[key].basis.get_rotation_quaternion()
                var current=rig.get_bone_pose_rotation(bones[key])
                squeeze=clampf(open.angle_to(current)/maxf(.00001,open.angle_to(pinched)),0.,1.)
        var e=pos("DEF-Forearm"+side).origin
        var v=e-pos("DEF-UpperArm"+side).origin
        arms[side]=rad_to_deg(v.angle_to(pos("DEF-Wrist"+side).origin-e))

func lattice(label,xy):
    var i=clampi(floori(xy.x),0,1)
    var j=clampi(floori(xy.y),0,1)
    var a=i+3*j
    var k=clampf(xy.x-i,0.,1.)
    var lo=blend(layer(label,a),layer(label,a+1),k)
    var hi=blend(layer(label,a+3),layer(label,a+4),k)
    return blend(lo,hi,clampf(xy.y-j,0.,1.))

func grid(label,point):
    return lattice(label,Vector2(point.x/.29,point.y/.20)+Vector2.ONE)

func table(controls,page):
    var l=controls[0]
    var r=controls[1]
    var L=grid("Origami_Grid_L",l)
    var R=grid("Origami_Grid_R",r)
    var lift=smoothstep(-.095,.03,l.x-r.x)*(1.-smoothstep(.085,.22,absf(l.y-r.y)))
    if lift>0:L=blend(L,grid("Origami_Grid_L_Lift",l),lift)
    var pose=layer("Origami_Grid_R",7.0).duplicate()
    for n in arm:
        pose[n]=L[n] if arm[n]==".L" else R[n]
        if pose.has("_wl_"+n):pose["_wl_"+n]=L["_wl_"+n] if arm[n]==".L" else R["_wl_"+n]
    apply_pose(pose,"table",.10)
    misses[".R"]=tips[".R"].distance_to(page+Vector3(r.x,.0025,r.y))
    misses[".L"]=tips[".L"].distance_to(page+Vector3(l.x,.0025+.055*lift,l.y))

func aim(pull,pitch,rate):
    var p=Vector2(pull*2.,1.+pitch/deg_to_rad(16. if pitch>=0 else 10.))
    var a=lattice("Plane_Aim_Grid",p)
    return apply_pose(blend(track("Plane_Pickup_Inspect",39.),a,rate),"aim",.065)

func key_pinch_local_on(s:Skeleton3D)->Vector3:
    var edge=s.get_bone_global_pose(bones["DEF-Finger_Index2.R"])*Vector3(.005,.002,.003)
    var thumb=s.get_bone_global_pose(bones["DEF-Finger_Thumb3.R"])*Vector3(0,.012,.0047)
    return (edge+thumb)*.5

# Two bone reach in armature space. Independent DEF finger roots follow the wrist.
# The CloudRig elbow is split at both sides of the joint. Its bind X axes
# coincide, so a common hinge normal keeps the inner seam from rolling shut.
func rest_bone(n):
    return rig.get_bone_global_rest(bones[n])

func arm_frame(y,x):
    var z=x.cross(y).normalized()
    return Basis(y.cross(z).normalized(),y,z)

# Reattach the nine root bones in wrist space before solving. The V2 left
# hand is the mirrored bind layout. Reflect deformations, not bone scales.
func palm_space(side):
    var offsets={}
    var wrist=pos("DEF-Wrist"+side).affine_inverse()
    for n in arm:
        if arm[n]==side and "Finger_" in n:offsets[n]=wrist*pos(n)
    return offsets

func prepare_grip(side,pose,source_side,weight,previous_palm):
    var w="DEF-Wrist"+side
    var src="DEF-Wrist"+source_side
    var local=pose_global(pose,src).affine_inverse()
    var wrist=pos(w)
    var reflect=Transform3D(Basis.from_scale(Vector3(-1,1,1)),Vector3.ZERO)
    var dst={}
    for n in arm:
        if arm[n]!=side or not "Finger_" in n:continue
        var s=n.trim_suffix(side)+source_side
        var rel=local*pose_global(pose,s)
        if side!=source_side:
            rel=reflect*rel*rest_bone(s).affine_inverse()*rest_bone(src)*reflect*rest_bone(w).affine_inverse()*rest_bone(n)
        dst[n]=wrist*previous_palm[n].interpolate_with(rel,weight)
    for n in dst:rig.set_bone_global_pose(bones[n],dst[n])

func hand_offset(side):
    var tip=(pos("DEF-Finger_Index2"+side).origin+pos("DEF-Finger_Thumb3"+side).origin)*.5
    return pos("DEF-Wrist"+side).affine_inverse()*tip

func reach_pin(side,goal,weight,wrist_axes=null,palm_roll=0.,elbow_hint=null):
    var upper="DEF-UpperArm"+side
    var fore="DEF-Forearm"+side
    var wrist="DEF-Wrist"+side
    var a=pos(upper)
    var b=pos(fore)
    var c=pos(wrist)
    var pin=hand_offset(side)
    if weight<=.00001:return rig.to_global(c*pin)
    var u=a.origin.distance_to(b.origin)
    var l=b.origin.distance_to(c.origin)
    var target=rig.to_local(goal)
    var v=l+(pin.length() if wrist_axes==null else 0.)
    var side_sign=-1. if side==".R" else 1.
    var ray=(target-a.origin).normalized()
    var dist=target.distance_to(a.origin)
    var advance=ray*clampf(dist-u-v+.0004,0.,.023)
    var pivot=a.origin+advance
    var d=clampf(dist-advance.length(),absf(u-v)+.001,u+v-.00015)
    var along=(d*d+u*u-v*v)/(2.*d)
    var pole=Vector3(.61*side_sign,-.93,-.51).slide(ray).normalized()
    if elbow_hint!=null:pole=elbow_hint.slide(ray).normalized()
    var elbow=pivot+ray*along+pole*sqrt(maxf(0.,u*u-along*along))
    var du=(elbow-pivot).normalized()
    var dl=(pivot+ray*d-elbow).normalized()
    var hinge=du.cross(dl).normalized()
    var upper_end=arm_frame(du,hinge)
    var lower_end=arm_frame(dl,hinge)
    var hand_end=wrist_axes
    if hand_end==null:
        hand_end=lower_end*Basis(Vector3.UP,palm_roll)*Basis(Quaternion(pin.normalized(),Vector3.UP))
    # Blend relative hinge angles, not independent paths through world space.
    var ua=a.basis.orthonormalized()
    var fa=b.basis.orthonormalized()
    var wa=c.basis.orthonormalized()
    var rot=ua.slerp(upper_end,weight).orthonormalized()
    var rot2=rot*(ua.inverse()*fa).slerp(upper_end.inverse()*lower_end,weight)
    var rot3=rot2*(fa.inverse()*wa).slerp(lower_end.inverse()*hand_end,weight)
    var origin=a.origin+advance*weight
    var joint=origin+rot.y*u
    var end=joint+rot2.y*l
    var hand=Transform3D(rot3,end)
    var palm={}
    for prefix in PALM_ROOTS:
        var root=prefix+side
        palm[root]=c.affine_inverse()*pos(root)
    # Preserve the clavicle attachment. SleeveSwing has skin weights on both
    # sides. The additional cap is present only on .L in this V2 export.
    var shoulder="DEF-Shoulder"+side
    var sh=pos(shoulder)
    var lift=Quaternion((a.origin-sh.origin).normalized(),(origin-sh.origin).normalized())
    var rb=rest_bone(upper)
    var swing=Basis(Quaternion(rb.basis.y.normalized(),du))
    var skin=upper_end*rb.basis.orthonormalized().inverse()
    var follow=swing.slerp(skin,.48)
    var sh_goal=Basis(lift)*sh.basis
    sh.basis=sh_goal.orthonormalized().slerp(follow*rest_bone(shoulder).basis.orthonormalized(),.18*weight)
    rig.set_bone_global_pose(bones[shoulder],sh)
    for prefix in ["DEF-SleeveCap","DEF-SleeveSwing"]:
        var id=prefix+side
        if not bones.has(id):continue
        var sleeve=pos(id)
        var factor=.57 if prefix=="DEF-SleeveCap" else .97
        var sewn=Basis.IDENTITY.slerp(follow,factor)*rest_bone(id).basis.orthonormalized()
        sleeve.basis=sleeve.basis.orthonormalized().slerp(sewn,weight)
        sleeve.origin=origin
        rig.set_bone_global_pose(bones[id],sleeve)
    rig.set_bone_global_pose(bones[upper],Transform3D(rot,origin))
    rig.set_bone_global_pose(bones[upper+".001"],Transform3D(rot,origin.lerp(joint,.5)))
    rig.set_bone_global_pose(bones[fore],Transform3D(rot2,joint))
    var roll=rot2.x.signed_angle_to(rot3.x.slide(rot2.y).normalized(),rot2.y)
    var distal=Basis(rot2.y.normalized(),clampf(roll*.5,-.52,.52)*weight)*rot2
    rig.set_bone_global_pose(bones[fore+".001"],Transform3D(distal,joint.lerp(end,.5)))
    rig.set_bone_global_pose(bones[wrist],hand)
    for id in palm:rig.set_bone_global_pose(bones[id],hand*palm[id])
    return rig.to_global(hand*pin)

# Scissor frame: X points to the thumb bow, -Z runs down the blades.
# Opening and closing are about the two imported Y pivots. Only the folded
# handles flex so the rings stay apart when the blade edges cross.
const TOOL_SCALE=.635
const JAW_Z=-.126
const BOW=Vector3(.057,.004,.097)
const CLOSE=-.336
const OPEN=.043
const FLEX=.247
var shear_contacts={}
func form_bows(rings):
    for i in rings.size():
        var part=rings[i]
        var src=part.mesh
        var mesh=ArrayMesh.new()
        mesh.add_blend_shape("PaperGrip")
        mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
        for surface in src.get_surface_count():
            var a=src.surface_get_arrays(surface)
            var variation=[]
            variation.resize(Mesh.ARRAY_MAX)
            var pts=a[Mesh.ARRAY_VERTEX].duplicate()
            var ns=a[Mesh.ARRAY_NORMAL].duplicate()
            var tan=a[Mesh.ARRAY_TANGENT].duplicate() if a[Mesh.ARRAY_TANGENT]!=null else null
            for j in pts.size():
                var fold=Basis(Vector3.UP,(FLEX if i==0 else -FLEX)*smoothstep(.003,.038,pts[j].z))
                pts[j]=fold*pts[j]
                ns[j]=fold*ns[j]
                if tan!=null:
                    var axis=fold*Vector3(tan[4*j],tan[4*j+1],tan[4*j+2])
                    for k in 3:tan[4*j+k]=axis[k]
            variation[Mesh.ARRAY_VERTEX]=pts
            variation[Mesh.ARRAY_NORMAL]=ns
            variation[Mesh.ARRAY_TANGENT]=tan
            mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[variation])
            mesh.surface_set_material(surface,src.surface_get_material(surface))
        part.mesh=mesh

func tool_local():
    var pitch=.295
    var basis=Basis(Vector3(0,-sin(pitch),cos(pitch)),Vector3.LEFT,Vector3(0,-cos(pitch),-sin(pitch)))
    var hand=Vector3(-.021,.077,.017)
    var tool=basis.scaled(Vector3.ONE*(TOOL_SCALE/1.22))
    return Transform3D(tool,hand-tool*Vector3(0,0,.095))

func finger_chain(s,w,digit,tip,pole,distal):
    var id="DEF-Finger_"+digit
    var b1=id+"1.R"
    var b2=id+"2.R"
    var b3=id+"3.R"
    var inv=rest_bone("DEF-Wrist.R").affine_inverse()
    var a=inv*rest_bone(b1)
    var b=inv*rest_bone(b2)
    var c=inv*rest_bone(b3)
    var u=a.origin.distance_to(b.origin)
    var v=b.origin.distance_to(c.origin)
    var dir=(tip-a.origin).normalized()
    var d=clampf(tip.distance_to(a.origin),absf(u-v)+.0001,u+v-.00002)
    var along=(d*d+u*u-v*v)/(2.*d)
    var mid=a.origin+dir*along+pole.slide(dir).normalized()*sqrt(maxf(0.,u*u-along*along))
    var end=a.origin+dir*d
    var joints=[a,b,c]
    var positions=[a.origin,mid,end]
    var dirs=[(mid-a.origin).normalized(),(end-mid).normalized(),distal.normalized()]
    for j in 3:
        var pose=joints[j]
        pose.origin=positions[j]
        pose.basis=Basis(Quaternion(pose.basis.y.normalized(),dirs[j]))*pose.basis
        s.set_bone_global_pose(bones[id+str(j+1)+".R"],w*pose)

func hold_scissors(s,tool,rings,open_angle):
    var flex=clampf(open_angle/CLOSE,0.,1.)
    var wrist=s.get_bone_global_pose(bones["DEF-Wrist.R"])
    var local=tool_local()
    tool.global_transform=s.global_transform*wrist*local
    var centers=[]
    for i in 2:
        var sign_x=1. if i==0 else -1.
        rings[i].rotation.y=open_angle*sign_x
        rings[i].set_blend_shape_value(0,flex)
        var ring=Vector3(sign_x*BOW.x,sign_x*BOW.y,BOW.z)
        ring=ring.lerp(ring.rotated(Vector3.UP,sign_x*FLEX),flex)
        centers.append(local*rings[i].transform*ring)
    var thumb=centers[0]
    var middle=centers[1]
    var delta=wrist*rest_bone("DEF-Wrist.R").affine_inverse()
    for d in ["Index","Middle","Ring","Pinky"]:
        var n="DEF-Finger_"+d+"_Carpal.R"
        s.set_bone_global_pose(bones[n],delta*rest_bone(n))
    finger_chain(s,wrist,"Thumb",thumb+Vector3(.007,-.003,-.001),Vector3(.64,-.1,1.),Vector3(-1.,.36,.12))
    finger_chain(s,wrist,"Middle",middle+Vector3(-.005,-.004,0),Vector3(.64,1.,-.04),Vector3(-.94,-.40,.08))
    finger_chain(s,wrist,"Index",Vector3(-.001,.109,.028),Vector3(.95,.52,.13),Vector3(-.26,.76,-.6))
    finger_chain(s,wrist,"Ring",middle+Vector3(-.004,-.002,-.033),Vector3(.5,1.,-.45),Vector3(-.84,-.7,.3))
    finger_chain(s,wrist,"Pinky",middle+Vector3(-.014,-.012,-.047),Vector3(.5,1.,-.49),Vector3(-.8,-.56,.6))
    shear_contacts={"thumb":s.to_global(wrist*thumb),"middle":s.to_global(wrist*middle),"edge":tool.to_global(Vector3(0,0,JAW_Z))}

func snip(tool,rings,bite,dir,weight,blade):
    var w=Vector3.UP.slide(dir).normalized()
    var desired=Transform3D(Basis(w,(-dir).cross(w),-dir).scaled(Vector3.ONE*TOOL_SCALE),bite-dir*(-JAW_Z*TOOL_SCALE))
    var aim=desired*tool_local().affine_inverse()
    var axes=(rig.global_transform.affine_inverse()*aim).basis.orthonormalized()
    reach_pin(".R",aim.origin,weight,axes)
    hold_scissors(rig,tool,rings,blade)
    return shear_contacts.edge

func plant_foot(side,world_target):
    var hip="DEF-Thigh"+side
    var knee="DEF-Shin"+side
    var ankle="DEF-Foot"+side
    var u=pos(hip)
    var l=pos(knee)
    var foot=pos(ankle)
    var target=rig.to_local(world_target)
    var a=u.origin.distance_to(l.origin)
    var b=l.origin.distance_to(foot.origin)
    var vec=target-u.origin
    var d=clampf(vec.length(),absf(a-b)+.001,a+b-.00001)
    var axis=vec.normalized()
    var pole=Vector3(.08 if side==".L" else -.08,0,1).slide(axis).normalized()
    var along=(a*a+d*d-b*b)/(2.*d)
    var mid=u.origin+axis*along+pole*sqrt(maxf(0.,a*a-along*along))
    target=u.origin+axis*d
    var q1=Quaternion((l.origin-u.origin).normalized(),(mid-u.origin).normalized())
    var q2=Quaternion((foot.origin-l.origin).normalized(),(target-mid).normalized())
    rig.set_bone_global_pose(bones[hip],Transform3D(Basis(q1)*u.basis,u.origin))
    rig.set_bone_global_pose(bones[knee],Transform3D(Basis(q2)*l.basis,mid))
    rig.set_bone_global_pose(bones[ankle],Transform3D(foot.basis,target))

func key_pinch_local():
    return key_pinch_local_on(rig)

func key_pinch():
    return Vector3(0,0,.782)+Basis(Vector3.UP,PI)*(key_pinch_local()*1.22)

func sway(offset):
    var x=offset.x/(.085 if offset.x>0 else -.113)
    var y=offset.y/(.094 if offset.y>0 else -.085)
    var a=sample("Chime_Sway_5Way",2 if offset.x>=0 else 1)
    var b=sample("Chime_Sway_5Way",3 if offset.y>=0 else 4)
    var total=x+y
    var target=blend(a,b,y/maxf(.00001,total))
    apply_pose(blend(sample("Chime_Sway_5Way",0),target,minf(1.,total)),"ring",.07)
    return key_pinch()

func plumage(u,press,calm):
    var frames=[]
    for key in ["Bird_Hover_Track","Bird_Stroke_Track"]:
        var middle=layer(key,48.*u)
        var end=layer(key+("_Calm0" if calm<.5 else "_Calm1"),48.*u)
        frames.append(blend(middle,end,absf(2.*calm-1.)))
    return apply_pose(blend(frames[0],frames[1],press),"pet",.18)

func overlay(label,frame,hand_only=false):
    return overlay_on(rig,label,frame,".R",1.,hand_only)

## 单手上半身叠加（支持站立待机、行走、跑步、蹲姿 Aux11/12、上下楼梯、跳跃全状态骨架）
func overlay_on(s:Skeleton3D,label:String,frame:float,side:String=".R",weight:float=1.,hand_only:bool=false)->Vector3:
    return overlay_pose_on(s,track(label,frame),side,weight,hand_only)

func overlay_pose_on(s:Skeleton3D,pose:Dictionary,side:String,weight:float,hand_only:bool)->Vector3:
    # The detached knuckles must blend in wrist space while the arm swings.
    var previous_wrist_inv:=Transform3D.IDENTITY
    if weight<.999:
        previous_wrist_inv=rig_global_on(s,"DEF-Wrist"+side).affine_inverse()
    var anchor=("DEF-Wrist"+side) if hand_only else ("DEF-Shoulder"+side)
    var xf=rig_global_on(s,anchor)
    var bind=pose_global(pose,anchor)
    if not hand_only:
        var q_live=xf.basis.orthonormalized().get_rotation_quaternion()
        var q_src=bind.basis.orthonormalized().get_rotation_quaternion()
        var q_diff=(q_live*q_src.inverse()).normalized()
        var damped=Basis(Quaternion.IDENTITY.slerp(q_diff,.35))*bind.basis.orthonormalized()
        xf=Transform3D(damped,xf.origin)
    var delta=xf*bind.affine_inverse()
    for n in arm:
        if arm[n]!=side or palm_set.has(n) or (hand_only and not "Finger_" in n):continue
        var i=bones[n]
        var tgt=(delta*pose[n]) if s.get_bone_parent(i)<0 else pose[n]
        s.set_bone_pose(i,tgt if weight>=.999 else s.get_bone_pose(i).interpolate_with(tgt,weight))
    if pose.has("_wl_DEF-Finger_Index1"+side):
        var w_now=rig_global_on(s,"DEF-Wrist"+side)
        for prefix in PALM_ROOTS:
            var root=prefix+side
            var i=bones[root]
            var offset:Transform3D=pose["_wl_"+root]
            if weight<.999:
                offset=(previous_wrist_inv*s.get_bone_pose(i)).interpolate_with(offset,weight)
            s.set_bone_pose(i,w_now*offset)
    if s==rig:update_points()
    if side==".R":
        return s.to_global(key_pinch_local_on(s))
    var lw=bones["DEF-Wrist.L"]
    return s.to_global(s.get_bone_global_pose(lw)*Vector3(0,.038,.012))

## 双手托举上半身叠加（用于孔明灯、掌心叶舟、掌心浮叶：下半身保持自然站立待机/行走/蹲姿/楼梯/跳跃，裙摆自然下垂不翘起！）
func overlay_two_hand_carry(s:Skeleton3D,frame:float=0.,weight:float=1.,reach_blend:float=0.)->Vector3:
    if not clips.has("Walk_Carry"):return s.global_position+Vector3(0,.85,0)
    var pose=track("Walk_Carry",frame)
    if reach_blend>.001 and clips.has("Desk_PickPlace"):
        pose=blend(pose,track("Desk_PickPlace",14.),reach_blend)
    var sh_l=bones["DEF-Shoulder.L"]
    var sh_r=bones["DEF-Shoulder.R"]
    var piv_live=.5*(s.get_bone_pose(sh_l).origin+s.get_bone_pose(sh_r).origin)
    var piv_src=.5*(pose["DEF-Shoulder.L"].origin+pose["DEF-Shoulder.R"].origin)
    var q_live=rig_global_on(s,"DEF-Chest").basis.orthonormalized().get_rotation_quaternion()
    var q_src=pose_global(pose,"DEF-Chest").basis.orthonormalized().get_rotation_quaternion()
    var q_diff=(q_live*q_src.inverse()).normalized()
    var damped_basis=Basis(Quaternion.IDENTITY.slerp(q_diff,.32))
    var delta=Transform3D(damped_basis,piv_live-damped_basis*piv_src)
    for n in arm:
        if palm_set.has(n):continue
        var i=bones[n]
        var tgt=(delta*pose[n]) if s.get_bone_parent(i)<0 else pose[n]
        s.set_bone_pose(i,tgt if weight>=.999 else s.get_bone_pose(i).interpolate_with(tgt,weight))
    for side in [".L",".R"]:
        if pose.has("_wl_DEF-Finger_Index1"+side):
            var w_now=rig_global_on(s,"DEF-Wrist"+side)
            for prefix in PALM_ROOTS:
                var root=prefix+side
                var i=bones[root]
                var tgt=w_now*pose["_wl_"+root]
                s.set_bone_pose(i,tgt if weight>=.999 else s.get_bone_pose(i).interpolate_with(tgt,weight))
    if s==rig:update_points()
    var mid=Vector3.ZERO
    for side in [".L",".R"]:
        var b=bones["DEF-Finger_Index3"+side]
        mid+=s.to_global(s.get_bone_global_pose(b)*Vector3(0,.008,.003))*.5
    return mid

## 楼梯专属驻足待机下半身姿态（一脚踏上一级台阶自然曲膝、上身保持呼吸与双手/单手托举）
func overlay_stair_idle_legs(s:Skeleton3D,facing_uphill:bool,weight:float=.44)->void:
    var clip_name="Upstairs" if facing_uphill else "Downstairs"
    if not clips.has(clip_name):return
    var pose=track(clip_name,0. if facing_uphill else 2.)
    var sp_i=bones["DEF-Spine"]
    var delta_hip=s.get_bone_pose(sp_i)*pose["DEF-Spine"].affine_inverse()
    for n in leg_bones:
        var i=bones[n]
        var tgt=(delta_hip*pose[n]) if s.get_bone_parent(i)<0 else pose[n]
        s.set_bone_pose(i,s.get_bone_pose(i).interpolate_with(tgt,weight))
    for n in skirt_bones:
        var i=bones[n]
        var tgt=(delta_hip*pose[n]) if s.get_bone_parent(i)<0 else pose[n]
        s.set_bone_pose(i,s.get_bone_pose(i).interpolate_with(tgt,weight*.65))

const ANCHOR_PADS=[Vector3(0.00070987,0.01826414,0.00222360), Vector3(0.00075924,0.01960064,0.00265017), Vector3(0.00122068,0.01826551,0.00442795)]
const GRIP_PADS=[
    [
        [Vector3(-0.00230394,0.01705253,-0.00277561), Vector3(-0.00336896,0.01906449,0.00087423), Vector3(0.00535803,0.00109821,-0.00905774)],
        [Vector3(-0.00230394,0.01705253,-0.00277561), Vector3(-0.00336896,0.01906449,0.00087423), Vector3(0.00535803,0.00109821,-0.00905774)],
        [Vector3(-0.00321974,0.01652208,-0.00197400), Vector3(-0.00396950,0.01802167,0.00141047), Vector3(0.00673467,0.00075259,-0.00816414)],
        [Vector3(-0.00321974,0.01652208,-0.00197400), Vector3(-0.00440393,0.01655762,0.00200992), Vector3(0.00800727,0.00044797,-0.00694073)],
        [Vector3(-0.00387992,0.01588101,0.00059329), Vector3(-0.00479746,0.01431249,0.00255991), Vector3(0.00800727,0.00044797,-0.00694073)],
        [Vector3(-0.00359312,0.01614893,0.00187258), Vector3(-0.00479746,0.01431249,0.00255991), Vector3(0.00661412,0.00854908,-0.00681878)],
        [Vector3(-0.00425997,0.01449034,0.00090070), Vector3(-0.00513391,0.01158077,0.00300551), Vector3(0.00787801,0.00831378,-0.00568664)],
        [Vector3(-0.00464198,0.01246756,0.00114969), Vector3(-0.00539546,0.00866288,0.00332951), Vector3(0.00787801,0.00831378,-0.00568664)],
        [Vector3(-0.00533466,0.00733612,0.00147792), Vector3(-0.00576598,0.00847762,0.00161745), Vector3(0.00787801,0.00831378,-0.00568664)],
        [Vector3(-0.00599288,0.00040885,-0.00059211), Vector3(-0.00609821,0.00138682,0.00183572), Vector3(0.00787801,0.00831378,-0.00568664)],
        [Vector3(-0.00599288,0.00040885,-0.00059211), Vector3(-0.00609821,0.00138682,0.00183572), Vector3(0.00787801,0.00831378,-0.00568664)],
        [Vector3(-0.00599288,0.00040885,-0.00059211), Vector3(-0.00609821,0.00138682,0.00183572), Vector3(0.00787801,0.00831378,-0.00568664)],
    ],
    [
        [Vector3(-0.00250799,0.01729906,-0.00189097), Vector3(-0.00396950,0.01802167,0.00141047), Vector3(0.00673467,0.00075259,-0.00816414)],
        [Vector3(-0.00250799,0.01729906,-0.00189097), Vector3(-0.00396950,0.01802167,0.00141047), Vector3(0.00673467,0.00075259,-0.00816414)],
        [Vector3(-0.00339003,0.01673934,-0.00084712), Vector3(-0.00396950,0.01802167,0.00141047), Vector3(0.00673467,0.00075259,-0.00816414)],
        [Vector3(-0.00337416,0.01696555,0.00033565), Vector3(-0.00440393,0.01655762,0.00200992), Vector3(0.00800727,0.00044797,-0.00694073)],
        [Vector3(-0.00390807,0.01476178,0.00235977), Vector3(-0.00479746,0.01431249,0.00255991), Vector3(0.00800727,0.00044797,-0.00694073)],
        [Vector3(-0.00456609,0.01020172,0.00308616), Vector3(-0.00444264,0.00878424,0.00469854), Vector3(0.00747914,0.01320474,-0.00477454)],
        [Vector3(-0.00486052,0.00748025,0.00332862), Vector3(-0.00569366,0.00147685,0.00369095), Vector3(0.00779301,0.01007070,-0.00538578)],
        [Vector3(-0.00537791,0.00050243,0.00360537), Vector3(-0.00569366,0.00147685,0.00369095), Vector3(0.00898737,0.00421996,-0.00463344)],
        [Vector3(-0.00589097,0.00046308,0.00159358), Vector3(-0.00569366,0.00147685,0.00369095), Vector3(0.00900472,0.00219462,-0.00493770)],
        [Vector3(-0.00589097,0.00046308,0.00159358), Vector3(-0.00569366,0.00147685,0.00369095), Vector3(0.00961581,0.00196746,-0.00280104)],
        [Vector3(-0.00589097,0.00046308,0.00159358), Vector3(-0.00569366,0.00147685,0.00369095), Vector3(0.00996815,0.00179711,-0.00040976)],
        [Vector3(-0.00589097,0.00046308,0.00159358), Vector3(-0.00569366,0.00147685,0.00369095), Vector3(0.00996815,0.00179711,-0.00040976)],
    ],
    [
        [Vector3(-0.00250799,0.01729906,-0.00189097), Vector3(-0.00336896,0.01906449,0.00087423), Vector3(0.00535803,0.00109821,-0.00905774)],
        [Vector3(-0.00250799,0.01729906,-0.00189097), Vector3(-0.00336896,0.01906449,0.00087423), Vector3(0.00535803,0.00109821,-0.00905774)],
        [Vector3(-0.00321974,0.01652208,-0.00197400), Vector3(-0.00396950,0.01802167,0.00141047), Vector3(0.00673467,0.00075259,-0.00816414)],
        [Vector3(-0.00321974,0.01652208,-0.00197400), Vector3(-0.00440393,0.01655762,0.00200992), Vector3(0.00800727,0.00044797,-0.00694073)],
        [Vector3(-0.00387992,0.01588101,0.00059329), Vector3(-0.00479746,0.01431249,0.00255991), Vector3(0.00800727,0.00044797,-0.00694073)],
        [Vector3(-0.00359312,0.01614893,0.00187258), Vector3(-0.00479746,0.01431249,0.00255991), Vector3(0.00654864,0.01027746,-0.00646659)],
        [Vector3(-0.00359312,0.01614893,0.00187258), Vector3(-0.00513391,0.01158077,0.00300551), Vector3(0.00779301,0.01007070,-0.00538578)],
        [Vector3(-0.00464198,0.01246756,0.00114969), Vector3(-0.00539546,0.00866288,0.00332951), Vector3(0.00787801,0.00831378,-0.00568664)],
        [Vector3(-0.00533466,0.00733612,0.00147792), Vector3(-0.00576598,0.00847762,0.00161745), Vector3(0.00787801,0.00831378,-0.00568664)],
        [Vector3(-0.00599288,0.00040885,-0.00059211), Vector3(-0.00609821,0.00138682,0.00183572), Vector3(0.00787801,0.00831378,-0.00568664)],
        [Vector3(-0.00599288,0.00040885,-0.00059211), Vector3(-0.00609821,0.00138682,0.00183572), Vector3(0.00787801,0.00831378,-0.00568664)],
        [Vector3(-0.00599288,0.00040885,-0.00059211), Vector3(-0.00609821,0.00138682,0.00183572), Vector3(0.00787801,0.00831378,-0.00568664)],
    ],
]
func contact_pads(branch,frame):
    var i=clampi(floori(frame)-13,0,10)
    var u=clampf(frame-13.-i,0.,1.)
    var samples=GRIP_PADS[branch]
    for j in 3:
        for h in [".R",".L"]:
            var digit=["Index","Middle","Thumb" if h==".R" else "Ring"][j]
            var point=samples[i][j].lerp(samples[i+1][j],u) if h==".R" else ANCHOR_PADS[j]
            var p=pos("DEF-Finger_"+digit+"3"+h)*point
            pads[h][digit]=Vector3(0,0,.782)+Basis(Vector3.UP,PI)*(p*1.22)
    for h in [".R",".L"]:
        tips[h]=(pads[h].Index+pads[h].Middle)*.5
