extends Node
class_name WarmthVisuals

@export_group("References")
@export var warmth_manager: WarmthManager
@export var sprites: Array[Node2D] = []

@export_group("Cold Progression")
@export_range(0.0, 1.0) var cold_threshold := 0.90
@export_range(0.1, 4.0) var cold_curve := 0.80
@export var transition_speed := 2.0

@export_group("Visual Effects")
@export_range(0.0, 1.0) var tint_strength := 1.0
@export var cold_colour := Color("#B8E0FF")

@export_group("Shivering Thresholds")
@export_range(0.0, 1.0) var chilly_threshold := 0.75
@export_range(0.0, 1.0) var cold_shiver_threshold := 0.50
@export_range(0.0, 1.0) var freezing_threshold := 0.25

@export_group("Shivering Strength")
@export var exposure_strength: float = 0.6
@export var chilly_strength: float = 0.9
@export var cold_strength: float = 1.5
@export var freezing_strength: float = 2.0
@export var shiver_frequency: float = 7.0

@export_group("Shivering Timing")
@export var exposure_interval: float = 4.0
@export var chilly_interval: float = 3.0
@export var cold_interval: float = 1.5
@export var shiver_duration: float = 0.6

var cold_amount := 0.0
var shiver_offset := 0.0
var shiver_time := 0.0
var previous_shiver_level: int = 0
var previously_losing_warmth: bool = false

var cinematic_shiver_remaining := 0.0
var cinematic_shiver_duration := 0.0
var cinematic_shiver_strength := 0.0


func _ready() -> void:
	if warmth_manager == null:
		push_warning(
			"[WARMTH VISUALS] WarmthManager not assigned."
		)

		set_process(false)
		return

	if sprites.is_empty():
		push_warning(
			"[WARMTH VISUALS] No sprites assigned."
		)

	cold_amount = _get_target_cold()


func _process(delta: float) -> void:
	var target := _get_target_cold()
	var weight := 1.0 - exp(-transition_speed * delta)

	cold_amount = lerpf(
		cold_amount,
		target,
		weight
	)

	if target == 0.0 and cold_amount < 0.001:
		cold_amount = 0.0

	update_shivering(delta)
	_update_visuals()


func _get_target_cold() -> float:
	var warmth_ratio := clampf(
		warmth_manager.get_warmth_ratio(),
		0.0,
		1.0
	)

	var amount := clampf(
		(cold_threshold - warmth_ratio)
		/ maxf(cold_threshold, 0.001),
		0.0,
		1.0
	)

	return pow(amount, cold_curve)


func is_losing_warmth() -> bool:
	if warmth_manager.day_manager == null:
		return false

	if not warmth_manager.day_manager.timer_running:
		return false

	return warmth_manager.get_warmth_rate() < 0.0


func get_shiver_level() -> int:
	if warmth_manager.day_manager == null:
		return 0

	if not warmth_manager.day_manager.timer_running:
		return 0

	var ratio := warmth_manager.get_warmth_ratio()

	if ratio <= 0.0:
		return 0

	if ratio <= freezing_threshold:
		return 4

	if ratio <= cold_shiver_threshold:
		return 3

	if ratio <= chilly_threshold:
		return 2

	if is_losing_warmth():
		return 1

	return 0


func play_cinematic_shiver(
	duration: float,
	strength: float
) -> void:
	cinematic_shiver_duration = maxf(
		duration,
		0.01
	)

	cinematic_shiver_remaining = cinematic_shiver_duration

	cinematic_shiver_strength = maxf(
		strength,
		0.0
	)


func update_shivering(delta: float) -> void:
	# Cinematic shivering overrides normal temperature logic.
	if cinematic_shiver_remaining > 0.0:
		cinematic_shiver_remaining = maxf(
			0.0,
			cinematic_shiver_remaining - delta
		)

		var elapsed := (
			cinematic_shiver_duration
			- cinematic_shiver_remaining
		)

		var envelope := sin(
			PI * elapsed / cinematic_shiver_duration
		)

		shiver_offset = sin(
			elapsed * TAU * shiver_frequency
		) * cinematic_shiver_strength * envelope

		if cinematic_shiver_remaining == 0.0:
			shiver_offset = 0.0

		return

	# Regular temperature-based shivering.
	var level := get_shiver_level()
	var losing_warmth := is_losing_warmth()

	if level != previous_shiver_level:
		shiver_time = 0.0

	if losing_warmth and not previously_losing_warmth:
		shiver_time = 0.0

	previous_shiver_level = level
	previously_losing_warmth = losing_warmth

	if level == 0:
		shiver_offset = 0.0
		shiver_time = 0.0
		return

	shiver_time += delta

	var strength: float = 0.0
	var interval: float = 1.0

	match level:
		1:
			strength = exposure_strength
			interval = exposure_interval

		2:
			strength = chilly_strength
			interval = chilly_interval

		3:
			strength = cold_strength
			interval = cold_interval

		4:
			strength = freezing_strength

	if level == 4:
		shiver_offset = sin(
			shiver_time * TAU * shiver_frequency
		) * strength

		return

	var duration := maxf(
		shiver_duration,
		0.01
	)

	var cycle := fposmod(
		shiver_time,
		maxf(interval, duration)
	)

	if cycle >= duration:
		shiver_offset = 0.0
		return

	var envelope := sin(
		PI * cycle / duration
	)

	shiver_offset = sin(
		cycle * TAU * shiver_frequency
	) * strength * envelope


func _update_visuals() -> void:
	for sprite in sprites:
		if not is_instance_valid(sprite):
			continue

		var shader_material := sprite.material as ShaderMaterial

		if shader_material == null:
			continue

		shader_material.set_shader_parameter(
			"cold_amount",
			cold_amount * tint_strength
		)

		shader_material.set_shader_parameter(
			"cold_colour",
			cold_colour
		)

		shader_material.set_shader_parameter(
			"cold_shiver_offset",
			shiver_offset
		)
