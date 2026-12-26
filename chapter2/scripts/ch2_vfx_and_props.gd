extends RefCounted

## Chapter 2 Twin Towers VFX & Interactive Prop Classes:
##   - BlackFogSystem (swirling dark origami-ash tower mist permanently cleared layer-by-layer by Sky Lantern)
##   - SkyLanternActor (glowing octagonal origami lantern with StrongLightSource ascending the hollow shaft)
##   - DryKnotActor (pale brittle parchment knot shattered into ash flakes by Fire Swallow)
##   - FireSwallowVFX (blazing crimson-gold origami swallow with moving light & ember trail)
##   - WallLampShutter (2F hinged wooden shutter revealing SpotLight3D to curl away Flight 1 black vine)
##   - BellSoundwaveVFX (expanding golden origami rings radiating from the tolling morning bell)

const OrigamiGeom = preload("res://scripts/origami_geometry.gd")
const StrongLightScript = preload("res://scripts/strong_light_source.gd")
const TOWER_INK = preload("res://shaders/tower_ink.gdshader")


class BlackFogSystem extends Node3D:
	signal layer_cleared(cleared_count: int, total_count: int)
	signal all_fog_cleared()

	var _layers: Array[Dictionary] = []
	var cleared_count: int = 0

	# Six light probes in the shaft. The volume's origin is the tower floor,
	# not the lantern socket, which is offset from the center of the building.
	const HEIGHTS := [3.25,4.65,6.35,7.85,9.65,11.05]
	const EXTENT := Vector3(28.,23.,20.)
	var volume: MeshInstance3D
	var ink: ShaderMaterial
	var clearing := false

	func _noise_field() -> ImageTexture3D:
		var rng := RandomNumberGenerator.new()
		rng.seed = 702241
		var planes: Array[Image] = []
		var bytes := PackedByteArray()
		bytes.resize(32*32)
		for z in 32:
			for i in bytes.size():
				bytes[i] = rng.randi() & 255
			planes.append(Image.create_from_data(32,32,false,Image.FORMAT_R8,bytes))
		var texture := ImageTexture3D.new()
		texture.create(Image.FORMAT_R8,32,32,32,false,planes)
		return texture

	func build_tower_fog() -> void:
		for idx in HEIGHTS.size():
			var probe := Node3D.new()
			probe.name = "FogLayer_%d" % idx
			probe.position.y = HEIGHTS[idx]
			add_child(probe)
			_layers.append({"node":probe, "cleared":false, "fade":1.0})
		if DisplayServer.get_name() == "headless":return
		var tower: Vector3 = preload("res://scripts/landmarks.gd").TOWER_ORIGIN
		volume = MeshInstance3D.new()
		volume.name = "InkVolume"
		var bounds := BoxMesh.new()
		bounds.size = EXTENT
		volume.mesh = bounds
		volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		volume.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		ink = ShaderMaterial.new()
		ink.shader = TOWER_INK
		ink.render_priority = 3
		ink.set_shader_parameter("floor_center",tower)
		ink.set_shader_parameter("volume_size",EXTENT)
		ink.set_shader_parameter("grain",_noise_field())
		volume.material_override = ink
		add_child(volume)
		volume.global_position = tower + Vector3(3.8,11.5,0.)

	func reset_fog() -> void:
		cleared_count = 0
		clearing = false
		for l in _layers:
			l.cleared = false
			l.fade = 1.0
			l.node.show()
		if volume:
			ink.set_shader_parameter("cleared_to",-2.)
			ink.set_shader_parameter("last_light",0.)
			ink.set_shader_parameter("dispersion",0.)
			volume.show()

	func restore_clear() -> void:
		cleared_count = _layers.size()
		clearing = false
		for l in _layers:
			l.cleared = true
			l.fade = 0.0
			l.node.hide()
		if volume:volume.hide()

	func check_lantern_clear(lantern_world_pos: Vector3, clear_radius: float = 2.65) -> void:
		for l in _layers:
			if l["cleared"]:
				continue
			var l_node: Node3D = l["node"]
			var dist := l_node.global_position.distance_to(lantern_world_pos)
			if dist <= clear_radius and _reached_by_lantern(l_node.global_position):
				l["cleared"] = true
				clearing = true
				cleared_count += 1
				_spawn_clear_sparks(l_node.global_position)
				layer_cleared.emit(cleared_count, _layers.size())
				if cleared_count >= _layers.size():
					all_fog_cleared.emit()

	func _reached_by_lantern(at: Vector3) -> bool:
		for emitter in get_tree().get_nodes_in_group("strong_lights"):
			if emitter.light_id == "SkyLantern" and emitter.sample_point(at,get_world_3d().direct_space_state).lit:
				return true
		return false

	func _spawn_clear_sparks(pos: Vector3) -> void:
		var burst := GPUParticles3D.new()
		burst.one_shot = true
		burst.emitting = true
		burst.amount = 28
		burst.lifetime = 1.25
		burst.explosiveness = 0.88
		add_child(burst)
		burst.global_position = pos
		var pmat := ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pmat.emission_sphere_radius = 1.15
		pmat.direction = Vector3(0.0, 1.0, 0.0)
		pmat.spread = 85.0
		pmat.initial_velocity_min = 1.2
		pmat.initial_velocity_max = 3.2
		pmat.gravity = Vector3(0.0, 0.35, 0.0)
		pmat.scale_min = 0.06
		pmat.scale_max = 0.16
		pmat.color = Color(1.0, 0.86, 0.45, 0.95)
		burst.process_material = pmat
		var qm := BoxMesh.new()
		qm.size = Vector3(0.14, 0.03, 0.14)
		var qmat := StandardMaterial3D.new()
		qmat.albedo_color = Color(1.0, 0.90, 0.52)
		qmat.emission_enabled = true
		qmat.emission = Color(1.0, 0.80, 0.32)
		qmat.emission_energy_multiplier = 3.2
		qm.material = qmat
		burst.draw_pass_1 = qm
		get_tree().create_timer(1.8).timeout.connect(func():
			if is_instance_valid(burst):
				burst.queue_free()
		)

	func _physics_process(delta: float) -> void:
		if not clearing:return
		# A single soft boundary follows the probes as the sky lantern rises.
		# Keep the first floor visible while the upper stories are still covered.
		var front := 1.2
		for i in _layers.size():
			var l := _layers[i]
			if not l.cleared:continue
			l.fade=maxf(0.,l.fade-delta*(1.60 if i==5 else 1.26))
			if l.fade<=0.:l.node.hide()
			var ceiling: float = 22.9 if i==5 else HEIGHTS[i+1]
			front=lerpf(front,ceiling,smoothstep(0.,1.,1.-float(l.fade)))
		if volume:
			ink.set_shader_parameter("cleared_to",front)
			ink.set_shader_parameter("last_light",1.)
			ink.set_shader_parameter("dispersion",smoothstep(16.,22.9,front))
		if _layers.back().cleared and _layers.back().fade<=0.:
			clearing=false
			if volume:volume.hide()


class SkyLanternActor extends Node3D:
	signal reached_top()

	var is_ascending: bool = false
	var start_pos: Vector3 = Vector3(0.0, 0.45, 0.0)
	var end_y: float = 15.2
	var ascend_speed: float = 2.35
	var light_source: Node3D = null
	var fog_system: BlackFogSystem = null
	var _body_mi: MeshInstance3D = null

	func _ready() -> void:
		position = start_pos
		visible = false

		_body_mi = MeshInstance3D.new()
		_body_mi.mesh = OrigamiGeom.build_origami_sky_lantern(0.315, 0.63)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.90, 0.64)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.78, 0.34)
		mat.emission_energy_multiplier = 3.4
		mat.roughness = 0.85
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_body_mi.material_override = mat
		_body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_body_mi)

		# Live StrongLightSource so rising lantern physically curls nearby black vines as it passes!
		light_source = Node3D.new()
		light_source.name = "SkyLanternLight"
		light_source.set_script(StrongLightScript)
		light_source.position = Vector3(0.0, 0.25, 0.0)
		light_source.set("light_id", "SkyLantern")
		light_source.set("light_kind", 1)  # OMNI
		light_source.set("effective_range", 4.85)
		light_source.set("light_color", Color(1.0, 0.84, 0.48))
		light_source.set("light_energy", 5.6)
		light_source.set("is_active", false)

		var omni := OmniLight3D.new()
		omni.light_cull_mask=1
		omni.name = "Light3D"
		omni.light_color = Color(1.0, 0.84, 0.48)
		omni.light_energy = 5.6
		omni.omni_range = 8.5
		omni.shadow_enabled = true
		omni.shadow_bias = 0.03
		light_source.add_child(omni)
		add_child(light_source)

	func launch(from_pos: Vector3 = Vector3(0.0, 0.45, 0.0)) -> void:
		start_pos = from_pos
		position = from_pos
		visible = true
		is_ascending = true
		light_source.set("is_active", true)

	func _physics_process(delta: float) -> void:
		if not is_ascending:
			return
		var t := (position.y - start_pos.y)*0.86
		position.y += ascend_speed * delta
		position.x = start_pos.x + sin(t) * 0.035
		position.z = start_pos.z + cos(t * 0.85) * 0.035
		rotation.y += delta * 0.65

		if fog_system != null and light_source.get("is_active"):
			fog_system.check_lantern_clear(light_source.global_position, 1.1)

		if position.y >= end_y:
			is_ascending = false
			light_source.set("is_active", false)
			visible = false
			reached_top.emit()


class DryKnotActor extends Node3D:
	signal burned_up(knot_id: String)

	var knot_id: String = "DryKnot"
	var is_burned: bool = false
	var blocker_size: Vector3 = Vector3(1.1, 1.2, 0.9)
	var knot_radius: float = 0.56
	var _mi: MeshInstance3D = null
	var _mat: StandardMaterial3D = null
	var _blocker: StaticBody3D = null
	var _burn_progress: float = 0.0
	var _burning: bool = false

	func _ready() -> void:
		_mi = MeshInstance3D.new()
		_mi.mesh = OrigamiGeom.build_dry_knot_cluster(knot_radius)
		_mat = StandardMaterial3D.new()
		# Distinct pale brittle parchment-grey dry briar (V1.4 p.26: "以浅色枯裂边缘与不再生长的外形辨认")
		_mat.albedo_color = Color(0.76, 0.72, 0.65)
		_mat.roughness = 0.95
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mi.material_override = _mat
		add_child(_mi)

		if blocker_size.length() > 0.05:
			_blocker = StaticBody3D.new()
			_blocker.collision_layer = 1
			_blocker.collision_mask = 0
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = blocker_size
			cs.shape = box
			_blocker.add_child(cs)
			add_child(_blocker)

	func ignite() -> void:
		if is_burned or _burning:
			return
		_burning = true
		_burn_progress = 0.0
		_spawn_ash_burst()

	func restore() -> void:
		is_burned = false
		_burning = false
		_burn_progress = 0.0
		visible = true
		scale = Vector3.ONE
		_mi.scale = Vector3.ONE
		if _mat:
			_mat.albedo_color = Color(0.76, 0.72, 0.65)
			_mat.emission_enabled = false
		if _blocker:
			_blocker.collision_layer = 1

	func _spawn_ash_burst() -> void:
		var gp := GPUParticles3D.new()
		gp.one_shot = true
		gp.emitting = true
		gp.amount = 42
		gp.lifetime = 1.6
		gp.explosiveness = 0.85
		get_parent().add_child(gp)
		gp.global_position = global_position
		var pmat := ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pmat.emission_sphere_radius = knot_radius * 0.75
		pmat.direction = Vector3(0.0, 1.0, 0.0)
		pmat.spread = 95.0
		pmat.initial_velocity_min = 1.0
		pmat.initial_velocity_max = 3.4
		pmat.gravity = Vector3(0.0, -1.6, 0.0)
		pmat.scale_min = 0.05
		pmat.scale_max = 0.14
		pmat.color = Color(1.0, 0.58, 0.18, 1.0)
		gp.process_material = pmat
		var shard := BoxMesh.new()
		shard.size = Vector3(0.14, 0.025, 0.11)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.28, 0.22, 0.20)
		smat.emission_enabled = true
		smat.emission = Color(1.0, 0.45, 0.10)
		smat.emission_energy_multiplier = 3.0
		shard.material = smat
		gp.draw_pass_1 = shard
		get_tree().create_timer(2.2).timeout.connect(func():
			if is_instance_valid(gp):
				gp.queue_free()
		)

	func _physics_process(delta: float) -> void:
		if not _burning:
			return
		_burn_progress += delta * 1.65
		var p := clampf(_burn_progress, 0.0, 1.0)
		_mat.emission_enabled = true
		_mat.emission = Color(1.0, 0.48, 0.10)
		_mat.emission_energy_multiplier = lerpf(1.5, 5.5, sin(p * PI))
		_mat.albedo_color = Color(0.76, 0.72, 0.65).lerp(Color(0.14, 0.11, 0.11), p)
		_mi.scale = Vector3.ONE * lerpf(1.0, 0.08, p * p)
		_mi.rotation.y += delta * 3.5
		if p >= 1.0:
			_burning = false
			is_burned = true
			visible = false
			if _blocker:
				_blocker.collision_layer = 0
			burned_up.emit(knot_id)


class FireSwallowVFX extends Node3D:
	signal struck_target()

	var p0: Vector3
	var p1: Vector3
	var p2: Vector3
	var duration: float = 1.05
	var _t: float = 0.0
	var _active: bool = false
	var _light_src: Node3D = null
	var _on_hit: Callable

	func launch(from_pt: Vector3, ctrl_pt: Vector3, to_pt: Vector3, dur: float, on_hit_cb: Callable) -> void:
		p0 = from_pt
		p1 = ctrl_pt
		p2 = to_pt
		duration = maxf(0.35, dur)
		_on_hit = on_hit_cb
		_t = 0.0
		_active = true
		global_position = p0

		add_child(preload("res://scripts/luminous_paper.gd").swallow(.272))

		# Moving StrongLightSource: briefly flinches live black vines along flight path without burning them!
		_light_src = Node3D.new()
		_light_src.set_script(StrongLightScript)
		_light_src.set("light_id", "FireSwallow")
		_light_src.set("light_kind", 1)
		_light_src.set("effective_range", 2.8)
		_light_src.set("light_color", Color("ffd689"))
		_light_src.set("light_energy", 1.15)
		_light_src.set("is_active", true)
		var omni := OmniLight3D.new()
		omni.light_cull_mask=1
		omni.name = "Light3D"
		omni.light_color = Color("ffd689")
		omni.light_energy = 4.0
		omni.omni_range = 4.2
		omni.shadow_enabled = false
		_light_src.add_child(omni)
		add_child(_light_src)

		# Glowing origami ember trail
		var trail := GPUParticles3D.new()
		trail.amount = 36
		trail.lifetime = 0.45
		trail.emitting = true
		var pmat := ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
		pmat.spread = 35.0
		pmat.initial_velocity_min = 0.3
		pmat.initial_velocity_max = 1.0
		pmat.gravity = Vector3(0.0, 0.4, 0.0)
		pmat.scale_min = 0.04
		pmat.scale_max = 0.10
		pmat.color = Color(1.0, 0.91, 0.65, 0.95)
		trail.process_material = pmat
		var spark := BoxMesh.new()
		spark.size = Vector3(0.08, 0.08, 0.08)
		var spmat := StandardMaterial3D.new()
		spmat.albedo_color = Color(1.0, 0.85, 0.42)
		spmat.emission_enabled = true
		spmat.emission = Color("ffda86")
		spmat.emission_energy_multiplier = 4.5
		spark.material = spmat
		trail.draw_pass_1 = spark
		add_child(trail)

	func _physics_process(delta: float) -> void:
		if not _active:
			return
		_t += delta / duration
		var u := clampf(_t, 0.0, 1.0)
		var pos := _quad_bezier(p0, p1, p2, u)
		var ahead := _quad_bezier(p0, p1, p2, minf(1.0, u + 0.04))
		global_position = pos
		if pos.distance_to(ahead) > 0.005:
			look_at(ahead, Vector3.RIGHT if absf(pos.direction_to(ahead).y)>.995 else Vector3.UP)
		if u >= 1.0:
			_active = false
			if _on_hit.is_valid():
				_on_hit.call()
			struck_target.emit()
			queue_free()

	static func _quad_bezier(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
		var it := 1.0 - t
		return it * it * a + 2.0 * it * t * b + t * t * c


class WallLampShutter extends Node3D:
	signal shutter_toggled(is_open: bool)

	var is_open: bool = false
	var target_aim_world: Vector3 = Vector3(0.45, 1.15, 2.25)
	var _door_pivot: Node3D = null
	var _light_src: Node3D = null
	var _core_mat: StandardMaterial3D = null

	func _ready() -> void:
		# Brass/wood lantern sconce box
		var craft=preload("res://scripts/paper_craft.gd")
		var housing := MeshInstance3D.new()
		housing.mesh = OrigamiGeom.build_faceted_paper_box(Vector3(0.36, 0.44, 0.08), 0.02)
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color("#7d4126")
		hmat.roughness = 0.86
		housing.material_override = hmat
		add_child(housing)

		var core := MeshInstance3D.new()
		core.mesh = OrigamiGeom.build_faceted_paper_box(Vector3(0.24, 0.30, 0.20), 0.01)
		core.position = Vector3(0.0, 0.0, 0.117)
		_core_mat = StandardMaterial3D.new()
		_core_mat.albedo_color = Color(1.0, 0.92, 0.65)
		_core_mat.emission_enabled = true
		_core_mat.emission = Color(1.0, 0.82, 0.38)
		_core_mat.emission_energy_multiplier = 0.4
		core.material_override = _core_mat
		add_child(core)

		# Hinged paper shutter door blocking the beam until flipped open!
		_door_pivot = Node3D.new()
		_door_pivot.position = Vector3(-0.18, 0.0, 0.262)
		var door := MeshInstance3D.new()
		door.mesh = OrigamiGeom.build_faceted_paper_box(Vector3(0.38, 0.44, 0.05), 0.01)
		door.position = Vector3(0.18, 0.0, 0.0)
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = Color("#c48240")
		dmat.emission_enabled=true
		dmat.emission=Color("#853e18")
		dmat.emission_energy_multiplier=.36
		dmat.roughness = 0.90
		door.material_override = dmat
		_door_pivot.add_child(door)
		add_child(_door_pivot)
		var brass=craft.mat(Color("#f0b955"),.49)
		var trim=craft.cardstock(Color("#67351e"))
		for side in [-1,1]:
			craft.box(self,"Cap",Vector3(0,side*.222,.10),Vector3(.433,.055,.31),trim)
			craft.box(self,"Rim",Vector3(0,side*.207,.261),Vector3(.417,.016,.019),brass)
			craft.box(self,"Post",Vector3(side*.164,0,.169),Vector3(.039,.407,.166),trim)
			craft.box(_door_pivot,"PaperPleat",Vector3(.18+side*.135,0,.03),Vector3(.009,.385,.011),brass)
		craft.ring(_door_pivot,"Handle",Vector3(.24,0,.043),.053,.009,brass).rotation.x=PI*.5
		craft.box(self,"Crest",Vector3(0,.27,.1),Vector3(.239,.049,.19),brass)
		craft.box(self,"Heart",Vector3(0,0,.218),Vector3(.086,.086,.01),brass).rotation.z=PI*.25

		# SpotLight3D StrongLightSource aimed straight at Flight 1 Black Vine!
		_light_src = Node3D.new()
		_light_src.name = "WallLampStrongLight"
		_light_src.set_script(StrongLightScript)
		_light_src.position = Vector3(0.0, -0.05, 0.235)
		_light_src.set("light_id", "Tower2F_WallLamp")
		_light_src.set("light_kind", 0)  # SPOT
		_light_src.set("effective_range", 3.2)
		_light_src.set("spot_angle_deg", 61.0)
		_light_src.set("light_color", Color(1.0, 0.86, 0.52))
		_light_src.set("light_energy", 2.3)
		_light_src.set("is_active", false)

		var spot := SpotLight3D.new()
		spot.name = "Light3D"
		spot.light_color = Color(1.0, 0.86, 0.52)
		spot.light_energy = 2.3
		spot.light_cull_mask=1
		spot.spot_range = 7.5
		spot.spot_angle = 61.0
		spot.shadow_enabled = true
		_light_src.add_child(spot)
		add_child(_light_src)

	func aim_at_world(target_w: Vector3) -> void:
		target_aim_world = target_w
		if _light_src != null and is_inside_tree():
			_light_src.look_at(target_w, Vector3.UP)

	func set_open(open_state: bool) -> void:
		is_open = open_state
		if _light_src != null:
			_light_src.set("is_active", is_open)
			if is_open:
				_light_src.look_at(target_aim_world, Vector3.UP)
		if _core_mat != null:
			_core_mat.emission_energy_multiplier = 4.6 if is_open else 0.35
		shutter_toggled.emit(is_open)

	func _physics_process(delta: float) -> void:
		if _door_pivot != null:
			var target_rot := deg_to_rad(-118.0) if is_open else 0.0
			_door_pivot.rotation.y = lerpf(_door_pivot.rotation.y, target_rot, clampf(delta * 8.0, 0.0, 1.0))


class BellSoundwaveVFX extends Node3D:
	var _rings: Array[Dictionary] = []

	func emit_chime(center_w: Vector3) -> void:
		for i in range(3):
			var ring := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = 0.958
			tor.outer_radius = 0.977
			tor.rings = 16
			tor.ring_segments = 6
			ring.mesh = tor
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(1.0, 0.90, 0.56, 0.82)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.84, 0.38)
			mat.emission_energy_multiplier = 3.2
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ring.material_override = mat
			add_child(ring)
			ring.global_position = center_w
			ring.scale = Vector3.ONE * 0.4
			_rings.append({"node": ring, "mat": mat, "age": -float(i) * 0.34})

	func _physics_process(delta: float) -> void:
		for i in range(_rings.size() - 1, -1, -1):
			var r: Dictionary = _rings[i]
			r["age"] = float(r["age"]) + delta
			var a: float = float(r["age"])
			var node: MeshInstance3D = r["node"]
			if a < 0.0:
				node.visible = false
				continue
			node.visible = true
			var life := clampf(a / 2.1, 0.0, 1.0)
			node.scale = Vector3(1.,.38,1.) * lerpf(0.6, 9.0, life)
			node.rotation.x=.11*sin(a*1.3)
			(r["mat"] as StandardMaterial3D).albedo_color.a = (1.0 - life) * 0.78
			if life >= 1.0:
				node.queue_free()
				_rings.remove_at(i)
