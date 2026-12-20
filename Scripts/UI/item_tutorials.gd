extends RefCounted
class_name ItemTutorials

const STORAGE_ACTIONS := {
	ItemResource.Category.FOOD: [&"store_food", "Tutorial_Store_Food"],
	ItemResource.Category.RESOURCE: [&"store_firewood", "Tutorial_Store_Firewood"],
	ItemResource.Category.NARRATIVE: [&"store_literature", "Tutorial_Store_Literature"]
}

const SOURCE_PROMPTS := {
	&"fishing_rod": "Tutorial_Fishing",
	&"axe": "Tutorial_Woodcutting"
}

var inventory: Inventory
var day: DayManager
var responsibility_note: ResponsibilityNote
var completed: Dictionary = {}
var targets: Dictionary = {}
var sources: Array[ResourceSource] = []
var storages: Array[Storage] = []
var doors: Array[Door] = []
var storage_counts: Dictionary = {}


func setup(player_inventory: Inventory, day_manager: DayManager, note: ResponsibilityNote, nodes: Array[Node]) -> void:
	inventory = player_inventory
	day = day_manager
	responsibility_note = note

	for node in nodes:
		if node is ResourceSource:
			sources.append(node)
			node.resource_generated.connect(_on_resource_generated.bind(node))
		elif node is Hearth:
			register_action(&"light_hearth", node, node.hearth_lit)
		elif node is Stove:
			register_action(&"cook_food", node, node.food_cooked)
		elif node is DiningTable:
			register_action(&"eat_food", node, node.food_eaten, 1)
		elif node is CatInteraction:
			register_action(&"feed_cat", node, node.cat_fed, 1)
		elif node is Storage:
			storages.append(node)
			storage_counts[node] = node.get_item_count()
			node.storage_changed.connect(_on_storage_changed.bind(node))
		elif node is Door:
			doors.append(node)
			node.door_unlocked.connect(_on_door_unlocked.bind(node))
		elif node is HeldItemReader:
			node.document_read.connect(_complete.bind(&"read_document").unbind(1))


func register_action(action: StringName, target: Node, event: Signal, ignored_args: int = 0) -> void:
	if not targets.has(action):
		targets[action] = []
	targets[action].append(target)
	var callback := _complete.bind(action)
	event.connect(callback.unbind(ignored_args) if ignored_args > 0 else callback)


func get_message(pause_hint: String) -> String:
	if not GameData.tutorials_enabled:
		return ""
	var item := inventory.get_top_item()
	return PlayerMessageDisplay.combine_hints([
		get_hint(item) if item != null else "",
		get_responsibility_hint(),
		pause_hint
	])


func get_responsibility_hint() -> String:
	if not is_instance_valid(responsibility_note):
		return ""
	if responsibility_note.needs_discovery_tutorial():
		return NovelScript.get_text("Tutorial_Discover_Responsibilities")
	if responsibility_note.needs_shortcut_tutorial():
		return PlayerMessageDisplay.tutorial_hint("open_tasks", "Tutorial_Check_Responsibilities")
	return ""


func get_hint(item: ItemResource) -> String:
	var readable := item as ReadableItemResource
	if readable != null and not is_completed(&"read_document"):
		if not readable.get_prose_ids(day.current_day).is_empty():
			return PlayerMessageDisplay.tutorial_hint("read_held_item", "Tutorial_Read")

	var actions := PackedStringArray()
	if not item.item_id.is_empty() and can_use_source(item.item_id):
		if SOURCE_PROMPTS.has(item.item_id):
			actions.append(NovelScript.get_text(SOURCE_PROMPTS[item.item_id]))
		else:
			actions.append(NovelScript.get_text("Tutorial_Use_Item") % item.name)

	if item.item_id == &"firewood" and can_hint(&"light_hearth"):
		actions.append(NovelScript.get_text("Tutorial_Light_Hearth"))
	if item.can_be_cooked and can_hint(&"cook_food"):
		actions.append(NovelScript.get_text("Tutorial_Cook"))
	if item.edible_by_sophia and can_hint(&"eat_food"):
		actions.append(NovelScript.get_text("Tutorial_Eat"))
	if item.edible_by_cats and can_hint(&"feed_cat"):
		actions.append(NovelScript.get_text("Tutorial_Feed_Cat"))
	if item.category == ItemResource.Category.KEY and can_unlock_door(item.item_id):
		actions.append(NovelScript.get_text("Tutorial_Unlock_Door"))

	var storage_id := storage_action(item.category)
	if not storage_id.is_empty() and not is_completed(storage_id) and any_can_interact(storages):
		actions.append(NovelScript.get_text(STORAGE_ACTIONS[item.category][1]))

	if actions.is_empty():
		return ""
	return InputSettings.get_tutorial_hint("action_primary", " / ".join(actions))


func can_hint(action: StringName) -> bool:
	return not is_completed(action) and any_can_interact(targets.get(action, []))


func any_can_interact(nodes: Array) -> bool:
	for node in nodes:
		if is_instance_valid(node) and node.can_interact(inventory):
			return true
	return false


func can_use_source(item_id: StringName) -> bool:
	if is_completed(source_action(item_id)):
		return false
	for source in sources:
		if is_instance_valid(source) and source.required_item_id == item_id and source.can_interact(inventory):
			return true
	return false


func can_unlock_door(item_id: StringName) -> bool:
	if is_completed(key_action(item_id)):
		return false
	for door in doors:
		if is_instance_valid(door) and door.locked and door.key_id == item_id and door.can_interact(inventory):
			return true
	return false


func source_action(item_id: StringName) -> StringName:
	return StringName("use_" + String(item_id))


func key_action(item_id: StringName) -> StringName:
	return StringName("unlock_" + String(item_id))


func storage_action(category: ItemResource.Category) -> StringName:
	return STORAGE_ACTIONS[category][0] if STORAGE_ACTIONS.has(category) else &""


func is_completed(action: StringName) -> bool:
	return completed.has(action)


func _complete(action: StringName) -> void:
	if not day.is_introduction and not action.is_empty():
		completed[action] = true


func _on_resource_generated(_item: ItemNode, source: ResourceSource) -> void:
	if source.required_item_id.is_empty():
		return
	_complete(source_action(source.required_item_id))


func _on_door_unlocked(door: Door) -> void:
	if not door.key_id.is_empty() and inventory.has_item_id(door.key_id):
		_complete(key_action(door.key_id))


func _on_storage_changed(storage: Storage) -> void:
	var previous_count: int = storage_counts.get(storage, 0)
	var current_count := storage.get_item_count()
	storage_counts[storage] = current_count
	if current_count > previous_count:
		_complete(storage_action(storage.accepted_category))
