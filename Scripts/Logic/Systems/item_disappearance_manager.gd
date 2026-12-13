extends Node
class_name ItemDisappearanceManager

signal items_disappeared(day: int, item_names: Array[String])

@export var end_of_day_manager: EndOfDayManager
@export var responsibility_manager: ResponsibilityManager

@export var enabled: bool = true
@export var threatening_disappearance_start_day: int = 5
@export var mundane_disappearance_count: int = 1
@export var threatening_disappearance_count: int = 2
@export var mundane_decorative_items: Array[ItemResource] = []

var last_evaluated_day: int = -1


func _ready() -> void:
	end_of_day_manager.day_completed.connect(_on_day_completed)


func get_eligible_items(day: int) -> Array[ItemNode]:
	var eligible_items: Array[ItemNode] = []

	for node in get_tree().get_nodes_in_group(&"world_items"):
		var item := node as ItemNode

		if item == null:
			continue

		if is_item_eligible(item, day):
			eligible_items.append(item)

	return eligible_items


func is_item_eligible(item: ItemNode, day: int) -> bool:
	if not enabled or day < 1:
		return false

	if item == null or item.is_queued_for_deletion():
		return false

	var instance := item.item_instance

	if instance == null or instance.definition == null:
		return false

	if not instance.has_ever_moved:
		return false

	if responsibility_manager.is_safe_position(item.global_position):
		return false

	if day >= threatening_disappearance_start_day:
		return true

	var definition := instance.definition

	if definition.category == ItemResource.Category.FOOD:
		return true

	if definition.category == ItemResource.Category.RESOURCE:
		return true

	return definition in mundane_decorative_items


func get_disappearance_count(day: int) -> int:
	if day >= threatening_disappearance_start_day:
		return threatening_disappearance_count

	return mundane_disappearance_count


func evaluate_disappearances(day: int) -> void:
	if not enabled:
		return

	if last_evaluated_day == day:
		return

	last_evaluated_day = day

	var eligible_items := get_eligible_items(day)

	if eligible_items.is_empty():
		return

	var disappearance_count := clampi(
		get_disappearance_count(day),
		0,
		eligible_items.size()
	)

	if disappearance_count == 0:
		return

	eligible_items.shuffle()

	var disappeared_items: Array[String] = []

	print("===== ITEM DISAPPEARANCE =====")
	print("Day: ", day)
	print("Eligible items: ", eligible_items.size())

	for index in range(disappearance_count):
		var selected_item := eligible_items[index]
		var item_name := String(selected_item.item_instance.definition.name)

		disappeared_items.append(item_name)
		selected_item.queue_free()

		print("Randomly selected item: ", item_name)

	print("Total disappeared: ", disappeared_items.size())

	items_disappeared.emit(day, disappeared_items)


func _on_day_completed(day: int) -> void:
	evaluate_disappearances(day)
