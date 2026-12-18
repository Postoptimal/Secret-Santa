extends Node
class_name ScriptedHorrorEvent

@onready var horror_manager: ScriptedHorrorManager = get_parent()


func _ready() -> void:
	horror_manager.day_changed.connect(_on_day_changed)


func _on_day_changed(_day: int) -> void:
	pass


func finish_discovery(narrative_id: StringName, event_id: StringName) -> void:
	horror_manager.request_narrative(narrative_id)
	horror_manager.complete_event(event_id)
