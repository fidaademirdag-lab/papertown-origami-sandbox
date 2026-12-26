extends Node
## Physical route player. Director bookmarks supply only the starting snapshot.
## Full QA starts at the unmodified front gate and uses NO bookmarks or teleports.
const R=preload("res://scripts/itinerary.gd")
const L=preload("res://scripts/landmarks.gd")
const C=preload("res://scripts/paper_craft.gd")
const Chapter=preload("res://scripts/chapter.gd")
const W=preload("res://scripts/walker.gd")
var game: Chapter
var walker:=W.new()
var steps: Array=[]
var playing:=false
var qa:=false
var autoplay:=false
var beat:=0
var step_no:=0
var remain:=0.
var limit:=0.
var frames:=0
var current: Array=[]
var failures: Array=[]
var assertions:=0
var log_lines:=PackedStringArray()
var best_cross:=1.
var cross_emitter:=false
var maximum_swing:=0.
var maximum_clapper:=0.
var base_water_angle:=0.
var min_fire:=1.0
var still:=""
var speed:=4.28
var along:=Vector3.FORWARD
var holds:=false
var proof: Dictionary={}
var signal_done:=false
var test_presets:=false
var restarted:=false
var use_through:=false
var foot_route: Array=[]
var doing_checkpoint:=false
signal arrived_at(shot: String)
signal completed(success: bool)
signal started_beat(number: int)

func bind(session: Chapter):
	game=session
	name="Journey"

func start(which:=1, continuous:=true, automated:=false, bookmark:=false):
	stop()
	qa=automated
	speed=4.28 if qa else 3.38
	autoplay=continuous
	beat=clampi(which,1,9)
	steps.clear()
	current=[]
	frames=0
	step_no=0
	walker.walked=0
	along=Vector3.FORWARD
	limit=0
	signal_done=false
	holds=false
	best_cross=1.
	cross_emitter=false
	maximum_swing=0.
	maximum_clapper=0.
	min_fire=1.0
	failures.clear()
	log_lines.clear()
	assertions=0
	proof.clear()
	base_water_angle=game.town.wheel.rotation.z
	game.directing=true
	if bookmark:game.preset(beat)
	elif beat==1:game.reset()
	playing=true
	if qa:_log("CH2 V4E | 60 Hz | CharacterBody3D | route from spawn | Godot "+Engine.get_version_info().string)
	for i in range(beat,(10 if continuous else beat+1)):
		section(i)

func stop():
	playing=false
	autoplay=false
	holds=false
	steps.clear()
	current=[]
	walker.active=false
	if game:game.directing=false

func _log(msg: String):
	log_lines.append(msg)
	print(msg)

func verify(ok: bool, reason: String, evidence="") -> bool:
	assertions+=1
	if ok:
		if qa:_log("PASS %03d  %s  %s" % [assertions,reason,str(evidence)])
	else:
		failures.append(reason)
		_log("FAIL %03d  %s  %s" % [assertions,reason,str(evidence)])
	return ok

func walk(pts: Array):
	steps.append(["walk",pts])

func key(id: String, wait_after:=.47):
	steps.append(["E",id])
	rest(wait_after)

func check(id: String):
	steps.append(["check",id])

func rest(duration: float):
	steps.append(["wait",duration])

func shot(id: String):
	steps.append(["view",id])

func wait_for(id: String, budget:=6.):
	steps.append(["until",id,budget])

func section(n: int):
	steps.append(["beat",n])
	rest(.29)
	match n:
		1:
			check("spawn")
			key("watch",1.35)
			walk(R.TOWN)
			shot("plaza")
			rest(1.25)
			check("plaza")
			walk(R.PLAZA)
			check("mid")
			shot("street")
			rest(1.4)
		2:
			walk(R.TO_HALL)
			check("barrier")
			key("launch",.08)
			wait_for("lantern",13.)
			check("lantern")
			walk([Vector3(-.80,7.60,-36.78)])
			key("leaf",.81)
			walk(R.TO_HOME)
		3:
			wait_for("home",6.)
			check("latch")
			rest(.68)
			walk(R.COTTAGE.slice(0,3)+[R.BY_BOOK])
			key("frog",.95)
			if not game.has("green"):
				walk([R.BY_POT])
				key("green")
			walk([R.BY_FIRE])
			key("hearth",.7)
			walk([R.BY_DESK])
			key("fold_green",.38)
			key("fold_black",.58)
			walk([L.MAT])
			shot("green")
			rest(.57)
			steps.append(["leap"])
			wait_for("loft",2.4)
			check("loft")
			walk(R.WEST)
			shot("alley")
			walk([L.FORK,L.EAST])
			wait_for("cross")
			check("cross")
		4:
			walk([Vector3(3.14,10.80,-39.29),R.ART])
			key("blueprint",1.24)
			if qa:
				# Optional climbing detour, with no pickup at the chimney.
				walk([Vector3(3.14,10.80,-39.29),R.ARCH,L.FORK])
				key("branch",.25)
				wait_for("chimney",9.)
				check("roof")
				key("return",.12)
				wait_for("back",9.)
				walk([R.ARCH,Vector3(3.14,10.80,-39.29),R.ART])
			key("fold_fire",.92)
			walk(R.AROUND)
			key("Flight2",.34)
			wait_for("Flight2")
			walk([R.LAMP])
			key("shutter",.29)
			wait_for("open")
			check("open")
			walk([R.TURN_2,R.PORCH_2])
			if qa:
				walk([Vector3(4.22,7.60,-34.89)])
				check("before_down")
				walk([R.PORCH_2])
				check("before_up")
		5:
			walk([Vector3(-.85,10.8,-34.89)]+R.STAIR_ROUTE)
			check("three")
			key("Flight3")
			wait_for("Flight3")
			walk(R.ASCENT.slice(0,6))
			check("four")
			walk([R.PORCH])
			check("five_steps")
			walk([R.WELL,R.TOP])
			check("thirteen_steps")
			walk([R.NE,R.PULL])
			key("pull",1.46)
			check("blocked")
			walk([R.NE,R.NW])
			key("BellBack",.18)
			wait_for("BellBack")
			walk([R.NE,R.PULL])
			key("pull",1.98)
			shot("dawn")
			rest(1.58)
			check("morning")
		6:
			walk([R.NE]+R.DESCENT)
			check("street")
			walk(R.TO_YARD)
			key("villager",2.49)
			walk(R.TO_MARK)
			key("mark",2.18)
		7:
			walk(R.SCHOOL)
			check("closed")
			key("front",.63)
			walk(R.CLASSROOM)
			check("inside")
			key("dog",1.64)
			shot("dog")
			rest(1.2)
			walk(R.CORRIDOR)
			key("rear",.59)
			walk(R.EAST_DOOR)
			check("exit")
			key("footprint",1.27)
			walk(R.BACK)
			check("bank")
		8:
			rest(1.9)
			check("shade0")
			walk(R.HARVEST)
			key("harvest",.39)
			for j in 2:
				key("fold_lotus",.42)
				key("soak",1.26)
			check("inventory")
			if qa:
				walk([R.LOW_STEP,R.HIGH])
				key("place")
				steps.append(["angle",-1])
				steps.append(["angle",-1])
				rest(2.05)
				check("gap")
				key("retrieve")
				walk([R.LOW_STEP,R.LOW])
			else:walk([R.LOW])
			key("place")
			key("turn",.41)
			key("turn",.43)
			rest(2.15)
			check("shade1")
			if qa:
				# Walk off beside the partial bridge and wait for the same water recovery as play mode.
				walk([Vector3(6.14,15.27,-84.92),Vector3(6.15,15.27,-85.87)])
				steps.append(["fall"])
				check("wet")
			walk([R.LOW_STEP,R.HIGH])
			key("place")
			if not qa:
				steps.append(["angle",-1])
				rest(.39)
				steps.append(["angle",-1])
			wait_for("linked")
			check("shade2")
			shot("canal")
			rest(1.15)
			if qa:
				key("retrieve")
				rest(1.22)
				check("removed")
				key("place")
				wait_for("linked")
				walk([R.LOW_STEP,L.NEAR,R.BRIDGE])
				steps.append(["fire_tip"])
				rest(1.65)
				check("fire_tip")
				wait_for("linked")
			else:walk([R.LOW_STEP,L.NEAR])
		9:
			wait_for("linked",8.)
			walk(R.CROSS)
			check("far")
			key("finish",.55)
			check("save")
			rest(1.20)

const Flight=preload("res://scripts/swallow_flight.gd")
func _test_shot(at:Vector3)->Dictionary:
	var a:=game.player.position+Vector3.UP*1.27
	var r:=a.distance_to(at)
	var dir:=a.direction_to(at+Vector3.UP*(Flight.DROP*r*r-Flight.LIFT*r))
	var data:=Flight.solve(game.plants,a,dir,a)
	Flight.launch(game.plants,data)
	game.selected=4
	return data

func _condition(id: String) -> bool:
	match id:
		"lantern":return game.has("shaft") and not game.plants.lantern.is_ascending and game.plants.ratio("Vine_CrossAlley")>.975
		"Flight2","Flight3","BellBack":return game.plants.knots[id].is_burned
		"open":return game.plants.ratio("Vine_Flight1")<.002 and game.town.flight1_blocker.collision_layer==0
		"linked":return game.canal.vine.get_growth_ratio()>.989
	return game.has(id) and game.player.action=="" and game.player.grounded

func tick(dt: float):
	if not playing or holds:return
	frames+=1
	var player:=game.player
	var e:=game.plants
	if e.lantern.is_ascending:
		best_cross=minf(best_cross,e.ratio("Vine_CrossAlley"))
		if e.vines.Vine_CrossAlley.active_light_ids.has("SkyLantern"):cross_emitter=true
	if e.bell_age>=0.:
		maximum_swing=maxf(maximum_swing,absf(e.town.bell.rotation.x))
		maximum_clapper=maxf(maximum_clapper,absf(e.town.clapper.rotation.x))
	if doing_checkpoint:
		var tip:=game.canal.vine
		min_fire=minf(min_fire,tip.get_growth_ratio())
		if "FireSwallow" in tip.active_light_ids:proof["fire"]=true
	if current.is_empty():
		if steps.is_empty():
			_finish()
			return
		current=steps.pop_front()
		step_no+=1
		remain=0.
		limit=15.
		match current[0]:
			"walk":
				walker.plan(current[1],player,speed)
				limit=99.
			"wait":remain=current[1]
			"until":limit=current[2]
			"fall":limit=3.25
	limit-=dt
	var done:=true
	match current[0]:
		"walk":
			if not walker.points.is_empty():
				var v: Vector3=walker.points[0]-player.global_position
				v.y=0.
				if v.length()>.28:along=v.normalized()
			walker.tick(dt,player)
			if walker.trouble!="":
				verify(false,"physical route beat "+str(beat),walker.trouble)
				_finish()
				return
			done=not walker.active
		"fall":
			player.drive(dt,Vector3.FORWARD,2.42)
			done=game.rescue_count>0
		_:
			player.drive(dt,Vector3.ZERO,0.)
			match current[0]:
				"beat":
					beat=current[1]
					_log("BEAT %d | %s | %s" % [beat,L.TITLES[beat-1],player.global_position])
					started_beat.emit(beat)
				"wait":
					remain-=dt
					done=remain<=0.
				"until":done=_condition(current[1])
				"leap":
					game.selected=2
					game.jump_or_tool(Vector3(-1,0,-.455).normalized(),true)
				"view":
					still=current[1]
					arrived_at.emit(still)
				"angle":
					var applied:=game.stand("turn",current[1])
					verify(applied,"Q / R from stand",game.active_stand())
				"fire_tip":
					doing_checkpoint=true
					game.selected=4
					var target:=game.canal.vine.tip_world_position+Vector3.UP*.14
					var shot:=_test_shot(target)
					verify(is_instance_valid(game.plants.lit_shot),"launched at canal tip",shot.part)
				"E":
					var want: String=current[1]
					game.refresh()
					var found: String=game.focus.get("id","")
					var result:=false
					if found=="turn" and want=="retrieve":
						game.selected=5
						game.jump_or_tool(along,false)
						result=game.last_result==want
					elif want in ["Flight2","Flight3","BellBack"]:
						var hit:=_test_shot(e.knots[want].global_position)
						result=hit.target==want and is_instance_valid(e.lit_shot)
						if not result:_log("HIT "+str(hit))
					elif found==want:result=game.interact()
					if not verify(result,"action "+want,player.global_position if result else [player.global_position,"focus",found,"options",game.near_ids,"goal",game.goal_key]):
						_finish()
						return
				"check":_checks(current[1])
	if limit<=0:
		verify(false,"timeout beat "+str(beat),[current,player.global_position,game.speech,game.goal_key])
		_finish()
		return
	if done:current=[]

func _checks(id: String):
	var a:=game.player
	var e:=game.plants
	var t:=game.town
	var b:=game.canal
	var link:=b.vine.get_growth_ratio()
	var pos:=a.global_position
	var world:=a.get_world_3d()
	match id:
		"spawn":
			verify(pos.distance_to(L.GATE)<.12 and a.grounded,"gate spawn",pos)
			verify(is_equal_approx(a.capsule.height,1.60) and a.rig.get_bone_count()>60 and a.anim.has_animation("Chloe_Jump_Air"),"rig, height, clips",[a.capsule.height,a.rig.get_bone_count(),a.anim.get_animation_list().size()])
			verify(t.ramps==9 and t.stairs>=14 and not t.first("V01_").visible and t.bell.global_position.is_equal_approx(L.YOKE) and t.clapper.global_position.is_equal_approx(L.YOKE),"GLB ramps, visual risers, hidden preview, yoke")
			verify(not t.colliders.has(str(t.bell.name)) and not t.colliders.has(str(t.clapper.name)),"no static swinging collider")
		"plaza":
			verify(game.has("plaza") and absf(pos.y-5.1)<.11,"gate slope to fountain",pos)
			var p:=Vector3(.48,7.69,1.84)
			var h:=C.cast(p,L.TOWER_ORIGIN+Vector3.UP*4,world)
			var top:=C.cast(p,L.YOKE-Vector3.UP*.7,world)
			verify(not h.is_empty() and "H_C02" in str(h.collider.name),"H_C02 covers low tower",h.get("collider",""))
			verify(top.is_empty() or not "H_C02" in str(top.collider.name),"upper belfry above roofs",top.get("collider",""))
		"mid":verify(absf(pos.y-7.6)<.09 and game.has("mid"),"flanking stair ascent",pos)
		"barrier":
			verify(not e.low_leaf.visible and not game.act("leaf"),"unlit tower has no leaf or ring")
			verify(t.flight1_blocker.collision_layer==1 and e.ratio("Vine_Flight1")>.47,"Flight1 blocked before shutter")
			verify(not e.cross_vine.visible and not e.branch.visible and not e.door_shoot.visible and not t.door.home.open and t.door.home.block.collision_layer==19,"no bridge, no open door during fog")
			verify(game.papers.get("night")=="值夜灯" and a.watch.visible,"received lamp only once")
		"lantern":
			verify(e.low_leaf.visible,"ripe leaf after fog clears")
			verify(e.fog.cleared_count==6 and e.ink_cleared and game.has("shaft"),"six shaft layers cleared by sky light",e.fog.cleared_count)
			verify(best_cross<.001 and e.ratio("Vine_CrossAlley")>.97 and e.cross_vine.visible,"alley grows out only after clearing the shaft",[best_cross,e.ratio("Vine_CrossAlley")])
			verify(t.flight1_blocker.collision_layer==1 and e.lantern.position.y>L.YOKE.y,"lantern passes circular opening; first stair still blocked",e.lantern.global_position)
		"latch":verify(t.door.home.open and e.bent_latch and t.door.home.block.collision_layer==0 and not t.stairs_down,"branch opens oak door, stair stowed")
		"loft":verify(game.has("heel") and game.has("gf") and pos.distance_to(L.LOFT)<1.2,"heel and physics jump",pos)
		"cross":
			verify(pos.distance_to(L.EAST)<.23 and a.grounded,"walked to east arch",pos)
			var h:=C.cast(Vector3(6.27,11.44,-38.94),Vector3(6.27,9.7,-38.94),world,8)
			verify(not h.is_empty(),"cross-alley walkable span")
		"roof":
			verify(game.fire_sheets==1 and game.focus.get("id")=="return" and not game.act("hearth"),"no roof pickup, hearth stock unchanged")
		"open":
			verify((not qa or game.has("back")) and game.papers.get("warm")=="火燕" and game.fire_sheets==0,"one fireplace sheet folded, climb optional")
			verify(e.knots.Flight2.is_burned and e.wall.is_open and t.flight1_blocker.collision_layer==0 and "Tower2F_WallLamp" in e.vines.Vine_Flight1.active_light_ids,"lamp ray opened downstairs",e.ratio("Vine_Flight1"))
		"before_down":verify(pos.y<7.75 and not game._is_daytime,"before bell descend on normal stairs",pos)
		"before_up":verify(pos.y>=10.68 and a.grounded,"before bell continuous return up",pos)
		"three":verify(absf(pos.y-14.)<.13,"Flight2 to eastern balcony",pos)
		"four":verify(absf(pos.y-17.2)<.12 and e.knots.Flight3.is_burned,"Flight3 and west gallery",pos)
		"five_steps":verify(absf(pos.y-18.2)<.14,"5 exterior treads",pos)
		"thirteen_steps":verify(absf(pos.y-20.80)<.115 and a.grounded,"south door, 13 interior treads and north exit",pos)
		"blocked":
			verify(e.notch.visible and not game._is_daytime and not e.knots.BellBack.is_burned and e.wall.is_open,"blocked trial, no progress reset")
			var src:=Vector3(3.12,22.05,-37.04)
			var trace:=Flight.solve(e,src,src.direction_to(L.CLAPPER),src)
			verify(trace.target=="" and trace.part=="Bell","bronze mesh blocks frontal swallow",trace.part)
		"morning":
			verify(game._is_daytime and e.sun.is_active and maximum_swing>.25 and maximum_clapper>.30,"dawn and both pivots swing",[maximum_swing,maximum_clapper])
			verify(e.ratio("Vine_CrossAlley")<.20 and e.ratio("Vine_TowerCreep")<.20 and "MorningSunlightStrong" in e.vines.Vine_CrossAlley.active_light_ids,"sunlit black stems",[e.ratio("Vine_CrossAlley"),e.ratio("Vine_TowerCreep")])
			var v=e.vines.Vine_UnderPorchEave
			var shadow:=C.cast(v.tip_world_position+L.SUN.normalized()*.08,v.tip_world_position+L.SUN*20.,world)
			verify(v.get_growth_ratio()>.8 and not v.is_lit and not shadow.is_empty() and "C01_13" in str(shadow.collider.name),"true porch shade",[shadow.get("collider",""),v.get_growth_ratio()])
			verify(is_equal_approx(e.ratio("Vine_CottageGreen"),1.) and is_equal_approx(e.ratio("Vine_CanalGreen"),1.),"green vines unchanged")
			verify(e.ratio("Vine_Flight1")<.20 and e.wall.is_open,"unlocked return in sun",e.vines.Vine_Flight1.active_light_ids)
		"street":verify(game._is_daytime and pos.y<7.75 and a.grounded,"walk down 4B, 4A, 3, 2 and 1",pos)

		"closed":verify(t.door.front.block.collision_layer!=0 and game.has("mark") and pos.y>11.06,"Mark, exterior steps, closed door collider")
		"inside":
			verify(t.door.front.block.collision_layer==0 and game.entered and pos.z< -58.13 and game.school.desk_count==6,"inside hollow classroom with six desks",pos)
			var h:=C.cast(Vector3(-8.21,12.17,-59),Vector3(-8.21,12.17,-56),world,1)
			verify(h.is_empty(),"unobstructed front opening",h.get("collider",""))
		"exit":
			verify(game.school.resolved and game.school.packet.visible and game.school.dog.visible,"Corner emerged with snack bag")
			verify(t.door.rear.block.collision_layer==0 and pos.x>2.52 and absf(pos.z+64.89)<.38,"exit rear corridor under stone arch",pos)
		"bank":
			verify(game.has("footprint") and game.has("bank") and pos.y>15.1 and a.grounded,"follow heel, back gate and BackPath",pos)
			verify(absf(t.wheel.rotation.z-base_water_angle)>.003,"ambient water wheel moving")
		"shade0":
			verify(link>.18 and link<.43 and b.vine.lookahead_lit and not b.vine.is_lit,"stops at natural leaf shadow edge",[link,b.vine.tip_world_position])
			var h:=C.cast(Vector3(5.26,15.3,-86.67),Vector3(5.26,15.3,-86.67)+L.SUN*10.,world,2)
			verify(not h.is_empty() and h.collider==b.natural_body,"natural shade collider",h.get("collider",""))
			verify(C.cast(Vector3(5.26,16.,-88.45),Vector3(5.26,14.31,-88.45),world,1).is_empty(),"broken span has no floor")
		"inventory":
			verify(game.canal_count==2 and game.papers.reed_1=="浸水荷叶" and game.papers.reed_2=="浸水荷叶" and is_equal_approx(b.dip.scale.x,2.4),"two folded, soaked leaves expanded to 2.4x")
		"gap":verify(link<.42 and b.stands[1].paper!="" and b.stands[0].paper=="","far shade alone still leaves a sunlit gap",link)
		"shade1":verify(link>.57 and link<.88 and b.vine.lookahead_lit,"near shadow grows only to middle",link)
		"wet":verify(game.rescue_count==1 and pos.distance_to(L.NEAR)<.32 and b.stands[0].paper!="" and game.ready_leaf()!="","water recovery retains paper and stand",pos)
		"shade2":
			verify(link>.96 and not b.vine.is_lit and b.vine.enable_bridge_collision,"full physical bridge after shade",link)
			var areas: Dictionary={}
			var gap_count:=0
			for j in 52:
				var a0:=Vector3(5.26,15.287,-85.85-j*.10)
				var h:=C.cast(a0+L.SUN.normalized()*.08,a0+L.SUN*19.,world,2)
				if h.is_empty():gap_count+=1
				else:areas[str(h.collider.name)]=true
			verify(gap_count==0 and areas.has("LowShadeOccluder") and areas.has("HighShadeOccluder") and areas.has(str(b.natural_body.name)),"continuous sampled shadow",areas.keys())
			verify(not C.cast(Vector3(5.26,16.,-88.45),Vector3(5.26,14.31,-88.45),world,8).is_empty(),"walkable vine fills the real gap")
		"removed":verify(link<.85 and link>.5,"remove far shade, bridge recoils",link)
		"fire_tip":
			verify(proof.get("fire",false) and min_fire<.966 and e.ratio("Vine_CanalGreen")==1.,"personal fire ray recoils bridge but preserves green",min_fire)
			doing_checkpoint=false
		"far":
			verify(game.has("far") and pos.z< -93 and a.grounded,"walk to mountain shore",pos)
			if qa and not test_presets:verify(game.rescue_count==1,"one deliberate water fall, no other rescue",game.rescue_count)
		"save":
			if not qa:return
			var d:=game.parse_save(game.save_path())
			verify(not d.is_empty() and d.get("complete",false) and d.get("bank")=="far","chapter JSON exists and parses",ProjectSettings.globalize_path(game.save_path()))
			if not d.is_empty():
				verify(d.tower_shaft_cleared and d.daytime and d.wall_lamp_shutter and d.clapper_free and d.school_dog_found and d.paper_inventory.get("warm")=="火燕" and d.canal_shades.size()==2 and d.vines.Vine_CanalBridge.ratio>=.92 and d.blueprints.has("纸蛙") and d.blueprints.has("火燕"),"snapshot preserves story and usable light paper")
				var copy:=FileAccess.open("res://verification/ch2_v14_state.json",FileAccess.WRITE)
				copy.store_string(JSON.stringify(d,"  ",true,true))
				copy.close()
			if test_presets:
				verify(walker.walked>9.0 and game.rescue_count==0,"local far-bank walk without falling",walker.walked)
			else:
				verify(walker.walked>235. and frames>4400,"continuous walk distance and physics ticks",[walker.walked,frames])

func _finish():
	if signal_done:return
	signal_done=true
	playing=false
	var ok:=failures.is_empty()
	if qa:
		_log("RESULT | assertions=%d | failed=%d | walk=%.2fm | physics_ticks=%d" % [assertions,failures.size(),walker.walked,frames])
		if not test_presets and ok:_log("ALL_CH2_V4E_ASSERTIONS_PASSED")
		var report:=FileAccess.open("res://verification/"+("bookmarks" if test_presets else "journey")+".txt",FileAccess.WRITE)
		report.store_string("\n".join(log_lines)+"\n")
		report.close()
	if not ok:
		game.say("","演绎中断  ·  "+str(failures[0]))
	completed.emit(ok)
