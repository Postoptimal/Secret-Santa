shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_disable;

uniform float desaturation : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 original = texture(screen_texture, SCREEN_UV).rgb;

	float luminance = dot(
		original,
		vec3(0.299, 0.587, 0.114)
	);

	vec3 grayscale = vec3(luminance);

	vec3 final_colour = mix(
		original,
		grayscale,
		desaturation
	);

	COLOR = vec4(final_colour, 1.0);
}