shader_type canvas_item;

#include "res://Shaders/OutlineShaders/interaction_outline.gdshaderinc"

void fragment() {
	COLOR = apply_interaction_outline(TEXTURE, UV, TEXTURE_PIXEL_SIZE, COLOR);
}
