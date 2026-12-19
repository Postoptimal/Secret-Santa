extends Node2D

@export var day_manager: DayManager

@onready var trails: Array[TileMapLayer] = [
	$Day6,
	$Day7,
	$Day8
]


func _ready() -> void:
	day_manager.day_started.connect(_on_day_started)
	_on_day_started(day_manager.current_day)


func _on_day_started(day: int) -> void:
	for i in range(trails.size()):
		trails[i].visible = day == 6 + i
