extends Node
class_name ScriptedHorrorManager

signal day_changed(day: int)
signal narrative_requested(event_id: StringName)
signal event_completed(event_id: StringName)

@export var day_manager: DayManager


func _ready() -> void:
	day_manager.day_started.connect(_on_day_started)

	call_deferred("_sync_current_day")


func _sync_current_day() -> void:
	_on_day_started(day_manager.current_day)


func _on_day_started(day: int) -> void:
	day_changed.emit(day)


func request_narrative(event_id: StringName) -> void:
	print("[HORROR] Narrative requested: ", event_id)

	narrative_requested.emit(event_id)


func complete_event(event_id: StringName) -> void:
	print("[HORROR] Event completed: ", event_id)

	event_completed.emit(event_id)
