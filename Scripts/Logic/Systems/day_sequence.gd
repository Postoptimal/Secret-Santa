extends DaySystem
class_name DaySequence

## Shared dependencies and camera handling for narrative day transitions.
@export var day_transition: DayTransition
@export var warmth_manager: WarmthManager


func reset_camera() -> void:
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		camera.reset_smoothing()
		camera.force_update_scroll()


func move_player_to(marker: Marker2D, location: WarmthManager.Location, warning: String) -> void:
	if marker == null:
		push_warning(warning)
		return

	var player := warmth_manager.get_parent() as CharacterBody2D
	if player == null:
		return

	player.velocity = Vector2.ZERO
	player.global_position = marker.global_position
	warmth_manager.set_location(location)
