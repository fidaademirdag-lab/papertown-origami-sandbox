class_name OrigamiVine
extends Node3D

## Procedural zero-modeling origami vine component for 《牧月纸镇》 Chapter 2 Test.
## Supports PATH_GUIDED (exact puzzle bridges/blockers) & SURFACE_CREEP (wall-crawling & shadow-seeking),
## plus immune_to_light=true for Green Vines (绿藤不受火光与日照影响 — V1.4 p.14).

signal light_state_changed(is_lit: bool, length_ratio: float)

const OrigamiGeom = preload("res://scripts/origami_geometry.gd")
const VINE_SHADER = preload("res://shaders/origami_vine.gdshader")

enum GrowthMode {
	PATH_GUIDED,
	SURFACE_CREEP,
}

enum PaperStyle {
	BLACK_VINE,
	GREEN_VINE,
	IVORY_PAPER,
}

@export var vine_id: String = "OrigamiVine"
@export var growth_mode: GrowthMode = GrowthMode.PATH_GUIDED
@export var path_node: NodePath
@export var paper_style: PaperStyle = PaperStyle.BLACK_VINE:
	set(value):
		paper_style = value
		_apply_paper_style()
@export var immune_to_light: bool = false
@export var growth_unlocked: bool = true  # e.g. Cross-tower vine waits until tower fog clears!

@export_group("Growth & Light Reaction")
@export var max_length: float = 4.4
@export var initial_length: float = 0.55
@export var min_length: float = 0.45
@export var grow_speed: float = 1.15
@export var retract_speed: float = 1.65
@export var light_lookahead: float = 0.25
@export var rest_tip_curl: float = 0.24
@export var curl_tightness: float = 7.8
@export var curl_zone_min: float = 0.36
@export var curl_zone_max: float = 1.52

@export_group("Origami Geometry")
@export var stem_radius: float = 0.088
@export var valley_ratio: float = 0.56
@export var segment_length: float = 0.14
@export var stem_twist_rate: float = 1.65
@export var leaf_spacing: float = 0.30
@export var leaf_scale: float = 1.15
@export var enable_tendrils: bool = true

@export_group("Surface Creep Settings")
@export var initial_creep_dir: Vector3 = Vector3(0.18, 0.98, 0.0)
@export var initial_surface_normal: Vector3 = Vector3(0.0, 0.0, 1.0)
@export var surface_offset: float = 0.06
@export var surface_collision_mask: int = 1
@export var creep_seed: float = 1.7
@export var creep_max_height: float = 5.5
@export var creep_bounds_radius: float = 4.2

@export_group("Gameplay Bridge Collision")
@export var enable_bridge_collision: bool = false
@export var bridge_width: float = 0.72
@export var bridge_origin_distance: float = 0.0
@export var bridge_vertical_offset: float = 0.0
var _cached_probe: Dictionary = {}
var _lit_crease := Vector3.ZERO
# Length along the material, independent of the curl radius. Ambient lamps never enter the query.
var mist_protected:=false
var folded_limit:=.65
var touch_time:=0.
var dark_time:=0.
var withdraw_to:float=-1.0
var stable_tip:=false
var surface_out:=Vector3.ZERO
var _cached_length := -1.0
var _cached_curl := -1.0

var current_length: float = 0.55
var curl_amount: float = 0.0
var is_lit: bool = false
var lookahead_lit: bool = false
var lit_intensity_smooth: float = 0.0
var tip_world_position: Vector3 = Vector3.ZERO
var active_light_ids: PackedStringArray = []

var _mesh_instance: MeshInstance3D = null
var _shader_mat: ShaderMaterial = null
var _tip_spark: MeshInstance3D = null
var _bridge_body: StaticBody3D = null
var _bridge_shape: CollisionShape3D = null

var _path_3d: Path3D = null
var _creep_nodes: Array[Dictionary] = []
var _dirty_mesh: bool = true
var _rebuild_accum: float = 0.0
var _last_reported_lit: bool = false


func _ready() -> void:
	add_to_group("origami_vines")
	current_length = clampf(initial_length, min_length, max_length)
	_setup_internal_nodes()
	_resolve_path_node()
	_reset_creep_spine()
	_apply_paper_style()
	_rebuild_vine_mesh()


func _setup_internal_nodes() -> void:
	_mesh_instance = get_node_or_null("VineMesh") as MeshInstance3D
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		_mesh_instance.name = "VineMesh"
		_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(_mesh_instance)

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = VINE_SHADER
	_mesh_instance.material_override = _shader_mat

	_tip_spark = get_node_or_null("TipLightSpark") as MeshInstance3D
	if _tip_spark == null:
		_tip_spark = MeshInstance3D.new()
		_tip_spark.name = "TipLightSpark"
		var oct := SphereMesh.new()
		oct.radius = 0.09
		oct.height = 0.18
		oct.radial_segments = 6
		oct.rings = 2
		_tip_spark.mesh = oct
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(1.0, 0.90, 0.48)
		smat.emission_enabled = true
		smat.emission = Color(1.0, 0.78, 0.25)
		smat.emission_energy_multiplier = 3.8
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tip_spark.material_override = smat
		_tip_spark.visible = false
		add_child(_tip_spark)

	if enable_bridge_collision:
		_bridge_body = StaticBody3D.new()
		_bridge_body.name = "WalkableBridgeBody"
		_bridge_body.collision_layer = 9  # Layer 1 (walkable) + Layer 4 (VineBridge)
		_bridge_body.collision_mask = 0
		_bridge_shape = CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.65, 0.18, 0.5)
		_bridge_shape.shape = box
		_bridge_body.add_child(_bridge_shape)
		add_child(_bridge_body)


func _resolve_path_node() -> void:
	if not path_node.is_empty():
		_path_3d = get_node_or_null(path_node) as Path3D
	if _path_3d == null:
		for child in get_children():
			if child is Path3D:
				_path_3d = child as Path3D
				break
	if growth_mode == GrowthMode.PATH_GUIDED and _path_3d != null and _path_3d.curve != null:
		var baked_len := _path_3d.curve.get_baked_length()
		if baked_len > 0.2:
			max_length = baked_len


func _reset_creep_spine() -> void:
	_creep_nodes.clear()
	var n0 := initial_surface_normal.normalized()
	if n0.length_squared() < 0.01:
		n0 = Vector3.BACK
	var d0 := initial_creep_dir - n0 * initial_creep_dir.dot(n0)
	if d0.length_squared() < 0.01:
		d0 = Vector3.UP
	d0 = d0.normalized()

	var seed_steps := 4
	var step_d := maxf(0.11, min_length / float(seed_steps))
	for i in range(seed_steps + 1):
		var d_here := step_d * float(i)
		_creep_nodes.append({
			"pos": d0 * d_here,
			"normal": n0,
			"dir": d0,
			"dist": d_here,
		})


func reset_vine(new_len: float = -1.0) -> void:
	touch_time=0.
	dark_time=0.
	active_light_ids.clear()
	is_lit=false
	lookahead_lit=false
	if _tip_spark:_tip_spark.hide()
	lit_intensity_smooth=0.
	_cached_probe={}
	current_length = clampf(initial_length if new_len < 0.0 else new_len, min_length, max_length)
	curl_amount = 0.0
	_reset_creep_spine()
	_dirty_mesh = true
	_rebuild_vine_mesh()


func _apply_paper_style() -> void:
	if _shader_mat == null:
		return
	match paper_style:
		PaperStyle.BLACK_VINE:
			_shader_mat.set_shader_parameter("paper_color", Color(0.16, 0.13, 0.23, 1.0))
			_shader_mat.set_shader_parameter("back_paper_color", Color(0.26, 0.21, 0.34, 1.0))
			_shader_mat.set_shader_parameter("crease_highlight_color", Color(0.70, 0.65, 0.80, 1.0))
			_shader_mat.set_shader_parameter("valley_shadow_color", Color(0.05, 0.04, 0.09, 1.0))
			_shader_mat.set_shader_parameter("lit_reaction_color", Color(1.0, 0.80, 0.38, 1.0))
			_shader_mat.set_shader_parameter("backlight_tint", Color(0.45, 0.36, 0.62, 1.0))
		PaperStyle.GREEN_VINE:
			_shader_mat.set_shader_parameter("paper_color", Color(0.24, 0.48, 0.29, 1.0))
			_shader_mat.set_shader_parameter("back_paper_color", Color(0.35, 0.59, 0.38, 1.0))
			_shader_mat.set_shader_parameter("crease_highlight_color", Color(0.76, 0.88, 0.66, 1.0))
			_shader_mat.set_shader_parameter("valley_shadow_color", Color(0.11, 0.24, 0.14, 1.0))
			_shader_mat.set_shader_parameter("lit_reaction_color", Color(0.76, 0.88, 0.66, 1.0))
			_shader_mat.set_shader_parameter("backlight_tint", Color(0.58, 0.84, 0.42, 1.0))
		PaperStyle.IVORY_PAPER:
			_shader_mat.set_shader_parameter("paper_color", Color(0.90, 0.86, 0.78, 1.0))
			_shader_mat.set_shader_parameter("back_paper_color", Color(0.83, 0.78, 0.69, 1.0))
			_shader_mat.set_shader_parameter("crease_highlight_color", Color(1.0, 0.98, 0.94, 1.0))
			_shader_mat.set_shader_parameter("valley_shadow_color", Color(0.56, 0.50, 0.43, 1.0))
			_shader_mat.set_shader_parameter("lit_reaction_color", Color(1.0, 0.74, 0.34, 1.0))
			_shader_mat.set_shader_parameter("backlight_tint", Color(0.98, 0.90, 0.72, 1.0))


func _physics_process(delta: float) -> void:
	var space_state := get_world_3d().direct_space_state
	if space_state == null:
		return

	if growth_mode == GrowthMode.SURFACE_CREEP:
		_ensure_creep_spine_length(space_state)

	# Parked stems keep querying the live light field without re-tessellating their spine.
	if current_length != _cached_length or curl_amount != _cached_curl or _cached_probe.is_empty():
		_cached_probe = _get_tip_and_lookahead_world()
		_cached_length = current_length
		_cached_curl = curl_amount
	var probe_info := _cached_probe
	tip_world_position = probe_info["tip"]
	var lookahead_world: Vector3 = probe_info["lookahead"]

	var prev_len := current_length
	var prev_curl := curl_amount

	if immune_to_light:
		is_lit = false
		lookahead_lit = false
		lit_intensity_smooth = 0.0
		curl_amount = move_toward(curl_amount, 0.0, delta * 2.0)
		if growth_unlocked:
			current_length = minf(max_length, current_length + grow_speed * delta)
	else:
		var tip_light := _query_strong_lights(tip_world_position, space_state)
		var ahead_light := _query_strong_lights(lookahead_world, space_state)
		is_lit = tip_light["lit"]
		lookahead_lit = ahead_light["lit"]
		active_light_ids = tip_light["ids"]

		var target_lit_val: float = tip_light["intensity"] if is_lit else (ahead_light["intensity"] * 0.30 if lookahead_lit else 0.0)
		lit_intensity_smooth = lerpf(lit_intensity_smooth, clampf(target_lit_val, 0.0, 1.0), clampf(delta * 9.0, 0.0, 1.0))

		touch_time = touch_time + delta if is_lit else 0.
		dark_time = 0. if is_lit else dark_time + delta
		if withdraw_to>=0. and current_length>withdraw_to:
			curl_amount=move_toward(curl_amount,.92,delta*4.)
			current_length=maxf(withdraw_to,current_length-retract_speed*delta)
		elif is_lit:
			curl_amount = move_toward(curl_amount, 1.0, delta * 3.2)
			var retract_factor := lerpf(0.35, 1.0, curl_amount)
			# Only an illuminated growing tip reels in. A held lamp has to settle first.
			var floor_len:=lerpf(min_length,max_length,folded_limit) if mist_protected else min_length
			if current_length>floor_len and (touch_time>=.12 or not "FoldedWatch" in active_light_ids):
				current_length=maxf(floor_len,current_length-retract_speed*retract_factor*delta)
		elif not growth_unlocked or (stable_tip and dark_time<.32):
			curl_amount = move_toward(curl_amount, 0.45, delta * 2.0)
		elif lookahead_lit and growth_mode == GrowthMode.PATH_GUIDED:
			curl_amount = move_toward(curl_amount, 0.45, delta * 2.4)
		else:
			curl_amount = move_toward(curl_amount, 0.0, delta * 2.2)
			var grow_factor := lerpf(1.0, 0.25, curl_amount)
			var blocked_in_creep := false
			if growth_mode == GrowthMode.SURFACE_CREEP and current_length + 0.02 >= _get_creep_spine_length():
				if not _advance_creep_step(space_state):
					blocked_in_creep = true
			if not blocked_in_creep:
				current_length = minf(max_length, current_length + grow_speed * grow_factor * delta)
			else:
				curl_amount = move_toward(curl_amount, 0.65, delta * 1.8)

	if growth_mode == GrowthMode.SURFACE_CREEP and _creep_nodes.size() > 5:
		while _creep_nodes.size() > 5 and float(_creep_nodes[_creep_nodes.size() - 1]["dist"]) > maxf(min_length + 0.16, current_length + 0.24):
			_creep_nodes.pop_back()

	if _shader_mat != null:
		_shader_mat.set_shader_parameter("lit_intensity", lit_intensity_smooth)
		_shader_mat.set_shader_parameter("curl_intensity", curl_amount)

	if _tip_spark != null:
		_tip_spark.visible = (not immune_to_light) and (is_lit or (lookahead_lit and growth_mode == GrowthMode.PATH_GUIDED))
		if _tip_spark.visible:
			_tip_spark.global_position = to_global(_lit_crease) if stable_tip else tip_world_position
			var pulse := 0.85 + 0.25 * sin(Time.get_ticks_msec() * 0.015)
			_tip_spark.scale = Vector3.ONE * pulse * (1.0 if is_lit else 0.62)

	if absf(current_length - prev_len) > 0.0012 or absf(curl_amount - prev_curl) > 0.0025:
		_dirty_mesh = true

	_rebuild_accum += delta
	if _dirty_mesh and _rebuild_accum >= 0.016:
		_rebuild_vine_mesh()
		_dirty_mesh = false
		_rebuild_accum = 0.0

	if is_lit != _last_reported_lit:
		_last_reported_lit = is_lit
		light_state_changed.emit(is_lit, get_growth_ratio())


func get_growth_ratio() -> float:
	if max_length <= min_length + 0.001:
		return 0.0
	return clampf((current_length - min_length) / (max_length - min_length), 0.0, 1.0)


func _query_strong_lights(world_pt: Vector3, space_state: PhysicsDirectSpaceState3D) -> Dictionary:
	var any_lit := false
	var max_int := 0.0
	var ids: PackedStringArray = []
	for node in get_tree().get_nodes_in_group("strong_lights"):
		if node != null and node.has_method("sample_point"):
			var res: Dictionary = node.sample_point(world_pt, space_state)
			if res.get("lit", false):
				any_lit = true
				max_int = maxf(max_int, float(res.get("intensity", 1.0)))
				ids.append(String(res.get("light_id", "Light")))
	return {"lit": any_lit, "intensity": max_int, "ids": ids}


func _get_creep_spine_length() -> float:
	if _creep_nodes.is_empty():
		return 0.0
	return float(_creep_nodes[_creep_nodes.size() - 1]["dist"])


func _ensure_creep_spine_length(space_state: PhysicsDirectSpaceState3D) -> void:
	var guard := 0
	while _get_creep_spine_length() < current_length and _get_creep_spine_length() < max_length and guard < 6:
		if not _advance_creep_step(space_state):
			break
		guard += 1


func _advance_creep_step(space_state: PhysicsDirectSpaceState3D) -> bool:
	if _creep_nodes.is_empty():
		_reset_creep_spine()

	var last: Dictionary = _creep_nodes[_creep_nodes.size() - 1]
	var last_dist: float = float(last["dist"])
	if last_dist >= max_length:
		return false

	var local_pos: Vector3 = last["pos"]
	var local_norm: Vector3 = last["normal"]
	var local_dir: Vector3 = last["dir"]

	var w_pos := to_global(local_pos)
	var w_norm := (global_transform.basis * local_norm).normalized()
	var w_dir := (global_transform.basis * local_dir).normalized()
	var w_side := w_dir.cross(w_norm).normalized()
	if w_side.length_squared() < 0.01:
		w_side = Vector3.RIGHT

	var best_score := -1e9
	var best_cand: Dictionary = {}
	var fan_angles: Array[float] = [0.0, -20.0, 20.0, -40.0, 40.0, -62.0, 62.0]
	var step := segment_length

	for ang_deg in fan_angles:
		var rad := deg_to_rad(ang_deg)
		var cand_dir := (w_dir * cos(rad) + w_side * sin(rad)).normalized()
		var hit_result := _probe_surface_step(w_pos, w_norm, cand_dir, step, space_state)
		if hit_result.is_empty():
			continue

		var next_w_pos: Vector3 = hit_result["pos"]
		var next_w_norm: Vector3 = hit_result["normal"]
		var next_local_pos := to_local(next_w_pos)

		if next_local_pos.y < -0.25 or next_local_pos.y > creep_max_height:
			continue
		if next_local_pos.length() > creep_bounds_radius:
			continue

		var next_w_dir := (next_w_pos - w_pos).normalized()
		var next_proj_dir := next_w_dir - next_w_norm * next_w_dir.dot(next_w_norm)
		if next_proj_dir.length_squared() < 0.001:
			next_proj_dir = cand_dir
		else:
			next_proj_dir = next_proj_dir.normalized()

		var light_info := _query_strong_lights(next_w_pos, space_state)
		var score := 0.0
		if light_info["lit"]:
			score -= 9.5 * float(light_info["intensity"])
		else:
			score += 4.2

		score += cand_dir.dot(w_dir) * 1.35
		score += next_proj_dir.y * 1.50
		var wave_bias := sin(last_dist * 1.8 + creep_seed) * 0.55
		score += cand_dir.dot(w_side) * wave_bias

		for idx in range(maxi(0, _creep_nodes.size() - 5)):
			var old_p: Vector3 = _creep_nodes[idx]["pos"]
			var d_old := next_local_pos.distance_to(old_p)
			if d_old < 0.28:
				score -= (0.28 - d_old) * 16.0

		if score > best_score:
			best_score = score
			best_cand = {
				"pos": next_local_pos,
				"normal": (global_transform.basis.inverse() * next_w_norm).normalized(),
				"dir": (global_transform.basis.inverse() * next_proj_dir).normalized(),
				"dist": last_dist + local_pos.distance_to(next_local_pos),
				"lit": light_info["lit"],
			}

	if best_cand.is_empty() or best_cand.get("lit", false):
		return false

	_creep_nodes.append({
		"pos": best_cand["pos"],
		"normal": best_cand["normal"],
		"dir": best_cand["dir"],
		"dist": best_cand["dist"],
	})
	return true


func _probe_surface_step(w_pos: Vector3, w_norm: Vector3, cand_dir: Vector3, step: float, space_state: PhysicsDirectSpaceState3D) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = surface_collision_mask
	query.collide_with_areas = false
	query.collide_with_bodies = true

	var lift_origin := w_pos + w_norm * 0.06
	var ahead := lift_origin + cand_dir * step

	query.from = lift_origin
	query.to = lift_origin + cand_dir * (step * 1.25)
	var hit_fwd := space_state.intersect_ray(query)
	if not hit_fwd.is_empty():
		var hn: Vector3 = hit_fwd["normal"]
		return {"pos": (hit_fwd["position"] as Vector3) + hn * surface_offset, "normal": hn}

	query.from = ahead + w_norm * 0.16
	query.to = ahead - w_norm * 0.34
	var hit_down := space_state.intersect_ray(query)
	if not hit_down.is_empty():
		var hn: Vector3 = hit_down["normal"]
		return {"pos": (hit_down["position"] as Vector3) + hn * surface_offset, "normal": hn}

	query.from = ahead - w_norm * 0.16
	query.to = w_pos - w_norm * 0.16
	var hit_wrap := space_state.intersect_ray(query)
	if not hit_wrap.is_empty():
		var hn: Vector3 = hit_wrap["normal"]
		return {"pos": (hit_wrap["position"] as Vector3) + hn * surface_offset, "normal": hn}

	return {}


func _sample_raw_spine() -> Array[Dictionary]:
	var frames: Array[Dictionary] = []

	if growth_mode == GrowthMode.PATH_GUIDED and _path_3d != null and _path_3d.curve != null:
		var curve := _path_3d.curve
		var total_len := minf(current_length, curve.get_baked_length())
		if total_len < 0.05:
			return frames

		var path_xform := global_transform.affine_inverse() * _path_3d.global_transform
		var steps := maxi(6, int(ceil(total_len / segment_length)))
		var prev_normal := Vector3.UP

		for i in range(steps + 1):
			var dist_s := total_len * float(i) / float(steps)
			var p_curve := path_xform * curve.sample_baked(dist_s, true)
			var s_a := maxf(0.0, dist_s - 0.025)
			var s_b := minf(curve.get_baked_length(), dist_s + 0.025)
			var p_a := path_xform * curve.sample_baked(s_a, true)
			var p_b := path_xform * curve.sample_baked(s_b, true)
			var tangent := (p_b - p_a).normalized()
			if tangent.length_squared() < 0.001:
				tangent = Vector3.RIGHT

			var n := prev_normal - tangent * prev_normal.dot(tangent)
			if n.length_squared() < 0.001:
				n = Vector3.UP.cross(tangent)
				if n.length_squared() < 0.001:
					n = Vector3.BACK.cross(tangent)
			n = n.normalized()
			if n.y < 0.15 and absf(tangent.y) < 0.85:
				var up_hint := (Vector3.UP - tangent * tangent.y).normalized()
				n = n.lerp(up_hint, 0.35).normalized()
			prev_normal = n
			var b := tangent.cross(n).normalized()

			frames.append({
				"pos": p_curve,
				"tangent": tangent,
				"normal": n,
				"binormal": b,
				"dist": dist_s,
				"curl_weight": 0.0,
			})
		return frames

	if _creep_nodes.size() < 2:
		return frames

	var max_s := minf(current_length, _get_creep_spine_length())
	if max_s < 0.05:
		return frames

	var node_idx := 0
	var samples := maxi(6, int(ceil(max_s / segment_length)))
	for i in range(samples + 1):
		var creep_s := max_s * float(i) / float(samples)
		while node_idx < _creep_nodes.size() - 2 and float(_creep_nodes[node_idx + 1]["dist"]) < creep_s:
			node_idx += 1
		var a: Dictionary = _creep_nodes[node_idx]
		var b: Dictionary = _creep_nodes[node_idx + 1]
		var da: float = float(a["dist"])
		var db: float = float(b["dist"])
		var t: float = clampf((creep_s - da) / maxf(0.0001, db - da), 0.0, 1.0)

		var pos: Vector3 = (a["pos"] as Vector3).lerp(b["pos"] as Vector3, t)
		var norm: Vector3 = (a["normal"] as Vector3).lerp(b["normal"] as Vector3, t).normalized()
		var tang: Vector3 = (a["dir"] as Vector3).lerp(b["dir"] as Vector3, t).normalized()
		tang = (tang - norm * tang.dot(norm)).normalized()
		if tang.length_squared() < 0.001:
			tang = Vector3.UP
		var binorm := tang.cross(norm).normalized()

		frames.append({
			"pos": pos,
			"tangent": tang,
			"normal": norm,
			"binormal": binorm,
			"dist": creep_s,
			"curl_weight": 0.0,
		})

	return frames


func _apply_spiral_tip_curl(raw_frames: Array[Dictionary]) -> Array[Dictionary]:
	if raw_frames.size() < 3:
		return raw_frames

	var total_len: float = float(raw_frames[raw_frames.size() - 1]["dist"])
	var eff_curl: float = lerpf(rest_tip_curl, 1.0, curl_amount)
	if eff_curl <= 0.01 or total_len < 0.12:
		return raw_frames

	var zone_len := lerpf(curl_zone_min, curl_zone_max, curl_amount)
	zone_len = minf(zone_len, total_len * 0.86)
	var curl_start_s := maxf(0.0, total_len - zone_len)

	var out_frames: Array[Dictionary] = []
	var anchor_frame: Dictionary = raw_frames[0]

	for i in range(raw_frames.size()):
		var f: Dictionary = raw_frames[i]
		var d: float = float(f["dist"])
		if d < curl_start_s:
			out_frames.append(f)
			anchor_frame = f
		else:
			if i > 0:
				var prev: Dictionary = raw_frames[i - 1]
				var dp: float = float(prev["dist"])
				var frac := clampf((curl_start_s - dp) / maxf(0.0001, d - dp), 0.0, 1.0)
				var ap: Vector3 = (prev["pos"] as Vector3).lerp(f["pos"] as Vector3, frac)
				var at: Vector3 = (prev["tangent"] as Vector3).lerp(f["tangent"] as Vector3, frac).normalized()
				var an: Vector3 = (prev["normal"] as Vector3).lerp(f["normal"] as Vector3, frac).normalized()
				var ab := at.cross(an).normalized()
				anchor_frame = {
					"pos": ap, "tangent": at, "normal": an, "binormal": ab,
					"dist": curl_start_s, "curl_weight": 0.0,
				}
				out_frames.append(anchor_frame)
			break

	var cur_p: Vector3 = anchor_frame["pos"]
	var cur_t: Vector3 = anchor_frame["tangent"]
	var cur_n: Vector3 = anchor_frame["normal"]
	var cur_b: Vector3 = anchor_frame["binormal"]

	var spiral_steps := maxi(16, int(ceil(zone_len / 0.048)))
	var ds := zone_len / float(spiral_steps)
	var s_acc := curl_start_s

	for k in range(1, spiral_steps + 1):
		var u := float(k) / float(spiral_steps)
		var kappa := curl_tightness * eff_curl * (0.48 + 3.25 * pow(u, 1.25))
		var dtheta := kappa * ds
		var c := cos(dtheta)
		var sn := sin(dtheta)
		var next_t := (cur_t * c + cur_n * sn).normalized()
		var next_n := (-cur_t * sn + cur_n * c).normalized()
		var helix_shift := cur_b * (0.12 * eff_curl * u * ds)
		cur_p += (cur_t + next_t).normalized() * ds + helix_shift
		cur_t = next_t
		cur_n = next_n
		s_acc += ds
		out_frames.append({
			"pos": cur_p, "tangent": cur_t, "normal": cur_n, "binormal": cur_b,
			"dist": s_acc, "curl_weight": smoothstep(0.0, 0.82, u),
		})

	return out_frames


func _get_tip_and_lookahead_world() -> Dictionary:
	# The meristem is the advancing end of the stem. The rolled leaf curling above
	# it must not keep flipping the probe across a stationary shadow boundary.
	if (stable_tip or enable_bridge_collision) and _path_3d != null:
		var curve := _path_3d.curve
		var tip := _path_3d.to_global(curve.sample_baked(current_length,true))+Vector3.UP*.082
		var ahead := _path_3d.to_global(curve.sample_baked(minf(max_length,current_length+light_lookahead),true))+Vector3.UP*.082
		return {"tip":tip,"lookahead":ahead}
	var raw := _sample_raw_spine()
	if raw.is_empty():
		return {"tip": global_position, "lookahead": global_position + Vector3.UP * light_lookahead}
	var curled := _apply_spiral_tip_curl(raw)
	var last_raw: Dictionary = raw[raw.size() - 1]
	var last_curled: Dictionary = curled[curled.size() - 1]
	var tip_w := to_global((last_curled["pos"] as Vector3) + (last_raw["normal"] as Vector3) * 0.04)
	var ahead_w := to_global((last_raw["pos"] as Vector3) + (last_raw["tangent"] as Vector3) * light_lookahead + (last_raw["normal"] as Vector3) * 0.05)
	return {"tip": tip_w, "lookahead": ahead_w}


func _rebuild_vine_mesh() -> void:
	var raw_frames := _sample_raw_spine()
	if raw_frames.size() < 2:
		_mesh_instance.mesh = null
		return

	var frames := _apply_spiral_tip_curl(raw_frames)
	if frames.size() < 2:
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	_lit_crease=frames[-1]["pos"]
	var total_len: float = maxf(0.05, float(frames[frames.size() - 1]["dist"]))
	var profile_sides := 8
	var rings: Array = []
	var ring_cols: Array = []
	var ring_u: Array[float] = []

	for i in range(frames.size()):
		var f: Dictionary = frames[i]
		var pos: Vector3 = f["pos"]
		var n: Vector3 = f["normal"]
		var b: Vector3 = f["binormal"]
		var d: float = float(f["dist"])
		var cw: float = float(f["curl_weight"])

		var u := clampf(d / total_len, 0.0, 1.0)
		var taper := pow(clampf(1.0 - u, 0.0, 1.0), 0.52)
		var r_base := maxf(0.006, stem_radius * lerpf(0.22, 1.08, taper))
		if i == frames.size() - 1:
			r_base = 0.004

		var twist := d * stem_twist_rate
		var ring_pts: Array[Vector3] = []
		var cols: Array[Color] = []

		for k in range(profile_sides):
			var ang := TAU * float(k) / float(profile_sides) + twist
			var is_ridge := (k % 2 == 0)
			var rk := r_base * (1.0 if is_ridge else valley_ratio)
			ring_pts.append(pos + (b * cos(ang) + n * sin(ang)) * rk)
			cols.append(Color(0.96 if is_ridge else 0.08, 0.96 if is_ridge else 0.20, cw, 1.0))

		rings.append(ring_pts)
		ring_cols.append(cols)
		ring_u.append(u)

	for i in range(frames.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var c0: Array = ring_cols[i]
		var c1: Array = ring_cols[i + 1]
		var u0: float = ring_u[i]
		var u1: float = ring_u[i + 1]
		for k in range(profile_sides):
			var kn := (k + 1) % profile_sides
			OrigamiGeom.add_flat_quad(
				st, r0[k], r0[kn], r1[kn], r1[k],
				c0[k], c0[kn], c1[kn], c1[k],
				Vector2(float(k) / profile_sides, u0), Vector2(float(k + 1) / profile_sides, u0),
				Vector2(float(k + 1) / profile_sides, u1), Vector2(float(k) / profile_sides, u1)
			)

	_append_origami_leaves_and_tendrils(st, frames, total_len)
	_mesh_instance.mesh = st.commit()
	_update_bridge_collision(raw_frames)


func _append_origami_leaves_and_tendrils(st: SurfaceTool, frames: Array[Dictionary], total_len: float) -> void:
	if leaf_spacing <= 0.05 or leaf_scale <= 0.05:
		return
	var eff_curl: float = lerpf(rest_tip_curl, 1.0, curl_amount)
	var s_leaf := 0.24
	var leaf_idx := 0

	while s_leaf < total_len - 0.12:
		var f := _sample_frame_at_dist(frames, s_leaf)
		var pos: Vector3 = f["pos"]
		var tang: Vector3 = f["tangent"]
		var norm: Vector3 = f["normal"]
		var binorm: Vector3 = f["binormal"]
		var cw: float = float(f["curl_weight"])

		var age_t := clampf((total_len - s_leaf) / 0.48, 0.0, 1.0)
		var pop_open := _ease_out_back(age_t)
		var curl_fold := lerpf(1.0, 0.14, clampf(cw * eff_curl * 1.25, 0.0, 1.0))
		var final_open := clampf(pop_open * curl_fold, 0.05, 1.0)
		var size_grow := clampf(age_t * 1.15, 0.0, 1.0) * lerpf(1.0, 0.58, cw * eff_curl)

		var side := 1.0 if (leaf_idx % 2 == 0) else -1.0
		var rand_phase := sin(float(leaf_idx) * 2.37 + creep_seed)

		var leaf_z := (binorm * (side * 0.78) + tang * (0.48 + 0.16 * rand_phase) + norm * (0.36 + 0.18 * absf(rand_phase))).normalized()
		if cw * eff_curl > 0.08:
			leaf_z = leaf_z.lerp((tang * 0.72 + norm * 0.68).normalized(), cw * eff_curl * 0.72).normalized()

		# A wall runner opens towards the alley or the well. Keep leaves out of the masonry.
		if surface_out!=Vector3.ZERO:
			leaf_z=(leaf_z-surface_out*leaf_z.dot(surface_out)+surface_out*(.19+.26*absf(rand_phase))).normalized()
		var blade_normal:=surface_out if surface_out!=Vector3.ZERO else norm
		var leaf_y := (blade_normal - leaf_z * blade_normal.dot(leaf_z)).normalized()
		if leaf_y.length_squared() < 0.01:
			leaf_y = Vector3.UP
		var roll_ang := side * (0.28 + 0.14 * rand_phase)
		var leaf_x := leaf_y.cross(leaf_z).normalized()
		leaf_y = (leaf_y * cos(roll_ang) + leaf_x * sin(roll_ang)).normalized()
		leaf_x = leaf_y.cross(leaf_z).normalized()

		var size_var := lerpf(0.84, 1.18, 0.5 + 0.5 * sin(float(leaf_idx) * 1.63 + 0.7))
		var tip_diminish := lerpf(1.0, 0.64, smoothstep(0.62, 1.0, s_leaf / maxf(0.1, max_length)))
		var l_len := 0.38 * leaf_scale * size_var * tip_diminish * size_grow
		var l_wid := 0.24 * leaf_scale * size_var * tip_diminish * size_grow

		if enable_bridge_collision and s_leaf >= bridge_origin_distance:
			# Successive paired fan leaves unfold flat enough to support a boot.
			var blade := (binorm*side + tang*.18 + norm*.035).normalized()
			var open := clampf((total_len-s_leaf)/.3,0.0,1.0)*final_open
			OrigamiGeom.append_origami_leaf(st, pos+norm*.048,blade.cross(norm).normalized(),norm,blade,bridge_width*.59,.57,open,s_leaf/total_len,cw)
			OrigamiGeom.append_origami_leaf(st, pos+norm*.046,(-blade).cross(norm).normalized(),norm,-blade,bridge_width*.55,.52,open,s_leaf/total_len,cw)
		var stem_attach := pos + (binorm * side * 0.65 + norm * 0.35).normalized() * (stem_radius * 0.72)
		if surface_out!=Vector3.ZERO:stem_attach=pos+(surface_out*.44+leaf_z*.30)*stem_radius
		var u_vine := clampf(s_leaf / total_len, 0.0, 1.0)
		OrigamiGeom.append_origami_leaf(st, stem_attach, leaf_x, leaf_y, leaf_z, l_len, l_wid, final_open, u_vine, cw)

		if enable_tendrils and (leaf_idx % 2 == 1) and age_t > 0.32:
			_append_paper_tendril(st, pos + (-binorm * side * 0.55 + norm * 0.65).normalized() * (stem_radius * 0.65), tang, norm, binorm, -side, age_t, eff_curl, cw, u_vine, leaf_idx)

		s_leaf += leaf_spacing
		leaf_idx += 1


func _append_paper_tendril(st: SurfaceTool, origin: Vector3, tang: Vector3, norm: Vector3, binorm: Vector3, side: float, age_t: float, eff_curl: float, cw: float, u_vine: float, idx: int) -> void:
	var segs := 9
	var tendril_len := 0.30 * leaf_scale * clampf((age_t - 0.25) / 0.75, 0.0, 1.0)
	if tendril_len < 0.04:
		return
	var axis_out := (binorm * (side * 0.68) + norm * 0.62 + tang * 0.38).normalized()
	var axis_u := tang.cross(axis_out).normalized()
	if axis_u.length_squared() < 0.01:
		axis_u = norm
	var axis_v := axis_out.cross(axis_u).normalized()
	var turns := lerpf(1.45, 2.35, clampf(eff_curl * 0.8 + cw * 0.4, 0.0, 1.0))
	var coil_r := lerpf(0.06, 0.035, eff_curl) * leaf_scale
	var ribbon_w := 0.018 * leaf_scale
	var prev_a := Vector3.ZERO
	var prev_b := Vector3.ZERO
	var prev_m := Vector3.ZERO
	var col_ridge := Color(0.95, 0.95, cw, 1.0)
	var col_edge := Color(0.28, 0.45, cw, 1.0)

	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var theta := t * TAU * turns + float(idx) * 1.1
		var r_here := coil_r * sin(t * PI * 0.88) * (1.0 - 0.35 * t)
		var center := origin + axis_out * (t * tendril_len * lerpf(1.0, 0.65, eff_curl)) + (axis_u * cos(theta) + axis_v * sin(theta)) * r_here
		var radial := (axis_u * cos(theta) + axis_v * sin(theta)).normalized()
		var w_here := ribbon_w * (1.0 - 0.82 * t)
		var p_m := center + radial * (w_here * 0.45)
		var p_a := center + axis_out * w_here
		var p_b := center - axis_out * w_here
		if i > 0:
			OrigamiGeom.add_flat_quad(st, prev_a, prev_m, p_m, p_a, col_edge, col_ridge, col_ridge, col_edge, Vector2(0.0, u_vine), Vector2(0.5, u_vine), Vector2(0.5, u_vine), Vector2(0.0, u_vine))
			OrigamiGeom.add_flat_quad(st, prev_m, prev_b, p_b, p_m, col_ridge, col_edge, col_edge, col_ridge, Vector2(0.5, u_vine), Vector2(1.0, u_vine), Vector2(1.0, u_vine), Vector2(0.5, u_vine))
		prev_a = p_a
		prev_b = p_b
		prev_m = p_m


func _sample_frame_at_dist(frames: Array[Dictionary], target_d: float) -> Dictionary:
	for i in range(frames.size() - 1):
		var a: Dictionary = frames[i]
		var b: Dictionary = frames[i + 1]
		var da: float = float(a["dist"])
		var db: float = float(b["dist"])
		if target_d >= da and target_d <= db:
			var t := clampf((target_d - da) / maxf(0.0001, db - da), 0.0, 1.0)
			var tang := (a["tangent"] as Vector3).lerp(b["tangent"] as Vector3, t).normalized()
			var norm := (a["normal"] as Vector3).lerp(b["normal"] as Vector3, t).normalized()
			var binorm := tang.cross(norm).normalized()
			return {
				"pos": (a["pos"] as Vector3).lerp(b["pos"] as Vector3, t),
				"tangent": tang, "normal": norm, "binormal": binorm,
				"dist": target_d, "curl_weight": lerpf(float(a["curl_weight"]), float(b["curl_weight"]), t),
			}
	return frames[frames.size() - 1]


func _update_bridge_collision(raw_frames: Array[Dictionary]) -> void:
	if not enable_bridge_collision or _bridge_body == null or _bridge_shape == null:
		return
	if raw_frames.size() < 2:
		_bridge_shape.disabled = true
		return
	var usable_len := maxf(0.0, current_length - lerpf(curl_zone_min, curl_zone_max, curl_amount) * (0.7*curl_amount if name=="Vine_CrossAlley" else 0.7))
	if usable_len < bridge_origin_distance + 0.15:
		_bridge_shape.disabled = true
		return
	_bridge_shape.disabled = false
	var p_start: Vector3 = _sample_frame_at_dist(raw_frames,bridge_origin_distance)["pos"]
	var end_frame := _sample_frame_at_dist(raw_frames, usable_len)
	var p_end: Vector3 = end_frame["pos"]
	var mid := (p_start + p_end) * 0.5
	var dir := (p_end - p_start)
	var span := maxf(0.25, dir.length())
	var box := _bridge_shape.shape as BoxShape3D
	box.size = Vector3(bridge_width, 0.18, span)
	_bridge_body.position = mid+Vector3.UP*bridge_vertical_offset
	if span > 0.01:
		var z_axis := dir.normalized()
		var up := Vector3.UP if absf(z_axis.y) < 0.95 else Vector3.RIGHT
		var x_axis := up.cross(z_axis).normalized()
		var y_axis := z_axis.cross(x_axis).normalized()
		_bridge_body.basis = Basis(x_axis, y_axis, z_axis)


static func _ease_out_back(t: float) -> float:
	var c1 := 1.45
	var c3 := c1 + 1.0
	var x := clampf(t, 0.0, 1.0) - 1.0
	return clampf(1.0 + c3 * x * x * x + c1 * x * x, 0.0, 1.08)
