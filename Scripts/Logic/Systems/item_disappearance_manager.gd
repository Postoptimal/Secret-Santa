
extends Node
class_name ItemDisappearanceManager

signal items_disappeared(day: int, item_names: Array[String])

@export var end_of_day_manager: EndOfDayManager
@export var responsibility_manager: ResponsibilityManager
@export var narrative_textbox: NarrativeTextbox

@export var enabled: bool = true
@export var threatening_disappearance_start_day: int = 5
@export var mundane_disappearance_count: int = 1
@export var threatening_disappearance_count: int = 2
@export var mundane_decorative_items: Array[ItemResource] = []

@export_group("Axe Relocation")
@export var axe_relocation_spot: Marker2D
@export_range(0.0, 1.0, 0.01) var axe_relocation_chance := 0.10

const AXE_RESOURCE = preload("res://Resources/Items/axe.tres")
const ITEM_SCENE = preload("res://Scenes/Objects/Template_Object.tscn")
const AXE_RANDOM_PROSE := "Axe_misplaced_random_1"
const AXE_DAY_SIX_PROSE := "Axe_misplaced_day6_1"

const MUNDANE_PROSE := "Item_disappearance_1"
const THREATENING_PROSE := "Item_disappearance_2"

var last_evaluated_day := -1
var shown_narratives: Array[String] = []
var pending_prose_id := ""
var pending_narrative_day := -1

var last_relocation_day := -1
var random_axe_relocated := false
var day_six_axe_relocated := false


func _ready() -> void:
	end_of_day_manager.day_completed.connect(evaluate_disappearances)
	end_of_day_manager.day_manager.day_started.connect(_on_day_started)
	call_deferred("_check_initial_relocation")
	set_process(false)


func _process(_delta: float) -> void:
	var day := end_of_day_manager.day_manager

	if end_of_day_manager.death_manager.is_dead \
		or end_of_day_manager.game_completed \
		or not is_instance_valid(narrative_textbox):
		clear_pending_narrative()
		return

	if day.current_day < pending_narrative_day:
		return

	if not can_show_narrative():
		return

	if narrative_textbox.show_line(pending_prose_id):
		shown_narratives.append(pending_prose_id)
	else:
		push_warning("Could not display: " + pending_prose_id)

	clear_pending_narrative()


func evaluate_disappearances(day: int) -> void:
	if not enabled or day == last_evaluated_day:
		return

	last_evaluated_day = day

	var items := get_eligible_items(day)
	items.shuffle()

	var count := clampi(get_disappearance_count(day), 0, items.size())

	if count == 0:
		return

	var disappeared: Array[String] = []

	for index in range(count):
		var item := items[index]
		disappeared.append(String(item.item_instance.definition.name))
		item.queue_free()

	queue_narrative(day)
	items_disappeared.emit(day, disappeared)


func get_eligible_items(day: int) -> Array[ItemNode]:
	var items: Array[ItemNode] = []

	for node in get_tree().get_nodes_in_group(&"world_items"):
		var item := node as ItemNode

		if is_item_eligible(item, day):
			items.append(item)

	return items


func is_item_eligible(item: ItemNode, day: int) -> bool:
	if not enabled or day < 1 or item == null:
		return false

	if not responsibility_manager.is_unsecured_world_item(item):
		return false

	var instance := item.item_instance
	if instance.definition == null:
		return false

	if is_threatening(day):
		return true

	var definition := instance.definition

	return (
		definition.category == ItemResource.Category.FOOD
		or definition.category == ItemResource.Category.RESOURCE
		or definition in mundane_decorative_items
	)


func is_threatening(day: int) -> bool:
	return day >= threatening_disappearance_start_day


func get_disappearance_count(day: int) -> int:
	return threatening_disappearance_count if is_threatening(day) \
		else mundane_disappearance_count


func queue_narrative(day: int) -> void:
	if end_of_day_manager.death_manager.is_dead:
		return

	if day >= end_of_day_manager.day_manager.get_calendar().get_final_day():
		return

	var prose_id := THREATENING_PROSE if is_threatening(day) else MUNDANE_PROSE

	if prose_id in shown_narratives:
		return

	if prose_id == pending_prose_id:
		return

	if not is_instance_valid(narrative_textbox):
		push_warning("ItemDisappearanceManager: Textbox not assigned.")
		return

	pending_prose_id = prose_id
	pending_narrative_day = day + 1
	set_process(true)


func can_show_narrative() -> bool:
	var day := end_of_day_manager.day_manager
	var transition := end_of_day_manager.day_transition
	var warmth := end_of_day_manager.warmth_manager

	return (
		warmth != null
		and warmth.current_location == WarmthManager.Location.OUTDOORS
		and not get_tree().paused
		and not end_of_day_manager.evaluation_running
		and (transition == null or not transition.transition_running)
		and day.timer_running
		and day.game_state == Stats.GameState.PLAYING
		and narrative_textbox.is_available()
	)


func clear_pending_narrative() -> void:
	pending_prose_id = ""
	pending_narrative_day = -1
	set_process(false)


# AXE RELOCATION


func _check_initial_relocation() -> void:
	_on_day_started(end_of_day_manager.day_manager.current_day)


func _on_day_started(day: int) -> void:
	if day == last_relocation_day or day < 6:
		return

	last_relocation_day = day

	if day > end_of_day_manager.day_manager.get_calendar().get_final_day():
		for node in get_tree().get_nodes_in_group(&"world_items"):
			var pickup := node.get_node_or_null("InteractableAreaPickup") as InteractableAreaPickup
			if pickup != null:
				pickup.clear_misplaced_prose()
		return

	if not is_instance_valid(axe_relocation_spot):
		return

	if day == 6:
		if not day_six_axe_relocated:
			day_six_axe_relocated = relocate_axe(AXE_DAY_SIX_PROSE, true)
	elif not random_axe_relocated and randf() < axe_relocation_chance:
		random_axe_relocated = relocate_axe(AXE_RANDOM_PROSE)


func is_axe(instance: ItemInstance) -> bool:
	return (
		instance != null
		and instance.definition != null
		and instance.definition.item_id == &"axe"
	)


func relocate_axe(prose_id: String, restore_missing: bool = false) -> bool:
	# Prefer relocating the actual existing world node.
	for node in get_tree().get_nodes_in_group(&"world_items"):
		var item := node as ItemNode
		if item == null or item.is_queued_for_deletion() or not is_axe(item.item_instance):
			continue

		if not restore_missing and item.global_position.distance_to(axe_relocation_spot.global_position) < 1.0:
			return false

		return place_relocated_axe(item, prose_id)

	# If Sophia is carrying it, transfer the same instance out of inventory.
	var inventory := responsibility_manager.player_inventory
	if is_instance_valid(inventory):
		for instance in inventory.held_instances:
			if is_axe(instance):
				if not spawn_relocated_axe(instance, prose_id):
					return false
				inventory.remove_item_instance(instance)
				return true

	# Preserve the instance if it has been put into storage.
	for node in get_tree().current_scene.find_children("*", "", true, false):
		var storage := node as Storage
		if storage == null:
			continue

		for instance in storage.stored_items:
			if is_axe(instance):
				if not spawn_relocated_axe(instance, prose_id):
					return false
				storage.stored_items.erase(instance)
				storage.storage_changed.emit()
				return true

	# Day six is guaranteed, even if ordinary theft destroyed the axe.
	return restore_missing and spawn_relocated_axe(ItemInstance.new(AXE_RESOURCE), prose_id)


func spawn_relocated_axe(instance: ItemInstance, prose_id: String) -> bool:
	var item := ITEM_SCENE.instantiate() as ItemNode
	item.item_resource = instance.definition
	item.item_instance = instance
	axe_relocation_spot.get_parent().add_child(item)

	if not place_relocated_axe(item, prose_id):
		item.queue_free()
		return false

	return true


func place_relocated_axe(item: ItemNode, prose_id: String) -> bool:
	var pickup := item.get_node_or_null("InteractableAreaPickup") as InteractableAreaPickup
	if pickup == null:
		push_warning("Axe relocation: pickup area not found.")
		return false

	item.global_position = axe_relocation_spot.global_position
	pickup.set_misplaced_prose(prose_id, narrative_textbox)
	return true
