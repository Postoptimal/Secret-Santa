extends State

func enter() -> void:
	context.velocity = Vector2.ZERO
	context.play_animation(&"idle")
