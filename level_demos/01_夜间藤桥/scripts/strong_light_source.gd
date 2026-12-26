class_name StrongLightSource
extends Node3D

## Physics-raycasted strong light emitter matching real rendered shadows (group: "strong_lights").
## Supports SPOT (wall lamp), OMNI (sky lantern / watch lantern / fire swallow), and DIRECTIONAL (morning sun).

enum LightKind {
	SPOT,
	OMNI,
	DIRECTIONAL,
}

@export var light_id: String = "StrongLight"
@export var light_kind: LightKind = LightKind.OMNI
@export var is_active: bool = true:
	set(value):
		is_active = value
		_sync_light()
@export var effective_range: float = 5.5
@export var spot_angle_deg: float = 34.0
@export var light_color: Color = Color(1.0, 0.85, 0.55)
@export var light_energy: float = 3.2
@export var occluder_collision_mask: int = 2  # Only the physical shadow layer, never a walk ramp.
@export var ignore_rids: Array[RID] = []

var _light_node: Light3D = null


func _ready() -> void:
	add_to_group("strong_lights")
	_light_node = get_node_or_null("Light3D")
	_sync_light()


func _sync_light() -> void:
	if not is_inside_tree():
		return
	if _light_node == null:
		_light_node = get_node_or_null("Light3D")
	if _light_node != null:
		_light_node.visible = is_active
		_light_node.light_color = light_color
		_light_node.light_energy = light_energy
		if _light_node is OmniLight3D:
			(_light_node as OmniLight3D).omni_range = effective_range * 1.35
		elif _light_node is SpotLight3D:
			var sl := _light_node as SpotLight3D
			sl.spot_range = effective_range * 1.25
			sl.spot_angle = spot_angle_deg


func sample_point(world_point: Vector3, space_state: PhysicsDirectSpaceState3D, extra_exclude: Array[RID] = []) -> Dictionary:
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
	var ex: Array[RID] = []
	ex.append_array(ignore_rids)
	ex.append_array(extra_exclude)
	query.exclude = ex

	if light_kind == LightKind.DIRECTIONAL:
		# DirectionalLight3D shines along -Z, so sun sits along +Z
		var to_sun := global_transform.basis.z.normalized()
		query.from = world_point + to_sun * 0.08
		query.to = world_point + to_sun * 45.0
		var hit := space_state.intersect_ray(query)
		if hit.is_empty():
			result["lit"] = true
			result["intensity"] = 1.0
			result["incoming_dir"] = -to_sun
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

	var ray_from := light_pos + dir_from_light * 0.14
	var ray_to := world_point - dir_from_light * 0.08
	if ray_from.distance_to(ray_to) > 0.05:
		query.from = ray_from
		query.to = ray_to
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			return result

	var falloff := clampf(1.0 - pow(dist / effective_range, 1.6), 0.18, 1.0)
	result["lit"] = true
	result["intensity"] = falloff * cone_factor
	result["incoming_dir"] = dir_from_light
	return result
