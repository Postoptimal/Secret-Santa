extends ReadableObject
class_name ResponsibilityNote

const StandingStones = preload("res://Scripts/Logic/Systems/rough_standing_stones.gd")

@export_group("Responsibilities")
@export var responsibility_manager: ResponsibilityManager
@export var task_shortcut_enabled: bool = false
@export var ritual_stones: StandingStones

const SIMPLE_TASKS: Dictionary = {
	"writing": "Responsibility_note_1",
	"eating": "Responsibility_note_2",
	"petting_branko": "Responsibility_note_13"
}

var completion_day: int = -1
var completed_today: Array[String] = []
var last_hearth_lit_day: int = -1
var shortcut_used: bool = false


func _ready() -> void:
	super._ready()

	set_process_unhandled_input(task_shortcut_enabled)

	if responsibility_manager == null:
		return

	var hearth := responsibility_manager.hearth

	if hearth == null:
		return

	if not hearth.hearth_lit.is_connected(_on_hearth_lit):
		hearth.hearth_lit.connect(_on_hearth_lit)

	if hearth.is_lit():
		_on_hearth_lit()


func is_available() -> bool:
	if day_manager != null and day_manager.is_epilogue:
		return enabled

	return super.is_available()


func _unhandled_input(event: InputEvent) -> void:
	if not task_shortcut_enabled:
		return

	if not has_been_read:
		return

	if not event.is_action_pressed("open_tasks", false, true):
		return

	if event.is_echo() or get_tree().paused:
		return

	if not can_open_readable():
		return

	if day_manager.get_world_stats().get_value_of(
		Stats.GAME_STATE
	) != Stats.GameState.PLAYING:
		return

	open_readable()

	if is_reading:
		shortcut_used = true
		get_viewport().set_input_as_handled()


func needs_discovery_tutorial() -> bool:
	return (
		is_available()
		and not has_been_read
		and not is_reading
	)


func needs_shortcut_tutorial() -> bool:
	return (
		task_shortcut_enabled
		and has_been_read
		and not shortcut_used
		and not is_reading
		and is_available()
	)


func show_document(narrative, prose_ids: Array[String]) -> bool:
	if day_manager != null and day_manager.is_epilogue:
		var ending_ids: Array[String] = [
			"Responsibility_epilogue_1"
		]

		return narrative.show_document(
			ending_ids,
			"",
			1
		)

	if responsibility_manager == null or day_manager == null:
		return super.show_document(narrative, prose_ids)

	if should_show_ritual_note():
		var ritual_ids: Array[String] = ["Responsibility_ritual_1"]
		return narrative.show_document(ritual_ids, "", 1)

	if completion_day != day_manager.current_day:
		completion_day = day_manager.current_day
		completed_today.clear()

	var checklist: Dictionary = (
		responsibility_manager.get_applicable_checklist()
	)

	var hidden_ids: Array[String] = []

	for task in SIMPLE_TASKS:
		if checklist.get(task, false):
			remember_completed(SIMPLE_TASKS[task])

	update_group_task(
		checklist,
		"feeding_",
		"Responsibility_note_3",
		hidden_ids
	)

	update_group_task(
		checklist,
		"petting_cat_",
		"Responsibility_note_12",
		hidden_ids
	)

	update_hearth_task(checklist, hidden_ids)

	update_resource_tasks(hidden_ids)

	return narrative.show_document(
		prose_ids,
		document_title,
		document_columns,
		completed_today,
		hidden_ids
	)


func should_show_ritual_note() -> bool:
	if day_manager == null or responsibility_manager == null or not is_instance_valid(ritual_stones):
		return false

	if not day_manager.is_regular_day:
		return false

	if day_manager.get_calendar().winter_day_offset <= 0:
		return false

	if day_manager.current_day < ritual_stones.first_day:
		return false

	var config := day_manager.get_day_config()
	if config == null or config.isolated:
		return false

	var sanity := responsibility_manager.sanity_manager
	return (
		is_instance_valid(sanity)
		and sanity.get_sanity() > 0.0
		and sanity.get_sanity() <= sanity.get_config().critical_threshold
	)


func remember_completed(id: String) -> void:
	if id not in completed_today:
		completed_today.append(id)


func update_group_task(
	checklist: Dictionary,
	prefix: String,
	id: String,
	hidden_ids: Array[String]
) -> void:
	var found := false
	var all_completed := true

	for task in checklist:
		if not String(task).begins_with(prefix):
			continue

		found = true

		if not checklist[task]:
			all_completed = false

	if not found:
		hidden_ids.append(id)
	elif all_completed:
		remember_completed(id)


func update_hearth_task(
	checklist: Dictionary,
	hidden_ids: Array[String]
) -> void:
	const ID := "Responsibility_note_5"

	if not checklist.has("heating"):
		hidden_ids.append(ID)
		return

	if checklist.get("heating", false):
		remember_completed(ID)
	elif last_hearth_lit_day == day_manager.current_day:
		remember_completed(ID)


func update_resource_tasks(hidden_ids: Array[String]) -> void:
	var resource_tasks: Dictionary = {
		&"fishing_rod": "Responsibility_note_8",
		&"axe": "Responsibility_note_9"
	}

	var available_tools: Array[StringName] = []
	var config := day_manager.get_day_config()

	var outside_available := (
		config != null and not config.isolated
	)

	for node in get_tree().get_nodes_in_group(&"ResourceSource"):
		var source := node as ResourceSource

		if source == null:
			continue

		var tool_id: StringName = source.required_item_id

		if not resource_tasks.has(tool_id):
			continue

		if source.has_generated_today():
			remember_completed(resource_tasks[tool_id])

		if outside_available and source.enabled and source.is_available():
			if tool_id not in available_tools:
				available_tools.append(tool_id)

	for tool_id in resource_tasks:
		if (
			tool_id not in available_tools
			and resource_tasks[tool_id] not in completed_today
		):
			hidden_ids.append(resource_tasks[tool_id])


func _on_hearth_lit() -> void:
	if day_manager != null:
		last_hearth_lit_day = day_manager.current_day
