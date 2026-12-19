
shader_type canvas_item;

#include "res://Shaders/OutlineShaders/interaction_outline.gdshaderinc"

uniform float cold_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cold_colour : source_color = vec4(0.72, 0.88, 1.0, 1.0);
uniform float cold_shiver_offset = 0.0;

uniform float distortion : hint_range(0.0, 1.0) = 0.0;
uniform float distortion_time = 0.0;

uniform float sprite_height = 32.0;
uniform float sprite_bottom = 16.0;
uniform float sprite_center_x = 0.0;

uniform float vertical_stretch : hint_range(0.0, 0.3) = 0.08;
uniform float horizontal_stretch : hint_range(0.0, 0.3) = 0.045;
uniform float sway_amount : hint_range(0.0, 3.0) = 0.7;
uniform float movement_speed : hint_range(0.0, 3.0) = 0.5;

void vertex() {
	float height = max(sprite_height, 1.0);

	float distance_from_bottom = max(
		sprite_bottom - VERTEX.y,
		0.0
	);

	float height_factor = clamp(
		distance_from_bottom / height,
		0.0,
		1.0
	);

	float t = distortion_time * movement_speed;

	float variation = 0.85
		+ sin(t * 1.3) * 0.10
		+ sin(t * 2.7) * 0.05;

	float stretch = distortion * variation;

	VERTEX.y -= distance_from_bottom
		* vertical_stretch
		* stretch;

	VERTEX.x += (VERTEX.x - sprite_center_x)
		* horizontal_stretch
		* stretch
		* height_factor;

	float sway = sin(t * 1.7)
		+ sin(t * 0.9) * 0.5;

	VERTEX.x += sway
		* sway_amount
		* distortion
		* height_factor;

	VERTEX.x += cold_shiver_offset
		* height_factor;
}

void fragment() {
	vec4 original = COLOR;

	float luminance = dot(
		original.rgb,
		vec3(0.299, 0.587, 0.114)
	);

	vec3 frozen_colour = mix(
		cold_colour.rgb * 0.22,
		cold_colour.rgb,
		luminance
	);

	COLOR = vec4(
		mix(original.rgb, frozen_colour, cold_amount),
		original.a
	);

	COLOR = apply_interaction_outline(TEXTURE, UV, TEXTURE_PIXEL_SIZE, COLOR);
}
