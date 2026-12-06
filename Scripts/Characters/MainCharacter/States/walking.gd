extends State

func enter() -> void:
	context.animated_sprite_2d.play("walking")

func physics_update(_delta: float) -> void:
	if context.velocity == Vector2.ZERO:
		transitioned.emit("idle")
