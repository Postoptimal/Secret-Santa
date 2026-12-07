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
@export var current_location: Location = Location.COTTAGE

@onready var warmth: StatisticNumber = $"../StatisticList/Warmth"

var hearth_lit: bool = false


func _ready() -> void:
	warmth.statistic_changed.connect(_on_warmth_changed)
	warmth.statistic_value = GameData.STARTING_WARMTH


func _process(delta: float) -> void:
	if day_manager == null:
		return

	if not day_manager.timer_running:
		return

	change_warmth(get_warmth_rate() * delta)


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


func get_warmth_rate() -> float:
	if day_manager == null:
		return 0.0

	if current_location == Location.OUTDOORS:
		if day_manager.is_night:
			return GameData.OUTDOOR_NIGHT_WARMTH_RATE

		return GameData.OUTDOOR_DAY_WARMTH_RATE

	if current_location == Location.COTTAGE and hearth_lit:
		return GameData.INDOOR_HEATED_RATE

	if day_manager.current_day >= GameData.HEATING_REQUIRED_DAY:
		return GameData.INDOOR_UNHEATED_LATE_RATE

	return GameData.INDOOR_UNHEATED_EARLY_RATE


func apply_sleeping_penalty() -> void:
	if day_manager == null:
		return

	if day_manager.current_day >= GameData.HEATING_REQUIRED_DAY:
		if not hearth_lit:
			change_warmth(GameData.SLEEPING_UNHEATED_PENALTY)


func _on_warmth_changed(old_value: float, new_value: float) -> void:
	warmth_changed.emit(old_value, new_value)

	if new_value <= 0.0 and old_value > 0.0:
		warmth_depleted.emit()
		print("Warmth depleted!")
