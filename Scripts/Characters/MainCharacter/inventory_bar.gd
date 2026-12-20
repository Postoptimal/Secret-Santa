extends PanelContainer
class_name InventoryBar

@export var inventory_node: Inventory

@export_group("Visibility")
@export_range(0.01, 2.0, 0.05) var fade_in_duration: float = 0.2
@export_range(0.01, 2.0, 0.05) var fade_out_duration: float = 0.15

@onready var slot: InventoryBarItem = $InventoryBarItem


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	modulate.a = 0.0

	inventory_node.inventory_changed.connect(update_items)
	update_items()


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		modulate.a = 0.0
		return

	var occupied := not inventory_node.is_empty()
	var target := 1.0 if occupied else 0.0
	var duration := fade_in_duration if occupied else fade_out_duration

	modulate.a = move_toward(
		modulate.a,
		target,
		delta / maxf(duration, 0.001)
	)


func update_items() -> void:
	var item := inventory_node.get_top_item()

	if item == null:
		slot.clear_item()
	else:
		slot.setup_item(item.texture, 1, item)
