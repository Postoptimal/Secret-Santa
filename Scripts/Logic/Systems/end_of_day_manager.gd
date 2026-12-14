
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
@export var arrival_position: Marker2D
@export var arrival_end_position: Marker2D
@export_range(1.0, 200.0, 1.0) var arrival_walk_speed: float = 45.0
@export var introduction_manager: IntroductionManager
@export var day_transition: DayTransition
@export var narrative_textbox: CanvasLayer
@export var epilogue_manager: EpilogueManager
@export var head_event: Node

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
	if day_manager.is_introduction:
		await show_introduction()
		return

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


func show_introduction() -> void:
	day_manager.pause_timer()

	if day_transition != null:
		day_transition.begin_from_black()

	move_player_to_arrival_position()
	reset_camera()

	if day_transition != null:
		await day_transition.show_opening_titles()

	var player = warmth_manager.get_parent()
	var input_locked: bool = false

	if is_instance_valid(player):
		input_locked = player.start_activity(&"idle")

	if day_transition != null:
		await day_transition.reveal()

	if input_locked:
		await play_arrival_walk(player)
	elif is_instance_valid(player):
		push_warning("EndOfDayManager: Could not start arrival walk.")

	if is_instance_valid(introduction_manager):
		introduction_manager.spawn_suitcase()
	else:
		push_warning("EndOfDayManager: IntroductionManager not assigned.")

	if is_instance_valid(narrative_textbox):
		if narrative_textbox.call("show_line", "Opening_1"):
			await narrative_textbox.sequence_completed

	if input_locked and is_instance_valid(player):
		player.finish_activity()


func play_arrival_walk(player) -> void:
	if arrival_end_position == null:
		push_warning("EndOfDayManager: Arrival end position not assigned.")
		return

	var destination: Vector2 = arrival_end_position.global_position
	var displacement: Vector2 = destination - player.global_position
	var distance: float = displacement.length()

	if distance <= 0.1:
		return

	if displacement.x > 0.0:
		player.nodes_to_flip.scale.x = 1.0
	elif displacement.x < 0.0:
		player.nodes_to_flip.scale.x = -1.0

	player.animated_sprite_2d.play(&"walking")

	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(
		player,
		"global_position",
		destination,
		distance / maxf(arrival_walk_speed, 1.0)
	).set_trans(Tween.TRANS_LINEAR)

	await tween.finished

	player.velocity = Vector2.ZERO
	player.animated_sprite_2d.play(&"idle")


func move_player_to_arrival_position() -> void:
	if arrival_position == null:
		push_warning("EndOfDayManager: Arrival position not assigned.")
		return

	var player := warmth_manager.get_parent() as CharacterBody2D

	if player == null:
		return

	player.velocity = Vector2.ZERO
	player.global_position = arrival_position.global_position

	warmth_manager.set_location(
		WarmthManager.Location.OUTDOORS
	)


func reset_camera() -> void:
	var camera := get_viewport().get_camera_2d()

	if camera != null:
		camera.reset_smoothing()
		camera.force_update_scroll()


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
	if day_manager.is_epilogue or evaluation_running or death_manager.is_dead or game_completed:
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

	if day > 0:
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

		if not cats_starved.is_empty():
			await show_cat_starvation_narrative(cats_starved)

	if day >= day_manager.get_calendar().get_final_day():
		evaluation_running = false
		day_manager.advance_day()
		return

	var next_day := day + 1

	if day_transition != null and next_day != 10:
		await day_transition.show_date(next_day)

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

	reset_camera()

	if next_day == 10 and is_instance_valid(head_event):
		await head_event.play_cinematic()
	else:
		await day_transition.reveal()

	if should_resume and not death_manager.is_dead:
		day_manager.resume_timer()


func evaluate_cat_hunger() -> PackedStringArray:
	var starved_cat_names := PackedStringArray()

	for cat in responsibility_manager.cats:
		var was_alive: bool = cat.is_alive
		cat.evaluate_daily_hunger()

		if was_alive and not cat.is_alive:
			starved_cat_names.append(cat.cat_name)

	return starved_cat_names


func show_cat_starvation_narrative(
	starved_cat_names: PackedStringArray
) -> void:
	var cats_starved := starved_cat_names.size()
	var prose_id := "Cat_starved_1"

	if cats_starved == 0:
		return

	if cats_starved >= 2:
		prose_id = "Cat_starved_both_1"
	elif total_cats_starved > 0:
		prose_id = "Cat_starved_2"

	total_cats_starved += cats_starved

	if not is_instance_valid(narrative_textbox):
		return

	var names: String = " and ".join(starved_cat_names)
	names = names.replace("[", "[lb]")

	var prose: String = NovelScript.get_text(prose_id)
	prose = prose.replace("{cats}", names)

	if narrative_textbox.call("show_line", prose_id, prose):
		await narrative_textbox.sequence_completed


func _on_final_day_completed() -> void:
	if game_completed or death_manager.is_dead or day_manager.is_epilogue:
		return

	day_manager.pause_timer()
	return_player_to_bed()
	reset_camera()

	if not is_instance_valid(epilogue_manager):
		push_error("EndOfDayManager: EpilogueManager not assigned.")
		return

	await epilogue_manager.begin_epilogue()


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
