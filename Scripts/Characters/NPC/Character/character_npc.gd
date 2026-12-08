extends NPC
class_name CharacterNPC

signal item_received(item: ItemResource)
signal action_started(action: NPCAction)
signal actions_finished

@export_group("Actions")
@export var actions: Array[NPCAction] = []
@export var loop_actions: bool = false
@export var start_actions_on_ready: bool = true

@export_group("Items")
@export var player_inventory: Inventory
@export var accepted_item_ids: Array[StringName] = []

var is_running_actions: bool = false
var received_items: Array[ItemInstance] = []

var _action_run_id: int = 0


func _ready() -> void:
	super._ready()

	if start_actions_on_ready and not actions.is_empty():
		_start_initial_actions.call_deferred()


func _start_initial_actions() -> void:
	await wait_for_navigation()
	run_actions(actions, loop_actions)


func _update_idle(delta: float) -> void:
	if is_running_actions:
		return

	super._update_idle(delta)


func run_actions(action_list: Array[NPCAction], loop: bool = false) -> void:
	_action_run_id += 1
	var run_id := _action_run_id

	stop_walking()
	is_running_actions = true

	var keep_running := true

	while keep_running:
		for action in action_list:
			if run_id != _action_run_id:
				return

			if not is_available():
				keep_running = false
				break

			if action == null:
				continue

			action_started.emit(action)
			await action.run(self)

		if not loop or action_list.is_empty():
			keep_running = false
		elif keep_running:
			await get_tree().process_frame

	if run_id != _action_run_id:
		return

	is_running_actions = false
	actions_finished.emit()


func run_action(action: NPCAction) -> void:
	var single: Array[NPCAction] = [action]
	await run_actions(single)


func stop_actions() -> void:
	_action_run_id += 1
	is_running_actions = false
	stop_walking()


func accepts_item(item: ItemResource) -> bool:
	return item != null and accepted_item_ids.has(item.item_id)


func receive_item(inventory_node: Inventory) -> bool:
	if inventory_node == null or not accepts_item(inventory_node.get_top_item()):
		return false

	var instance := inventory_node.take_top_instance()
	_store_received(instance)
	return true


func has_received_item(item_id: StringName) -> bool:
	for instance in received_items:
		if instance.definition.item_id == item_id:
			return true

	return false


func take_item_from_player(item_id: StringName) -> bool:
	var inventory_node := get_player_inventory()

	if inventory_node == null:
		return false

	for i in range(inventory_node.held_instances.size() - 1, -1, -1):
		var instance := inventory_node.held_instances[i]

		if instance.definition.item_id == item_id:
			inventory_node.remove_item_instance(instance)
			_store_received(instance)
			return true

	return false


func _store_received(instance: ItemInstance) -> void:
	received_items.append(instance)
	item_received.emit(instance.definition)


func give_item(item: ItemResource) -> bool:
	if item == null:
		return false

	var inventory_node := get_player_inventory()

	if inventory_node != null and inventory_node.add_item_to_inventory(item):
		return true

	return drop_item(item, global_position)


func drop_item(item: ItemResource, drop_position: Vector2) -> bool:
	var scene: PackedScene = item.world_scene
	var inventory_node := get_player_inventory()

	if scene == null and inventory_node != null:
		scene = inventory_node.default_item_scene

	if scene == null:
		push_warning("CharacterNPC: no world scene to drop '%s'" % item.name)
		return false

	var dropped := scene.instantiate() as ItemNode

	if dropped == null:
		push_warning("CharacterNPC: dropped scene must use ItemNode.")
		return false

	var instance := ItemInstance.new(item)
	instance.mark_moved()

	dropped.item_resource = item
	dropped.item_instance = instance

	get_parent().add_child(dropped)
	dropped.global_position = drop_position

	return true


func get_player_inventory() -> Inventory:
	if player_inventory != null:
		return player_inventory

	var player := get_tree().get_first_node_in_group(&"Player")

	if player == null:
		return null

	return player.get_node_or_null("Inventory") as Inventory
