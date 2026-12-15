shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_disable;

uniform float corruption : hint_range(0.0, 1.0) = 0.0;
uniform float glitch_time = 0.0;
uniform vec2 mask_size = vec2(96.0, 96.0);

uniform float horizontal_spread : hint_range(0.0, 128.0) = 48.0;
uniform float vertical_spread : hint_range(0.0, 64.0) = 12.0;
uniform float texture_stretch : hint_range(1.0, 32.0) = 12.0;
uniform float movement_speed : hint_range(0.0, 5.0) = 0.4;
uniform float distortion_strength : hint_range(0.0, 32.0) = 14.0;
uniform float smear_brightness : hint_range(0.0, 1.0) = 0.30;

varying vec2 canvas_x_axis;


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


void vertex() {
	vec2 padding = vec2(
		horizontal_spread,
		vertical_spread
	);

	VERTEX += (UV * 2.0 - 1.0) * padding;

	canvas_x_axis = (
		CANVAS_MATRIX
		* MODEL_MATRIX
		* vec4(1.0, 0.0, 0.0, 0.0)
	).xy;
}


void fragment() {
	float intensity = clamp(corruption, 0.0, 1.0);
	float time = glitch_time * movement_speed;

	vec2 padding = vec2(
		horizontal_spread,
		vertical_spread
	);

	vec2 dimensions = mask_size + padding * 2.0;
	vec2 pixel = UV * dimensions - padding;

	bool inside = (
		pixel.x >= 0.0
		&& pixel.x <= mask_size.x
		&& pixel.y >= 0.0
		&& pixel.y <= mask_size.y
	);

	if (intensity <= 0.001) {
		COLOR = vec4(
			0.0,
			0.0,
			0.0,
			inside ? 1.0 : 0.0
		);
	} else {
		float row = floor(pixel.y);

		float row_noise = noise(
			vec2(row * 0.45, time * 0.3)
		);

		float broad_noise = noise(
			vec2(row * 0.07, time * 0.15)
		);

		float displacement = (
			row_noise - 0.5
		) * distortion_strength * intensity;

		float reach = horizontal_spread
			* intensity
			* mix(0.25, 1.0, row_noise);

		float outside_x = max(
			max(-pixel.x, pixel.x - mask_size.x),
			0.0
		);

		float outside_y = max(
			max(-pixel.y, pixel.y - mask_size.y),
			0.0
		);

		float horizontal_mask = 1.0 - smoothstep(
			0.0,
			max(reach, 0.001),
			outside_x
		);

		float vertical_mask = 1.0 - smoothstep(
			0.0,
			max(vertical_spread * intensity, 0.001),
			outside_y
		);

		float stretch = texture_stretch
			* mix(0.5, 1.5, broad_noise);

		float left_source = -2.0 - abs(
			pixel.x / stretch
			+ displacement
		);

		float right_source = mask_size.x + 2.0 + abs(
			(mask_size.x - pixel.x) / stretch
			+ displacement
		);

		vec2 screen_step = canvas_x_axis
			* SCREEN_PIXEL_SIZE;

		vec2 left_uv = SCREEN_UV
			+ screen_step * (left_source - pixel.x);

		vec2 right_uv = SCREEN_UV
			+ screen_step * (right_source - pixel.x);

		bool left_valid = (
			left_uv.x >= 0.0
			&& left_uv.x <= 1.0
			&& left_uv.y >= 0.0
			&& left_uv.y <= 1.0
		);

		bool right_valid = (
			right_uv.x >= 0.0
			&& right_uv.x <= 1.0
			&& right_uv.y >= 0.0
			&& right_uv.y <= 1.0
		);

		vec3 left_colour = vec3(0.0);
		vec3 right_colour = vec3(0.0);

		if (left_valid) {
			left_colour = texture(
				screen_texture,
				left_uv
			).rgb;
		}

		if (right_valid) {
			right_colour = texture(
				screen_texture,
				right_uv
			).rgb;
		}

		float side_blend = smoothstep(
			0.35,
			0.65,
			pixel.x / max(mask_size.x, 1.0)
				+ displacement * 0.01
		);

		vec3 smeared;

		if (!left_valid) {
			smeared = right_colour;
		} else if (!right_valid) {
			smeared = left_colour;
		} else {
			smeared = mix(
				left_colour,
				right_colour,
				side_blend
			);
		}

		float reveal_strength = smoothstep(
			0.0,
			0.22,
			intensity
		);

		float darkness_retention = mix(
			0.85,
			0.65,
			intensity
		);

		vec3 final_colour = mix(
			smeared * smear_brightness * reveal_strength,
			vec3(0.0),
			darkness_retention
		);

		float alpha = inside
			? 1.0
			: horizontal_mask
				* vertical_mask
				* reveal_strength;

		COLOR = vec4(final_colour, alpha);
	}
}
