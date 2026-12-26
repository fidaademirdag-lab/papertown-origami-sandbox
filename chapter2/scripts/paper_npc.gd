extends Node3D
## Chapter 2 Paper Town NPCs:
## Mounts handcrafted origami GLBs for Mark (`01_Origami_Mark.glb`) and Corner the Dog (`02_Origami_Corner_Dog.glb`),
## and low-poly folded-paper silhouettes for Gatekeeper and the Twins.

const MARK_GLB := preload("res://assets/npc/01_Origami_Mark.glb")
const CORNER_GLB := preload("res://assets/npc/02_Origami_Corner_Dog.glb")

var npc_id: String = ""
var display_name: String = "纸人"
var role: String = "gatekeeper"
var home_pos: Vector3 = Vector3.ZERO
var target_pos: Vector3 = Vector3.ZERO
var is_sleeping: bool = false
var is_speaking: bool = false
var is_moving: bool = false
var talk_accent: Color = Color("#4d6280")

var _body_pivot := Node3D.new()
var _head_pivot := Node3D.new()
var _arm_l := Node3D.new()
var _arm_r := Node3D.new()
var _lamp_light: OmniLight3D = null
var _lamp_paper: MeshInstance3D

func carry_lantern(on: bool):
	if _lamp_light:_lamp_light.visible=on
	if _lamp_paper:_lamp_paper.visible=on

var _age: float = 0.0
var _step_phase: float = 0.0
var _height_scale: float = 1.0
var _uses_glb: bool = false
var _head_height: float = 1.56


func setup(p_id: String, p_name: String, p_role: String, p_pos: Vector3, p_yaw: float = 0.0, p_sleep: bool = false) -> void:
	npc_id = p_id
	display_name = p_name
	role = p_role
	home_pos = p_pos
	target_pos = p_pos
	is_sleeping = p_sleep
	position = p_pos
	rotation.y = p_yaw
	name = "PaperNPC_" + p_id

	add_child(_body_pivot)
	_build_geometry()


func _paper_mat(hex: String, rough := 0.88, emit_hex := "", emit_e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = rough
	m.metallic = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if not emit_hex.is_empty():
		m.emission_enabled = true
		m.emission = Color(emit_hex)
		m.emission_energy_multiplier = emit_e
	return m


func _mesh(shape: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shape
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	(parent if parent != null else _body_pivot).add_child(mi)
	return mi


func _mount_glb(packed: PackedScene) -> void:
	_uses_glb = true
	# The GLB has its own limbs. Parent the unused procedural pivots for ownership.
	for pivot in [_head_pivot,_arm_l,_arm_r]:
		_body_pivot.add_child(pivot)
	var inst := packed.instantiate()
	_body_pivot.add_child(inst)
	for child in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat is StandardMaterial3D:
				var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(s, dup)


func _build_geometry() -> void:
	if role == "mark":
		talk_accent = Color("#8f5532")
		_height_scale = 1.14
		_head_height = 1.22
		_body_pivot.scale = Vector3.ONE * _height_scale
		_mount_glb(MARK_GLB)
		return
	if role == "corner":
		talk_accent = Color("#b87b2e")
		_height_scale = 1.06
		_head_height = 0.48
		_body_pivot.scale = Vector3.ONE * _height_scale
		_mount_glb(CORNER_GLB)
		return

	var cloak_col := "#e5dccb"
	var trim_col := "#495d7a"
	var head_col := "#f6efe2"
	var hat_col := "#3a4a63"
	_height_scale = 1.0
	_head_height = 1.56
	match role:
		"gatekeeper":
			cloak_col = "#dcd2bf"
			trim_col = "#3f536e"
			hat_col = "#2f3f58"
			talk_accent = Color("#3f5a7a")
			_height_scale = 1.04
		"binder":
			cloak_col = "#b5c8ae"
			trim_col = "#3e695c"
			hat_col = "#815938"
			_height_scale = 0.99
		"dyer":
			cloak_col = "#d99c6f"
			trim_col = "#7c4341"
			hat_col = "#c05c43"
			_height_scale = 0.93
		"twin_sister":
			cloak_col = "#f0d4c2"
			trim_col = "#b86853"
			hat_col = "#c97458"
			talk_accent = Color("#b5644a")
			_height_scale = 0.74
		"twin_brother":
			cloak_col = "#c8dbe0"
			trim_col = "#487482"
			hat_col = "#568391"
			talk_accent = Color("#467584")
			_height_scale = 0.72

	_body_pivot.scale = Vector3.ONE * _height_scale

	var m_cloak := _paper_mat(cloak_col)
	var m_trim := _paper_mat(trim_col)
	var m_head := _paper_mat(head_col, 0.84)
	var m_hat := _paper_mat(hat_col)

	for sx in [-0.11, 0.11]:
		var foot := BoxMesh.new()
		foot.size = Vector3(0.11, 0.14, 0.17)
		_mesh(foot, m_hat, Vector3(sx, 0.07, 0.02))

	var torso := CylinderMesh.new()
	torso.top_radius = 0.15
	torso.bottom_radius = 0.31
	torso.height = 0.92
	torso.radial_segments = 6
	_mesh(torso, m_cloak, Vector3(0.0, 0.60, 0.0))

	var collar := CylinderMesh.new()
	collar.top_radius = 0.16
	collar.bottom_radius = 0.27
	collar.height = 0.22
	collar.radial_segments = 6
	_mesh(collar, m_trim, Vector3(0.0, 0.99, 0.0))

	_head_pivot.position = Vector3(0.0, 1.15, 0.0)
	_body_pivot.add_child(_head_pivot)

	var head := CylinderMesh.new()
	head.top_radius = 0.165
	head.bottom_radius = 0.175
	head.height = 0.30
	head.radial_segments = 8
	_mesh(head, m_head, Vector3(0.0, 0.15, 0.0), Vector3.ZERO, _head_pivot)

	# A blank, faceted face follows the same paper language as Mark and Chloe.

	if role == "gatekeeper":
		var brim := CylinderMesh.new()
		brim.top_radius = 0.24
		brim.bottom_radius = 0.26
		brim.height = 0.035
		brim.radial_segments = 6
		_mesh(brim, m_hat, Vector3(0.0, 0.30, 0.02), Vector3(-0.08, 0.0, 0.0), _head_pivot)
		var crown := CylinderMesh.new()
		crown.top_radius = 0.04
		crown.bottom_radius = 0.18
		crown.height = 0.22
		crown.radial_segments = 4
		_mesh(crown, m_hat, Vector3(0.0, 0.42, 0.0), Vector3(-0.08, PI * 0.25, 0.0), _head_pivot)
	elif role == "twin_sister":
		for sx in [-0.14, 0.14]:
			var bow := PrismMesh.new()
			bow.size = Vector3(0.11, 0.11, 0.05)
			_mesh(bow, m_hat, Vector3(sx, 0.28, -0.02), Vector3(0.0, 0.0, -sx * 2.2), _head_pivot)
	elif role == "twin_brother":
		var boat_hat := PrismMesh.new()
		boat_hat.size = Vector3(0.28, 0.16, 0.20)
		_mesh(boat_hat, m_hat, Vector3(0.0, 0.36, 0.0), Vector3(0.0, 0.0, 0.08), _head_pivot)

	_arm_l.position = Vector3(0.23, 0.96, 0.0)
	_arm_r.position = Vector3(-0.23, 0.96, 0.0)
	_body_pivot.add_child(_arm_l)
	_body_pivot.add_child(_arm_r)

	for arm_pair in [[_arm_l, 1.0], [_arm_r, -1.0]]:
		var pivot: Node3D = arm_pair[0]
		var sg: float = arm_pair[1]
		var sleeve := CylinderMesh.new()
		sleeve.top_radius = 0.055
		sleeve.bottom_radius = 0.075
		sleeve.height = 0.36
		sleeve.radial_segments = 5
		_mesh(sleeve, m_cloak, Vector3(sg * 0.04, -0.17, 0.04), Vector3(-0.18, 0.0, -sg * 0.18), pivot)
		var hand := BoxMesh.new()
		hand.size = Vector3(0.08, 0.08, 0.08)
		_mesh(hand, m_head, Vector3(sg * 0.07, -0.36, 0.09), Vector3(0.2, 0.4, 0.0), pivot)

	if role == "gatekeeper":
		var lamp := CylinderMesh.new()
		lamp.top_radius = 0.07
		lamp.bottom_radius = 0.09
		lamp.height = 0.20
		lamp.radial_segments = 6
		_lamp_paper = _mesh(lamp, _paper_mat("#d4c4a2", 0.78, "#ffb966", 0.35), Vector3(-0.08, -0.49, 0.15), Vector3.ZERO, _arm_r)
		_lamp_light = OmniLight3D.new()
		_lamp_light.light_color = Color("#ffd089")
		_lamp_light.light_energy = 0.45
		_lamp_light.omni_range = 3.2
		_lamp_light.position = Vector3(-0.08, -0.48, 0.15)
		_arm_r.add_child(_lamp_light)


func world_head_pos() -> Vector3:
	return global_position + Vector3(0.0, _head_height * _height_scale, 0.0)


func set_walk_target(pos: Vector3) -> void:
	target_pos = pos
	is_moving = global_position.distance_to(pos) > 0.08


func tick(dt: float, look_target: Vector3, speaking_now: bool) -> void:
	_age += dt
	is_speaking = speaking_now

	if is_moving:
		var delta := target_pos - global_position
		var flat_d := Vector3(delta.x, 0.0, delta.z)
		var dist := flat_d.length()
		if dist < 0.06:
			global_position = target_pos
			is_moving = false
			_step_phase = 0.0
		else:
			var step_speed := 2.6 if role == "corner" else 2.4
			var move := flat_d.normalized() * minf(dist, step_speed * dt)
			global_position.x += move.x
			global_position.z += move.z
			global_position.y = lerpf(global_position.y, target_pos.y, 1.0 - exp(-dt * 10.0))
			var walk_yaw := atan2(flat_d.x, flat_d.z)
			rotation.y = lerp_angle(rotation.y, walk_yaw, 1.0 - exp(-dt * 11.0))
			_step_phase += dt * (14.0 if role == "corner" else 11.0)
	elif not is_sleeping and look_target != Vector3.ZERO:
		var to_p := look_target - global_position
		if Vector2(to_p.x, to_p.z).length() < 6.5 or is_speaking:
			var aim_yaw := atan2(to_p.x, to_p.z)
			rotation.y = lerp_angle(rotation.y, aim_yaw, 1.0 - exp(-dt * (9.5 if is_speaking else 4.8)))

	# 15fps stop-motion handcrafted paper bounce & tilt for GLB-backed characters (Mark & Corner)
	if _uses_glb:
		var sm_age := floorf(_age * 15.0) / 15.0
		var sm_step := floorf(_step_phase * 3.0) / 3.0
		if role == "corner":
			var pup_hop := absf(sin(sm_step)) * 0.075 if is_moving else (absf(sin(sm_age * 9.5)) * 0.052 if is_speaking else absf(sin(sm_age * 3.2)) * 0.008)
			_body_pivot.position.y = pup_hop
			_body_pivot.rotation.z = sin(sm_step) * 0.09 if is_moving else (sin(sm_age * 11.0) * 0.07 if is_speaking else sin(sm_age * 2.4) * 0.025)
			_body_pivot.rotation.x = -0.08 * absf(sin(sm_age * 9.5)) if is_speaking else 0.02 * sin(sm_age * 2.1)
		else:
			var mark_hop := absf(sin(sm_step)) * 0.075 if is_moving else (absf(sin(sm_age * 6.8)) * 0.032 if is_speaking else 0.0)
			var mark_breath := sin(sm_age * 2.3) * 0.010
			_body_pivot.position.y = mark_hop + mark_breath
			_body_pivot.rotation.z = sin(sm_step) * 0.065 if is_moving else (sin(sm_age * 4.4) * 0.042 if is_speaking else 0.0)
			_body_pivot.rotation.x = (-0.04 + 0.055 * sin(sm_age * 6.2)) if is_speaking else (0.04 if is_moving else 0.012 * sin(sm_age * 1.8))
		return

	var hop_y := absf(sin(_step_phase)) * 0.085 if is_moving else (absf(sin(_age * 7.2)) * 0.038 if is_speaking else 0.0)
	var breath := sin(_age * (1.4 if is_sleeping else 2.5)) * 0.015
	_body_pivot.position.y = hop_y + breath
	_body_pivot.rotation.z = sin(_step_phase) * 0.08 if is_moving else (sin(_age * 4.2) * 0.04 if is_speaking else 0.0)

	if is_sleeping:
		_head_pivot.rotation = Vector3(0.38 + 0.08 * sin(_age * 1.3), 0.0, 0.14 * sin(_age * 0.9))
		_arm_l.rotation = Vector3(0.08, 0.0, 0.0)
		_arm_r.rotation = Vector3(0.08, 0.0, 0.0)
	elif is_speaking:
		_head_pivot.rotation = Vector3(-0.08 + 0.14 * sin(_age * 6.8), 0.12 * sin(_age * 3.4), 0.06 * cos(_age * 4.5))
		_arm_l.rotation = Vector3(-0.52 - 0.28 * sin(_age * 6.2), 0.0, 0.22)
		_arm_r.rotation = Vector3(-0.38 + 0.24 * cos(_age * 5.6), 0.0, -0.18)
	elif is_moving:
		_head_pivot.rotation = Vector3(0.04, 0.0, 0.0)
		_arm_l.rotation = Vector3(0.45 * sin(_step_phase), 0.0, 0.0)
		_arm_r.rotation = Vector3(-0.45 * sin(_step_phase), 0.0, 0.0)
	else:
		_head_pivot.rotation = Vector3(0.03 * sin(_age * 1.8), 0.08 * sin(_age * 0.9), 0.0)
		_arm_l.rotation = Vector3(0.06 * sin(_age * 2.1), 0.0, 0.04)
		_arm_r.rotation = Vector3(-0.18 if role == "gatekeeper" else -0.06 * sin(_age * 2.1), 0.0, -0.04)
