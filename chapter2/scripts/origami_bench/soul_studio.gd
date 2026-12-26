extends RefCounted
## A single orthographic exposure, with three differently oriented instances
## of every real sheet. The fourth quadrant records the physical paper mix.
const SIZE := 512
const LIMIT := 45000
const INK := Color("#16223a")
const SWATCHES := {"fire": Color("#f0a858"), "wood": Color("#c8ad84"), "sound": Color("#c7c4df")}
const PULP_MEAN := {"fire":Color(1,.8796,.5395),"wood":Color(.7231,.6308,.4793),"sound":Color(.956,.9387,.8879)}

static func capture(host: Node, nodes: Array, stats: Dictionary) -> PackedByteArray:
	if nodes.is_empty() or DisplayServer.get_name() == "headless":
		return PackedByteArray()
	var viewport := SubViewport.new()
	viewport.name = "SoulStudio"
	viewport.size = Vector2i(SIZE,SIZE)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.msaa_3d = Viewport.MSAA_2X
	host.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.0
	camera.position = Vector3(0,0,4)
	camera.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = INK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d4defc")
	env.ambient_light_energy = 0.42
	camera.environment = env
	viewport.add_child(camera)
	_light(viewport, Vector3(-1,1.2,2), Color("#ffe5c1"), 0.81)
	_light(viewport, Vector3(1.5,0.4,-1), Color("#a3caff"), 0.61)

	# New mesh resources replace old ones during the breath animation.
	# Retain the original mesh and copy its shader parameters before awaiting.
	var pieces: Array[Dictionary] = []
	# At contact-sheet scale the cotton fibres alias into salt-and-
	# pepper pixels. Diffuse the fibres while preserving every UV crease.
	var smooth_fibre := Image.create(2,2,false,Image.FORMAT_RGB8)
	smooth_fibre.fill(Color(0.5,0.5,1.0))
	var normal_map := ImageTexture.create_from_image(smooth_fibre)
	var upright := false
	var undo_yaw := Transform3D(Basis(Vector3.UP,-stats.get("primary_yaw",0.0)),Vector3.ZERO)
	for sheet in nodes:
		var source: MeshInstance3D = sheet.mesh_instance
		if source.mesh == null:
			continue
		var material: ShaderMaterial = sheet.mat.duplicate()
		material.set_shader_parameter("fiber_tex",normal_map)
		var pulp := Image.create(2,2,false,Image.FORMAT_RGB8)
		pulp.fill(PULP_MEAN.get(sheet.paper_type, PULP_MEAN.fire).linear_to_srgb())
		material.set_shader_parameter("pulp_tex",ImageTexture.create_from_image(pulp))
		material.set_shader_parameter("breath",0.)
		material.set_shader_parameter("iron_progress",-1.)
		upright = upright or absf(sheet.transform.basis.y.normalized().y)<.35
		pieces.append({"pose":undo_yaw*sheet.transform*source.transform,"mesh":source.mesh,"material":material})
	if pieces.is_empty():
		viewport.queue_free()
		return PackedByteArray()
	_view(viewport,pieces,Vector3.UP,Vector3.FORWARD,Vector2(-.5,.5))
	var hero := Vector3(-.46,.39,1.0) if upright else Vector3(.76,.83,1.0)
	_view(viewport,pieces,hero,Vector3.UP,Vector2(.5,.5))
	_view(viewport,pieces,Vector3(1,.14,.08),Vector3.UP,Vector2(-.5,-.5))
	await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	viewport.queue_free()
	if picture == null or picture.is_empty():
		return PackedByteArray()
	picture.convert(Image.FORMAT_RGB8)
	_swatches(picture,stats.material_mix)
	return _png(picture)

static func _light(viewport: SubViewport, source: Vector3, tint: Color, strength: float) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = tint
	light.light_energy = strength
	light.basis = Basis.looking_at(-source.normalized(),Vector3.UP)
	viewport.add_child(light)

static func _view(viewport: SubViewport, pieces: Array[Dictionary], eye: Vector3, up: Vector3, at: Vector2) -> void:
	var turn := Transform3D(Basis.looking_at(-eye.normalized(),up).inverse(),Vector3.ZERO)
	var bounds := AABB()
	for i in pieces.size():
		var piece := pieces[i]
		var box: AABB = turn * piece.pose * piece.mesh.get_aabb()
		bounds = box if i==0 else bounds.merge(box)
	var scale_factor := .89/maxf(.001,maxf(bounds.size.x,bounds.size.y))
	var frame := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale_factor),
		Vector3(at.x,at.y,0) - bounds.get_center()*scale_factor)
	for piece in pieces:
		var model := MeshInstance3D.new()
		model.mesh = piece.mesh
		model.material_override = piece.material
		model.transform = frame * turn * piece.pose
		viewport.add_child(model)

static func _swatches(pic: Image, mix: Dictionary) -> void:
	var rule := Color("#304058")
	pic.fill_rect(Rect2i(255,12,2,488),rule)
	pic.fill_rect(Rect2i(12,255,488,2),rule)
	var row := 0
	for paper: String in SWATCHES:
		var y := 317+row*51
		var tint: Color = SWATCHES[paper]
		pic.fill_rect(Rect2i(286,y,31,31),tint)
		pic.fill_rect(Rect2i(328,y+11,151,9),rule)
		var width := roundi(151.0 * float(mix.get(paper,0.0)))
		if width>0:
			pic.fill_rect(Rect2i(328,y+11,width,9),tint)
		row += 1

static func _png(pic: Image) -> PackedByteArray:
	# Paper fibres add high-frequency noise. Quantize colour before giving
	# up silhouette resolution, and always send a 512px composite.
	var encoded := pic.save_png_to_buffer()
	if encoded.size() < LIMIT:
		return encoded
	for size in [512,384,288,224,160,96]:
		var reduced := pic.duplicate() as Image
		if size < SIZE:
			reduced.resize(size,size,Image.INTERPOLATE_BILINEAR)
		reduced.convert(Image.FORMAT_RGBA4444)
		reduced.convert(Image.FORMAT_RGB8)
		if size < SIZE:
			reduced.resize(SIZE,SIZE,Image.INTERPOLATE_NEAREST)
		encoded = reduced.save_png_to_buffer()
		if encoded.size() < LIMIT:
			return encoded
	return PackedByteArray()
