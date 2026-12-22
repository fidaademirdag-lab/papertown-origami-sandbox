extends Node
## In-engine, variable-frame-rate acceptance run. Use the real ceremony, actor,
## controls, physics sensors and save path, with a separate test journal.
const Compiler := preload("res://scripts/ai_soul_compiler.gd")
const Codex := preload("res://scripts/codex_store.gd")
const Guides := preload("res://scripts/origami_guides.gd")
const OUT := "res://qa_shots/m2/"
const RES := Vector2i(1920,1080)
const LIVE := ["crooked_plane","mixed_tank","artisan_robot","freeform_fire_dragon"]
const CASES := ["crooked_plane","simple_plane","artisan_swallow","artisan_frog","mixed_tank","artisan_robot","water_boat","crooked_tank","freeform_fire_dragon"]
const GUIDES := {"simple_plane":0,"artisan_swallow":4,"artisan_frog":5,"water_boat":2}
const SHOTS := {
	"crooked_plane":"03_crooked_plane_flight","artisan_swallow":"04_artisan_swallow_lighthouse",
	"artisan_frog":"05_artisan_frog_chime","mixed_tank":"06_tank_cannon_blast",
	"artisan_robot":"07_robot_push_switch","water_boat":"08_water_boat_creek",
	"freeform_fire_dragon":"10_freeform_fire_dragon"
}
const ErrorCounter := preload("res://scripts/qa_runtime_log.gd")

var desk: Node
var game: Node
var offline := false
var failures: Array[String] = []
var shots: Array[String] = []
var samples := {}
var _errors := ErrorCounter.new()
var _start_ms := 0
var _last_live := -10000
var _done := false
var _cache_checks := 0
var _state_ids := {}
var _restores := 0
var _controls := {}
var _art_checks := {}
var _audio_checks := {}
var _check_count := 0
var _inspection := ""

func _check(ok: bool,reason: String) -> void:
	_check_count += 1
	if not ok and not reason in failures:
		failures.append(reason)
		print("M2_CHECK_FAILED ",reason)

func _process(_dt: float) -> void:
	if _start_ms>0 and not _done and Time.get_ticks_msec()-_start_ms>145000:
		_check(false,"Arena acceptance watchdog")
		_finish()
	if not _inspection.is_empty() and is_instance_valid(game.actor):
		_inspection_pose(_inspection,game.actor,desk.camera)

func _inspection_pose(id: String, a: Node3D, camera: Camera3D) -> void:
	# A single front three-quarter frame reveals both eyes and the far oar
	# hidden by the chase view. Physics and rig animation keep running.
	var offset: Vector3
	var aim := Vector3.UP*.04
	match id:
		"crooked_plane": offset = Vector3(1.04,1.07,-1.31)
		"water_boat":
			offset = Vector3(-.19,1.53,-1.23)
			aim.y = .135
		"freeform_fire_dragon":
			offset = Vector3(1.56,1.28,-1.19)
			aim = Vector3(0.,.07,-.21)
		_: return
	camera.position = a.to_global(offset)
	camera.look_at(a.global_position+aim,Vector3.UP)

func _shot(name_tag: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image==null or image.is_empty():
		_check(false,"GPU readback "+name_tag)
		return
	var filename := name_tag+".png"
	_check(image.get_size()==RES,"Resolution "+name_tag)
	_check(image.save_png(OUT+filename)==OK,"Write "+name_tag)
	var read := Image.load_from_file(OUT+filename)
	if read==null or read.get_size()!=RES:
		_check(false,"PNG verification "+name_tag)
		return
	var extrema := Vector2(1.,0.)
	for y in range(20,1080,37):
		for x in range(16,1920,37):
			var light := read.get_pixel(x,y).get_luminance()
			extrema = Vector2(minf(extrema.x,light),maxf(extrema.y,light))
	_check(extrema.y-extrema.x>.24,"Blank frame "+name_tag)
	shots.append(filename)

func _freeform_parts(dragon: bool) -> void:
	# Both specimens go through the ordinary solver, mesh builder and tray.
	# No preset name, geometry score or desired soul is passed to the studio.
	var body := Guides._hull()
	var wings := Guides._barrel()
	if dragon:
		body = [
			Guides._fold("折出龙脊",-.39,0.,0.,0.,true),
			Guides._fold("收腰",-.195,0.,0.,0.,true),
			Guides._fold("尖吻",-.0975,-.39,0.,-.2925,true),
			Guides._fold("长尾",-.0975,.39,.066,.325,true),
		]
		wings = [
			Guides._fold("对折翼背",0.,-.39,0.,.39),
			Guides._fold("后掠双翼",-.39,0.,-.2016,.3338,true),
			Guides._slit("剪开翼膜",.39,.18),
			Guides._fold("左翼叉",-.012,.39,-.194,.13),
			Guides._fold("右翼叉",.012,.39,.194,.13),
			Guides._fold("左翼衬",-.012,.39,-.194,.13),
			Guides._fold("右翼衬",.012,.39,.194,.13),
		]
	else:
		# A crushed left shoulder, a missing fold and an off-centre barrel.
		body = body.slice(0,3)
		body.append(Guides._fold("歪掉的挡板",-.195,-.27,.135,-.045))
		wings = wings.slice(0,3)
	desk.tray.clear()
	for i in 2:
		desk.sheet.reset_sheet("cardstock" if i==0 else "fire")
		var steps: Array = body if i==0 else wings
		for step: Dictionary in steps:
			var ok: bool = desk.sheet.cut_segment(step.a,step.b) if step.action=="cut" else \
				desk.sheet.commit_fold(step.a,step.b,1. if dragon else .23,step.mirror,step.grip)
			_check(ok,"Freeform fold "+step.text)
		var pose := {"position":Vector3.ZERO,"yaw":0.,"tilt":0,"scale":.84 if dragon else .74}
		if dragon:
			pose.tilt = 10
		if i==1:
			pose.position = Vector3(0.,0.,.006) if dragon else Vector3(-.115,0.,-.30)
			pose.scale = 1. if dragon else .87
			pose.tilt = 12 if dragon else 28
			pose.yaw = 0. if dragon else 48.
		desk.tray._add(desk.sheet.snapshot(),pose)
	desk.tray.locked = desk.tray._seat(1,[0])
	_check(desk.tray.locked,"Physical contact between freeform parts")

func _build(id: String) -> void:
	desk.action("fresh")
	desk.action("fire")
	if id=="crooked_plane":
		for pair in [[Vector2(-.39,-.39),Vector2(-.003234,-.094828)],
				[Vector2(.39,-.39),Vector2(.276358,.19436)],[Vector2(-.39,.39),Vector2(.360266,-.117111)]]:
			_check(desk.begin_gesture(pair[0],true),"Free grab")
			desk.move_gesture(pair[1],true)
			desk.release_gesture()
			while desk.commit_left>0. or desk.iron_left>0.:
				await get_tree().process_frame
	elif id in ["freeform_fire_dragon","crooked_tank"]:
		_freeform_parts(id=="freeform_fire_dragon")
		desk._set_tool("assemble")
	elif GUIDES.has(id):
		desk.select_guide(GUIDES[id])
		var plan: Array = desk.catalog[GUIDES[id]].steps
		for i in plan.size():
			var g: Dictionary = plan[i]
			# Replay the same gestures as a beginner with a 5 cm aiming error.
			var jitter := Vector2(.037,.032) if i==0 else Vector2.ZERO
			_check(desk.begin_gesture(g.a+jitter),"Guide grab "+id)
			desk.move_gesture(g.b+jitter)
			desk.release_gesture()
			while desk.commit_left>0.:
				await get_tree().process_frame
			_check(desk.step==i+1,"Guide progress "+id+" "+str(i))
	else:
		desk.action("kit_tank" if id=="mixed_tank" else "kit_robot")
	while desk.iron_left>0.:
		await get_tree().process_frame
	desk.refresh()
	await RenderingServer.frame_post_draw

func _at_photo(id: String,a: Node,goal_age: float) -> bool:
	match id:
		"crooked_plane": return a.age>.79
		"artisan_swallow": return a.thermal and goal_age>=.017
		"artisan_frog": return a.double_jumps>0 and goal_age>=0.
		"mixed_tank": return goal_age>.025
		"artisan_robot": return goal_age>.94
		"water_boat": return a.position.z< -4.45
		"freeform_fire_dragon":
			return a.shots>0 and a._rope.get_child_count()>0 and a.position.y>.35 and \
				a._rope.get_child(0).global_position.distance_to(a.art.muzzle.global_position)>.43
	return false

func _verify_art(id: String, a: Node) -> void:
	var art: Node = a.art
	match id:
		"crooked_plane":
			_art_checks.no_basket = art.find_child("OctagonalLanternBasket",true,false)==null
			_check(_art_checks.no_basket and art._eyes.size()==2,"Flying eye cards without lantern skirt")
			for eye in art._eyes:
				var ink: StandardMaterial3D = eye.get_child(0).material_override
				_check(not ink.emission_enabled and ink.metallic_specular<=.1,"Matte eye stock")
			# Exercise the regression even when the live artist chose another action.
			var glow: Node = art
			if a.soul.action!="LIGHT_AURA":
				glow = art.get_script().new()
				glow.visible = false
				add_child(glow)
				var alternate: Dictionary = a.soul.duplicate(true)
				alternate.action = "LIGHT_AURA"
				glow.setup(game._nodes,desk.stats,alternate)
			var light := glow.find_child("WarmAura",true,false) as OmniLight3D
			_art_checks.belly_light = light!=null and is_equal_approx(light.light_energy,1.05) and \
				is_equal_approx(light.omni_range,3.2) and light.position.is_equal_approx(Vector3(0,-.1,.08)) and \
				glow.find_child("EmberMotes",true,false)!=null and glow.find_child("OctagonalLanternBasket",true,false)==null
			_check(_art_checks.belly_light,"Belly light and ember motes")
			if glow!=art:
				glow.queue_free()
		"artisan_swallow","artisan_frog":
			var strips: int = art._ribbon.get_surface_count()
			_art_checks[id+"_ribbon_planes"] = strips
			_check(strips>=4 if id=="artisan_swallow" else strips>=2,"Crossed ribbon "+id)
			_check(art._fibers!=null and art._fibers.emitting,"Golden fibers "+id)
		"water_boat":
			var seats := []
			for i in 2:
				var at: Vector3 = art._fins[i].position
				var side := float(i*2-1)
				var top: Vector3 = art._socket_point(at)
				var lip: Vector3 = art._socket_point(at+Vector3.RIGHT*side*.019)
				_check(at.x*side>0. and absf(at.z-art._size.z*.12)<.0001 and at.distance_to(top)<.003 and
					absf(lip.x-at.x-side*.019)<.0001 and absf(lip.z-at.z)<.0001,"Rooted paddle "+str(i))
				seats.append(snappedf(at.distance_to(top)*1000.,.01))
			_art_checks.fin_surface_depth_mm = seats
		"freeform_fire_dragon":
			_check(a.position.y>.35 and absf(a.position.x)<1.7 and a.position.z< -3.9,"Dragon over creek")
			_art_checks.ember_snout = is_instance_valid(art.muzzle) and art.muzzle.name=="EmberBreath" and \
				art.muzzle.position.is_equal_approx(art._tip) and art.muzzle.has_node("EmberMotes") and art._barrel==null
			var ball: Node = a._rope.get_child(0) if a._rope.get_child_count()>0 else null
			_art_checks.fireball_in_frame = ball!=null and ball.fire and ball.has_node("BreathTrail") and \
				not a.controlled and a.position.z< -4.2 and ball.global_position.z<art.muzzle.global_position.z
			_check(_art_checks.ember_snout and _art_checks.fireball_in_frame,"Autonomous fireball from the folded snout")

func _verify_freedom(id: String, stats: Dictionary, states: Array) -> void:
	var base := Compiler.compile_local(stats,Compiler.summarize(states))
	var proposal := Compiler.parse_response(JSON.stringify({"archetype":"dragon","locomotion":"GLIDE",
		"action":"SHOOT_PELLET","living_parts":["paper_eyes","paper_wings","paper_eyes","glitter"],
		"quirk":"none","name":"炽翼纸飞龙","commentary":"飞过弯弯的小溪，纸翼尖上的一星火，悄悄烘干了小鱼寄来的信。",
		"power":99,"lift":99,"jump":99,"cannon_impulse":99,"buff_multiplier":99}))
	var resolved := Compiler._coherent(base,proposal,stats)
	_check(resolved.archetype=="dragon" and resolved.locomotion=="GLIDE" and resolved.action=="SHOOT_PELLET"
		and resolved.living_parts==["paper_eyes","paper_wings"] and resolved.ai_commentary_used,"Independent creative choices "+id)
	for key in ["power","lift","jump","cannon_impulse","buff_multiplier"]:
		_check(resolved[key]==base[key],"Local-only strength "+key)
	proposal.merge({"archetype":"spinner","locomotion":"SPIN_WHIRL","action":"SHOOT_PELLET","commentary":"短"},true)
	resolved = Compiler._coherent(base,proposal,stats)
	_check(resolved.locomotion=="SPIN_WHIRL" and resolved.action=="SHOOT_PELLET" and not resolved.ai_commentary_used,"Helicopter and commentary fallback")
	if id=="crooked_tank":
		_check(resolved.quirk==base.quirk and resolved.quirk in ["wobble_left","wobble_right"],"Preserve asymmetry quirk")
	proposal.locomotion = "FLOAT_SWIM"
	var dart := stats.duplicate(true)
	dart.merge({"part_count":1,"material_mix":{"fire":.8},"aero":.55},true)
	_check(Compiler._coherent(base,proposal,dart).locomotion=="GLIDE" and
		Compiler._coherent(base,proposal,stats).locomotion=="FLOAT_SWIM","Single-sheet anti-swim boundary")

func _verify_local_voice(id: String,stats: Dictionary,states: Array) -> void:
	var words := {"artisan_frog":"后腿","artisan_robot":"纸靴","water_boat":"船舷","mixed_tank":"炮管"}
	if not words.has(id):
		return
	var parts := Compiler.summarize(states)
	var normal := Compiler.compile_local(stats,parts)
	var uneven := stats.duplicate(true)
	uneven.craft_tier = "quirky"
	var quirky := Compiler.compile_local(uneven,parts)
	_check(quirky.commentary!=normal.commentary and quirky.commentary.contains(words[id]),"Local commentary "+id)
	if id=="mixed_tank":
		uneven.craft_tier = "clean"
		uneven.symmetry = .65
		_check(Compiler.compile_local(uneven,parts).name=="炽焰纸铁牛","Clean tank symmetry boundary")
		uneven.symmetry = .649
		_check(Compiler.compile_local(uneven,parts).name=="歪炮纸铁牛","Crooked tank symmetry boundary")

func _verify_controls(id: String) -> void:
	var medals: Dictionary = game.codex.achievements.duplicate()
	var original: Node = game.actor
	var key: String = game.soul.structure_id
	game.handle_key(KEY_G)
	var fresh: Node = game.actor
	var yard: Node = game.arena
	var reset: bool = fresh!=original and fresh.age==0. and game.soul.structure_id==key and \
		game.codex.achievements==medals and not true in yard.objectives.values() and \
		yard.crate.position.is_equal_approx(yard.CRATE_HOME) and yard.blocks_displaced==0
	for i in yard.blocks.size():
		reset = reset and yard.blocks[i].position.is_equal_approx(yard._homes[i]) and yard.blocks[i].linear_velocity.is_zero_approx()
	_check(reset,"Relaunch geometry, physics and seals "+id)
	fresh.pilot_enabled = true
	game.handle_key(KEY_F if id=="freeform_fire_dragon" else KEY_SPACE)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ok: bool = fresh.controlled
	match id:
		"mixed_tank":
			ok = ok and fresh.shots==1 and fresh._trajectory.visible and fresh._trajectory_mesh.get_surface_count()>0
			game.hud.command.emit("relaunch")
			ok = ok and game.actor!=fresh and game.actor.shots==0 and game.actor._rope.get_child_count()==0
		"artisan_frog":
			ok = ok and fresh._charge>0. and fresh._trajectory.visible and fresh._trajectory_mesh.get_surface_count()>0
			await get_tree().create_timer(.29).timeout
			ok = ok and fresh._jumping and fresh.velocity.y>0.
		"artisan_swallow":
			ok = ok and fresh._flap_speed>1.5 and fresh.velocity.y>2.3 and fresh.art._wing_impulse>0.
		"freeform_fire_dragon":
			ok = ok and fresh._flap_speed>1.5 and fresh.shots==1 and fresh._rope.get_child_count()==1 and \
				fresh._rope.get_child(0).fire and fresh._trajectory.visible
	_controls[id] = reset and ok
	_check(ok,"Manual action and preview "+id)

func _verify_desk() -> void:
	var audio: Node = desk.audio
	_check(not desk.ui._crafted and desk.ui._data.instruction.is_empty(),"Quiet blank QA desk")
	_check(desk.ACTIONS.get(KEY_H)=="view" and not desk.ACTIONS.has(KEY_V),"H resets desk orbit")
	for kind in ["water","cardstock","fire"]:
		desk.action(kind)
		var pitch: float = {"water":1.12,"cardstock":.84,"fire":1.02}[kind]
		_check(is_equal_approx(audio._material_pitch,pitch) and is_equal_approx(audio._material_gain,1.5 if kind=="cardstock" else 0.),"Paper sound "+kind)
	_check(audio.CHIME_PITCHES.size()==8 and audio._creek.playing and audio._wind.playing and
		audio._creek.stream.loop and audio._wind.stream.loop,"Live looping soundscape")
	desk._hover_at(Vector2.ZERO)
	var voice: int = audio._next_voice
	desk._hover_at(Vector2(-.39,-.39))
	_check(audio._next_voice!=voice and audio._hover_cooldown>.21 and
		is_equal_approx(audio._voices[voice].volume_db,-25.),"Corner brush")
	voice = audio._next_voice
	desk._hover_at(Vector2(.39,-.39))
	_check(audio._next_voice==voice,"Corner throttle")
	desk._clear_hover()

func _sample(id: String) -> void:
	await _build(id)
	_check(desk.ui._crafted,"Breathing invitation "+id)
	game.force_local = offline or not id in LIVE
	if not game.force_local:
		var gap := Time.get_ticks_msec()-_last_live
		if gap<2200:
			await get_tree().create_timer((2200-gap)*.001).timeout
	desk.action("awaken")
	var deadline := Time.get_ticks_msec()+15500
	var ceremony := false
	while game.mode=="breath" and Time.get_ticks_msec()<deadline:
		if id=="crooked_plane" and not ceremony and game.ceremony_time>.62:
			ceremony = true
			await _shot("02_awakening_ceremony_ai")
		await get_tree().process_frame
	if not game.force_local:
		_last_live = Time.get_ticks_msec()
	if game.mode!="play":
		_check(false,"No launch "+id)
		game.command("recall")
		await get_tree().create_timer(.45).timeout
		return
	var a: Node = game.actor
	var world: Node = game.arena
	var soul: Dictionary = game.soul
	var stats: Dictionary = desk.stats
	var start := Time.get_ticks_msec()
	var frames := Engine.get_frames_drawn()
	var goal_time := -1.
	var photographed := not SHOTS.has(id)
	var settled := -1.
	var oar_wait := 0.
	var strokes := 0
	while a.age<7.2:
		if id=="water_boat":
			if a._oar_wait>oar_wait:
				var voice: AudioStreamPlayer = desk.audio._voices[desk.audio._next_voice-1]
				if voice.playing and voice.stream.resource_path.get_file().begins_with("sfx_oar_stroke_") and \
						is_equal_approx(voice.volume_db,-15.5) and voice.pitch_scale>=.949 and voice.pitch_scale<=1.051:
					strokes+=1
			oar_wait = a._oar_wait
		if goal_time<0. and true in world.objectives.values():
			goal_time = a.age
			if id=="freeform_fire_dragon" and world.objectives.lighthouse_lit:
				_art_checks.dragon_z_at_ignition = snappedf(a.position.z,.001)
		var goal_age: float = a.age-goal_time if goal_time>=0. else -1.
		if not photographed and (_at_photo(id,a,goal_age) or a.age>6.6):
			_verify_art(id,a)
			_inspection = id
			await _shot(SHOTS[id])
			_inspection = ""
			photographed = true
		if a.finished and settled<0.:
			settled = a.age
		if settled>=0. and a.age-settled>.19 and photographed:
			break
		await get_tree().process_frame
	var fps := (Engine.get_frames_drawn()-frames)*1000./maxi(1,Time.get_ticks_msec()-start)
	var goals: Dictionary = world.objectives.duplicate()
	if id=="water_boat":
		_audio_checks.oar_strokes = strokes
		_check(strokes>=2,"Repeated oar strokes in the creek")
	var record := {
		"ai_used":soul.ai_used,"ai_latency_ms":soul.ai_latency_ms,"snapshot_bytes":soul.snapshot_bytes,
		"ai_commentary_used":soul.ai_commentary_used,"commentary":soul.commentary,
		"cannon_impulse":soul.cannon_impulse,"power":soul.power,"lift":soul.lift,"jump":soul.jump,
		"material_mix":stats.material_mix,"aero":stats.aero,
		"soul_name":soul.name,"archetype":soul.archetype,"locomotion":soul.locomotion,
		"action":soul.action,"living_parts":soul.living_parts,"quirk":soul.quirk,
		"craft_tier":stats.craft_tier,"tier_name":stats.tier_name,"symmetry":stats.symmetry,
		"fold_count":stats.fold_count,"cut_count":stats.cut_count,"part_count":stats.part_count,
		"flight_distance_m":snappedf(a.distance_m,.001),"yaw_drift_deg":snappedf(a.yaw_drift,.01),
		"lateral_drift_m":snappedf(a.lateral_drift,.001),"max_height_m":snappedf(a.max_height,.001),
		"blocks_displaced":world.blocks_displaced,"objective_cleared":true in goals.values(),
		"objectives":goals,"ripples":world.ripple_count,"thermal":a.thermal,"shots":a.shots,
		"double_jumps":a.double_jumps,"pushes":a.pushes,"fps":snappedf(fps,.1),
		"run_seconds":snappedf(a.age,.01),"buff_multiplier":soul.buff_multiplier
	}
	record.merge(goals)
	samples[id] = record
	_state_ids[id] = soul.structure_id
	_verify(id,record)
	print("M2_RUN ",id," ",soul.locomotion," ai=",soul.ai_used," ms=",soul.ai_latency_ms,
		" d=",record.flight_distance_m," h=",record.max_height_m," goals=",goals.values()," blocks=",record.blocks_displaced)
	game.command("save")
	if id in ["mixed_tank","artisan_frog","artisan_swallow","freeform_fire_dragon"]:
		await _verify_controls(id)
	game.command("recall")
	while game.mode!="desk":
		await get_tree().process_frame
	var states: Array = desk.tray.states() if desk.tool=="assemble" else [desk.sheet.snapshot()]
	_verify_local_voice(id,stats,states)
	if id in ["mixed_tank","crooked_tank","artisan_robot"]:
		_verify_freedom(id,stats,states)
	# An identical awakening must bypass both the studio and the network.
	var cached: Dictionary = await game.compiler.awaken([],states,stats,game.force_local)
	_check(cached.cache_hit and cached.ai_latency_ms==0 and cached.name==soul.name and
		cached.ai_commentary_used==soul.ai_commentary_used,"Structural cache "+id)
	if cached.cache_hit:
		_cache_checks += 1

func _verify(id: String,s: Dictionary) -> void:
	if offline or not id in LIVE:
		_check(not s.ai_used and not s.ai_commentary_used and s.snapshot_bytes==0,"Offline route "+id)
	else:
		_check(s.ai_used,"Live model reply "+id)
		_check(s.snapshot_bytes>0 and s.snapshot_bytes<45000,"Studio size "+id)
	match id:
		"crooked_plane":
			_check(offline or s.ai_commentary_used,"Live crooked-plane commentary")
			_check(s.craft_tier=="quirky" and s.flight_distance_m>=3.0 and s.flight_distance_m<=6.5 and
				(s.lateral_drift_m>=.5 or s.yaw_drift_deg>=12.),"Crooked plane range and asymmetry")
		"simple_plane":
			_check(s.craft_tier=="clean" and s.flight_distance_m>=6.8 and s.yaw_drift_deg<samples.get("crooked_plane",{}).get("yaw_drift_deg",0.),"Simple plane range and tracking")
		"artisan_swallow":
			_check(s.craft_tier=="artisan" and s.thermal and s.flight_distance_m>=11. and s.lighthouse_lit,"Thermal and brazier")
		"artisan_frog":
			_check(s.craft_tier=="artisan" and s.max_height_m>=1.8 and s.chime_rung and s.double_jumps>0,"Double jump and chime")
		"mixed_tank":
			_check(s.craft_tier=="artisan" and s.symmetry>=.88 and s.wall_breached and s.blocks_displaced>=4 and s.shots>0,"Cannon breach")
			_check(not offline or s.soul_name=="炽焰纸铁牛","Artisan tank name")
		"artisan_robot":
			_check(s.craft_tier=="artisan" and s.symmetry>=.88 and s.switch_activated and s.pushes>0,"Physical crate to switch")
		"water_boat":
			_check(s.craft_tier in ["clean","artisan"] and s.locomotion=="FLOAT_SWIM" and s.flight_distance_m>10. and s.ripples>=5 and s.lighthouse_lit,"Water crossing and wake")
		"freeform_fire_dragon":
			_check(s.part_count==2 and s.material_mix.fire>0. and s.material_mix.cardstock>0. and
				s.archetype=="dragon" and s.locomotion=="GLIDE" and s.flight_distance_m>4.,"Freeform flying recognition")
			_check(s.action=="SHOOT_PELLET" and s.shots>=1 and s.lighthouse_lit and \
				_art_checks.get("dragon_z_at_ignition",-15.)> -11.,"Fireball lights the brazier before the dragon arrives")
		"crooked_tank":
			var gold: Dictionary = samples.get("mixed_tank",{})
			_check(s.soul_name=="歪炮纸铁牛" and s.commentary.contains("炮管"),"Crooked tank name and commentary")
			_check(s.part_count==2 and s.symmetry<.60 and s.craft_tier=="quirky" and s.action=="SHOOT_PELLET"
				and s.shots>0 and s.quirk in ["wobble_left","wobble_right"],"Crooked tank fires")
			_check(not gold.is_empty() and is_equal_approx(s.buff_multiplier,.72) and is_equal_approx(gold.buff_multiplier,1.45)
				and s.cannon_impulse<gold.cannon_impulse and s.blocks_displaced<gold.blocks_displaced,"Tank power and displaced blocks")

func _verify_page_audio() -> void:
	# The two-entry player journey fits on one page. This full shelf needs two.
	var flips := 0
	for direction in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		var page: int = game.hud._page
		var before: int = desk.audio._next_voice
		for down in [true,false]:
			var wheel := InputEventMouseButton.new()
			wheel.window_id = get_window().get_window_id()
			wheel.position = Vector2(425,815)
			wheel.global_position = wheel.position
			wheel.button_index = direction
			wheel.pressed = down
			Input.parse_input_event(wheel)
			Input.flush_buffered_events()
		await get_tree().process_frame
		if game.hud._page==page:
			_check(before==desk.audio._next_voice,"Silent last and first page boundaries")
		else:
			var voice: AudioStreamPlayer = desk.audio._voices[desk.audio._next_voice-1]
			if get_tree().paused and voice.playing and not voice.stream_paused and \
					voice.stream==desk.audio._clips.get("sfx_journal_flip") and is_equal_approx(voice.volume_db,-10.):
				flips+=1
	_audio_checks.page_flips = flips
	_check(flips==2 and game.hud._page==0 and game.drawer_open,"Two audible Codex flips while paused")

func _verify_album() -> void:
	var reloaded := Codex.new(true)
	_check(reloaded.entries.size()==mini(CASES.size(),Codex.LIMIT),"Pinned work capacity")
	_check(reloaded.find_work(_state_ids.get(CASES[0],""))==-1,"Oldest work rotated out")
	_check(not false in reloaded.achievements.values(),"Seven unlocked seals")
	game.codex = reloaded
	game.command("codex")
	await _shot("09_codex_trophy_shelf")
	await _verify_page_audio()
	for id in ["mixed_tank","artisan_robot","artisan_frog","artisan_swallow","freeform_fire_dragon","crooked_tank"]:
		var index := reloaded.find_work(_state_ids.get(id,""))
		_check(index>=0,"Missing saved "+id)
		if index<0:
			continue
		if not game.drawer_open:
			game.command("codex")
		game.command("restore:"+str(index))
		var states: Array = desk.tray.states() if desk.tool=="assemble" else [desk.sheet.snapshot()]
		var identical: bool = Compiler.structure_id(states)==_state_ids[id]
		_check(identical,"Geometry and pose round trip "+id)
		if identical:
			_restores += 1
		await get_tree().process_frame
	if game.drawer_open:
		game.command("codex")

func run(scene: Node) -> void:
	desk = scene
	game = desk.journey
	offline = OS.get_cmdline_user_args().has("--qa-m2-offline")
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	OS.add_logger(_errors)
	_start_ms = Time.get_ticks_msec()
	_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))==OK,"Output directory")
	if DisplayServer.get_name()=="headless":
		_check(false,"M2 requires a GPU display")
	else:
		_check(desk.stats.tier_name=="待折原纸","Blank sheet seal")
		_verify_desk()
		var desk_view: Transform3D = desk.camera.transform
		game.handle_key(KEY_V)
		while game._pan<1.:
			await RenderingServer.frame_post_draw
		_check(game.hud._hits.overview.is_visible_in_tree() and game.hud._hits.desk_tab.is_visible_in_tree()
			and desk.audio._outdoors and desk.audio._outdoor_mix>.45,"Valley buttons and soundscape")
		await _shot("01_desk_arena_overview")
		game.hud.command.emit("overview")
		while game.panning():
			await get_tree().process_frame
		_check(desk.camera.transform.is_equal_approx(desk_view) and desk.ui.visible and not desk.audio._outdoors,"Return to desk pose")
		for id in CASES:
			await _sample(id)
		await _verify_album()
	_finish()

func _finish() -> void:
	if _done:
		return
	_done = true
	OS.remove_logger(_errors)
	_check(_errors.errors==0,"Godot runtime errors")
	_check(_errors.warnings==0,"Godot runtime warnings")
	_check(shots.size()==10 and samples.size()==CASES.size(),"Ten frames and nine measurements")
	var report := {"passed":failures.is_empty(),"failures":failures,"offline":offline,
		"check_count":_check_count,"audio_checks":_audio_checks,
		"duration_ms":Time.get_ticks_msec()-_start_ms,"renderer":RenderingServer.get_current_rendering_method(),
		"gpu":RenderingServer.get_video_adapter_name(),"resolution":[1920,1080],"shots":shots,
		"runtime_errors":_errors.errors,"cache_checks":_cache_checks,"geometry_round_trips":_restores,
		"runtime_warnings":_errors.warnings,"manual_controls":_controls,"art_checks":_art_checks,
		"achievements":game.codex.achievements,"samples":samples}
	for filename in ["metrics_m2.json","metrics_m2_offline.json" if offline else "metrics_m2_live.json"]:
		var f := FileAccess.open(OUT+filename,FileAccess.WRITE)
		_check(f!=null,"Write "+filename)
		if f:
			f.store_string(JSON.stringify(report,"  "))
			f.close()
	print("M2_QA ",JSON.stringify({"passed":failures.is_empty(),"offline":offline,"shots":shots.size(),
		"samples":samples.size(),"duration_ms":report.duration_ms,"runtime_errors":_errors.errors,"failures":failures}))
	desk.shutdown(0 if failures.is_empty() else 1)
