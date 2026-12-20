extends Node2D

@export_group("References")
@export var pigeon_scene: PackedScene
@export var warmth_manager: WarmthManager
@export var terrain_layer: TileMapLayer
@export var items_parent: Node2D

@export_group("Spawning")
@export var spawn_interval := Vector2(15.0, 30.0)
@export var daytime_only := true
@export_range(0, 10, 1) var catches_per_day := 1
@export var minimum_landing_distance := 32.0
@export var maximum_landing_distance := 72.0

@export_group("Blood")
@export var blood_layer: TileMapLayer
@export var blood_source_id := 0
@export var blood_atlas_coords := Vector2i(0, 0)

var active_pigeon: Pigeon
var spawn_delay := 0.0
var catch_day := -1
var caught_today := 0


func _ready() -> void:
	y_sort_enabled = true
	if is_instance_valid(warmth_manager) and is_instance_valid(warmth_manager.day_manager):
		catch_day = warmth_manager.day_manager.current_day
	reset_spawn_delay()


func reset_spawn_delay() -> void:
	spawn_delay = randf_range(
		maxf(0.1, minf(spawn_interval.x, spawn_interval.y)),
		maxf(0.1, maxf(spawn_interval.x, spawn_interval.y))
	)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(warmth_manager):
		return

	var day := warmth_manager.day_manager

	if day == null:
		return

	if catch_day != day.current_day:
		catch_day = day.current_day
		caught_today = 0
		clear_live_pigeon()
		reset_spawn_delay()

	if not can_spawn():
		clear_live_pigeon()
		return

	if is_instance_valid(active_pigeon):
		return

	if catches_per_day > 0 and caught_today >= catches_per_day:
		return

	spawn_delay -= delta
	if spawn_delay <= 0.0:
		reset_spawn_delay()
		try_spawn()


func can_spawn() -> bool:
	if not is_instance_valid(warmth_manager):
		return false

	if pigeon_scene == null or not is_instance_valid(terrain_layer) or not is_instance_valid(items_parent):
		return false

	var day := warmth_manager.day_manager
	if day == null or not day.is_regular_day or not day.timer_running:
		return false

	var config := day.get_day_config()

	return (
		config != null
		and not config.isolated
		and day.game_state == Stats.GameState.PLAYING
		and warmth_manager.current_location == WarmthManager.Location.OUTDOORS
		and (not daytime_only or not day.is_night)
	)


func clear_live_pigeon() -> void:
	# A hunted bird must finish turning into a normal carryable item.
	if is_instance_valid(active_pigeon) and active_pigeon.state != Pigeon.State.DEAD:
		active_pigeon.queue_free()
		active_pigeon = null


func try_spawn() -> bool:
	if not can_spawn() or is_instance_valid(active_pigeon):
		return false

	if catches_per_day > 0 and caught_today >= catches_per_day:
		return false

	var player := warmth_manager.get_parent() as CharacterBody2D
	if player == null:
		return false

	var canvas := get_canvas_transform()
	var visible_rect := get_viewport_rect()
	var landing_rect := visible_rect.grow(-24.0)

	for attempt in range(32):
		var direction := Vector2.RIGHT.rotated(randf() * TAU)
		var landing := player.global_position + direction * randf_range(
			minimum_landing_distance,
			maximum_landing_distance
		)

		var screen_point := canvas * landing
		if not landing_rect.has_point(screen_point) or not is_safe_landing(player, landing):
			continue

		var spawned := pigeon_scene.instantiate()
		var pigeon := spawned as Pigeon
		if pigeon == null:
			spawned.free()
			push_warning("PigeonSpawner: scene needs the Pigeon script.")
			return false

		pigeon.day_manager = warmth_manager.day_manager
		pigeon.items_parent = items_parent
		add_child(pigeon)

		var margin := pigeon.screen_margin + 8.0
		var edge_x := visible_rect.position.x - margin if randf() < 0.5 else visible_rect.end.x + margin
		var start := canvas.affine_inverse() * Vector2(edge_x, screen_point.y)

		if not pigeon.begin_flight(start, landing):
			pigeon.queue_free()
			return false

		active_pigeon = pigeon
		pigeon.hunted.connect(_on_pigeon_hunted)
		return true

	return false


func is_safe_landing(player: CharacterBody2D, point: Vector2) -> bool:
	var cell := terrain_layer.local_to_map(terrain_layer.to_local(point))
	if terrain_layer.get_cell_source_id(cell) == -1:
		return false

	var space := player.get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = 6.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, point)
	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]
	query.collide_with_areas = false
	if not space.intersect_shape(query, 1).is_empty():
		return false

	# Avoid landing behind a wall or across unfrozen water.
	var ray := PhysicsRayQueryParameters2D.create(
		player.global_position, point, player.collision_mask, [player.get_rid()]
	)
	return space.intersect_ray(ray).is_empty()


func _on_pigeon_hunted() -> void:
	caught_today += 1

	if is_instance_valid(blood_layer) and is_instance_valid(active_pigeon):
		var cell := blood_layer.local_to_map(
			blood_layer.to_local(active_pigeon.global_position)
		)
		blood_layer.set_cell(cell, blood_source_id, blood_atlas_coords)
