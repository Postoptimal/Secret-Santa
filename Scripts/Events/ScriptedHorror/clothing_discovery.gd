extends ScriptedHorrorEvent

@export var discovery_day: int = 8

@export var fisherman_clothing: InteractableArea
@export var sophia_clothing: InteractableArea

var fisherman_discovered: bool = false
var sophia_discovered: bool = false
var event_completed: bool = false


func _ready() -> void:
	super._ready()

	fisherman_clothing.interacted.connect(_on_clothing_discovered.bind(true))
	sophia_clothing.interacted.connect(_on_clothing_discovered.bind(false))


func _on_day_changed(day: int) -> void:
	var available := day >= discovery_day

	fisherman_clothing.visible = (
		available and not fisherman_discovered
	)

	sophia_clothing.visible = (
		available and not sophia_discovered
	)

	fisherman_clothing.enabled = fisherman_clothing.visible
	sophia_clothing.enabled = sophia_clothing.visible

	if day == discovery_day:
		print("[HORROR] Clothing discovery available.")


func _on_clothing_discovered(_inventory_node: Inventory, is_fisherman: bool) -> void:
	var clothing := fisherman_clothing if is_fisherman else sophia_clothing
	if is_fisherman:
		if fisherman_discovered:
			return
		fisherman_discovered = true
	else:
		if sophia_discovered:
			return
		sophia_discovered = true

	clothing.enabled = false
	clothing.hide()

	var narrative_id := &"fisherman_clothing_discovered" if is_fisherman else &"sophia_clothing_discovered"
	horror_manager.request_narrative(narrative_id)
	check_completion()


func check_completion() -> void:
	if event_completed or not fisherman_discovered or not sophia_discovered:
		return

	event_completed = true

	horror_manager.complete_event(
		&"clothing_discovery"
	)
