extends Node
class_name EndOfDayManager

signal day_completed(day: int)

@export var day_manager: DayManager
@export var responsibility_manager: ResponsibilityManager
@export var hunger_manager: HungerManager
@export var warmth_manager: WarmthManager
@export var death_manager: DeathManager
@export var bed: Bed
@export var wake_up_position: Marker2D

var last_completed_day: int = -1

var evaluation_running: bool:
	get:
		return _get_game_state() == Stats.GameState.EVALUATING_DAY
	set(value):
		if value:
			_set_game_state(Stats.GameState.EVALUATING_DAY)
		elif _get_game_state() == Stats.GameState.EVALUATING_DAY:
			_set_game_state(Stats.GameState.PLAYING)

var game_completed: bool:
	get:
		return _get_game_state() == Stats.GameState.WON
	set(value):
		if value:
			_set_game_state(Stats.GameState.WON)

func _ready() -> void:
	bed.player_slept.connect(_on_player_slept)
	day_manager.timer_expired.connect(_on_timer_expired)
	day_manager.final_day_completed.connect(_on_final_day_completed)


func _get_game_state() -> int:
	return int(day_manager.get_world_stats().get_value_of(Stats.GAME_STATE))


func _set_game_state(state: Stats.GameState) -> void:
	day_manager.get_world_stats().set_value_of(Stats.GAME_STATE, state)


func _on_player_slept(day: int) -> void:
	request_end_of_day(day)


func _on_timer_expired() -> void:
	print("Sophia collapsed from exhaustion.")

	request_end_of_day(day_manager.current_day, true)



func request_end_of_day(day: int, collapsed: bool = false) -> void:
	if evaluation_running or death_manager.is_dead or game_completed:
		return

	if last_completed_day == day:
		return

	evaluation_running = true

	day_manager.pause_timer()

	call_deferred("_evaluate_day", day, collapsed)


func _evaluate_day(day: int, collapsed: bool = false) -> void:
	var player := warmth_manager.get_parent()

	# Allow ongoing activities to finish before evaluation.
	while player.get("activity_active") == true:
		if death_manager.is_dead:
			evaluation_running = false
			return

		await get_tree().process_frame

	if death_manager.is_dead or day_manager.current_day != day:
		evaluation_running = false
		return

	last_completed_day = day

	print("===== END OF DAY ", day, " =====")

	responsibility_manager.print_daily_checklist()
	responsibility_manager.evaluate_responsibilities()

	hunger_manager.evaluate_daily_hunger()

	for cat in responsibility_manager.cats:
		cat.evaluate_daily_hunger()

	warmth_manager.apply_sleeping_penalty()

	day_completed.emit(day)

	evaluation_running = false

	if death_manager.is_dead:
		return

	if collapsed:
		return_player_to_bed()

	day_manager.advance_day()


func _on_final_day_completed() -> void:
	if game_completed or death_manager.is_dead:
		return

	game_completed = true
	day_manager.pause_timer()

	print("Sophia survived the Rauhnächte!")

	SceneManager.go("win_screen")


func return_player_to_bed() -> void:
	if wake_up_position == null:
		push_warning("EndOfDayManager: Wake-up position not assigned.")
		return

	var player := warmth_manager.get_parent() as CharacterBody2D

	if player == null:
		return

	player.velocity = Vector2.ZERO
	player.global_position = wake_up_position.global_position

	warmth_manager.set_location(
		WarmthManager.Location.COTTAGE
	)

	print("Sophia woke up beside her bed.")
