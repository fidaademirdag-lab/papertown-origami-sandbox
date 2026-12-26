extends "res://scripts/cotton.gd"
# Overlay only. The room camera and its transform stay exactly as they were.
const CENTER=Vector2(768,392)
const HALF=198.
const NAMES=["","手提灯笼","孔明灯","绿纸蛙","荷叶","黑纸蛙","乌篷纸船"]
const SOURCE=["","暖焰原纸","暖焰原纸","青溪阔叶纸","青溪阔叶纸","暗纸","青溪阔叶纸"]
const TONES=["","#ffdfac","#ffdfac","#bcdab2","#bcdab2","#777292","#bcdab2"]
const MARKS=["","#a65229","#a65229","#235342","#235342","#f3e2bf","#235342"]
var picks=[]
var choice=0
var committing=false
var age=0.
var veil
var page
var anchor_camera:Transform3D
var active_desk=-1
func _ready():
	super._ready()
	process_mode=Node.PROCESS_MODE_ALWAYS
	size=Vector2(1536,864)
	z_index=5
	veil=ColorRect.new()
	add_child(veil)
	veil.size=size
	veil.z_index=-3
	veil.material=ShaderMaterial.new()
	veil.material.shader=preload("res://shaders/veil.gdshader")
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	page=ColorRect.new()
	add_child(page)
	page.z_index=-1
	page.size=Vector2.ONE*HALF*2
	page.position=CENTER-page.size*.5
	page.pivot_offset=page.size*.5
	page.material=ShaderMaterial.new()
	page.material.shader=preload("res://shaders/sheet.gdshader")
	page.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()
func open_at(idx,available):
	active_desk=idx
	picks=available
	choice=0
	committing=false
	age=0.
	anchor_camera=host.camera.global_transform
	refresh()
	show()
	update_overlay()
func refresh():
	page.material.set_shader_parameter("ground",Color(TONES[picks[choice]]))
	queue_redraw()
func choose(k):
	if committing or k==choice:return
	choice=posmod(k,picks.size())
	refresh()
	host.sound("sfx_paper_touch",-16.)
func button_box(i):
	var step=142.
	var x=768.+(i-(picks.size()-1)*.5)*step
	return Rect2(x-65,624.,130.,57.)
func commit():
	if committing:return
	committing=true
	age=0.
	host.sound("sfx_paper_crease_iron",-19.)
	queue_redraw()
func input_key(k):
	if committing:return
	match k:
		KEY_ESCAPE:host.close_table(0)
		KEY_A,KEY_LEFT:choose(choice-1)
		KEY_D,KEY_RIGHT:choose(choice+1)
		KEY_E,KEY_SPACE,KEY_ENTER:commit()
func pointer(event):
	if committing:return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:choose(choice-1)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:choose(choice+1)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if picks.size()>1 and Rect2(button_box(0).position.x-61,622,59,62).has_point(event.position):
				choose(choice-1)
				return
			if picks.size()>1 and Rect2(button_box(picks.size()-1).end.x,622,59,62).has_point(event.position):
				choose(choice+1)
				return
			for i in picks.size():
				if button_box(i).has_point(event.position):
					choose(i)
					return
			if Rect2(623,713,290,66).has_point(event.position) or Rect2(CENTER-Vector2.ONE*HALF,Vector2.ONE*HALF*2).has_point(event.position):commit()
			elif Rect2(677,786,182,54).has_point(event.position):host.close_table(0)
func _process(dt):
	if not visible:return
	age+=dt
	if committing and age>=.56:
		host.close_table(picks[choice])
		return
	update_overlay()
func update_overlay():
	var strength=1.-smoothstep(.41,.56,age) if committing else smoothstep(0.,.18,age)
	veil.material.set_shader_parameter("amount",strength)
	var shrink=smoothstep(0.,.34,age) if committing else 0.
	page.scale=Vector2(1.-shrink*.99,1.-shrink*.965)
	page.visible=shrink<.988
	queue_redraw()
func score(a,b,raised=true):
	var color=Color(MARKS[picks[choice]])
	var p=a*HALF
	var q=b*HALF
	var d=p.direction_to(q)
	var side=Vector2(-d.y,d.x)
	draw_line(p+side*1.1,q+side*1.1,Color(Color.WHITE,.71),2.3,true)
	draw_line(p-side*.55,q-side*.55,Color(color,.17),2.,true)
	if raised:
		draw_dashed_line(p,q,Color(color,.89),1.42,6.25,true,true)
	else:
		var l=p.distance_to(q)
		var start=0.
		while start<l:
			draw_line(p+d*start,p+d*minf(start+11.,l),Color(color,.87),1.32,true)
			if start+15.<l:draw_circle(p+d*(start+14.),1.,Color(color,.8),true,-1.,true)
			start+=18.
func segment(x1,y1,x2,y2,up=true):
	score(Vector2(x1,y1),Vector2(x2,y2),up)
func ridges(n):
	if n==1 or n==2:
		var x=.63 if n==1 else .72
		var y=.70 if n==1 else .61
		for j in [-1.,1.]:
			segment(-1.,j*y,1.,j*y)
			segment(x*j,-1.,x*j,1.)
			segment(x*j,-y,j,-1.,false)
			segment(x*j,y,j,1.,false)
			segment(j*.32,-y,j*.32,y,false)
			if n==2:
				segment(j,-y,0.,-1.,false)
				segment(0.,1.,j,y,false)
				segment(j*x,-y,j,y)
			else:
				segment(j*x,-y,0.,-1.,false)
				segment(0.,1.,j*x,y,false)
		segment(0.,-y,0.,y)
	if n==3 or n==5:
		segment(0.,-1.,0.,1.,false)
		segment(-1.,-.21,1.,-.21,false)
		segment(-1.,-1.,1.,.58)
		segment(1.,-1.,-1.,.58)
		segment(-1.,.58,1.,.58,false)
		segment(-1.,.79,1.,.79)
		for j in [-1.,1.]:
			segment(j,-.21,j*.48,.58)
			segment(j*.48,.58,j,1.,false)
			segment(0.,.21,j*.48,.58,false)
			if n==5:segment(j*.13,.58,j*.61,1.)
	if n==4:
		for j in 16:
			var a=TAU*j/16.
			var d=Vector2(cos(a),sin(a))
			var b=TAU*(j+1)/16.
			var v=Vector2(cos(b),sin(b))
			var u=d/maxf(absf(d.x),absf(d.y))
			var f=v/maxf(absf(v.x),absf(v.y))
			if j%2==0:draw_colored_polygon(PackedVector2Array([Vector2.ZERO,u*HALF,f*HALF]),Color("#fff9d326"))
			score(Vector2.ZERO,u,j%2==0)
			score(d*(.64 if j%2==0 else .56),v*(.56 if j%2==0 else .64),j%2==1)
	if n==6:
		segment(-1.,0.,1.,0.,false)
		for j in [-1.,1.]:
			segment(-1.,.5*j,1.,.5*j)
			segment(.56*j,-1.,.56*j,1.,false)
			segment(0.,-1.,j,0.)
			segment(0.,1.,j,0.)
			segment(j*.56,0.,j,.5,false)
			segment(j*.56,0.,j,-.5,false)
			segment(j*.56,-1.,j,-.5)
			segment(j*.56,1.,j,.5)
func _draw():
	if not visible or picks.is_empty():return
	var n=picks[choice]
	var tint=Color(MARKS[n])
	var shrink=smoothstep(0.,.34,age) if committing else 0.
	_ink(Rect2(428,46,680,38),SOURCE[n]+host.sheet_note(),19,Color("#f4e9d5"),serif)
	_ink(Rect2(428,82,680,62),NAMES[n],36,CARD_SOLID,serif)
	if shrink<.988:
		draw_set_transform(CENTER,0,page.scale)
		for j in [-1.,1.]:
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(HALF*j,-HALF),Vector2(HALF*j,HALF)]),Color("#fffdea13") if j<0 else Color("#2a1e2a09"))
		draw_rect(Rect2(Vector2.ONE*(-HALF+.25),Vector2.ONE*(HALF*2.-.5)),Color("#fff8dba0"),false,1.2,true)
		ridges(n)
		draw_set_transform(Vector2.ZERO)
	if committing:
		var r=smoothstep(.14,.36,age)
		if r>.003:
			_box(Rect2(CENTER-Vector2.ONE*62.*r,Vector2.ONE*124.*r),CARD,16,LINE,9)
			draw_tool(n,CENTER,49.*r)
		return
	for i in picks.size():
		var rect=button_box(i)
		var selected=i==choice
		var ink_color=Color(MARKS[picks[i]]) if picks[i]!=5 else SOUND_INK
		_box(rect,Color("#fffaf0") if selected else Color("#f8f3e7d9"),12,ink_color if selected else LINE,6,2 if selected else 1)
		draw_tool(picks[i],rect.position+Vector2(26,28),19.)
		_ink(Rect2(rect.position+Vector2(48,0),Vector2(78,57)),host.selected_items[picks[i]],17,ink_color if selected else MUTED,serif)
		if selected:draw_circle(Vector2(rect.get_center().x,rect.end.y+8),3.6,Color("#ffe2ae"),true,-1.,true)
	if picks.size()>1:
		_ink(Rect2(320,627,896,50),"",15,CARD)
		var l=button_box(0).position.x
		var h=button_box(picks.size()-1).end.x
		_ink(Rect2(l-58,626,48,50),"‹",35,CARD_SOLID,keys)
		_ink(Rect2(h+10,626,48,50),"›",35,CARD_SOLID,keys)
	_box(Rect2(650,717,236,56),CARD,28,LINE,7)
	_box(Rect2(673,728,34,34),ACCENT_BG,10,ACCENT)
	_ink(Rect2(673,728,34,34),"E",17,ACCENT,keys)
	_ink(Rect2(710,717,152,56),"一键折好",21,INK,serif)
	_ink(Rect2(432,789,672,36),("←  →  选折法         " if picks.size()>1 else "")+"Esc  取消",16,CARD_SOLID,face)
