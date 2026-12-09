extends TileMapLayer

@export_enum("normal", "bit_of_snow",  "full_snow") var cell_style: int = 0

func _ready() -> void:
	change_map_style()

func change_map_style(style_index: int = cell_style):
	for cell_coords in get_used_cells():
		set_cell(cell_coords, get_cell_source_id(cell_coords), get_cell_atlas_coords(cell_coords) + Vector2i(0, 3) * cell_style)
