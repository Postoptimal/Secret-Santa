extends AnimatedSprite2D

@export_group("References")
@export var fisherman_sprite: AnimatedSprite2D
@export var exterior_navigation: NavigationRegion2D
@export var warmth_manager: WarmthManager
@export var sanity_manager: SanityManager

@export_group("Appearance")
@export var phantom_colour := Color(0.38, 0.42, 0.50, 0.55)
@export var blink_interval := 0.08
@export var idle_animation: StringName = &"idle"

@export_group("Timing")
@export var first_day := 6
@export var check_interval := 12.0
@export var critical_check_interval := 2.0
@export_range(0.0, 1.0) var high_sanity_chance := 0.05
@export_range(0.0, 1.0) var low_sanity_chance := 0.85
@export var lifetime := 7.0

@export_group("Placement")
@export var disappear_distance := 100.0
@export var critical_disappear_distance := 40.0
@export var maximum_spawn_distance := 210.0
@export var critical_spawn_distance := 95.0
@export var minimum_phantom_spacing := 24.0
@export var placement_attempts := 48

class Phantom:
	var sprite: AnimatedSprite2D
	var age := 0.0
	var vanishing := -1.0

var phantoms: Array[Phantom] = []
var day_manager: DayManager
var player: Node2D
var time_until_check := 0.0
var sighting_day := -1
var sightings_today := 0


func _ready() -> void:
	hide()

	if not is_instance_valid(fisherman_sprite) or not is_instance_valid(exterior_navigation) or not is_instance_valid(warmth_manager) or not is_instance_valid(sanity_manager):
		set_process(false)
		push_warning("BrankoPhantom: Missing references.")
		return

	day_manager = warmth_manager.day_manager
	player = warmth_manager.get_parent() as Node2D
	time_until_check = check_interval


func _process(delta: float) -> void:
	if not can_appear():
		clear_phantoms()
		return

	if sighting_day != day_manager.current_day:
		clear_phantoms()
		sighting_day = day_manager.current_day
		sightings_today = 0

	var sanity := clampf(sanity_manager.get_sanity_ratio(), 0.0, 1.0)
	var radius := get_disappear_radius(sanity)

	update_phantoms(delta, sanity, radius)

	var limits := get_sighting_limits(sanity)

	if limits.x > 0 and sightings_today >= limits.x:
		return

	if limits.y > 0 and phantoms.size() >= limits.y:
		return

	var interval := maxf(
		lerpf(critical_check_interval, check_interval, sanity),
		0.1
	)
	time_until_check = minf(time_until_check, interval) - delta

	if time_until_check > 0.0:
		return

	time_until_check = interval

	var chance := lerpf(low_sanity_chance, high_sanity_chance, sanity)

	if randf() < chance and try_appear(sanity, radius):
		sightings_today += 1


func can_appear() -> bool:
	return (
		is_instance_valid(day_manager)
		and is_instance_valid(player)
		and day_manager.current_day >= first_day
		and not day_manager.is_epilogue
		and day_manager.timer_running
		and warmth_manager.current_location == WarmthManager.Location.OUTDOORS
		and exterior_navigation.enabled
		and not SceneManager.is_changing_scene
	)


# X = daily limit, Y = simultaneous limit. Zero means unlimited.
func get_sighting_limits(sanity: float) -> Vector2i:
	if sanity <= 0.25:
		return Vector2i.ZERO
	if sanity <= 0.50:
		return Vector2i(6, 3)
	if sanity <= 0.75:
		return Vector2i(3, 2)

	return Vector2i(1, 1)


func get_disappear_radius(sanity: float) -> float:
	return lerpf(critical_disappear_distance, disappear_distance, sanity)


func try_appear(sanity: float, radius: float) -> bool:
	var frames := fisherman_sprite.sprite_frames

	if frames == null or not frames.has_animation(idle_animation):
		return false

	if exterior_navigation.navigation_polygon == null or exterior_navigation.navigation_polygon.get_polygon_count() == 0:
		return false

	var region := exterior_navigation.get_rid()
	var map := exterior_navigation.get_navigation_map()

	if not map.is_valid() or NavigationServer2D.map_get_iteration_id(map) == 0:
		return false

	var min_distance := radius + 15.0
	var max_distance := maxf(
		min_distance + 1.0,
		lerpf(critical_spawn_distance, maximum_spawn_distance, sanity)
	)
	var viewport_rect := get_viewport_rect().grow(-12.0)
	var canvas := get_canvas_transform()

	for i in range(placement_attempts):
		var direction := Vector2.RIGHT.rotated(randf() * TAU)
		var target := player.global_position + direction * randf_range(min_distance, max_distance)
		var candidate := NavigationServer2D.region_get_closest_point(region, target)
		var distance := candidate.distance_to(player.global_position)

		if distance < min_distance or distance > max_distance:
			continue
		if not viewport_rect.has_point(canvas * candidate):
			continue
		if not is_position_free(candidate):
			continue

		spawn_phantom(candidate)
		return true

	return false


func is_position_free(position_to_check: Vector2) -> bool:
	for phantom in phantoms:
		if phantom.sprite.global_position.distance_to(position_to_check) < minimum_phantom_spacing:
			return false

	return true


func spawn_phantom(spawn_position: Vector2) -> void:
	var phantom := Phantom.new()
	var sprite := AnimatedSprite2D.new()

	sprite.sprite_frames = fisherman_sprite.sprite_frames
	sprite.centered = fisherman_sprite.centered
	sprite.offset = fisherman_sprite.offset
	sprite.scale = fisherman_sprite.scale
	sprite.texture_filter = fisherman_sprite.texture_filter
	sprite.z_index = z_index
	sprite.flip_h = randf() < 0.5
	sprite.modulate = phantom_colour
	sprite.modulate.a = 0.0
	sprite.animation = idle_animation
	sprite.set_frame_and_progress(0, 0.0)

	get_parent().add_child(sprite)
	sprite.global_position = spawn_position

	phantom.sprite = sprite
	phantoms.append(phantom)


func update_phantoms(delta: float, sanity: float, radius: float) -> void:
	var interval := maxf(blink_interval, 0.001)

	for i in range(phantoms.size() - 1, -1, -1):
		var phantom := phantoms[i]
		var sprite := phantom.sprite

		phantom.age += delta

		if phantom.vanishing < 0.0:
			var approached := sprite.global_position.distance_to(player.global_position) <= radius
			var expired := sanity > 0.50 and phantom.age >= lifetime

			if approached or expired:
				phantom.vanishing = 0.0

		if phantom.vanishing >= 0.0:
			var step := int(phantom.vanishing / interval)

			if step >= 4:
				sprite.hide()
				sprite.queue_free()
				phantoms.remove_at(i)
				continue

			sprite.modulate.a = phantom_colour.a if step % 2 == 1 else 0.0
			phantom.vanishing += delta
		else:
			var step := int(phantom.age / interval)
			sprite.modulate.a = phantom_colour.a if step >= 4 or step % 2 == 0 else 0.0


func clear_phantoms() -> void:
	for phantom in phantoms:
		if is_instance_valid(phantom.sprite):
			phantom.sprite.hide()
			phantom.sprite.queue_free()

	phantoms.clear()


func _exit_tree() -> void:
	clear_phantoms()
