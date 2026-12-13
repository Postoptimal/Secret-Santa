
extends Label

@export_group("Visibility")
@export var reveal_distance: float = 32.0
@export var height_above_cat: float = 24.0

@export_group("Appearance")
@export var font_size: int = 12
@export var font_colour: Color = Color("#F2E5CC")
@export var outline_colour: Color = Color("#211A15")
@export var outline_size: int = 3

@onready var cat: Cat = get_parent() as Cat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	z_index = 10

	add_theme_font_size_override("font_size", font_size)
	add_theme_color_override("font_color", font_colour)
	add_theme_color_override("font_outline_color", outline_colour)
	add_theme_constant_override("outline_size", outline_size)

	hide()


func _process(_delta: float) -> void:
	if not can_show_name():
		hide()
		return

	if text != cat.cat_name:
		text = cat.cat_name
		size = get_combined_minimum_size()

	position = Vector2(
		-size.x / 2.0,
		-height_above_cat
	)

	show()


func can_show_name() -> bool:
	if not is_instance_valid(cat):
		return false

	if not cat.is_available():
		return false

	if cat.day_manager == null or cat.day_manager.is_introduction:
		return false

	if not is_instance_valid(cat.sanity_manager):
		return false

	var player := cat.sanity_manager.get_parent() as Node2D

	if player == null:
		return false

	return cat.global_position.distance_to(
		player.global_position
	) <= reveal_distance
