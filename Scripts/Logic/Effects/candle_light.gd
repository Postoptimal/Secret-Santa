extends PointLight2D
class_name CandleLight

@export var day_manager: DayManager
@export var last_candle_day := 5

@export var radius := 28.0
@export_range(0.0, 0.5) var flicker_strength := 0.12
@export var flicker_speed := 3.0

var base_energy: float
var time := randf_range(0.0, TAU)


func _ready() -> void:
	base_energy = energy

	if texture == null:
		texture = create_light_texture()

	texture_scale = radius * 2.0 / texture.get_width()
	enabled = false


func _process(delta: float) -> void:
	enabled = (
		is_instance_valid(day_manager)
		and day_manager.current_day <= last_candle_day
	)

	if not enabled:
		return

	time += delta * flicker_speed

	var flicker := (
		sin(time * 2.3) * 0.5
		+ sin(time * 4.7) * 0.3
		+ sin(time * 7.1) * 0.2
	)

	energy = base_energy * (1.0 + flicker * flicker_strength)


static func configure(
	light: PointLight2D,
	light_colour: Color,
	light_radius: float,
	light_energy: float,
	light_offset: Vector2 = Vector2.ZERO
) -> void:
	light.texture = create_light_texture()
	light.texture_scale = light_radius * 2.0 / light.texture.get_width()
	light.color = light_colour
	light.energy = light_energy
	light.position = light_offset
	light.blend_mode = Light2D.BLEND_MODE_ADD
	light.shadow_enabled = false


static func create_light_texture() -> GradientTexture2D:
	var gradient := Gradient.new()

	gradient.offsets = PackedFloat32Array([
		0.0, 0.30, 0.65, 1.0
	])

	gradient.colors = PackedColorArray([
		Color.WHITE,
		Color("#FFFFFFCC"),
		Color("#FFFFFF3B"),
		Color("#FFFFFF00")
	])

	var light_texture := GradientTexture2D.new()
	light_texture.width = 64
	light_texture.height = 64
	light_texture.gradient = gradient
	light_texture.fill = GradientTexture2D.FILL_RADIAL
	light_texture.fill_from = Vector2(0.5, 0.5)
	light_texture.fill_to = Vector2(1.0, 0.5)

	return light_texture
