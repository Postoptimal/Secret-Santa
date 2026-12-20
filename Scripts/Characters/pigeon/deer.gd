extends InteractableArea
class_name Deer

@export_group("References")
@export var warmth_manager: WarmthManager
@export var terrain_layer: TileMapLayer
@export var exterior_navigation: NavigationRegion2D
@export var spawn_anchor: Marker2D
@export var items_parent: Node2D
@export var corpse_item: ItemResource = preload("res://Resources/Items/raw_deer.tres")
@export var item_scene: PackedScene = preload("res://Scenes/Objects/Template_Object.tscn")

@export_group("Movement")
@export var walk_animation: StringName = &"walk"
@export var art_faces_right := true
@export var walk_speed := 25.0
@export var dash_speed := 120.0
@export var dash_animation_speed := 3.0
@export var visible_duration := 3.0
@export var screen_margin := 24.0
@export var clearance_radius := 6.0
@export var spawn_distance := Vector2(100.0, 320.0)

@export_group("Hunting")
@export var killing_duration := 1.0
@export var blood_layer: TileMapLayer
@export var blood_source_id := 0
@export var blood_atlas_coords := Vector2i.ZERO
@export var hit_sound: AudioStream
@export var hit_volume_db := -12.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var player: CharacterBody2D
var day_manager: DayManager
var clearance := CircleShape2D.new()
var route := PackedVector2Array()
var last_outdoor_position := Vector2.ZERO
var previous_spawn := Vector2.INF
var visible_time := 0.0
var retry_delay := 0.0
var spawned := false
var fleeing := false
var hunted := false


func _ready() -> void:
	super._ready()
	required_item_id = &"axe"
	outline_nodes = [sprite]
	enabled = false
	hide()

	if not is_instance_valid(warmth_manager) or not is_instance_valid(terrain_layer) or not is_instance_valid(spawn_anchor) or not is_instance_valid(items_parent):
		push_warning("Deer: assign the references in the Inspector.")
		set_physics_process(false)
		return

	player = warmth_manager.get_parent() as CharacterBody2D
	day_manager = warmth_manager.day_manager
	last_outdoor_position = spawn_anchor.global_position
	clearance.radius = clearance_radius

	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(walk_animation) or sprite.sprite_frames.get_frame_count(walk_animation) == 0:
		push_warning("Deer: assign a looping walk animation.")
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	if hunted or not is_instance_valid(player) or not is_instance_valid(day_manager):
		return

	if not day_manager.is_regular_day:
		if spawned:
			despawn()
		return

	if day_manager.game_state != Stats.GameState.PLAYING or not day_manager.timer_running:
		return

	var outdoors := warmth_manager.current_location == WarmthManager.Location.OUTDOORS
	if outdoors:
		last_outdoor_position = player.global_position

	if not spawned:
		retry_delay -= delta
		if retry_delay <= 0.0:
			retry_delay = 0.5
			try_spawn()
		return

	if not is_position_free(global_position):
		# Terrain can change overnight. Never leave the deer inside a collider.
		despawn()
		return

	if fleeing:
		if not on_screen(screen_margin):
			despawn()
			return
	elif outdoors and on_screen():
		visible_time += delta
		if visible_time >= visible_duration:
			fleeing = true
			enabled = false
			route.clear()
			sprite.speed_scale = dash_animation_speed
	else:
		visible_time = 0.0

	if route.is_empty():
		if fleeing:
			route = choose_escape_route()
		if route.is_empty():
			route = choose_walk_route(fleeing)

	move_along_route(delta, dash_speed if fleeing else walk_speed)


func on_screen(margin: float = 0.0) -> bool:
	return get_viewport_rect().grow(margin).has_point(
		get_canvas_transform() * global_position
	)


func try_spawn() -> bool:
	if hunted or spawned:
		return false

	var origin := last_outdoor_position
	if not is_position_free(origin):
		origin = spawn_anchor.global_position
	if not is_position_free(origin):
		return false

	for attempt in range(64):
		var candidate := origin + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(
			spawn_distance.x, spawn_distance.y
		)

		if get_viewport_rect().grow(screen_margin).has_point(get_canvas_transform() * candidate):
			continue
		if previous_spawn != Vector2.INF and candidate.distance_to(previous_spawn) < 64.0:
			continue

		if find_route(origin, candidate).is_empty():
			continue

		global_position = candidate
		previous_spawn = candidate
		spawned = true
		fleeing = false
		visible_time = 0.0
		route.clear()
		enabled = true
		sprite.speed_scale = 1.0
		sprite.play(walk_animation)
		show()
		return true

	return false


func despawn() -> void:
	previous_spawn = global_position
	spawned = false
	fleeing = false
	visible_time = 0.0
	route.clear()
	enabled = false
	retry_delay = 0.5
	hide()
	sprite.stop()


func choose_walk_route(escaping: bool) -> PackedVector2Array:
	var away := player.global_position.direction_to(global_position)
	if away.is_zero_approx():
		away = Vector2.RIGHT

	for attempt in range(24):
		var direction := Vector2.RIGHT.rotated(randf() * TAU)
		if escaping and attempt < 16:
			direction = away.rotated(randf_range(-PI * 0.5, PI * 0.5))

		var destination := global_position + direction * randf_range(24.0, 56.0)
		if segment_is_clear(global_position, destination):
			return PackedVector2Array([destination])

	return PackedVector2Array()


func choose_escape_route() -> PackedVector2Array:
	var away := player.global_position.direction_to(global_position)
	if away.is_zero_approx():
		away = Vector2.RIGHT

	for attempt in range(32):
		var angle := randf_range(-PI * 0.5, PI * 0.5)
		if attempt >= 24:
			angle = randf_range(-PI, PI)

		var destination := global_position + away.rotated(angle) * randf_range(120.0, 360.0)
		if get_viewport_rect().grow(screen_margin + 8.0).has_point(get_canvas_transform() * destination):
			continue

		var escape := find_route(global_position, destination)
		if not escape.is_empty():
			return escape

	return PackedVector2Array()


func move_along_route(delta: float, speed: float) -> void:
	if route.is_empty():
		return

	var step := global_position.move_toward(route[0], speed * delta)
	if not segment_is_clear(global_position, step):
		route.clear()
		return

	var horizontal := step.x - global_position.x
	if absf(horizontal) > 0.01:
		sprite.flip_h = horizontal < 0.0 if art_faces_right else horizontal > 0.0

	global_position = step
	if global_position.is_equal_approx(route[0]):
		route.remove_at(0)


func make_query(point: Vector2) -> PhysicsShapeQueryParameters2D:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = clearance
	query.transform = Transform2D(0.0, point)
	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]
	query.collide_with_areas = false
	return query


func is_position_free(point: Vector2) -> bool:
	var cell := terrain_layer.local_to_map(terrain_layer.to_local(point))
	if terrain_layer.get_cell_source_id(cell) == -1:
		return false

	return player.get_world_2d().direct_space_state.intersect_shape(
		make_query(point), 1
	).is_empty()


func segment_is_clear(start: Vector2, destination: Vector2) -> bool:
	if not is_position_free(start) or not is_position_free(destination):
		return false

	var motion := destination - start
	if motion.is_zero_approx():
		return true

	# A swept circle stops movement through walls, trees and unfrozen water.
	var query := make_query(start)
	query.motion = motion
	var result := player.get_world_2d().direct_space_state.cast_motion(query)
	if result.size() < 2 or result[0] < 1.0:
		return false

	# Also reject routes across empty terrain cells.
	var steps := maxi(1, ceili(motion.length() / 8.0))
	for i in range(1, steps):
		var point := start.lerp(destination, float(i) / float(steps))
		var cell := terrain_layer.local_to_map(terrain_layer.to_local(point))
		if terrain_layer.get_cell_source_id(cell) == -1:
			return false

	return true


func find_route(start: Vector2, destination: Vector2) -> PackedVector2Array:
	if segment_is_clear(start, destination):
		return PackedVector2Array([destination])

	if not is_instance_valid(exterior_navigation):
		return PackedVector2Array()

	var map := exterior_navigation.get_navigation_map()
	if not map.is_valid() or NavigationServer2D.map_get_iteration_id(map) == 0:
		return PackedVector2Array()

	var region := exterior_navigation.get_rid()
	if NavigationServer2D.region_get_closest_point(region, start).distance_to(start) > 2.0:
		return PackedVector2Array()
	if NavigationServer2D.region_get_closest_point(region, destination).distance_to(destination) > 2.0:
		return PackedVector2Array()

	var path := NavigationServer2D.map_get_path(
		map, start, destination, true, exterior_navigation.navigation_layers
	)
	if path.is_empty() or path[-1].distance_to(destination) > 2.0:
		return PackedVector2Array()

	path.append(destination)

	# The baked mesh may be older than today's trees or snow. Check every
	# segment against the actual collision map before using it.
	var previous := start
	for point in path:
		if not segment_is_clear(previous, point):
			return PackedVector2Array()
		previous = point

	return path


func can_interact(inventory_node: Inventory) -> bool:
	if not spawned or hunted or fleeing or not super.can_interact(inventory_node):
		return false

	if day_manager == null or not day_manager.timer_running or day_manager.game_state != Stats.GameState.PLAYING:
		return false
	if warmth_manager.current_location != WarmthManager.Location.OUTDOORS:
		return false

	var actor = inventory_node.get_parent()
	return not actor.activity_active and actor.statistic_list.get_value_of("canmove") == true


func _on_interact(inventory_node: Inventory) -> void:
	var actor = inventory_node.get_parent()
	if not actor.start_activity(&"chopping"):
		return

	if not spawn_corpse():
		actor.finish_activity()
		return

	if is_instance_valid(blood_layer):
		var cell := blood_layer.local_to_map(blood_layer.to_local(global_position))
		blood_layer.set_cell(cell, blood_source_id, blood_atlas_coords)

	if hit_sound != null:
		SfxPlayer.play(hit_sound, false, false, 0.5, false, hit_volume_db, 0.0, false, false, &"Ghost")

	hunted = true
	despawn()

	await get_tree().create_timer(killing_duration, false).timeout
	if is_instance_valid(actor) and actor.activity_animation == &"chopping":
		actor.finish_activity()


func spawn_corpse() -> bool:
	if corpse_item == null or item_scene == null or not is_instance_valid(items_parent):
		return false

	var instance := item_scene.instantiate()
	var item := instance as ItemNode
	if item == null:
		instance.free()
		return false

	var resource := corpse_item
	if resource.texture == null:
		resource = resource.duplicate() as ItemResource
		resource.texture = sprite.sprite_frames.get_frame_texture(walk_animation, 0)

	item.item_resource = resource
	item.item_instance = ItemInstance.new(resource)
	item.item_instance.mark_moved()
	items_parent.add_child(item)
	item.global_position = global_position
	item.sprite_2d.flip_h = sprite.flip_h
	return true
