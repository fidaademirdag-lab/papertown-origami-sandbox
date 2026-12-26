extends Node3D
const Craft = preload("res://scripts/paper_craft.gd")
const L = preload("res://scripts/landmarks.gd")
const Cottage = preload("res://scripts/cottage.gd")
var cottage:=Cottage.new()
const TOWN = preload("res://assets/TownV4C.glb")
const DYNAMIC := ["C02_03_","C02_03a_","C02_03b_","C02_05_","C02_05a_","C02_04_","C02_04a_","C02_06_","V01_Vine_Preview","Canal_断桥黑藤","Canal_黑藤叶","Canal_近岸可采","B_School_学堂大楼_墙体","School_中央山花墙","School_山花墙落脚"]
const STEPS := ["T07_","T08_","T09_","T10_","T10b_","BackPath_后山石阶","VIS_Steps_","V4_Street_浅色踏步前缘"]
const PAPER_THIN := ["Footprint_","Water_","V4_Piazza_","V4_Street_主街","Fountain_V4_","Boat_","StoneEntry_引导石板","C02_06_","C02_01_","C03_03b","C02_03a_","C02_03b_","C02_04a","T16c_","CanalBridge_近断板","V4_School_东门槛","School_门廊踏步"]
const SWING := ["B_School_学堂大楼_木门","School_东后木门","C01_04_Front_Oak_Door_Inward"]
const MACHINE := ["Waterwheel_木水轮","Waterwheel_轴箍","Waterwheel_主轴"]
const FACADE := ["T01_","T02_","T03_","T04_","T05_","T05a_","T15_","T16_","T19_","C01_0","C01_13","C03_01","C04_","H_","School_","FrontGateArch_","BackGate_","B_","Wall_","Terrain_","Terrace_","Deck_","StoneEntry_","T24_","T23_"]
var town: Node3D
var meshes := {}
var materials := {}
var colliders := {}
var lamps: Array[OmniLight3D] = []
var windows: Array[StandardMaterial3D] = []
var bell: MeshInstance3D
var clapper: MeshInstance3D
var rope: MeshInstance3D
var wheel: Node3D
var natural: MeshInstance3D
var door := {}
var stairs := 0
var ramps := 0
var lights_scale := -1.0
var flight1_blocker: StaticBody3D
# The entire stair pivots about the steel pin in the north gallery.
const PIN := Vector3(15.80,10.6,-39.0)
var home_stairs: Node3D
var stair_floor: StaticBody3D
var stair_folded_angle := -atan2(2.95,3.18)
var stairs_down := false
var stair_grip: Node3D
var door_bolt: Node3D
var threshold_pieces: Array[CollisionShape3D]=[]
var gate_ranges: Array[Vector2]=[]

var sheets: Array[Node3D] = []
var age := 0.0

func build():
	name = "TownShell"
	town = TOWN.instantiate()
	town.name = "TownV4C"
	home_stairs=Craft.group(self,"AtticStair",PIN)
	add_child(town)
	wheel = Craft.group(self,"WaterwheelAxle",Vector3(13.645,15.25,-88.665))
	for mi: MeshInstance3D in town.find_children("*","MeshInstance3D",true,false):
		_process_mesh(mi)
	_flights()
	stair_floor=Craft.ramp(home_stairs,"HomeTreads",Vector3(0,-2.95,3.18),Vector3.ZERO,1.57)
	stair_grip=Craft.group(self,"StairLatch",L.HINGE)
	Craft.ring(stair_grip,"Brass",Vector3(-.06,.06,.17),.114,.019,Craft.mat(Color("#ffcf68"),.85)).rotation.x=PI*.5
	door_bolt=Craft.group(self,"Latch",Vector3(10.69,8.83,-34.66))
	Craft.box(door_bolt,"Oak",Vector3.ZERO,Vector3(.65,.10,.09),Craft.cardstock(Color("#68442e")))
	Craft.ring(door_bolt,"Grip",Vector3(-.19,-.06,-.06),.10,.014,Craft.mat(Color("#ffbe56"),.32)).rotation.x=PI*.5
	set_stairs(false,true)
	_gate()
	add_child(cottage)
	cottage.furnish()
	_trim_lights()
	print("TOWN_V4C meshes=", meshes.size(), " town ramps=",ramps," + 5 flights | step occluders=",stairs," | bell pivot=",bell.global_position)

func first(prefix: String) -> MeshInstance3D:
	for n: String in meshes:
		if n.begins_with(prefix):
			return meshes[n]
	return null

func _any(n: String, prefixes: Array) -> bool:
	for prefix: String in prefixes:
		if n.begins_with(prefix):
			return true
	return false

func _process_mesh(mi: MeshInstance3D):
	var n := String(mi.name)
	meshes[n] = mi
	if _any(n,DYNAMIC):
		mi.visible = false
		return
	if n.begins_with("COL_Ramp_"):
		mi.visible = false
		_trimesh(mi,1)
		ramps+=1
		return
	_finish(mi,n)
	if n.begins_with("HomeFlight_"):
		mi.reparent(home_stairs,true)
		_trimesh(mi,2).reparent(home_stairs,true)
		return
	if n.begins_with("T17_"):
		bell=mi
		return
	if n.begins_with("T18_"):
		clapper=mi
		return
	if n.begins_with("T16c_"):
		rope=mi
		return
	if n=="Canal_天然示范叶":
		natural=mi
		return
	if _any(n,MACHINE):
		mi.reparent(wheel,true)
		return
	if _any(n,SWING):
		if n.begins_with("B_School"):
			_hinge("front",mi,Vector3(-9.02,11.23,-57.30),0.,deg_to_rad(97.0),Vector3(.81,1.15,0),Vector3(1.62,2.3,.12))
		elif n.begins_with("School"):
			_hinge("rear",mi,Vector3(2.24,11.24,-65.74),0.,deg_to_rad(102.0),Vector3(0,1.15,.85),Vector3(.16,2.3,1.7))
		else:
			# The approved cottage door is already swung in. Reconstruct its closed pose about its actual hinge.
			_hinge("home",mi,Vector3(9.52,7.65,-34.51),deg_to_rad(-79.0),0.,Vector3(.11,1.10,-.58),Vector3(.16,2.2,1.18))
		return
	if _any(n,STEPS):
		_trimesh(mi,2)
		stairs+=1
		return
	if n.begins_with("Courtyard_纸床单"):
		var anchor := Craft.group(self,"LinenPivot",(mi.global_transform*mi.get_aabb()).get_center()+Vector3.UP*.52)
		mi.reparent(anchor,true)
		sheets.append(anchor)
		return
	if _any(n,PAPER_THIN) or "水面" in n or "_窗_" in n or "灯芯" in n or "喷头" in n:
		return
	if "灌木" in n or "绿丛" in n or "冠" in n or "纸叶丛" in n or "花丛" in n:
		_trimesh(mi,2)
		return
	# The 2F landing is too narrow for collidable ornamental knots on its sill.
	var bits := 19 if _any(n,FACADE) else 3
	if n.begins_with("T06b") or n.begins_with("C01_02") or n.begins_with("C01_10") or n.begins_with("T23_"):
		bits = 2
	if n.begins_with("Canal_") and not ("石墩" in n or "石桌" in n):
		bits = 2
	_trimesh(mi,bits)

func _trimesh(mi: MeshInstance3D, bits: int) -> StaticBody3D:
	# Bake the GLB's nonuniform scale into triangle vertices. Jolt bodies retain a rigid basis.
	var tri := ConcavePolygonShape3D.new()
	var xf := mi.global_transform
	var verts := Transform3D(xf.basis,Vector3.ZERO)*mi.mesh.get_faces()
	tri.set_faces(verts)
	tri.backface_collision=true
	var b := Craft.solid(self,"Col_"+String(mi.name),xf.origin,tri,bits)
	colliders[String(mi.name)] = b
	b.set_meta("part",mi)
	return b

func _finish(mi: MeshInstance3D, n: String):
	var bulb := "灯芯" in n or n.begins_with("Lamp_灯")
	var pane := "_窗_" in n or n.ends_with("南窗") or bulb
	var precious := _any(n,["T17_","T18_","T26_","T20_","Gate_TreeBell"])
	for i in mi.mesh.get_surface_count():
		var source := mi.get_active_material(i) as StandardMaterial3D
		if source and n.begins_with("T21_") and source.resource_name=="Folded vermilion":
			# The collectible is now a 3D study on the lectern. Leave a clear desk afterwards.
			mi.set_surface_override_material(i,Craft.mat(Color.TRANSPARENT))
			continue
		if _any(n,["HomeFlight_","C03_01_","C03_02_","C03_04","C03_05_","C03_06_","C03_07_","C03_08_","C02_02_","C01_04_"]):
			mi.set_surface_override_material(i,cottage.ivory if i%2 else cottage.fold)
			continue
		if not source or source.albedo_texture or source.metallic>0.09 or precious:
			continue
		var tag := "core" if bulb else ("pane" if pane else "paper")
		var key := tag+str(source.get_instance_id())
		if not materials.has(key):
			if pane:
				var lit := source.duplicate() as StandardMaterial3D
				lit.emission_enabled=true
				lit.emission=Color("#ffb358") if bulb else Color("#f7ae60")
				lit.set_meta("night",3.8 if bulb else 0.95)
				windows.append(lit)
				materials[key]=lit
			elif "水面" in n or n.begins_with("Water_") or "水帘" in n:
				var water := Craft.mat(Color("#5d9faa"))
				water.roughness=0.35
				materials[key]=water
			else:
				materials[key]=Craft.cardstock(source.albedo_color)
		mi.set_surface_override_material(i,materials[key])
	if bulb:
		var c := (mi.global_transform*mi.get_aabb()).get_center()
		_night_lamp(c,1.45,6.8)

func _night_lamp(at: Vector3, energy: float, radius: float, tint:=Color("#ffba66")) -> OmniLight3D:
	var l := Craft.lamp(self,"Lamp",at,tint,energy,radius)
	l.set_meta("night",energy)
	lamps.append(l)
	return l

var flame_parts: Array[MeshInstance3D]=[]
var hearth_light: OmniLight3D
func _hearth():
	var firebox:=Craft.group(self,"LivePaperFire",Cottage.MANTEL+Vector3(.066,.218,0))
	firebox.rotation.y=PI*.5
	firebox.scale=Vector3.ONE*.88
	for i in 7:
		var mi:=MeshInstance3D.new()
		mi.mesh=preload("res://assets/Flame.res")
		mi.name="Tongue"
		firebox.add_child(mi)
		mi.position=Vector3((i-3)*.11,0,.062*cos(i*5.))
		mi.rotation.y=i*.4
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame_parts.append(mi)
	hearth_light=Craft.lamp(self,"Hearth",Cottage.MANTEL+Vector3(.516,.81,0),Color("#ffae58"),1.84,5.35)
	hearth_light.omni_attenuation=.84
	hearth_light.shadow_enabled=true
	hearth_light.light_size=.027
	hearth_light.shadow_blur=1.24
	if DisplayServer.get_name()!="headless":
		var bed:=AudioStreamPlayer3D.new()
		bed.stream=preload("res://assets/audio/amb_hearth_fire.ogg")
		bed.max_distance=6.
		bed.unit_size=1.9
		bed.volume_db=-12.
		firebox.add_child(bed)
		bed.finished.connect(bed.play)
		bed.play()
func _trim_lights():
	_night_lamp(Vector3(1.15,22.2,-37.4),3.5,8.5,Color("#ffbe58"))
	_night_lamp(Vector3(.52,6.6,-7.21),1.55,7.8,Color("#9bdeff"))
	_night_lamp(Vector3(-14.3,6.4,-1.05),1.1,6.0)
	_night_lamp(Vector3(-12.3,8.94,-25.7),1.0,6.4)
	_night_lamp(Vector3(12.4,8.77,-24.93),1.0,6.4)
	_night_lamp(Vector3(.6,9.88,-34.03),1.7,7.5)
	_night_lamp(Vector3(10.11,9.33,-33.44),1.2,6.5)
	_night_lamp(Vector3(5.7,11.8,-38.38),1.8,6,Color("#a6baff"))
	for y: float in [9.18,12.4,15.6,18.86]:
		Craft.lamp(self,"ShaftBounce",Vector3(1.1,y,-38.45),Color("#ffd8a5"),.78,5.4)
	_hearth()
	Craft.lamp(self,"Loft",Vector3(11.32,12.19,-37.42),Color("#ffe5c1"),1.48,5.6)
	var desk_light:=Craft.lamp(self,"Desk",Vector3(12.03,9.81,-39.76),Color("#ffe3bb"),1.39,4.75)
	desk_light.shadow_enabled=true
	desk_light.light_size=.05
	desk_light.shadow_blur=1.27
	Craft.lamp(self,"Window",Vector3(13.18,9.63,-35.53),Color("#adc9ff"),1.02,4.0)
	set_day(0.0)

func set_day(t: float):
	if absf(lights_scale-t)<.001:
		return
	lights_scale=t
	for l in lamps:
		l.light_energy=float(l.get_meta("night"))*(1.0-t)
		l.visible=t<.998
	for m in windows:
		m.emission_energy_multiplier=float(m.get_meta("night"))*(1.0-t)

func _hinge(id: String, mi: MeshInstance3D, pivot: Vector3, shut: float, opened: float, center: Vector3, size: Vector3):
	var hinge := Craft.group(self,"Door_"+id,pivot)
	mi.reparent(hinge,true)
	var block := Craft.blocker(hinge,"DoorContact",center,size,19)
	hinge.rotation.y=shut
	door[id]={"hinge":hinge,"shut":shut,"opened":opened,"block":block,"open":false}

func open(id: String, value:=true, instant:=false):
	var d: Dictionary=door[id]
	d.open=value
	d.block.collision_layer=0 if value else 19
	if instant:
		d.hinge.rotation.y=d.opened if value else d.shut

func set_stairs(down: bool, instant:=false):
	stairs_down=down
	if instant:home_stairs.rotation.x=0. if down else stair_folded_angle
	stair_grip.visible=not down
	stair_floor.collision_layer=1

func _physics_process(dt:float):
	if not stair_floor:return
	home_stairs.rotation.x=move_toward(home_stairs.rotation.x,0. if stairs_down else stair_folded_angle,dt*.84)
	if door_bolt:door_bolt.visible=not door.home.open

func _process(dt: float):
	age+=dt
	if hearth_light:
		hearth_light.light_energy=1.84+.19*sin(age*7.)+.124*cos(age*13.)
		for i in flame_parts.size():
			flame_parts[i].rotation.z=.154*sin(age*6.4+i)
			flame_parts[i].scale.y=.82+.35*cos(age*6+i*2.1)+.19*sin(age*11+i)
	if wheel:
		wheel.rotate_z(-.19*dt)
	for id in door:
		var d: Dictionary=door[id]
		var hinge: Node3D=d.hinge
		hinge.rotation.y=move_toward(hinge.rotation.y,d.opened if d.open else d.shut,dt*2.9)
	for i in sheets.size():
		sheets[i].rotation.x=sin(age*1.5+i*2.1)*(.045+lights_scale*.09)

func _add_flight(id: String, low: Vector3, high: Vector3, width: float, cap:=0.0):
	Craft.ramp(self,id,L.TOWER_ORIGIN+low,L.TOWER_ORIGIN+high,width,cap)

func _flights():
	_add_flight("Flight1",Vector3(2.975,0,3.61),Vector3(-.90,3.2,3.61),1.22,.15)
	_add_flight("Flight2",Vector3(-2,3.2,2.13),Vector3(1.875,6.40,2.13),1.22)
	_add_flight("Flight3",Vector3(2,6.40,-2.13),Vector3(-1.875,9.6,-2.13),1.22)
	_add_flight("Flight4A",Vector3(-1.775,9.60,3.61),Vector3(-.40,10.6,3.61),1.22,.25)
	_add_flight("Flight4B",Vector3(.20,10.6,1.54),Vector3(.20,13.2,-1.28),1.04)
	flight1_blocker=StaticBody3D.new()
	flight1_blocker.name="SouthThresholdBraid"
	flight1_blocker.collision_mask=0
	add_child(flight1_blocker)

# Each solid strand shrinks from its own tip with the same arc length as the paper.
func build_braid(path:Array):
	var run:=0.
	for i in range(1,path.size()):
		var a:Vector3=path[i-1]
		var b:Vector3=path[i]
		var shape:=CapsuleShape3D.new()
		shape.radius=.16
		shape.height=a.distance_to(b)+.32
		var piece:=CollisionShape3D.new()
		piece.shape=shape
		piece.position=(a+b)*.5
		piece.quaternion=Quaternion(Vector3.UP,a.direction_to(b))
		piece.set_meta("start",a)
		piece.set_meta("dir",a.direction_to(b))
		flight1_blocker.add_child(piece)
		threshold_pieces.append(piece)
		gate_ranges.append(Vector2(run,a.distance_to(b)))
		run+=a.distance_to(b)

func sync_gate(length:float):
	var count:=0
	for i in threshold_pieces.size():
		var seg:=threshold_pieces[i]
		var show_len:=clampf(length-gate_ranges[i].x,0.,gate_ranges[i].y)
		seg.disabled=show_len<.01
		if seg.disabled:continue
		count+=1
		var shape:=seg.shape as CapsuleShape3D
		if absf(shape.height-show_len-.32)>.001:
			shape.height=show_len+.32
			seg.position=Vector3(seg.get_meta("start"))+Vector3(seg.get_meta("dir"))*.5*show_len
	flight1_blocker.collision_layer=1 if count else 0

func _gate():
	var wood := Craft.cardstock(Color("#764936"))
	var gold := Craft.mat(Color("#fbc77d"),.23,.45)
	var record := Craft.group(self,"NightRoster",Vector3(1.11,2.61,16.0))
	record.rotation.y=-.34
	Craft.box(record,"OakPost",Vector3(0,.73,-.104),Vector3(.11,1.46,.12),wood,3)
	Craft.box(record,"Board",Vector3(0,1.29,0),Vector3(.79,.7,.09),wood)
	Craft.box(record,"Schedule",Vector3(0,1.26,.049),Vector3(.67,.52,.014),Craft.cardstock(Color("#f1ddb6")))
	Craft.lettering(record,"Duty",Vector3(0,1.28,.061),"值 夜 簿\n守门　✓\n晨钟　—",.10,Color("#493231"))
	Craft.beam(record,"Pin",Vector3(0,1.5,.045),Vector3(0,1.5,.08),.021,gold)
	# Small embers guide the way round the bastion and up the left bend.
	for at: Vector3 in [Vector3(-4.05,2.60,9.0),Vector3(-8.18,2.6,7.38),Vector3(-12.35,2.6,7.21),Vector3(-16.48,5.1,-1.24),Vector3(-10.92,5.1,-15.42),Vector3(11.36,5.1,-15.45),Vector3(-2.32,7.6,-34.0),Vector3(8.55,7.6,-33.1)]:
		var lantern := Craft.group(self,"WayLamp",at)
		Craft.box(lantern,"Pedestal",Vector3.UP*.15,Vector3(.31,.30,.31),wood)
		Craft.box(lantern,"Cap",Vector3.UP*.68,Vector3(.35,.07,.35),wood)
		var bright := Craft.mat(Color("#ffcf88"),1.8)
		bright.set_meta("night",2.4)
		windows.append(bright)
		Craft.box(lantern,"Shade",Vector3.UP*.47,Vector3(.23,.35,.23),bright)
		for i in [-1,1]:
			for j in [-1,1]:
				Craft.box(lantern,"Frame",Vector3(i*.118,.47,j*.118),Vector3(.018,.36,.018),wood)
		_night_lamp(at+Vector3.UP*.61,1.17,4.6)
