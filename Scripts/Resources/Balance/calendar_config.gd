extends Resource
class_name CalendarConfig

@export var days: Array[DayConfig] = []
@export_range(0.0, 1.0, 0.01) var daytime_ratio: float = 0.5


func get_final_day() -> int:
	return days.size()


func get_day(day: int) -> DayConfig:
	if day < 1 or day > days.size():
		return null

	return days[day - 1]


func get_duration(day: int) -> float:
	var config := get_day(day)

	if config == null:
		return 0.0

	return config.duration


func is_heating_required(day: int) -> bool:
	var config := get_day(day)
	return config != null and config.heating_required
