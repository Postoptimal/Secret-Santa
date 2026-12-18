extends PointLight2D

@export var radius := 28.0
@export_range(0.0, 0.5) var flicker_strength := 0.12
@export var flicker_speed := 3.0

var base_energy: float
var time := randf_range(0.0, TAU)


func _ready() -> void:
	base_energy = energy

	if texture == null:
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([
			Color.WHITE,
			Color(1, 1, 1, 0)
		])

		var light_texture := GradientTexture2D.new()
		light_texture.width = 64
		light_texture.height = 64
		light_texture.gradient = gradient
		light_texture.fill = GradientTexture2D.FILL_RADIAL
		light_texture.fill_from = Vector2(0.5, 0.5)
		light_texture.fill_to = Vector2(1.0, 0.5)

		texture = light_texture

	texture_scale = radius * 2.0 / texture.get_width()


func _process(delta: float) -> void:
	time += delta * flicker_speed

	var flicker := (
		sin(time * 2.3) * 0.5
		+ sin(time * 4.7) * 0.3
		+ sin(time * 7.1) * 0.2
	)

	energy = base_energy * (1.0 + flicker * flicker_strength)
