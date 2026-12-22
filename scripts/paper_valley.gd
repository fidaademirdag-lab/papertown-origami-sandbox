extends Node3D
## Folded landscape behind the desk. Static paper, burnished edges and windows
## are separate batches, so lighting the town costs one uniform change.
const CARD := preload("res://shaders/valley_card.gdshader")
const WATER := preload("res://shaders/creek_water.gdshader")
const PULP := preload("res://assets/textures/01_Origami_Pine_Tree_Pulp_F5F0E4.png")
const PAPER := 0
const BRASS := 1
const WINDOWS := 2
const STARS := 3
const THERMAL := 4
const GOLD := "eebb72"
const EDGE := "e2c49f"
const INK := "493e57"
const MINT := "8fb3a2"
const CREEK_Y := -.055
const GUST := Vector3(0,.9,-6.5)

var _rng := RandomNumberGenerator.new()
var _batches: Array[SurfaceTool] = []
var _swatch := {}
var _window := ShaderMaterial.new()
var _water := ShaderMaterial.new()
var _points := PackedVector4Array()
var _next := 0
var _clock := 0.
var _lit := 0.
var _target := 0.
var _thermal: MeshInstance3D
var _fireflies := MultiMesh.new()
var _hover: Array[Vector4] = []

func _ready() -> void:
	_rng.seed = 777142
	for i in 5:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batches.append(surface)
	_book()
	_promenade()
	_shores()
	_wharf()
	_skyline()
	_constellations()
	_gold_ring()
	_commit()
	_make_water()
	_motes()
	reset()

func reset() -> void:
	_points.resize(10)
	_points.fill(Vector4.ZERO)
	_next = 0
	_water.set_shader_parameter("impacts",_points)
	_lit = 0.
	_target = 0.
	_window.set_shader_parameter("windows",_lit)
	_water.set_shader_parameter("beacon",_lit)

func light_town() -> void:
	_target = 1.

func ripple(at: Vector3) -> void:
	_points[_next] = Vector4(at.x,at.z,_clock,1.)
	_next = (_next+1)%_points.size()
	_water.set_shader_parameter("impacts",_points)

func _process(dt: float) -> void:
	_clock += dt
	_water.set_shader_parameter("clock",_clock)
	if _lit != _target:
		_lit = move_toward(_lit,_target,dt*1.3)
		_water.set_shader_parameter("beacon",_lit)
		_window.set_shader_parameter("windows",_lit)
	_thermal.rotation.z = .14*_clock
	_thermal.position.y = GUST.y + .035*sin(1.5*_clock)
	_firefly_dance()

func _commit() -> void:
	for i in _batches.size():
		var mat := _window if i==WINDOWS else ShaderMaterial.new()
		mat.shader = CARD
		mat.set_shader_parameter("pulp",PULP)
		mat.set_shader_parameter("glow",[.035,.46,0.,2.1,1.23][i])
		mat.set_shader_parameter("town",i==WINDOWS)
		var node := MeshInstance3D.new()
		node.name = ["FoldedAtlas","DeckInlay","CottageWindows","NightLights","Updraft"][i]
		node.mesh = _batches[i].commit()
		node.material_override = mat
		if i==PAPER:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		else:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i==THERMAL:
			_thermal = node
			node.position = GUST
		add_child(node)
	_batches.clear()

func _make_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(4.604,10.404)
	plane.subdivide_width = 52
	plane.subdivide_depth = 110
	_water.shader = WATER
	var river := MeshInstance3D.new()
	river.name = "MoonCreek"
	river.mesh = plane
	river.material_override = _water
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	river.position = Vector3(0,CREEK_Y,-7.4)
	add_child(river)

func _tri(a: Vector3,b: Vector3,c: Vector3,hue: String,k := PAPER) -> void:
	var v := _batches[k]
	if not _swatch.has(hue):
		_swatch[hue] = Color(hue).srgb_to_linear()
	v.set_color(_swatch[hue])
	v.set_normal((c-a).cross(b-a).normalized())
	v.add_vertex(a)
	v.add_vertex(b)
	v.add_vertex(c)

func _panel(a: Vector3,b: Vector3,c: Vector3,d: Vector3,hue: String,k := PAPER) -> void:
	_tri(a,b,c,hue,k)
	_tri(a,c,d,hue,k)

func _box(center: Vector3, size: Vector3, hue: String, k := PAPER, basis := Basis.IDENTITY) -> void:
	var u := basis.x*size.x*.5
	var v := basis.y*size.y*.5
	var w := basis.z*size.z*.5
	for direction: float in [-1.,1.]:
		var a := center+v*direction
		var b := center+u*direction
		var c := center+w*direction
		_panel(a-u-w,a+u-w,a+u+w,a-u+w,hue,k)
		_panel(b-v-w,b+v-w,b+v+w,b-v+w,hue,k)
		_panel(c-v-u,c+v-u,c+v+u,c-v+u,hue,k)

func _rib(a: Vector3,b: Vector3,width: float,hue: String,k := PAPER) -> void:
	var axis := b-a
	if axis.length_squared()<.0000001:
		return
	var perp := Vector3.BACK if absf(axis.normalized().z)<.97 else Vector3.UP
	_box(.5*(a+b),Vector3(width,width,axis.length()),hue,k,Basis.looking_at(axis,perp))

func _book() -> void:
	# Exposed leaves and a thin brass headband around the edges of the book.
	for i in 4:
		var y := -.325+.042*i
		_box(Vector3(0,y,-8.02),Vector3(13.65-.016*i,.041,13.63-.015*i),
			["59455e","d6b68f","a17f73","ebcea5"][i])
	_box(Vector3(0,-.14,-8.02),Vector3(13.6,.083,13.56),"554d69")
	for d: float in [-1.,1.]:
		_box(Vector3(4.55*d,-.061,-8.02),Vector3(4.5,.122,13.56),"668582")
		_box(Vector3(6.71*d,.004,-8.02),Vector3(.033,.009,13.52),EDGE)
		_box(Vector3(6.62*d,.004,-8.02),Vector3(.014,.009,13.52),GOLD,BRASS)
	_box(Vector3(0,-.061,-1.72),Vector3(4.601,.122,.96),"72928b")
	_box(Vector3(0,-.061,-13.7),Vector3(4.601,.122,2.20),"76928e")
	# The front corners tuck over like a book cover.
	for d: float in [-1.,1.]:
		var corner := Vector3(6.8*d,.005,-1.24)
		var a := corner+Vector3(-.93*d,0,0)
		var b := corner+Vector3(0,0,-1.08)
		var c := corner + Vector3(-.61*d,.075,-.62)
		_tri(a,b,corner,"947184")
		_tri(a,b,c,"c19491")
		_rib(a,c,.016,EDGE)
		_rib(c,b,.016,EDGE)
	# Walnut gatefold from the back lip of the desk to the takeoff apron.
	for i in 6:
		var z := -.744-.091*i
		var width := 1.23+.047*i
		_box(Vector3(0,-.021+.0006*(6-i),z),Vector3(width,.044,.089),
			["ae7153","be8261","a66d51"][i%3])
		for d: float in [-1.,1.]:
			_box(Vector3(d*(width*.5-.069),.0056,z),Vector3(.017,.004,.017),GOLD,BRASS)
	for d: float in [-1.,1.]:
		_rib(Vector3(.61*d,.018,-.697),Vector3(.742*d,.014,-1.24),.037,"93513d")
		_rib(Vector3(.61*d,.038,-.697),Vector3(.742*d,.034,-1.24),.008,EDGE)
		for i in 3:
			var z := -.81-.135*i
			_rib(Vector3(.104*d,.008,z),Vector3(0,.008,z-.05),.012,GOLD,BRASS)

func _promenade() -> void:
	for d: float in [-1.,1.]:
		var a := Vector3(.64*d,.004,-1.243)
		var b := Vector3(.19*d,.004,-1.932)
		var path: Array[Vector3] = [
			Vector3(1.61*d,0,-1.54), Vector3(2.62*d,0,-1.69),Vector3(3.52*d,0,-2.14),
			Vector3(4.16*d,0,-3.12),Vector3(4.03*d,0,-4.71),Vector3(4.20*d,0,-6.43),
			Vector3(3.93*d,0,-8.21),Vector3(4.23*d,0,-10.5),Vector3(3.93*d,0,-11.55),
			Vector3(2.87*d,0,-12.47),Vector3(1.15*d,0,-13.29)]
		for i in path.size():
			var radius := .295 if i==0 else .43
			var axis := (path[i]-(a+b)*.5).normalized()
			var side := Vector3(-axis.z,0,axis.x)*radius*d
			var c := path[i]+side+Vector3.UP*.006
			var e := path[i]-side+Vector3.UP*.006
			_panel(a,c,e,b,"b29d88" if i%2==0 else "bca38c")
			var thin := Vector3.UP*.002
			_panel(a+thin,c+thin,c.lerp(e,.032)+thin,a.lerp(b,.032)+thin,"e4c191")
			_panel(b+thin,e+thin,e.lerp(c,.032)+thin,b.lerp(a,.032)+thin,"e4c191")
			# Thin interrupted stitch along the margins.
			for n in 8:
				var u := a.lerp(c,(n+.18)/8.).lerp(b.lerp(e,(n+.18)/8.),.089)
				var v := a.lerp(c,(n+.66)/8.).lerp(b.lerp(e,(n+.66)/8.),.089)
				_rib(u+Vector3.UP*.004,v+Vector3.UP*.004,.007,"795d5a")
			a=c
			b=e

func _shores() -> void:
	# Bent banks dip toward the blue paper. Keep the contact edge at x=±2.30
	# exactly, so the moving foam and the physics shoreline agree.
	for d: float in [-1.,1.]:
		var prev := Vector3(2.56*d,.01,-2.2)
		var toe := Vector3(2.3*d,-.017,-2.2)
		for i in 22:
			var p := Vector3(2.3*d,-.012,-2.2-10.4*(i+1)/22.)
			var q := p+Vector3(_rng.randf_range(.16,.39)*d,_rng.randf_range(.035,.096),0)
			var fold := Vector3(.17*d,-.016,0)
			_panel(toe,p,q,prev,"7caaa0" if i%2 else "789691")
			_panel(prev,q,Vector3(q.x+fold.x,-.004,q.z),Vector3(prev.x+fold.x,-.004,prev.z),"577b78")
			_panel(toe,p,p+Vector3.DOWN*.16,toe+Vector3.DOWN*.16,"ae9389")
			_rib(toe,p,.016,EDGE)
			if i%3==1:
				_rock(p+Vector3(-.019*d,-.046,.11),_rng.randf_range(.057,.187))
			if i%2==0:
				_sprig(q.lerp(prev,.45),_rng.randf_range(.09,.256),i%4==0)
			if i in [1,4,9,14,18]:
				_lotus(p+Vector3(-d*_rng.randf_range(.27,.56),-.026,.14),_rng.randf_range(.093,.204),i%2==0)
			if i in [3,7,11,15,19]:
				_bank_lamp(p+Vector3(.18*d,.035,.17),.21)
			prev=q
			toe=p
		for i in 16:
			var z := -1.81-i*.765
			var at := Vector3(d*_rng.randf_range(5.99,6.61),0,z)
			var scale_y := _rng.randf_range(.54,1.55) + (.56 if d<0. and i in [7,9,11] else 0.)
			_pine(at,scale_y,i%3)
			if i%4==0:
				_fan_tree(at+Vector3(.34*d,0,-.56),scale_y*.87)
			_sprig(at+Vector3(-.24*d,0,.12),.17,false)
		for i in 24:
			var x := d*_rng.randf_range(2.81,5.9)
			if absf(absf(x)-4.09)<.64:
				continue
			var at := Vector3(x,0,-_rng.randf_range(2.10,12.3))
			_sprig(at,_rng.randf_range(.039,.139),i%4==0)
	for j in 3:
		for i in 2:
			var y := [0.,.42,.92][j] as float
			var place := Vector3(-2.56-.017*i,y,-2.84-2.19*j+.36*i)
			_pine(place,.61+.29*j+.15*i,(i+j)%3)
	for i in 28:
		var x := _rng.randf_range(-6.56,6.55)
		var z := -_rng.randf_range(1.31,2.12)
		if absf(x)>3.87:
			_sprig(Vector3(x,0,z),_rng.randf_range(.05,.18),i%2==0)

func _pine(at: Vector3,h: float,variant: int) -> void:
	var dx := _rng.randf_range(-.14,.14)
	var tint: Array = [["648880","457373","8ea698"],["568185","3c666f","779b90"],["808696","575e78","aca4a5"]][variant]
	var spire := at+Vector3(dx,1.,.012)*h
	var phase := _rng.randf_range(.1,1.5)
	_rib(at,spire.lerp(at,.4),.053*h,"8b6a65")
	for tier in 3:
		var y := .16+.214*tier
		var width := (.326-.053*tier)*h
		var point := at.lerp(spire,.617+.1915*tier)
		var root := at.lerp(spire,y)
		var last := Vector3.ZERO
		for j in 11:
			var angle := phase+(j*.2+tier*.11)*PI
			var even := j%2==0
			var radius := width*(1. if even else .50)
			var tip := root+Vector3(radius*cos(angle),(.066 if even else -.023)*h,radius*sin(angle))
			if j>0:
				_tri(last,tip,point,tint[0] if even else tint[1])
				var rolled := root+Vector3.UP*(h*.12)
				_tri(last,tip,rolled,tint[2])
				if even:
					_panel(last,tip,tip.lerp(point,.028),last.lerp(point,.028),tint[2])
			last=tip

func _fan_tree(at: Vector3,h: float) -> void:
	var elbow := at+Vector3(-.1,.29,.03)*h
	var fork := at+Vector3(.046,.58,0)*h
	_rib(at,elbow,.066*h,"966f6d")
	_rib(elbow,fork,.056*h,"ae8b82")
	for i in 3:
		var anchor := fork+Vector3(.19*(i-1),.19 if i==1 else -.003,-.051*i)*h
		_rib(fork,anchor,.035*h,"bd9585")
		var prev := anchor
		for j in 9:
			var a := -.92+j*.23+(i-1)*.42
			var v := Vector3(sin(a)*.35,.35*cos(a),.061 if j%2==0 else -.064)
			var tip := anchor+v*h
			if j>0:
				_tri(anchor,prev,tip,["a57380","c6918b"][j%2] if i!=1 else ["b38390","dfa697"][j%2])
				_panel(prev,tip,tip.lerp(anchor,.028),prev.lerp(anchor,.028),"d4af9b")
			prev=tip

func _rock(at: Vector3,r: float) -> void:
	var peak := at+Vector3(.17,.81,0)*r
	var last := at+Vector3.RIGHT*r
	for i in range(1,7):
		var a := i*PI/3.
		var next := at+Vector3(cos(a),0.,sin(a)*.78)*r
		_tri(peak,last,next,["7d8391","afa7aa","a79aa2"][i%3])
		last = next

func _sprig(at: Vector3,h: float,bloom: bool) -> void:
	for i in 5:
		var theta := i*2.4
		var d := Vector3(cos(theta),0,sin(theta))
		var v := d.cross(Vector3.UP)
		var tip := at+(d*.73 + Vector3.UP*_rng.randf_range(.34,1.18))*h
		var middle := at.lerp(tip,.45) + Vector3.UP*.084*h
		for s: float in [-1.,1.]:
			var side := middle+(v*s*.15+Vector3.DOWN*.12)*h
			_tri(at,side,tip,"9caf89" if s<0 else "728f79")
		if bloom and i%2==0:
			_star(tip,.082*h,"f1bd73",BRASS)

func _lotus(at: Vector3,r: float,bloom: bool) -> void:
	var prev := at+Vector3.RIGHT*r
	for i in range(1,10):
		var a := i*TAU/10.
		var edge := at+Vector3(cos(a)*r,.011 if i%2==0 else .0,sin(a)*r)
		_tri(at,prev,edge,"779f88" if i%2==0 else "608576")
		prev=edge
	if bloom:
		for i in 6:
			var a := i*TAU/6.
			var v := Vector3(cos(a),0,sin(a))*r
			var side := v.cross(Vector3.UP)*.196
			var mid := at+v*.31+Vector3.UP*.14*r
			var tip := at+v*.49+Vector3.UP*.49*r
			_tri(at,mid-side,tip,"f6c89f")
			_tri(at,mid+side,tip,"d09692")
		_star(at+Vector3.UP*.31*r,.193*r,"f2c277",STARS)

func _bank_lamp(p: Vector3,s: float) -> void:
	_box(p+Vector3.UP*.29*s,Vector3(.24,.83,.24)*s,"805f59")
	_box(p+Vector3.UP*.86*s,Vector3(.48,.49,.48)*s,"ffc173",STARS)
	for i in 4:
		var ang := i*PI*.5
		var rib := Vector3(cos(ang)*.335,0,sin(ang)*.335)*s
		var next := Vector3(-rib.z,0,rib.x)
		_tri(p+rib*1.4+Vector3.UP*s*1.07,p+next*1.4+Vector3.UP*s*1.07,
			p+Vector3.UP*s*1.44,"ad6d62" if i%2 else "894e5c")
		_rib(p+rib+Vector3.UP*s*.66,p+rib+Vector3.UP*s*1.07,.052*s,"aa7759")

func _wharf() -> void:
	for i in 10:
		var z := -11.2775-.15*i
		_box(Vector3(0,-.011,z),Vector3(1.70,.062,.147),
			["b27455","c68b66","b87c5c"][i%3])
		for side: float in [-1.,1.]:
			_box(Vector3(.71*side,.022,z),Vector3(.028,.004,.028),GOLD,BRASS)
	for side: float in [-1.,1.]:
		for i in 3:
			var p := Vector3(.818*side,.023,-11.285-.66*i)
			_box(p+Vector3.UP*.018,Vector3(.092,.31,.092),"935b47")
			_box(p+Vector3.UP*.178,Vector3(.109,.028,.109),EDGE)
			if i==0:
				_bank_lamp(p+Vector3.UP*.19,.244)
			else:
				_box(p+Vector3(.0,.124,.327),Vector3(.052,.036,.661),"94644f")
	for i in 10:
		var w := 1.34+i*.021
		_box(Vector3(0,.006,-12.81-.19*i),Vector3(w,.014,.18),"c4a086")

func _skyline() -> void:
	# Three accordion screens with different folds create parallax in the
	# valley. The farthest one is intentionally quieter than the foreground.
	for layer in 3:
		for i in range(-8,9):
			var x := i*2.45+_rng.randf_range(-1.12,1.11)
			var height := _rng.randf_range(2.1,5.2) + absf(x)*.079
			if absf(x)<4.2:
				height *= .56
			var loc := Vector3(x,-.46,-20.1+layer*2.02+_rng.randf_range(-.65,.55))
			_peak(loc,(6.26-.8*layer)*.5,height*(1.-.223*layer),layer)
	for d: float in [-1.,1.]:
		for i in 9:
			var z := -3.7-i*1.93
			var x := d*_rng.randf_range(7.97,9.3)
			_peak(Vector3(x,-.57,z),1.58,_rng.randf_range(1.98,3.97),1)
		for i in 16:
			var p := Vector3(d*(1.20+i*.363),.012,_rng.randf_range(-14.74,-14.24))
			_pine(p,_rng.randf_range(.78,2.14),i%3)
		for i in 5:
			var x := (1.26+i*1.095)*d
			var z := -13.85+.19*(i%2)
			var h := _rng.randf_range(.78,1.33)
			_cottage(Vector3(x,.0,z),h,_rng.randf_range(-.29,.14)-d*.27,i)
			if i%2==0:
				_fan_tree(Vector3(x+.45*d,0,z+.35),h*.92)
		_cottage(Vector3(5.43,0,-11.85) if d>0. else Vector3(-5.1,0,-11.49),1.24,-d*.81,2)
		_cottage(Vector3(3.22*d,0,-11.81),.96,-d*.49,3)
		_pine(Vector3(1.36*d,0,-12.82),.64,0)
		_fan_tree(Vector3(2.55*d,0,-12.77),1.64)
		for i in 16:
			var z := -2.85-i*.54
			_pine(Vector3(d*_rng.randf_range(6.43,6.85),0,z),_rng.randf_range(.83,2.51),i%3)

func _peak(base: Vector3,w: float,h: float,level: int) -> void:
	var colors: Array = [["494865","383e5f","535474","6d6b87"],["5b607d","424f6b","545774","80859a"],["496471","445369","566b7b","8b8c99"]][level]
	var tip := base+Vector3(_rng.randf_range(-.35,.35)*w,h,0)
	var prev := base+Vector3(-w,0,.03)
	for i in 6:
		var f := (i+1)/6.
		var pleat := (1.-absf(2.*f-1.))*(.43 if i%2 else .15)
		var next := base+Vector3((f*2.-1.)*w,0,w*pleat)
		_tri(prev,next,tip,colors[i%3])
		if h>2.:
			var p := prev.lerp(tip,.79 if i%2 else .73)
			var q := next.lerp(tip,.73 if i%2 else .79)
			_tri(tip+Vector3.BACK*.009,p+Vector3.BACK*.009,q+Vector3.BACK*.009,colors[3])
		prev=next

func _cottage(p: Vector3,h: float,yaw: float,variant: int) -> void:
	# Lean the front wall, break the ridge and give the eave a folded-up
	# hem. Window casings and door follow the same wall basis.
	var basis := Basis(Vector3.UP,yaw)
	var u := basis.x*h
	var v := basis.y*h
	var w := basis.z*h
	var slope := .09 if variant%2 else -.081
	var wall := v + slope*u - .13*w
	var face := p+w*.27
	var foot_a := face-.32*u
	var foot_b := face+.32*u
	var top_a := foot_a+.71*wall
	var top_b := foot_b+.71*wall
	var peak := top_a+u*.36+v*.405
	var depth := -.54*w
	_panel(foot_a,foot_b,top_b,top_a,"d4bb99")
	_tri(top_a,top_b,peak,"c7ab96")
	_panel(foot_a+depth,foot_b+depth,top_b+depth,top_a+depth,"b59a92")
	for d: float in [-1.,1.]:
		var top := top_a if d<0 else top_b
		var foot := foot_a if d<0 else foot_b
		_panel(foot,foot+depth,top+depth,top,"a18483")
		_rib(foot,top,.027*h,"946b67")
		var over := w*.119
		var a := peak+over
		var b := peak+depth-.11*w+.064*d*u
		var c := top+over+d*.11*u-v*.079
		var e := top+depth-.139*w+d*.09*u-v*.063
		var f := c+.11*d*u+.064*v
		var g := e+.087*d*u+.038*v
		var ridge := a.lerp(c,.5)+v*.068-u*d*.036
		var ridge_back := b.lerp(e,.5)+v*.039
		_panel(a,b,ridge_back,ridge,"935c77" if d<0. else "745371")
		_panel(c,e,ridge_back,ridge,"a16c7b" if d<0. else "805971")
		_panel(c,e,g,f,"c68385")
		_rib(a,ridge,h*.023,"e3b695")
		_rib(ridge,c,h*.023,"e3b695")
		_rib(c,f,h*.024,"e3b695")
		_rib(f,g,h*.017,"d4a18a")
	# Split casements backed with warm vellum, with a narrow cut paper casing.
	for i in 3:
		var at := face + wall*(.76 if i==2 else .386) + (.156 if i==0 else (-.175 if i==1 else .026))*u + w*.011
		var dx := u*(.085 if i!=2 else .056)
		var dy := wall*(.116 if i!=2 else .062)
		_panel(at-dx-dy,at+dx-dy,at+dx+dy,at-dx+dy,"ffbc73",WINDOWS)
		for d: float in [-1.,0.,1.]:
			_rib(at+d*dx-dy,at+d*dx+dy,h*.014,"6c4950")
			_rib(at+d*dy-dx,at+d*dy+dx,h*.014,"775051")
		_rib(at-dy-dx*1.33,at-dy+dx*1.33,.029*h,EDGE)
	var door := face +w*.02
	_panel(door-.073*u,door+.073*u,door+.073*u+.229*wall,door-.073*u+.229*wall,"744757")
	_box(door+.105*wall+.04*u+.015*w,Vector3.ONE*.028*h,GOLD,BRASS)
	var chimney := p+.18*u+.91*v-.131*w
	_box(chimney,Vector3(.115,.36,.129)*h,"915967",PAPER,basis)
	_box(chimney+.188*v,Vector3(.141,.045,.154)*h,"d49381",PAPER,basis)

func _star(at: Vector3,s: float,hue: String,k: int) -> void:
	var prev := at+Vector3.RIGHT*s*.66
	var center := at+Vector3.BACK*s*.22
	for i in range(1,9):
		var a := i*PI*.25
		var q := at+Vector3(.66*cos(a),sin(a),0)*s*(1. if i%2==0 else .32)
		_tri(center,prev,q,hue,k)
		prev=q

func _constellations() -> void:
	# A crescent cut from two sheets and folded along the curved spine.
	var center := Vector3(-2.85,3.29,-17.2)
	var tilt := Basis(Vector3.BACK,-.45)
	var previous: Array[Vector3] = []
	for i in 29:
		var t := i/28.
		var a := lerpf(1.02,TAU-1.02,t)
		var b := lerpf(1.42,TAU-1.42,t)
		var outside := center+tilt*Vector3(.915*cos(a),.915*sin(a),0)
		var inside := center+tilt*Vector3(.362+.78*cos(b),.787*sin(b),0)
		var spine := outside.lerp(inside,.52)+Vector3.BACK*.132*sin(t*PI)
		if i>0:
			_panel(previous[0],previous[1],spine,outside,"ffdb95",STARS)
			_panel(previous[1],previous[2],inside,spine,"e6aa66",BRASS)
		previous=[outside,spine,inside]
	_star(center+Vector3(.52,.12,.17),.249,"ffcf82",STARS)
	_star(center+Vector3(.81,-.41,.15),.115,"ffd897",STARS)
	for i in 112:
		var p := Vector3(_rng.randf_range(-16.,16.),_rng.randf_range(1.93,8.9),_rng.randf_range(-20.,-15.7))
		if center.distance_to(p)<1.29:
			continue
		_star(p,_rng.randf_range(.029,.114),"ffdda6" if i%3 else "92bdcf",BRASS)
	for i in 22:
		var u := _rng.randf_range(-6.,6.)
		var v := _rng.randf_range(1.65,3.25)
		var at := Vector3(u,v,-14.52)
		if absf(u)>.63:
			_star(at,.039 if i%3 else .065,"fed18e",STARS)

func _gold_ring() -> void:
	# Alternating strips wind over / under one another like a folded paper
	# wreath. Leave open arcs at the sides and a hollow center for gliders.
	for i in 48:
		var a := i*TAU/48.
		var b := (i+1)*TAU/48.
		var radial := Vector3(cos(a),sin(a),0)
		var other := Vector3(cos(b),sin(b),0)
		var r := .732
		var p := radial*r
		var q := other*r
		var front := Vector3.BACK*(.052 if i%2==0 else -.049)
		_panel(p,q,other*(r+.047)-front,radial*(r+.047)+front,
			"ffdb83" if i%2 else "bd7142",THERMAL)
		_rib(p,q,.012,"ffebaa",THERMAL)
		if i%4!=3:
			_rib(.826*radial,.826*other,.009,"efba58",THERMAL)
		if i%6==0:
			_star(radial*.837+Vector3.BACK*.044,.083,"ffdf88",THERMAL)
		if i%3==0:
			_tri(.81*radial,.84*other,.887*radial+Vector3.BACK*.047,"e5ab54",THERMAL)

func _motes() -> void:
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("ffd689")
	paper.emission_enabled = true
	paper.emission = Color("ffb853")
	paper.emission_energy_multiplier = 2.25
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	var chip := QuadMesh.new()
	chip.size = Vector2(.022,.041)
	chip.material = paper
	_fireflies.transform_format = MultiMesh.TRANSFORM_3D
	_fireflies.mesh = chip
	_fireflies.instance_count = 132
	var swarm := MultiMeshInstance3D.new()
	swarm.multimesh = _fireflies
	swarm.name = "PaperEmbers"
	swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(swarm)
	for i in _fireflies.instance_count:
		var f := _rng.randf()
		if i<46:
			_hover.append(Vector4(f*TAU,_rng.randf_range(.19,.84),_rng.randf(),_rng.randf_range(.5,1.4)))
		else:
			_hover.append(Vector4(_rng.randf_range(-6.,6.),_rng.randf_range(-13.27,-2.42),f,_rng.randf_range(.54,1.68)))

func _firefly_dance() -> void:
	for i in _hover.size():
		var mote := _hover[i]
		var phase := fposmod(mote.z+_clock*.32*mote.w,1.)
		var turn := mote.x+phase*3.8
		var p := GUST + Vector3(mote.y*cos(turn),-.81+phase*1.86,mote.y*sin(turn))
		var s := .68
		if i>=46:
			p = Vector3(mote.x+.16*cos(turn),.18+phase*.81,mote.y+.18*sin(turn))
			s=.42
		var rotation := Basis(Vector3.UP,turn)*Basis(Vector3.BACK,phase*TAU)
		var size := maxf(.001,sin(phase*PI)*s*mote.w)
		_fireflies.set_instance_transform(i,Transform3D(rotation.scaled(Vector3.ONE*size),p))

