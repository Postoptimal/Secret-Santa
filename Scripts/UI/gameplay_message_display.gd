extends PlayerMessageDisplay
class_name GameplayMessageDisplay

enum DisplayMode { TUTORIAL, DILIGENCE, NEGLIGENCE, DOMESTIC, BEDTIME }

@export_group("Feedback")
@export var feedback_duration := 3.0
@export var negligence_duration := 3.5
@export var fade_duration := 0.35
@export var diligence_colour := Color("#F3D28E")
@export var negligence_colour := Color("#D58C80")

@export_group("Domestic Thoughts")
@export_range(0.0, 15.0, 0.5) var domestic_thought_delay := 3.0
@export_range(1.0, 10.0, 0.5) var domestic_thought_duration := 4.0
@export var bedtime_warning_time := 15.0

var inventory: Inventory
var targets_ready := false
var dining_tables: Array[DiningTable] = []

var item_tutorials := ItemTutorials.new()
var responsibility_feedback := ResponsibilityFeedback.new()
var domestic_thoughts := DomesticThoughts.new()
var display_mode := DisplayMode.TUTORIAL


func _ready() -> void:
	setup_display(80.0)
	hint_label.modulate.a = 0.0

	domestic_thoughts.delay = domestic_thought_delay
	domestic_thoughts.duration = domestic_thought_duration
	responsibility_feedback.feedback_duration = feedback_duration
	responsibility_feedback.negligence_duration = negligence_duration

	call_deferred("register_targets")


func register_targets() -> void:
	if not is_instance_valid(player) or get_tree().current_scene == null:
		return
	inventory = player.get_node_or_null("Inventory") as Inventory
	if inventory == null:
		return

	var nodes := get_tree().current_scene.find_children("*", "", true, false)
	var note: ResponsibilityNote
	for node in nodes:
		if node is ResponsibilityNote:
			note = node
		elif node is DiningTable:
			dining_tables.append(node)

	item_tutorials.setup(inventory, day, note, nodes)
	responsibility_feedback.setup(day, note, nodes)
	targets_ready = true


func _process(delta: float) -> void:
	if not can_show_info():
		domestic_thoughts.interrupt()
		hint_label.modulate.a = 0.0
		hide()
		return

	if has_blocked_drop_warning(player):
		show_thought("Domestic_Drop_Blocked", DisplayMode.NEGLIGENCE, delta)
		return

	if day.is_epilogue:
		var epilogue := get_tree().current_scene.get_node_or_null("Systems/EpilogueManager") as EpilogueManager
		var message := NovelScript.get_text("Ending_Leave_Prompt") if is_instance_valid(epilogue) and epilogue.novel_finished else ""
		update_display(message, DisplayMode.DOMESTIC, delta)
		return

	if day.current_day >= 1 and day.current_day <= 12 and day.remaining_time <= bedtime_warning_time:
		show_thought("Domestic_Bedtime_Reminder", DisplayMode.BEDTIME, delta)
		return

	show_regular_message(delta)


func show_thought(text_id: String, mode: DisplayMode, delta: float) -> void:
	domestic_thoughts.interrupt()
	update_display(NovelScript.get_text(text_id), mode, delta)


func show_regular_message(delta: float) -> void:
	var mode := DisplayMode.TUTORIAL
	var message := ""

	if is_eating():
		if is_eating_alone():
			message = get_domestic_message(delta, true)
			if not message.is_empty():
				mode = DisplayMode.DOMESTIC
	elif responsibility_feedback.has_negligence():
		message = responsibility_feedback.get_message()
		mode = DisplayMode.NEGLIGENCE
	elif responsibility_feedback.has_diligence():
		message = responsibility_feedback.get_message()
		mode = DisplayMode.DILIGENCE
	else:
		message = get_domestic_message(delta)
		if message.is_empty():
			message = item_tutorials.get_message(introduction_manager.get_pause_tutorial_hint())
		else:
			mode = DisplayMode.DOMESTIC

	var is_feedback := mode == DisplayMode.DILIGENCE or mode == DisplayMode.NEGLIGENCE
	if is_feedback:
		domestic_thoughts.interrupt()

	if update_display(message, mode, delta) and is_feedback:
		responsibility_feedback.advance(delta)


func get_domestic_message(delta: float, force: bool = false) -> String:
	return domestic_thoughts.get_message(day, introduction_manager.warmth_manager, delta, force)


func update_display(message: String, next_mode: DisplayMode, delta: float) -> bool:
	var fade_step := delta / maxf(fade_duration, 0.001)
	var changing_message := next_mode == DisplayMode.NEGLIGENCE and hint_label.text != message

	if (display_mode != next_mode or changing_message) and hint_label.modulate.a > 0.0:
		hint_label.modulate.a = move_toward(hint_label.modulate.a, 0.0, fade_step)
		return false

	display_mode = next_mode
	if message.is_empty():
		hint_label.modulate.a = 0.0
		hide()
		return false

	hint_label.text = message
	set_hint_colour(get_display_colour())
	hint_label.modulate.a = 1.0 if next_mode == DisplayMode.TUTORIAL else move_toward(hint_label.modulate.a, 1.0, fade_step)
	visible = hint_label.modulate.a > 0.0
	return hint_label.modulate.a >= 1.0


func get_display_colour() -> Color:
	match display_mode:
		DisplayMode.BEDTIME, DisplayMode.DILIGENCE:
			return diligence_colour
		DisplayMode.NEGLIGENCE:
			return negligence_colour
		DisplayMode.DOMESTIC:
			return diligence_colour if day.is_epilogue or domestic_thoughts.is_comforting_thought() else negligence_colour
	return font_colour


func can_show_info() -> bool:
	if not targets_ready or not is_instance_valid(inventory) or not can_show_player_message():
		return false
	if day.is_introduction:
		return false
	if not day.timer_running and not day.is_epilogue:
		return false
	if day.get_world_stats().get_value_of(Stats.GAME_STATE) != Stats.GameState.PLAYING:
		return false
	return is_eating() or player_can_act()


func is_eating() -> bool:
	if not is_instance_valid(player):
		return false
	return player.get("activity_active") == true and player.get("activity_animation") == &"eating"


func is_eating_alone() -> bool:
	if not is_eating():
		return false
	for table in dining_tables:
		if not is_instance_valid(table):
			continue
		var fisherman = table.get("fisherman")
		if is_instance_valid(fisherman) and fisherman.is_visible_in_tree() and fisherman.get_state_name() == &"sitting":
			return false
	return true
