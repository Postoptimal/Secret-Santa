extends Node
class_name HungerManager

signal hunger_changed(old_value: float, new_value: float)
signal player_starved
signal player_ate

@export var day_manager: DayManager

@onready var hunger: StatisticNumber = $"../StatisticList/Hunger"

var last_eaten_day: int = -1
var last_evaluated_day: int = -1


func _ready() -> void:
	hunger.statistic_changed.connect(_on_hunger_changed)
	hunger.statistic_value = 0.0


func get_hunger() -> int:
	return int(hunger.statistic_value)


func get_hunger_ratio() -> float:
	return hunger.statistic_value / hunger.maximum_statistic_value


func has_eaten_today() -> bool:
	if day_manager == null:
		return false

	return last_eaten_day == day_manager.current_day


func register_meal() -> void:
	if day_manager == null:
		return

	last_eaten_day = day_manager.current_day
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
	return get_hunger() >= GameData.PLAYER_STARVATION_DAYS


func _on_hunger_changed(old_value: float, new_value: float) -> void:
	hunger_changed.emit(old_value, new_value)

	if new_value >= GameData.PLAYER_STARVATION_DAYS:
		if old_value < GameData.PLAYER_STARVATION_DAYS:
			player_starved.emit()
			print("Sophia has starved!")


# Temporary debug controls
func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	match event.keycode:
		KEY_U:
			print(
				"Hunger: ", get_hunger(),
				" | Eaten today: ", has_eaten_today(),
				" | Starving: ", is_starving()
			)

		KEY_I:
			register_meal()
			print("Sophia has eaten.")

		KEY_O:
			evaluate_daily_hunger()
			print("Hunger after evaluation: ", get_hunger())
