extends MeshInstance3D
## Anchor ink to the same plane as pointer picking. Draw it over the curl so
## the target and the final crease stay readable from every camera angle.
const GOLD := Color(1.48,.71,.16,1.0)
const IVORY := Color(1.45,1.11,.52,1.0)
const INK := Color(.12,.028,.009,.90)
const JADE := Color(.045,.80,.65,1.0)
const RED := Color(.83,.065,.023,1.0)
const OUTLINE := Color(.07,.018,.009,.37)
var _ink := ImmediateMesh.new()
var _material := StandardMaterial3D.new()
var _height := 0.0
var _drawing := false
var _phase := 0.0

func _ready() -> void:
	mesh = _ink
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.no_depth_test = true
	_material.render_priority = 4

func start(height: float, clock: float) -> void:
	_ink.clear_surfaces()
	_drawing = false
	_height = height
	_phase = clock

func finish() -> void:
	if _drawing:
		_ink.surface_end()
		_drawing = false

func _v(p: Vector2, color: Color) -> void:
	_v3(Vector3(p.x,_height,p.y),color)

func _v3(p: Vector3, color: Color) -> void:
	if not _drawing:
		_ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_material)
		_drawing = true
	_ink.surface_set_color(color)
	_ink.surface_add_vertex(p)

func _tri(a: Vector2,b: Vector2,c: Vector2,color: Color) -> void:
	_v(a,color)
	_v(b,color)
	_v(c,color)

func _line(a: Vector2,b: Vector2,w: float,color: Color) -> void:
	if a.distance_squared_to(b) < .0000000001:
		return
	var n := (b-a).normalized().orthogonal()*(.5*w)
	_tri(a-n,a+n,b-n,color)
	_tri(b-n,a+n,b+n,color)

func _ring(at: Vector2,r: float,w: float,col: Color,solid: bool = false) -> void:
	var last := at+Vector2.RIGHT*r
	for i in range(1,37):
		var b := at+Vector2.from_angle(TAU*i/36.0)*r
		if solid:
			_tri(at,last,b,col)
		else:
			_line(last,b,w,col)
		last=b

func handle(at: Vector2,guide := false) -> void:
	var wave := .5+.5*sin(_phase*3.9)
	var r := .0145+.003*wave if not guide else .021+.004*wave
	_ring(at,r*1.36,.0008,Color(1.25,.63,.16,.56))
	_ring(at,r,.0056,INK)
	_ring(at,r,.0028,IVORY)
	_ring(at,.007,0,INK,true)
	_ring(at,.0048,0,GOLD,true)

func _dashes(a: Vector2,b: Vector2,cut: bool,locked: bool) -> void:
	var length := a.distance_to(b)
	if length<.0002:
		return
	var dir := (b-a)/length
	var period := .022 if cut else .029
	var offset := -period*fposmod(_phase*1.37,1.0)
	var tint := RED if cut else (IVORY if locked else GOLD)
	while offset < length:
		var u := a+dir*maxf(offset,0)
		var v := a+dir*minf(offset+.64*period,length)
		if offset+.64*period>0:
			_line(u,v,.0068,INK)
			_line(u,v,.0029,tint)
		offset+=period
	for p in [a,b]:
		_ring(p,.005,0,INK,true)
		_ring(p,.0036,0,IVORY,true)

func axes(segments: Array,locked: bool) -> void:
	for seg in segments:
		_dashes(seg.a,seg.b,false,locked)

func alignment(a: Vector2,b: Vector2) -> void:
	# Continuous foil on the receiving edge, distinct from the dashed hinge.
	_line(a,b,.010,Color(.84,.36,.025,.30))
	_line(a,b,.0052,INK)
	_line(a,b,.0034,GOLD)
	var glow := fposmod(_phase*.82,1.24)-.12
	var left := a.lerp(b,clampf(glow-.12,0.,1.))
	var right := a.lerp(b,clampf(glow+.12,0.,1.))
	_line(left,right,.0036,IVORY)
	for p in [a,b]:
		_ring(p,.0042,0,GOLD,true)
		_ring(p,.0022,0,IVORY,true)

func _ribbon(a: Vector3,b: Vector3,width: float,color: Color,eye: Vector3) -> void:
	var side := (b-a).cross(eye-a)
	if side.length_squared()<1e-12:
		return
	side=side.normalized()*(.5*width)
	_v3(a-side,color)
	_v3(a+side,color)
	_v3(b-side,color)
	_v3(b-side,color)
	_v3(a+side,color)
	_v3(b+side,color)

func sculpt_hinge(a: Vector3,b: Vector3,center: Vector2,degrees: float,paired: bool,eye: Vector3) -> void:
	# Keep the foil legible even on a parent panel standing on edge.
	var axis := (b-a).normalized()
	if axis.is_zero_approx():
		return
	_ribbon(a,b,.007,INK,eye)
	_ribbon(a,b,.004,GOLD,eye)
	_ribbon(a,b,.0014,IVORY,eye)
	var midpoint := (a+b)*.5
	var radial := axis.cross(Vector3.UP).normalized()
	if radial.is_zero_approx():
		radial=axis.cross(Vector3.FORWARD).normalized()
	if radial.dot(Vector3(center.x,_height,center.y)-midpoint)<0.0:
		radial=-radial
	var radius := clampf(a.distance_to(b)*.17,.026,.052)
	var angle := deg_to_rad(degrees)*(.5 if paired else 1.0)
	for i in (2 if paired else 1):
		var offset := radial*radius*(1.0 if i==0 else -1.0)
		var sweep := angle if axis.cross(offset).y>=0.0 else -angle
		var last := midpoint+offset
		var count := maxi(1,ceili(absf(sweep)*10.))
		for j in range(1,count+1):
			var p := midpoint+offset.rotated(axis,sweep*float(j)/count)
			_ribbon(last,p,.004,INK,eye)
			_ribbon(last,p,.002,IVORY,eye)
			last=p
		_ribbon(midpoint,last,.002,GOLD,eye)

func target(at: Vector2) -> void:
	_ring(at,.0125,.0049,INK)
	_ring(at,.0125,.0027,JADE)
	_ring(at,.0042,0,GOLD,true)

func arrow(a: Vector2,b: Vector2) -> void:
	var dir := (b-a).normalized()
	var length := a.distance_to(b)
	if length < .034:
		return
	var from := a+dir*minf(.035,length*.15)
	var to := b-dir*minf(.022,length*.11)
	var ctrl := (a+b)*.5+dir.orthogonal()*minf(.115,length*.31)
	var tail := from
	for i in range(1,27):
		var t := i/26.0
		var q := from.lerp(ctrl,t).lerp(ctrl.lerp(to,t),t)
		_line(tail,q,.0067,Color(.13,.036,.012,.93))
		_line(tail,q,.0021,GOLD)
		tail=q
	var tangent := (to-ctrl).normalized()
	var normal := tangent.orthogonal()
	_tri(to+tangent*.009,to-tangent*.022+normal*.015,to-tangent*.022-normal*.015,INK)
	_tri(to+tangent*.004,to-tangent*.019+normal*.010,to-tangent*.019-normal*.010,GOLD)
	handle(a,true)
	target(b)

func cut_line(a: Vector2,b: Vector2) -> void:
	_dashes(a,b,true,false)

func scissors(p: Vector2,dir: Vector2) -> void:
	var u := Vector2.RIGHT.rotated(-PI*.25) if dir.is_zero_approx() else dir.normalized()
	var n := u.orthogonal()
	var spread := .009+.0025*sin(_phase*14.)
	for sign_value: int in [-1,1]:
		var a := p-u*.020+n*sign_value*spread
		var b := p+u*.028-n*sign_value*spread
		_line(a,b,.0062,INK)
		_line(a,b,.0036,IVORY)
		_ring(a,.0078,.005,INK)
		_ring(a,.0078,.0026,GOLD)
	_ring(p,.0037,0,RED,true)

func connector(p: Vector3, locked: bool) -> void:
	_height=p.y
	var c := Vector2(p.x,p.z)
	var r := .016+.002*sin(_phase*6.)
	var color := JADE if locked else GOLD
	_ring(c,r,.0055,INK)
	_ring(c,r,.0032,color)
	for i in range(4):
		var dir := Vector2.from_angle(PI*.5*i)
		_line(c+dir*r*.63,c+dir*r*1.48,.003,color)
	_ring(c,.004,0,IVORY,true)

