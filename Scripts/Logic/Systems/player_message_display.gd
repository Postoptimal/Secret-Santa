extends CanvasLayer
class_name PlayerMessageDisplay

@export_group("Appearance")
@export var font_size := 14
@export var font_colour := Color("#F2E5CC")
@export var outline_colour := Color("#211A15")
@export var outline_size := 4
@export var bottom_margin := 12.0

@onready var introduction_manager := get_parent() as IntroductionManager

var day: DayManager:
	get:
		return introduction_manager.day_manager if is_instance_valid(introduction_manager) else null

var player: Node:
	get:
		if not is_instance_valid(introduction_manager) or not is_instance_valid(introduction_manager.warmth_manager):
			return null
		return introduction_manager.warmth_manager.get_parent()

var hint_label: Label
var current_hint_colour: Color
var interaction_area: InteractionArea


func setup_display(label_height: float) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15

	hint_label = Label.new()
	add_child(hint_label)

	hint_label.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_WIDE
	)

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
	current_hint_colour = font_colour
	hint_label.add_theme_color_override("font_outline_color", outline_colour)
	hint_label.add_theme_constant_override("outline_size", outline_size)

	hide()


func set_hint_colour(colour: Color) -> void:
	if colour == current_hint_colour:
		return

	current_hint_colour = colour
	hint_label.add_theme_color_override("font_color", colour)


func has_blocked_drop_warning(player: Node) -> bool:
	if not is_instance_valid(interaction_area):
		interaction_area = player.get_node_or_null(
			"NodesToRotate/InteractionArea"
		) as InteractionArea

	return (
		is_instance_valid(interaction_area)
		and interaction_area.drop_warning_remaining > 0.0
	)


static func combine_hints(messages: Array) -> String:
	var hints := PackedStringArray()

	for message in messages:
		if not message.is_empty():
			hints.append(message)

	return "\n".join(hints)


static func tutorial_hint(action_name: String, text_id: String) -> String:
	return InputSettings.get_tutorial_hint(
		action_name,
		NovelScript.get_text(text_id)
	)


func can_show_player_message() -> bool:
	return (
		is_instance_valid(player)
		and day != null
		and not get_tree().paused
		and not introduction_manager.day_transition.transition_running
	)


func player_can_act() -> bool:
	return not player.activity_active and player.statistic_list.get_value_of("canmove") == true


func show_immediate(message: String, colour: Color) -> void:
	hint_label.text = message
	set_hint_colour(colour)
	hint_label.modulate.a = 1.0
	show()
