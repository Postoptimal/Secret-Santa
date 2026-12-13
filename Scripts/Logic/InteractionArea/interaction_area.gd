
extends Area2D
class_name InteractionArea

@export var inventory: Inventory
@export var drop_point: Node2D
@export var introduction_manager: IntroductionManager


func _ready() -> void:
	set_collision_mask_value(1, false)
	set_collision_layer_value(1, false)
	set_collision_mask_value(GlobalVariables.pickup_layer_value, true)
	set_collision_mask_value(GlobalVariables.interactable_layer_value, true)


func interact() -> bool:
	print("Introduction: ", is_introduction())
	print("Manager assigned: ", introduction_manager != null)

	for area in get_overlapping_areas():
		print(
			"Detected: ", area.name,
			" | Groups: ", area.get_groups(),
			" | Allowed: ", is_interaction_allowed(area)
		)
	var pickups: Array[Area2D] = []
	var interactables: Array[Area2D] = []
	var blocked_doors: Array[Area2D] = []

	for area in get_overlapping_areas():
		if not is_interaction_allowed(area):
			continue

		if area is InteractableAreaPickup and (area as InteractableAreaPickup).can_pick_up(inventory):
			pickups.append(area)

		elif area is InteractableArea and (area as InteractableArea).can_interact(inventory):
			interactables.append(area)

		elif area is Door and (area as Door).can_play_blocked_feedback(inventory):
			blocked_doors.append(area)

	var pickup := _get_closest(pickups) as InteractableAreaPickup

	if pickup != null:
		return pickup.do_interactable_interaction(inventory)

	var interactable := _get_closest(interactables) as InteractableArea

	if interactable != null:
		if is_introduction() and interactable is Door:
			return introduction_manager.request_cottage_entry(inventory)

		return interactable.do_interactable_interaction(inventory)

	var blocked_door := _get_closest(blocked_doors) as Door

	if blocked_door != null:
		blocked_door.play_blocked_feedback()
		return true

	return false


func is_introduction() -> bool:
	if inventory == null:
		return false

	var warmth_manager := inventory.get_parent().get_node_or_null(
		"WarmthManager"
	) as WarmthManager

	if warmth_manager == null or warmth_manager.day_manager == null:
		return false

	return warmth_manager.day_manager.is_introduction


func is_interaction_allowed(area: Area2D) -> bool:
	if not is_introduction():
		return true

	if introduction_manager == null:
		return false

	return introduction_manager.is_interaction_allowed(
		area,
		inventory
	)


func drop_item() -> bool:
	if inventory == null:
		return false

	if is_introduction():
		if introduction_manager == null:
			return false

		if not introduction_manager.can_drop_item(inventory):
			return false

	return inventory.drop_top_item(get_drop_position())


func get_drop_position() -> Vector2:
	if drop_point != null:
		return drop_point.global_position

	for child in get_children():
		if child is CollisionShape2D:
			return (child as CollisionShape2D).global_position

	return global_position


func _get_closest(areas: Array[Area2D]) -> Area2D:
	var closest: Area2D = null
	var closest_distance := INF
	var origin := get_drop_position()

	for area in areas:
		var distance := origin.distance_squared_to(area.global_position)

		if distance < closest_distance:
			closest_distance = distance
			closest = area

	return closest
