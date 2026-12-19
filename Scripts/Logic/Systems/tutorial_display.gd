extends CanvasLayer
class_name TutorialDisplay

@export_group("Appearance")
@export var font_size := 14
@export var font_colour := Color("#F2E5CC")
@export var outline_colour := Color("#211A15")
@export var outline_size := 4
@export var bottom_margin := 12.0

var hint_label: Label
var inventory_bar: InventoryBar


func setup_display(label_height: float) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15

	hint_label = Label.new()
	add_child(hint_label)

	hint_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_label.offset_left = 12.0
	hint_label.offset_right = -12.0
	hint_label.offset_top = -bottom_margin - label_height
	hint_label.offset_bottom = -bottom_margin

	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	hint_label.add_theme_font_size_override("font_size", font_size)
	hint_label.add_theme_color_override("font_color", font_colour)
	hint_label.add_theme_color_override("font_outline_color", outline_colour)
	hint_label.add_theme_constant_override("outline_size", outline_size)

	hide()


func get_idle_visibility() -> float:
	if not is_instance_valid(inventory_bar):
		var manager := get_parent() as IntroductionManager

		if manager == null or not is_instance_valid(manager.warmth_manager):
			return 0.0

		var player := manager.warmth_manager.get_parent()
		inventory_bar = player.get_node_or_null(
			"InventoryCanvas/InventoryBar"
		) as InventoryBar

	if not is_instance_valid(inventory_bar):
		return 0.0

	return inventory_bar.idle_visibility


func combine_hints(messages: Array) -> String:
	var hints := PackedStringArray()

	for message in messages:
		if not message.is_empty():
			hints.append(message)

	return "\n".join(hints)


func tutorial_hint(action_name: String, text_id: String) -> String:
	return InputSettings.get_tutorial_hint(
		action_name,
		NovelScript.get_text(text_id)
	)
