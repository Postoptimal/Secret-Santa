shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_disable;

uniform float cold_amount : hint_range(0.0, 1.0) = 0.0;

uniform vec4 cold_colour : source_color = vec4(0.55, 0.72, 1.0, 1.0);
uniform vec4 frost_colour : source_color = vec4(0.78, 0.88, 0.98, 1.0);

uniform float cold_tint_strength : hint_range(0.0, 1.0) = 0.35;
uniform float frost_strength : hint_range(0.0, 1.0) = 0.60;
uniform float frost_spread : hint_range(0.0, 1.0) = 1.0;
uniform float frost_detail : hint_range(1.0, 10.0) = 3.0;

uniform float frost_density_curve : hint_range(0.5, 5.0) = 1.0;
uniform float fresh_frost_density : hint_range(0.0, 1.0) = 0.70;
uniform float initial_frost_density : hint_range(0.0, 1.0) = 0.20;
uniform float frost_edge_irregularity : hint_range(0.0, 0.5) = 0.20;


float hash(vec2 p) {
	return fract(
		sin(dot(p, vec2(127.1, 311.7)))
		* 43758.5453
	);
}


float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	vec2 weight = local * local * (3.0 - 2.0 * local);

	float a = hash(cell);
	float b = hash(cell + vec2(1.0, 0.0));
	float c = hash(cell + vec2(0.0, 1.0));
	float d = hash(cell + vec2(1.0, 1.0));

	return mix(
		mix(a, b, weight.x),
		mix(c, d, weight.x),
		weight.y
	);
}


float frost_noise(vec2 p) {
	float result = 0.0;

	result += noise(p) * 0.50;
	result += noise(p * 2.0) * 0.25;
	result += noise(p * 4.0) * 0.15;
	result += noise(p * 8.0) * 0.10;

	return result;
}


void fragment() {
	vec3 original = texture(
		screen_texture,
		SCREEN_UV
	).rgb;

	float cold = clamp(cold_amount, 0.0, 1.0);

	vec2 resolution = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 pixel = floor(SCREEN_UV * resolution);
	vec2 uv = (pixel + 0.5) / resolution;

	vec3 chilled = original * cold_colour.rgb;

	vec3 final_colour = mix(
		original,
		chilled,
		cold * cold_tint_strength
	);

	vec2 centred = (uv - vec2(0.5)) * resolution;

	float maximum_radius = length(resolution * 0.5);

	float radial_distance = clamp(
		length(centred) / max(maximum_radius, 1.0),
		0.0,
		1.0
	);

	float edge_depth = 1.0 - radial_distance;

	float growth = pow(cold, 1.6);

	float density = mix(
		initial_frost_density,
		1.0,
		pow(cold, frost_density_curve)
	);

	density *= smoothstep(
		0.0,
		0.12,
		cold
	);

	vec2 frost_position = (
		pixel / max(resolution.y, 1.0)
		* 35.0
		* frost_detail
	);

	float organic_pattern = frost_noise(
		frost_position
	);

	float fine_pattern = noise(
		frost_position * 3.0
	);

	float crystal_pattern = noise(vec2(
		frost_position.x * 0.6
			+ frost_position.y * 1.4,
		frost_position.y * 3.5
			- frost_position.x * 1.2
	));

	float irregularity = (
		organic_pattern - 0.5
	) * frost_edge_irregularity;

	float boundary_variation = (
		4.0 * edge_depth * (1.0 - edge_depth)
	);

	float arrival = clamp(
		edge_depth
		+ irregularity * boundary_variation,
		0.0,
		1.0
	);

	float progress = growth * frost_spread;

	float frost_mask = smoothstep(
		arrival * 0.96,
		arrival * 0.96 + 0.04,
		progress
	);

	float maturity = clamp(
		(progress - arrival * 0.96)
		/ max(1.0 - arrival * 0.96, 0.04),
		0.0,
		1.0
	);

	float local_density = mix(
		fresh_frost_density,
		1.0,
		maturity
	);

	float crystal = mix(
		fine_pattern,
		crystal_pattern,
		0.65
	);

	float frost_opacity = frost_mask
		* mix(0.35, 1.0, crystal)
		* frost_strength
		* density
		* local_density;

	vec3 ice = frost_colour.rgb
		* mix(0.65, 1.0, crystal);

	final_colour = mix(
		final_colour,
		ice,
		clamp(frost_opacity, 0.0, 1.0)
	);

	COLOR = vec4(final_colour, 1.0);
}