extends Actor
class_name NPC

signal walk_finished(reached: bool)
signal navigation_ready

@export_group("Identity")
@export var npc_id: StringName
@export var display_name: String
@export var sprite_frames: SpriteFrames

@export_group("Systems")
@export var day_manager: DayManager
@export var sanity_manager: SanityManager

@export_group("Movement")
@export var walk_speed: float = 25.0
@export var wander_enabled: bool = true
@export var wander_radius: float = 64.0
@export var minimum_idle_time: float = 2.0
@export var maximum_idle_time: float = 6.0
@export var arrive_distance: float = 2.0

@export_group("Navigation")
@export var use_navigation: bool = true
@export_flags_2d_navigation var walkable_zones: int = 1
@export var wander_attempts: int = 5

var is_alive: bool = true
var is_missing: bool = false
var movement_enabled: bool = true

var home_position: Vector2
var is_walking: bool = false
var idle_time_remaining: float = 0.0

var _path: PackedVector2Array = PackedVector2Array()
var _path_index: int = 0
var _navigation_synced: bool = false


func _ready() -> void:
	if sprite_frames != null and animated_sprite_2d != null:
		animated_sprite_2d.sprite_frames = sprite_frames

	home_position = global_position

	_wait_for_navigation_sync.call_deferred()
	start_idle()


func _wait_for_navigation_sync() -> void:
	await get_tree().physics_frame
	_navigation_synced = true
	navigation_ready.emit()


func wait_for_navigation() -> void:
	if not _navigation_synced:
		await navigation_ready


func _physics_process(delta: float) -> void:
	if is_movement_blocked():
		velocity = Vector2.ZERO
		_update_movement_animation()
		return

	if is_walking:
		_follow_path()
	else:
		_update_idle(delta)


func is_movement_blocked() -> bool:
	return not is_alive or not movement_enabled or activity_active


func _update_idle(delta: float) -> void:
	if not wander_enabled:
		return

	idle_time_remaining -= delta

	if idle_time_remaining <= 0.0 and not wander():
		start_idle()


func start_idle() -> void:
	_end_walk(false)


func stop_walking() -> void:
	_end_walk(false)


func set_movement_enabled(value: bool) -> void:
	movement_enabled = value
	start_idle()


func wander() -> bool:
	for _attempt in wander_attempts:
		var direction := Vector2.RIGHT.rotated(randf_range(0.0, TAU))
		var distance := randf_range(wander_radius * 0.25, wander_radius)

		if walk_to(home_position + direction * distance):
			return true

	return false


func walk_to(target: Vector2) -> bool:
	var path := get_path_to_position(target)

	if path.is_empty():
		return false

	if is_walking:
		walk_finished.emit(false)

	_path = path
	_path_index = 0
	is_walking = true
	return true


func get_path_to_position(target: Vector2) -> PackedVector2Array:
	if not is_navigation_available():
		return PackedVector2Array([target])

	var map := get_world_2d().navigation_map
	return NavigationServer2D.map_get_path(map, global_position, target, true, walkable_zones)


func is_navigation_available() -> bool:
	if not use_navigation or not _navigation_synced:
		return false

	var map := get_world_2d().navigation_map

	if NavigationServer2D.map_get_iteration_id(map) == 0:
		return false

	return not NavigationServer2D.map_get_regions(map).is_empty()


func _follow_path() -> void:
	while _path_index < _path.size() and global_position.distance_to(_path[_path_index]) <= arrive_distance:
		_path_index += 1

	if _path_index >= _path.size():
		_end_walk(true)
		return

	var direction := global_position.direction_to(_path[_path_index])
	var collided := move_actor(direction, walk_speed)

	if collided and get_real_velocity().length() < walk_speed * 0.25:
		_end_walk(false)


func _end_walk(reached: bool) -> void:
	var was_walking := is_walking

	is_walking = false
	_path = PackedVector2Array()
	_path_index = 0
	idle_time_remaining = randf_range(minimum_idle_time, maximum_idle_time)

	stop_moving()

	if was_walking:
		walk_finished.emit(reached)


func is_available() -> bool:
	return is_alive and not is_missing
