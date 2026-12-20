extends TileMapLayer

@export var style_statistic: StatisticEnum


func _ready() -> void:
	if style_statistic == null:
		return

	style_statistic.statistic_changed.connect(
		_on_style_statistic_changed
	)

	change_map_style(style_statistic.statistic_value)


func _on_style_statistic_changed(
	_old_value: int,
	new_value: int
) -> void:
	change_map_style(new_value)


func change_map_style(style_index: int) -> void:
	style_index = clampi(style_index, 0, 2)

	for cell in get_used_cells():
		var atlas := get_cell_atlas_coords(cell)
		var previous_row := atlas.y

		if atlas.x == 0:
			# Statues
			atlas.y = style_index * 2

		elif atlas.y < 3:
			# Rocks and fences
			atlas.y = style_index

		else:
			# Barrels and pots
			atlas.y = 3 + style_index

		if atlas.y != previous_row:
			set_cell(
				cell,
				get_cell_source_id(cell),
				atlas,
				get_cell_alternative_tile(cell)
			)
