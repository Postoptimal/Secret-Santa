shader_type canvas_item;
render_mode unshaded;

uniform vec2 player_uv = vec2(0.5);
uniform vec2 screen_size = vec2(640.0, 360.0);
uniform vec4 fog_colour : source_color = vec4(0.05, 0.08, 0.14, 1.0);
uniform float fog_strength = 0.0;
uniform float visibility_radius = 100.0;
uniform float fog_feather = 24.0;
uniform float snow_strength = 0.0;
uniform float night_amount = 0.0;
uniform float weather_time = 0.0;
uniform float blizzard_amount : hint_range(0.0, 1.0) = 0.0;
uniform float night_blizzard_strength : hint_range(0.0, 2.0) = 1.4;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float flakes(vec2 p, float spacing, float speed, float radius, float wind, float density) {
	p -= vec2(wind, 1.0) * speed * weather_time;
	vec2 cell = floor(p / spacing);
	vec2 centre = mix(vec2(0.2), vec2(0.8), vec2(hash(cell), hash(cell + vec2(17.0))));
	vec2 offset = (fract(p / spacing) - centre) * spacing;
	float d = length(vec2(offset.x - offset.y * wind * 0.8, offset.y * 0.65));
	float flake = 1.0 - smoothstep(radius, radius + 0.65, d);
	float seed = hash(cell + vec2(41.0));
	float presence = smoothstep(seed - 0.1, seed + 0.1, density);
	return flake * presence;
}

void fragment() {
	vec2 p = UV * screen_size;
	float d = length((UV - player_uv) * screen_size);
	float mist = smoothstep(visibility_radius, visibility_radius + max(fog_feather, 1.0), d) * fog_strength;

	// Ordinary snowfall, including the first light snow.
	float snow = flakes(p, 18.0, 35.0, 0.7, 0.75, snow_strength) * 0.35;
	snow += flakes(p + vec2(11.0, 23.0), 30.0, 75.0, 1.15, 0.75, snow_strength) * 0.65;
	snow *= snow_strength * 0.8;

	// Only the controller can enable the additional blizzard layers.
	float heavy_snow = 0.0;
	if (blizzard_amount > 0.0) {
		heavy_snow += flakes(p + vec2(31.0, 17.0), 10.0, 65.0, 0.8, 1.1, snow_strength) * 0.45;
		heavy_snow += flakes(p + vec2(73.0, 41.0), 17.0, 125.0, 1.2, 1.5, snow_strength) * 0.65;
		heavy_snow += flakes(p + vec2(103.0, 67.0), 25.0, 180.0, 1.8, 1.8, snow_strength) * 0.85;
		float gust = 0.85 + sin(weather_time * 0.7) * 0.10 + sin(weather_time * 1.9) * 0.05;
		heavy_snow *= blizzard_amount * snow_strength * night_blizzard_strength * gust;
	}
	snow = clamp(snow + heavy_snow, 0.0, 1.0);
	vec3 snow_colour = mix(vec3(0.95, 0.97, 1.0), vec3(0.58, 0.67, 0.82), night_amount);
	float alpha = snow + mist * (1.0 - snow);
	vec3 rgb = (snow_colour * snow + fog_colour.rgb * mist * (1.0 - snow)) / max(alpha, 0.0001);
	COLOR = vec4(rgb, alpha);
}
