extends GridContainer

@export var inventory_node: Inventory

@export var inventory_bar_item_scene: PackedScene

func _ready() -> void:
	inventory_node.inventory_changed.connect(update_items)
	for slot in inventory_node.get_capacity():
		add_child(inventory_bar_item_scene.instantiate())
	update_items()


func update_items() -> void:
	var slot := 0
	for item in inventory_node.held_items:
		for i in item.slots_taken:
			if slot < get_child_count():
				get_child(slot).setup_item(item.texture, 1, item)
			slot += 1
	while slot < get_child_count():
		get_child(slot).clear_item()
		slot += 1
