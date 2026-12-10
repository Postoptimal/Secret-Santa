extends TileMapLayer

@export var switch_distance: int

var current_style_index: int = 0


func change_map_style(style_index: int) -> void:
	if style_index == current_style_index:
		return

	var style_difference := style_index - current_style_index
	var offset := Vector2i(0, switch_distance) * style_difference

	for cell_coords in get_used_cells():
		set_cell(
			cell_coords,
			get_cell_source_id(cell_coords),
			get_cell_atlas_coords(cell_coords) + offset,
			get_cell_alternative_tile(cell_coords)
		)

	current_style_index = style_index
