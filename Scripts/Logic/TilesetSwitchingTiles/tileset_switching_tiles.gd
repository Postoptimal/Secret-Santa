@tool
extends OutlineTileMapLayer

@export var switch_distance: int
@export var style_statistic: StatisticEnum

var current_style_index: int = 0


func _ready() -> void:
	if not Engine.is_editor_hint() or style_statistic == null:
		return

	if not style_statistic.statistic_changed.is_connected(_on_style_statistic_changed):
		style_statistic.statistic_changed.connect(_on_style_statistic_changed)

	change_map_style(style_statistic.statistic_value)


func _on_style_statistic_changed(_old_value: int, new_value: int) -> void:
	change_map_style(new_value)


func change_map_style(style_index: int) -> void:
	if switch_distance <= 0:
		return

	for cell_coords in get_used_cells():
		var atlas_coords := get_cell_atlas_coords(cell_coords)
		var base_row := posmod(atlas_coords.y, switch_distance)

		set_cell(
			cell_coords,
			get_cell_source_id(cell_coords),
			Vector2i(atlas_coords.x, base_row + switch_distance * style_index),
			get_cell_alternative_tile(cell_coords)
		)

	current_style_index = style_index
