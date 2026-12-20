extends PlayerMessageDisplay
class_name IntroductionMessageDisplay

@export_group("Tutorial")
@export var movement_required := 16.0

var distance_walked := 0.0
var previous_position: Vector2
var has_previous_position := false
var movement_completed := false


func _ready() -> void:
	setup_display(60.0)


func _process(_delta: float) -> void:
	if not can_show_tutorial():
		hide()
		has_previous_position = false
		return

	if has_blocked_drop_warning(player):
		show_immediate(NovelScript.get_text("Domestic_Drop_Blocked"), Color("#D58C80"))
		return

	set_hint_colour(font_colour)
	var message := get_introduction_hint()
	if message.is_empty() or not GameData.tutorials_enabled:
		hide()
		return

	show_immediate(combine_hints([
		message,
		introduction_manager.get_pause_tutorial_hint()
	]), font_colour)


func can_show_tutorial() -> bool:
	return (
		can_show_player_message()
		and day.is_introduction
		and introduction_manager.suitcase_spawned
		and not introduction_manager.entering_cottage
		and player_can_act()
	)


func get_introduction_hint() -> String:
	if not introduction_manager.outdoor_encounter_completed:
		if not movement_completed:
			update_movement_progress()

		if movement_completed:
			return tutorial_hint("action_primary", "Tutorial_Greet_Branko")
		return InputSettings.get_movement_tutorial_hint()

	var inventory := player.get_node_or_null("Inventory") as Inventory
	if inventory == null:
		return ""

	var carrying_suitcase := introduction_manager.is_carrying_suitcase(inventory)
	var location := introduction_manager.warmth_manager.current_location

	if location == WarmthManager.Location.OUTDOORS:
		if carrying_suitcase:
			return NovelScript.get_text("Tutorial_Enter_Cottage")
		return tutorial_hint("action_primary", "Tutorial_Pick_Up_Suitcase")

	if location == WarmthManager.Location.COTTAGE:
		if carrying_suitcase:
			return tutorial_hint("action_secondary", "Tutorial_Drop_Suitcase")
		if not introduction_manager.indoor_encounter_completed:
			return tutorial_hint("action_primary", "Tutorial_Talk_Branko")
		return NovelScript.get_text("Tutorial_Go_To_Bed")

	return ""


func update_movement_progress() -> void:
	var current_position: Vector2 = player.global_position
	if has_previous_position:
		var movement_input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if movement_input != Vector2.ZERO:
			distance_walked += previous_position.distance_to(current_position)

	previous_position = current_position
	has_previous_position = true
	if distance_walked >= movement_required:
		movement_completed = true
