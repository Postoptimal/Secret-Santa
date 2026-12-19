extends ScriptedHorrorEvent

@export var discovery_day: int = 8
@export var belongings_day: int = 5

@export var fisherman_clothing: InteractableArea
@export var sophia_clothing: InteractableArea
@export var fisherman_belongings: InteractableArea

var discovered: Array[InteractableArea] = []
var event_completed := false


func _ready() -> void:
	super._ready()

	_connect_discovery(fisherman_clothing, &"fisherman_clothing_discovered", true)
	_connect_discovery(sophia_clothing, &"sophia_clothing_discovered", true)
	_connect_discovery(fisherman_belongings, &"branko_belongings_discovered", false)


func _connect_discovery(object: InteractableArea, narrative_id: StringName, hide_after: bool) -> void:
	if object != null:
		object.interacted.connect(
			_on_discovered.bind(object, narrative_id, hide_after)
		)


func _on_day_changed(day: int) -> void:
	_update_object(fisherman_clothing, day >= discovery_day, true)
	_update_object(sophia_clothing, day >= discovery_day, true)
	_update_object(fisherman_belongings, day >= belongings_day, false)


func _update_object(object: InteractableArea, available: bool, hide_after: bool) -> void:
	if object == null:
		return

	object.visible = available and (not hide_after or object not in discovered)
	object.enabled = available and object not in discovered


func _on_discovered(_inventory: Inventory, object: InteractableArea, narrative_id: StringName, hide_after: bool) -> void:
	if object in discovered:
		return

	discovered.append(object)
	object.enabled = false

	if hide_after:
		object.hide()

	horror_manager.request_narrative(narrative_id)

	if not event_completed and fisherman_clothing in discovered and sophia_clothing in discovered:
		event_completed = true
		horror_manager.complete_event(&"clothing_discovery")
