extends State

func enter() -> void:
	context.velocity = Vector2.ZERO
	context.hide()
	context.collision_shape_2d.set_deferred("disabled", true)
	context.talk_area.enabled = false

func exit() -> void:
	context.show()
	context.collision_shape_2d.set_deferred("disabled", false)
	context.talk_area.enabled = context.talking_enabled
