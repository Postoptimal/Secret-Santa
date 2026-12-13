@tool
extends Node2D

@export var roof_statistic: StatisticEnum
@export var roof_snow: Sprite2D
@export var roof_side_snow: Sprite2D
@export var roof_snow_regions: Array[Rect2] = []
@export var roof_side_snow_regions: Array[Rect2] = []
@export var roof_side_snow_offsets: Array[Vector2] = []


func _ready() -> void:
	if roof_statistic == null:
		return

	if not roof_statistic.statistic_changed.is_connected(_on_roof_changed):
		roof_statistic.statistic_changed.connect(_on_roof_changed)

	apply_roof_style(roof_statistic.statistic_value)


func _on_roof_changed(_old_value: int, new_value: int) -> void:
	apply_roof_style(new_value)


func apply_roof_style(style_index: int) -> void:
	_apply_region(roof_snow, roof_snow_regions, style_index)
	_apply_region(roof_side_snow, roof_side_snow_regions, style_index)

	if roof_side_snow != null and style_index >= 0 and style_index < roof_side_snow_offsets.size():
		roof_side_snow.offset = roof_side_snow_offsets[style_index]


func _apply_region(sprite: Sprite2D, regions: Array[Rect2], style_index: int) -> void:
	if sprite == null:
		return

	var has_region := style_index >= 0 and style_index < regions.size() and regions[style_index].has_area()
	sprite.visible = has_region

	if has_region:
		sprite.region_enabled = true
		sprite.region_rect = regions[style_index]
