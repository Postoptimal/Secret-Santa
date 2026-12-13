extends ColorRect

@export_group("References")
@export var day_manager: DayManager
@export var horror_manager: ScriptedHorrorManager
@export var bedroom_door: Door
@export var player: Node2D

@export_group("Narrative Triggers")
@export var discovery_events: Array[StringName] = [
	&"unexplained_writing_discovered",
	&"fisherman_clothing_discovered",
	&"sophia_clothing_discovered",
	&"head_event_awakening",
	&"fisherman_head_examined",
	&"fisherman_belongings_discovered"
]

@export var first_discovery_strength := 0.22
@export var further_discovery_strength := 0.14
@export var isolated_strength := 0.70
@export var head_event_strength := 0.92
@export var corruption_transition_speed := 2.0

@export_group("Proximity")
@export var corruption_start_distance := 64.0
@export var full_corruption_distance := 16.0

@export_group("Visual Tuning")
@export_range(-1.0, 1.0, 0.01) var debug_corruption_override := -1.0

var mask_material: ShaderMaterial
var discoveries: Dictionary = {}
var corruption := 0.0
var animation_time := 0.0
var head_discovered := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	if day_manager == null or horror_manager == null or bedroom_door == null or player == null:
		push_warning("[BEDROOM] Required references are missing.")
		set_process(false)
		return

	if material is ShaderMaterial:
		mask_material = material.duplicate() as ShaderMaterial
		material = mask_material

		mask_material.set_shader_parameter("corruption", 0.0)
		mask_material.set_shader_parameter("glitch_time", 0.0)
		mask_material.set_shader_parameter("mask_size", size)
	else:
		push_warning("[BEDROOM] Mask has no ShaderMaterial.")

	horror_manager.narrative_requested.connect(_on_narrative_requested)
	bedroom_door.door_unlocked.connect(_reveal_bedroom)

	if not bedroom_door.locked:
		_reveal_bedroom()


func _process(delta: float) -> void:
	if not bedroom_door.locked:
		_reveal_bedroom()
		return

	if mask_material == null:
		return

	animation_time += delta

	var maximum_corruption := _get_target_corruption()
	var proximity := _get_proximity_factor()
	var target := maximum_corruption * proximity

	var weight := 1.0 - exp(-corruption_transition_speed * delta)

	corruption = lerpf(corruption, target, weight)

	if target == 0.0 and corruption < 0.001:
		corruption = 0.0

	mask_material.set_shader_parameter("corruption", corruption)
	mask_material.set_shader_parameter("glitch_time", animation_time)
	mask_material.set_shader_parameter("mask_size", size)


func _get_proximity_factor() -> float:
	var transform := get_global_transform()
	var local_player := transform.affine_inverse() * player.global_position

	var closest_point := Vector2(
		clampf(local_player.x, 0.0, size.x),
		clampf(local_player.y, 0.0, size.y)
	)

	var world_point := transform * closest_point

	var distance := player.global_position.distance_to(world_point)

	var outer_distance := maxf(
		corruption_start_distance,
		full_corruption_distance + 0.001
	)

	var proximity := 1.0 - clampf(
		inverse_lerp(
			full_corruption_distance,
			outer_distance,
			distance
		),
		0.0,
		1.0
	)

	return proximity * proximity * (3.0 - 2.0 * proximity)


func _on_narrative_requested(event_id: StringName) -> void:
	if discovery_events.has(event_id):
		register_discovery(event_id)


func register_discovery(event_id: StringName) -> void:
	if discoveries.has(event_id):
		return

	discoveries[event_id] = true

	if event_id == &"head_event_awakening" or event_id == &"fisherman_head_examined":
		head_discovered = true


func _get_target_corruption() -> float:
	if OS.is_debug_build() and debug_corruption_override >= 0.0:
		return debug_corruption_override

	var target := 0.0

	if not discoveries.is_empty():
		target = minf(
			first_discovery_strength
			+ further_discovery_strength * (discoveries.size() - 1),
			0.62
		)

	var config := day_manager.get_day_config()

	if config != null and config.isolated:
		target = maxf(target, isolated_strength)

	if head_discovered:
		target = maxf(target, head_event_strength)

	return clampf(target, 0.0, 1.0)


func _reveal_bedroom() -> void:
	hide()
	set_process(false)
