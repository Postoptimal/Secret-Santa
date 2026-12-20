extends Node
class_name WarmthManager

signal warmth_changed(old_value: float, new_value: float)
signal warmth_depleted

enum Location {
	OUTDOORS,
	COTTAGE,
	SHED
}

@export var day_manager: DayManager
@export var starting_location: Location = Location.COTTAGE

@onready var player_stats: StatisticList = $"../StatisticList"
@onready var warmth: StatisticNumber = $"../StatisticList/Warmth"

var current_location: Location:
	get:
		return int(player_stats.get_value_of(Stats.LOCATION)) as Location
	set(value):
		player_stats.set_value_of(Stats.LOCATION, value)

var hearth_lit: bool:
	get:
		var world_stats := _get_world_stats()

		if world_stats == null:
			return false

		return world_stats.get_value_of(Stats.HEARTH_LIT) == true
	set(value):
		var world_stats := _get_world_stats()

		if world_stats != null:
			world_stats.set_value_of(Stats.HEARTH_LIT, value)


func _ready() -> void:
	var config := get_config()

	warmth.maximum_statistic_value = config.maximum_warmth
	warmth.statistic_changed.connect(_on_warmth_changed)
	warmth.statistic_value = config.starting_warmth

	current_location = starting_location


func _process(delta: float) -> void:
	if day_manager == null or not day_manager.timer_running:
		return

	var rate := get_warmth_rate()
	if rate != 0.0:
		change_warmth(rate * delta)


func get_config() -> WarmthConfig:
	return GameBalance.get_active().warmth


func _get_world_stats() -> StatisticList:
	if day_manager == null:
		return null

	return day_manager.get_world_stats()


func get_warmth() -> float:
	return warmth.statistic_value


func set_warmth(value: float) -> void:
	warmth.statistic_value = value


func change_warmth(amount: float) -> void:
	warmth.statistic_value += amount


func get_warmth_ratio() -> float:
	return get_warmth() / warmth.maximum_statistic_value


func set_location(location: Location) -> void:
	current_location = location


func set_hearth_lit(value: bool) -> void:
	hearth_lit = value


func is_heating_required() -> bool:
	if day_manager == null:
		return false

	return day_manager.get_calendar().is_heating_required(day_manager.current_day)


func get_warmth_rate() -> float:
	if day_manager == null:
		return 0.0

	var config := get_config()

	if current_location == Location.COTTAGE and hearth_lit:
		return config.indoor_heated_rate

	if (
		day_manager.current_day >= 1
		and day_manager.current_day <= config.early_daytime_warmth_last_day
		and not day_manager.is_night
	):
		return config.early_daytime_warmth_gain

	if current_location == Location.OUTDOORS:
		if day_manager.is_night:
			return config.outdoor_night_rate

		return config.outdoor_day_rate

	if is_heating_required():
		return config.indoor_unheated_late_rate

	return config.indoor_unheated_early_rate


func apply_sleeping_penalty(collapsed: bool = false) -> void:
	if hearth_lit:
		if not collapsed:
			set_warmth(get_config().maximum_warmth)

		return

	if is_heating_required():
		change_warmth(get_config().sleeping_unheated_penalty)


func _on_warmth_changed(old_value: float, new_value: float) -> void:
	warmth_changed.emit(old_value, new_value)

	if new_value <= 0.0 and old_value > 0.0:
		warmth_depleted.emit()
		print("Warmth depleted!")
