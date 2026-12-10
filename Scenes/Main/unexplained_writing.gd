extends Node

@export var discovery_day: int = 6

@export var manuscript_page: ManuscriptPage

@onready var horror_manager: ScriptedHorrorManager = get_parent()

var event_available: bool = false
var writing_discovered: bool = false


func _ready() -> void:
	horror_manager.day_changed.connect(_on_day_changed)

	manuscript_page.interacted.connect(
		_on_writing_discovered
	)


func _on_day_changed(day: int) -> void:
	var available := (
		day >= discovery_day
		and not writing_discovered
	)

	if available and not event_available:
		print("[HORROR] Unexplained writing is available.")

	event_available = available

	manuscript_page.visible = available
	manuscript_page.enabled = available


func _on_writing_discovered(
	_inventory_node: Inventory
) -> void:
	if not event_available or writing_discovered:
		return

	writing_discovered = true
	event_available = false

	manuscript_page.enabled = false
	manuscript_page.hide()

	horror_manager.request_narrative(
		&"unexplained_writing_discovered"
	)

	horror_manager.complete_event(
		&"unexplained_writing"
	)
