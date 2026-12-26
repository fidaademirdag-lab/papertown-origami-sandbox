extends Node3D
const Bench=preload("res://scripts/origami_bench/ch1_workbench_bridge.gd")
const L=preload("res://scripts/landmarks.gd")
const C=preload("res://scripts/paper_craft.gd")
const Forms=preload("res://scripts/folded_tools.gd")
const FOLDS={"launch":"lantern","fold_green":"green_frog","fold_black":"frog","fold_fire":"plane","fold_lotus":"lotus_pad"}
var station:=Bench.new()
var host
var point:=Vector3.ZERO
var mat
var lamp
var start_view:Transform3D
var start_fov:float
var age:=0.
var previous_mouse:int
var hidden_items: Array=[]
var active:bool:
	get:return station.is_open
func setup(controller):
	host=controller
	add_child(station)
	station.host_camera=host.cam.lens
	station.asset_builder=_model
	station.crafted.connect(_finish)
	station.closed.connect(func(_res):_close())
	station.open_journal_requested.connect(func(pg):
		station.ui.visible=false
		host.open_page(pg,false))
	mat=C.group(self,"FoldingCloth")
	var linen:=ShaderMaterial.new()
	linen.shader=preload("res://shaders/origami_bench/linen.gdshader")
	C.box(mat,"Linen",Vector3.DOWN*.007,Vector3(1.24,.012,.77),linen)
	for x in [-.583,.583]:
		C.box(mat,"Stitch",Vector3(x,0,0),Vector3(.003,.001,.73),C.mat(Color("#bb895f")))
	lamp=C.lamp(mat,"DeskGlow",Vector3(.12,.78,.18),Color("#ffe6b8"),.82,2.6)
	mat.hide()
	set_process(false)
func _model(arch:String,prop:String):
	var root=Node3D.new()
	if arch=="sound_frog":
		root.add_child(Forms.frog(prop=="wood",.52))
	elif arch=="fire_swallow":
		var bird:=Forms.swallow(.62)
		root.add_child(bird)
		bird.position=Vector3.UP*.065
	elif arch=="fire_lantern":
		C.mesh(root,"Kongming",Vector3.UP*.19,C.Geometry.build_origami_sky_lantern(.168,.34),C.mat(Color("#ffbe60"),.62))
	else:
		root.free()
		return null
	return root
func _park(item):
	if item and item.visible:
		item.hide()
		hidden_items.append(item)
func open(key:String):
	if active or key not in FOLDS:return
	var g=host.game
	g.refresh()
	if not g.player.grounded:return
	if not g.near_ids.any(func(e):return e.id==key):return
	var page=0
	var label="钟楼托座"
	var patterns:Array=[FOLDS[key]]
	var paper="fire"
	point=L.CRADLE+Vector3.UP*.06
	if key=="launch":
		_park(g.plants.aperture)
	elif key=="fold_lotus":
		page=3
		paper="wood"
		point=L.SOAK+Vector3.UP*.132
		label="水渠石案"
	elif key=="fold_fire" and g._near(L.DRAWING,1.59,1.37):
		page=2
		point=L.DRAWING+Vector3.UP*.023
		label="图纸台"
	else:
		page=2 if key=="fold_fire" else 1
		label="矮屋纸桌"
		_park(host.town.cottage.plant)
		point=host.town.cottage.WRITING_TOP+Vector3.UP*.015
		paper={"fold_green":"wood","fold_black":"sound","fold_fire":"fire"}[key]
		patterns.clear()
		if g.has("green") and g.has("frog") and not g.has("gf"):patterns.append("green_frog")
		if g.has("leaf") and g.has("frog") and not g.has("bf"):patterns.append("frog")
		if g.fire_sheets>0 and g.has("blueprint") and not g.has("swallow"):patterns.append("plane")
	previous_mouse=Input.mouse_mode
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	host.cam.cancel()
	host.cam.aim=false
	host.cam.orbiting=false
	host.inputs.clear()
	_park(host.player)
	start_view=host.cam.lens.global_transform
	start_fov=host.cam.lens.fov
	age=0.
	mat.position=point
	mat.show()
	host.pause_world(true)
	station.open_bench({"bench_pos":point,"bench_kind":"table","label":label,"preferred_material":paper,
		"wood_available":int("green_frog" in patterns or "lotus_pad" in patterns),"sound_available":int("frog" in patterns),
		"fire_available":g.fire_sheets if "plane" in patterns else int("lantern" in patterns),"wood_manual":true,"fire_manual":true,
		"sound_manual":true,"fire_swallow_unlocked":"plane" in patterns,"patterns":patterns,"page":page,
		"default_guide_id":FOLDS[key],"is_refold":key=="launch"})
	set_process(true)
func _process(dt):
	if not active:return
	age+=dt
	var t:=smoothstep(0.,.34,age)
	var eye:=point+Vector3(0,.96,.44)
	var view:=Transform3D(Basis.IDENTITY,eye).looking_at(point+Vector3(0,.01,.03))
	host.cam.lens.global_transform=start_view.interpolate_with(view,t)
	host.cam.lens.fov=lerpf(start_fov,40.,t)
	var paper=station.sheet.paper_type
	lamp.light_color={"fire":Color("ffe6b8"),"sound":Color("d6c9f6"),"wood":Color("dff4ee")}[paper]
	lamp.light_energy=.68 if paper=="wood" else (.78 if paper=="sound" else .8+.09*sin(age*3.4))
func _close():
	set_process(false)
	mat.hide()
	for n in hidden_items:n.show()
	hidden_items.clear()
	host.pause_world(false)
	host.cam.lens.global_transform=start_view
	host.cam.lens.fov=start_fov
	host.cam.just_started=true
	host.inputs.clear()
	Input.mouse_mode=previous_mouse
func _finish(result):
	_close()
	var key=FOLDS.find_key(result.pattern)
	if key!=null and host.game.act(key):
		host.game.f["tier_"+str(result.pattern)]=str(result.craft_tier)
		if key in ["fold_green","fold_black","fold_fire"]:host.props.receive(point)
