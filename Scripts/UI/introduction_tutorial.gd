
extends CanvasLayer

@export_group("Tutorial")
@export var movement_required: float = 16.0

@export_group("Appearance")
@export var font_size: int = 14
@export var font_colour: Color = Color("#F2E5CC")
@export var outline_colour: Color = Color("#211A15")
@export var outline_size: int = 4
@export var bottom_margin: float = 12.0

@onready var introduction_manager: IntroductionManager = get_parent() as IntroductionManager

var hint_label: Label
var distance_walked: float = 0.0
var previous_position: Vector2
var has_previous_position: bool = false
var movement_completed: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15

	create_hint_label()
	hide()


func create_hint_label() -> void:
	hint_label = Label.new()
	add_child(hint_label)

	hint_label.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_WIDE
	)

	hint_label.offset_left = 12.0
	hint_label.offset_right = -12.0
	hint_label.offset_top = -bottom_margin - 60.0
	hint_label.offset_bottom = -bottom_margin

	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	hint_label.add_theme_font_size_override("font_size", font_size)
	hint_label.add_theme_color_override("font_color", font_colour)
	hint_label.add_theme_color_override("font_outline_color", outline_colour)
	hint_label.add_theme_constant_override("outline_size", outline_size)


func _process(_delta: float) -> void:
	if not can_show_tutorial():
		hide()
		has_previous_position = false
		return

	if not introduction_manager.outdoor_encounter_completed:
		if not movement_completed:
			update_movement_progress()

		if movement_completed:
			show_hint(
				InputSettings.get_tutorial_hint(
					"action_primary",
					"Interact"
				)
			)
		else:
			show_hint(
				InputSettings.get_movement_tutorial_hint()
			)

		return

	update_suitcase_tutorial()



func update_suitcase_tutorial() -> void:
	var player = introduction_manager.warmth_manager.get_parent()
	var inventory := player.get_node_or_null("Inventory") as Inventory

	if inventory == null:
		hide()
		return

	var carrying_suitcase := introduction_manager.is_carrying_suitcase(
		inventory
	)

	var location := introduction_manager.warmth_manager.current_location

	if location == WarmthManager.Location.OUTDOORS:
		if carrying_suitcase:
			show_hint("Enter the cottage")
		else:
			show_hint(
				InputSettings.get_tutorial_hint(
					"action_primary",
					"Pick up your suitcase"
				)
			)

	elif location == WarmthManager.Location.COTTAGE:
		if carrying_suitcase:
			show_hint(
				InputSettings.get_tutorial_hint(
					"action_secondary",
					"Put down your suitcase"
				)
			)

		elif not introduction_manager.indoor_encounter_completed:
			show_hint(
				InputSettings.get_tutorial_hint(
					"action_primary",
					"Talk to Branko"
				)
			)

		else:
			show_hint("Go to bed")

	else:
		hide()



func can_show_tutorial() -> bool:
	if not is_instance_valid(introduction_manager):
		return false

	if not introduction_manager.day_manager.is_introduction:
		return false

	if not introduction_manager.suitcase_spawned:
		return false

	if introduction_manager.entering_cottage:
		return false

	if introduction_manager.day_transition.transition_running:
		return false

	if get_tree().paused:
		return false

	var player = introduction_manager.warmth_manager.get_parent()

	if player.activity_active:
		return false

	return player.statistic_list.get_value_of("canmove") == true


func update_movement_progress() -> void:
	var player = introduction_manager.warmth_manager.get_parent()
	var current_position: Vector2 = player.global_position

	if has_previous_position:
		var movement_input := Input.get_vector(
			"move_left",
			"move_right",
			"move_up",
			"move_down"
		)

		if movement_input != Vector2.ZERO:
			distance_walked += previous_position.distance_to(
				current_position
			)

	previous_position = current_position
	has_previous_position = true

	if distance_walked >= movement_required:
		movement_completed = true


func show_hint(message: String) -> void:
	if not GameData.tutorials_enabled:
		hide()
		return

	var hints := PackedStringArray()

	if not message.is_empty():
		hints.append(message)

	var pause_hint := introduction_manager.get_pause_tutorial_hint()

	if not pause_hint.is_empty():
		hints.append(pause_hint)

	if hints.is_empty():
		hide()
		return

	var combined_message := "\n".join(hints)

	if hint_label.text != combined_message:
		hint_label.text = combined_message

	show()
