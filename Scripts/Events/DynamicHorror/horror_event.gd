extends Node2D
class_name HorrorEvent

signal event_started(event_id: StringName)
signal event_finished(event_id: StringName)
signal event_cancelled(event_id: StringName)
signal narrative_requested(event_id: StringName)

var definition: HorrorEventResource

var day_manager: DayManager
var sanity_manager: SanityManager
var player: Node2D

var is_active: bool = false
var has_started: bool = false
var has_finished: bool = false


func can_trigger() -> bool:
	return true


func start_event() -> bool:
	if definition == null:
		push_warning("[HORROR] Event has no definition.")
		return false

	if has_started:
		return false

	if not can_trigger():
		return false

	has_started = true
	is_active = true

	print("[HORROR] Event started: ", definition.event_id)

	event_started.emit(definition.event_id)

	_on_event_started()

	return true


func finish_event() -> void:
	if not is_active or has_finished:
		return

	is_active = false
	has_finished = true

	_on_event_finished()

	print("[HORROR] Event completed: ", definition.event_id)

	event_finished.emit(definition.event_id)


func cancel_event() -> void:
	if not is_active or has_finished:
		return

	is_active = false
	has_finished = true

	_on_event_finished()

	print("[HORROR] Event cancelled: ", definition.event_id)

	event_cancelled.emit(definition.event_id)


func request_narrative(narrative_id: StringName) -> void:
	print("[HORROR] Narrative requested: ", narrative_id)

	narrative_requested.emit(narrative_id)


func _on_event_started() -> void:
	pass


func _on_event_finished() -> void:
	pass
