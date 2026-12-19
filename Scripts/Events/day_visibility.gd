extends Node2D

@export var day_manager: DayManager
@export var first_day := 6
@export var last_day := 12


func _ready() -> void:
	day_manager.day_started.connect(update_visibility)
	update_visibility(day_manager.current_day)


func update_visibility(day: int) -> void:
	visible = day >= first_day and day <= last_day
