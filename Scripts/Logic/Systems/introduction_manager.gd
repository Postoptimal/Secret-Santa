extends Node
class_name IntroductionManager

signal cottage_entered

const SUITCASE_ID: StringName = &"suitcase"
const DEFAULT_ITEM_SCENE: PackedScene = preload("res://Scenes/Objects/Template_Object.tscn")

@export var day_manager: DayManager
@export var day_transition: DayTransition
@export var warmth_manager: WarmthManager
@export var cottage_entrance: Door

@export_group("Suitcase")
@export var suitcase_resource: ItemResource
@export var suitcase_spawn: Marker2D

var original_visibility: Dictionary = {}
var outdoor_encounter_completed: bool = false
var entering_cottage: bool = false
var suitcase_spawned: bool = false
var pause_tutorial_completed: bool = false
var indoor_encounter_completed: bool = false

func _ready() -> void:
	day_manager.day_started.connect(_on_day_started)

	call_deferred("initialise_introduction")


func initialise_introduction() -> void:
	update_object_visibility()


func _on_day_started(_day: int) -> void:
	update_object_visibility()


func spawn_suitcase() -> void:
	if not day_manager.is_introduction or suitcase_spawned:
		return

	if suitcase_resource == null or suitcase_spawn == null:
		push_warning("IntroductionManager: Suitcase not configured.")
		return

	var scene: PackedScene = suitcase_resource.world_scene

	if scene == null:
		scene = DEFAULT_ITEM_SCENE

	var suitcase := scene.instantiate() as ItemNode

	if suitcase == null:
		return

	suitcase.item_resource = suitcase_resource

	suitcase_spawn.get_parent().add_child(suitcase)
	suitcase.global_position = suitcase_spawn.global_position
	suitcase_spawned = true


func mark_outdoor_encounter_complete(
	_inventory_node: Inventory = null
) -> void:
	if not day_manager.is_introduction:
		return

	if warmth_manager.current_location != WarmthManager.Location.OUTDOORS:
		return

	outdoor_encounter_completed = true


func is_carrying_suitcase(inventory: Inventory) -> bool:
	if inventory == null:
		return false

	return inventory.has_item_id(SUITCASE_ID)



func is_interaction_allowed(
	area: Area2D,
	inventory: Inventory
) -> bool:
	if not day_manager.is_introduction:
		return true

	if entering_cottage:
		return false

	if area.is_in_group(&"day_zero_fisherman"):
		if not outdoor_encounter_completed:
			return (
				warmth_manager.current_location
				== WarmthManager.Location.OUTDOORS
			)

		return (
			not indoor_encounter_completed
			and warmth_manager.current_location
			== WarmthManager.Location.COTTAGE
		)

	if area is InteractableAreaPickup:
		if not outdoor_encounter_completed:
			return false

		var item = area.get_item_resource()

		return item != null and item.item_id == SUITCASE_ID

	if area == cottage_entrance:
		return (
			outdoor_encounter_completed
			and is_carrying_suitcase(inventory)
			and warmth_manager.current_location == WarmthManager.Location.OUTDOORS
		)

	if area is Bed:
		return (
			indoor_encounter_completed
			and warmth_manager.current_location == WarmthManager.Location.COTTAGE
			and inventory != null
			and inventory.is_empty()
		)

	return false



func can_drop_item(inventory: Inventory) -> bool:
	if not day_manager.is_introduction:
		return true

	return (
		not entering_cottage
		and is_carrying_suitcase(inventory)
	)


func request_cottage_entry(inventory: Inventory) -> bool:
	if cottage_entrance == null or day_transition == null:
		return false

	if not is_interaction_allowed(cottage_entrance, inventory):
		return false

	if not cottage_entrance.can_interact(inventory):
		return false

	if day_transition.transition_running:
		return false

	entering_cottage = true

	call_deferred("enter_cottage", inventory)

	return true


func enter_cottage(inventory: Inventory) -> void:
	await day_transition.fade_to_black()

	var entered := cottage_entrance.do_interactable_interaction(
		inventory
	)

	if entered:
		var camera := get_viewport().get_camera_2d()

		if camera != null:
			camera.reset_smoothing()
			camera.force_update_scroll()

		cottage_entered.emit()

	await day_transition.reveal()

	entering_cottage = false


func update_object_visibility() -> void:
	if day_manager.is_introduction:
		for node in get_tree().get_nodes_in_group(&"day_zero_hidden"):
			if not node is CanvasItem:
				continue

			if not original_visibility.has(node):
				original_visibility[node] = node.visible

			node.hide()

		return

	for node in original_visibility:
		if is_instance_valid(node):
			node.visible = original_visibility[node]

	original_visibility.clear()


func _on_test_fisherman_interacted(inventory_node: Inventory) -> void:
	pass # Replace with function body.

func get_pause_tutorial_hint() -> String:
	if pause_tutorial_completed:
		return ""

	return InputSettings.get_tutorial_hint("pause", NovelScript.get_text("Tutorial_Pause"))
