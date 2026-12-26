extends RefCounted

const FIRE_POS=Vector3(.62,.752,12.663)
const LEAF_POS=Vector3(1.12,.66,1.58)
const FIBER=preload("res://assets/Valley_Cotton_Normal.png")
var nodes=[]
var corners=[]
var seal
var collection
var hand_sheet
var flames=[]
var fire_crease=paper("dc8831",.18)
var crease=paper("356960")
var warm
var cool

func paper(hex,emission=0.):
    var m=StandardMaterial3D.new()
    m.albedo_color=Color(hex)
    m.normal_enabled=true
    m.normal_texture=FIBER
    m.normal_scale=.63
    m.uv1_triplanar=true
    m.uv1_scale=Vector3.ONE*3.8
    m.roughness=.86
    m.cull_mode=BaseMaterial3D.CULL_DISABLED
    if emission>0:
        m.emission_enabled=true
        m.emission=Color("ffad39")
        m.emission_energy_multiplier=emission
    return m

func part(parent,mesh,loc,mat):
    var obj=MeshInstance3D.new()
    obj.mesh=mesh
    obj.material_override=mat
    parent.add_child(obj)
    obj.position=loc
    return obj

func card(parent,loc,size,mat):
    var mesh=BoxMesh.new()
    mesh.size=size
    return part(parent,mesh,loc,mat)

func pleat(parent,y,h,r1,r2,mat):
    var mesh=CylinderMesh.new()
    mesh.radial_segments=8
    mesh.top_radius=r1
    mesh.bottom_radius=r2
    mesh.height=h
    return part(parent,mesh,Vector3.UP*y,mat)

func page_y(u):
    return .026+.015*sin(u*PI)+.004*u

func page(parent,sign_x,mat):
    var s=SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in 12:
        for corner in [0,1,2,2,1,3]:
            var u=(i+(corner%2))/12.
            var z=.139 if corner>1 else -.139
            s.set_uv(Vector2(u,z))
            s.add_vertex(Vector3(sign_x*(.004+u*.194),page_y(u),z))
    s.generate_normals()
    return part(parent,s.commit(),Vector3.ZERO,mat)

func create(g):
    warm=paper("ffe6ab",.185)
    cool=paper("78d9d4")
    var ivory=paper("fff6df")
    var bone=paper("e9dcc6")
    var gold=paper("b75319",.05)
    var jade=paper("22736c")
    var stand=Node3D.new()
    stand.name="FoldedLectern"
    g.add_child(stand)
    stand.position=LEAF_POS.slide(Vector3.UP)
    pleat(stand,.055,.11,.25,.32,bone)
    pleat(stand,.235,.25,.15,.25,ivory)
    pleat(stand,.485,.25,.285,.15,bone)
    pleat(stand,.36,.025,.174,.174,jade)
    pleat(stand,.626,.068,.336,.30,ivory)
    for i in 8:
        var a=(i+.5)*TAU/8
        var rib=card(stand,Vector3(sin(a)*.194,.233,cos(a)*.194),Vector3(.025,.266,.018),bone)
        rib.rotation=Vector3(-.36,a,0.)
    g.block(stand.position+Vector3.UP*.32,Vector3(.49,.64,.49))
    for side in 2:
        var book=Node3D.new()
        book.name="LeafManual" if side else "FireManual"
        g.add_child(book)
        nodes.append(book)
        book.position=LEAF_POS if side else FIRE_POS
        book.rotation.y=-.29 if side else .18
        var dye=jade if side else gold
        var edge=cool if side else paper("ffdf9c")
        card(book,Vector3(0,.006,0),Vector3(.438,.012,.308),dye)
        card(book,Vector3(.112,.008,.158),Vector3(.019,.005,.124),dye)
        card(book,Vector3(0,.019,0),Vector3(.015,.031,.304),dye)
        for sx in [-1,1]:
            for layer in 4:
                card(book,Vector3(.104*sx,.013+layer*.004,0),Vector3(.198-layer*.001,.004,.29-layer*.002),bone if layer%2==0 else ivory)
            var pg=page(book,sx,edge if sx==1 else ivory)
            if sx==1:corners.append(pg)
            for i in 6:
                var u=(i+.5)/6.
                card(book,Vector3(sx*(.004+.194*u),page_y(u)+.0017,-.104),Vector3(.026,.001,.003),dye).rotation.z=sx*.21*cos(u*PI)
            if sx<0:
                for i in 5:
                    card(book,Vector3(-.104,.043,-.061+i*.028),Vector3(.104-.013*(i%3),.001,.005),dye)
            else:
                for i in 3:
                    card(pg,Vector3(.102,.044+i*.002,0),Vector3(.087-i*.028,.002,.087-i*.028),edge if i==1 else dye).rotation.y=PI/4.
        if side==0:
            seal=card(book,Vector3(0,.21,0),Vector3(.032,.060,.032),paper("ffdf81",3.))
            seal.rotation.z=.62
            g.bulb(Vector3(0,.205,0),Color("ffb548"),.08,.64,book)
    collection=Node3D.new()
    g.add_child(collection)
    hand_sheet=card(collection,Vector3.ZERO,Vector3(.235,.005,.174),warm)
    for i in 3:flames.append(g.put("Tongue",Vector3.ZERO,1.,collection))
    g.bulb(Vector3.ZERO,g.GOLD,.47,.84,collection)
    collection.hide()

func tick(g):
    warm.emission_energy_multiplier=.185+.055*sin(g.tm*3.)
    seal.position.y=.19+.018*sin(g.tm*3.)
    seal.scale=Vector3.ONE*(.87+.16*sin(g.tm*3.))
    seal.rotation.y=g.tm*1.8
    corners[1].rotation.z=.042+.036*sin(g.tm*3.2)+.012*sin(g.tm*7.3)
    for i in 2:nodes[i].visible=not g.manuals[i]

func gather(g,palm):
    var u=clampf(g.t/.65,0.,1.)
    collection.show()
    collection.global_position=palm
    for i in 3:
        var f=flames[i]
        var v=smoothstep(.042*i,.67+.035*i,u)
        var a=i*TAU/3.+v*5.4
        var hearth=Vector3(-1.15+.115*(i-1),.64,12.58)
        f.global_position=hearth.lerp(palm,v)+Vector3(.093*cos(a),.162,.091*sin(a))*sin(v*PI)
        f.rotation=Vector3(.06,a,.24*sin(a))
        f.scale=Vector3(.32,.48,.32)*maxf(.001,1.-smoothstep(.59,.83,u))
    var k=smoothstep(.53,.76,u)
    var tuck=smoothstep(.79,1.,u)
    hand_sheet.scale=Vector3.ONE*maxf(.001,k*(1.-tuck))
    hand_sheet.position=Vector3.UP*.032+((g.pawn.position+Vector3.UP*.69)-palm)*tuck
    hand_sheet.rotation=Vector3(.43,k*PI,.28)
    if u>=1.:collection.hide()

