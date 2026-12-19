extends Node

@export_group("Footstep Sounds")
@export var indoor_sounds: Array[AudioStream] = []
@export var outdoor_sounds: Array[AudioStream] = []
@export var snow_sounds: Array[AudioStream] = []

@export_group("Playback")
@export var footstep_frames: PackedInt32Array = PackedInt32Array([0])
@export var volume_db: float = -18.0

@export_group("Footprints")
@export var footprint_parent: Node2D
@export var left_footprint: Texture2D
@export var right_footprint: Texture2D
@export var footprint_offset := Vector2(0, 0)
@export var foot_spacing := 2.0
@export var footprint_rotation_degrees := 0.0
@export_range(0.0, 1.0, 0.05) var half_snow_alpha := 0.45
@export_range(0.0, 1.0, 0.05) var full_snow_alpha := 0.75
@export var footprint_lifetime := 30.0
@export var footprint_fade_duration := 5.0

@onready var player: CharacterBody2D = get_parent()
@onready var sprite: AnimatedSprite2D = $"../NodesToFlip/AnimatedSprite2D"
@onready var warmth_manager: WarmthManager = $"../WarmthManager"
@onready var feet: CollisionShape2D = $"../CollisionShape2D"

var left_step := true


func _ready() -> void:
	sprite.frame_changed.connect(_on_frame_changed)

	if is_instance_valid(warmth_manager.day_manager):
		warmth_manager.day_manager.day_started.connect(clear_footprints)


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

	spawn_footprint()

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


func get_snow_underfoot() -> int:
	if warmth_manager.current_location != WarmthManager.Location.OUTDOORS:
		return 0

	if player.call("is_on_path"):
		return 0

	var day_manager := warmth_manager.day_manager

	if day_manager == null:
		return 0

	return int(day_manager.get_world_stats().get_value_of(Stats.SNOW_AMOUNT))


func get_footstep_sounds() -> Array[AudioStream]:
	if warmth_manager.current_location != WarmthManager.Location.OUTDOORS:
		return indoor_sounds

	if get_snow_underfoot() > 0 and not snow_sounds.is_empty():
		return snow_sounds

	return outdoor_sounds


func spawn_footprint() -> void:
	var snow := get_snow_underfoot()

	if snow not in [1, 2] or not is_instance_valid(footprint_parent):
		return

	if left_footprint == null:
		return

	var direction := player.get_real_velocity().normalized()

	if direction.is_zero_approx():
		return

	var footprint := Sprite2D.new()
	footprint.texture = left_footprint if left_step or right_footprint == null else right_footprint
	footprint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	footprint.modulate.a = half_snow_alpha if snow == 1 else full_snow_alpha

	footprint_parent.add_child(footprint)

	var side := -1.0 if left_step else 1.0
	footprint.global_position = (
		feet.global_position + footprint_offset
		+ direction.orthogonal() * side * foot_spacing
	).round()
	footprint.global_rotation = direction.angle() + PI / 2.0 + deg_to_rad(footprint_rotation_degrees)

	left_step = not left_step

	var tween := footprint.create_tween()
	tween.tween_interval(maxf(0.0, footprint_lifetime))
	tween.tween_property(footprint, "modulate:a", 0.0, maxf(0.0, footprint_fade_duration))
	tween.tween_callback(footprint.queue_free)


func clear_footprints(_day: int) -> void:
	if not is_instance_valid(footprint_parent):
		return

	for footprint in footprint_parent.get_children():
		footprint.queue_free()

	left_step = true
