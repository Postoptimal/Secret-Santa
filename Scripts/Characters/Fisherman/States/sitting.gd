extends State

func enter() -> void:
	context.velocity = Vector2.ZERO
	context.collision_shape_2d.set_deferred("disabled", true)
	context.play_animation(&"sit")

func exit() -> void:
	context.global_position = NavigationServer2D.map_get_closest_point(context.navigation_agent_2d.get_navigation_map(), context.global_position)
	context.collision_shape_2d.set_deferred("disabled", false)
