extends Node3D

## Interactive Storybook Papercraft Diorama Showcase for OrigamiVine.
## Demonstrates BOTH growth modes side-by-side with unobstructed sightlines:
##   Left Stage  -> PATH_GUIDED vine bridging a recessed folded-paper canal under a movable green origami lotus leaf.
##   Right Stage -> SURFACE_CREEP vine freely climbing an 18th-century paper clock-tower wall & dodging light.

const OrigamiGeom = preload("res://scripts/origami_geometry.gd")
const OrigamiVineScript = preload("res://scripts/origami_vine.gd")
const StrongLightScript = preload("res://scripts/strong_light_source.gd")
const PAPER_SHADER = preload("res://shaders/origami_paper.gdshader")

var _camera: Camera3D
var _orbit_target: Vector3 = Vector3(0.05, 1.25, -0.35)
var _orbit_yaw: float = -0.14
var _orbit_pitch: float = -0.29
var _orbit_dist: float = 7.35
var _cam_preset_idx: int = 0

var _lantern_node: Node3D
var _shade_stand: Node3D
var _shade_leaf_pivot: Node3D
var _bridge_vine: Node3D
var _wall_vine: Node3D

var _dragging_target: Node3D = null
var _drag_plane: Plane = Plane(Vector3.UP, 1.2)
var _drag_offset: Vector3 = Vector3.ZERO
var _orbiting: bool = false
var _panning: bool = false
var _last_mouse: Vector2 = Vector2.ZERO

var _status_label: Label
var _lamp_btn: Button
var _panel_body: VBoxContainer
var _capture_mode: bool = false


func _ready() -> void:
	_build_environment_and_camera()
	_build_diorama_stage()
	_build_interactive_actors()
	_build_vines()
	_build_hud()
	_update_camera_transform()

	if OS.get_environment("CAPTURE_VINE_SHOTS") == "1" or "--capture-shots" in OS.get_cmdline_user_args():
		_capture_mode = true
		_run_capture_sequence()


func _make_paper_mat(
	col: Color,
	back_col: Color,
	crease_col: Color,
	valley_col: Color,
	grain: float = 0.048,
	bump: float = 0.048,
	backlight_col: Color = Color(0.95, 0.88, 0.68),
	backlight_str: float = 0.12
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PAPER_SHADER
	mat.set_shader_parameter("paper_color", col)
	mat.set_shader_parameter("back_paper_color", back_col)
	mat.set_shader_parameter("crease_highlight_color", crease_col)
	mat.set_shader_parameter("valley_shadow_color", valley_col)
	mat.set_shader_parameter("grain_strength", grain)
	mat.set_shader_parameter("bump_strength", bump)
	mat.set_shader_parameter("backlight_tint", backlight_col)
	mat.set_shader_parameter("backlight_strength", backlight_str)
	return mat


func _build_environment_and_camera() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	# Warm storybook dusk backdrop (soft twilight indigo + dusty apricot horizon)
	sky_mat.sky_top_color = Color(0.13, 0.16, 0.25)
	sky_mat.sky_horizon_color = Color(0.39, 0.33, 0.39)
	sky_mat.ground_bottom_color = Color(0.10, 0.11, 0.16)
	sky_mat.ground_horizon_color = Color(0.28, 0.24, 0.30)
	sky_mat.sky_curve = 0.20
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.60, 0.72)
	env.ambient_light_energy = 0.56
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.glow_enabled = true
	env.glow_intensity = 0.34
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.25
	env.ssao_enabled = true
	env.ssao_radius = 0.42
	env.ssao_intensity = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.28, 0.26, 0.34)
	env.fog_density = 0.014
	world_env.environment = env
	add_child(world_env)

	# Cool moonlight rim fill (non-strong-light ambiance — highlights paper fold planes cleanly)
	var moon := DirectionalLight3D.new()
	moon.name = "MoonlightRimFill"
	moon.light_color = Color(0.78, 0.86, 1.0)
	moon.light_energy = 0.64
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-40.0, 146.0, 0.0)
	add_child(moon)

	# Gentle warm front-left fill so dark mulberry paper folds remain readable in shadow
	var warm_fill := DirectionalLight3D.new()
	warm_fill.name = "WarmPaperFill"
	warm_fill.light_color = Color(1.0, 0.92, 0.80)
	warm_fill.light_energy = 0.30
	warm_fill.shadow_enabled = false
	warm_fill.rotation_degrees = Vector3(-26.0, -32.0, 0.0)
	add_child(warm_fill)

	_camera = Camera3D.new()
	_camera.name = "DioramaCamera"
	_camera.fov = 38.0
	_camera.near = 0.08
	_camera.far = 80.0
	_camera.current = true
	add_child(_camera)


func _add_paper_block(
	parent: Node3D,
	block_name: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	collision_layer_bits: int = 1,
	rot_deg: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = block_name
	body.position = pos
	body.rotation_degrees = rot_deg
	body.collision_layer = collision_layer_bits
	body.collision_mask = 0

	var mi := MeshInstance3D.new()
	mi.mesh = OrigamiGeom.build_faceted_paper_box(size, 0.028)
	mi.material_override = mat
	body.add_child(mi)

	if collision_layer_bits > 0:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		cs.shape = box
		body.add_child(cs)

	parent.add_child(body)
	return body


func _build_diorama_stage() -> void:
	var stage := Node3D.new()
	stage.name = "PapercraftDioramaStage"
	add_child(stage)

	# Storybook handmade paper palette matching 《牧月纸镇》 concept art
	var mat_plinth := _make_paper_mat(
		Color(0.86, 0.81, 0.72), Color(0.79, 0.73, 0.64),
		Color(0.96, 0.93, 0.86), Color(0.60, 0.54, 0.46), 0.048, 0.045
	)
	var mat_cream_wall := _make_paper_mat(
		Color(0.93, 0.88, 0.80), Color(0.86, 0.80, 0.72),
		Color(0.99, 0.97, 0.92), Color(0.65, 0.59, 0.51), 0.046, 0.048
	)
	var mat_stone_trim := _make_paper_mat(
		Color(0.78, 0.75, 0.69), Color(0.71, 0.67, 0.61),
		Color(0.91, 0.89, 0.84), Color(0.51, 0.48, 0.44), 0.052, 0.052
	)
	var mat_terracotta := _make_paper_mat(
		Color(0.76, 0.43, 0.35), Color(0.67, 0.36, 0.29),
		Color(0.92, 0.68, 0.58), Color(0.47, 0.24, 0.19), 0.048, 0.048
	)
	var mat_sage_pine := _make_paper_mat(
		Color(0.42, 0.58, 0.44), Color(0.35, 0.49, 0.37),
		Color(0.70, 0.82, 0.66), Color(0.24, 0.36, 0.26), 0.045, 0.045,
		Color(0.68, 0.84, 0.56), 0.18
	)
	var mat_wood_paper := _make_paper_mat(
		Color(0.56, 0.42, 0.31), Color(0.47, 0.34, 0.25),
		Color(0.76, 0.62, 0.49), Color(0.34, 0.24, 0.18), 0.052, 0.048
	)
	var mat_water := _make_paper_mat(
		Color(0.30, 0.56, 0.64), Color(0.24, 0.47, 0.55),
		Color(0.68, 0.88, 0.92), Color(0.16, 0.36, 0.43), 0.032, 0.025,
		Color(0.54, 0.82, 0.88), 0.20
	)
	var mat_riverbed := _make_paper_mat(
		Color(0.20, 0.34, 0.40), Color(0.16, 0.28, 0.34),
		Color(0.32, 0.48, 0.54), Color(0.12, 0.22, 0.27), 0.04, 0.03
	)

	# 1) Recessed Canal Diorama Base (split cleanly so river NEVER clips through ground!)
	# Left bank ground (x from -5.6 to -3.35)
	_add_paper_block(stage, "GroundLeftBank", Vector3(-4.48, -0.18, -0.15), Vector3(2.26, 0.36, 6.4), mat_plinth, 1)
	# Right courtyard ground (x from -0.95 to +5.5)
	_add_paper_block(stage, "GroundRightYard", Vector3(2.28, -0.18, -0.15), Vector3(6.46, 0.36, 6.4), mat_plinth, 1)
	# Deep recessed canal bed below the origami river (y = -0.34)
	_add_paper_block(stage, "CanalBed", Vector3(-2.15, -0.34, -0.15), Vector3(2.50, 0.14, 6.4), mat_riverbed, 1)
	# Outer dark wooden miniature base tray frame
	_add_paper_block(stage, "DioramaFrameTray", Vector3(-0.05, -0.44, -0.15), Vector3(11.6, 0.14, 6.8), mat_wood_paper, 0)

	# 2) LEFT STAGE: Recessed Origami Canal & Broken Bridge (水渠断桥)
	var river_mi := MeshInstance3D.new()
	river_mi.name = "OrigamiRiver"
	river_mi.mesh = OrigamiGeom.build_origami_water_plane(2.42, 6.32, 10, 18)
	river_mi.material_override = mat_water
	river_mi.position = Vector3(-2.15, -0.06, -0.15)
	stage.add_child(river_mi)

	# Near pier (left) & Far pier (right)
	_add_paper_block(stage, "BridgePierNear", Vector3(-4.10, 0.32, 0.15), Vector3(1.55, 0.64, 2.75), mat_cream_wall, 3)
	_add_paper_block(stage, "BridgePierNearCap", Vector3(-4.10, 0.68, 0.15), Vector3(1.66, 0.10, 2.86), mat_stone_trim, 3)
	_add_paper_block(stage, "BridgePierFar", Vector3(-0.22, 0.32, 0.15), Vector3(1.48, 0.64, 2.75), mat_cream_wall, 3)
	_add_paper_block(stage, "BridgePierFarCap", Vector3(-0.22, 0.68, 0.15), Vector3(1.58, 0.10, 2.86), mat_stone_trim, 3)

	# Wooden paper bridge deck stubs on both banks
	_add_paper_block(stage, "DeckStubNear", Vector3(-3.26, 0.74, 0.15), Vector3(0.42, 0.10, 1.32), mat_wood_paper, 1)
	_add_paper_block(stage, "DeckStubFar", Vector3(-1.06, 0.74, 0.15), Vector3(0.42, 0.10, 1.32), mat_wood_paper, 1)

	for z_post in [-0.55, 0.85]:
		_add_paper_block(stage, "PostNear", Vector3(-3.40, 0.96, z_post), Vector3(0.13, 0.44, 0.13), mat_wood_paper, 1)
		_add_paper_block(stage, "PostFar", Vector3(-0.92, 0.96, z_post), Vector3(0.13, 0.44, 0.13), mat_wood_paper, 1)

	# 3) RIGHT STAGE: 18th-Century Paper Clock-Tower Wall (angled gently toward camera)
	var wall_root := Node3D.new()
	wall_root.name = "ClockTowerPaperWall"
	wall_root.position = Vector3(2.45, 0.0, -0.78)
	wall_root.rotation_degrees = Vector3(0.0, -10.0, 0.0)
	stage.add_child(wall_root)

	_add_paper_block(wall_root, "TowerPlinth", Vector3(0.0, 0.18, 0.14), Vector3(3.65, 0.36, 1.15), mat_stone_trim, 3)
	_add_paper_block(wall_root, "TowerFacadeMain", Vector3(0.0, 1.72, 0.0), Vector3(3.15, 2.75, 0.72), mat_cream_wall, 3)
	_add_paper_block(wall_root, "ButtressLeft", Vector3(-1.35, 1.56, 0.34), Vector3(0.54, 2.42, 0.44), mat_stone_trim, 3)
	_add_paper_block(wall_root, "ButtressRight", Vector3(1.35, 1.56, 0.34), Vector3(0.54, 2.42, 0.44), mat_stone_trim, 3)
	_add_paper_block(wall_root, "MidCorniceLedge", Vector3(0.0, 1.94, 0.39), Vector3(3.30, 0.15, 0.28), mat_stone_trim, 3)
	_add_paper_block(wall_root, "WindowSill", Vector3(0.0, 2.24, 0.43), Vector3(0.88, 0.10, 0.22), mat_wood_paper, 3)
	_add_paper_block(wall_root, "WindowFrame", Vector3(0.0, 2.64, 0.37), Vector3(0.76, 0.72, 0.08), mat_wood_paper, 1)

	var roof_mi := MeshInstance3D.new()
	roof_mi.name = "TowerPaperRoof"
	roof_mi.mesh = OrigamiGeom.build_origami_gable_roof(3.55, 1.24, 0.92)
	roof_mi.material_override = mat_terracotta
	roof_mi.position = Vector3(0.0, 3.08, 0.04)
	wall_root.add_child(roof_mi)

	# 4) Storybook Origami Pine Trees framing the diorama
	var tree_specs: Array = [
		[Vector3(-4.90, 0.0, -2.25), 1.95, 0.60],
		[Vector3(-3.95, 0.0, -2.60), 1.50, 0.48],
		[Vector3(0.15, 0.0, -2.45), 1.85, 0.56],
		[Vector3(4.55, 0.0, -1.75), 2.05, 0.62],
		[Vector3(4.95, 0.0, -0.35), 1.45, 0.46],
	]
	for i in range(tree_specs.size()):
		var spec: Array = tree_specs[i]
		var t_mi := MeshInstance3D.new()
		t_mi.name = "OrigamiPine_%d" % i
		t_mi.mesh = OrigamiGeom.build_origami_pine_tree(float(spec[1]), float(spec[2]))
		t_mi.material_override = mat_sage_pine
		t_mi.position = spec[0]
		t_mi.rotation.y = float(i) * 1.15
		stage.add_child(t_mi)


func _build_interactive_actors() -> void:
	# 1) Movable Storybook Brass Lantern — placed BEHIND the bridge & shade leaf so camera sees everything unobstructed!
	_lantern_node = Node3D.new()
	_lantern_node.name = "StorybookLantern"
	_lantern_node.set_script(StrongLightScript)
	_lantern_node.position = Vector3(-1.85, 2.60, -1.25)
	_lantern_node.set("light_id", "WarmLantern")
	_lantern_node.set("light_kind", 1)  # OMNI
	_lantern_node.set("effective_range", 3.95)  # Covers canal bridge cleanly; drag right to hit the clock-tower wall vine!
	_lantern_node.set("light_color", Color(1.0, 0.87, 0.58))
	_lantern_node.set("light_energy", 3.1)
	_lantern_node.set("is_active", true)

	var omni := OmniLight3D.new()
	omni.name = "Light3D"
	omni.light_color = Color(1.0, 0.87, 0.58)
	omni.light_energy = 3.1
	omni.omni_range = 5.4
	omni.omni_attenuation = 1.35
	omni.shadow_enabled = true
	omni.shadow_bias = 0.025
	omni.shadow_normal_bias = 0.45
	_lantern_node.add_child(omni)

	var core_mi := MeshInstance3D.new()
	core_mi.name = "LanternCore"
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 0.13
	core_mesh.bottom_radius = 0.11
	core_mesh.height = 0.26
	core_mesh.radial_segments = 6
	core_mi.mesh = core_mesh
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(1.0, 0.94, 0.74)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.83, 0.45)
	core_mat.emission_energy_multiplier = 3.6
	core_mi.material_override = core_mat
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lantern_node.add_child(core_mi)

	var mat_brass := _make_paper_mat(
		Color(0.32, 0.25, 0.19), Color(0.25, 0.19, 0.15),
		Color(0.72, 0.59, 0.36), Color(0.14, 0.10, 0.08), 0.04, 0.04
	)
	var cap_mi := MeshInstance3D.new()
	cap_mi.mesh = OrigamiGeom.build_faceted_paper_box(Vector3(0.32, 0.07, 0.32), 0.03)
	cap_mi.material_override = mat_brass
	cap_mi.position = Vector3(0.0, 0.16, 0.0)
	cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lantern_node.add_child(cap_mi)

	var base_mi := MeshInstance3D.new()
	base_mi.mesh = OrigamiGeom.build_faceted_paper_box(Vector3(0.28, 0.06, 0.28), 0.02)
	base_mi.material_override = mat_brass
	base_mi.position = Vector3(0.0, -0.16, 0.0)
	base_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lantern_node.add_child(base_mi)

	var lantern_lbl := Label3D.new()
	lantern_lbl.text = "暖光提灯（拖）"
	lantern_lbl.font_size = 22
	lantern_lbl.pixel_size = 0.0036
	lantern_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lantern_lbl.position = Vector3(0.0, 0.34, 0.0)
	lantern_lbl.modulate = Color(1.0, 0.93, 0.74)
	lantern_lbl.outline_size = 5
	_lantern_node.add_child(lantern_lbl)

	var drag_body := StaticBody3D.new()
	drag_body.name = "DragHandle"
	drag_body.collision_layer = 4
	drag_body.collision_mask = 0
	drag_body.set_meta("drag_target", _lantern_node)
	var drag_cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.38
	drag_cs.shape = sph
	drag_body.add_child(drag_cs)
	_lantern_node.add_child(drag_body)

	add_child(_lantern_node)

	# 2) Movable Green Origami Lotus Shade Stand — placed behind the bridge gap casting shadow forward over the vine!
	_shade_stand = Node3D.new()
	_shade_stand.name = "OrigamiLotusShadeStand"
	_shade_stand.position = Vector3(-1.95, 0.0, -0.58)

	var mat_post := _make_paper_mat(
		Color(0.55, 0.42, 0.30), Color(0.45, 0.34, 0.24),
		Color(0.75, 0.62, 0.48), Color(0.30, 0.22, 0.16), 0.05, 0.045
	)
	var stand_base := MeshInstance3D.new()
	stand_base.mesh = OrigamiGeom.build_faceted_paper_box(Vector3(0.56, 0.24, 0.56), 0.04)
	stand_base.material_override = mat_post
	stand_base.position = Vector3(0.0, 0.04, 0.0)
	_shade_stand.add_child(stand_base)

	var stand_pole := MeshInstance3D.new()
	stand_pole.mesh = OrigamiGeom.build_faceted_paper_box(Vector3(0.08, 1.76, 0.08), 0.01)
	stand_pole.material_override = mat_post
	stand_pole.position = Vector3(0.0, 0.92, 0.0)
	_shade_stand.add_child(stand_pole)

	_shade_leaf_pivot = Node3D.new()
	_shade_leaf_pivot.name = "LotusCanopyPivot"
	_shade_leaf_pivot.position = Vector3(0.0, 1.82, 0.0)
	# Tilted slightly forward toward the canal gap to intercept the lantern beam cleanly
	_shade_leaf_pivot.rotation_degrees = Vector3(-22.0, 12.0, 4.0)
	_shade_stand.add_child(_shade_leaf_pivot)

	var mat_lotus := _make_paper_mat(
		Color(0.28, 0.51, 0.30), Color(0.38, 0.61, 0.38),
		Color(0.74, 0.86, 0.62), Color(0.14, 0.29, 0.17), 0.048, 0.045,
		Color(0.58, 0.80, 0.40), 0.24
	)
	var lotus_mi := MeshInstance3D.new()
	lotus_mi.name = "OrigamiLotusMesh"
	lotus_mi.mesh = OrigamiGeom.build_origami_lotus_canopy(1.04)
	lotus_mi.material_override = mat_lotus
	_shade_leaf_pivot.add_child(lotus_mi)

	# LightOccluder collider (Layer 2 = bit 2) matching lotus canopy silhouette
	var occluder_body := StaticBody3D.new()
	occluder_body.name = "LotusLightOccluder"
	occluder_body.collision_layer = 2
	occluder_body.collision_mask = 0
	var occ_cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.96
	cyl.height = 0.14
	occ_cs.shape = cyl
	occ_cs.position = Vector3(0.0, 0.06, 0.0)
	occluder_body.add_child(occ_cs)
	_shade_leaf_pivot.add_child(occluder_body)

	var shade_drag := StaticBody3D.new()
	shade_drag.name = "DragHandle"
	shade_drag.collision_layer = 4
	shade_drag.collision_mask = 0
	shade_drag.set_meta("drag_target", _shade_stand)
	var shade_drag_cs := CollisionShape3D.new()
	var sbox := BoxShape3D.new()
	sbox.size = Vector3(1.85, 0.55, 1.85)
	shade_drag_cs.shape = sbox
	shade_drag_cs.position = Vector3(0.0, 1.82, 0.0)
	shade_drag.add_child(shade_drag_cs)
	_shade_stand.add_child(shade_drag)

	var shade_lbl := Label3D.new()
	shade_lbl.text = "遮光折纸荷叶（拖 / Q·E 转）"
	shade_lbl.font_size = 20
	shade_lbl.pixel_size = 0.0034
	shade_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	shade_lbl.position = Vector3(-0.95, 1.32, 0.15)
	shade_lbl.modulate = Color(0.84, 0.96, 0.78)
	shade_lbl.outline_size = 5
	_shade_stand.add_child(shade_lbl)

	add_child(_shade_stand)


func _build_vines() -> void:
	# 1) LEFT STAGE: PATH_GUIDED Origami Black Vine (水渠断桥精准路径藤)
	_bridge_vine = Node3D.new()
	_bridge_vine.name = "BridgePathVine"
	_bridge_vine.set_script(OrigamiVineScript)
	_bridge_vine.position = Vector3(-3.36, 0.79, 0.15)
	_bridge_vine.set("vine_id", "水渠断桥藤 (Path3D)")
	_bridge_vine.set("growth_mode", 0)  # PATH_GUIDED
	_bridge_vine.set("initial_length", 0.55)
	_bridge_vine.set("min_length", 0.45)
	_bridge_vine.set("grow_speed", 0.92)
	_bridge_vine.set("retract_speed", 1.15)
	_bridge_vine.set("stem_radius", 0.074)
	_bridge_vine.set("leaf_spacing", 0.27)
	_bridge_vine.set("leaf_scale", 1.05)
	_bridge_vine.set("curl_tightness", 7.8)
	_bridge_vine.set("enable_bridge_collision", true)

	var bridge_path := Path3D.new()
	bridge_path.name = "BridgePath3D"
	var curve := Curve3D.new()
	curve.add_point(Vector3(0.0, 0.0, 0.0), Vector3.ZERO, Vector3(0.45, 0.16, 0.0))
	curve.add_point(Vector3(1.18, 0.25, 0.04), Vector3(-0.42, 0.04, -0.02), Vector3(0.42, -0.02, 0.02))
	curve.add_point(Vector3(2.38, 0.03, -0.02), Vector3(-0.45, 0.12, 0.0), Vector3.ZERO)
	bridge_path.curve = curve
	_bridge_vine.add_child(bridge_path)
	add_child(_bridge_vine)

	var left_cap := Label3D.new()
	left_cap.text = "模式 1：Path3D 精准路径藤（断桥）"
	left_cap.font_size = 22
	left_cap.pixel_size = 0.0036
	left_cap.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	left_cap.position = Vector3(-2.15, 0.22, 1.38)
	left_cap.modulate = Color(0.96, 0.92, 0.84)
	left_cap.outline_size = 5
	add_child(left_cap)

	# 2) RIGHT STAGE: SURFACE_CREEP Origami Black Vine (rooted directly on the angled Clock-Tower wall)
	var wall_node := get_node("PapercraftDioramaStage/ClockTowerPaperWall") as Node3D
	_wall_vine = Node3D.new()
	_wall_vine.name = "TowerCreepVine"
	_wall_vine.set_script(OrigamiVineScript)
	# Attach as child of wall_root so local coordinates align seamlessly with the facade surface (front face z = 0.36)
	_wall_vine.position = Vector3(-0.55, 0.44, 0.415)
	_wall_vine.set("vine_id", "钟楼爬墙藤 (SurfaceCreep)")
	_wall_vine.set("growth_mode", 1)  # SURFACE_CREEP
	_wall_vine.set("max_length", 3.95)
	_wall_vine.set("initial_length", 0.58)
	_wall_vine.set("min_length", 0.48)
	_wall_vine.set("grow_speed", 0.88)
	_wall_vine.set("retract_speed", 1.15)
	_wall_vine.set("stem_radius", 0.068)
	_wall_vine.set("leaf_spacing", 0.26)
	_wall_vine.set("leaf_scale", 0.98)
	_wall_vine.set("curl_tightness", 8.0)
	_wall_vine.set("initial_creep_dir", Vector3(0.32, 0.94, 0.0))
	_wall_vine.set("initial_surface_normal", Vector3(0.0, 0.0, 1.0))
	_wall_vine.set("surface_offset", 0.055)
	_wall_vine.set("creep_max_height", 2.45)
	_wall_vine.set("creep_bounds_radius", 2.55)
	wall_node.add_child(_wall_vine)

	var right_cap := Label3D.new()
	right_cap.text = "模式 2：表面爬行 + 避光寻路藤（拖灯靠近测试）"
	right_cap.font_size = 22
	right_cap.pixel_size = 0.0036
	right_cap.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	right_cap.position = Vector3(2.35, 0.18, 1.32)
	right_cap.modulate = Color(0.96, 0.92, 0.84)
	right_cap.outline_size = 5
	add_child(right_cap)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "ShowcaseHUD"
	add_child(canvas)

	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(18, 16)
	var style_bg := StyleBoxFlat.new()
	style_bg.bg_color = Color(0.11, 0.12, 0.17, 0.80)
	style_bg.border_color = Color(0.84, 0.77, 0.64, 0.35)
	style_bg.set_border_width_all(1)
	style_bg.set_corner_radius_all(8)
	style_bg.set_content_margin_all(12)
	top_panel.add_theme_stylebox_override("panel", style_bg)

	var top_vb := VBoxContainer.new()
	top_vb.add_theme_constant_override("separation", 5)

	var title := Label.new()
	title.text = "牧月纸镇 · 零建模程序化折纸藤蔓组件（Godot 4.7）"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.98, 0.94, 0.85))
	top_vb.add_child(title)

	var hint := Label.new()
	hint.text = "左键拖动：暖光提灯 / 遮光荷叶  |  Q/E：转叶  |  右键：旋转视角  |  滚轮：缩放  |  空格：开关灯  |  R：重长"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.82, 0.84, 0.89))
	top_vb.add_child(hint)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(0.95, 0.84, 0.56))
	top_vb.add_child(_status_label)

	top_panel.add_child(top_vb)
	canvas.add_child(top_panel)

	var right_panel := PanelContainer.new()
	right_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right_panel.offset_left = -286
	right_panel.offset_right = -16
	right_panel.offset_top = 16
	right_panel.offset_bottom = 430
	right_panel.add_theme_stylebox_override("panel", style_bg.duplicate())

	var rp_vb := VBoxContainer.new()
	rp_vb.add_theme_constant_override("separation", 8)

	var header_hb := HBoxContainer.new()
	var rp_title := Label.new()
	rp_title.text = "交互与纸质感实时调节"
	rp_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp_title.add_theme_font_size_override("font_size", 14)
	rp_title.add_theme_color_override("font_color", Color(0.98, 0.94, 0.85))
	header_hb.add_child(rp_title)

	var toggle_btn := Button.new()
	toggle_btn.text = "收起"
	toggle_btn.pressed.connect(func():
		_panel_body.visible = not _panel_body.visible
		toggle_btn.text = "收起" if _panel_body.visible else "展开"
	)
	header_hb.add_child(toggle_btn)
	rp_vb.add_child(header_hb)

	_panel_body = VBoxContainer.new()
	_panel_body.add_theme_constant_override("separation", 8)
	rp_vb.add_child(_panel_body)

	var act_hb := HBoxContainer.new()
	act_hb.add_theme_constant_override("separation", 6)
	_lamp_btn = Button.new()
	_lamp_btn.text = "暖光灯：开"
	_lamp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lamp_btn.pressed.connect(_toggle_lamp)
	act_hb.add_child(_lamp_btn)

	var reset_btn := Button.new()
	reset_btn.text = "重置藤蔓"
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.pressed.connect(_reset_all_vines)
	act_hb.add_child(reset_btn)
	_panel_body.add_child(act_hb)

	var cam_hb := HBoxContainer.new()
	cam_hb.add_theme_constant_override("separation", 5)
	var cam_names := ["全景视角", "断桥特写", "爬墙特写"]
	for i in range(cam_names.size()):
		var b := Button.new()
		b.text = cam_names[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		b.pressed.connect(func(): _apply_camera_preset(idx))
		cam_hb.add_child(b)
	_panel_body.add_child(cam_hb)

	var style_lbl := Label.new()
	style_lbl.text = "折纸材质风格（快捷键 1 / 2 / 3）"
	style_lbl.add_theme_font_size_override("font_size", 12)
	style_lbl.add_theme_color_override("font_color", Color(0.84, 0.85, 0.90))
	_panel_body.add_child(style_lbl)

	var style_hb := HBoxContainer.new()
	style_hb.add_theme_constant_override("separation", 5)
	var style_names := ["活黑藤纸", "苍翠绿藤", "象牙白模"]
	for i in range(style_names.size()):
		var sb := Button.new()
		sb.text = style_names[i]
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sidx := i
		sb.pressed.connect(func(): _set_all_paper_style(sidx))
		style_hb.add_child(sb)
	_panel_body.add_child(style_hb)

	_add_slider(_panel_body, "螺旋卷曲紧度", 3.5, 11.5, 7.8, 0.1, func(v: float):
		_bridge_vine.set("curl_tightness", v)
		_wall_vine.set("curl_tightness", v)
		_bridge_vine.set("_dirty_mesh", true)
		_wall_vine.set("_dirty_mesh", true)
	)
	_add_slider(_panel_body, "藤蔓生长速度", 0.25, 2.2, 0.90, 0.05, func(v: float):
		_bridge_vine.set("grow_speed", v)
		_wall_vine.set("grow_speed", v)
	)
	_add_slider(_panel_body, "折纸叶片大小", 0.55, 1.65, 1.0, 0.05, func(v: float):
		_bridge_vine.set("leaf_scale", v)
		_wall_vine.set("leaf_scale", v)
		_bridge_vine.set("_dirty_mesh", true)
		_wall_vine.set("_dirty_mesh", true)
	)
	_add_slider(_panel_body, "纸纤维凹凸质感", 0.0, 0.30, 0.075, 0.005, func(v: float):
		_bridge_vine.call("set_shader_tweak", "bump_strength", v)
		_wall_vine.call("set_shader_tweak", "bump_strength", v)
	)
	_add_slider(_panel_body, "折痕亮边锐度", 0.0, 0.95, 0.48, 0.03, func(v: float):
		_bridge_vine.call("set_shader_tweak", "crease_highlight_strength", v)
		_wall_vine.call("set_shader_tweak", "crease_highlight_strength", v)
	)

	right_panel.add_child(rp_vb)
	canvas.add_child(right_panel)


func _add_slider(
	parent: VBoxContainer,
	label_text: String,
	min_v: float,
	max_v: float,
	init_v: float,
	step_v: float,
	on_change: Callable
) -> void:
	var hb := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.86, 0.87, 0.91))
	hb.add_child(lbl)

	var val_lbl := Label.new()
	val_lbl.text = "%.2f" % init_v
	val_lbl.add_theme_font_size_override("font_size", 12)
	val_lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.62))
	hb.add_child(val_lbl)
	parent.add_child(hb)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = init_v
	sl.value_changed.connect(func(v: float):
		val_lbl.text = "%.2f" % v
		on_change.call(v)
	)
	parent.add_child(sl)


func _toggle_lamp() -> void:
	var active: bool = not bool(_lantern_node.get("is_active"))
	_lantern_node.set("is_active", active)
	if _lamp_btn != null:
		_lamp_btn.text = "暖光灯：开" if active else "暖光灯：关"


func _reset_all_vines() -> void:
	_bridge_vine.call("reset_vine", -1.0)
	_wall_vine.call("reset_vine", randf_range(0.5, 9.5))


func _set_all_paper_style(idx: int) -> void:
	_bridge_vine.call("set_paper_style", idx)
	_wall_vine.call("set_paper_style", idx)


func _apply_camera_preset(idx: int) -> void:
	_cam_preset_idx = idx
	match idx:
		0:
			_orbit_target = Vector3(0.05, 1.25, -0.35)
			_orbit_yaw = -0.14
			_orbit_pitch = -0.29
			_orbit_dist = 7.35
		1:
			_orbit_target = Vector3(-2.18, 1.05, 0.05)
			_orbit_yaw = -0.18
			_orbit_pitch = -0.24
			_orbit_dist = 3.55
		2:
			_orbit_target = Vector3(2.35, 1.55, -0.35)
			_orbit_yaw = -0.10
			_orbit_pitch = -0.18
			_orbit_dist = 3.55
	_update_camera_transform()


func _process(delta: float) -> void:
	if Input.is_key_pressed(KEY_Q):
		_shade_leaf_pivot.rotate_y(delta * 1.4)
	if Input.is_key_pressed(KEY_E):
		_shade_leaf_pivot.rotate_y(-delta * 1.4)

	var pan_vec := Vector3.ZERO
	if Input.is_key_pressed(KEY_W):
		pan_vec.z -= 1.0
	if Input.is_key_pressed(KEY_S):
		pan_vec.z += 1.0
	if Input.is_key_pressed(KEY_A):
		pan_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		pan_vec.x += 1.0
	if pan_vec.length_squared() > 0.01:
		var fwd := -_camera.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right := _camera.global_transform.basis.x
		right.y = 0.0
		right = right.normalized()
		_orbit_target += (right * pan_vec.x - fwd * pan_vec.z).normalized() * delta * 3.0
		_update_camera_transform()

	if _status_label != null and _bridge_vine != null and _wall_vine != null:
		var b_lit: bool = bool(_bridge_vine.get("is_lit"))
		var b_pct: int = int(round(float(_bridge_vine.call("get_growth_ratio")) * 100.0))
		var w_lit: bool = bool(_wall_vine.get("is_lit"))
		var w_pct: int = int(round(float(_wall_vine.call("get_growth_ratio")) * 100.0))
		var b_state := "受光卷曲退缩" if b_lit else ("遮光伸展" if b_pct < 99 else "已搭成藤桥")
		var w_state := "受光卷曲退缩" if w_lit else ("阴影攀爬寻路" if w_pct < 99 else "攀爬完成")
		_status_label.text = "断桥藤：%s (%d%%)   |   爬墙藤：%s (%d%%)" % [b_state, b_pct, w_state, w_pct]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_SPACE:
				_toggle_lamp()
			KEY_R:
				_reset_all_vines()
			KEY_1:
				_set_all_paper_style(0)
			KEY_2:
				_set_all_paper_style(1)
			KEY_3:
				_set_all_paper_style(2)
			KEY_C:
				_apply_camera_preset((_cam_preset_idx + 1) % 3)

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_try_begin_drag(mb.position)
			else:
				_dragging_target = null
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_orbiting = mb.pressed
			_last_mouse = mb.position
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed
			_last_mouse = mb.position
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_orbit_dist = clampf(_orbit_dist * 0.90, 1.8, 13.5)
			_update_camera_transform()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_orbit_dist = clampf(_orbit_dist * 1.11, 1.8, 13.5)
			_update_camera_transform()

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging_target != null:
			_update_drag(mm.position)
		elif _orbiting:
			var delta_m := mm.position - _last_mouse
			_last_mouse = mm.position
			_orbit_yaw -= delta_m.x * 0.0065
			_orbit_pitch = clampf(_orbit_pitch - delta_m.y * 0.0065, -1.35, -0.05)
			_update_camera_transform()
		elif _panning:
			var delta_m := mm.position - _last_mouse
			_last_mouse = mm.position
			var right := _camera.global_transform.basis.x
			var up := _camera.global_transform.basis.y
			_orbit_target += (-right * delta_m.x + up * delta_m.y) * (_orbit_dist * 0.0014)
			_update_camera_transform()


func _try_begin_drag(screen_pos: Vector2) -> void:
	var ray_origin := _camera.project_ray_origin(screen_pos)
	var ray_dir := _camera.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 30.0, 4)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var col: Object = hit["collider"]
	if col != null and col.has_meta("drag_target"):
		_dragging_target = col.get_meta("drag_target") as Node3D
		if _dragging_target == _lantern_node:
			_drag_plane = Plane(Vector3.UP, _lantern_node.global_position.y)
		else:
			_drag_plane = Plane(Vector3.UP, _shade_stand.global_position.y + 1.80)
		var hit_on_plane = _drag_plane.intersects_ray(ray_origin, ray_dir)
		if hit_on_plane != null:
			_drag_offset = _dragging_target.global_position - (hit_on_plane as Vector3)
		else:
			_drag_offset = Vector3.ZERO


func _update_drag(screen_pos: Vector2) -> void:
	var ray_origin := _camera.project_ray_origin(screen_pos)
	var ray_dir := _camera.project_ray_normal(screen_pos)
	var hit_on_plane = _drag_plane.intersects_ray(ray_origin, ray_dir)
	if hit_on_plane == null:
		return
	var target_pos: Vector3 = (hit_on_plane as Vector3) + _drag_offset
	if _dragging_target == _lantern_node:
		target_pos.x = clampf(target_pos.x, -4.8, 4.8)
		target_pos.z = clampf(target_pos.z, -2.2, 2.8)
		target_pos.y = 2.60
	elif _dragging_target == _shade_stand:
		target_pos.x = clampf(target_pos.x, -4.6, 4.4)
		target_pos.z = clampf(target_pos.z, -1.8, 2.5)
		target_pos.y = 0.0
	_dragging_target.global_position = target_pos


func _update_camera_transform() -> void:
	var dir := Vector3(
		cos(_orbit_pitch) * sin(_orbit_yaw),
		-sin(_orbit_pitch),
		cos(_orbit_pitch) * cos(_orbit_yaw)
	)
	_camera.global_position = _orbit_target + dir * _orbit_dist
	_camera.look_at(_orbit_target, Vector3.UP)


func _run_capture_sequence() -> void:
	var out_dir := OS.get_environment("CAPTURE_OUT_DIR")
	if out_dir.is_empty():
		out_dir = "user://"

	# Shot 1: Overview after both vines grow lushly in shadow
	await get_tree().create_timer(3.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("vine_shot1_overview_grown.png"))

	# Shot 2: Close-up of the Bridge Vine + Origami Lotus Shade Leaf
	_apply_camera_preset(1)
	await get_tree().create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("vine_shot2_bridge_closeup.png"))

	# Shot 3: Slide lotus shade leaf aside so lantern hits the bridge vine -> dramatic upward origami spiral curl!
	_shade_stand.global_position = Vector3(-4.25, 0.0, -1.35)
	_lantern_node.global_position = Vector3(-1.95, 2.15, -0.55)
	await get_tree().create_timer(0.85).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("vine_shot3_lit_spiral_curl.png"))

	# Shot 4: Close-up of Clock-Tower Wall Surface-Creeping Vine climbing the paper facade
	_apply_camera_preset(2)
	await get_tree().create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("vine_shot4_wall_creep_detail.png"))

	get_tree().quit()
