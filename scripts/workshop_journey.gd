extends Node
## The desk stays authoritative. Every launch borrows its meshes, never its
## editable transforms. A cancelled request may populate the structural cache
## but its generation cannot take over another ceremony.
const Compiler := preload("res://scripts/ai_soul_compiler.gd")
const Codex := preload("res://scripts/codex_store.gd")
const Arena := preload("res://scripts/diorama_arena.gd")
const Actor := preload("res://scripts/living_origami.gd")
const Overlay := preload("res://scripts/arena_hud.gd")
const RETURN_TIME := .4
const PAN_TIME := .64
const VALLEY_EYE := Vector3(2.2,9.38,6.55)
const VALLEY_CENTER := Vector3(0,.18,-6.14)

var desk: Node
var arena := Arena.new()
var hud := Overlay.new()
var compiler := Compiler.new()
var codex: RefCounted
var actor: CharacterBody3D
var soul := {}
var stats: Dictionary:
	get:
		return desk.stats
var mode := "desk"
var ceremony_time := 0.
var drawer_open := false
var force_local := false
var overview := false
var _pan := 0.
var _nodes: Array = []
var _saved_work := {}
var _generation := 0
var _camera: Camera3D
var _sun: DirectionalLight3D
var _desk_view := Transform3D.IDENTITY
var _release_view := Transform3D.IDENTITY
var _from_fov := 36.
var _return_left := 0.
var _restore := {}
var _last_goals := {}
var _first_distance := false
var _tracking := Vector3.ZERO

func setup(scene: Node) -> void:
	desk = scene
	process_mode = Node.PROCESS_MODE_ALWAYS
	_camera = desk.camera
	_camera.far = 53.
	_sun = desk.desk_set.get_node("Cotton softbox")
	desk.add_child(arena)
	arena.setup(desk.audio)
	desk.add_child(compiler)
	var test_journal: bool = desk.qa_mode or desk.qa_player
	codex = Codex.new(test_journal,test_journal)
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	layer.add_child(hud)
	hud.setup()
	hud.command.connect(command)
	force_local = desk.qa_player or OS.get_cmdline_user_args().has("--qa-m1")

func blocks_desk() -> bool:
	return mode!="desk" or drawer_open or panning()

func panning() -> bool:
	return overview or _pan>0.

func _input(event: InputEvent) -> void:
	if desk.qa_mode or not event is InputEventKey or not event.pressed or event.echo:
		return
	handle_key(event.keycode)

func handle_key(keycode: Key) -> void:
	var id := ""
	if keycode==KEY_TAB or (drawer_open and keycode==KEY_ESCAPE):
		id = "codex"
	elif drawer_open:
		return
	elif keycode==KEY_V and mode in ["desk","play"]:
		id = "overview"
	elif overview and keycode in [KEY_ESCAPE,KEY_R]:
		id = "overview"
	elif mode!="desk":
		id = {KEY_ESCAPE:"recall",KEY_R:"recall",KEY_F:"action",KEY_SPACE:"action",
			KEY_G:"relaunch",KEY_E:"save"}.get(keycode,"")
	if not id.is_empty():
		get_viewport().set_input_as_handled()
		command(id)

func _unhandled_input(event: InputEvent) -> void:
	if desk.qa_mode or drawer_open or mode!="play":
		return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		command("action")

func command(id: String) -> void:
	if id=="codex" and mode in ["desk","play"]:
		if desk.dragging or desk.tray.dragging or desk._busy():
			return
		_toggle_codex(not drawer_open)
		return
	if drawer_open:
		if id == "page_flip":
			desk.audio.play_fx("sfx_journal_flip", -10.0)
		elif id.begins_with("restore:"):
			var work: Dictionary = codex.recall(int(id.get_slice(":",1)))
			_toggle_codex(false)
			if work.is_empty():
				hud.notify_player("这页手账有点破损，暂时无法召回")
				return
			_restore = work
			if mode=="desk":
				if overview:
					_toggle_overview()
				_restore_work()
			else:
				_recall()
		return
	match id:
		"recall":
			if mode in ["play","breath"]:
				_recall()
		"save":
			if mode=="play":
				var ok: bool = codex.pin(soul,desk.stats,_saved_work,actor.distance_m,actor.max_height,arena.objectives)
				hud.notify_player("已收藏「%s」 · Tab 翻阅手账"%soul.name if ok else "手账写入失败")
				desk.audio.play_fx("sfx_journal_open",-9.)
		"action":
			if mode=="play":
				actor.request_action()
		"relaunch":
			if mode=="play":
				_relaunch()
		"overview":
			if mode in ["desk","play"] and not desk.dragging and not desk.tray.dragging and not desk._busy():
				_toggle_overview()

func _toggle_overview() -> void:
	if mode=="desk":
		if not panning():
			_desk_view = _camera.transform
		desk.orbiting = false
		desk._clear_hover()
		desk.ui._set_menu(false)
		desk.ui.visible = false
		desk.marks.visible = false
	overview = not overview
	hud.set_overview(overview)
	desk.audio.set_outdoors(overview or mode=="play")
	if overview:
		_wide_shadow(true)
	elif _pan==0. and mode=="desk":
		_end_pan()

func _end_pan() -> void:
	desk.ui.visible = true
	desk.marks.visible = true
	_wide_shadow(false)

func _toggle_codex(open: bool) -> void:
	if open:
		finish_run()
		desk.orbiting = false
		desk._clear_hover()
	drawer_open = open
	get_tree().paused = open
	hud.drawer(open,codex.entries,codex.achievements)
	desk.audio.play_fx("sfx_journal_open" if open else "sfx_journal_close",-11.)

func _restore_work() -> void:
	desk._cancel()
	desk.guide = -1
	desk.step = 0
	desk.mirror = false
	desk._guide_backup = {}
	if _restore.has("sheet"):
		desk._guide_backup = desk.sheet.snapshot()
		desk._set_tool("fold" if _restore.sheet.sculpt_angles.is_empty() else "sculpt")
		desk.sheet.restore(_restore.sheet)
	else:
		desk.tray.remember()
		desk._set_tool("assemble")
		desk.tray.restore_work(_restore)
	desk.refresh()
	desk.ui.toast("已召回工作台 · 展角与折痕如初" if desk.tool=="sculpt" else "已召回工作台 · 折痕与纸材如初")
	_restore = {}

func begin(nodes: Array) -> void:
	mode = "breath"
	_generation += 1
	_nodes = nodes
	desk.orbiting = false
	desk.marks.visible = false
	_desk_view = _camera.transform
	_saved_work = desk.tray.snapshot() if desk.tool=="assemble" else {"sheet":desk.sheet.snapshot()}
	arena.reset()
	ceremony_time = 0.
	_first_distance = false
	_last_goals = {}
	soul = {}
	hud.mode(mode)
	var states: Array = desk.tray.states() if desk.tool=="assemble" else [_saved_work.sheet]
	_compile(_generation,states)

func _compile(ticket: int,states: Array) -> void:
	var result: Dictionary = await compiler.awaken(_nodes,states,desk.stats.duplicate(true),force_local)
	if ticket==_generation and mode=="breath":
		soul = result

func waiting() -> bool:
	return soul.is_empty()

func _launch() -> void:
	_release_view = _camera.transform
	_wide_shadow(true)
	desk.audio.set_outdoors(true)
	desk.ui.visible = false
	desk.sheet.visible = false
	desk.tray.visible = false
	_spawn_actor()

func _relaunch() -> void:
	finish_run()
	# Shells, aim markers and trails are owned by the old actor. Remove it
	# before resetting the yard so even a shell in flight cannot score twice.
	desk.remove_child(actor)
	actor.queue_free()
	overview = false
	_pan = 0.
	hud.set_overview(false)
	arena.reset()
	_last_goals = {}
	_first_distance = false
	_camera.transform = _release_view
	_camera.fov = 36.
	desk.audio.play_fx("sfx_paper_unseal",-12.,1.16)
	_spawn_actor()

func _spawn_actor() -> void:
	actor = Actor.new()
	desk.add_child(actor)
	actor.pilot_enabled = not desk.qa_mode
	actor.setup(_nodes,desk.stats,soul,arena,desk.audio,desk.burst)
	_tracking = actor.position
	mode = "play"
	hud.show_soul(soul,desk.stats)
	hud.mode(mode)
	_progress()

func _wide_shadow(wide: bool) -> void:
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if wide else DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 21. if wide else 4.5

func finish_run() -> void:
	if is_instance_valid(actor) and not soul.is_empty():
		codex.update_best(soul.structure_id,actor.distance_m,actor.max_height,arena.objectives)

func _progress() -> void:
	hud.update_run(actor.live_distance,actor.live_height,arena.objectives)
	if _last_goals==arena.objectives and (_first_distance or actor.distance_m<=3.):
		return
	_first_distance = actor.distance_m>3.
	_last_goals = arena.objectives.duplicate()
	var awards: Array = codex.award(soul,desk.stats,actor.distance_m,arena.objectives)
	if not awards.is_empty():
		hud.notify_player("手账新章  ·  "+"  /  ".join(awards))

func _recall() -> void:
	_generation += 1
	finish_run()
	overview = false
	_pan = 0.
	hud.set_overview(false)
	desk.audio.set_outdoors(false)
	if is_instance_valid(actor):
		actor.queue_free()
		actor = null
	if mode=="breath":
		desk._end_breath()
	desk.sheet.visible = desk.tool!="assemble"
	desk.tray.visible = true
	desk.ui.visible = false
	_release_view = _camera.transform
	_from_fov = _camera.fov
	_return_left = RETURN_TIME
	mode = "return"
	hud.mode(mode)
	desk.audio.play_fx("sfx_paper_undo",-9.)
	if not _restore.is_empty():
		_restore_work()

func _back_at_desk() -> void:
	_wide_shadow(false)
	desk.ui.visible = true
	desk.marks.visible = true
	desk.ui._stamp_time = 0.
	desk._refresh_hud()
	mode = "desk"
	hud.mode(mode)
	_nodes = []
	_saved_work = {}

func advance(dt: float) -> void:
	match mode:
		"desk":
			_camera.transform = _desk_view
			_camera.fov = 36.
			_pan_camera(dt)
			if not panning():
				_end_pan()
		"breath":
			var previous := ceremony_time
			ceremony_time += dt
			if floori(previous*2.)!=floori(ceremony_time*2.):
				desk.burst(desk._center+Vector3.UP*.044,22,"breath")
			var ease := smoothstep(0.,.89,ceremony_time)
			var spot: Vector3 = desk._center
			var direction := (_desk_view.origin-spot).normalized()
			var close := Transform3D(Basis.IDENTITY,spot+direction*1.54+Vector3(.16,-.19,.36))
			var framing := close.looking_at(spot+Vector3.UP*.078,Vector3.UP)
			_camera.transform = _desk_view.interpolate_with(framing,ease)
			desk._breath(dt)
			if desk.breath_left<=0. and not waiting():
				_launch()
		"play":
			_progress()
			_follow(dt)
			if panning():
				_pan_camera(dt)
		"return":
			_return_left = maxf(0.,_return_left-dt)
			var t := 1.-smoothstep(0.,RETURN_TIME,_return_left)
			_camera.transform = _release_view.interpolate_with(_desk_view,t)
			_camera.fov = lerpf(_from_fov,36.,t)
			if _return_left<=0.:
				_back_at_desk()

func _pan_camera(dt: float) -> void:
	_pan = move_toward(_pan,1. if overview else 0.,dt/PAN_TIME)
	var t := smoothstep(0.,1.,_pan)
	var valley := Transform3D(Basis.IDENTITY,VALLEY_EYE).looking_at(VALLEY_CENTER,Vector3.UP)
	_camera.transform = _camera.transform.interpolate_with(valley,t)
	_camera.fov = lerpf(_camera.fov,43.,t)

func _follow(dt: float) -> void:
	var p := actor.position
	_tracking = _tracking.lerp(p,1.-exp(-13.*dt))
	var eye := Vector3(.99,1.23,2.18)
	var aim := Vector3(0.,.19,-.69)
	match soul.locomotion:
		"GLIDE":
			eye = Vector3(1.2,1.28,1.81)
			aim = Vector3(0.,.12,-.45)
			if actor.thermal:
				var orbit := smoothstep(7.,11.,-p.z)
				eye = eye.lerp(Vector3(2.2,1.39,1.28),orbit)
				aim = aim.lerp(Vector3(0.,-.05,clampf(-12.2-p.z,-1.12,1.45)*.54),orbit)
		"HOP":
			eye = Vector3(2.05,1.19,1.79)
			aim = Vector3(0.,.26,-.62)
			if p.z< -6.5:
				aim.y += (2.16-p.y)*.36
		"TREAD_ROLL":
			eye = Vector3(-1.64,1.33,2.04)
			aim = Vector3(0.,.34,-.79)
		"BIPED_WALK":
			eye = Vector3(-1.57,1.54,1.66)
			aim = Vector3(.18,.56,-.52)
			if p.z< -5.2:
				var near := smoothstep(5.2,7.5,-p.z)
				eye = eye.lerp(Vector3(-2.24,1.43,1.20),near)
				aim = aim.lerp(Vector3(.24,.55,-.50),near)
		"FLOAT_SWIM":
			eye = Vector3(1.23,1.06,1.89)
			aim = Vector3(0.,.20,-.58)
		"HOVER_LIFT":
			eye = Vector3(1.25, 0.95, 1.95)
			aim = Vector3(0.0, 0.08, -0.75)
		"SPIN_WHIRL":
			eye = Vector3(1.18, 1.12, 1.92)
			aim = Vector3(0.0, 0.22, -0.45)
	var focus := _tracking+aim
	var target := Transform3D(Basis.IDENTITY,_tracking+eye).looking_at(focus,Vector3.UP)
	var t := smoothstep(0.,.56,actor.age)
	_camera.transform = _release_view.interpolate_with(target,t)
	_camera.fov = lerpf(36.,41.,t)
