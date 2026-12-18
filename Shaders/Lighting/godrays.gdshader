shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 ray_colour : source_color = vec4(1.0, 0.83, 0.56, 1.0);

uniform float opacity : hint_range(0.0, 1.0) = 0.15;
uniform float ray_visibility : hint_range(0.0, 1.0) = 1.0;
uniform float slant : hint_range(-0.5, 0.5) = 0.45;
uniform float start_width = 0.055;
uniform float end_width = 0.24;
uniform vec2 pixel_grid = vec2(64.0, 64.0);

void fragment() {
	vec2 p = (floor(UV * pixel_grid) + 0.5) / pixel_grid;

	float center = 0.5 + slant * (p.y - 0.5);
	float width = mix(start_width, end_width, p.y);
	float distance_from_center = abs(p.x - center) / width;

	float beam = 1.0 - smoothstep(
		0.75, 1.0, distance_from_center
	);

	float core = 1.0 - smoothstep(
		0.0, 0.35, distance_from_center
	);

	float fade = pow(1.0 - p.y, 0.8);
	float strength = beam * fade * (0.65 + core * 0.35);

	float intensity = strength * opacity * ray_visibility;

	COLOR = vec4(ray_colour.rgb * intensity, 1.0);
}
