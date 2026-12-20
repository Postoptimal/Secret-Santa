uniform bool outline_enabled = false;
uniform vec4 outline_colour : source_color = vec4(1.0, 1.0, 1.0, 0.9);
uniform vec4 outline_region = vec4(0.0);
uniform bool outline_diagonal = false;
uniform bool outline_fill_edges = true;

float outline_alpha(sampler2D tex, vec2 uv, vec2 region_min, vec2 region_max) {
	if (uv.x < region_min.x || uv.y < region_min.y || uv.x >= region_max.x || uv.y >= region_max.y) {
		return 0.0;
	}

	return texture(tex, uv).a;
}

vec4 apply_interaction_outline(sampler2D tex, vec2 uv, vec2 pixel_size, vec4 colour) {
	if (!outline_enabled) {
		return colour;
	}

	vec2 region_min = vec2(0.0);
	vec2 region_max = vec2(1.0);

	if (outline_region.z > 0.0 && outline_region.w > 0.0) {
		region_min = outline_region.xy * pixel_size;
		region_max = (outline_region.xy + outline_region.zw) * pixel_size;
	}

	if (texture(tex, uv).a > 0.1) {
		if (outline_fill_edges) {
			vec2 local = (uv - region_min) / pixel_size;
			vec2 size = (region_max - region_min) / pixel_size;

			if (local.x < 1.0 || local.y < 1.0 || local.x >= size.x - 1.0 || local.y >= size.y - 1.0) {
				return outline_colour;
			}
		}

		return colour;
	}

	float neighbours = outline_alpha(tex, uv + vec2(pixel_size.x, 0.0), region_min, region_max)
		+ outline_alpha(tex, uv - vec2(pixel_size.x, 0.0), region_min, region_max)
		+ outline_alpha(tex, uv + vec2(0.0, pixel_size.y), region_min, region_max)
		+ outline_alpha(tex, uv - vec2(0.0, pixel_size.y), region_min, region_max);

	if (outline_diagonal) {
		neighbours += outline_alpha(tex, uv + pixel_size, region_min, region_max)
			+ outline_alpha(tex, uv - pixel_size, region_min, region_max)
			+ outline_alpha(tex, uv + vec2(pixel_size.x, -pixel_size.y), region_min, region_max)
			+ outline_alpha(tex, uv + vec2(-pixel_size.x, pixel_size.y), region_min, region_max);
	}

	if (neighbours > 0.1) {
		return outline_colour;
	}

	return colour;
}
