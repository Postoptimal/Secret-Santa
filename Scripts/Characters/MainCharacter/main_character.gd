extends Actor
class_name Player

@onready var interaction_area: InteractionArea = $NodesToFlip/InteractionArea


func _physics_process(_delta: float) -> void:
	if activity_active:
		velocity = Vector2.ZERO
		return

	var input_direction := Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized()
	statistic_list.set_value_of("inputdirection", input_direction)

	var speed: float = 0.0

	if statistic_list.get_value_of("canmove") == true:
		speed = statistic_list.get_value_of("walkspeed")

	move_actor(input_direction, speed)

	if Input.is_action_just_pressed("action_primary"):
		interaction_area.interact()

	if Input.is_action_just_pressed("action_secondary"):
		interaction_area.drop_item()


func can_start_activity() -> bool:
	if not super.can_start_activity():
		return false

	if animation_engine == null:
		return false

	return statistic_list.get_value_of("canmove") == true
