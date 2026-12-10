extends Node

@export var discovery_day: int = 8

@export var fisherman_clothing: InteractableArea
@export var sophia_clothing: InteractableArea

@onready var horror_manager: ScriptedHorrorManager = get_parent()

var fisherman_discovered: bool = false
var sophia_discovered: bool = false
var event_completed: bool = false


func _ready() -> void:
	horror_manager.day_changed.connect(_on_day_changed)

	fisherman_clothing.interacted.connect(
		_on_fisherman_clothing_discovered
	)

	sophia_clothing.interacted.connect(
		_on_sophia_clothing_discovered
	)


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


func _on_fisherman_clothing_discovered(
	_inventory_node: Inventory
) -> void:
	if fisherman_discovered:
		return

	fisherman_discovered = true
	fisherman_clothing.enabled = false
	fisherman_clothing.hide()

	horror_manager.request_narrative(
		&"fisherman_clothing_discovered"
	)

	check_completion()


func _on_sophia_clothing_discovered(
	_inventory_node: Inventory
) -> void:
	if sophia_discovered:
		return

	sophia_discovered = true
	sophia_clothing.enabled = false
	sophia_clothing.hide()

	horror_manager.request_narrative(
		&"sophia_clothing_discovered"
	)

	check_completion()


func check_completion() -> void:
	if event_completed:
		return

	if not fisherman_discovered or not sophia_discovered:
		return

	event_completed = true

	horror_manager.complete_event(
		&"clothing_discovery"
	)
