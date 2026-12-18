
extends Node

@export_group("Footstep Sounds")
@export var indoor_sounds: Array[AudioStream] = []
@export var outdoor_sounds: Array[AudioStream] = []
@export var snow_sounds: Array[AudioStream] = []

@export_group("Playback")
@export var footstep_frames: PackedInt32Array = PackedInt32Array([0])
@export var volume_db: float = -18.0

@onready var player: CharacterBody2D = get_parent()
@onready var sprite: AnimatedSprite2D = $"../NodesToFlip/AnimatedSprite2D"
@onready var warmth_manager: WarmthManager = $"../WarmthManager"


func _ready() -> void:
	sprite.frame_changed.connect(_on_frame_changed)


func _on_frame_changed() -> void:
	if get_tree().paused:
		return

	if sprite.animation not in [
		&"walking",
		&"walking_no_eyes",
		&"walking_bloodied"
	]:
		return

	if not footstep_frames.has(sprite.frame):
		return

	if not is_player_walking():
		return

	var sounds := get_footstep_sounds()

	if sounds.is_empty():
		return

	var sound: AudioStream = sounds.pick_random()

	if sound == null:
		return

	SfxPlayer.play(
		sound,
		false,
		false,
		0.5,
		false,
		volume_db
	)


func is_player_walking() -> bool:
	if player.get("activity_active") == true:
		return (
			warmth_manager.day_manager != null
			and warmth_manager.day_manager.is_introduction
		)

	return player.get_real_velocity().length_squared() > 0.01


func get_footstep_sounds() -> Array[AudioStream]:
	if warmth_manager.current_location != WarmthManager.Location.OUTDOORS:
		return indoor_sounds

	if player.call("is_on_path"):
		return outdoor_sounds

	var day_manager := warmth_manager.day_manager

	if day_manager != null:
		var snow_amount := int(
			day_manager.get_world_stats().get_value_of(
				Stats.SNOW_AMOUNT
			)
		)

		if snow_amount > 0 and not snow_sounds.is_empty():
			return snow_sounds

	return outdoor_sounds
