extends Node
class_name HungerManager

signal hunger_changed(old_value: float, new_value: float)
signal player_starved
signal player_ate

@export var day_manager: DayManager

@onready var player_stats: StatisticList = $"../StatisticList"
@onready var hunger: StatisticNumber = $"../StatisticList/Hunger"

var last_evaluated_day: int = -1


func _ready() -> void:
	hunger.maximum_statistic_value = get_config().player_starvation_days

	hunger.statistic_changed.connect(_on_hunger_changed)
	hunger.statistic_value = 0.0

	player_stats.set_value_of(Stats.ATE_TODAY, false)

	if day_manager != null:
		day_manager.day_started.connect(_on_day_started)

func get_config() -> HungerConfig:
	return GameBalance.get_active().hunger


func get_hunger() -> int:
	return int(hunger.statistic_value)


func get_hunger_ratio() -> float:
	return hunger.statistic_value / hunger.maximum_statistic_value


func has_eaten_today() -> bool:
	return player_stats.get_value_of(Stats.ATE_TODAY) == true


func register_meal() -> void:
	if day_manager == null:
		return

	player_stats.set_value_of(Stats.ATE_TODAY, true)
	hunger.statistic_value = 0.0

	player_ate.emit()


func evaluate_daily_hunger() -> void:
	if day_manager == null:
		return

	if last_evaluated_day == day_manager.current_day:
		return

	last_evaluated_day = day_manager.current_day

	if has_eaten_today():
		hunger.statistic_value = 0.0
	else:
		hunger.statistic_value += 1.0


func is_starving() -> bool:
	return get_hunger() >= get_config().player_starvation_days


func _on_day_started(_day: int) -> void:
	player_stats.set_value_of(Stats.ATE_TODAY, false)


func _on_hunger_changed(old_value: float, new_value: float) -> void:
	hunger_changed.emit(old_value, new_value)

	var starvation_days := get_config().player_starvation_days

	if new_value >= starvation_days and old_value < starvation_days:
		player_starved.emit()
		print("Sophia has starved!")
