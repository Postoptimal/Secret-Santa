
extends State

var visuals: LocomotionVisuals


func enter() -> void:
	visuals = context.get_node("LocomotionVisuals")
	visuals.enter_locomotion(true)


func exit() -> void:
	visuals.exit_locomotion()


func update(_delta: float) -> void:
	visuals.update_locomotion()


func physics_update(_delta: float) -> void:
	if context.velocity == Vector2.ZERO:
		transitioned.emit("idle")
