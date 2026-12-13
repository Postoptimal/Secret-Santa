extends InteractableArea
class_name Door

signal door_used
signal door_unlocked

@export var destination: Marker2D
@export var day_manager: DayManager

@export_group("Lock settings")
@export var locked: bool = false
@export var key_id: StringName = &""
@export var destination_location: WarmthManager.Location

@export_group("Sound Effects")
@export var door_sfx: AudioStream
@export var unlock_sfx: AudioStream
@export var locked_sfx: AudioStream
@export var door_sound_duration: float = 1.0
@export var unlock_sound_duration: float = 1.0
@export var locked_sound_duration: float = 1.0
@export var door_volume_db: float = -2.0


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if inventory_node == null:
		return false

	if not is_instance_valid(destination):
		return false

	if not is_destination_available():
		return false

	if locked:
		if key_id == &"":
			return false

		return inventory_node.has_item_id(key_id)

	return true


func can_play_blocked_feedback(inventory_node: Inventory) -> bool:
	if not enabled or inventory_node == null:
		return false

	if not is_instance_valid(destination):
		return false

	if not is_destination_available():
		return true

	if locked:
		return key_id == &"" or not inventory_node.has_item_id(key_id)

	return false


func play_blocked_feedback() -> void:
	play_sound_tail(locked_sfx, locked_sound_duration)


func play_sound_tail(audio: AudioStream, duration: float) -> void:
	if audio == null:
		return

	var start_position: float = 0.0

	if duration > 0.0:
		start_position = maxf(
			0.0,
			audio.get_length() - duration
		)

	SfxPlayer.play(
		audio,
		false,
		false,
		0.5,
		false,
		door_volume_db,
		start_position,
		false,
		false
	)


func play_door_sound() -> void:
	play_sound_tail(door_sfx, door_sound_duration)


func _on_interact(inventory_node: Inventory) -> void:
	var player := inventory_node.get_parent() as CharacterBody2D

	if player == null:
		return

	var was_locked := locked

	if was_locked:
		unlock()

	player.velocity = Vector2.ZERO
	player.global_position = destination.global_position

	var warmth_manager := player.get_node_or_null(
		"WarmthManager"
	) as WarmthManager

	if warmth_manager != null:
		warmth_manager.set_location(destination_location)

	if not was_locked:
		play_door_sound()

	door_used.emit()


func unlock() -> void:
	if not locked:
		return

	locked = false

	play_sound_tail(unlock_sfx, unlock_sound_duration)

	door_unlocked.emit()


func lock() -> void:
	locked = true


func is_destination_available() -> bool:
	if day_manager == null:
		return true

	var config := day_manager.get_day_config()

	if config == null:
		return true

	if config.isolated:
		return destination_location == WarmthManager.Location.COTTAGE

	return true
