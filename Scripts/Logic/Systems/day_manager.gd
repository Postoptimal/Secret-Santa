extends Node
class_name DayManager

signal day_started(day: int)
signal time_changed(remaining: float)
signal timer_expired
signal final_day_completed
signal night_started

@export var starting_day: int = 1

var current_day: int = 0
var total_duration: float = 0.0
var remaining_time: float = 0.0
var timer_running: bool = false
var is_night: bool = false

func _ready() -> void:
	start_day(starting_day)


func _process(delta: float) -> void:
	if not timer_running:
		return

	deduct_time(delta)


func start_day(day: int) -> void:
	if day < 1:
		return

	if day > GameData.FINAL_PLAYABLE_DAY:
		timer_running = false
		final_day_completed.emit()
		return

	current_day = day
	total_duration = GameData.get_day_duration(day)
	remaining_time = total_duration
	is_night = false
	timer_running = true

	day_started.emit(current_day)
	time_changed.emit(remaining_time)


func deduct_time(amount: float) -> void:
	if not timer_running or amount <= 0.0:
		return

	remaining_time = maxf(remaining_time - amount, 0.0)

	update_day_phase()

	time_changed.emit(remaining_time)

	if remaining_time <= 0.0:
		timer_running = false
		timer_expired.emit()


func pause_timer() -> void:
	timer_running = false


func resume_timer() -> void:
	if remaining_time > 0.0:
		timer_running = true


func advance_day() -> void:
	start_day(current_day + 1)


func get_remaining_ratio() -> float:
	if total_duration <= 0.0:
		return 0.0

	return remaining_time / total_duration


func get_elapsed_time() -> float:
	return total_duration - remaining_time
	
	
func update_day_phase() -> void:
	if is_night:
		return

	var daytime_duration := total_duration * GameData.DAYTIME_RATIO

	if get_elapsed_time() >= daytime_duration:
		is_night = true
		night_started.emit()
		print("Nighttime has begun on day ", current_day)
		
# Temporary debug controls
func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	match event.keycode:
		KEY_F5:
			print(
				"Day: ", current_day,
				" | Remaining: ", remaining_time,
				" | Nighttime: ", is_night,
				" | Timer running: ", timer_running
			)

		KEY_F6:
			deduct_time(27.0)
			print("Remaining: ", remaining_time)

		KEY_F7:
			advance_day()
			print(
				"Started day: ", current_day,
				" | Duration: ", total_duration
			)

		KEY_F9:
			deduct_time(remaining_time)
			print("Timer expired.")

		KEY_F10:
			pause_timer()
			print("Timer paused.")

		KEY_F11:
			resume_timer()
			print("Timer running: ", timer_running)
