extends CPUParticles2D
class_name AffectionParticles


func play_burst() -> void:
	await get_tree().create_timer(
		2.0 / Engine.physics_ticks_per_second,
		false,
		true
	).timeout

	if not is_visible_in_tree():
		return

	restart()
	emitting = true
