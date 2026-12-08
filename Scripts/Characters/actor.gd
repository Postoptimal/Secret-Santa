extends CharacterBody2D
class_name Actor

@export_group("Visuals")
@export var animation_engine: StateEngine
@export var sprite_faces_left: bool = false
@export var idle_animation: StringName = &"idle"
@export var walk_animation: StringName = &"walking"

@onready var statistic_list: StatisticList = get_node_or_null("StatisticList") as StatisticList
@onready var nodes_to_flip: Node2D = get_node_or_null("NodesToFlip") as Node2D
@onready var animated_sprite_2d: AnimatedSprite2D = _find_animated_sprite()

var activity_active: bool = false
var activity_animation: StringName = &"idle"


func _find_animated_sprite() -> AnimatedSprite2D:
	var sprite := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null:
		sprite = get_node_or_null("NodesToFlip/AnimatedSprite2D") as AnimatedSprite2D
	return sprite


func move_actor(direction: Vector2, speed: float) -> bool:
	velocity = direction * speed
	face_direction(velocity.x)
	var collided := move_and_slide()
	_update_movement_animation()
	return collided


func stop_moving() -> void:
	velocity = Vector2.ZERO
	_update_movement_animation()


func face_direction(horizontal: float) -> void:
	if is_zero_approx(horizontal):
		return

	var flipped := (horizontal < 0.0) != sprite_faces_left

	if nodes_to_flip != null:
		nodes_to_flip.scale.x = -1.0 if flipped else 1.0
	elif animated_sprite_2d != null:
		animated_sprite_2d.flip_h = flipped


func play_animation(animation_name: StringName) -> bool:
	if animated_sprite_2d == null or animated_sprite_2d.sprite_frames == null:
		return false

	if not animated_sprite_2d.sprite_frames.has_animation(animation_name):
		return false

	animated_sprite_2d.play(animation_name)
	return true


func _update_movement_animation() -> void:
	if animation_engine != null or activity_active:
		return

	if velocity.length_squared() > 0.01:
		play_animation(walk_animation)
	else:
		play_animation(idle_animation)


func can_start_activity() -> bool:
	return not activity_active


func start_activity(animation_name: StringName) -> bool:
	if not can_start_activity():
		return false

	activity_active = true
	activity_animation = animation_name
	velocity = Vector2.ZERO

	if animation_engine != null:
		animation_engine.transition_to_new_state(&"activity")
	elif not play_animation(animation_name):
		play_animation(idle_animation)

	return true


func finish_activity() -> void:
	if not activity_active:
		return

	activity_active = false

	if animation_engine != null:
		animation_engine.transition_to_new_state(&"idle")
	else:
		play_animation(idle_animation)
