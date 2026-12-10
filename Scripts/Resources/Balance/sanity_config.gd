extends Resource
class_name SanityConfig

@export var starting_sanity: float = 100.0
@export var maximum_sanity: float = 100.0


@export_group("Level thresholds")
@export var medium_threshold: float = 75.0
@export var low_threshold: float = 50.0
@export var critical_threshold: float = 25.0

@export_group("Horror event ranges")
@export var medium_event_range: Vector2i = Vector2i(0, 1)
@export var low_event_range: Vector2i = Vector2i(1, 2)
@export var critical_event_range: Vector2i = Vector2i(1, 3)
