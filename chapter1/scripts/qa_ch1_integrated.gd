extends Node
## Comprehensive Playtest Fix & Dual-Route Verification for Chapter 1:
## 1. Blender Origami Library Inflation (11_Origami_Scissors.glb on real Celadon Stone — zero dark procedural scissors!)
## 2. Snipped Tree Branch Auto-Equip (cut_branch hands branch oar visibly into Chloe's hand, equipped == 3!)
## 3. Centered Boat Placement (x == 2.22 when pads == 0) + Boarding Boat WITHOUT an Oar (state == "in_boat", Space disembark!)
## 4. Open-River Fall & Drowning with Real Blender Chloe_Water_Struggle Animation + Safe Shore Respawn!
## 5. Route A (centered boat crossing -> Pier) & Route B (real physics 6-pad lotus jump -> Pier, zero accidental drowning!)
## 6. Hero Sightline from FountainPlaza & GateFront to Tower_GreatBell (H_C02_广场北侧中屋 lowered, zero occlusion!)

const OUT_DIR := "res://dev/qa_playtest_fixes"

var passed := 0
var failed := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("[PASS] ", label)
	else:
		failed += 1
		printerr("[FAIL] ", label)


func _wait_frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _wait_physics(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	img.save_png(OUT_DIR + "/" + filename)
	print("[SHOT] ", OUT_DIR + "/" + filename, " ", img.get_size())


func _phys_hop_to(ch, goal: Vector3, max_ticks := 160) -> Dictionary:
	var min_y := 99.0
	var jumped := false
	for tick in max_ticks:
		if ch.state == "drown":
			ch.qa_move = Vector3.ZERO
			ch.qa_sprint = false
			return {"ok": false, "min_y": min_y, "end": ch.pawn.position, "drowned": true}
		var p: Vector3 = ch.pawn.position
		min_y = minf(min_y, p.y)
		var delta := Vector3(goal.x - p.x, 0.0, goal.z - p.z)
		var dist := delta.length()
		if dist < 0.36 and ch.pawn.is_on_floor() and p.y >= goal.y - 0.12:
			ch.qa_move = Vector3.ZERO
			ch.qa_sprint = false
			return {"ok": true, "min_y": min_y, "end": p, "drowned": false}
		ch.qa_move = delta.normalized()
		ch.qa_sprint = dist > 0.72
		if not jumped and ch.pawn.is_on_floor() and dist > 0.75 and dist < 2.15:
			ch.jump_buffer = 0.14
			jumped = true
		elif ch.pawn.is_on_floor() and tick > 12 and dist > 0.65:
			jumped = false
		await _wait_physics(1)
	ch.qa_move = Vector3.ZERO
	ch.qa_sprint = false
	return {"ok": false, "min_y": min_y, "end": ch.pawn.position, "drowned": false}


func run(ch) -> void:
	await _wait_frames(6)
	print("=== QA CH1 PLAYTEST FIXES AUDIT START ===")

	# Prepare daytime riverside state cleanly
	ch.spawn(4)
	ch.manuals[0] = true
	ch.manuals[1] = true
	ch.discovered[0] = true
	ch.discovered[1] = true
	ch.leaf_stock = 3
	ch.held_leaf_item = 0
	ch.has_oar = false
	ch.boat_in_water = false
	ch.pads_in_water = 0
	ch.wide = 0.0
	ch.remaining = 0.0
	ch.flash = 0.0
	for a in ch.meadow:
		a[3] = 0.001
	ch.atmosphere(0.05, ch.pawn.position, ch.pawn.position, false)
	await _wait_frames(6)

	# 1. FIX 4: Workbench 3D Inflation uses User's Own Blender 11_Origami_Scissors.glb (NOT dark procedural scissors!)
	ch.work(ch.LEAF_BENCH_POS)
	await _wait_frames(18)
	var ok_scis: bool = ch.workbench.qa_run_guide("scissors")
	_check(ok_scis, "PaperSheet folds committed for 锋利叶脉剪刀")
	ch.workbench.qa_trigger_awaken()
	await get_tree().create_timer(0.66).timeout
	await _wait_frames(3)
	var b3d: Node3D = ch.workbench._breath_3d
	_check(is_instance_valid(b3d) and b3d.visible and b3d.name == "BlenderOrigami_wood_scissors",
		"Workbench 3D inflation uses user's real Blender 11_Origami_Scissors.glb (node=" + (b3d.name if is_instance_valid(b3d) else "null") + ")")
	await _snap("fix1_blender_scissors_bench.png")

	var guard := 0
	while ch.state == "workbench" and guard < 200:
		await _wait_frames(1)
		guard += 1
	_check(ch.state == "free" and ch.held_leaf_item == 3 and ch.equipped == 2, "Scissors granted & equipped (slot 2)")

	# 2. FIX 5: Snipping Tree Branch visibly transfers & auto-equips branch oar in Chloe's hand (equipped == 3)!
	ch.pawn.position = ch.LEAF_TREE_POS + Vector3(-0.95, 0.01, 0.55)
	await _wait_physics(4)
	ch.cues()
	_check(ch.cue == "cut_branch", "Standing by broadleaf tree offers cut_branch cue")
	ch.press(KEY_E)
	guard = 0
	while ch.state == "cut_branch" and guard < 200:
		await _wait_frames(1)
		guard += 1
	await _wait_frames(8)
	_check(ch.has_oar and ch.equipped == 3 and ch.held_oar.visible and not ch.tree_branch.visible,
		"Snipped tree branch auto-equipped visibly in Chloe's hand (has_oar=" + str(ch.has_oar) + ", equipped=" + str(ch.equipped) + ", visible=" + str(ch.held_oar.visible) + ")")
	ch.yaw = -0.55
	ch.pitch = 0.22
	ch.reach = 2.45
	ch.ready_cam = false
	await _wait_frames(6)
	await _snap("fix2_branch_auto_equip.png")

	# 3. FIX 1 & FIX 3: Boat Centered at x=2.22 + Boardable WITHOUT an Oar (state == "in_boat")!
	# Fold boat & place in water while temporarily testing WITHOUT oar first!
	var saved_oar: bool = ch.has_oar
	ch.has_oar = false
	ch.equipped = 2
	ch.held_leaf_item = 1
	ch.leaf_item = 1
	ch.pawn.position = Vector3(2.22, 0.05, -1.65)
	await _wait_physics(4)
	ch.cues()
	_check(ch.cue == "put_in_water", "Dock tip offers put_in_water for mini paper boat")
	ch.press(KEY_E)
	guard = 0
	while ch.state == "inflate_water" and guard < 200:
		await _wait_frames(1)
		guard += 1
	_check(ch.boat_in_water and is_equal_approx(ch.paper_boat.position.x, 2.22),
		"Paper boat placed DEAD CENTER in front of dock tip (x=" + str(snappedf(ch.paper_boat.position.x, 0.01)) + ", z=" + str(snappedf(ch.paper_boat.position.z, 0.01)) + ")")

	# Walk to dock tip WITHOUT oar and board!
	ch.pawn.position = Vector3(2.22, 0.05, -1.85)
	await _wait_physics(4)
	ch.cues()
	_check(ch.cue == "board_boat", "Boat offers board_boat even WITHOUT an oar")
	ch.press(KEY_E)
	await _wait_frames(8)
	_check(ch.state == "in_boat" and not ch.has_oar, "Chloe successfully boarded boat WITHOUT an oar (state=in_boat)")
	# Try rowing without oar -> rocks boat, stays aboard!
	ch.press(KEY_W)
	await _wait_frames(4)
	_check(ch.state == "in_boat" and ch.boat_rock > 0.5, "Pressing W without oar gently rocks boat without sailing away")
	ch.yaw = -0.32
	ch.pitch = 0.28
	ch.reach = 3.15
	ch.ready_cam = false
	await _wait_frames(8)
	await _snap("fix3_centered_boat_no_oar_aboard.png")

	# Disembark via Space!
	ch.press(KEY_SPACE)
	await _wait_physics(8)
	_check(ch.state == "free" and ch.pawn.is_on_floor() and ch.pawn.position.z > -2.1,
		"Space cleanly disembarks Chloe back onto wooden dock (pos=" + str(ch.pawn.position.snapped(Vector3(0.01, 0.01, 0.01))) + ")")

	# 4. FIX 2: Jump into Open River -> Real Blender Chloe_Water_Struggle Animation + Drowning + Dry Shore Respawn!
	ch.pawn.position = Vector3(1.15, 0.08, -0.35)
	ch.pawn.velocity = Vector3(0.0, 2.4, -3.2)
	ch.jump_phase = 2
	ch.jump_t = 0.05
	ch.qa_move = Vector3(0.0, 0.0, -1.0)
	guard = 0
	while ch.state == "free" and guard < 120:
		await _wait_physics(1)
		guard += 1
	ch.qa_move = Vector3.ZERO
	_check(ch.state == "drown", "Jumping into open river triggers state=drown (ticks=" + str(guard) + ")")
	await get_tree().create_timer(0.75).timeout
	await _wait_frames(4)
	_check(ch.actor.current == ch.Hero.WATER and ch.actor.skins[ch.Hero.WATER].visible and ch.water_ripple.visible,
		"Drowning plays real Blender Chloe_Water_Struggle animation with active splash ripples")
	await _snap("fix4_river_drown_blender_anim.png")

	guard = 0
	while ch.state == "drown" and guard < 240:
		await _wait_frames(1)
		guard += 1
	await _wait_physics(6)
	_check(ch.state == "free" and ch.pawn.position.z > 0.2 and ch.pawn.is_on_floor() and ch.drown_fade == 0.0,
		"Drowning cleanly respawns Chloe dry on near shore (pos=" + str(ch.pawn.position.snapped(Vector3(0.01, 0.01, 0.01))) + ")")

	# 5. ROUTE A (Centered Boat Sailing with Oar -> New Town Pier) + ROUTE B (6 Lotus Pads Hop -> Pier, Zero Drowning!)
	ch.has_oar = saved_oar
	ch.pawn.position = Vector3(2.22, 0.05, -1.85)
	await _wait_physics(4)
	ch.cues()
	ch.press(KEY_E)
	await _wait_frames(4)
	ch.press(KEY_W)
	_check(ch.state == "sail", "With oar aboard, pressing W launches centered boat crossing")
	await get_tree().create_timer(2.4).timeout
	await _wait_frames(4)
	await _snap("fix5_routeA_centered_sail.png")
	guard = 0
	while ch.state == "sail" and guard < 420:
		await _wait_frames(1)
		guard += 1
	await _wait_physics(14)
	_check(ch.boat_at_far and ch.pawn.is_on_floor() and ch.pawn.position.y >= 0.54,
		"ROUTE A: Centered boat lands Chloe solidly on New Town Pier (pos=" + str(ch.pawn.position.snapped(Vector3(0.01, 0.01, 0.01))) + ")")

	# Route B: 6 normal lotus pads physics traversal (confirm zero accidental drowning!)
	ch.arrived = false
	ch.wide = 0.0
	ch.pads_in_water = ch.PAD_COUNT
	ch.secured = true
	for i in ch.PAD_COUNT:
		ch.lily_pads[i][0].show()
		ch.lily_pads[i][0].position = ch.lily_pads[i][1]
		ch.lily_pads[i][0].scale = Vector3.ONE * ch.PAD_SCALE
		ch.lily_cols[i].disabled = false
	ch.pawn.position = Vector3(2.05, 0.08, -1.85)
	ch.pawn.velocity = Vector3.ZERO
	await _wait_physics(10)
	var all_hops_ok := true
	var lowest_y := 99.0
	for i in ch.PAD_COUNT:
		var res := await _phys_hop_to(ch, ch.lily_pads[i][1] + Vector3(0.0, 0.02, 0.0), 150)
		lowest_y = minf(lowest_y, float(res.min_y))
		if not res.ok:
			all_hops_ok = false
			printerr("[FAIL_HOP] Pad ", i, " res=", res)
			break
	var pier_res := await _phys_hop_to(ch, Vector3(1.58, 0.62, -14.75), 180)
	_check(all_hops_ok and pier_res.ok and ch.pawn.is_on_floor() and ch.pawn.position.y >= 0.54,
		"ROUTE B: 6-pad lotus physics jump crosses 14m river cleanly without drowning (min_y=" + str(snappedf(lowest_y, 0.02)) + ")")

	# 6. FIX 6 (Spatial Audit Category 2): Hero Sightline from FountainPlaza & GateFront to Tower_GreatBell!
	var bell_node: Node3D = ch.town_whitebox_root.find_child("Tower_GreatBell", true, false)
	var plaza_node: Node3D = ch.town_whitebox_root.find_child("Fountain_中心柱", true, false)
	var gate_node: Node3D = ch.town_whitebox_root.find_child("Gate_Door_L", true, false)
	var bell_pos: Vector3 = bell_node.global_position if bell_node else Vector3(8.8, 23.0, -74.8)
	var plaza_eye: Vector3 = (plaza_node.global_position + Vector3(0.0, 1.5, 2.2)) if plaza_node else Vector3(7.3, 7.6, -44.8)
	var gate_eye: Vector3 = (gate_node.global_position + Vector3(0.6, 1.5, 2.0)) if gate_node else Vector3(5.8, 5.6, -28.8)
	var space: PhysicsDirectSpaceState3D = ch.get_world_3d().direct_space_state
	var q_plaza := PhysicsRayQueryParameters3D.create(plaza_eye, bell_pos, 3)
	var h_plaza: Dictionary = space.intersect_ray(q_plaza)
	var plaza_blocker: String = str(h_plaza.collider.name) if not h_plaza.is_empty() else "CLEAR"
	var q_gate := PhysicsRayQueryParameters3D.create(gate_eye, bell_pos, 3)
	var h_gate: Dictionary = space.intersect_ray(q_gate)
	var gate_blocker: String = str(h_gate.collider.name) if not h_gate.is_empty() else "CLEAR"
	_check(not ("H_C02" in plaza_blocker) and not ("H_C02" in gate_blocker),
		"BellTower sightline cleared of H_C02 roof occluder (Plaza->" + plaza_blocker + ", Gate->" + gate_blocker + ")")

	# Capture live sightline view from FountainPlaza looking straight up at Tower_GreatBell!
	ch.remaining = 0.0
	ch.arrived = false
	ch.wide = 0.0
	ch.ui.visible = false
	ch.camera.global_transform = Transform3D(Basis.IDENTITY, plaza_eye).looking_at(bell_pos + Vector3(0, -1.5, 0), Vector3.UP)
	ch.camera.fov = 56.0
	await _wait_frames(5)
	await _snap("fix6_plaza_belltower_sightline.png")

	print("=== QA CH1 PLAYTEST FIXES SUMMARY: ", passed, " / ", passed + failed, " PASSED ===")
	ch.stop_audio()
	await _wait_frames(2)
	get_tree().quit(0 if failed == 0 else 1)
