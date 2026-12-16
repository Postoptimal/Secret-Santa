extends InteractableArea

@export var introduction_manager: IntroductionManager
@export var narrative_textbox: CanvasLayer

var conversation_active: bool = false


func can_interact(inventory_node: Inventory) -> bool:
	return (
		super.can_interact(inventory_node)
		and not conversation_active
	)


func _on_interact(_inventory_node: Inventory) -> void:
	if narrative_textbox == null or introduction_manager == null:
		return

	if not narrative_textbox.call("show_line", "Fisherman_1"):
		return

	conversation_active = true

	await narrative_textbox.sequence_completed

	introduction_manager.mark_outdoor_encounter_complete()

	conversation_active = false
