extends Node
const L=preload("res://scripts/landmarks.gd")
const C=preload("res://scripts/paper_craft.gd")
const R=preload("res://scripts/itinerary.gd")
const Shell=preload("res://scripts/town_shell.gd")
const Plants=preload("res://scripts/ecology.gd")
const Canal=preload("res://scripts/canal.gd")
const School=preload("res://scripts/school.gd")
const Chloe=preload("res://scripts/chloe.gd")
func save_path(checkpoint:=false) -> String:
	var slot:="qa" if qa else ("cottage" if "--cottage" in OS.get_cmdline_user_args() else ("courtyard" if "--twins" in OS.get_cmdline_user_args() else "town"))
	return ("res://verification/" if qa else "user://")+slot+("_checkpoint.json" if checkpoint else "_finished.json")
signal sheet_taken
signal sound(id: String)
signal cue(id: String)
signal checkpoint_written(path: String)
signal recovered(why: String)
var town: Shell
var plants: Plants
var school: School
var canal: Canal
var player: Chloe
var f: Dictionary={}
var papers: Dictionary={}
var river_source:="standalone"
var fire_sheets:=0
var learned: Array=[]
var selected:=1
var speaker:=""
var speech:=""
var speech_left:=0.
var failed_save:=""
var complete:=false
var _is_daytime:=false
var manual:=true
var qa:=false
var directing:=false
var simulation:=false
var cp_pending:=0.
var elapsed:=0.
var stage:=1
var rescue_count:=0
var last_safe:=L.GATE
var respawn_lock:=0.
var stand_edit:=false
var mist_done:=false
var last_result:=""
var request_save:=false
var help_time:=0.
var entered:=false
var current_goal:=""
var blueprints:={"frog":"纸蛙","blueprint":"火燕","lotus":"荷叶"}
var near_ids: Array=[]
var focus: Dictionary={}
var target:=""
var goal_pos:=L.WATCH
var goal_key:=""
var locked_view:=""
var audio_dog:=0.0
var ink_saved:=false
var canal_count:=0
var needs_launch:=false

func bind(shell: Shell, ecology: Plants, classroom: School, bank: Canal, body: Chloe):
	name="Chapter"
	town=shell
	plants=ecology
	school=classroom
	canal=bank
	player=body
	player.arrived.connect(_arrive)
	player.lost_grip.connect(_slip)
	player.sound.connect(func(id):sound.emit(id))
	for knot in plants.knots.values():
		knot.burned_up.connect(_burned)
	reset()

static func river_paper(path:String) -> String:
	if not FileAccess.file_exists(path):return "standalone"
	var data:=JSON.new()
	if data.parse(FileAccess.get_file_as_string(path))!=OK or not data.data is Dictionary:return "standalone"
	var record:Dictionary=data.data
	if record.get("format")=="river_paper_v1" and record.get("source") in ["leaf","boat","lotus","scissors","none"]:
		return record.source
	return "standalone"

func reset():
	f.clear()
	papers.clear()
	fire_sheets=0
	f.river_source=river_source
	if river_source!="none":
		f.green=true
		papers.green="绿叶纸"
	learned=["值夜灯","孔明灯"]
	plants.reset()
	canal.reset()
	school.reset()
	school.npcs.watch.carry_lantern(true)
	for door in town.door:town.open(door,false,true)
	player.place(L.GATE)
	player.watch.hide()
	player.fold_shade(true)
	town.set_stairs(false,true)
	speech=""
	speech_left=0.
	speaker=""
	selected=1
	complete=false
	_is_daytime=false
	cp_pending=0.
	elapsed=0.
	stage=1
	rescue_count=0
	last_safe=L.GATE
	respawn_lock=.45
	mist_done=false
	entered=false
	target=""
	last_result=""
	goal_key=""
	locked_view=""
	ink_saved=false
	stand_edit=false
	audio_dog=0
	canal_count=0
	help_time=11.
	near_ids.clear()
	focus.clear()
	_sync_collectibles()
	update_objective()

func has(id: String) -> bool:
	return f.get(id,false)

func flag(id: String):
	f[id]=true
	if blueprints.has(id) and not blueprints[id] in learned:
		learned.append(blueprints[id])
	if manual and not directing and not simulation and not qa:
		cp_pending=.24

func say(id: String, text: String, seconds:=3.25):
	speaker=id
	speech=text
	speech_left=seconds

func _arrive(which: String):
	match which:
		"chimney":
			flag("chimney")
			last_safe=L.CINDER+Vector3.UP*.04
		"return":
			flag("back")
			selected=4 if has("swallow") else 3
			last_safe=R.ARCH
	cue.emit(which)

func _slip(which: String):
	if which in ["chimney","return"]:
		recover("烟囱支路",R.ARCH)
	else:
		recover("跨巷",L.SILL)

func recover(why: String, where: Vector3):
	rescue_count+=1
	player.place(where+Vector3.UP*.049)
	last_safe=where
	respawn_lock=.7
	recovered.emit(why)

func _burned(key: String):
	flag("burned_"+key)
	sound.emit("ash")

func _advance_world(dt: float):
	var pos:=player.global_position
	if has("watch") and not has("plaza") and pos.y>=5.0 and pos.z<-.2 and pos.x> -12.:
		flag("plaza")
		last_safe=Vector3(-3.78,5.12,-3.45)
	if has("watch") and not has("mid") and pos.y>7.36 and pos.z< -25.05:
		flag("mid")
		last_safe=Vector3(-.78,7.62,-30.42)
	if plants.ink_cleared and not mist_done:
		mist_done=true
		flag("shaft")
		last_safe=L.HALL
	if plants.bent_latch and not has("home"):
		flag("home")
		sound.emit("door")
	if player.action=="" and player.grounded:
		if not has("loft") and pos.x>8.21 and pos.x<16.81 and pos.y>10.48 and pos.y<10.92 and pos.z< -35.65 and pos.z> -41.25:
			flag("loft")
		if not has("cross") and has("home") and (_near(L.EAST,1.24,.40) or _near(L.DRAWING,1.70,1.22)):
			flag("cross")
			last_safe=R.ARCH
		if has("home") and not has("chimney") and _near(L.CINDER,1.1,.35):
			flag("chimney")
	if not has("heel") and absf(pos.x-10.11)<.77 and pos.z< -34.32 and pos.z> -35.67 and pos.y<8.11:
		flag("heel")
	if has("front") and not entered and pos.z< -58.5 and pos.x<1.95 and pos.x> -18.4 and pos.z> -68.29:
		entered=true
		flag("inside")
		if not school.resolved:school.invite()
	if audio_dog>0:
		audio_dog-=dt
		if audio_dog<=0:
			say("mark","原来是你！把饼干还给我。",2.5)
	if _is_daytime and not has("yard") and pos.z< -42.18 and pos.y>9.98:
		flag("yard")
		last_safe=Vector3(6.25,10.21,-48.23)
	if pos.z< -82.49 and pos.y>15 and not has("bank"):
		flag("bank")
		stage=8
		last_safe=L.NEAR
	if pos.z< -91.8 and pos.y>15.08 and not has("far") and player.grounded:
		flag("far")
		last_safe=Vector3(5.22,15.32,-92.31)
		stage=9
	respawn_lock=maxf(0,respawn_lock-dt)
	if respawn_lock<=0:
		if pos.z< -84.72 and pos.y<14.30:
			recover("水渠",L.NEAR)
		elif pos.y<-.09 or (pos.z< -69. and pos.y<9.7):
			recover("失足",last_safe)
	if player.grounded and player.action=="":
		if pos.y>=20.79 and pos.z< -35.65 and pos.z> -41.32 and absf(pos.x-1.15)<2.72:
			last_safe=R.TOP
		elif pos.z< -55.65 and pos.z> -67.55 and _is_daytime and pos.y>=11.17:
			last_safe=Vector3(-8.2,11.26,-56.47)

func tick(dt: float):
	elapsed+=dt
	help_time=maxf(0,help_time-dt)
	speech_left=maxf(0,speech_left-dt)
	if speech_left==0:
		speaker=""
		speech=""
	_advance_world(dt)
	school.tick(dt,player.global_position,speaker)
	var pos:=player.global_position
	player.fog_light.light_energy=.095 if _is_daytime else (.71 if pos.z< -34.2 and pos.z> -41.65 else .42)
	update_objective()
	refresh()
	if cp_pending>0 and player.action=="" and player.grounded and not plants.lantern.is_ascending:
		cp_pending=maxf(0,cp_pending-dt)
		if cp_pending<=0 and manual and not directing and not simulation and not qa:
			save_to(save_path(true))

func _near(spot: Vector3, radius: float, dy:=1.61) -> bool:
	var d:=spot-player.global_position
	return absf(d.y)<=dy and Vector2(d.x,d.z).length()<=radius

func _offer(id: String, at: Vector3, radius: float, words: String, rise:=.53, height:=1.65):
	if _near(at,radius,height):
		near_ids.append({"id":id,"pos":at+Vector3.UP*rise,"label":words})

func active_stand() -> int:
	if _near(L.HIGH,1.30, .39):return 1
	if _near(L.LOW,1.30,.41):return 0
	return -1

func ready_leaf() -> String:
	for id in ["reed_1","reed_2"]:
		if papers.get(id)=="浸水荷叶":return id
	return ""

func dry_leaf() -> String:
	for id in ["reed_1","reed_2"]:
		if papers.get(id)=="绿原叶":return id
	return ""

func folded_leaf() -> String:
	for id in ["reed_1","reed_2"]:
		if papers.get(id)=="折纸荷叶":return id
	return ""

func _offer_tools():
	if has("frog"):
		var can_green:=has("green") and not has("gf")
		var can_black:=has("leaf") and not has("bf")
		if can_green and (selected!=3 or not can_black):
			_offer("fold_green",L.FROG,1.55,"折纸",.08,1.22)
		elif can_black:
			_offer("fold_black",L.FROG,1.55,"折纸",.08,1.22)
		if plants.ink_cleared and has("shaft") and not has("leaf") and plants.ratio("Vine_CrossAlley")>.86:
			_offer("spare",L.SILL,1.15,"摘黑叶")
	if plants.branch.visible and plants.branch.get_growth_ratio()>.96 and has("bf"):
		_offer("branch",L.FORK,.92,"抓住藤蔓",.46,.56)
		_offer("return",L.CINDER,1.22,"抓住藤蔓",.35,.52)
	_offer("hearth",L.HEARTH,1.67,"取火纸",.26,1.05)
	if fire_sheets>0 and has("blueprint") and not has("swallow"):
		_offer("fold_fire",L.DRAWING,1.55,"折纸",.08,1.33)
		_offer("fold_fire",L.FROG,1.55,"折纸",.08,1.25)

func can_fold_wall() -> bool:
	if not _near(L.LAMP,1.48,1.85):return false
	var hand:=player.global_position+Vector3.UP*1.24
	return C.cast(hand,L.LAMP,player.get_world_3d(),2).is_empty()

func can_lower() -> bool:
	if not _near(L.HINGE,1.53,.76):return false
	return C.cast(player.global_position+Vector3.UP*1.18,L.HINGE,player.get_world_3d(),2).is_empty()

func shade():
	if shade_action().is_empty():return
	player.fold_shade(not player.shade_open)
	f["shade_closed"]=not player.shade_open
	sound.emit("fold")

func _sync_collectibles():
	plants.low_leaf.visible=has("shaft") and plants.ink_cleared and not has("leaf") and plants.ratio("Vine_LowLeaf")>.72
	plants.spare_green.visible=has("home") and not has("green")
	town.cottage.manual.visible=not has("frog")

func refresh():
	_sync_collectibles()
	near_ids.clear()
	if player.action!="":
		focus={}
		return
	if not has("watch"):
		_offer("watch",L.WATCH,2.42,"接过值夜灯",1.93)
	if has("watch") and not has("launched"):
		_offer("launch",L.CRADLE,1.89,"折纸",.5)
	if plants.low_leaf.visible:
		_offer("leaf",L.LEAF,1.68,"摘黑叶",.35)
	if not has("home"):
		_offer("latch",L.HEEL,1.43,"查看门缝",.89)
	if not town.stairs_down and can_lower():
		_offer("lower",L.HINGE,1.53,"拔出木销",.04,.76)
	if has("home"):
		if not has("frog"):_offer("frog",L.BOOK,1.48,"拿起纸蛙说明书",.32,1.47)
		if not has("green"):_offer("green",L.GREEN,1.46,"摘绿叶纸",.04)
		if not has("heel"):_offer("heel",L.HEEL,1.27,"查看脚印")
		_offer_tools()
	if not has("blueprint"):_offer("blueprint",L.DRAWING,1.52,"拿起说明书")
	if can_fold_wall():_offer("shutter",L.LAMP,1.48,"关上壁灯" if plants.wall.is_open else "打开壁灯",.0,1.85)
	if not _is_daytime:
		_offer("pull",L.PULL,1.27,"拉绳",.46)
	else:
		if not has("villager"):
			_offer("villager",L.RESIDENT,2.52,"交谈",1.88)
			_offer("villager",Vector3(4.81,10.2,-50.31),1.56,"交谈",1.79)
		if not has("mark"):_offer("mark",L.MARK,2.58,"交谈",1.66)
		if not has("front"):_offer("front",L.SCHOOL,1.88,"推门",1.34)
		if not has("dog") and entered:_offer("dog",L.DESK,1.82,"移开纸凳",1.07)
		if not has("rear"):_offer("rear",L.EAST_DOOR,1.77,"推门",1.35)
		if not has("footprint"):_offer("footprint",L.PRINT,1.77,"查看脚印",.42)
		if not has("harvest"):_offer("harvest",L.CANAL_GREEN,1.49,"摘绿原叶")
		if has("harvest"):
			if folded_leaf()!="":
				_offer("soak",L.SOAK,1.39,"浸水")
			elif dry_leaf()!="":
				_offer("fold_lotus",L.SOAK,1.39,"折纸")
			var i:=active_stand()
			if i>=0:
				var slot: Dictionary=canal.stands[i]
				if not slot.paper.is_empty():
					_offer("turn",L.HIGH if i else L.LOW,1.35,"旋转 %d°　 Q / R 调角　 F 取回" % (slot.angle*15),1.44)
				elif ready_leaf()!="":
					_offer("place",L.HIGH if i else L.LOW,1.35,"放上荷叶",1.31)
		if not complete and has("far"):_offer("finish",L.FAR,1.84,"查看脚印",.53)
	near_ids.sort_custom(func(a,b):
		var priority={"blueprint":-3,"shutter":-2,"pull":-1}
		if selected==4:priority["fold_fire"]=-1
		var pa:int=priority.get(a.id,0)
		var pb:int=priority.get(b.id,0)
		if pa!=pb:return pa<pb
		var origin:=player.global_position+Vector3.UP*.9
		return origin.distance_squared_to(a.pos)<origin.distance_squared_to(b.pos))
	focus=near_ids.front() if not near_ids.is_empty() else {}

func _take(id: String, key: String, form: String):
	flag(id)
	papers[key]=form
	sound.emit("fold")

func interact() -> bool:
	refresh()
	if focus.is_empty():
		return false
	return act(focus.id)

func act(id: String) -> bool:
	last_result=""
	match id:
		"watch":
			_take("watch","night","值夜灯")
			player.watch.show()
			player.fold_shade(true)
			school.npcs.watch.carry_lantern(false)
			say("watch","今夜，钟一直没响。",3.)
		"launch":
			if not has("watch") or has("launched") or not _near(L.CRADLE,1.93):return false
			flag("launched")
			papers.night="孔明灯（已放飞）"
			player.watch.hide()
			plants.lift_lantern()
			sound.emit("lift")
			cue.emit("lantern")
		"leaf","spare":
			if not has("shaft") or not plants.ink_cleared or has("leaf"):return false
			_take("leaf","ink","黑叶")
			plants.low_leaf.hide()
		"latch":
			say("","门从里面闩着。",1.8)
		"lower":
			if town.stairs_down or not can_lower():return false
			flag("ladder")
			town.set_stairs(true)
			sound.emit("door")
		"heel":
			flag("heel")
			say("","右脚跟缺了一弯。",2.2)
		"frog":
			if has("frog") or not has("home") or not _near(L.BOOK,1.48,1.47):return false
			flag("frog")
			sound.emit("fold")
		"green":
			if has("green") or not has("home") or not _near(L.GREEN,1.46):return false
			_take("green","green","绿叶纸")
			selected=2
		"fold_green":
			if not has("frog") or not has("green") or has("gf"):return false
			_take("gf","green","绿纸蛙")
			selected=2
		"fold_black":
			if not has("frog") or not has("leaf") or has("bf"):return false
			_take("bf","ink","黑纸蛙")
			selected=3
		"blueprint":
			flag(id)
			plants.paper.hide()
			sound.emit("fold")
		"branch":
			if not has("bf") or not _near(L.FORK,.94,.6) or not plants.branch.visible or plants.branch.get_growth_ratio()<.96:
				return false
			selected=3
			player.start_path("chimney",plants.chimney_path(false))
		"hearth":
			if not has("home") or not _near(L.HEARTH,1.67,1.05):return false
			fire_sheets+=1
			flag("light")
			if not has("swallow"):
				papers.warm="火纸"
				selected=4
			sound.emit("fold")
			sheet_taken.emit()
		"return":
			if not has("bf") or not _near(L.CINDER,1.25,.55) or plants.branch.get_growth_ratio()<.96:return false
			selected=3
			player.start_path("return",plants.chimney_path(true))
		"fold_fire":
			if not has("blueprint") or has("swallow") or fire_sheets<1:return false
			fire_sheets-=1
			selected=4
			_take("swallow","warm","火燕")
		"shutter":
			if not can_fold_wall():return false
			plants.wall.set_open(not plants.wall.is_open)
			f.shutter=plants.wall.is_open
			f.touched_shutter=true
			if manual and not directing and not simulation and not qa:cp_pending=.24
			sound.emit("door")
		"pull":
			flag("tried")
			if plants.tug():
				_is_daytime=true
				school.toggle_day(true)
				flag("dawn")
				sound.emit("bell")
				cue.emit("dawn")
			else:
				sound.emit("dull")
				cue.emit("blocked")
		"villager":
			flag(id)
			say("linen","打钟人？昨晚我看见他去了学堂。",3.8)
		"mark":
			flag(id)
			say("mark","Corner 不见了。我不敢自己进教室……",3.8)
		"front","rear":
			flag(id)
			town.open(id)
			sound.emit("door")
		"dog":
			flag(id)
			sound.emit("rustle")
			school.reveal()
			say("mark","Corner？",1.23)
			audio_dog=1.26
			cue.emit("corner")
		"footprint":
			flag(id)
			say("","又是这个缺口。",2.1)
		"harvest":
			flag(id)
			canal.sprig.hide()
			papers.reed_1="绿原叶"
			papers.reed_2="绿原叶"
			selected=5
			sound.emit("fold")
		"fold_lotus":
			if dry_leaf()=="":return false
			_take("lotus",dry_leaf(),"折纸荷叶")
			selected=5
		"soak":
			if folded_leaf()=="":return false
			papers[folded_leaf()]="浸水荷叶"
			canal_count+=1
			canal.soak()
			flag("soaked")
			sound.emit("water")
		"place","turn","retrieve":
			if not stand(id,1):return false
		"finish":
			if not _near(L.FAR,1.85):return false
			complete=true
			flag("complete")
			sound.emit("finish")
			cue.emit("finish")
			if not simulation and (not directing or qa):
				if not save_to(save_path()):return false
		_:return false
	last_result=id
	update_objective()
	refresh()
	return true

func stand(id: String, direction: int) -> bool:
	var i:=active_stand()
	if i<0:return false
	var slot: Dictionary=canal.stands[i]
	selected=5
	match id:
		"place":
			var leaf:=ready_leaf()
			if leaf.is_empty() or slot.paper!="":return false
			canal.place(i,leaf)
			papers[leaf]="高台支架" if i else "近处支架"
		"turn":
			if slot.paper=="":return false
			canal.rotate_leaf(i,direction)
		"retrieve":
			if slot.paper=="":return false
			papers[canal.retrieve(i)]="浸水荷叶"
	sound.emit("fold")
	flag("used_stand")
	last_result=id
	return true

func select(tool: int):
	selected=clampi(tool,1,5)

func shade_action() -> String:
	if not player.watch.visible or not has("watch") or has("launched"):return ""
	return "合上灯罩" if player.shade_open else "打开灯罩"

func available(i: int) -> bool:
	return [has("watch") and not has("launched"),has("gf"),has("bf"),has("swallow"),has("harvest")][i-1]

func tool_help() -> String:
	if not available(selected):return ""
	match selected:
		2:return "空格 跳跃　·　按住 F 预瞄"
		3:return "E 抓藤　·　W / S 攀爬"
		4:return "F 举起　·　左键发射"
		5:return "Q / R 旋转　·　F 取回" if active_stand()>=0 else ""
	return ""

func _tool_reminder():
	var line:=tool_help()
	if not line.is_empty():say("",line,1.6)

func jump_or_tool(dir: Vector3, space: bool):
	refresh()
	var here: String=focus.get("id","")
	if player.action!="":return
	if space:
		if selected==2 and has("gf"):player.leap_forward(dir)
		else:player.request_jump()
		return
	match selected:
		1:
			return
		2:
			if has("gf"):player.leap_forward(dir)
		3:
			if here in ["spare","branch","return"]:act(here)
		4:
			return
		5:
			if here in ["place","soak","harvest"]:act(here)
			elif active_stand()>=0 and canal.stands[active_stand()].paper!="":act("retrieve")
			else:_tool_reminder()

func _goal(beat: int, id: String, at: Vector3):
	stage=beat
	goal_key=id
	goal_pos=at

func update_objective():
	var p:=player.global_position
	if complete:_goal(9,"complete",L.FAR)
	elif not has("watch"):_goal(1,"watch",L.WATCH)
	elif not has("mid") and p.z> -25.:
		if p.z>6.8 and p.x> -11.5:_goal(1,"gate",Vector3(-13.75,2.65,7.81))
		elif p.y<4.92:_goal(1,"steps",Vector3(-14.97,5.1,-.74))
		elif not has("plaza"):_goal(1,"plaza",Vector3(-3.23,5.12,-3.41))
		else:_goal(1,"mid",Vector3(12.55 if p.x>1.8 else -12.46,5.1,-17.52))
	elif not has("launched"):_goal(2,"launch",L.CRADLE)
	elif not has("shaft"):_goal(2,"lantern",plants.lantern.global_position)
	elif not has("leaf") and not has("frog") and p.x<5.:_goal(2,"leaf",L.LEAF)
	elif not has("home"):_goal(3,"home",L.HEEL)
	elif not has("heel") and p.z> -34.35:_goal(3,"home",L.HEEL)
	elif not has("frog"):_goal(3,"frog",L.BOOK)
	elif not has("green"):_goal(3,"green",L.GREEN)
	elif fire_sheets==0 and not has("swallow"):_goal(3,"hearth",L.HEARTH)
	elif not has("gf"):_goal(3,"desk",L.FROG)
	elif not has("bf") and has("leaf") and p.x>8. and p.y<9.4:_goal(3,"desk",L.FROG)
	elif town.stairs_down and p.y<9.35 and p.x>8.5 and not has("cross"):_goal(3,"stairs",Vector3(15.8,7.65,-35.75))
	elif not has("cross") and p.y<9.7:_goal(3,"pad",L.MAT)
	elif not has("cross"):_goal(3,"sill",L.SILL)
	elif not has("blueprint"):_goal(4,"blueprint",L.DRAWING)
	elif not has("swallow"):_goal(4,"fold_fire",L.FROG if p.x>8.4 and p.y<9. else L.DRAWING)
	elif not plants.knots.Flight2.is_burned:_goal(4,"knot2",L.F2_KNOT)
	elif not _is_daytime and not plants.wall.is_open and not has("touched_shutter") and p.y<11.20:_goal(4,"lamp",L.LAMP)
	elif not _is_daytime:
		if not plants.knots.Flight3.is_burned:_goal(5,"knot3",L.F3_KNOT)
		elif p.y<16.97:_goal(5,"north",R.TURN_4)
		elif p.y<18.12:_goal(5,"outdoor",R.THRESHOLD)
		elif p.y<20.68:_goal(5,"round",R.TOP)
		elif has("tried") and not plants.knots.BellBack.is_burned:_goal(5,"back_knot",R.NW)
		else:_goal(5,"pull",L.PULL)
	elif not has("yard") and (p.z> -47.65 or p.y<9.98):
		if p.y>18.45:_goal(6,"descend",R.TOP)
		elif p.y>15.1:_goal(6,"west",R.TURN_4)
		elif p.y>11.38:_goal(6,"east",R.EAST_LANDING)
		elif p.y>10.45 and p.x<4.15 and not plants.wall.is_open and town.flight1_blocker.collision_layer!=0:_goal(6,"lamp",L.LAMP)
		elif p.y>8.1 and p.x<4.15:_goal(6,"south",R.PORCH_2)
		else:_goal(6,"yard",Vector3(6.35,10.2,-48.16))
	elif not has("villager") and not has("mark"):_goal(6,"villager",L.RESIDENT)
	elif not has("mark") and not entered:_goal(6,"mark",L.MARK)
	elif not has("front") and not entered:_goal(7,"front",L.SCHOOL)
	elif not has("dog") and p.x<2.3 and p.z> -68.5:_goal(7,"dog",L.DESK)
	elif not has("rear") and p.x<2.3:_goal(7,"rear",L.EAST_DOOR)
	elif not has("footprint") and p.z> -69.:
		_goal(7,"prints",L.PRINT)
	elif not has("bank"):_goal(7,"path",L.BACK_GATE)
	elif has("far") and p.z< -90.8:_goal(9,"finish",L.FAR)
	elif plants.ratio("Vine_CanalBridge")>=.92:_goal(9,"bridge",L.FAR)
	elif not has("harvest"):_goal(8,"harvest",L.CANAL_GREEN)
	elif folded_leaf()!="" or (dry_leaf()!="" and ready_leaf()==""):_goal(8,"soak",L.SOAK)
	elif plants.ratio("Vine_CanalBridge")<.54:_goal(8,"low",L.LOW)
	else:_goal(8,"high",L.HIGH)

static func pack_v(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

static func unpack_v(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func snapshot() -> Dictionary:
	var lengths: Dictionary={}
	var knot_state: Dictionary={}
	for id in plants.vines:
		var v=plants.vines[id]
		lengths[id]={"length":v.current_length,"ratio":v.get_growth_ratio(),"lit":v.is_lit,"curl":v.curl_amount,"tip":pack_v(v.tip_world_position)}
	for id in plants.knots:knot_state[id]=plants.knots[id].is_burned
	var pend:=player.action!="" or not player.grounded
	var pos:=last_safe if pend else player.global_position
	return {"format":"ch2_v14","version":14,"chapter":2,"complete":complete,"chapter_next":3 if complete else 2,
		"beat":stage,"flags":f.duplicate(true),"blueprints":learned.duplicate(),"paper_inventory":papers.duplicate(true),
		"selected_tool":selected,"fire_sheets":fire_sheets,"lamp_spent":has("launched"),"tower_shaft_cleared":plants.ink_cleared,
		"burned_knots":knot_state,"clapper_free":plants.knots.BellBack.is_burned,"bell_rung":_is_daytime,
		"wall_lamp_shutter":plants.wall.is_open,"daytime":_is_daytime,"school_dog_found":school.resolved,
		"canal_shades":canal.describe(),"vines":lengths,"wall_ivy":plants.ivy.remember(),"bank":"far" if pos.z< -90.48 else ("near" if pos.z< -81. else "town"),
		"position":pack_v(pos),"respawn":pack_v(last_safe),"facing":player.model.rotation.y,
		"soaked_total":canal_count,"elapsed":elapsed}

func save_to(where: String) -> bool:
	var temp:=where+".tmp"
	var file:=FileAccess.open(temp,FileAccess.WRITE)
	if not file:
		failed_save="无法创建存档"
		return false
	file.store_string(JSON.stringify(snapshot(),"  ",true,true))
	file.flush()
	var valid:=file.get_error()==OK
	file.close()
	valid=valid and parse_save(temp).get("format")=="ch2_v14"
	if not valid or DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(where))!=OK:
		failed_save="写入失败，保留了上次存档"
		say("",failed_save)
		return false
	failed_save=""
	checkpoint_written.emit(where)
	return true

func parse_save(where: String) -> Dictionary:
	if not FileAccess.file_exists(where):return {}
	var j:=JSON.new()
	if j.parse(FileAccess.get_file_as_string(where))!=OK or typeof(j.data)!=TYPE_DICTIONARY:return {}
	var data: Dictionary=j.data
	if data.get("format")!="ch2_v14":return {}
	for field in ["position","flags","blueprints","paper_inventory","burned_knots","vines","canal_shades","respawn","beat","complete","tower_shaft_cleared","daytime","wall_lamp_shutter","school_dog_found","selected_tool","facing","elapsed"]:
		if not data.has(field):return {}
	if not (data.position is Array and data.position.size()==3 and data.respawn is Array and data.respawn.size()==3):return {}
	if not (data.flags is Dictionary and data.paper_inventory is Dictionary and data.blueprints is Array and data.burned_knots is Dictionary and data.vines is Dictionary and data.canal_shades is Array):return {}
	if data.canal_shades.size()!=2:return {}
	for stand in data.canal_shades:
		if not (stand is Dictionary and stand.has("angle") and stand.get("paper") is String):return {}
	for id in data.vines:
		if not (data.vines[id] is Dictionary and data.vines[id].has("length")):return {}
	return data

func restore(d: Dictionary) -> bool:
	if d.is_empty():return false
	reset()
	f=d.flags.duplicate()
	papers=d.paper_inventory.duplicate()
	# Older slots keep their own progress, including an empty green slot.
	fire_sheets=maxi(0,int(d.get("fire_sheets",int(has("light") and not has("swallow")))))
	if has("green") and not has("gf"):papers.green="绿叶纸"
	if fire_sheets>0 and not has("swallow"):papers.warm="火纸"
	learned=d.blueprints.duplicate()
	selected=clampi(int(d.selected_tool),1,5)
	complete=d.complete
	elapsed=float(d.elapsed)
	_is_daytime=d.daytime
	entered=has("inside")
	mist_done=d.tower_shaft_cleared
	if mist_done:plants.restore_shaft()
	elif has("launched"):plants.lift_lantern()
	plants.wall.set_open(d.wall_lamp_shutter)
	for id in d.burned_knots:
		if d.burned_knots[id] and plants.knots.has(id):plants.restore_burned(id)
	for id in d.vines:
		if plants.vines.has(id):
			var v=plants.vines[id]
			v.reset_vine(float(d.vines[id].length))
			v.curl_amount=float(d.vines[id].get("curl",0.))
	plants.ivy.reload(d.get("wall_ivy",{}))
	plants.notch.visible=has("tried")
	plants.sun.is_active=_is_daytime
	plants.paper.visible=not has("blueprint")
	for id in town.door:town.open(id,has(id),true)
	school.toggle_day(_is_daytime)
	if entered:school.invite()
	if d.school_dog_found:school.reveal(true)
	school.npcs.watch.carry_lantern(not has("watch"))
	canal.load_stands(d.canal_shades)
	canal_count=int(d.get("soaked_total",0))
	canal.sprig.visible=not has("harvest")
	last_safe=unpack_v(d.respawn)
	player.place(unpack_v(d.position)+Vector3.UP*.024,d.facing)
	player.watch.visible=has("watch") and not has("launched")
	player.fold_shade(not has("shade_closed"))
	town.set_stairs(has("ladder"),true)
	plants.restore_growth(has("home"))
	speech_left=0.
	cp_pending=0.
	update_objective()
	refresh()
	return true

func preset(beat: int):
	# A director jump restores only the prerequisites of the chosen scene. Its
	# interactions still run on the physics timeline, identical to manual play.
	reset()
	var d:=snapshot()
	var sets:=[[],["watch","plaza","mid"],["launched","shaft","leaf"],["home","heel","frog","green","gf","loft","bf","cross"],["blueprint","light","chimney","back","swallow","burned_Flight2","shutter"],["burned_Flight3","tried","burned_BellBack","dawn"],["yard","villager","mark"],["front","inside","dog","rear","footprint","bank"],["harvest","lotus","soaked","used_stand"]]
	for i in beat:
		for id in sets[i]:d.flags[id]=true
	d.position=pack_v(R.spawn(beat))
	d.respawn=d.position
	d.selected_tool=[1,1,2,3,4,4,4,5,5][beat-1]
	if beat>=2:d.paper_inventory.night="值夜灯"
	if beat>=3:
		d.paper_inventory.night="孔明灯（已放飞）"
		d.paper_inventory.ink="黑叶"
		d.tower_shaft_cleared=true
		d.flags["home"]=true
		for stem in ["Vine_CrossAlley","Vine_ChimneyBranch"]:
			d.vines[stem].length=plants.vines[stem].max_length
	if beat>=4:
		d.blueprints.append("纸蛙")
		d.paper_inventory.ink="黑纸蛙"
		d.paper_inventory.green="绿纸蛙"
		d.flags.light=true
		if beat==4:
			d.fire_sheets=1
			d.paper_inventory.warm="火纸"
	if beat>=5:
		d.blueprints.append("火燕")
		d.paper_inventory.warm="火燕"
		d.burned_knots.Flight2=true
		d.wall_lamp_shutter=true
		d.vines.Vine_Flight1.length=plants.vines.Vine_Flight1.min_length
	if beat>=6:
		d.daytime=true
		d.burned_knots.Flight3=true
		d.burned_knots.BellBack=true
		for id in ["Vine_CrossAlley","Vine_TowerCreep","Vine_LowLeaf","Vine_CanalBridge"]:
			d.vines[id].length=plants.vines[id].min_length
	if beat>=8:d.school_dog_found=true
	if beat==9:
		d.blueprints.append("荷叶")
		d.paper_inventory.reed_1="近处支架"
		d.paper_inventory.reed_2="高台支架"
		d.soaked_total=2
		for i in 2:
			d.canal_shades[i].paper="reed_"+str(i+1)
			d.canal_shades[i].angle=0
	restore(d)
