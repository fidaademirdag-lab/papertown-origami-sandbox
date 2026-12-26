extends RefCounted
## The Valley's cotton paper. Lit facets use the Guide, Hot and Lamp stocks.
const FIBER=preload("res://assets/furniture/Valley_Cotton_Normal.png")

static func _paper(base:Color,tint:Color,energy:float)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=base
	m.roughness=.90
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.normal_enabled=true
	m.normal_texture=FIBER
	m.normal_scale=.63
	m.uv1_triplanar=true
	m.uv1_scale=Vector3.ONE*3.8
	m.emission_enabled=true
	m.emission=tint
	m.emission_energy_multiplier=energy
	return m

static func sheet()->StandardMaterial3D:
	return _paper(Color("ffe6ab"),Color("ffcf78"),1.42)

static func _lit(hex:String,energy:float)->StandardMaterial3D:
	var tint:=Color(hex)
	return _paper(tint.darkened(.5),tint,energy)

static func hot()->StandardMaterial3D:
	return _lit("ffbe54",2.03)

static func guide()->StandardMaterial3D:
	return _lit("ffcd78",1.35)

static func lamp()->StandardMaterial3D:
	return _lit("ff982b",1.44)

static func _facet(parent:Node3D,label:String,vertices:Array,material:Material):
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in vertices:st.add_vertex(point)
	st.generate_normals()
	var piece:=MeshInstance3D.new()
	piece.name=label
	piece.mesh=st.commit()
	piece.material_override=material
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)

static func swallow(span:float)->Node3D:
	# The V4E forked tail and creased wings share a hinge along the long fold.
	var base:=Node3D.new()
	base.name="FireSwallow"
	var bright:=hot()
	var face:=guide()
	var valley:=lamp()
	var nose:=Vector3(0,.02,-.78)*span
	var breast:=Vector3(0,-.10,-.22)*span
	var back:=Vector3(0,.08,.18)*span
	var fork:=Vector3(0,.01,.40)*span
	var peak:=Vector3(0,.14,-.34)*span
	for side:float in [-1.,1.]:
		var tip:=Vector3(1.05*side,.28,.34)*span
		var elbow:=Vector3(.55*side,.16,-.05)*span
		var root:=nose.lerp(back,.50)+Vector3.RIGHT*side*.055*span
		var ridge:=Vector3(.44*side,.23,.059)*span
		var tail:=Vector3(.24*side,.06,.82)*span
		var keel:=Vector3(.095*side,.089,.436)*span
		_facet(base,"Spine",[nose,peak,root,peak,back,root,back,keel,tail],bright)
		_facet(base,"Keel",[nose,root,breast,breast,root,back,back,fork,keel,keel,fork,tail],valley)
		var wing:=Node3D.new()
		wing.name="LeftWing" if side<0 else "RightWing"
		wing.position=nose
		wing.set_meta("axis",nose.direction_to(back))
		base.add_child(wing)
		_facet(wing,"LeadingFold",[Vector3.ZERO,elbow-nose,(back-nose)*.50,elbow-nose,tip-nose,ridge-nose],bright)
		_facet(wing,"WingPaper",[elbow-nose,ridge-nose,(back-nose)*.50,ridge-nose,back-nose,(back-nose)*.50],face)
		_facet(wing,"TrailingFold",[tip-nose,back-nose,ridge-nose],valley)
	return base
