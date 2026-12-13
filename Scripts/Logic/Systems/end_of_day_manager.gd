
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
@export var day_transition: DayTransition
@export var narrative_textbox: CanvasLayer

var last_completed_day: int = -1
var total_cats_starved: int = 0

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

	call_deferred("_show_initial_day")


func _show_initial_day() -> void:
	if day_transition == null:
		return

	if day_manager.current_day != 1:
		return

	if not day_manager.timer_running:
		return

	day_manager.pause_timer()

	day_transition.begin_from_black()

	await day_transition.show_date(
		day_manager.current_day
	)

	await day_transition.reveal()

	if not death_manager.is_dead:
		day_manager.resume_timer()


func _get_game_state() -> int:
	return int(
		day_manager.get_world_stats().get_value_of(
			Stats.GAME_STATE
		)
	)


func _set_game_state(state: Stats.GameState) -> void:
	day_manager.get_world_stats().set_value_of(
		Stats.GAME_STATE,
		state
	)


func _on_player_slept(day: int) -> void:
	request_end_of_day(day)


func _on_timer_expired() -> void:
	request_end_of_day(
		day_manager.current_day,
		true
	)


func request_end_of_day(
	day: int,
	collapsed: bool = false
) -> void:
	if evaluation_running or death_manager.is_dead or game_completed:
		return

	if last_completed_day == day:
		return

	if day_transition != null:
		if day_transition.transition_running:
			return

	evaluation_running = true

	day_manager.pause_timer()

	call_deferred(
		"_evaluate_day",
		day,
		collapsed
	)


func _evaluate_day(
	day: int,
	_collapsed: bool = false
) -> void:
	var player := warmth_manager.get_parent()

	while player.get("activity_active") == true:
		if death_manager.is_dead:
			evaluation_running = false
			return

		await get_tree().process_frame

	if death_manager.is_dead or day_manager.current_day != day:
		evaluation_running = false
		return

	if day_transition != null:
		await day_transition.fade_to_black()

	if death_manager.is_dead:
		evaluation_running = false

		if day_transition != null:
			day_transition.finish_in_black()

		return

	last_completed_day = day

	responsibility_manager.evaluate_responsibilities()
	hunger_manager.evaluate_daily_hunger()

	var cats_starved := evaluate_cat_hunger()

	warmth_manager.apply_sleeping_penalty()

	day_completed.emit(day)

	if death_manager.is_dead:
		evaluation_running = false

		if day_transition != null:
			day_transition.finish_in_black()

		return

	if cats_starved > 0:
		await show_cat_starvation_narrative(cats_starved)

	var next_day := day + 1

	if day_transition != null and next_day != 10:
		await day_transition.show_date(next_day)

	if day >= day_manager.get_calendar().get_final_day():
		evaluation_running = false

		if day_transition != null:
			day_transition.finish_in_black()

		day_manager.advance_day()
		return

	return_player_to_bed()

	evaluation_running = false

	if day_transition == null:
		day_manager.advance_day()
		return

	day_transition.release_game()

	day_manager.advance_day()

	var should_resume := day_manager.timer_running

	day_manager.pause_timer()

	day_transition.freeze_game()

	var camera := get_viewport().get_camera_2d()

	if camera != null:
		camera.reset_smoothing()
		camera.force_update_scroll()

	await day_transition.reveal()

	if should_resume and not death_manager.is_dead:
		day_manager.resume_timer()


func evaluate_cat_hunger() -> int:
	var cats_starved := 0

	for cat in responsibility_manager.cats:
		var was_alive: bool = cat.is_alive

		cat.evaluate_daily_hunger()

		if was_alive and not cat.is_alive:
			cats_starved += 1

	return cats_starved


func show_cat_starvation_narrative(cats_starved: int) -> void:
	var prose_id := "Cat_starved_1"

	if cats_starved >= 2:
		prose_id = "Cat_starved_both_1"
	elif total_cats_starved > 0:
		prose_id = "Cat_starved_2"

	total_cats_starved += cats_starved

	if not is_instance_valid(narrative_textbox):
		push_warning("EndOfDayManager: Textbox not assigned.")
		return

	if narrative_textbox.call("show_line", prose_id):
		await narrative_textbox.sequence_completed


func _on_final_day_completed() -> void:
	if game_completed or death_manager.is_dead:
		return

	game_completed = true

	day_manager.pause_timer()

	SceneManager.go("win_screen")


func return_player_to_bed() -> void:
	if wake_up_position == null:
		push_warning(
			"EndOfDayManager: Wake-up position not assigned."
		)
		return

	var player := warmth_manager.get_parent() as CharacterBody2D

	if player == null:
		return

	player.velocity = Vector2.ZERO
	player.global_position = wake_up_position.global_position

	warmth_manager.set_location(
		WarmthManager.Location.COTTAGE
	)
