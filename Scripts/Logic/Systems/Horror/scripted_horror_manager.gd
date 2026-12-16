extends Node
class_name ScriptedHorrorManager

signal day_changed(day: int)
signal narrative_requested(event_id: StringName)
signal event_completed(event_id: StringName)

@export var day_manager: DayManager
@export var narrative_textbox: CanvasLayer

const NARRATIVE_IDS: Dictionary = {
	&"unexplained_writing_discovered": "Unexplained_writing_1",
	&"fisherman_clothing_discovered": "Fisherman_clothing_discovered_1",
	&"sophia_clothing_discovered": "Sophia_clothing_discovered_1",
	&"fisherman_head_examined": "Fisherman_head_examined_1",
	&"fisherman_corpse_discovered": "Fisherman_corpse_discovered_1"
}

var pending_narratives: Array[String] = []


func _ready() -> void:
	day_manager.day_started.connect(_on_day_started)
	narrative_requested.connect(_on_narrative_requested)

	if narrative_textbox != null:
		narrative_textbox.connect(
			"sequence_completed",
			_show_next_narrative
		)

	call_deferred("_sync_current_day")


func _sync_current_day() -> void:
	_on_day_started(day_manager.current_day)


func _on_day_started(day: int) -> void:
	if day_manager.is_epilogue:
		pending_narratives.clear()
		return

	day_changed.emit(day)


func request_narrative(event_id: StringName) -> void:
	narrative_requested.emit(event_id)


func complete_event(event_id: StringName) -> void:
	event_completed.emit(event_id)


func _on_narrative_requested(event_id: StringName) -> void:
	if day_manager.is_epilogue:
		return

	if not NARRATIVE_IDS.has(event_id):
		return

	if narrative_textbox == null:
		push_warning("ScriptedHorrorManager: Textbox not assigned.")
		return

	var prose_id: String = NARRATIVE_IDS[event_id]

	pending_narratives.append(prose_id)

	_show_next_narrative()


func _show_next_narrative() -> void:
	if day_manager.is_epilogue:
		return

	if narrative_textbox == null:
		return

	if narrative_textbox.get("is_open"):
		return

	if narrative_textbox.get("is_closing"):
		return

	while not pending_narratives.is_empty():
		var prose_id: String = pending_narratives.pop_front()

		if narrative_textbox.call("show_line", prose_id):
			return

		push_warning(
			"ScriptedHorrorManager: Could not display " + prose_id
		)
