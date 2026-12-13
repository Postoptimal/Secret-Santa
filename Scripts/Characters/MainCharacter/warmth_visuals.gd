extends Node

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

var cold_amount := 0.0


func _ready() -> void:
	if warmth_manager == null:
		push_warning("[WARMTH VISUALS] WarmthManager not assigned.")
		set_process(false)
		return

	if sprites.is_empty():
		push_warning("[WARMTH VISUALS] No sprites assigned.")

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
