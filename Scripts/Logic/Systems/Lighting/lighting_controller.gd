extends Node2D

@export_group("References")
@export var day_manager: DayManager
@export var warmth_manager: WarmthManager
@export var hearth: Hearth
@export var outdoor_visibility: ColorRect
@export var sunlight_dust: Array[CPUParticles2D] = []
@export var sunlight_rays: Array[ColorRect] = []
@export var sunlight_fade_in := 5.0
@export var sunlight_fade_out := 3.0

@export_group("Act I")
@export var act_one_sunrise := Color("#ffc49a")
@export var act_one_daylight := Color("#f0f3ff")
@export var act_one_dusk := Color("#f2a06f")
@export var act_one_night := Color("#899ab9")
@export_group("Act II")
@export var act_two_sunrise := Color("#e9ad83")
@export var act_two_daylight := Color("#d0dbe8")
@export var act_two_dusk := Color("#d18d6b")
@export var act_two_night := Color("#596f92")
@export_group("Act III")
@export var act_three_sunrise := Color("#cf997b")
@export var act_three_daylight := Color("#b5c5d6")
@export var act_three_dusk := Color("#b87b62")
@export var act_three_night := Color("#495b78")

@export_group("Day Cycle")
@export_range(0.01, 0.4) var morning_fraction := 0.15
@export_range(0.01, 0.4) var dusk_fraction := 0.15
@export_range(0.01, 0.4) var evening_fraction := 0.15
@export_range(0.0, 0.5) var late_night_darkening := 0.10
@export var ambient_transition_speed := 4.0

@export_group("Ambient Darkness")
@export_range(0.0, 1.0) var cottage_day_multiplier := 0.72
@export_range(0.0, 1.0) var cottage_night_multiplier := 0.30
@export_range(0.0, 1.0) var shed_day_multiplier := 0.65
@export_range(0.0, 1.0) var shed_night_multiplier := 0.25
@export_range(0.0, 1.0) var outdoor_night_multiplier := 0.78
@export_range(0.0, 1.0) var snowy_day_multiplier := 0.82
@export_range(0.0, 1.0) var snowy_night_multiplier := 0.48

@export_group("Early Cottage Atmosphere")
@export var last_cozy_day := 5
@export var cozy_day_colour := Color("#FFF0D6")
@export var cozy_night_colour := Color("#E6BA8A")
@export_range(0.0, 1.0, 0.05) var cozy_strength := 0.70
@export_range(0.01, 0.4) var cozy_morning_fraction := 0.25
@export_range(0.01, 0.4) var cozy_dusk_fraction := 0.30

@export_group("Hearth")
@export var hearth_colour := Color("#ffb76b")
@export var hearth_radius := 80.0
@export var hearth_energy := 1.25
@export var hearth_light_offset := Vector2(0, 8)
@export var ignition_duration := 0.8
@export var extinguish_duration := 0.25
@export_range(0.0, 0.5) var flicker_strength := 0.08
@export var flicker_speed := 3.0

@export_group("Hearth Hallucinations")
@export var hearth_hallucination_day := 6
@export_range(0.01, 1.0) var hearth_hallucination_threshold := 0.75
@export var hearth_hallucination_duration := 1.2
@export var hearth_hallucination_interval := 25.0
@export var critical_hearth_interval := 6.0
@export_range(0.0, 1.0) var maximum_hearth_dim := 0.95

@export_group("Outdoor Visibility")
@export var clear_night_radius := 55.0
@export var snowy_day_radius := 57.5
@export var snowy_night_radius := 22.0
@export var fog_feather := 24.0
@export_range(0.0, 1.0) var clear_night_fog := 0.48
@export_range(0.0, 1.0) var snowy_day_fog := 0.65
@export_range(0.0, 1.0) var snowy_night_fog := 0.98
@export var day_fog_colour := Color("#a9b5c4")
@export var night_fog_colour := Color("#080f1c")
@export_range(0.0, 1.0) var snowfall_strength := 0.75

@export_group("Snow Progression")
@export_range(0.0, 1.0) var light_snowfall_strength := 0.35
@export_range(0.0, 0.25) var first_snow_before_dusk := 0.05

@onready var ambient_light: CanvasModulate = $AmbientLight
@onready var hearth_light: PointLight2D = $HearthLight
var fog_material: ShaderMaterial
var hearth_visibility := 0.0
var animation_time := 0.0
var previous_day := -1
var previous_location := -1
var fog_amount := 0.0
var fog_radius := 57.5
var snow_amount := 0.0
var blizzard_amount := 0.0
var fog_colour := Color.WHITE
var sunlight_visibility := 0.0
var hearth_disturbance_remaining := 0.0
var hearth_disturbance_wait := -1.0
var hearth_flame_base_alpha := -1.0

func _ready() -> void:
	if day_manager == null or warmth_manager == null or hearth == null:
		push_warning("[LIGHTING] Assign DayManager, WarmthManager and Hearth.")
		set_process(false)
		return
	_setup_hearth_light()
	if outdoor_visibility != null:
		outdoor_visibility.hide()
		if outdoor_visibility.material is ShaderMaterial:
			fog_material = outdoor_visibility.material.duplicate() as ShaderMaterial
			outdoor_visibility.material = fog_material
		else:
			push_warning("[LIGHTING] Outdoor visibility needs a ShaderMaterial.")
	hearth_visibility = 1.0 if hearth.is_lit() else 0.0
	_update_lighting(0.0, true)

func _process(delta: float) -> void:
	animation_time += delta
	_update_lighting(delta, false)

func _update_lighting(delta: float, force: bool) -> void:
	var day := day_manager.current_day
	var location := int(warmth_manager.current_location)
	var snap := force or day != previous_day or location != previous_location
	previous_day = day
	previous_location = location
	var weight := 1.0 if snap else 1.0 - exp(-ambient_transition_speed * delta)
	var cycle := _get_cycle()
	var darkness := float(cycle["darkness"])
	var colour: Color = cycle["colour"]
	var weather := _get_snow_weather()
	var snow_cover := float(weather["weather_mix"])
	var outdoors := location == WarmthManager.Location.OUTDOORS
	var multiplier := 1.0
	match location:
		WarmthManager.Location.COTTAGE:
			multiplier = lerpf(cottage_day_multiplier, cottage_night_multiplier, darkness)

			if day_manager.get_calendar().get_winter_day(day) <= last_cozy_day and not day_manager.is_epilogue:
				var cozy_colour := cozy_day_colour.lerp(cozy_night_colour, darkness)
				colour = colour.lerp(cozy_colour, cozy_strength)
		WarmthManager.Location.SHED:
			multiplier = lerpf(shed_day_multiplier, shed_night_multiplier, darkness)
		WarmthManager.Location.OUTDOORS:
			multiplier = lerpf(1.0, outdoor_night_multiplier, darkness)
			multiplier *= lerpf(1.0, lerpf(snowy_day_multiplier, snowy_night_multiplier, darkness), snow_cover)
	var target := Color(colour.r * multiplier, colour.g * multiplier, colour.b * multiplier, 1.0)
	ambient_light.color = ambient_light.color.lerp(target, weight)
	_update_hearth(delta)
	_update_fog(outdoors, weather, darkness, weight)
	_update_sunlight_dust(delta)

func _get_cycle() -> Dictionary:
	if day_manager.is_epilogue:
		return {"colour": Color("#FFF1D6"), "darkness": 0.0}
	if day_manager.is_introduction:
		return {"colour": act_one_daylight, "darkness": 0.0}

	var sunrise := act_one_sunrise
	var daylight := act_one_daylight
	var dusk := act_one_dusk
	var night := act_one_night
	var winter_day := day_manager.get_calendar().get_winter_day(day_manager.current_day)
	if winter_day >= 9:
		sunrise = act_three_sunrise
		daylight = act_three_daylight
		dusk = act_three_dusk
		night = act_three_night
	elif winter_day >= 5:
		sunrise = act_two_sunrise
		daylight = act_two_daylight
		dusk = act_two_dusk
		night = act_two_night
	var elapsed := day_manager.get_elapsed_time()
	var opening := day_manager.opening_night_duration
	var normal := day_manager.get_normal_duration(0.001)
	var daylight_length := day_manager.get_daylight_duration(0.001)
	var nighttime_length := normal - daylight_length
	var night_start := opening + daylight_length
	var special := day_manager.current_day == 10
	var cozy := winter_day <= last_cozy_day and not special
	var morning_colour_fraction := (
		maxf(morning_fraction, cozy_morning_fraction) if cozy else morning_fraction
	)
	var dusk_colour_fraction := (
		maxf(dusk_fraction, cozy_dusk_fraction) if cozy else dusk_fraction
	)

	if elapsed < opening:
		if special:
			return {"colour": night, "darkness": 1.0}
		var progress := _smooth(elapsed / maxf(opening, 0.001))
		return {"colour": night.lerp(sunrise, progress), "darkness": lerpf(1.0, 0.35, progress)}

	if elapsed < night_start:
		var progress := clampf((elapsed - opening) / maxf(daylight_length, 0.001), 0.0, 1.0)
		if progress < morning_colour_fraction:
			var morning := _smooth(progress / maxf(morning_fraction, 0.001))
			if special:
				var tint: Color
				if morning < 0.5:
					tint = night.lerp(sunrise, _smooth(morning * 2.0))
				else:
					tint = sunrise.lerp(daylight, _smooth((morning - 0.5) * 2.0))
				return {"colour": tint, "darkness": lerpf(1.0, 0.0, morning)}
			var morning_colour := _smooth(progress / maxf(morning_colour_fraction, 0.001))
			return {"colour": sunrise.lerp(daylight, morning_colour), "darkness": lerpf(0.35, 0.0, morning)}
		if progress >= 1.0 - dusk_colour_fraction:
			var sunset := _smooth((progress - (1.0 - dusk_fraction)) / maxf(dusk_fraction, 0.001))
			var sunset_colour := _smooth((progress - (1.0 - dusk_colour_fraction)) / maxf(dusk_colour_fraction, 0.001))
			return {"colour": daylight.lerp(dusk, sunset_colour), "darkness": lerpf(0.0, 0.35, sunset)}
		return {"colour": daylight, "darkness": 0.0}

	var night_progress := clampf((elapsed - night_start) / maxf(nighttime_length, 0.001), 0.0, 1.0)
	if night_progress < evening_fraction:
		var evening := _smooth(night_progress / maxf(evening_fraction, 0.001))
		return {"colour": dusk.lerp(night, evening), "darkness": lerpf(0.35, 1.0, evening)}
	var late_night := _smooth((night_progress - evening_fraction) / maxf(1.0 - evening_fraction, 0.001))
	return {"colour": night.darkened(late_night * late_night_darkening), "darkness": 1.0}


# SNOW PROGRESSION
# Ground accumulation and falling snow are deliberately separate.
func _get_snow_weather() -> Dictionary:
	if day_manager.is_epilogue:
		return {"strength": 0.0, "weather_mix": 0.0, "blizzard": 0.0}

	var calendar := day_manager.get_calendar()
	var ground_snow := int(day_manager.get_world_stats().get_value_of(Stats.SNOW_AMOUNT))
	var next_config := calendar.get_day(day_manager.current_day + 1)
	var elapsed := day_manager.get_elapsed_time()
	var opening := day_manager.opening_night_duration
	var normal := day_manager.get_normal_duration(0.001)
	var daylight_length := day_manager.get_daylight_duration(0.001)
	var nighttime_length := normal - daylight_length
	var night_start := opening + daylight_length
	var strength := 0.0
	var weather_mix := 0.0
	var blizzard := 0.0

	if ground_snow >= 2:
		weather_mix = 1.0
		strength = snowfall_strength
		# First blizzard begins only in the evening, never during the opening night.
		if elapsed >= night_start and day_manager.is_night:
			blizzard = _smooth((elapsed - night_start) / maxf(nighttime_length * evening_fraction, 0.001))
	elif ground_snow == 1:
		weather_mix = 1.0
		strength = light_snowfall_strength
	elif next_config != null and next_config.snow_amount >= 1:
		# Start shortly before dusk on the day before the first accumulation.
		var onset_fraction := clampf(1.0 - dusk_fraction - first_snow_before_dusk, 0.0, 1.0)
		var onset := opening + daylight_length * onset_fraction
		var buildup := _smooth((elapsed - onset) / maxf(night_start - onset, 0.001))
		strength = light_snowfall_strength * buildup
		weather_mix = buildup

	return {"strength": strength, "weather_mix": weather_mix, "blizzard": blizzard}


func _smooth(value: float) -> float:
	var p := clampf(value, 0.0, 1.0)
	return p * p * (3.0 - 2.0 * p)

func _setup_hearth_light() -> void:
	hearth_light.global_position = hearth.global_position + hearth_light_offset
	hearth_light.color = hearth_colour
	if hearth_light.texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.30, 0.65, 1.0])
		gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.23), Color(1, 1, 1, 0)])
		var texture := GradientTexture2D.new()
		texture.width = 256
		texture.height = 256
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		hearth_light.texture = texture
	hearth_light.texture_scale = hearth_radius * 2.0 / maxf(float(hearth_light.texture.get_width()), 1.0)
	hearth_light.energy = 0.0
	hearth_light.enabled = false

func _update_hearth(delta: float) -> void:
	var lit := hearth.is_lit()
	var duration := ignition_duration if lit else extinguish_duration
	hearth_visibility = move_toward(hearth_visibility, 1.0 if lit else 0.0, delta / maxf(duration, 0.001))
	hearth_light.enabled = hearth_visibility > 0.0
	var t := animation_time * flicker_speed
	var flicker := sin(t * 2.3) * 0.5 + sin(t * 4.7) * 0.3 + sin(t * 7.1) * 0.2
	var disturbance := get_hearth_disturbance(delta, lit)
	hearth_light.energy = hearth_energy * _smooth(hearth_visibility) * (1.0 + flicker * flicker_strength) * disturbance

	if is_instance_valid(hearth.flames):
		if hearth_flame_base_alpha < 0.0:
			hearth_flame_base_alpha = hearth.flames.self_modulate.a

		hearth.flames.self_modulate.a = hearth_flame_base_alpha * disturbance


func get_hearth_disturbance(delta: float, lit: bool) -> float:
	var sanity_manager := hearth.sanity_manager
	var intensity := 0.0

	if (
		lit
		and is_instance_valid(sanity_manager)
		and day_manager.current_day >= hearth_hallucination_day
		and not day_manager.is_epilogue
		and day_manager.timer_running
		and warmth_manager.current_location == WarmthManager.Location.COTTAGE
	):
		intensity = clampf(
			(hearth_hallucination_threshold - sanity_manager.get_sanity_ratio())
			/ maxf(hearth_hallucination_threshold, 0.001),
			0.0,
			1.0
		)

	if intensity <= 0.0:
		hearth_disturbance_remaining = 0.0
		hearth_disturbance_wait = -1.0
		return 1.0

	if hearth_disturbance_remaining > 0.0:
		hearth_disturbance_remaining = maxf(0.0, hearth_disturbance_remaining - delta)

		var progress := 1.0 - hearth_disturbance_remaining / maxf(hearth_hallucination_duration, 0.001)
		var envelope := smoothstep(0.0, 0.06, progress) * (
			1.0 - smoothstep(0.94, 1.0, progress)
		)

		var pulse := 0.95 + sin(progress * TAU * 2.0) * 0.05
		var strength := pow(intensity, 0.30)

		return 1.0 - envelope * pulse * strength * maximum_hearth_dim

	if hearth_disturbance_wait < 0.0:
		hearth_disturbance_wait = lerpf(
			hearth_hallucination_interval,
			critical_hearth_interval,
			intensity
		) * randf_range(0.8, 1.2)

	hearth_disturbance_wait -= delta

	if hearth_disturbance_wait <= 0.0:
		hearth_disturbance_remaining = hearth_hallucination_duration
		hearth_disturbance_wait = -1.0

	return 1.0


func _update_fog(outdoors: bool, weather: Dictionary, darkness: float, weight: float) -> void:
	if fog_material == null or outdoor_visibility == null:
		return
	if not outdoors:
		outdoor_visibility.hide()
		fog_amount = 0.0
		snow_amount = 0.0
		blizzard_amount = 0.0
		return
	var weather_mix := float(weather["weather_mix"])
	var target_amount := lerpf(clear_night_fog * darkness, lerpf(snowy_day_fog, snowy_night_fog, darkness), weather_mix)
	var target_radius := lerpf(clear_night_radius, lerpf(snowy_day_radius, snowy_night_radius, darkness), weather_mix)
	fog_amount = lerpf(fog_amount, target_amount, weight)
	fog_radius = lerpf(fog_radius, target_radius, weight)
	snow_amount = lerpf(snow_amount, float(weather["strength"]), weight)
	blizzard_amount = lerpf(blizzard_amount, float(weather["blizzard"]), weight)
	fog_colour = fog_colour.lerp(day_fog_colour.lerp(night_fog_colour, darkness), weight)
	var player := warmth_manager.get_parent() as Node2D
	if player == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var player_uv := player.get_global_transform_with_canvas().origin / viewport_size
	fog_material.set_shader_parameter("player_uv", player_uv)
	fog_material.set_shader_parameter("screen_size", viewport_size)
	fog_material.set_shader_parameter("fog_colour", fog_colour)
	fog_material.set_shader_parameter("fog_strength", fog_amount)
	fog_material.set_shader_parameter("visibility_radius", fog_radius)
	fog_material.set_shader_parameter("fog_feather", fog_feather)
	fog_material.set_shader_parameter("snow_strength", snow_amount)
	fog_material.set_shader_parameter("night_amount", darkness)
	fog_material.set_shader_parameter("blizzard_amount", blizzard_amount)
	fog_material.set_shader_parameter("weather_time", animation_time)
	outdoor_visibility.visible = fog_amount > 0.001 or snow_amount > 0.001

func _update_sunlight_dust(delta: float) -> void:
	var indoors := (
		warmth_manager.current_location
		== WarmthManager.Location.COTTAGE
	)

	var active := (
		indoors
		and day_manager.current_day >= 1
		and day_manager.get_calendar().get_winter_day(day_manager.current_day) <= last_cozy_day
		and not day_manager.is_night
	)

	var duration := sunlight_fade_in if active else sunlight_fade_out

	sunlight_visibility = move_toward(
		sunlight_visibility,
		1.0 if active else 0.0,
		delta / maxf(duration, 0.001)
	)

	if not indoors:
		sunlight_visibility = 0.0

	for particles in sunlight_dust:
		if is_instance_valid(particles):
			particles.visible = indoors
			particles.emitting = active

	for ray in sunlight_rays:
		if not is_instance_valid(ray):
			continue

		ray.visible = indoors

		var material := ray.material as ShaderMaterial

		if material != null:
			material.set_shader_parameter(
				"ray_visibility",
				smoothstep(0.0, 1.0, sunlight_visibility)
			)
