extends RefCounted
## Genuine 3D hollow-cavity handcrafted cotton-paper origami generator.
## Supports drop-in Blender .glb overrides at `res://assets/origami_3d/<archetype>.glb`
## and builds crisp, double-sided faceted 3D paper cavity meshes (Kongming Sky Lantern,
## Traditional Hollow Boat, Folded Paper Scissors, Accordion-Leg Frog, Keeled Swallow/Glider,
## Prism Fire Lance, Standing Wood Figurine) mapped onto the player's cotton-paper shader.

const OVERRIDE_DIR := "res://assets/origami_3d/"

var _pts := PackedVector3Array()
var _nrm := PackedVector3Array()
var _tan := PackedFloat32Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _idx := PackedInt32Array()


static func has_custom_glb(archetype: String) -> bool:
	return ResourceLoader.exists(OVERRIDE_DIR + archetype + ".glb")


static func build_for(archetype: String, stats: Dictionary, paper_mat: Material) -> Dictionary:
	# 1. Drop-in Blender thick-paper asset hook (zero-code upgrade path for future Parrot/Lantern/Boat GLBs)
	var glb_path := OVERRIDE_DIR + archetype + ".glb"
	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			var holder := Node3D.new()
			holder.name = "BlenderOrigami3D_" + archetype
			holder.add_child(inst)
			for child in inst.find_children("*", "MeshInstance3D", true, false):
				var mi := child as MeshInstance3D
				if mi != null:
					mi.material_override = paper_mat.duplicate()
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			return {"node": holder, "procedural": false, "mesh": null}

	# 2. Procedural genuine 3D hollow faceted cotton-paper cavity model!
	var gen = new()
	var skew := clampf(float(stats.get("balance", 0.0)), -0.35, 0.35)
	var sym := clampf(float(stats.get("symmetry", 1.0)), 0.45, 1.0)
	var mesh := gen._generate_archetype(archetype, skew, sym)
	if mesh == null:
		return {}
	var mi := MeshInstance3D.new()
	mi.name = "VolumetricPaper_" + archetype
	mi.mesh = mesh
	mi.material_override = paper_mat.duplicate()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return {"node": mi, "procedural": true, "mesh": mesh}


func _generate_archetype(archetype: String, skew: float, sym: float) -> ArrayMesh:
	_clear()
	match archetype:
		"fire_lantern":
			_build_sky_lantern()
		"fire_handlamp":
			_build_hex_handlamp()
		"wood_boat":
			_build_hollow_boat()
		"wood_pad":
			_build_lotus_pad()
		"wood_scissors":
			_build_paper_scissors()
		"sound_frog":
			_build_hollow_frog()
		"fire_swallow", "fire_moth", "wood_glider", "sound_bird", "sound_moth":
			_build_keeled_flyer(archetype)
		"fire_lance":
			_build_prism_fire_lance()
		"wood_walker":
			_build_standing_woodman()
		"fire_dragon":
			_build_origami_dragon()
		"sound_spinner":
			_build_paper_spinner()
		"wood_shelter":
			_build_pitched_shelter()
		_:
			return null

	# Apply gentle organic asymmetry inherited from the player's actual hand-fold!
	var crooked := (1.0 - sym) * 0.24
	if absf(skew) > 0.01 or crooked > 0.01:
		for i in _pts.size():
			var p := _pts[i]
			p.x += p.y * skew * 0.16
			p.y += p.x * crooked * 0.10
			_pts[i] = p
	return _commit()


func _clear() -> void:
	_pts = PackedVector3Array()
	_nrm = PackedVector3Array()
	_tan = PackedFloat32Array()
	_uv = PackedVector2Array()
	_uv2 = PackedVector2Array()
	_idx = PackedInt32Array()


func _face_tri(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, depth := 2.0, two_sided := true) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var t_dir := (b - a).normalized()
	if t_dir.length_squared() < 1e-8:
		t_dir = Vector3.RIGHT
	# Front cotton face
	var base := _pts.size()
	_push_v(a, n, t_dir, ua, Vector2(depth, 0.0))
	_push_v(b, n, t_dir, ub, Vector2(depth, 0.0))
	_push_v(c, n, t_dir, uc, Vector2(depth, 0.0))
	_idx.append(base)
	_idx.append(base + 1)
	_idx.append(base + 2)
	# Crisp offset inner/verso cotton paper skin so hollow cavities look solid from inside & out
	if two_sided:
		var back_off := -n * 0.0016
		var bbase := _pts.size()
		_push_v(a + back_off, -n, t_dir, ua, Vector2(depth, -1.0))
		_push_v(c + back_off, -n, t_dir, uc, Vector2(depth, -1.0))
		_push_v(b + back_off, -n, t_dir, ub, Vector2(depth, -1.0))
		_idx.append(bbase)
		_idx.append(bbase + 1)
		_idx.append(bbase + 2)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		ua := Vector2(0, 0), ub := Vector2(1, 0), uc := Vector2(1, 1), ud := Vector2(0, 1),
		depth := 2.0, two_sided := true) -> void:
	_face_tri(a, b, c, ua, ub, uc, depth, two_sided)
	_face_tri(a, c, d, ua, uc, ud, depth, two_sided)


func _push_v(p: Vector3, n: Vector3, t: Vector3, uv: Vector2, uv2: Vector2) -> void:
	_pts.append(p)
	_nrm.append(n)
	_tan.append(t.x)
	_tan.append(t.y)
	_tan.append(t.z)
	_tan.append(1.0)
	_uv.append(uv)
	_uv2.append(uv2)


func _commit() -> ArrayMesh:
	if _pts.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _pts
	arrays[Mesh.ARRAY_NORMAL] = _nrm
	arrays[Mesh.ARRAY_TANGENT] = _tan
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2
	arrays[Mesh.ARRAY_INDEX] = _idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## 1. 暖月孔明灯 (True Hollow Inflated 3D Faceted Paper Sky Lantern!)
func _build_sky_lantern() -> void:
	# 8-sided folded accordion paper lantern with hollow open bottom mouth & tapered lantern cap
	var sides := 8
	var rings := [
		{"y": 0.00, "r": 0.088}, # Open bottom mouth rim
		{"y": 0.055, "r": 0.132}, # Lower flare
		{"y": 0.165, "r": 0.158}, # Full puffed paper belly
		{"y": 0.275, "r": 0.138}, # Upper shoulder
		{"y": 0.345, "r": 0.072}, # Crown collar
	]
	var pts: Array = []
	for k in rings.size():
		var row: Array[Vector3] = []
		var rr: float = rings[k].r
		var yy: float = rings[k].y
		for i in sides:
			var ang := TAU * float(i) / float(sides) + PI / 8.0
			# Subtle accordion pleat radius modulation so every vertical crease catches soft shadows
			var pleat := 1.045 if (i % 2 == 0) else 0.955
			row.append(Vector3(cos(ang) * rr * pleat, yy, sin(ang) * rr * pleat))
		pts.append(row)

	for k in range(rings.size() - 1):
		var v0 := float(k) / float(rings.size())
		var v1 := float(k + 1) / float(rings.size())
		for i in sides:
			var j := (i + 1) % sides
			var u0 := float(i) / float(sides)
			var u1 := float(i + 1) / float(sides)
			_quad(pts[k][i], pts[k][j], pts[k + 1][j], pts[k + 1][i],
				Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1), 2.0)

	# Folded peaked paper crown cap closing the top cavity
	var apex := Vector3(0.0, 0.372, 0.0)
	var top_ring: Array = pts[rings.size() - 1]
	for i in sides:
		var j := (i + 1) % sides
		_face_tri(top_ring[i], top_ring[j], apex,
			Vector2(0.2, 0.8), Vector2(0.8, 0.8), Vector2(0.5, 1.0), 3.0)

	# Crisp outward folded paper cuff around the open bottom mouth
	var mouth: Array = pts[0]
	for i in sides:
		var j := (i + 1) % sides
		var a: Vector3 = mouth[i]
		var b: Vector3 = mouth[j]
		var a_out := Vector3(a.x * 1.09, 0.014, a.z * 1.09)
		var b_out := Vector3(b.x * 1.09, 0.014, b.z * 1.09)
		_quad(a, b, b_out, a_out, Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.12), Vector2(0, 0.12), 4.0)

	# Slender crossed paper candle struts spanning the open bottom rim
	for rot: float in [0.0, PI * 0.5]:
		var dir := Vector3(cos(rot), 0.0, sin(rot)) * 0.082
		var side := Vector3(-sin(rot), 0.0, cos(rot)) * 0.008
		_quad(-dir - side + Vector3.UP * 0.012, dir - side + Vector3.UP * 0.012,
			dir + side + Vector3.UP * 0.012, -dir + side + Vector3.UP * 0.012,
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), 3.0)


## 2. 浮溪立体木舟 (True Hollow Pulled-Open Traditional Origami Boat!)
func _build_hollow_boat() -> void:
	# Authentic traditional paper boat pulled open into a true hollow 3D hull + central triangular cabin!
	var bow := Vector3(0.0, 0.145, -0.245)
	var stern := Vector3(0.0, 0.145, 0.245)
	var keel_f := Vector3(0.0, 0.004, -0.155)
	var keel_b := Vector3(0.0, 0.004, 0.155)

	# Outer hollow hull walls (left & right chine + flared gunwales)
	for s: float in [-1.0, 1.0]:
		var chine_f := Vector3(0.068 * s, 0.018, -0.115)
		var chine_m := Vector3(0.095 * s, 0.012, 0.0)
		var chine_b := Vector3(0.068 * s, 0.018, 0.115)
		var gun_f := Vector3(0.105 * s, 0.092, -0.128)
		var gun_m := Vector3(0.128 * s, 0.082, 0.0)
		var gun_b := Vector3(0.105 * s, 0.092, 0.128)
		var lip_m := Vector3(0.114 * s, 0.058, 0.0) # Folded turned-down paper rim along side!

		# Bottom hull floor facets (closed watertight paper bottom!)
		if s > 0.0:
			_face_tri(keel_f, chine_f, chine_m, Vector2(0.5, 0.1), Vector2(0.8, 0.25), Vector2(0.85, 0.5), 2.0)
			_face_tri(keel_f, chine_m, keel_b, Vector2(0.5, 0.1), Vector2(0.85, 0.5), Vector2(0.5, 0.9), 2.0)
			_face_tri(keel_b, chine_m, chine_b, Vector2(0.5, 0.9), Vector2(0.85, 0.5), Vector2(0.8, 0.75), 2.0)
		else:
			_face_tri(keel_f, chine_m, chine_f, Vector2(0.5, 0.1), Vector2(0.15, 0.5), Vector2(0.2, 0.25), 2.0)
			_face_tri(keel_f, keel_b, chine_m, Vector2(0.5, 0.1), Vector2(0.5, 0.9), Vector2(0.15, 0.5), 2.0)
			_face_tri(keel_b, chine_b, chine_m, Vector2(0.5, 0.9), Vector2(0.2, 0.75), Vector2(0.15, 0.5), 2.0)

		# Rising hollow side walls + raised bow/stern prows!
		var w1 := [chine_f, chine_m, gun_m, gun_f]
		var w2 := [chine_m, chine_b, gun_b, gun_m]
		if s > 0.0:
			_quad(w1[0], w1[1], w1[2], w1[3], Vector2(0.1, 0.2), Vector2(0.5, 0.2), Vector2(0.5, 0.8), Vector2(0.1, 0.8), 2.0)
			_quad(w2[0], w2[1], w2[2], w2[3], Vector2(0.5, 0.2), Vector2(0.9, 0.2), Vector2(0.9, 0.8), Vector2(0.5, 0.8), 2.0)
			_face_tri(keel_f, bow, gun_f, Vector2(0.5, 0.0), Vector2(0.5, 0.4), Vector2(0.9, 0.2), 3.0)
			_face_tri(keel_f, gun_f, chine_f, Vector2(0.5, 0.0), Vector2(0.9, 0.2), Vector2(0.8, 0.15), 3.0)
			_face_tri(keel_b, gun_b, stern, Vector2(0.5, 1.0), Vector2(0.9, 0.8), Vector2(0.5, 0.6), 3.0)
			_face_tri(keel_b, chine_b, gun_b, Vector2(0.5, 1.0), Vector2(0.8, 0.85), Vector2(0.9, 0.8), 3.0)
			# Iconic folded paper cuff rim folded down along outside
			_face_tri(gun_f, gun_m, lip_m, Vector2(0.1, 0.8), Vector2(0.5, 0.8), Vector2(0.5, 0.6), 4.0)
			_face_tri(gun_m, gun_b, lip_m, Vector2(0.5, 0.8), Vector2(0.9, 0.8), Vector2(0.5, 0.6), 4.0)
		else:
			_quad(w1[1], w1[0], w1[3], w1[2], Vector2(0.5, 0.2), Vector2(0.1, 0.2), Vector2(0.1, 0.8), Vector2(0.5, 0.8), 2.0)
			_quad(w2[1], w2[0], w2[3], w2[2], Vector2(0.9, 0.2), Vector2(0.5, 0.2), Vector2(0.5, 0.8), Vector2(0.9, 0.8), 2.0)
			_face_tri(keel_f, gun_f, bow, Vector2(0.5, 0.0), Vector2(0.1, 0.2), Vector2(0.5, 0.4), 3.0)
			_face_tri(keel_f, chine_f, gun_f, Vector2(0.5, 0.0), Vector2(0.2, 0.15), Vector2(0.1, 0.2), 3.0)
			_face_tri(keel_b, stern, gun_b, Vector2(0.5, 1.0), Vector2(0.5, 0.6), Vector2(0.1, 0.8), 3.0)
			_face_tri(keel_b, gun_b, chine_b, Vector2(0.5, 1.0), Vector2(0.1, 0.8), Vector2(0.2, 0.85), 3.0)
			_face_tri(gun_m, gun_f, lip_m, Vector2(0.5, 0.8), Vector2(0.1, 0.8), Vector2(0.5, 0.6), 4.0)
			_face_tri(gun_b, gun_m, lip_m, Vector2(0.9, 0.8), Vector2(0.5, 0.8), Vector2(0.5, 0.6), 4.0)

	# Iconic central triangular folded paper pyramid rising from the hollow hull interior!
	var sail_peak := Vector3(0.0, 0.185, 0.0)
	var b_f := Vector3(0.0, 0.024, -0.095)
	var b_b := Vector3(0.0, 0.024, 0.095)
	var b_l := Vector3(-0.056, 0.024, 0.0)
	var b_r := Vector3(0.056, 0.024, 0.0)
	_face_tri(b_f, b_r, sail_peak, Vector2(0.5, 0.2), Vector2(0.8, 0.5), Vector2(0.5, 0.9), 3.0)
	_face_tri(b_r, b_b, sail_peak, Vector2(0.8, 0.5), Vector2(0.5, 0.8), Vector2(0.5, 0.9), 3.0)
	_face_tri(b_b, b_l, sail_peak, Vector2(0.5, 0.8), Vector2(0.2, 0.5), Vector2(0.5, 0.9), 3.0)
	_face_tri(b_l, b_f, sail_peak, Vector2(0.2, 0.5), Vector2(0.5, 0.2), Vector2(0.5, 0.9), 3.0)


## 3. 折木纸剪 (Crafted 3D Folded Paper Scissors with Twin Hollow Finger Loops!)
func _build_paper_scissors() -> void:
	# Two crossed 3D V-folded triangular paper blades + two hollow octagonal folded paper finger rings!
	for s: float in [-1.0, 1.0]:
		var y_base := 0.022 + (0.010 if s > 0.0 else 0.0)
		var pivot := Vector3(0.0, y_base, -0.015)
		var tip := Vector3(0.062 * s, y_base + 0.008, -0.225)
		var ridge := Vector3(0.024 * s, y_base + 0.026, -0.105)
		var edge_out := Vector3(0.038 * s, y_base + 0.002, -0.045)
		var neck := Vector3(-0.022 * s, y_base + 0.004, 0.055)
		# Crisp 3D V-ridge folded paper blade
		_face_tri(pivot, ridge, tip, Vector2(0.5, 0.5), Vector2(0.7, 0.2), Vector2(0.5, 0.0), 3.0)
		_face_tri(pivot, edge_out, ridge, Vector2(0.5, 0.5), Vector2(0.8, 0.4), Vector2(0.7, 0.2), 3.0)
		_face_tri(edge_out, tip, ridge, Vector2(0.8, 0.4), Vector2(0.5, 0.0), Vector2(0.7, 0.2), 3.0)
		# Folded handle shank leading back to finger ring
		_quad(pivot + Vector3(-0.010 * s, 0.0, 0.0), pivot + Vector3(0.014 * s, 0.014, 0.0),
			neck + Vector3(0.014 * s, 0.012, 0.0), neck + Vector3(-0.012 * s, 0.0, 0.0),
			Vector2(0.3, 0.5), Vector2(0.7, 0.5), Vector2(0.7, 0.8), Vector2(0.3, 0.8), 3.0)
		# Hollow 3D octagonal folded paper finger loop!
		var loop_c := Vector3(-0.058 * s, y_base + 0.006, 0.125)
		var segs := 8
		var r_out := 0.056
		var r_in := 0.032
		var h_wall := 0.038
		for i in segs:
			var a0 := TAU * float(i) / float(segs)
			var a1 := TAU * float(i + 1) / float(segs)
			var p0 := loop_c + Vector3(cos(a0) * r_out, 0.0, sin(a0) * r_out * 1.15)
			var p1 := loop_c + Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out * 1.15)
			var q0 := loop_c + Vector3(cos(a0) * r_in, 0.0, sin(a0) * r_in * 1.15)
			var q1 := loop_c + Vector3(cos(a1) * r_in, 0.0, sin(a1) * r_in * 1.15)
			var up := Vector3.UP * h_wall
			_quad(p0, p1, p1 + up, p0 + up, Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.5), Vector2(0, 0.5), 3.0)
			_quad(q1, q0, q0 + up, q1 + up, Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.5), Vector2(0, 0.5), 3.0)
			_quad(p0 + up, q0 + up, q1 + up, p1 + up, Vector2(0, 0.5), Vector2(1, 0.5), Vector2(1, 1), Vector2(0, 1), 3.0)
	# Folded paper brad pin at the hinge center
	var pin_top := Vector3(0.0, 0.054, -0.015)
	for i in 6:
		var a0 := TAU * float(i) / 6.0
		var a1 := TAU * float(i + 1) / 6.0
		var r := 0.016
		_face_tri(Vector3(cos(a0) * r, 0.036, -0.015 + sin(a0) * r),
			Vector3(cos(a1) * r, 0.036, -0.015 + sin(a1) * r), pin_top,
			Vector2(0.4, 0.4), Vector2(0.6, 0.4), Vector2(0.5, 0.6), 4.0)


## 4. 鸣铃声蛙 (True 3D Hollow Puffed Origami Frog with Accordion Spring Legs!)
func _build_hollow_frog() -> void:
	var nose := Vector3(0.0, 0.072, -0.165)
	var crest := Vector3(0.0, 0.132, -0.025)
	var rump := Vector3(0.0, 0.052, 0.125)
	var belly_f := Vector3(0.0, 0.028, -0.095)
	var belly_b := Vector3(0.0, 0.024, 0.085)

	for s: float in [-1.0, 1.0]:
		var shoulder := Vector3(0.082 * s, 0.074, -0.062)
		var hip := Vector3(0.096 * s, 0.062, 0.068)
		var flank := Vector3(0.068 * s, 0.022, 0.0)
		# Puffed triangular hollow dorsal back + slanted sides
		if s > 0.0:
			_face_tri(nose, crest, shoulder, Vector2(0.5, 0.1), Vector2(0.5, 0.5), Vector2(0.85, 0.35), 2.0)
			_face_tri(crest, rump, hip, Vector2(0.5, 0.5), Vector2(0.5, 0.9), Vector2(0.9, 0.7), 2.0)
			_face_tri(crest, hip, shoulder, Vector2(0.5, 0.5), Vector2(0.9, 0.7), Vector2(0.85, 0.35), 2.0)
			_face_tri(nose, shoulder, belly_f, Vector2(0.5, 0.1), Vector2(0.85, 0.35), Vector2(0.5, 0.25), 2.0)
			_face_tri(shoulder, flank, belly_f, Vector2(0.85, 0.35), Vector2(0.8, 0.5), Vector2(0.5, 0.25), 2.0)
			_face_tri(shoulder, hip, flank, Vector2(0.85, 0.35), Vector2(0.9, 0.7), Vector2(0.8, 0.5), 2.0)
			_face_tri(hip, belly_b, flank, Vector2(0.9, 0.7), Vector2(0.5, 0.8), Vector2(0.8, 0.5), 2.0)
		else:
			_face_tri(nose, shoulder, crest, Vector2(0.5, 0.1), Vector2(0.15, 0.35), Vector2(0.5, 0.5), 2.0)
			_face_tri(crest, hip, rump, Vector2(0.5, 0.5), Vector2(0.1, 0.7), Vector2(0.5, 0.9), 2.0)
			_face_tri(crest, shoulder, hip, Vector2(0.5, 0.5), Vector2(0.15, 0.35), Vector2(0.1, 0.7), 2.0)
			_face_tri(nose, belly_f, shoulder, Vector2(0.5, 0.1), Vector2(0.5, 0.25), Vector2(0.15, 0.35), 2.0)
			_face_tri(shoulder, belly_f, flank, Vector2(0.15, 0.35), Vector2(0.5, 0.25), Vector2(0.2, 0.5), 2.0)
			_face_tri(shoulder, flank, hip, Vector2(0.15, 0.35), Vector2(0.2, 0.5), Vector2(0.1, 0.7), 2.0)
			_face_tri(hip, flank, belly_b, Vector2(0.1, 0.7), Vector2(0.2, 0.5), Vector2(0.5, 0.8), 2.0)

		# Iconic Z-folded accordion spring hind leg + splayed paper toes!
		var knee := Vector3(0.124 * s, 0.044, 0.145)
		var ankle := Vector3(0.088 * s, 0.022, 0.095)
		var foot := Vector3(0.142 * s, 0.004, 0.175)
		_quad(hip, hip + Vector3(-0.022 * s, -0.015, 0.0), knee + Vector3(-0.022 * s, 0.0, 0.0), knee,
			Vector2(0.2, 0.6), Vector2(0.5, 0.6), Vector2(0.5, 0.8), Vector2(0.2, 0.8), 3.0)
		_quad(knee, knee + Vector3(-0.022 * s, 0.0, 0.0), ankle + Vector3(-0.022 * s, 0.0, 0.0), ankle,
			Vector2(0.2, 0.7), Vector2(0.5, 0.7), Vector2(0.5, 0.85), Vector2(0.2, 0.85), 3.0)
		_face_tri(ankle, foot, foot + Vector3(-0.045 * s, 0.0, 0.008),
			Vector2(0.3, 0.8), Vector2(0.7, 1.0), Vector2(0.3, 1.0), 3.0)

		# Folded front support legs
		var f_elbow := Vector3(0.105 * s, 0.036, -0.095)
		var f_paw := Vector3(0.118 * s, 0.004, -0.142)
		_quad(shoulder, shoulder + Vector3(-0.018 * s, -0.014, 0.0), f_elbow + Vector3(-0.018 * s, 0.0, 0.0), f_elbow,
			Vector2(0.2, 0.2), Vector2(0.4, 0.2), Vector2(0.4, 0.4), Vector2(0.2, 0.4), 3.0)
		_face_tri(f_elbow, f_paw, f_paw + Vector3(-0.032 * s, 0.0, 0.012),
			Vector2(0.2, 0.1), Vector2(0.5, 0.0), Vector2(0.3, 0.2), 3.0)


## 5. 破藤火燕 / 乘风木鸢 / 传声纸雀 / 折剪声蝶 (Deep 3D Keeled Body + Cambered Dihedral Wings!)
func _build_keeled_flyer(archetype: String) -> void:
	var is_moth := archetype in ["sound_moth", "fire_moth"]
	var is_glider := archetype == "wood_glider"
	var span := 0.275 if is_glider else (0.245 if is_moth else 0.225)
	var length := 0.265 if is_glider else (0.175 if is_moth else 0.240)
	var wing_y := 0.088 if is_moth else 0.068
	var nose := Vector3(0.0, 0.048, -length)
	var spine_m := Vector3(0.0, 0.064 if is_moth else 0.056, -length * 0.12)
	var spine_b := Vector3(0.0, 0.044, length * 0.72)
	var keel_m := Vector3(0.0, 0.004, -length * 0.05)
	var keel_b := Vector3(0.0, 0.012, length * 0.56)

	for s: float in [-1.0, 1.0]:
		var sh_in := Vector3(0.026 * s, 0.058, -length * 0.30)
		var sh_mid := Vector3(span * 0.52 * s, wing_y * 0.92, -length * 0.06)
		var w_tip := Vector3(span * s, wing_y + (0.042 if is_moth else 0.026), length * (0.08 if is_moth else 0.34))
		var w_trail := Vector3(span * 0.48 * s, wing_y * 0.78, length * 0.52)
		var tail_tip := Vector3(0.068 * s, 0.052, length * 0.88)

		# Deep 3D folded V-keel fuselage underneath!
		if s > 0.0:
			_face_tri(nose, keel_m, sh_in, Vector2(0.5, 0.0), Vector2(0.5, 0.45), Vector2(0.62, 0.35), 3.0)
			_face_tri(sh_in, keel_m, keel_b, Vector2(0.62, 0.35), Vector2(0.5, 0.45), Vector2(0.5, 0.85), 3.0)
			_face_tri(sh_in, keel_b, spine_b, Vector2(0.62, 0.35), Vector2(0.5, 0.85), Vector2(0.55, 0.8), 3.0)
			# Swept 3D cambered dihedral wing panels (inner + outer angled facet!)
			_face_tri(nose, sh_in, sh_mid, Vector2(0.5, 0.0), Vector2(0.62, 0.35), Vector2(0.82, 0.45), 2.0)
			_face_tri(sh_in, spine_m, w_trail, Vector2(0.62, 0.35), Vector2(0.5, 0.5), Vector2(0.78, 0.78), 2.0)
			_face_tri(sh_in, w_trail, sh_mid, Vector2(0.62, 0.35), Vector2(0.78, 0.78), Vector2(0.82, 0.45), 2.0)
			_face_tri(sh_mid, w_trail, w_tip, Vector2(0.82, 0.45), Vector2(0.78, 0.78), Vector2(1.0, 0.65), 2.0)
			# Forked paper tail feather
			_face_tri(spine_m, spine_b, tail_tip, Vector2(0.5, 0.5), Vector2(0.5, 0.85), Vector2(0.75, 1.0), 2.0)
		else:
			_face_tri(nose, sh_in, keel_m, Vector2(0.5, 0.0), Vector2(0.38, 0.35), Vector2(0.5, 0.45), 3.0)
			_face_tri(sh_in, keel_b, keel_m, Vector2(0.38, 0.35), Vector2(0.5, 0.85), Vector2(0.5, 0.45), 3.0)
			_face_tri(sh_in, spine_b, keel_b, Vector2(0.38, 0.35), Vector2(0.45, 0.8), Vector2(0.5, 0.85), 3.0)
			_face_tri(nose, sh_mid, sh_in, Vector2(0.5, 0.0), Vector2(0.18, 0.45), Vector2(0.38, 0.35), 2.0)
			_face_tri(sh_in, w_trail, spine_m, Vector2(0.38, 0.35), Vector2(0.22, 0.78), Vector2(0.5, 0.5), 2.0)
			_face_tri(sh_in, sh_mid, w_trail, Vector2(0.38, 0.35), Vector2(0.18, 0.45), Vector2(0.22, 0.78), 2.0)
			_face_tri(sh_mid, w_tip, w_trail, Vector2(0.18, 0.45), Vector2(0.0, 0.65), Vector2(0.22, 0.78), 2.0)
			_face_tri(spine_m, tail_tip, spine_b, Vector2(0.5, 0.5), Vector2(0.25, 1.0), Vector2(0.5, 0.85), 2.0)


## 6. 炽焰破藤矢 (Hollow 3D Folded Prism Arrowhead Dart + Stabilizer Fins!)
func _build_prism_fire_lance() -> void:
	var tip := Vector3(0.0, 0.088, -0.275)
	var base_ring := [
		Vector3(0.0, 0.142, 0.065),
		Vector3(0.095, 0.062, 0.065),
		Vector3(0.0, 0.012, 0.065),
		Vector3(-0.095, 0.062, 0.065),
	]
	for i in 4:
		var j := (i + 1) % 4
		_face_tri(base_ring[i], base_ring[j], tip,
			Vector2(0.2, 0.8), Vector2(0.8, 0.8), Vector2(0.5, 0.0), 3.0)
	# Swept paper stabilizer fins + crouched folded base cradle
	for s: float in [-1.0, 1.0]:
		var f_root := Vector3(0.048 * s, 0.062, -0.02)
		var f_back := Vector3(0.048 * s, 0.062, 0.145)
		var f_tip := Vector3(0.185 * s, 0.032, 0.165)
		_face_tri(f_root, f_tip, f_back, Vector2(0.5, 0.4), Vector2(1.0, 0.9), Vector2(0.5, 0.9), 2.0)
	# Dorsal stabilizer fin
	_face_tri(Vector3(0.0, 0.118, -0.04), Vector3(0.0, 0.215, 0.155), Vector3(0.0, 0.118, 0.155),
		Vector2(0.5, 0.3), Vector2(0.5, 1.0), Vector2(0.8, 0.9), 2.0)


## 7. 轻木行偶 (Standing 3D Folded Thick-Paper Figurine with Conical Paper Hat!)
func _build_standing_woodman() -> void:
	# Hollow tapered 4-sided paper cloak torso
	var bot := [
		Vector3(-0.095, 0.072, -0.075), Vector3(0.095, 0.072, -0.075),
		Vector3(0.095, 0.072, 0.075), Vector3(-0.095, 0.072, 0.075),
	]
	var top := [
		Vector3(-0.065, 0.245, -0.055), Vector3(0.065, 0.245, -0.055),
		Vector3(0.065, 0.245, 0.055), Vector3(-0.065, 0.245, 0.055),
	]
	for i in 4:
		var j := (i + 1) % 4
		_quad(bot[i], bot[j], top[j], top[i], Vector2(0, 0.2), Vector2(1, 0.2), Vector2(1, 0.8), Vector2(0, 0.8), 3.0)
	# Wide conical folded paper hat (斗笠)
	var hat_apex := Vector3(0.0, 0.365, 0.0)
	for i in 6:
		var a0 := TAU * float(i) / 6.0
		var a1 := TAU * float(i + 1) / 6.0
		var r := 0.138
		_face_tri(Vector3(cos(a0) * r, 0.258, sin(a0) * r),
			Vector3(cos(a1) * r, 0.258, sin(a1) * r), hat_apex,
			Vector2(0.2, 0.8), Vector2(0.8, 0.8), Vector2(0.5, 1.0), 3.0)
	# Twin folded paper legs + angled pushing sleeves
	for s: float in [-1.0, 1.0]:
		var lx := 0.048 * s
		_quad(Vector3(lx - 0.022, 0.0, -0.025), Vector3(lx + 0.022, 0.0, -0.025),
			Vector3(lx + 0.022, 0.078, -0.025), Vector3(lx - 0.022, 0.078, -0.025),
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), 3.0)
		_quad(Vector3(lx + 0.022, 0.0, -0.025), Vector3(lx + 0.022, 0.0, 0.025),
			Vector3(lx + 0.022, 0.078, 0.025), Vector3(lx + 0.022, 0.078, -0.025),
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), 3.0)
		# Forward-reaching folded paper arms
		_quad(Vector3(0.075 * s, 0.215, -0.02), Vector3(0.115 * s, 0.165, -0.145),
			Vector3(0.085 * s, 0.142, -0.145), Vector3(0.065 * s, 0.175, -0.02),
			Vector2(0.1, 0.2), Vector2(0.9, 0.2), Vector2(0.9, 0.7), Vector2(0.1, 0.7), 3.0)


## 8. 炽翼火龙 (Ridged 3D Origami Dragon!)
func _build_origami_dragon() -> void:
	_build_keeled_flyer("fire_swallow")
	# Add raised neck crest + forked folded tail spine
	var neck_base := Vector3(0.0, 0.056, -0.14)
	var head_top := Vector3(0.0, 0.178, -0.255)
	var snout := Vector3(0.0, 0.142, -0.345)
	for s: float in [-1.0, 1.0]:
		var side := Vector3(0.032 * s, 0.092, -0.205)
		_face_tri(neck_base, head_top, side, Vector2(0.4, 0.3), Vector2(0.5, 0.8), Vector2(0.7, 0.5), 3.0)
		_face_tri(head_top, snout, side, Vector2(0.5, 0.8), Vector2(0.5, 1.0), Vector2(0.7, 0.5), 3.0)


## 9. 回响纸蜻蜓 / 旋翼 (3D Pitched Pinwheel Rotor!)
func _build_paper_spinner() -> void:
	var hub_t := Vector3(0.0, 0.078, 0.0)
	var hub_b := Vector3(0.0, 0.012, 0.0)
	for i in 4:
		var ang := PI * 0.5 * float(i)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-sin(ang), 0.0, cos(ang))
		var p1 := dir * 0.035 + Vector3.UP * 0.052
		var p2 := dir * 0.215 + side * 0.048 + Vector3.UP * 0.088
		var p3 := dir * 0.185 - side * 0.056 + Vector3.UP * 0.032
		_face_tri(hub_t, p1, p2, Vector2(0.5, 0.5), Vector2(0.6, 0.4), Vector2(1.0, 0.2), 2.0)
		_face_tri(hub_b, p3, p2, Vector2(0.5, 0.5), Vector2(0.8, 0.8), Vector2(1.0, 0.2), 2.0)


## 10. 折木纸檐 (3D Pitched Hollow Paper Pavilion Roof!)
func _build_pitched_shelter() -> void:
	var ridge_f := Vector3(0.0, 0.195, -0.185)
	var ridge_b := Vector3(0.0, 0.195, 0.185)
	for s: float in [-1.0, 1.0]:
		var eave_f := Vector3(0.195 * s, 0.012, -0.205)
		var eave_b := Vector3(0.195 * s, 0.012, 0.205)
		if s > 0.0:
			_quad(ridge_f, ridge_b, eave_b, eave_f, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), 3.0)
		else:
			_quad(ridge_b, ridge_f, eave_f, eave_b, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), 3.0)


## 11. 手提六角纸灯笼 (True Hollow 6-Sided Paper Hand Lantern with Folded Bail!)
func _build_hex_handlamp() -> void:
	var sides := 6
	var rings := [
		{"y": 0.004, "r": 0.088},
		{"y": 0.042, "r": 0.112},
		{"y": 0.228, "r": 0.118},
		{"y": 0.278, "r": 0.072},
	]
	var pts: Array = []
	for k in rings.size():
		var row: Array[Vector3] = []
		var rr: float = rings[k].r
		var yy: float = rings[k].y
		for i in sides:
			var ang := TAU * float(i) / float(sides)
			row.append(Vector3(cos(ang) * rr, yy, sin(ang) * rr))
		pts.append(row)
	for k in range(rings.size() - 1):
		for i in sides:
			var j := (i + 1) % sides
			_quad(pts[k][i], pts[k][j], pts[k + 1][j], pts[k + 1][i],
				Vector2(float(i) / 6.0, float(k) / 3.0), Vector2(float(i + 1) / 6.0, float(k) / 3.0),
				Vector2(float(i + 1) / 6.0, float(k + 1) / 3.0), Vector2(float(i) / 6.0, float(k + 1) / 3.0), 2.5)
	# Bottom hex collar tray & arched folded paper carrying handle
	var center_b := Vector3(0.0, 0.012, 0.0)
	for i in sides:
		var j := (i + 1) % sides
		_face_tri(pts[0][j], pts[0][i], center_b, Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.5, 0.5), 3.0)
	var prev_a := Vector3(-0.072, 0.272, -0.008)
	var prev_b := Vector3(-0.072, 0.272, 0.008)
	for step_i in range(1, 9):
		var u := float(step_i) / 8.0
		var ang := lerpf(PI, 0.0, u)
		var cx := cos(ang) * 0.074
		var cy := 0.272 + sin(ang) * 0.088
		var cur_a := Vector3(cx, cy, -0.008)
		var cur_b := Vector3(cx, cy, 0.008)
		_quad(prev_a, prev_b, cur_b, cur_a, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), 3.5)
		prev_a = cur_a
		prev_b = cur_b


## 12. 瓦楞荷叶浮垫 (3D Corrugated Radial-Pleat Buoyant Lotus Leaf Pad!)
func _build_lotus_pad() -> void:
	var segs := 16
	var center := Vector3(0.0, 0.018, 0.0)
	var inner_r := 0.108
	var outer_r := 0.232
	for i in segs:
		var j := (i + 1) % segs
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(j) / float(segs)
		# Crisp alternating mountain/valley corrugation pleats radiating from center
		var y_in0 := 0.012 + (0.020 if i % 2 == 0 else 0.0)
		var y_in1 := 0.012 + (0.020 if j % 2 == 0 else 0.0)
		var y_out0 := 0.030 + (0.026 if i % 2 == 0 else 0.004)
		var y_out1 := 0.030 + (0.026 if j % 2 == 0 else 0.004)
		var p_in0 := Vector3(cos(a0) * inner_r, y_in0, sin(a0) * inner_r)
		var p_in1 := Vector3(cos(a1) * inner_r, y_in1, sin(a1) * inner_r)
		var p_out0 := Vector3(cos(a0) * outer_r, y_out0, sin(a0) * outer_r)
		var p_out1 := Vector3(cos(a1) * outer_r, y_out1, sin(a1) * outer_r)
		_face_tri(center, p_in0, p_in1, Vector2(0.5, 0.5), Vector2(0.5 + 0.25 * cos(a0), 0.5 + 0.25 * sin(a0)),
			Vector2(0.5 + 0.25 * cos(a1), 0.5 + 0.25 * sin(a1)), 2.5)
		_quad(p_in0, p_out0, p_out1, p_in1,
			Vector2(0.5 + 0.25 * cos(a0), 0.5 + 0.25 * sin(a0)), Vector2(0.5 + 0.48 * cos(a0), 0.5 + 0.48 * sin(a0)),
			Vector2(0.5 + 0.48 * cos(a1), 0.5 + 0.48 * sin(a1)), Vector2(0.5 + 0.25 * cos(a1), 0.5 + 0.25 * sin(a1)), 2.5)
