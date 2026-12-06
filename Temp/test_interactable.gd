extends InteractableArea

func _on_interact(_inventory_node: Inventory) -> void:
	print("Successfully interacted with: ", name)
