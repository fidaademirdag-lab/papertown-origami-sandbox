extends Node
## Full-Chain Plan B Verification for Chapter 2 Town, 3 Hero Interiors, Origami Mark & Corner GLBs,
## Act 4 School Sound-Paper Loop, 3-Attribute Journal UI, Locked Morning Dawn Sky & Zero-Jump Stair Climbs.

const OUT_DIR := "res://dev/qa_ch2_v4"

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


func _wait_until_free(ch, max_sec := 4.5) -> void:
	var t0 := Time.get_ticks_msec()
	while ch.state != "free" and (Time.get_ticks_msec() - t0) < int(max_sec * 1000.0):
		await _wait_frames(1)


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	img.save_png(OUT_DIR + "/" + filename)
	print("[SHOT] ", OUT_DIR + "/" + filename, " ", img.get_size())


func _close_dialogue(ch) -> void:
	var g := 0
	while ch.state == "dialogue" and g < 24:
		ch.press(KEY_E)
		await _wait_frames(3)
		g += 1


func _phys_walk_climb(ch, from_pos: Vector3, to_pos: Vector3, max_ticks := 380) -> Dictionary:
	ch.pawn.position = from_pos + Vector3(0.0, 0.08, 0.0)
	ch.pawn.velocity = Vector3.ZERO
	ch.jump_phase = 0
	ch.jump_buffer = 0.0
	await _wait_physics(8)
	var max_y: float = ch.pawn.position.y
	for tick in max_ticks:
		var p: Vector3 = ch.pawn.position
		max_y = maxf(max_y, p.y)
		var delta := Vector3(to_pos.x - p.x, 0.0, to_pos.z - p.z)
		var dist := delta.length()
		if dist < 0.48 and p.y >= to_pos.y - 0.25:
			ch.qa_move = Vector3.ZERO
			ch.qa_sprint = false
			await _wait_physics(4)
			return {"ok": true, "end": ch.pawn.position, "max_y": max_y, "ticks": tick}
		ch.qa_move = delta.normalized()
		ch.qa_sprint = true
		await _wait_physics(1)
	ch.qa_move = Vector3.ZERO
	ch.qa_sprint = false
	return {"ok": false, "end": ch.pawn.position, "max_y": max_y, "ticks": max_ticks}


func run(ch) -> void:
	await _wait_frames(8)
	print("=== QA CH2 PLAN B FULL OVERHAUL VERIFICATION START ===")

	ch.spawn(5)
	await _wait_physics(10)

	# 0. Pier Eye-Level Visual Shot (Verify visible Pier Jetty, grounded pier stairs & zero floating houses!)
	ch.pawn.position = Vector3(1.55, 0.66, -15.0)
	ch.actor.actor.rotation.y = PI
	ch.yaw = 0.0
	ch.pitch = 0.08
	ch.reach = 3.25
	ch.remaining = 0.0
	ch.ready_cam = false
	await _wait_physics(10)
	_check(ch.pawn.is_on_floor() and ch.pawn.position.y > 0.54, "Chloe stands solidly on visible Timber Pier Jetty")
	await _snap("01_pier_and_grounded_town.png")

	# 1. Night Sleep State + Real Origami GLB check on Mark & Corner
	_check(not ch.npc_mark.visible and not ch.npc_corner.visible and not ch.npc_twin_sister.visible,
		"Mark, Corner & Twins hidden indoors during Eternal Night")
	_check(ch.npc_mark._uses_glb and ch.npc_corner._uses_glb,
		"Mark (01_Origami_Mark.glb) & Corner (02_Origami_Corner_Dog.glb) mounted with real origami GLBs")

	# 2. Gate Bell -> Gatekeeper Act 1 (zero spoiler)
	var gbell: Vector3 = ch._mvec("gate_bell", Vector3(2.97, 4.60, -38.65))
	ch.pawn.position = Vector3(gbell.x + 0.4, 3.04, gbell.z + 1.1)
	await _wait_physics(8)
	ch.cues()
	_check(ch.cue == "ring_gate_bell", "Gate Tree Bell interactive")
	ch.press(KEY_E)
	await _wait_frames(6)
	await _close_dialogue(ch)
	_check(ch.town_gate_open and ch.npc_gatekeeper.visible, "Town Gate opened & Gatekeeper greeted Chloe")

	# 3. Zero-Jump Real Physics Climb on ALL Exterior & Rooftop Staircases (including Pier_To_Courtyard!)
	var stair_tests: Array = ch.town_manifest.get("stair_tests", [])
	var ext_ok := 0
	var ext_total := 0
	for st in stair_tests:
		if bool(st.get("requires_lit", false)):
			continue
		var nm: String = str(st.get("name", ""))
		if nm in ["Annex_2F_3F", "Tower_Int_1", "Tower_Int_2", "Tower_Int_3", "Tower_Int_4"]:
			continue
		ext_total += 1
		var fa: Array = st.from
		var ta: Array = st.to
		var res := await _phys_walk_climb(ch, Vector3(fa[0], fa[1], fa[2]), Vector3(ta[0], ta[1], ta[2]), 380)
		if res.ok:
			ext_ok += 1
		else:
			printerr("[STAIR_FAIL] ", nm, " from=", fa, " to=", ta, " res=", res)
	_check(ext_ok == ext_total and ext_total >= 11,
		"Zero-jump move_and_slide climb passed on " + str(ext_ok) + "/" + str(ext_total) + " exterior/pier/rooftop stairs")

	# 4. Bell Tower Twisted Origami Dark Vines + Lantern Drop/Pickup Priority
	var tg_door: Vector3 = ch._mvec("tower_ground_door", Vector3(7.965, 10.18, -77.43))
	ch.pawn.position = tg_door + Vector3(0.0, 0.06, 0.95)
	ch.actor.actor.rotation.y = PI
	ch.yaw = 0.05
	ch.pitch = 0.14
	ch.reach = 2.9
	ch.ready_cam = false
	ch.equipped = 1
	ch.item = 1
	await _wait_physics(8)
	_check(ch.town_dark_vines.size() >= 8, "Twisted multi-strand origami thorn-vines mounted (" + str(ch.town_dark_vines.size()) + " strands)")
	ch.cues()
	_check(ch.cue == "clear_tower_vines", "Bell Tower ground door offers dark vines inspection")
	ch.press(KEY_E)
	await _wait_frames(6)
	await _close_dialogue(ch)

	ch.press(KEY_G)
	await _wait_until_free(ch, 2.5)
	await _wait_physics(6)
	ch.cues()
	_check(ch.cue == "pickup_placed", "Dropped lantern right beside vines keeps pickup_placed priority")
	ch.press(KEY_E)
	await _wait_until_free(ch, 2.5)
	await _wait_physics(6)
	_check(ch.item == 1 and ch.equipped == 1, "Hand Lantern picked back up cleanly")

	# 5. HERO INTERIOR 1: Skylight Building 1F -> 2F -> 3F -> B09 Roof -> Balcony Fire Swallow!
	var s1_door: Vector3 = ch._mvec("sky_1f_entry_door", Vector3(10.12, 10.18, -75.78))
	ch.pawn.position = s1_door + Vector3(1.6, 0.06, 0.0)
	await _wait_physics(10)
	await get_tree().create_timer(1.05).timeout
	await _wait_frames(4)
	_check(ch.annex_1f_lit and ch.annex_1f_stair_col.collision_layer == 3 and ch._ch2_indoor_zone(ch.pawn.position) == "sky",
		"Skylight 1F lit, pop-up stairs revealed & indoor camera zone active (cap=" + str(snappedf(ch._ch2_reach_cap, 0.05)) + ")")

	var st_12 := await _phys_walk_climb(ch, Vector3(14.36, 10.18, -82.55), Vector3(14.36, 13.38, -76.20), 360)
	_check(st_12.ok, "Skylight 1F->2F Pop-Up Stairs climbed with ZERO jump")

	# 2F Sound Paper Free-Fold -> 3-Chime Resonance
	ch.pawn.position = ch.ANNEX_2F_BENCH + Vector3(0.0, -0.70, -1.15)
	await _wait_physics(8)
	ch.cues()
	ch.press(KEY_E)
	await _wait_frames(4)
	await _close_dialogue(ch)
	_check(ch.discovered[2], "Picking up 2F Sound Paper unlocked 5th hotbar Sound slot")
	ch.cues()
	ch.press(KEY_E)
	await _wait_frames(16)
	ch.workbench.mirror = true
	ch.workbench.begin_gesture(Vector2(-0.39, -0.39), false)
	ch.workbench.move_gesture(Vector2(0.0, -0.10), false, 1.0)
	ch.workbench.release_gesture()
	if ch.workbench.commit_left > 0.0:
		ch.workbench.commit_left = 0.0
		ch.workbench._settle()
	ch.workbench.refresh()
	await _wait_frames(4)
	ch.workbench.qa_trigger_awaken()
	await _wait_until_free(ch, 4.5)
	_check(ch.state == "free" and ch.has_sound_chime, "2F Sound Paper free-folded into Morning Chime")

	var chime_pt: Vector3 = ch._mvec("sky_2f_chime_rack", Vector3(10.95, 15.03, -75.65))
	ch.pawn.position = Vector3(chime_pt.x + 1.15, 13.44, chime_pt.z)
	await _wait_physics(8)
	ch.cues()
	ch.press(KEY_E)
	await get_tree().create_timer(0.55).timeout
	await _wait_frames(4)
	await _close_dialogue(ch)
	_check(ch.annex_2f_unlocked and ch.annex_2f_hatch_col.collision_layer == 0, "3-Chime Resonance opened 2F->3F Hatch")

	var st_23 := await _phys_walk_climb(ch, Vector3(11.50, 13.38, -83.00), Vector3(11.50, 16.58, -76.25), 360)
	_check(st_23.ok, "Skylight 2F->3F Stairs climbed with ZERO jump")

	# B09 Chimney Journal -> 3F Fold 《破藤火燕》 -> Balcony Launch!
	var rj_pt: Vector3 = ch._mvec("roof_journal", Vector3(18.35, 15.465, -74.28))
	ch.pawn.position = rj_pt + Vector3(-0.75, 0.08, -0.55)
	await _wait_physics(10)
	ch.cues()
	ch.press(KEY_E)
	await _wait_frames(4)
	await _close_dialogue(ch)
	_check(ch.fire_swallow_unlocked, "Half-Charred Journal unlocked 《破藤火燕》")

	ch.pawn.position = ch.ANNEX_3F_BENCH + Vector3(0.0, -0.70, -1.15)
	await _wait_physics(8)
	ch.cues()
	ch.press(KEY_E)
	await _wait_frames(16)
	var ok_sw: bool = ch.workbench.qa_run_guide("plane")
	_check(ok_sw, "《破藤火燕》 guide folds committed")
	ch.workbench.qa_trigger_awaken()
	await _wait_until_free(ch, 4.5)
	_check(ch.state == "free" and ch.item == 4, "《破藤火燕》 crafted into slot 1")

	var balc_pt: Vector3 = ch._mvec("sky_balcony_launch", Vector3(10.95, 19.62, -80.55))
	ch.pawn.position = balc_pt + Vector3(0.45, 0.06, 0.0)
	ch.actor.actor.rotation.y = -PI * 0.5
	await _wait_physics(8)
	ch.cues()
	ch.press(KEY_E)
	await get_tree().create_timer(0.50).timeout
	await _wait_frames(4)
	await _snap("02_balcony_fire_swallow_vines.png")
	await get_tree().create_timer(0.95).timeout
	await _wait_frames(6)
	_check(ch.town_vines_cleared and ch.tower_skylight_blocker.collision_layer == 0 and ch.tower_ground_blocker.collision_layer == 0,
		"Fire Swallow burned away all origami dark vines")

	# 6. HERO INTERIOR 2: Bell Tower Great Bell -> Locked Morning Dawn Sky + All 3 Spiral Stair Flights!
	var belf_pt: Vector3 = ch._mvec("tower_belfry_ring", Vector3(8.215, 19.62, -80.56))
	ch.pawn.position = belf_pt + Vector3(0.65, 0.06, 0.0)
	await _wait_physics(8)
	ch.cues()
	ch.press(KEY_E)
	await _wait_frames(4)
	await _close_dialogue(ch)
	await get_tree().create_timer(2.8).timeout
	await _wait_frames(6)
	var dawn_param: float = float(ch.env.sky.sky_material.get_shader_parameter("dawn"))
	_check(ch.town_dawn and dawn_param > 0.85 and not ch.sky_jewels.visible and not ch.moon.visible,
		"Morning Dawn sky active (dawn=" + str(snappedf(dawn_param, 0.01)) + ", night stars & moon hidden)")

	# Ringing Great Bell a second time MUST keep Dawn locked (no toggle back to night!)
	ch.cues()
	ch.press(KEY_E)
	await _wait_frames(6)
	_check(ch.town_dawn, "Great Bell keeps Dawn permanently locked on repeat ring")

	# Verify ALL 4 Bell Tower interior spiral flights climb cleanly with ZERO jump!
	for t_nm in ["Tower_Int_1", "Tower_Int_2", "Tower_Int_3", "Tower_Int_4"]:
		for st in stair_tests:
			if str(st.get("name", "")) == t_nm:
				var tf: Array = st.from
				var tt: Array = st.to
				var tres := await _phys_walk_climb(ch, Vector3(tf[0], tf[1], tf[2]), Vector3(tt[0], tt[1], tt[2]), 340)
				_check(tres.ok, "Bell Tower spiral stair " + t_nm + " climbed with ZERO jump")

	# 7. Fountain Plaza Dawn Visual Shot + Twins Active Speaker Verification!
	ch.pawn.position = ch.npc_twin_sister.global_position + Vector3(-1.35, 0.08, 2.25)
	ch.actor.actor.rotation.y = PI
	ch.yaw = -0.22
	ch.pitch = 0.14
	ch.reach = 4.0
	ch.remaining = 0.0
	ch.ready_cam = false
	await _wait_physics(10)
	await _snap("03_dawn_sky_plaza_twins.png")

	ch.pawn.position = ch.npc_twin_sister.global_position + Vector3(-0.6, 0.06, 1.35)
	await _wait_physics(6)
	ch.cues()
	ch.press(KEY_E)
	await _wait_physics(4)
	_check(ch.npc_twin_sister.is_speaking and not ch.npc_twin_brother.is_speaking, "Line 1 animates Twin Sister as active speaker")
	ch.press(KEY_E)
	await _wait_physics(4)
	_check(ch.npc_twin_brother.is_speaking and not ch.npc_twin_sister.is_speaking, "Line 2 switches active speaker animation to Twin Brother")
	await _close_dialogue(ch)

	# 8. HERO INTERIOR 3: Talk to Origami Mark -> Physically Walk Through School Front Door -> Full Act 4 & 5 Sound-Paper Loop!
	ch.pawn.position = ch.npc_mark.global_position + Vector3(0.0, 0.08, 1.45)
	await _wait_physics(8)
	ch.cues()
	_check(ch.cue == "talk_npc", "Origami Mark interactive outside Summit School")
	ch.press(KEY_E)
	await _wait_frames(4)
	await _close_dialogue(ch)

	# Physically walk straight through the open School South Door (proving 前侧剖墙 is 100% removed!)
	var sch_door: Vector3 = ch._mvec("school_door", Vector3(-0.92, 12.74, -88.40))
	var walk_in := await _phys_walk_climb(ch, Vector3(sch_door.x, 12.73, sch_door.z + 1.65), Vector3(sch_door.x, 12.74, sch_door.z - 2.15), 240)
	_check(walk_in.ok and ch._ch2_indoor_zone(ch.pawn.position) == "school",
		"Chloe walked physically through open School front door into enclosed classroom (zone=" + ch._ch2_indoor_zone(ch.pawn.position) + ")")

	# Check Mark's desk BEFORE violin/sound craft -> hears faint collar jingle under desk
	var desk_pt: Vector3 = ch._mvec("school_mark_desk", Vector3(3.58, 13.50, -92.36))
	ch.pawn.position = Vector3(desk_pt.x - 1.15, 12.76, desk_pt.z)
	await _wait_physics(8)
	ch.cues()
	_check(ch.cue == "inspect_school_desk", "Mark's desk offers pre-resonance under-desk jingle clue")
	ch.press(KEY_E)
	await _wait_frames(4)
	await _close_dialogue(ch)

	# Pick up & unfold BookCart Paper Violin -> unlocks manuals[2] (声之页) & opens 3-Tab Journal!
	var vio_pt: Vector3 = ch._mvec("school_bookcart_violin", Vector3(2.83, 13.53, -89.47))
	ch.pawn.position = Vector3(vio_pt.x - 1.10, 12.76, vio_pt.z - 0.65)
	await _wait_physics(8)
	ch.cues()
	_check(ch.cue == "inspect_school_violin", "BookCart Paper Violin interactive inside classroom")
	ch.press(KEY_E)
	await _wait_frames(4)
	var has_meta_stub := false
	for ln in ch.dialogue_lines:
		if "接口已连通" in str(ln.get("text", "")):
			has_meta_stub = true
	_check(not has_meta_stub, "Violin dialogue contains ZERO 4th-wall stub text")
	await _close_dialogue(ch)
	await get_tree().create_timer(0.75).timeout
	await _wait_frames(4)
	_check(ch.manuals[2] and ch.book_open and ch.page_idx == 2,
		"Paper Violin unlocked 《声属性折纸说明书》 & opened Journal Tab 3 (声之页)")
	await _snap("04_three_attribute_journal_sound.png")
	ch.close_book()
	await _wait_frames(4)

	# Fold 共鸣纸风铃 (sound_chime) on the Classroom Round Table!
	ch.pawn.position = Vector3(ch.SCHOOL_ROUND_TABLE.x - 1.15, 12.76, ch.SCHOOL_ROUND_TABLE.z)
	await _wait_physics(8)
	ch.cues()
	_check(ch.cue == "fold_school_table", "Classroom Round Table offers Sound Paper Origami Workbench")
	ch.press(KEY_E)
	await _wait_frames(16)
	var ok_chime: bool = ch.workbench.qa_run_guide("sound_chime")
	_check(ok_chime, "《共鸣纸风铃》 3-step guide folds committed on Classroom Round Table")
	ch.workbench.qa_trigger_awaken()
	await _wait_until_free(ch, 4.5)
	_check(ch.state == "free" and ch.has_school_sound_craft and ch.equipped == 4,
		"《共鸣纸风铃》 crafted & equipped in Slot 4")

	# Resonate Mark's desk -> Corner the Dog (02_Origami_Corner_Dog.glb) trots out & Mark reunites!
	ch.pawn.position = Vector3(desk_pt.x + 0.85, 12.77, desk_pt.z + 0.25)
	await _wait_physics(8)
	ch.cues()
	_check(ch.cue == "resonate_school_desk", "Mark's desk now offers resonate_school_desk with crafted Sound Paper")
	ch.press(KEY_E)
	await get_tree().create_timer(0.85).timeout
	await _wait_frames(6)
	_check(ch.school_corner_found and ch.npc_corner.visible and ch.npc_corner.global_position.y < 13.0,
		"Corner the Dog hopped out onto classroom floor (y=" + str(snappedf(ch.npc_corner.global_position.y, 0.01)) + ")")
	await _close_dialogue(ch)
	await get_tree().create_timer(1.65).timeout
	ch.pawn.position = Vector3(3.05, 12.77, -91.20)
	ch.actor.actor.rotation.y = 1.95
	ch.yaw = -0.82
	ch.pitch = 0.22
	ch.reach = 2.35
	ch.remaining = 0.0
	ch.ready_cam = false
	await _wait_physics(10)
	await _snap("05_school_mark_corner_reunion.png")

	# Talk to Corner directly in the open blackboard aisle + Inspect Rear Window Charred Dark-Vine Clue!
	ch.pawn.position = ch.npc_corner.global_position + Vector3(0.0, 0.03, 0.92)
	ch.pawn.velocity = Vector3.ZERO
	await _wait_physics(10)
	ch.cues()
	_check(ch.cue == "talk_npc" and ch.talk_candidate_npc == ch.npc_corner, "Corner the Dog directly interactive (cue=" + ch.cue + ")")
	ch.press(KEY_E)
	await _wait_frames(4)
	await _close_dialogue(ch)

	var vine_pt: Vector3 = ch._mvec("school_burnt_vine", Vector3(4.48, 13.70, -95.78))
	ch.pawn.position = Vector3(vine_pt.x, 12.77, vine_pt.z + 1.18)
	ch.pawn.velocity = Vector3.ZERO
	await _wait_physics(10)
	ch.cues()
	_check(ch.cue == "inspect_school_vine", "Rear classroom window sill offers charred dark-vine clue (cue=" + ch.cue + ")")
	ch.press(KEY_E)
	await _wait_frames(4)
	await _close_dialogue(ch)
	_check(ch.school_vine_clue_found, "Act 5 charred dark-vine clue inspected")

	var na_pt: Vector3 = ch._mvec("north_arch", Vector3(6.25, 12.73, -110.50))
	ch.pawn.position = na_pt + Vector3(0.0, 0.08, 2.9)
	await _wait_physics(8)
	ch.cues()
	_check(ch.cue == "inspect_north_arch", "North Forest Archway interactive")
	ch.press(KEY_E)
	await _wait_frames(4)
	var has_ch3_meta := false
	for ln2 in ch.dialogue_lines:
		if "第三章" in str(ln2.get("text", "")):
			has_ch3_meta = true
	_check(not has_ch3_meta, "North Archway dialogue has ZERO 4th-wall meta chapter titles")
	await _close_dialogue(ch)

	print("=== QA CH2 PLAN B SUMMARY: ", passed, " / ", passed + failed, " PASSED ===")
	ch.stop_audio()
	await _wait_frames(2)
	get_tree().quit(0 if failed == 0 else 1)
