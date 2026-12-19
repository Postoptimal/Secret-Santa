extends Node
class_name SanityVisuals

@export_group("References")
@export var sanity_manager: SanityManager
@export var sprites: Array[Node2D] = []
@export var camera: Camera2D
@export var tendril_overlay: ColorRect

@export_group("Sanity")
@export_range(0.0, 1.0) var distortion_threshold := 0.75
@export_range(0.1, 4.0) var distortion_curve := 1.8
@export var transition_speed := 1.5

@export_group("Distortion")
@export var vertical_stretch := 0.08
@export var horizontal_stretch := 0.045
@export var sway_amount := 0.7
@export var movement_speed := 0.5

@export_group("Tendrils")
@export_range(0.0, 1.0) var tendril_start_threshold := 0.90
@export_range(0.0, 1.0) var tendril_full_threshold := 0.20
@export_range(0.1, 4.0) var tendril_curve := 0.65
@export_range(0.0, 1.0) var tendril_opacity := 1.0
@export var tendril_animation_speed := 0.7

@export_group("Camera Zoom")
@export_range(0.0, 1.0) var zoom_start_threshold := 0.75
@export_range(0.0, 1.0) var zoom_full_threshold := 0.10
@export_range(0.1, 4.0) var zoom_curve := 1.2
@export_range(1.0, 2.0, 0.05) var maximum_zoom_multiplier := 1.10

@export_group("Sanity Loss Feedback")
@export var minimum_pulse_loss := 0.015
@export var full_pulse_loss := 0.15
@export var minimum_pulse_strength := 0.5
@export var loss_intensity_boost := 0.28
@export var pulse_recovery_speed := 3.0

@export_group("Sanity Recovery Feedback")
@export var minimum_pulse_gain := 0.01
@export var full_pulse_gain := 0.10
@export var minimum_recovery_strength := 0.4
@export_range(0.0, 1.0) var recovery_intensity_reduction := 0.45
@export var recovery_pulse_decay := 1.8

const DISTORTION_SHADER = preload(
	"res://Shaders/Characters/sanity_distortion.gdshader"
)

var sprite_materials: Dictionary = {}

var distortion := 0.0
var tendril_intensity := 0.0
var zoom_strength := 0.0
var animation_time := 0.0

var base_camera_zoom := Vector2.ONE
var previous_sanity_ratio := 1.0

var loss_pulse := 0.0
var recovery_pulse := 0.0


func _ready() -> void:
	if sanity_manager == null:
		push_warning("[SANITY VISUALS] SanityManager not assigned.")
		set_process(false)
		return

	for sprite in sprites:
		_setup_sprite(sprite)

	if sprite_materials.is_empty():
		push_warning("[SANITY VISUALS] No valid sprites assigned.")

	if is_instance_valid(camera):
		base_camera_zoom = camera.zoom

	previous_sanity_ratio = _get_sanity_ratio()

	distortion = _get_target_distortion()
	tendril_intensity = _get_target_tendril_intensity()
	zoom_strength = _get_target_zoom_strength()

	_update_visuals()


func _process(delta: float) -> void:
	animation_time += delta

	_update_sanity_pulses(delta)

	var weight := 1.0 - exp(-transition_speed * delta)

	distortion = _smooth_effect(
		distortion,
		_get_target_distortion(),
		weight
	)

	tendril_intensity = _smooth_effect(
		tendril_intensity,
		_get_target_tendril_intensity(),
		weight
	)

	zoom_strength = _smooth_effect(
		zoom_strength,
		_get_target_zoom_strength(),
		weight
	)

	_update_visuals()


func _smooth_effect(
	current: float,
	target: float,
	weight: float
) -> float:
	var result := lerpf(current, target, weight)

	if target == 0.0 and result < 0.001:
		return 0.0

	return result


func _decay_pulse(
	pulse: float,
	speed: float,
	delta: float
) -> float:
	var result := pulse * exp(-speed * delta)

	if result < 0.001:
		return 0.0

	return result


func _update_sanity_pulses(delta: float) -> void:
	var sanity_ratio := _get_sanity_ratio()
	var change := sanity_ratio - previous_sanity_ratio

	previous_sanity_ratio = sanity_ratio

	loss_pulse = _decay_pulse(
		loss_pulse,
		pulse_recovery_speed,
		delta
	)

	recovery_pulse = _decay_pulse(
		recovery_pulse,
		recovery_pulse_decay,
		delta
	)

	if -change >= minimum_pulse_loss:
		var strength := clampf(
			-change / maxf(full_pulse_loss, 0.001),
			minimum_pulse_strength,
			1.0
		)

		loss_pulse = maxf(loss_pulse, strength)
		recovery_pulse = 0.0

	elif change >= minimum_pulse_gain:
		var strength := clampf(
			change / maxf(full_pulse_gain, 0.001),
			minimum_recovery_strength,
			1.0
		)

		recovery_pulse = maxf(recovery_pulse, strength)
		loss_pulse = 0.0


func _get_sanity_ratio() -> float:
	return clampf(
		sanity_manager.get_sanity_ratio(),
		0.0,
		1.0
	)


func _get_threshold_amount(
	start_threshold: float,
	full_threshold: float,
	curve: float
) -> float:
	var amount := clampf(
		(start_threshold - _get_sanity_ratio())
		/ maxf(start_threshold - full_threshold, 0.001),
		0.0,
		1.0
	)

	return pow(amount, curve)


func _get_target_distortion() -> float:
	return _get_threshold_amount(
		distortion_threshold,
		0.0,
		distortion_curve
	)


func _get_target_tendril_intensity() -> float:
	return _get_threshold_amount(
		tendril_start_threshold,
		tendril_full_threshold,
		tendril_curve
	)


func _get_target_zoom_strength() -> float:
	return _get_threshold_amount(
		zoom_start_threshold,
		zoom_full_threshold,
		zoom_curve
	)


func _setup_sprite(sprite: Node2D) -> void:
	if not is_instance_valid(sprite):
		return

	if not sprite is Sprite2D and not sprite is AnimatedSprite2D:
		return

	var shader_material := ShaderMaterial.new()

	shader_material.shader = DISTORTION_SHADER

	sprite.use_parent_material = false
	sprite.material = shader_material

	sprite_materials[sprite] = shader_material


func _update_visuals() -> void:
	_update_sprite_distortion()
	_update_tendrils()
	_update_camera_zoom()


func _update_sprite_distortion() -> void:
	for sprite in sprite_materials:
		if not is_instance_valid(sprite):
			continue

		var shader_material: ShaderMaterial = sprite_materials[sprite]
		var bounds := _get_sprite_bounds(sprite)

		shader_material.set_shader_parameter("distortion", distortion)
		shader_material.set_shader_parameter("distortion_time", animation_time)
		shader_material.set_shader_parameter("sprite_height", bounds.size.y)
		shader_material.set_shader_parameter("sprite_bottom", bounds.end.y)
		shader_material.set_shader_parameter("sprite_center_x", bounds.get_center().x)
		shader_material.set_shader_parameter("vertical_stretch", vertical_stretch)
		shader_material.set_shader_parameter("horizontal_stretch", horizontal_stretch)
		shader_material.set_shader_parameter("sway_amount", sway_amount)
		shader_material.set_shader_parameter("movement_speed", movement_speed)


func _update_tendrils() -> void:
	if not is_instance_valid(tendril_overlay):
		return

	var shader_material := tendril_overlay.material as ShaderMaterial

	if shader_material == null:
		return

	var visible_intensity := clampf(
		tendril_intensity + loss_pulse * loss_intensity_boost,
		0.0,
		1.0
	)

	visible_intensity *= (
		1.0 - recovery_pulse * recovery_intensity_reduction
	)

	tendril_overlay.visible = visible_intensity > 0.0

	shader_material.set_shader_parameter("intensity", visible_intensity)
	shader_material.set_shader_parameter("opacity", tendril_opacity)
	shader_material.set_shader_parameter("time", animation_time * tendril_animation_speed)
	shader_material.set_shader_parameter("loss_pulse", loss_pulse)


func _update_camera_zoom() -> void:
	if not is_instance_valid(camera):
		return

	var multiplier := lerpf(
		1.0,
		maximum_zoom_multiplier,
		zoom_strength
	)

	camera.zoom = base_camera_zoom * multiplier


func _get_sprite_bounds(sprite: Node2D) -> Rect2:
	if sprite is Sprite2D:
		return sprite.get_rect()

	if sprite is AnimatedSprite2D:
		var frames: SpriteFrames = sprite.sprite_frames

		if frames == null:
			return Rect2(-16, -16, 32, 32)

		if not frames.has_animation(sprite.animation):
			return Rect2(-16, -16, 32, 32)

		if sprite.frame >= frames.get_frame_count(sprite.animation):
			return Rect2(-16, -16, 32, 32)

		var texture := frames.get_frame_texture(
			sprite.animation,
			sprite.frame
		)

		if texture == null:
			return Rect2(-16, -16, 32, 32)

		var dimensions := texture.get_size()
		var origin: Vector2 = sprite.offset

		if sprite.centered:
			origin -= dimensions * 0.5

		return Rect2(origin, dimensions)

	return Rect2(-16, -16, 32, 32)
