extends TileMapLayer

@export var switch_distance: int

func change_map_style(style_index: int):
	for cell_coords in get_used_cells():
		set_cell(cell_coords, get_cell_source_id(cell_coords), get_cell_atlas_coords(cell_coords) + Vector2i(0, switch_distance) * style_index)
