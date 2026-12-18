
extends Node
class_name DayManager

signal day_started(day: int)
signal time_changed(remaining: float)
signal timer_expired
signal final_day_completed
signal night_started
signal daylight_started

@export var starting_day: int = 0
@export var world_stats: StatisticList

var opening_night_duration: float = 0.0
var opening_night_finished: bool = true

var introduction_config: DayConfig = DayConfig.new()
var epilogue_config: DayConfig = DayConfig.new()

var is_epilogue: bool:
	get:
		return current_day == get_calendar().get_final_day() + 1

var is_introduction: bool:
	get:
		return current_day == 0

## The statistic list remains the single source of truth for game state.
var game_state: int:
	get:
		return int(get_world_stats().get_value_of(Stats.GAME_STATE))
	set(value):
		get_world_stats().set_value_of(Stats.GAME_STATE, value)

var is_regular_day: bool:
	get:
		return not is_introduction and not is_epilogue

var current_day: int:
	get:
		return int(get_world_stats().get_value_of(Stats.DAY))
	set(value):
		get_world_stats().set_value_of(Stats.DAY, value)

var total_duration: float:
	get:
		return get_world_stats().get_value_of(Stats.DAY_DURATION)
	set(value):
		get_world_stats().set_value_of(Stats.DAY_DURATION, value)

var remaining_time: float:
	get:
		return get_world_stats().get_value_of(Stats.REMAINING_TIME)
	set(value):
		get_world_stats().set_value_of(Stats.REMAINING_TIME, value)

var timer_running: bool:
	get:
		return get_world_stats().get_value_of(Stats.TIMER_RUNNING) == true
	set(value):
		get_world_stats().set_value_of(Stats.TIMER_RUNNING, value)

var is_night: bool:
	get:
		return get_world_stats().get_value_of(Stats.DAY_PHASE) == Stats.DayPhase.NIGHT
	set(value):
		get_world_stats().set_value_of(
			Stats.DAY_PHASE,
			Stats.DayPhase.NIGHT if value else Stats.DayPhase.DAY
		)


func _ready() -> void:
	introduction_config.duration = 0.0
	introduction_config.snow_amount = 0
	introduction_config.minimum_sanity = 50.0

	start_day(starting_day)


func _process(delta: float) -> void:
	if not timer_running:
		return

	deduct_time(delta)


func get_world_stats() -> StatisticList:
	if world_stats == null:
		world_stats = get_node_or_null("../../StatisticList") as StatisticList

	return world_stats


func get_calendar() -> CalendarConfig:
	return GameBalance.get_active().calendar


func get_day_config() -> DayConfig:
	if is_introduction:
		return introduction_config

	if is_epilogue:
		return epilogue_config

	return get_calendar().get_day(current_day)


func start_day(day: int) -> void:
	if day < 0:
		return

	if day == 0:
		start_introduction()
		return

	var calendar := get_calendar()

	if day > calendar.get_final_day():
		timer_running = false
		final_day_completed.emit()
		return

	var config := calendar.get_day(day)

	_begin_day(day, config, true)


func start_introduction() -> void:
	_begin_day(0, introduction_config, false)


func _begin_day(day: int, config: DayConfig, timed: bool, clear_roof := false) -> void:
	current_day = day
	opening_night_duration = config.opening_night_duration if timed else 0.0
	opening_night_finished = opening_night_duration <= 0.0
	total_duration = config.duration + opening_night_duration if timed else 0.0
	remaining_time = total_duration
	is_night = not opening_night_finished
	timer_running = timed

	_apply_day_config(config)
	if clear_roof:
		get_world_stats().set_value_of("roof", 0)

	day_started.emit(current_day)
	time_changed.emit(remaining_time)


func _apply_day_config(config: DayConfig) -> void:
	if config == null:
		return

	if config.snow_amount >= 0:
		get_world_stats().set_value_of(
			Stats.SNOW_AMOUNT,
			config.snow_amount
		)

		var roof_style := config.snow_amount + 1 if config.snowfall or config.snow_amount > 0 else 0
		get_world_stats().set_value_of("roof", roof_style)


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
	if not is_regular_day:
		return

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


func get_normal_duration(minimum: float = -INF) -> float:
	return maxf(total_duration - opening_night_duration, minimum)


func get_daylight_duration(minimum: float = -INF) -> float:
	return get_normal_duration(minimum) * get_calendar().daytime_ratio


func update_day_phase() -> void:
	if not is_regular_day:
		return

	var elapsed := get_elapsed_time()

	if not opening_night_finished:
		if elapsed < opening_night_duration:
			return

		opening_night_finished = true
		is_night = false

		daylight_started.emit()

	if is_night:
		return

	var nighttime_start := opening_night_duration + get_daylight_duration()

	if elapsed >= nighttime_start:
		is_night = true

		night_started.emit()


func start_epilogue() -> void:
	epilogue_config.duration = 0.0
	epilogue_config.opening_night_duration = 0.0
	epilogue_config.snow_amount = 0
	epilogue_config.minimum_sanity = 0.0
	epilogue_config.snowfall = false
	epilogue_config.heating_required = false
	epilogue_config.horror_active = false
	epilogue_config.lake_frozen = false
	epilogue_config.isolated = false

	_begin_day(get_calendar().get_final_day() + 1, epilogue_config, false, true)
