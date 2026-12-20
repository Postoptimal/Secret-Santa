extends AnimatedSprite2D

signal phantom_vanished(is_fishing: bool)

@export_group("References")
@export var fisherman_sprite: AnimatedSprite2D
@export var exterior_navigation: NavigationRegion2D
@export var warmth_manager: WarmthManager
@export var sanity_manager: SanityManager

@export_group("Appearance")
@export var phantom_colour := Color(0.38, 0.42, 0.50, 0.55)
@export var window_phantom_colour := Color(0.75, 0.78, 0.85, 0.85)
@export var blink_interval := 0.08
@export var idle_animation: StringName = &"idle"

@export_group("Special Apparitions")
@export var window_spots: Array[Marker2D] = []
@export var fishing_spot: Marker2D
@export var sitting_animation: StringName = &"sit"
@export var fishing_animation: StringName = &"fish"
@export var window_offset := Vector2(0, 32)
@export var window_z_index := -14
@export var window_disappear_distance := 24.0
@export_range(0.0, 1.0) var writing_window_chance := 0.80
@export var writing_disappear_distance := 8.0
@export var fishing_disappear_distance := 32.0
@export var fishing_trigger_distance := 160.0
@export var fishing_flip_h := false

@export_group("Window Backlight")
@export var window_backlight_enabled := true
@export var window_backlight_colour := Color("#B8D5FF")
@export var window_backlight_radius := 28.0
@export var window_backlight_energy := 1.2
@export var window_backlight_offset := Vector2(0, -4)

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
	var opacity := 0.55
	var age := 0.0
	var vanishing := -1.0
	var fixed_radius := -1.0
	var persistent := false
	var backlight: PointLight2D


var phantoms: Array[Phantom] = []
var ritual_phantoms: Array[AnimatedSprite2D] = []
var ritual_reveal: Tween
var day_manager: DayManager
var player: Node2D
var time_until_check := 0.0
var sighting_day := -1
var sightings_today := 0
var last_location := -1
var first_fishing_seen := false
var writing_checked := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

	if not is_instance_valid(fisherman_sprite) or not is_instance_valid(exterior_navigation) or not is_instance_valid(warmth_manager) or not is_instance_valid(sanity_manager):
		set_process(false)
		push_warning("BrankoPhantom: Missing references.")
		return

	day_manager = warmth_manager.day_manager
	player = warmth_manager.get_parent() as Node2D
	time_until_check = check_interval


func _process(delta: float) -> void:
	var writing := is_writing()

	if not writing:
		writing_checked = false

	if get_tree().paused and not writing:
		return

	if not can_appear():
		clear_phantoms()
		return

	if sighting_day != day_manager.current_day:
		clear_phantoms()
		sighting_day = day_manager.current_day
		sightings_today = 0

	var location := int(warmth_manager.current_location)

	if location != last_location:
		clear_phantoms()
		last_location = location

	var sanity := clampf(
		sanity_manager.get_sanity_ratio(),
		0.0,
		1.0
	)

	var radius := get_disappear_radius(sanity)

	update_phantoms(delta, sanity, radius)

	var outdoors := location == WarmthManager.Location.OUTDOORS

	if writing and location == WarmthManager.Location.COTTAGE:
		if not writing_checked:
			writing_checked = true

			if randf() < writing_window_chance:
				try_window_at(1, true)

		return

	# Guaranteed first fishing apparition.
	if outdoors and not first_fishing_seen and try_fishing():
		first_fishing_seen = true
		return

	var limits := get_sighting_limits(sanity)

	if limits.x > 0 and sightings_today >= limits.x:
		return

	if limits.y > 0 and phantoms.size() >= limits.y:
		return

	var interval := maxf(
		lerpf(
			critical_check_interval,
			check_interval,
			sanity
		),
		0.1
	)

	time_until_check = minf(time_until_check, interval) - delta

	if time_until_check > 0.0:
		return

	time_until_check = interval

	var chance := lerpf(
		low_sanity_chance,
		high_sanity_chance,
		sanity
	)

	if randf() >= chance:
		return

	var appeared := false

	if outdoors:
		if first_fishing_seen and randf() < 0.5:
			appeared = try_fishing()

		if not appeared:
			appeared = try_appear(sanity, radius)

	else:
		appeared = try_window()

	if appeared:
		sightings_today += 1


func can_appear() -> bool:
	return (
		is_instance_valid(day_manager)
		and is_instance_valid(player)
		and day_manager.current_day >= first_day
		and not day_manager.is_epilogue
		and day_manager.timer_running
		and (
			(
				warmth_manager.current_location == WarmthManager.Location.OUTDOORS
				and exterior_navigation.enabled
			)
			or warmth_manager.current_location == WarmthManager.Location.COTTAGE
		)
		and not SceneManager.is_changing_scene
	)


func is_writing() -> bool:
	return (
		is_instance_valid(player)
		and player.get("activity_active") == true
		and player.get("activity_animation") == &"writing"
	)


# X = daily limit.
# Y = simultaneous limit.
# Zero means unlimited.
func get_sighting_limits(sanity: float) -> Vector2i:
	if sanity <= 0.25:
		return Vector2i.ZERO

	if sanity <= 0.50:
		return Vector2i(6, 3)

	if sanity <= 0.75:
		return Vector2i(3, 2)

	return Vector2i(1, 1)


func get_disappear_radius(sanity: float) -> float:
	return lerpf(
		critical_disappear_distance,
		disappear_distance,
		sanity
	)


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
		lerpf(
			critical_spawn_distance,
			maximum_spawn_distance,
			sanity
		)
	)

	var viewport_rect := get_viewport_rect().grow(-12.0)
	var canvas := get_canvas_transform()

	for i in range(placement_attempts):
		var direction := Vector2.RIGHT.rotated(randf() * TAU)

		var target := (
			player.global_position
			+ direction * randf_range(min_distance, max_distance)
		)

		var candidate := NavigationServer2D.region_get_closest_point(
			region,
			target
		)

		var distance := candidate.distance_to(
			player.global_position
		)

		if distance < min_distance or distance > max_distance:
			continue

		if not viewport_rect.has_point(canvas * candidate):
			continue

		if not is_position_free(candidate):
			continue

		spawn_phantom(
			candidate,
			idle_animation,
			-1.0,
			randf() < 0.5
		)

		return true

	return false


func try_window() -> bool:
	var indices := range(window_spots.size())
	indices.shuffle()

	for i in indices:
		if try_window_at(i):
			return true

	return false


func try_window_at(
	index: int,
	writing: bool = false
) -> bool:
	if index >= window_spots.size():
		return false

	var marker := window_spots[index]

	if not is_instance_valid(marker):
		return false

	var point := marker.global_position + window_offset

	var radius := (
		writing_disappear_distance
		if writing
		else window_disappear_distance
	)

	if writing:
		for phantom in phantoms:
			if phantom.sprite.global_position.distance_to(point) < 1.0 and phantom.vanishing < 0.0:
				phantom.persistent = true
				phantom.fixed_radius = radius
				return true

	if not try_fixed(
		point,
		sitting_animation,
		radius,
		false,
		writing
	):
		return false

	var phantom := phantoms.back() as Phantom

	# Render behind the translucent glass and both rows of window tiles.
	phantom.sprite.z_as_relative = false
	phantom.sprite.z_index = window_z_index
	phantom.opacity = window_phantom_colour.a
	phantom.sprite.modulate = window_phantom_colour
	phantom.sprite.modulate.a = 0.0
	
	
	if window_backlight_enabled:
		add_window_backlight(phantom)

	return true


func add_window_backlight(phantom: Phantom) -> void:
	var light := PointLight2D.new()

	CandleLight.configure(
		light,
		window_backlight_colour,
		window_backlight_radius,
		window_backlight_energy,
		window_backlight_offset
	)

	# The glass and window wall must still receive the backlight.
	light.range_z_max = -9
	light.enabled = false

	phantom.sprite.add_child(light)
	phantom.backlight = light


func try_fishing() -> bool:
	return (
		is_instance_valid(fishing_spot)
		and player.global_position.distance_to(fishing_spot.global_position) <= fishing_trigger_distance
		and try_fixed(
			fishing_spot.global_position,
			fishing_animation,
			fishing_disappear_distance,
			fishing_flip_h
		)
	)


func try_fixed(
	point: Vector2,
	animation_name: StringName,
	radius: float,
	flip: bool = false,
	persistent: bool = false
) -> bool:
	var frames := fisherman_sprite.sprite_frames

	if frames == null or not frames.has_animation(animation_name):
		return false

	if player.global_position.distance_to(point) < radius + 8.0:
		return false

	if not get_viewport_rect().grow(-8.0).has_point(
		get_canvas_transform() * point
	):
		return false

	if not is_position_free(point):
		return false

	spawn_phantom(
		point,
		animation_name,
		radius,
		flip,
		persistent
	)

	return true


func is_position_free(position_to_check: Vector2) -> bool:
	for phantom in phantoms:
		if phantom.sprite.global_position.distance_to(position_to_check) < minimum_phantom_spacing:
			return false

	return true


func spawn_phantom(
	spawn_position: Vector2,
	animation_name: StringName,
	fixed_radius: float,
	flip: bool,
	persistent: bool = false
) -> void:
	var phantom := Phantom.new()
	phantom.sprite = create_phantom_sprite(spawn_position, animation_name, flip)
	phantom.fixed_radius = fixed_radius
	phantom.persistent = persistent
	phantom.opacity = phantom_colour.a

	phantoms.append(phantom)


func create_phantom_sprite(
	spawn_position: Vector2,
	animation_name: StringName,
	flip: bool
) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = fisherman_sprite.sprite_frames
	sprite.centered = fisherman_sprite.centered
	sprite.offset = fisherman_sprite.offset
	sprite.scale = fisherman_sprite.scale
	sprite.texture_filter = fisherman_sprite.texture_filter
	sprite.z_index = z_index
	sprite.flip_h = flip
	sprite.modulate = phantom_colour
	sprite.modulate.a = 0.0
	sprite.animation = animation_name
	sprite.set_frame_and_progress(0, 0.0)

	get_parent().add_child(sprite)
	sprite.global_position = spawn_position
	return sprite


func spawn_ritual_circle(
	center: Vector2,
	count: int,
	radius: float,
	reveal_duration: float
) -> void:
	clear_ritual_phantoms()
	clear_phantoms()

	if not is_instance_valid(fisherman_sprite):
		return

	var frames := fisherman_sprite.sprite_frames
	if count <= 0 or frames == null or not frames.has_animation(idle_animation):
		return

	# Keep these outside the ordinary sightings list: the day's timer is
	# stopped during the ending, and the ritual ghosts must not despawn.
	ritual_reveal = create_tween().set_parallel(true)
	var fade_duration := maxf(reveal_duration * 0.5, 0.01)

	for i in range(count):
		# Begin at the bottom, leaving room above Sophia during the rise.
		var angle := PI / 2.0 + TAU * float(i) / float(count)
		var offset := Vector2.from_angle(angle) * radius
		var sprite := create_phantom_sprite(center + offset, idle_animation, offset.x > 0.0)
		sprite.name = "RitualPhantom%d" % (i + 1)
		sprite.z_as_relative = false
		sprite.z_index = 2
		ritual_phantoms.append(sprite)

		var delay := fade_duration * float(i) / maxf(float(count - 1), 1.0)
		ritual_reveal.tween_property(
			sprite, "modulate:a", phantom_colour.a, fade_duration
		).set_delay(delay)


func clear_ritual_phantoms() -> void:
	if ritual_reveal != null:
		ritual_reveal.kill()
		ritual_reveal = null

	for sprite in ritual_phantoms:
		if is_instance_valid(sprite):
			sprite.hide()
			sprite.queue_free()

	ritual_phantoms.clear()


func update_phantoms(
	delta: float,
	sanity: float,
	radius: float
) -> void:
	var interval := maxf(blink_interval, 0.001)

	for i in range(phantoms.size() - 1, -1, -1):
		var phantom := phantoms[i]
		var sprite := phantom.sprite

		phantom.age += delta

		if phantom.vanishing < 0.0:
			var distance := (
				phantom.fixed_radius
				if phantom.fixed_radius >= 0.0
				else radius
			)

			var approached := (
				sprite.global_position.distance_to(
					player.global_position
				) <= distance
			)

			var expired := (
				not phantom.persistent
				and sanity > 0.50
				and phantom.age >= lifetime
			)

			if approached or expired:
				phantom.vanishing = 0.0

		if phantom.vanishing >= 0.0:
			var step := int(
				phantom.vanishing / interval
			)

			if step >= 4:
				if is_instance_valid(phantom.backlight):
					phantom.backlight.enabled = false

				sprite.hide()
				sprite.queue_free()
				phantoms.remove_at(i)
				phantom_vanished.emit(sprite.animation == fishing_animation)

				continue

			sprite.modulate.a = (
				phantom.opacity
				if step % 2 == 1
				else 0.0
			)

			phantom.vanishing += delta

		else:
			var step := int(
				phantom.age / interval
			)

			sprite.modulate.a = (
				phantom.opacity
				if step >= 4 or step % 2 == 0
				else 0.0
			)

		if is_instance_valid(phantom.backlight):
			phantom.backlight.enabled = sprite.modulate.a > 0.0


func clear_phantoms() -> void:
	for phantom in phantoms:
		if is_instance_valid(phantom.sprite):
			if is_instance_valid(phantom.backlight):
				phantom.backlight.enabled = false

			phantom.sprite.hide()
			phantom.sprite.queue_free()

	phantoms.clear()


func _exit_tree() -> void:
	clear_phantoms()
	clear_ritual_phantoms()
