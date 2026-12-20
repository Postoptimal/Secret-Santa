
extends Node2D
class_name OverworldResourceManager

@export_group("Resources")
@export var resource_source_scene: PackedScene

@export_group("Woodcutting")
@export var tree_layer: TileMapLayer
@export var wood_source_template: ResourceSource

@export_group("Fishing")
@export var fishing_spots: Array[ResourceSource] = []

const TREE_SOURCE_ID: int = 0
const SEASON_HEIGHT: int = 3
const TRUNK_ATLAS := Vector2i(1, 2)

const TREE_TILES: Dictionary = {
	Vector2i(0, -2): Vector2i(1, 0),
	Vector2i(-1, -1): Vector2i(0, 1),
	Vector2i(0, -1): Vector2i(1, 1),
	Vector2i(1, -1): Vector2i(2, 1),
	Vector2i(-1, 0): Vector2i(0, 2),
	Vector2i(0, 0): Vector2i(1, 2),
	Vector2i(1, 0): Vector2i(2, 2)
}

var chopped_trees: Dictionary = {}
var tree_sources: Dictionary = {}

var active_fishing_spot: ResourceSource
var fishing_day_manager: DayManager


func _ready() -> void:
	register_trees()
	register_fishing_spots()


func register_trees() -> void:
	if not is_instance_valid(tree_layer):
		push_error("OverworldResourceManager: Tree layer missing.")
		return

	if resource_source_scene == null:
		push_error("OverworldResourceManager: Resource source scene missing.")
		return

	if not is_instance_valid(wood_source_template):
		push_error("OverworldResourceManager: Wood source template missing.")
		return

	for cell in tree_layer.get_used_cells():
		if matches_tree_tile(cell, TRUNK_ATLAS):
			create_tree_source(cell)

	if tree_sources.is_empty():
		push_warning("OverworldResourceManager: No trees found.")
		return

	wood_source_template.enabled = false
	wood_source_template.hide()
	wood_source_template.remove_from_group(&"ResourceSource")

	print("Choppable trees created: ", tree_sources.size())


func matches_tree_tile(
	cell: Vector2i,
	expected_atlas: Vector2i
) -> bool:
	if tree_layer.get_cell_source_id(cell) != TREE_SOURCE_ID:
		return false

	var atlas := tree_layer.get_cell_atlas_coords(cell)

	atlas.y = posmod(atlas.y, SEASON_HEIGHT)

	return atlas == expected_atlas


func create_resource_source(
	template: ResourceSource
) -> ResourceSource:
	var source := resource_source_scene.instantiate() as ResourceSource

	if source == null:
		return null

	source.day_manager = template.day_manager
	source.availability = template.availability
	source.output_item = template.output_item
	source.output_parent = template.output_parent
	source.required_item_id = template.required_item_id

	source.collection_animation = template.collection_animation
	source.collection_duration = template.collection_duration
	source.collection_sound = template.collection_sound
	source.collection_volume_db = template.collection_volume_db

	return source


func create_tree_source(trunk_cell: Vector2i) -> void:
	if tree_sources.has(trunk_cell):
		return

	var source := create_resource_source(wood_source_template)

	if source == null:
		return

	source.name = "Tree_%d_%d" % [
		trunk_cell.x,
		trunk_cell.y
	]

	var trunk_position := tree_layer.to_global(
		tree_layer.map_to_local(trunk_cell)
	)

	source.position = to_local(
		trunk_position + Vector2(0, 6)
	)

	add_child(source)

	source.output_point.position = Vector2(0, -6)

	source.outline_tile_layer = tree_layer
	source.outline_tile_cells.clear()

	for offset: Vector2i in TREE_TILES:
		source.outline_tile_cells.append(trunk_cell + offset)

	source.resource_generated.connect(
		_on_tree_chopped.bind(trunk_cell, source)
	)

	tree_sources[trunk_cell] = source


func _on_tree_chopped(
	_item: ItemNode,
	trunk_cell: Vector2i,
	source: ResourceSource
) -> void:
	if chopped_trees.has(trunk_cell):
		return

	chopped_trees[trunk_cell] = true

	for offset: Vector2i in TREE_TILES:
		var cell := trunk_cell + offset
		var expected_atlas: Vector2i = TREE_TILES[offset]

		if matches_tree_tile(cell, expected_atlas):
			tree_layer.erase_cell(cell)

	source.enabled = false

	source.set_deferred("monitorable", false)
	source.set_deferred("monitoring", false)


func register_fishing_spots() -> void:
	for spot in fishing_spots:
		if not is_instance_valid(spot):
			continue

		set_fishing_spot_active(spot, false)

		if fishing_day_manager == null:
			fishing_day_manager = spot.day_manager

		spot.resource_generated.connect(
			_on_fish_caught.bind(spot)
		)

	if fishing_day_manager == null:
		push_warning("OverworldResourceManager: No fishing spots configured.")
		return

	fishing_day_manager.day_started.connect(
		_on_fishing_day_started
	)

	refresh_fishing_availability()


func fishing_is_available() -> bool:
	if not is_instance_valid(fishing_day_manager):
		return false

	if not fishing_day_manager.is_regular_day:
		return false

	var config: DayConfig = fishing_day_manager.get_day_config()

	if config == null:
		return false

	return not config.lake_frozen and not config.isolated


func set_fishing_spot_active(
	spot: ResourceSource,
	active: bool
) -> void:
	if not is_instance_valid(spot):
		return

	spot.enabled = active
	spot.visible = active


func refresh_fishing_availability() -> void:
	if not fishing_is_available():
		_clear_fishing_spots()
		return

	if not is_instance_valid(active_fishing_spot) or not active_fishing_spot.is_available():
		select_next_fishing_spot()
		return

	for spot in fishing_spots:
		set_fishing_spot_active(
			spot,
			spot == active_fishing_spot
		)


func _clear_fishing_spots() -> void:
	for spot in fishing_spots:
		set_fishing_spot_active(spot, false)
	active_fishing_spot = null


func select_next_fishing_spot() -> void:
	var previous_spot := active_fishing_spot

	_clear_fishing_spots()

	if not fishing_is_available():
		return

	var candidates: Array[ResourceSource] = []

	for spot in fishing_spots:
		if not is_instance_valid(spot) or not spot.is_available() or spot == previous_spot:
			continue

		candidates.append(spot)

	if candidates.is_empty() and is_instance_valid(previous_spot) and previous_spot.is_available():
		candidates.append(previous_spot)

	if candidates.is_empty():
		return

	active_fishing_spot = candidates[
		randi_range(0, candidates.size() - 1)
	]

	set_fishing_spot_active(active_fishing_spot, true)


func _on_fish_caught(
	_item: ItemNode,
	spot: ResourceSource
) -> void:
	if spot != active_fishing_spot:
		return

	select_next_fishing_spot()


func _on_fishing_day_started(_day: int) -> void:
	refresh_fishing_availability()
