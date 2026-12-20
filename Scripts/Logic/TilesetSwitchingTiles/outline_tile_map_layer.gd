@tool
extends TileMapLayer
class_name OutlineTileMapLayer

var outline_materials: Dictionary = {}
var outline_touched_cells: Dictionary = {}


func set_cell_outlines(materials: Dictionary) -> void:
	outline_materials = materials

	for cell in materials:
		outline_touched_cells[cell] = true

	notify_runtime_tile_data_update()


func clear_cell_outlines() -> void:
	if outline_materials.is_empty():
		return

	outline_materials = {}
	notify_runtime_tile_data_update()


func _use_tile_data_runtime_update(coords: Vector2i) -> bool:
	return outline_touched_cells.has(coords)


func _tile_data_runtime_update(coords: Vector2i, tile_data: TileData) -> void:
	tile_data.material = outline_materials.get(coords, null)
