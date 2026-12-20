extends PanelContainer
class_name InventoryBar

@export var inventory_node: Inventory

@export_group("Visibility")
@export_range(0.0, 3.0, 0.05) var idle_delay: float = 0.5
@export_range(0.01, 2.0, 0.05) var fade_in_duration: float = 0.2
@export_range(0.01, 2.0, 0.05) var fade_out_duration: float = 0.15

@onready var slot: InventoryBarItem = $InventoryBarItem

var player: CharacterBody2D
var last_position: Vector2
var idle_elapsed: float = 0.0
var idle_visibility: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	modulate.a = 0.0

	if not is_instance_valid(inventory_node):
		push_warning("InventoryBar: Inventory Node is not assigned.")
		set_physics_process(false)
		return

	player = inventory_node.get_parent() as CharacterBody2D

	if player == null:
		push_warning("InventoryBar: Inventory must belong to the player.")
		set_physics_process(false)
		return

	last_position = player.global_position
	inventory_node.inventory_changed.connect(update_items)
	update_items()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(inventory_node):
		idle_visibility = 0.0
		modulate.a = 0.0
		return

	var current_position := player.global_position
	var is_moving := current_position.distance_squared_to(last_position) > 0.0001
	last_position = current_position

	if get_tree().paused:
		idle_elapsed = 0.0
		idle_visibility = 0.0
		modulate.a = 0.0
		return

	if is_moving:
		idle_elapsed = 0.0
	else:
		idle_elapsed = minf(idle_elapsed + delta, idle_delay)

	var stationary := idle_elapsed >= idle_delay and not is_moving
	var idle_target := 1.0 if stationary else 0.0
	var idle_duration := fade_in_duration if stationary else fade_out_duration

	idle_visibility = move_toward(
		idle_visibility,
		idle_target,
		delta / maxf(idle_duration, 0.001)
	)

	var show_item := stationary and not inventory_node.is_empty()
	var item_target := 1.0 if show_item else 0.0
	var item_duration := fade_in_duration if show_item else fade_out_duration

	modulate.a = move_toward(
		modulate.a,
		item_target,
		delta / maxf(item_duration, 0.001)
	)


func update_items() -> void:
	var item := inventory_node.get_top_item()

	if item == null:
		slot.clear_item()
	else:
		slot.setup_item(item.texture, 1, item)
