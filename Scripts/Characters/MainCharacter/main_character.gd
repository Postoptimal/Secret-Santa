
extends CharacterBody2D

@onready var statistic_list: StatisticList = $StatisticList
@onready var animated_sprite_2d: AnimatedSprite2D = $NodesToFlip/AnimatedSprite2D
@onready var nodes_to_flip: Node2D = $NodesToFlip
@onready var nodes_to_rotate: Node2D = $NodesToRotate
@onready var warmth_manager: WarmthManager = $WarmthManager
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var interaction_area: InteractionArea = $NodesToRotate/InteractionArea

@export var animation_engine: StateEngine

@export_group("Snow Movement")
@export_range(0.1, 1.0, 0.05) var half_snow_speed_multiplier: float = 0.85
@export_range(0.1, 1.0, 0.05) var full_snow_speed_multiplier: float = 0.70

@export_group("Path Movement")
@export var paths_tile_map_layer: TileMapLayer
@export_range(1.0, 2.0, 0.05) var path_speed_multiplier: float = 1.20

var activity_active: bool = false
var activity_animation: StringName = &"idle"


func _physics_process(_delta: float) -> void:
	if activity_active:
		velocity = Vector2.ZERO
		return

	statistic_list.set_value_of(
		"inputdirection",
		Input.get_vector(
			"move_left",
			"move_right",
			"move_up",
			"move_down"
		).normalized()
	)

	if statistic_list.get_value_of("canmove") == true:
		velocity = (
			statistic_list.get_value_of("inputdirection")
			* statistic_list.get_value_of("walkspeed")
			* get_snow_speed_multiplier()
			* get_path_speed_multiplier()
		)
	else:
		velocity = Vector2.ZERO

	if statistic_list.get_value_of("inputdirection") != Vector2.ZERO:
		nodes_to_rotate.rotation = Vector2(1, 0).angle_to(
			statistic_list.get_value_of("inputdirection")
		)

	if velocity.x > 0:
		nodes_to_flip.scale.x = 1.0
	elif velocity.x < 0:
		nodes_to_flip.scale.x = -1.0

	move_and_slide()

	if Input.is_action_just_pressed("action_primary"):
		interaction_area.interact()

	if activity_active:
		return

	if Input.is_action_just_pressed("action_secondary"):
		interaction_area.drop_item()


func get_snow_speed_multiplier() -> float:
	if warmth_manager == null:
		return 1.0

	if warmth_manager.current_location != WarmthManager.Location.OUTDOORS:
		return 1.0

	var day_manager := warmth_manager.day_manager

	if day_manager == null:
		return 1.0

	var world_stats := day_manager.get_world_stats()

	if world_stats == null:
		return 1.0

	var snow_amount := int(
		world_stats.get_value_of(Stats.SNOW_AMOUNT)
	)

	match snow_amount:
		1:
			return half_snow_speed_multiplier
		2:
			return full_snow_speed_multiplier
		_:
			return 1.0


func is_on_path() -> bool:
	if not is_instance_valid(paths_tile_map_layer):
		return false

	if warmth_manager == null:
		return false

	if warmth_manager.current_location != WarmthManager.Location.OUTDOORS:
		return false

	var cell := paths_tile_map_layer.local_to_map(
		paths_tile_map_layer.to_local(
			body_collision.global_position
		)
	)

	return paths_tile_map_layer.get_cell_source_id(cell) != -1


func get_path_speed_multiplier() -> float:
	if is_on_path():
		return path_speed_multiplier

	return 1.0


func start_activity(animation_name: StringName) -> bool:
	if activity_active or animation_engine == null:
		return false

	if not statistic_list.get_value_of("canmove"):
		return false

	# The interaction area's rotation remembers the last facing direction,
	# even after Sophia has stopped moving.
	if animation_name == &"fishing":
		var facing := Vector2.RIGHT.rotated(nodes_to_rotate.rotation)
		if facing.y > 0.0 and facing.y >= absf(facing.x) - 0.001:
			var frames := animated_sprite_2d.sprite_frames
			if frames.has_animation(&"frontfishing") and frames.get_frame_count(&"frontfishing") > 0:
				animation_name = &"frontfishing"

	activity_active = true
	activity_animation = animation_name
	velocity = Vector2.ZERO

	animation_engine.transition_to_new_state(&"activity")

	return true


func finish_activity() -> void:
	if not activity_active:
		return

	activity_active = false
	activity_animation = &"idle"

	animation_engine.transition_to_new_state(&"idle")


func play_timed_activity(
	animation_name: StringName,
	duration: float
) -> void:
	if duration <= 0.0:
		return

	if get_tree().paused:
		return

	var day_manager := warmth_manager.day_manager

	if day_manager != null:
		if day_manager.get_world_stats().get_value_of(
			Stats.GAME_STATE
		) != Stats.GameState.PLAYING:
			return

	if not start_activity(animation_name):
		return

	await get_tree().create_timer(
		duration,
		false
	).timeout

	finish_activity()
