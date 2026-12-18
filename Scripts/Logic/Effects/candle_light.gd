extends RefCounted
class_name CandleLight


static func configure(light: PointLight2D, colour: Color, radius: float, intensity: float, offset: Vector2) -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color("#FFFFFFFF"))
	gradient.set_color(1, Color("#FFFFFF00"))
	gradient.add_point(0.30, Color("#FFFFFFCC"))
	gradient.add_point(0.65, Color("#FFFFFF3B"))

	var texture := GradientTexture2D.new()
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.gradient = gradient

	light.texture = texture
	light.texture_scale = radius / 32.0
	light.color = colour
	light.energy = intensity
	light.position = offset
	light.blend_mode = Light2D.BLEND_MODE_ADD
	light.shadow_enabled = false
