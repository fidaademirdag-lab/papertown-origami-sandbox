extends "res://tools/qa_controls.gd"
var movie:FileAccess
var recording:=false
var samples:=0
var handed:=[]
func capture():
	if not recording or not movie:return
	if samples%2==0:
		movie.store_buffer(root.get_texture().get_image().save_jpg_to_buffer(.966))
	samples+=1
func show_at(pos,yaw,pitch,ticks):
	recording=false
	await at(pos,yaw,pitch)
	await wait(21)
	recording=true
	await wait(ticks)
func click_pos(point:Vector2):
	mouse(point,true)
	await wait(2)
	mouse(point,false)
	await wait(3)
func auto_press():
	var ui=b.ui
	var r:Rect2=ui.AUTO_BTN
	check(ui._buttons.auto_fold.is_visible_in_tree() and not r.intersects(ui.BREATH) and not r.intersects(ui.JOURNAL_BTN),"separate automatic fold button")
	await click_pos(r.get_center())
func finish(pattern:String,slot:int,by_mouse:=true):
	var old:=handed.size()
	if by_mouse:await auto_press()
	else:await tap(KEY_A)
	check(b.auto_fold or b.breath_left>0.,pattern+" started")
	await tap(KEY_A)
	await tap(KEY_SPACE)
	var first:int=b.step
	var best:int=first
	for i in 235:
		if not b.is_open:break
		best=maxi(best,b.step)
		await wait(1)
	check(not b.is_open and not b.auto_fold and best==3 and handed.size()==old+1,pattern+" folded all creases and handed over exactly once",[best,handed])
	if b.is_open:b.close_without_craft()
	check(g.f.get("tier_"+pattern)=="clean",pattern+" automatic grade")
	if slot>1 and slot<5:
		var m=h.props.models[slot]
		check(g.selected==slot and h.props.equipped==slot and m.is_visible_in_tree(),pattern+" equipped immediately")
		var from:Vector3=m.global_position
		await wait(15)
		check(m.global_position.distance_to(from)>.18,pattern+" leaves table")
		await wait(39)
		check(m.global_position.distance_to(p.position)<1.96 and m.is_visible_in_tree(),pattern+" stays at Chloe's side",m.global_position-p.position)
func glows(model:Node3D)->bool:
	var facets:=model.find_children("*","MeshInstance3D",true,false)
	for facet in facets:
		var mat=facet.material_override
		if not mat or not mat.emission_enabled or mat.emission_energy_multiplier<1.3 or mat.emission.g<.58:return false
	return facets.size()>=8
func run():
	h=load("res://scenes/FullTown.tscn").instantiate()
	root.add_child(h)
	g=h.game
	g.qa=true
	g.simulation=true
	p=h.player
	b=h.desk.station
	b.crafted.connect(func(res):handed.append(res.pattern))
	await wait(20)
	var args=OS.get_cmdline_user_args()
	if "--clip" in args:
		movie=FileAccess.open(args[args.find("--clip")+1],FileAccess.WRITE)
		RenderingServer.frame_post_draw.connect(capture)
	g.river_source="standalone"
	g.preset(2)
	await show_at(Vector3(-.78,7.65,-34.95),.038,-.128,34)
	check(g.has("green") and h.board.slot_kind(2)=="leaf" and not g.has("frog") and not g.has("gf"),"starts with a sheet, no frog pattern")
	check(not g.plants.low_leaf.is_visible_in_tree() and not g.has("leaf"),"dark arch empty")
	await snap("home_00_arch")
	await show_at(Vector3(-.74,7.63,-37.81),.81,-.1,11)
	await tap(KEY_E)
	await wait(30)
	await snap("home_01_auto")
	await wait(19)
	await finish("lantern",1)
	check(g.has("launched") and g.plants.lantern.is_ascending and not g.plants.low_leaf.visible,"no leaf at ignition")
	await wait(47)
	recording=false
	g.river_source="none"
	g.preset(3)
	check(not g.has("green") and g.plants.spare_green.visible and not g.has("gf"),"empty river handoff leaves a spare")
	await at(R.BY_DESK)
	await tap(KEY_E)
	check(g.focus.is_empty() and not b.is_open and not h.board.journal and not h.town.first("C02_03b_").visible and not h.town.first("C02_03a_").visible,"bare desk does not give manual or show leftover frog")
	await show_at(Vector3(11.62,7.66,-37.47),.063,-.18,44)
	await snap("home_02_room")
	for id in ["01_Origami_Loveseat_Sofa","05_Origami_Writing_Desk_Set","06_Origami_Sliding_Bookcase","08_Origami_Cardstock_Fireplace"]:
		var m=h.town.cottage.get_node(id)
		check(m.is_visible_in_tree() and m.scene_file_path.ends_with(id+".glb"),"chapter one original "+id)
	check(not h.town.first("C02_03_").visible and not h.town.first("C02_05_").visible,"old bench and hearth retired")
	check(h.town.cottage.get_node("WindowPlanter/FoldedSleeve").get_child_count()==3,"paper planter has cuff, sleeve and soil")
	await show_at(Vector3(11.735,7.66,-37.48),1.44,-.2,21)
	await snap("home_03_sofa")
	await wait(22)
	await show_at(Vector3(13.05,7.665,-35.86),-3.11,-.237,24)
	await snap("home_04_pot")
	await tap(KEY_E)
	check(g.has("green") and h.board.slot_kind(2)=="leaf" and not g.plants.spare_green.visible and g.plants.vines.Vine_CottageGreen.visible,"one leaf picked, potted vine stays")
	await wait(32)
	await show_at(Vector3(11.085,7.67,-38.26),1.584,-.212,25)
	check(g.focus.get("id")=="hearth" and not g.has("blueprint"),"real fireplace before blueprint")
	await snap("home_05_fire")
	for i in 35:
		h.cam.yaw=1.584+.789*smoothstep(0.,34.,i)
		await wait(1)
	await tap(KEY_E)
	await wait(10)
	check(h.props.wisps.is_visible_in_tree(),"three live flame folds come out of fireplace")
	await snap("home_06_sheet")
	await wait(38)
	check(h.props.hand_sheet.is_visible_in_tree() and h.props.hand_sheet.get_node("Leaf").material_override.emission_energy_multiplier>1. and not h.props.wisps.visible,"warm sheet carried after taking fire")
	await wait(17)
	await snap("home_06_hand")
	await tap(KEY_E)
	check(g.fire_sheets==2 and h.board.slot_kind(4)=="firepaper" and g.focus.get("id")=="hearth","repeatable hearth, no blueprint needed")
	await wait(30)
	await show_at(Vector3(13.49,7.68,-39.71),-.017,-.146,46)
	await snap("home_07_book")
	await tap(KEY_E)
	await wait(53)
	check(h.board.journal and h.board.page_idx==1 and g.has("frog") and not h.town.cottage.manual.visible,"take manual from shelf")
	await wait(10)
	await tap(KEY_TAB)
	await wait(21)
	await show_at(R.BY_DESK,.245,-.225,30)
	await tap(KEY_E)
	await wait(34)
	check(b.is_open and b.sheet.paper_type=="wood" and not "plane" in b.ui.allowed,"green recipe available, fire locked")
	await snap("home_08_green")
	await drag_one()
	check(b.step==1,"one manual fold on green")
	await finish("green_frog",2)
	await snap("home_09_frog")
	check(h.cam.lens.is_position_in_frustum(h.props.models[2].global_position),"frog within camera after handoff")
	await wait(38)
	await tap(KEY_E)
	await wait(27)
	check(b.is_open and b.sheet.paper_type=="sound","black sheet next")
	await finish("frog",3,false)
	await snap("home_10_ink")
	await wait(38)
	await click_pos(h.board.slot_box(1).get_center())
	check(h.props.equipped==2 and g.selected==2 and g.tool_help().contains("空格"),"click green slot for 3D frog and short hint")
	await wait(34)
	recording=false
	var memory=g.snapshot()
	g.reset()
	g.restore(memory)
	await wait(6)
	check(g.fire_sheets==2 and not h.town.cottage.manual.visible and not g.plants.low_leaf.visible and h.props.equipped==2,"save restores stock and only selected form")
	await at(L.CINDER+Vector3.UP*.04)
	check(not g.act("ember") and not g.act("hearth") and not g.focus.get("id","") in ["hearth","ember"],"chimney gives no sheet")
	await show_at(R.ART,-.765,-.295,33)
	await snap("home_10_study")
	for j in 23:
		h.cam.yaw=lerpf(-.765,-.31,smoothstep(0.,22.,j))
		h.cam.pitch=lerpf(-.295,-.22,smoothstep(0.,22.,j))
		await wait(1)
	await tap(KEY_E)
	check(g.has("blueprint") and h.board.page_idx==2 and h.board.journal,"tower manual still required")
	await wait(60)
	await tap(KEY_TAB)
	await wait(14)
	await tap(KEY_E)
	await wait(32)
	recording=false
	if b.is_open:
		await auto_press()
		await wait(28)
		await tap(KEY_ESCAPE)
		check(not b.is_open and g.fire_sheets==2 and not g.has("swallow"),"cancel mid-auto before handover keeps both sheets")
		await tap(KEY_E)
		await wait(33)
	recording=true
	await finish("plane",4)
	await snap("home_11_swallow")
	check(not h.props.hand_sheet.is_visible_in_tree() and glows(h.props.models[4]),"equipped swallow has luminous paper facets")
	check(h.town.first("T21_").get_active_material(4).albedo_color.a==0.,"vermilion stamp cleared")
	var orbit:Vector3=h.props.models[4].global_position
	await wait(44)
	check(g.fire_sheets==1 and g.papers.warm=="火燕" and h.props.models[4].global_position.distance_to(orbit)>.12,"one sheet consumed and swallow circles")
	await tap(KEY_2)
	await wait(28)
	await click_pos(h.board.slot_box(3).get_center())
	check(g.selected==4 and h.props.equipped==4 and "左键发射" in g.tool_help(),"click 4 re-equips bird")
	await wait(22)
	await show_at(Vector3(-.93,10.81,-38.52),-2.72,-.12,41)
	await tap(KEY_F)
	await wait(24)
	check(h.thrower.active and not h.props.models[4].is_visible_in_tree(),"only one swallow in aim mode")
	await snap("home_12_raise")
	check(glows(h.thrower.bird),"held swallow has luminous paper facets")
	await click_pos(Vector2(700,500))
	await wait(7)
	check(is_instance_valid(h.plants.lit_shot) and not h.props.models[4].visible,"one swallow in flight")
	await snap("home_13_flight")
	check(is_instance_valid(h.plants.lit_shot) and glows(h.plants.lit_shot.get_node("FireSwallow")),"flying swallow has luminous paper facets")
	await wait(116)
	check(h.plants.knots.Flight2.is_burned and h.props.models[4].visible,"returns after ignition")
	await wait(41)
	recording=false
	await at(R.BY_FIRE)
	await tap(KEY_E)
	check(g.fire_sheets==2 and g.papers.warm=="火燕" and h.board.slot_kind(4)=="fire_swallow","restocking never replaces swallow")
	g.preset(8)
	await at(Vector3(2.63,15.34,-83.84))
	await tap(KEY_E)
	if h.board.journal:await tap(KEY_TAB)
	await tap(KEY_E)
	await wait(31)
	await finish("lotus_pad",5)
	check(g.has("lotus") and not g.dry_leaf().is_empty() and not g.folded_leaf().is_empty(),"exactly one lotus sheet used")
	if movie:
		RenderingServer.frame_post_draw.disconnect(capture)
		movie.close()
	var legacy=g.parse_save("user://cottage_checkpoint.json")
	if not legacy.is_empty():
		check(g.restore(legacy) and g.has("frog")==bool(legacy.flags.get("frog",false)),"existing cottage checkpoint loads with manual progress")
		await wait(12)
		check(g.plants.spare_green.visible!=g.has("green") and h.town.cottage.manual.visible!=g.has("frog"),"old checkpoint restores only missing pickups")
	print("HOME TOTAL ",n," FAIL ",failures," frames ",samples)
	h.stop_playback()
	h.queue_free()
	await wait(10)
	quit(int(not failures.is_empty()))
