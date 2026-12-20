extends RefCounted
class_name ItemPlacement

const SURFACE_GROUP := &"item_drop_surface"
const WORLD_COLLISION_MASK: int = 1

const DROP_CLEARANCE: float = 3.0
const SORTING_HALF_SIZE: float = 7.0


static func can_drop_at(
	player: CharacterBody2D,
	drop_position: Vector2
) -> bool:
	if not is_instance_valid(player):
		return false

	var space := player.get_world_2d().direct_space_state

	var clearance_shape := CircleShape2D.new()
	clearance_shape.radius = DROP_CLEARANCE

	var shape_query := PhysicsShapeQueryParameters2D.new()
	shape_query.shape = clearance_shape
	shape_query.transform = Transform2D(0.0, drop_position)
	shape_query.collision_mask = WORLD_COLLISION_MASK
	shape_query.collide_with_bodies = true
	shape_query.collide_with_areas = false

	var overlaps := space.intersect_shape(shape_query, 32)

	for hit in overlaps:
		if not is_valid_surface_collision(hit, drop_position):
			return false

	var origin := get_player_foot_position(player)

	if origin.is_equal_approx(drop_position):
		return true

	var excluded: Array[RID] = [player.get_rid()]
	var ray := PhysicsRayQueryParameters2D.create(
		origin,
		drop_position,
		WORLD_COLLISION_MASK,
		excluded
	)
	ray.collide_with_areas = false
	ray.collide_with_bodies = true
	ray.hit_from_inside = true

	for attempt in range(16):
		var hit := space.intersect_ray(ray)

		if hit.is_empty():
			return true

		if not is_valid_surface_collision(hit, drop_position):
			return false

		excluded.append(hit["rid"])
		ray.exclude = excluded

	return false


static func get_player_foot_position(player: CharacterBody2D) -> Vector2:
	var collision := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	return collision.global_position if collision != null else player.global_position


static func is_valid_surface_collision(
	hit: Dictionary,
	drop_position: Vector2
) -> bool:
	var layer := hit.get("collider") as TileMapLayer

	if not is_instance_valid(layer):
		return false

	if not layer.is_in_group(SURFACE_GROUP):
		return false

	if not layer.is_visible_in_tree():
		return false

	var cell := layer.local_to_map(
		layer.to_local(drop_position)
	)

	return layer.get_cell_tile_data(cell) != null


static func get_drop_z_index(
	tree: SceneTree,
	drop_position: Vector2
) -> int:
	var highest_z: int = -1
	var sample_points: Array[Vector2] = []

	for x in [-SORTING_HALF_SIZE, 0.0, SORTING_HALF_SIZE]:
		for y in [-SORTING_HALF_SIZE, 0.0, SORTING_HALF_SIZE]:
			sample_points.append(
				drop_position + Vector2(x, y)
			)

	for node in tree.get_nodes_in_group(SURFACE_GROUP):
		if not is_instance_valid(node) or not node is CanvasItem:
			continue

		var surface := node as CanvasItem

		if not surface.is_visible_in_tree():
			continue

		if surface is TileMapLayer:
			var layer := surface as TileMapLayer
			var layer_z := get_effective_z_index(layer)

			for point in sample_points:
				var cell := layer.local_to_map(layer.to_local(point))
				var tile_data := layer.get_cell_tile_data(cell)

				if tile_data != null:
					highest_z = maxi(highest_z, layer_z + tile_data.z_index)

		elif surface is Sprite2D:
			var sprite := surface as Sprite2D

			if sprite.texture == null:
				continue

			var rect := sprite.get_rect()

			for point in sample_points:
				if rect.has_point(sprite.to_local(point)):
					highest_z = maxi(highest_z, get_effective_z_index(sprite))
					break

	return highest_z + 1


static func get_effective_z_index(item: CanvasItem) -> int:
	var total_z: int = 0
	var current: CanvasItem = item

	while current != null:
		total_z += current.z_index

		if not current.z_as_relative:
			break

		current = current.get_parent() as CanvasItem

	return total_z
