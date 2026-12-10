extends Node
class_name SanityManager

signal sanity_changed(old_value: float, new_value: float)
signal sanity_depleted

enum SanityLevel {
	HIGH,
	MEDIUM,
	LOW,
	CRITICAL,
	DEPLETED
}

@onready var player_stats: StatisticList = $"../StatisticList"
@onready var sanity: StatisticNumber = $"../StatisticList/Sanity"

@export var day_manager: DayManager

func _ready() -> void:
	var config := get_config()

	sanity.maximum_statistic_value = config.maximum_sanity
	sanity.statistic_changed.connect(_on_sanity_changed)
	sanity.statistic_value = config.starting_sanity

	if day_manager != null:
		day_manager.day_started.connect(_on_day_started)
		_on_day_started(day_manager.current_day)

	_update_sanity_level()
	
	
func get_config() -> SanityConfig:
	return GameBalance.get_active().sanity


func get_sanity() -> float:
	return sanity.statistic_value


func set_sanity(value: float) -> void:
	sanity.statistic_value = value


func change_sanity(amount: float) -> void:
	sanity.statistic_value += amount


func get_sanity_ratio() -> float:
	return get_sanity() / sanity.maximum_statistic_value


func get_sanity_level() -> SanityLevel:
	var value := get_sanity()
	var config := get_config()

	if value <= 0.0:
		return SanityLevel.DEPLETED

	if value <= config.critical_threshold:
		return SanityLevel.CRITICAL

	if value <= config.low_threshold:
		return SanityLevel.LOW

	if value <= config.medium_threshold:
		return SanityLevel.MEDIUM

	return SanityLevel.HIGH


func get_event_range() -> Vector2i:
	var config := get_config()

	match get_sanity_level():
		SanityLevel.MEDIUM:
			return config.medium_event_range
		SanityLevel.LOW:
			return config.low_event_range
		SanityLevel.CRITICAL, SanityLevel.DEPLETED:
			return config.critical_event_range

	return Vector2i.ZERO


func _update_sanity_level() -> void:
	player_stats.set_value_of(Stats.SANITY_LEVEL, get_sanity_level())


func _on_sanity_changed(old_value: float, new_value: float) -> void:
	_update_sanity_level()

	sanity_changed.emit(old_value, new_value)

	if new_value <= 0.0 and old_value > 0.0:
		sanity_depleted.emit()
		print("Sanity depleted!")

  
func _on_day_started(_day: int) -> void:
	var config := day_manager.get_day_config()

	if config == null:
		return

	sanity.minimum_statistic_value = config.minimum_sanity
