extends ColorRect

@export_group("References")
@export var warmth_manager: WarmthManager

@export_group("Warmth")
@export_range(0.0, 1.0) var cold_threshold := 0.90
@export_range(0.1, 4.0) var cold_curve := 0.60
@export var transition_speed := 2.0

@export_group("Visual Effects")
@export_range(0.0, 1.0) var cold_tint_strength := 0.35
@export_range(0.0, 1.0) var frost_strength := 0.60
@export_range(0.0, 1.0) var frost_spread := 0.75
@export_range(1.0, 10.0) var frost_detail := 3.0

@export var cold_colour := Color("#8cb8ff")
@export var frost_colour := Color("#c7e0fa")

var shader_material: ShaderMaterial
var cold_amount := 0.0


func _ready() -> void:
	if warmth_manager == null:
		push_warning("[WARMTH EFFECT] WarmthManager not assigned.")
		hide()
		set_process(false)
		return

	if not material is ShaderMaterial:
		push_warning("[WARMTH EFFECT] ShaderMaterial not assigned.")
		hide()
		set_process(false)
		return

	shader_material = material.duplicate() as ShaderMaterial
	material = shader_material

	cold_amount = _get_target_cold()

	_update_shader()


func _process(delta: float) -> void:
	var target := _get_target_cold()

	var weight := 1.0 - exp(
		-transition_speed * delta
	)

	cold_amount = lerpf(
		cold_amount,
		target,
		weight
	)

	if target == 0.0 and cold_amount < 0.001:
		cold_amount = 0.0

	_update_shader()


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


func _update_shader() -> void:
	shader_material.set_shader_parameter(
		"cold_amount", cold_amount
	)

	shader_material.set_shader_parameter(
		"cold_tint_strength", cold_tint_strength
	)

	shader_material.set_shader_parameter(
		"frost_strength", frost_strength
	)

	shader_material.set_shader_parameter(
		"frost_spread", frost_spread
	)

	shader_material.set_shader_parameter(
		"frost_detail", frost_detail
	)

	shader_material.set_shader_parameter(
		"cold_colour", cold_colour
	)

	shader_material.set_shader_parameter(
		"frost_colour", frost_colour
	)
