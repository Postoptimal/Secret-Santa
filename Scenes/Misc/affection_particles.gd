extends CPUParticles2D
class_name AffectionParticles

@export_group("Spontaneous Affection")
@export var proximity_target: Node2D
@export var day_manager: DayManager
@export var first_affection_day := 1
@export var last_affection_day := 4
@export var greeting_distance := 32.0
@export_range(0.0, 1.0, 0.05) var greeting_chance := 0.35
@export var greeting_cooldown := 20.0

var cooldown_remaining := 0.0
var was_in_range := false


func _ready() -> void:
	set_process(proximity_target != null and day_manager != null)


func _process(delta: float) -> void:
	cooldown_remaining = maxf(0.0, cooldown_remaining - delta)

	if not can_greet():
		was_in_range = false
		return

	var in_range := (
		global_position.distance_to(proximity_target.global_position)
		<= greeting_distance
	)

	if in_range and not was_in_range and cooldown_remaining <= 0.0:
		cooldown_remaining = greeting_cooldown

		if randf() < greeting_chance:
			play_burst()

	was_in_range = in_range


func can_greet() -> bool:
	return (
		is_instance_valid(proximity_target)
		and is_instance_valid(day_manager)
		and is_visible_in_tree()
		and not get_tree().paused
		and day_manager.game_state == Stats.GameState.PLAYING
		and day_manager.timer_running
		and day_manager.current_day >= first_affection_day
		and day_manager.current_day <= last_affection_day
	)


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
