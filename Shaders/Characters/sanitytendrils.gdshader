
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_disable;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float time = 0.0;

uniform float pixel_size : hint_range(1.0, 6.0) = 2.0;
uniform float maximum_reach : hint_range(0.0, 100.0) = 65.0;
uniform float distortion_reach : hint_range(0.0, 150.0) = 75.0;
uniform float distortion_strength : hint_range(0.0, 100.0) = 40.0;
uniform float movement_speed : hint_range(0.0, 3.0) = 0.5;
uniform float smear_brightness : hint_range(0.0, 1.0) = 0.50;

uniform float black_core : hint_range(0.0, 1.0) = 0.42;
uniform float darkness_curve : hint_range(0.1, 4.0) = 0.60;
uniform float resting_mass_opacity : hint_range(0.0, 1.0) = 0.65;

uniform float warp_extension : hint_range(1.0, 2.0) = 1.60;
uniform float warp_frequency : hint_range(0.01, 0.3) = 0.085;
uniform float warp_movement : hint_range(0.0, 5.0) = 2.5;
uniform float sideways_strength : hint_range(0.0, 2.0) = 1.0;
uniform float corner_blend_width : hint_range(1.0, 100.0) = 36.0;

uniform float loss_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_warp_boost : hint_range(0.0, 2.0) = 0.6;
uniform vec4 pulse_colour : source_color = vec4(1.0);
uniform float pulse_colour_strength : hint_range(0.0, 1.0) = 0.25;
uniform float pulse_colour_curve : hint_range(0.1, 4.0) = 1.0;


float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}


float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	vec2 weight = local * local * (3.0 - 2.0 * local);

	float a = hash(cell);
	float b = hash(cell + vec2(1.0, 0.0));
	float c = hash(cell + vec2(0.0, 1.0));
	float d = hash(cell + vec2(1.0, 1.0));

	return mix(mix(a, b, weight.x), mix(c, d, weight.x), weight.y);
}


vec3 edge_effect(
	float depth,
	float along,
	vec2 inward,
	float seed,
	float strength,
	float t,
	float block_size
) {
	vec2 tangent = vec2(-inward.y, inward.x);

	float broad_noise = noise(vec2(along * 0.035 + seed, t * 0.25));
	float row_noise = noise(vec2(along * 0.18 + seed, t * 0.55));
	float fine_noise = noise(vec2(along * 0.45 + seed, t * 0.85));

	float mass_shape =
		broad_noise * 0.55 +
		row_noise * 0.30 +
		fine_noise * 0.15;

	float reach = maximum_reach * strength * mix(0.15, 1.0, mass_shape);
	float warp_width = max(distortion_reach * strength, 0.001);

	float darkness_mask = 1.0 - smoothstep(
		reach, reach + warp_width, depth
	);

	float warp_mask = 1.0 - smoothstep(
		reach + warp_width * 0.35,
		reach + warp_width * warp_extension,
		depth
	);

	float wave_a = sin(
		along * warp_frequency +
		depth * 0.045 +
		t * warp_movement + seed
	);

	float wave_b = sin(
		along * warp_frequency * 1.7 -
		depth * 0.08 -
		t * warp_movement * 0.7
	);

	float fluid_noise = noise(vec2(
		along * 0.045 + t * 0.3,
		depth * 0.055 - t * 0.4 + seed
	));

	float pulse_multiplier = 1.0 + loss_pulse * pulse_warp_boost;

	float pull = distortion_strength * pulse_multiplier * strength * warp_mask
		* (0.45 + wave_a * 0.45 + wave_b * 0.25 + fluid_noise * 0.35);

	float sideways = distortion_strength * pulse_multiplier * sideways_strength
		* strength * warp_mask
		* (wave_b * 0.65 + (fine_noise - 0.5) * 0.7);

	vec2 displacement = inward * pull + tangent * sideways;

	float core_width = max(reach * black_core, block_size);
	float darkness_end = max(reach + warp_width * 0.65, core_width + block_size);

	float darkness = pow(
		1.0 - smoothstep(core_width, darkness_end, depth),
		darkness_curve
	);

	float brightness = mix(1.0, smear_brightness, darkness_mask);

	float darkening = mix(
		1.0,
		brightness * (1.0 - darkness),
		max(darkness, darkness_mask)
	);

	return vec3(displacement, darkening);
}


vec3 combined_edges(
	vec2 pixel,
	vec2 dimensions,
	float strength,
	float t,
	float block_size
) {
	vec4 depths = vec4(
		pixel.x,
		dimensions.x - pixel.x,
		pixel.y,
		dimensions.y - pixel.y
	);

	float nearest_edge = min(
		min(depths.x, depths.y),
		min(depths.z, depths.w)
	);

	vec4 weights = vec4(1.0) - smoothstep(
		vec4(0.0),
		vec4(corner_blend_width),
		depths - vec4(nearest_edge)
	);

	weights /= max(dot(weights, vec4(1.0)), 0.001);

	vec3 combined = vec3(0.0);

	for (int i = 0; i < 4; i++) {
		if (weights[i] > 0.0) {
			bool vertical_edge = i < 2;
			float direction = i % 2 == 0 ? 1.0 : -1.0;

			vec2 inward = vertical_edge
				? vec2(direction, 0.0)
				: vec2(0.0, direction);

			float along = vertical_edge ? pixel.y : pixel.x;
			float seed = 12.0 + float(i) * 20.0;

			combined += edge_effect(
				depths[i],
				along,
				inward,
				seed,
				strength,
				t,
				block_size
			) * weights[i];
		}
	}

	return combined;
}


vec3 apply_mass_colour(vec3 warped_colour, float darkening) {
	float mass_mask = clamp(1.0 - darkening, 0.0, 1.0);

	float pulse = pow(
		clamp(loss_pulse, 0.0, 1.0),
		pulse_colour_curve
	);

	if (pulse < 0.001) {
		pulse = 0.0;
	}

	vec3 resting_colour = mix(
		warped_colour,
		vec3(0.0),
		mass_mask * resting_mass_opacity
	);

	vec3 pulsing_colour = mix(
		warped_colour,
		pulse_colour.rgb,
		mass_mask * pulse_colour_strength * pulse_colour.a
	);

	return mix(resting_colour, pulsing_colour, pulse);
}


void fragment() {
	float strength = clamp(intensity, 0.0, 1.0);
	float t = time * movement_speed;
	float block_size = max(pixel_size, 1.0);

	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 dimensions = vec2(360.0 * aspect, 360.0);

	vec2 pixel = clamp(
		floor(SCREEN_UV * dimensions / block_size)
			* block_size + block_size * 0.5,
		vec2(0.0),
		dimensions
	);

	vec3 combined = combined_edges(
		pixel, dimensions, strength, t, block_size
	);

	vec2 sample_uv = SCREEN_UV + combined.xy / dimensions;

	sample_uv = vec2(1.0) - abs(mod(sample_uv, vec2(2.0)) - vec2(1.0));

	sample_uv = clamp(
		sample_uv,
		SCREEN_PIXEL_SIZE * 0.5,
		vec2(1.0) - SCREEN_PIXEL_SIZE * 0.5
	);

	vec3 warped_colour = textureLod(screen_texture, sample_uv, 0.0).rgb;
	vec3 final_colour = apply_mass_colour(warped_colour, combined.z);

	float visibility = smoothstep(0.0, 0.12, strength);

	COLOR = vec4(final_colour, opacity * visibility);
}
