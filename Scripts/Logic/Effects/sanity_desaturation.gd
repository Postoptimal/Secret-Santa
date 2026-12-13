extends ColorRect

@export_group("References")
@export var sanity_manager: SanityManager

@export_group("Desaturation")
@export_range(0.0, 1.0) var sanity_threshold := 0.85
@export_range(0.1, 4.0) var desaturation_curve := 1.35
@export_range(0.0, 1.0) var maximum_desaturation := 0.65
@export var transition_speed := 2.0

var shader_material: ShaderMaterial
var desaturation := 0.0


func _ready() -> void:
	if sanity_manager == null:
		push_warning("[DESATURATION] SanityManager not assigned.")
		hide()
		set_process(false)
		return

	if not material is ShaderMaterial:
		push_warning("[DESATURATION] ShaderMaterial not assigned.")
		hide()
		set_process(false)
		return

	shader_material = material.duplicate() as ShaderMaterial
	material = shader_material

	desaturation = _get_target_desaturation()

	shader_material.set_shader_parameter(
		"desaturation",
		desaturation
	)


func _process(delta: float) -> void:
	var target := _get_target_desaturation()

	var weight := 1.0 - exp(
		-transition_speed * delta
	)

	desaturation = lerpf(
		desaturation,
		target,
		weight
	)

	if target == 0.0 and desaturation < 0.001:
		desaturation = 0.0

	shader_material.set_shader_parameter(
		"desaturation",
		desaturation
	)


func _get_target_desaturation() -> float:
	var sanity_ratio := clampf(
		sanity_manager.get_sanity_ratio(),
		0.0,
		1.0
	)

	var amount := clampf(
		(sanity_threshold - sanity_ratio)
		/ maxf(sanity_threshold, 0.001),
		0.0,
		1.0
	)

	return pow(amount, desaturation_curve) * maximum_desaturation
