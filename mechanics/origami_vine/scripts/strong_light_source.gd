class_name StrongLightSource
extends Node3D

## Strong light source with exact physics-raycast occlusion checks matching
## visual shadows (group: "strong_lights").
## Collision layer 2 (mask = 2) is LightOccluder; WorldSurface (layer 1) also blocks light (mask = 3).

enum LightKind {
	SPOT,
	OMNI,
	DIRECTIONAL,
}

@export var light_id: String = "StorybookLantern"
@export var light_kind: LightKind = LightKind.OMNI
@export var is_active: bool = true:
	set(value):
		is_active = value
		_sync_light()
@export var effective_range: float = 5.4
@export var spot_angle_deg: float = 34.0
@export var light_color: Color = Color(1.0, 0.85, 0.55)
@export var light_energy: float = 3.6
@export var occluder_collision_mask: int = 3  # Layer 1 (WorldSurface) + Layer 2 (LightOccluder)

var _light_node: Light3D = null
var _glow_mesh: MeshInstance3D = null


func _ready() -> void:
	add_to_group("strong_lights")
	_light_node = get_node_or_null("Light3D")
	_glow_mesh = get_node_or_null("LanternCore")
	_sync_light()


func _sync_light() -> void:
	if not is_inside_tree():
		return
	if _light_node == null:
		_light_node = get_node_or_null("Light3D")
	if _glow_mesh == null:
		_glow_mesh = get_node_or_null("LanternCore")
	if _light_node != null:
		_light_node.visible = is_active
		_light_node.light_color = light_color
		_light_node.light_energy = light_energy
		_light_node.shadow_enabled = true
		if _light_node is OmniLight3D:
			(_light_node as OmniLight3D).omni_range = effective_range * 1.35
		elif _light_node is SpotLight3D:
			var sl := _light_node as SpotLight3D
			sl.spot_range = effective_range * 1.25
			sl.spot_angle = spot_angle_deg
	if _glow_mesh != null:
		var mat := _glow_mesh.get_active_material(0)
		if mat is StandardMaterial3D:
			(mat as StandardMaterial3D).emission_energy_multiplier = 4.2 if is_active else 0.08


## Returns a Dictionary { lit: bool, intensity: float, incoming_dir: Vector3, light_id: String }
## for any world point using real physics occlusion against WorldSurface & LightOccluder layers.
func sample_point(world_point: Vector3, space_state: PhysicsDirectSpaceState3D, exclude_rids: Array[RID] = []) -> Dictionary:
	var result := {
		"lit": false,
		"intensity": 0.0,
		"incoming_dir": Vector3.UP,
		"light_id": light_id,
	}
	if not is_active or not is_visible_in_tree():
		return result

	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = occluder_collision_mask
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.exclude = exclude_rids

	if light_kind == LightKind.DIRECTIONAL:
		var to_light := global_transform.basis.z.normalized()
		query.from = world_point + to_light * 0.06
		query.to = world_point + to_light * 40.0
		var hit := space_state.intersect_ray(query)
		if hit.is_empty():
			result["lit"] = true
			result["intensity"] = 1.0
			result["incoming_dir"] = -to_light
		return result

	var light_pos := global_position
	var delta := world_point - light_pos
	var dist := delta.length()
	if dist > effective_range or dist < 0.001:
		return result

	var dir_from_light := delta / dist
	var cone_factor := 1.0
	if light_kind == LightKind.SPOT:
		var forward := -global_transform.basis.z.normalized()
		var cos_ang := forward.dot(dir_from_light)
		var cos_limit := cos(deg_to_rad(spot_angle_deg))
		if cos_ang < cos_limit:
			return result
		cone_factor = clampf((cos_ang - cos_limit) / maxf(0.05, 1.0 - cos_limit), 0.0, 1.0)

	# Raycast from light toward sample point (stop slightly short of point to avoid grazing the host wall)
	var ray_from := light_pos + dir_from_light * 0.12
	var ray_to := world_point - dir_from_light * 0.05
	if ray_from.distance_to(ray_to) > 0.04:
		query.from = ray_from
		query.to = ray_to
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			return result

	var falloff := clampf(1.0 - pow(dist / effective_range, 1.7), 0.12, 1.0)
	result["lit"] = true
	result["intensity"] = falloff * cone_factor
	result["incoming_dir"] = dir_from_light
	return result
