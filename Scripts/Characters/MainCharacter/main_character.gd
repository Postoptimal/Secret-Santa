extends CharacterBody2D

@onready var statistic_list: StatisticList = $StatisticList
@onready var animated_sprite_2d: AnimatedSprite2D = $NodesToFlip/AnimatedSprite2D
@onready var nodes_to_flip: Node2D = $NodesToFlip
@onready var interaction_area: InteractionArea = $NodesToFlip/InteractionArea

func _physics_process(delta: float) -> void:
	
	statistic_list.set_value_of("inputdirection", Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized())
	
	if statistic_list.get_value_of("canmove") == true:
		velocity = statistic_list.get_value_of("inputdirection") * statistic_list.get_value_of("walkspeed")
	
	if velocity.x > 0:
		nodes_to_flip.scale.x = 1.0
	elif velocity.x < 0:
		nodes_to_flip.scale.x = -1.0
	
	move_and_slide()

	if Input.is_action_just_pressed("action_primary"):
		interaction_area.interact()

	if Input.is_action_just_pressed("action_secondary"):
		interaction_area.drop_item()
