extends Node2D

@onready var statistic_list: StatisticList = $"../StatisticList"

@onready var terrain_tile_map_layer: TileMapLayer = $Exterior/SwitchableTerrainTileMapLayer
@onready var world_elements_tile_map_layer: TileMapLayer = $Exterior/SwitchableWorldElementsTileMapLayer
@onready var day_manager: DayManager = $"../Systems/DayManager"
@onready var paths_tile_map_layer: TileMapLayer = $Exterior/SwitchablePathsTileMapLayer
@onready var rocks_tile_map_layer: TileMapLayer = $Exterior/SwitchableRocksTileMapLayer

@onready var warmth_manager: WarmthManager = (
	$Characters/MainCharacterBody2D/WarmthManager
)

@onready var inside_destination: Marker2D = (
	$Doors/InsideDestination
)

var frozen_lake_boundary: StaticBody2D

func _ready() -> void:
	connect_signals()
	setup_world_nodes()
	create_frozen_lake_boundary()
	update_lake_collision()
	day_manager.day_started.connect(_on_day_started)
	
func connect_signals() -> void:
	statistic_list.get_node("SnowAmount").connect("statistic_changed", update_terrain)

func setup_world_nodes() -> void:
	var snow_amount: int = statistic_list.get_value_of("snowamount")

	terrain_tile_map_layer.change_map_style(snow_amount)
	world_elements_tile_map_layer.change_map_style(snow_amount)
	paths_tile_map_layer.change_map_style(snow_amount)
	rocks_tile_map_layer.change_map_style(snow_amount)
	
func update_terrain(_old_terrain_index: int, new_terrain_index: int) -> void:
	terrain_tile_map_layer.change_map_style(new_terrain_index)
	world_elements_tile_map_layer.change_map_style(new_terrain_index)
	paths_tile_map_layer.change_map_style(new_terrain_index)
	rocks_tile_map_layer.change_map_style(new_terrain_index)


func _on_day_started(_day: int) -> void:
	update_lake_collision()
	var config := day_manager.get_day_config()

	if config == null or not config.isolated:
		return

	if warmth_manager.current_location == WarmthManager.Location.COTTAGE:
		return

	var player := warmth_manager.get_parent() as CharacterBody2D

	if player == null:
		return

	player.velocity = Vector2.ZERO
	player.global_position = inside_destination.global_position

	warmth_manager.set_location(
		WarmthManager.Location.COTTAGE
	)

	print("Sophia has returned to the cottage.")


func update_lake_collision() -> void:
	var config := day_manager.get_day_config()
	var frozen := config != null and config.lake_frozen

	# This terrain layer contains only the lake's water/shore collisions.
	# Buildings, rocks, trees and existing map barriers use other layers.
	terrain_tile_map_layer.collision_enabled = not frozen

	if is_instance_valid(frozen_lake_boundary):
		frozen_lake_boundary.set_deferred("collision_layer", 1 if frozen else 0)


func create_frozen_lake_boundary() -> void:
	# Water originally prevented walking off the western and southern map
	# edges. Preserve a perimeter even when that water becomes walkable.
	var segments := PackedVector2Array()
	var half_size := Vector2(terrain_tile_map_layer.tile_set.tile_size) * 0.5

	for cell in terrain_tile_map_layer.get_used_cells():
		var center := terrain_tile_map_layer.map_to_local(cell)
		for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if terrain_tile_map_layer.get_cell_source_id(cell + direction) != -1:
				continue

			var normal := Vector2(direction)
			var midpoint := center + normal * half_size
			var tangent := Vector2(-normal.y, normal.x) * half_size
			segments.append(midpoint - tangent)
			segments.append(midpoint + tangent)

	if segments.is_empty():
		return

	frozen_lake_boundary = StaticBody2D.new()
	frozen_lake_boundary.name = "FrozenLakeBoundary"
	frozen_lake_boundary.collision_layer = 0
	frozen_lake_boundary.collision_mask = 0
	terrain_tile_map_layer.add_child(frozen_lake_boundary)

	var shape := ConcavePolygonShape2D.new()
	shape.segments = segments
	var collision := CollisionShape2D.new()
	collision.shape = shape
	frozen_lake_boundary.add_child(collision)
