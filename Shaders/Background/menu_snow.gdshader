shader_type canvas_item;

uniform vec4 snow_colour : source_color = vec4(1.0);
uniform vec4 outline_colour : source_color = vec4(0.10, 0.14, 0.18, 1.0);

uniform float storm : hint_range(0.0, 1.0) = 0.0;
uniform float wind_strength = 0.65;
uniform float speed_multiplier = 1.0;
uniform float flake_size = 1.0;
uniform float outline_width = 0.45;

float random_value(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 snow_layer(
	vec2 position,
	float spacing,
	float speed,
	float radius
) {
	vec2 direction = vec2(wind_strength, 1.0);

	position -= direction * speed * speed_multiplier * TIME;

	vec2 cell = floor(position / spacing);
	vec2 local = fract(position / spacing) * spacing;

	vec2 centre = vec2(
		random_value(cell),
		random_value(cell + vec2(19.0, 37.0))
	);

	centre = mix(vec2(0.2), vec2(0.8), centre) * spacing;

	vec2 offset = local - centre;

	float distance_to_flake = length(vec2(
		offset.x - offset.y * wind_strength,
		offset.y * 0.55
	));

	float size = radius * flake_size;

	float core = 1.0 - smoothstep(
		size,
		size + 0.6,
		distance_to_flake
	);

	float outline = 1.0 - smoothstep(
		size + outline_width,
		size + outline_width + 0.6,
		distance_to_flake
	);

	float seed = random_value(cell + vec2(41.0, 83.0));

	float density = smoothstep(
		seed - 0.12,
		seed + 0.12,
		storm
	);

	return vec2(core, outline) * density;
}

void fragment() {
	vec2 position = UV * vec2(640.0, 360.0);

	vec2 snow = vec2(0.0);

	// Distant snow.
	snow += snow_layer(
		position,
		15.0, 30.0, 0.65
	) * 0.45;

	// Middle-distance snow.
	snow += snow_layer(
		position + vec2(13.0, 27.0),
		23.0, 55.0, 0.9
	) * 0.75;

	// Foreground snow.
	snow += snow_layer(
		position + vec2(37.0, 61.0),
		36.0, 90.0, 1.3
	);

	float visibility = min(storm * 2.5, 1.0);

	float core = clamp(snow.x, 0.0, 1.0);
	float outer = clamp(snow.y, 0.0, 1.0);

	float core_ratio = core / max(outer, 0.0001);

	vec3 final_colour = mix(
		outline_colour.rgb,
		snow_colour.rgb,
		clamp(core_ratio, 0.0, 1.0)
	);

	COLOR = vec4(final_colour, outer * visibility);
}