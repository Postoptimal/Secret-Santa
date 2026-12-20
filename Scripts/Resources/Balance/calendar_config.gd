extends Resource
class_name CalendarConfig

const ROUGH_DAY_REDUCTION := 30.0
const ROUGH_WINTER_ADVANCE := 1

@export var days: Array[DayConfig] = []
@export_range(0.0, 1.0, 0.01) var daytime_ratio: float = 0.5

var winter_day_offset := 0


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

# Only seasonal systems use this shifted day; story systems use the real day.
func get_winter_day(day: int) -> int:
	if day >= 1 and day <= get_final_day():
		return day + winter_day_offset
	return day


func create_rough_variant() -> CalendarConfig:
	var rough := duplicate(false) as CalendarConfig
	var rough_days: Array[DayConfig] = []

	for i in range(days.size()):
		# Preserve story flags, Branko's schedule and opening-night duration.
		var config := days[i].duplicate(false) as DayConfig
		var winter := days[mini(i + ROUGH_WINTER_ADVANCE, days.size() - 1)]

		config.duration = maxf(1.0, config.duration - ROUGH_DAY_REDUCTION)
		config.snow_amount = winter.snow_amount
		config.snowfall = winter.snowfall
		config.heating_required = winter.heating_required
		config.lake_frozen = winter.lake_frozen
		config.isolated = winter.isolated

		rough_days.append(config)

	rough.days = rough_days
	rough.winter_day_offset = ROUGH_WINTER_ADVANCE
	return rough
