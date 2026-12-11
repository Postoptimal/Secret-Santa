extends Node

@export_group("References")
@export var sanity_manager: SanityManager
@export var sprites: Array[Node2D] = []

@export_group("Sanity")
@export_range(0.0, 1.0) var distortion_threshold := 0.75
@export_range(0.1, 4.0) var distortion_curve := 1.8
@export var transition_speed := 1.5

@export_group("Distortion")
@export var vertical_stretch := 0.08
@export var horizontal_stretch := 0.045
@export var sway_amount := 0.7
@export var movement_speed := 0.5

const DISTORTION_SHADER = preload(
	"res://Shaders/Characters/sanity_distortion.gdshader"
)

var sprite_materials: Dictionary = {}
var distortion := 0.0
var animation_time := 0.0


func _ready() -> void:
	if sanity_manager == null:
		push_warning("[SANITY VISUALS] SanityManager not assigned.")
		set_process(false)
		return

	for sprite in sprites:
		_setup_sprite(sprite)

	if sprite_materials.is_empty():
		push_warning("[SANITY VISUALS] No valid sprites assigned.")
		set_process(false)
		return

	distortion = _get_target_distortion()

	_update_visuals()


func _process(delta: float) -> void:
	animation_time += delta

	var target := _get_target_distortion()

	var weight := 1.0 - exp(
		-transition_speed * delta
	)

	distortion = lerpf(
		distortion,
		target,
		weight
	)

	if target == 0.0 and distortion < 0.001:
		distortion = 0.0

	_update_visuals()


func _get_target_distortion() -> float:
	var sanity_ratio := clampf(
		sanity_manager.get_sanity_ratio(),
		0.0,
		1.0
	)

	var amount := clampf(
		(distortion_threshold - sanity_ratio)
		/ maxf(distortion_threshold, 0.001),
		0.0,
		1.0
	)

	return pow(amount, distortion_curve)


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
	for sprite in sprite_materials:
		if not is_instance_valid(sprite):
			continue

		var shader_material: ShaderMaterial = (
			sprite_materials[sprite]
		)

		var bounds := _get_sprite_bounds(sprite)

		shader_material.set_shader_parameter(
			"distortion", distortion
		)

		shader_material.set_shader_parameter(
			"distortion_time", animation_time
		)

		shader_material.set_shader_parameter(
			"sprite_height", bounds.size.y
		)

		shader_material.set_shader_parameter(
			"sprite_bottom", bounds.end.y
		)

		shader_material.set_shader_parameter(
			"sprite_center_x", bounds.get_center().x
		)

		shader_material.set_shader_parameter(
			"vertical_stretch", vertical_stretch
		)

		shader_material.set_shader_parameter(
			"horizontal_stretch", horizontal_stretch
		)

		shader_material.set_shader_parameter(
			"sway_amount", sway_amount
		)

		shader_material.set_shader_parameter(
			"movement_speed", movement_speed
		)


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
