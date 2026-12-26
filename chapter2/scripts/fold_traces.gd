extends Node3D
## Render the same curves used by the controller and projectile. Guides are visual only.
const C=preload("res://scripts/paper_craft.gd")
const L=preload("res://scripts/landmarks.gd")
const Ch=preload("res://scripts/chapter.gd")
const Hero=preload("res://scripts/chloe.gd")
const FX=preload("res://scripts/ch2_vfx_and_props.gd")
var game: Ch
var aim_direction:=Vector3.FORWARD
var green:=C.mat(Color("#a7ec7c"),1.15)
var thread: Node3D
var landing: MeshInstance3D
var diamonds: Array[MeshInstance3D]=[]
var segments: Array[MeshInstance3D]=[]
var arrow: Node3D

func build(g: Ch):
	name="FoldTraces"
	game=g
	thread=C.group(self,"FoldPreview")
	for i in 40:
		var m:=C.beam(thread,"Segment",Vector3.UP,Vector3.DOWN,.018,green,6)
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		segments.append(m)
	landing=C.ring(thread,"Landing",Vector3.ZERO,.228,.015,green)
	thread.hide()
	arrow=C.group(self,"Follow")
	var a:=C.mat(Color("#ffc862"),1.12)
	for i in 11:
		var m:=C.box(arrow,"Trail",Vector3.ZERO,Vector3(.085,.016,.085),a)
		m.rotation.y=PI/4
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		diamonds.append(m)
	arrow.hide()

func _line(i: int,a: Vector3,b: Vector3,color: Material,thickness:=1.0):
	var m:=segments[i]
	var dir:=a.direction_to(b)
	if dir.is_zero_approx():
		m.hide()
		return
	var z:=(Vector3.RIGHT if absf(dir.x)<.86 else Vector3.FORWARD).cross(dir).normalized()
	m.transform=Transform3D(Basis(dir.cross(z)*thickness,dir*a.distance_to(b)*.5,z*thickness),(a+b)*.5)
	m.material_override=color
	m.show()

func free_jump(dir: Vector3):
	var flat:=Vector3(dir.x,0,dir.z).normalized()
	var origin:=game.player.global_position+Vector3.UP*.053
	var delta:=flat*Hero.FROG_SPEED+Vector3.UP*Hero.FROG_VY
	var cur:=origin
	var next:=origin
	thread.show()
	for i in segments.size():segments[i].hide()
	for i in 40:
		var t:=(i+1)/30.
		next=origin+delta*t-Vector3.UP*(Hero.GRAVITY*.5*t*(t+1./60.))
		var h:=C.cast(cur,next,get_world_3d(),1)
		if not h.is_empty():
			next=h.position
			_line(i,cur,next,green)
			break
		_line(i,cur,cur.lerp(next,.57),green)
		cur=next
	landing.show()
	landing.position=next+Vector3.UP*.014
	landing.material_override=green

func update(camera,show_ui: bool,guided: bool,nav: Vector3):
	if not show_ui:
		arrow.hide()
		thread.hide()
		return
	var pos:=game.player.global_position
	thread.hide()
	if camera.aim and game.selected==2 and game.available(2):
		free_jump(aim_direction)
	if thread.visible:landing.scale=Vector3.ONE*(1.+.085*sin(game.elapsed*4.))
	arrow.visible=guided and not game.complete and camera.cue_length<=0. and game.player.action=="" and not camera.aim
	if arrow.visible:
		var dv:=nav-pos
		var flat:=Vector3(dv.x,0,dv.z)
		var distance:=flat.length()
		for i in diamonds.size():
			var u:=.64+.42*i+fmod(game.elapsed*.73,.42)
			var m:=diamonds[i]
			m.visible=distance>=u
			if not m.visible:continue
			var pt:=pos+dv*u/distance
			var hit:=C.cast(pt+Vector3.UP*.52,pt-Vector3.UP*.75,get_world_3d(),1)
			if not hit.is_empty():
				m.position=hit.position+Vector3.UP*.048
				m.scale=Vector3.ONE*(1.0-.054*i)
			else:m.hide()
