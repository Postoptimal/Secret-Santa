extends State

var stuck_timer: float = 0.0
var last_position: Vector2

func enter() -> void:
	stuck_timer = 0.0
	last_position = context.global_position
	context.play_animation(&"walk")

func exit() -> void:
	context.velocity = Vector2.ZERO

func physics_update(delta: float) -> void:
	var agent: NavigationAgent2D = context.navigation_agent_2d

	if agent.is_navigation_finished():
		context.finish_walking()
		return

	var direction: Vector2 = context.global_position.direction_to(agent.get_next_path_position())

	context.velocity = direction * context.walk_speed
	context.face(direction.x)
	context.move_and_slide()

	if context.global_position.distance_to(last_position) < context.walk_speed * delta * 0.25:
		stuck_timer += delta
	else:
		stuck_timer = 0.0

	last_position = context.global_position

	if stuck_timer >= context.stuck_time:
		stuck_timer = 0.0
		var current_target := agent.target_position
		agent.target_position = context.global_position
		agent.target_position = current_target
