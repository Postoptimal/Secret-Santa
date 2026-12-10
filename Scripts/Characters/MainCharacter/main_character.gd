extends CharacterBody2D

@onready var statistic_list: StatisticList = $StatisticList
@onready var animated_sprite_2d: AnimatedSprite2D = $NodesToFlip/AnimatedSprite2D
@onready var nodes_to_flip: Node2D = $NodesToFlip
@onready var interaction_area: InteractionArea = $NodesToFlip/InteractionArea

@export var animation_engine: StateEngine

var activity_active: bool = false
var activity_animation: StringName = &"idle"

func _physics_process(_delta: float) -> void:
	if activity_active:
		velocity = Vector2.ZERO
		return
		
	statistic_list.set_value_of("inputdirection", Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized())
	
	if statistic_list.get_value_of("canmove") == true:
		velocity = statistic_list.get_value_of("inputdirection") * statistic_list.get_value_of("walkspeed")
	else:
		velocity = Vector2.ZERO
	
	if velocity.x > 0:
		nodes_to_flip.scale.x = 1.0
	elif velocity.x < 0:
		nodes_to_flip.scale.x = -1.0
	
	move_and_slide()

	if Input.is_action_just_pressed("action_primary"):
		interaction_area.interact()

	if Input.is_action_just_pressed("action_secondary"):
		interaction_area.drop_item()

func start_activity(animation_name: StringName) -> bool:
	if activity_active or animation_engine == null:
		return false

	if not statistic_list.get_value_of("canmove"):
		return false

	activity_active = true
	activity_animation = animation_name
	velocity = Vector2.ZERO

	animation_engine.transition_to_new_state(&"activity")
	return true


func finish_activity() -> void:
	if not activity_active:
		return

	activity_active = false
	animation_engine.transition_to_new_state(&"idle")
