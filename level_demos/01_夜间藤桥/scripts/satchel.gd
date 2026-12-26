extends "res://scripts/cotton.gd"
# Attribute stocks never double as pockets for folded models.
const IDS=[1,2,3,0]
const NAMES={0:"手账",1:"火纸",2:"木纸",3:"暗纸"}
func _ready():
	super._ready()
	size=Vector2(1536,864)
func slot(i):
	var selected=host.active_slot()==IDS[i] and IDS[i]!=0
	var center=Vector2(66.+float(i)*80.,798.-(6. if selected else 0.))
	var w=87. if selected else 81.
	return Rect2(center-Vector2.ONE*w*.5,Vector2.ONE*w)
func hit(p):
	for i in IDS.size():
		if slot(i).has_point(p):
			if IDS[i]==0:host.press(KEY_TAB)
			else:host.select_slot(IDS[i])
			return true
	return false
func _draw():
	if not is_instance_valid(host) or host.won or host.shade.visible or host.folding:return
	for i in IDS.size():
		var n=IDS[i]
		var r=slot(i)
		var item=host.slot_item(n)
		var in_hand=n>0 and host.active_slot()==n
		var tag=CARDS[{0:3,1:0,2:1,3:3}[n]]
		var tone={0:INK,1:RUST,2:TEAL,3:SOUND_INK}[n]
		if in_hand:_box(r.grow(-4.),Color("#fff1c754"),12,Color("#ffdd9a"),5,2)
		var tint=Color("#ddd4ff") if n==3 else Color.WHITE
		var empty=item==0 and n!=0
		if empty:
			_box(r.grow(-10.),Color("#f4ecdbdb"),6,Color("#f8eadb52"),4)
			tint.a=.5
		draw_texture_rect(EMPTY if empty else tag,r,false,tint)
		var center=r.get_center()
		if n==0:paper_icon("book",center,20.)
		elif empty:_ink(Rect2(center-Vector2(21,11),Vector2(42,21)),"空",13,Color(tone,.59),serif)
		else:draw_tool(item,center,21.)
		_ink(Rect2(center-Vector2(30,31),Vector2(29,17)),"Tab" if n==0 else str(n),12,tone,keys,HORIZONTAL_ALIGNMENT_LEFT)
		var label=NAMES[n]
		if item==1:label="亮灯" if host.lit_open else "合罩"
		if item==2:label="孔明灯"
		_ink(Rect2(center+Vector2(-32,11),Vector2(64,21)),label,12,tone,serif)
	if host.carried in host.MODELS:
		var pos=Vector2(36,706)
		var note=host.selected_items[host.carried]
		if host.wet:note="展开的荷叶"
		_box(Rect2(pos,Vector2(192,44)),Color("#272638ed"),12,Color("#f5dfb887"),3)
		draw_tool(host.carried,pos+Vector2(25,22),17.)
		_ink(Rect2(pos+Vector2(47,0),Vector2(140,44)),"手持  ·  "+note,16,Color("#fff2d2"),serif,HORIZONTAL_ALIGNMENT_LEFT)
	var options=host.prompt_parts()
	# Promote just one action into the scene, leaving other keys in the HUD.
	var callout=first_action(options)
	if callout.size() and draw_callout(callout):options.erase(callout[0])
	if options.is_empty():return
	var widths=[]
	var width=14.
	for entry in options:
		var w=face.get_string_size(entry[1],HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+maxf(32.,keys.get_string_size(entry[0],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+16.)+28.
		width+=w
		widths.append(w)
	var x=roundf(768.-width*.5)
	var y=741.
	_box(Rect2(x,y,width,52),CARD,26,LINE,8)
	x+=14
	for i in options.size():
		var entry=options[i]
		var key_w=maxf(32.,keys.get_string_size(entry[0],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+16.)
		if i>0:_line(Vector2(x-9,y+13),Vector2(x-9,y+39),LINE,1.)
		var keyrect=Rect2(x,y+10.,key_w,32.)
		_box(keyrect,ACCENT_BG if i==0 else CARD_SOFT,10,ACCENT if i==0 else LINE)
		_ink(keyrect,entry[0],15,ACCENT if i==0 else MUTED,keys)
		_ink(Rect2(x+key_w+10,y,widths[i]-key_w-15.,52),entry[1],17,INK if i==0 else MUTED,serif if i==0 else face,HORIZONTAL_ALIGNMENT_LEFT)
		x+=widths[i]

# Use the same target and actual key as the current input dispatch. A failed attempt
# or leaving interaction range never dismisses a first-use cue permanently.
func first_action(options):
	if options.is_empty():return []
	var act=host.world_action()
	if act.size() and act[0] in ["pluck","ink"] and not host.learned.has(act[0]):
		for entry in options:
			if entry[0]=="E" and entry[1]==act[1]:
				var pt=host.harvest_point(act[0])
				if pt!=null:return [entry,pt]
	for entry in options:
		if entry[0]!="G":continue
		var offer=host.ground_offer()
		if offer.is_empty():continue
		if offer[0]=="drop":
			if host.learned.has("drop") or host.floor_item(0,.51) or (host.lamp_reachable() and host.placed.position.distance_to(host.hero.position)<.5):return []
			var target=host.hero.watch if host.carried==1 else host.prop
			return [entry,target.global_position]
		if not host.learned.has("pickup"):
			return [entry,offer[2].global_position+Vector3.UP*(.44 if offer[0]=="lamp" else .16)]
	return []

func chalk_line(curve):
	draw_polyline(curve,Color("#20193394"),5.1,true)
	draw_polyline(curve,Color("#fffdf3"),2.35,true)
func chalk_text(at,word,font,px):
	var len_x=font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var origin=(at+Vector2(-len_x*.5,(font.get_ascent(px)-font.get_descent(px))*.5)).round()
	draw_string_outline(font,origin,word,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color("#211a329c"))
	draw_string(font,origin,word,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("#fffef7"))
func draw_callout(data):
	var camera=host.camera
	if camera.is_position_behind(data[1]):return false
	var anchor=get_global_transform_with_canvas().affine_inverse()*camera.unproject_position(data[1])
	if not Rect2(14,24,1508,750).has_point(anchor):return false
	# Leave the actor's face clear. The arrow ends on the projected item, even in orbit.
	var actor=camera.unproject_position(host.hero.global_position+Vector3.UP*1.1)
	var side=1. if anchor.x>=actor.x-5. else -1.
	if anchor.x<220.:side=1.
	if anchor.x>1316.:side=-1.
	var direction=-1. if anchor.y>226. else 1.
	var center=anchor+Vector2(137.*side,direction*(106.+2.3*sin(host.clock*2.75)))
	var start=center-Vector2(side*33.,0.)
	var tip=anchor+Vector2(side*6.,direction*13.)
	var line=PackedVector2Array()
	for j in 23:
		line.append(start.bezier_interpolate(start-Vector2(60.*side,-6.*direction),tip+Vector2(side*4.,direction*61.),tip,float(j)/22.))
	chalk_line(line)
	var back=(line[-3]-tip).normalized()*12.
	chalk_line(PackedVector2Array([tip+back.rotated(.56),tip,tip+back.rotated(-.56)]))
	# A slightly uneven open ring, as if drawn with a white pencil.
	var ring=PackedVector2Array()
	for j in 47:
		var t=-1.14+j*.142
		ring.append(center+Vector2(20.6*cos(t),19.9*sin(t))*(1.+.023*sin(t*3.7)+.014*sin(t*6.)))
	draw_circle(center,20.2,Color("#211c367f"),true,-1.,true)
	chalk_line(ring)
	chalk_text(center,data[0][0],keys,24)
	chalk_text(center+Vector2(0,-41.),data[0][1],serif,21)
	return true
