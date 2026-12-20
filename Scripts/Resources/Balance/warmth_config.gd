extends Resource
class_name WarmthConfig

@export var starting_warmth: float = 100.0
@export var maximum_warmth: float = 100.0

@export_group("Rates per second")
@export var outdoor_day_rate: float = 0.0
@export var outdoor_night_rate: float = -5.0
@export var indoor_unheated_early_rate: float = 0.0
@export var indoor_unheated_late_rate: float = -1.0
@export var indoor_heated_rate: float = 5.0
@export var early_daytime_warmth_gain: float = 1.0
@export var early_daytime_warmth_last_day: int = 5

@export_group("Food")
@export var cooking_warmth_gain := 10.0
@export var cooked_food_warmth_gain := 5.0

@export_group("Sleeping")
@export var sleeping_unheated_penalty: float = -20.0
