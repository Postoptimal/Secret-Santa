extends Area2D
class_name InteractionArea

enum Reaction {
	NONE,
	FAMILIAR,
	QUESTION,
	HORROR,
	HEART
}

@export var inventory: Inventory
@export var drop_point: Node2D
@export var introduction_manager: IntroductionManager

@export_group("Affection")
@export var affection_hearts: AffectionParticles

@export_group("Interaction Animations")
@export_range(0.0, 5.0, 0.1) var interaction_duration: float = 0.0
@export_range(0.0, 5.0, 0.1) var cooking_duration: float = 2.0
@export_range(0.0, 5.0, 0.1) var eating_duration: float = 2.0

@export_group("Item Dropping")
@export_range(8.0, 32.0, 1.0) var drop_distance: float = 14.0
@export var drop_warning_duration: float = 3.0

var familiar_interactables: Dictionary = {}
var familiar_items: Dictionary = {}

var drop_warning_remaining: float = 0.0


func _ready() -> void:
	set_collision_mask_value(1, false)
	set_collision_layer_value(1, false)
	set_collision_mask_value(GlobalVariables.pickup_layer_value, true)
	set_collision_mask_value(GlobalVariables.interactable_layer_value, true)


func _process(delta: float) -> void:
	if drop_warning_remaining > 0.0:
		drop_warning_remaining = maxf(0.0, drop_warning_remaining - delta)


func get_interaction_target() -> Area2D:
	var best_target: Area2D = null
	var best_priority: int = Reaction.NONE
	var best_distance: float = INF
	var origin := get_drop_position()

	for area in get_overlapping_areas():
		if not is_valid_interaction_target(area):
			continue

		var priority: int = get_reaction(area)
		var distance: float = origin.distance_squared_to(
			area.global_position
		)

		if priority > best_priority or (
			priority == best_priority
			and distance < best_distance
		):
			best_target = area
			best_priority = priority
			best_distance = distance

	return best_target


func is_valid_interaction_target(area: Area2D) -> bool:
	if not is_instance_valid(area):
		return false

	if area.is_queued_for_deletion():
		return false

	if not is_interaction_allowed(area):
		return false

	if area is InteractableAreaPickup:
		return area.can_pick_up(inventory)

	if area is InteractableArea:
		return area.can_interact(inventory)

	return false


func get_reaction(target: Area2D) -> Reaction:
	if not is_instance_valid(target):
		return Reaction.NONE

	if target.is_in_group(&"indicator_question"):
		return Reaction.QUESTION

	if target is CatInteraction:
		return Reaction.HORROR if target.is_horror_interaction(inventory) else Reaction.HEART

	if target.is_in_group(&"day_zero_fisherman"):
		var branko := target.get_parent() as Fisherman

		if is_instance_valid(branko) and is_instance_valid(branko.day_manager):
			if branko.day_manager.current_day >= 3:
				return Reaction.HEART

		return Reaction.FAMILIAR if has_interacted_before(target) else Reaction.QUESTION

	if target.is_in_group(&"indicator_heart"):
		return Reaction.HEART

	if target is FishermanHead:
		if target.has_been_examined:
			return Reaction.HEART

		return Reaction.HORROR

	if target is Clothing or target is ManuscriptPage or target.is_in_group(&"autonomous_manuscript"):
		return Reaction.QUESTION

	if target is FishermanCorpse or target.is_in_group(&"indicator_horror"):
		return Reaction.HORROR

	if target is ReadableObject:
		if target.has_unread_prose():
			return Reaction.QUESTION

	if has_interacted_before(target):
		return Reaction.FAMILIAR

	return Reaction.QUESTION


func get_item_familiarity_key(item: ItemResource) -> Variant:
	if not item.item_id.is_empty():
		return item.item_id

	return item


func get_interactable_familiarity_key(target: Area2D) -> String:
	if target is ResourceSource:
		var output: ItemResource = target.output_item

		if output != null:
			return "resource_source:%s:%s:%s" % [
				output.item_id,
				target.required_item_id,
				target.collection_animation
			]

	if target is Storage:
		return "storage:%d" % target.accepted_category

	var target_script := target.get_script() as Script

	if target_script != null:
		return target_script.resource_path

	return target.get_class()


func has_interacted_before(target: Area2D) -> bool:
	if target is InteractableAreaPickup:
		var item: ItemResource = target.get_item_resource()

		if item == null:
			return false

		return familiar_items.has(get_item_familiarity_key(item))

	if target is ReadableObject:
		return target.has_been_read

	return familiar_interactables.has(
		get_interactable_familiarity_key(target)
	)


func mark_interaction(target: Area2D) -> void:
	if not is_instance_valid(target):
		return


	if target is ReadableObject:
		return

	familiar_interactables[
		get_interactable_familiarity_key(target)
	] = true


func interact() -> bool:
	var target := get_interaction_target()

	if target == null:
		return try_blocked_door()

	if target is InteractableAreaPickup:
		var item: ItemResource = target.get_item_resource()
		var picked_up: bool = target.do_interactable_interaction(
			inventory
		)

		if picked_up:
			if item != null:
				familiar_items[get_item_familiarity_key(item)] = true

			play_interaction_animation()

		return picked_up

	if target is InteractableArea:
		if is_introduction() and target is Door:
			var entered: bool = introduction_manager.request_cottage_entry(
				inventory
			)

			if entered:
				mark_interaction(target)

			return entered

		var reaction := get_reaction(target)
		var interacted: bool = target.do_interactable_interaction(inventory)

		if interacted:
			mark_interaction(target)
			play_interaction_animation(target)

			if reaction == Reaction.HEART and is_instance_valid(affection_hearts):
				affection_hearts.play_burst()

		return interacted

	return false


func try_blocked_door() -> bool:
	var blocked_doors: Array[Area2D] = []

	for area in get_overlapping_areas():
		if not is_interaction_allowed(area):
			continue

		if area is Door:
			if area.can_play_blocked_feedback(inventory):
				blocked_doors.append(area)

	var door := _get_closest(blocked_doors) as Door

	if door == null:
		return false

	door.play_blocked_feedback()

	return true


func play_interaction_animation(target: Node = null) -> void:
	if inventory == null or get_tree().paused:
		return

	var player = inventory.get_parent()

	if not is_instance_valid(player):
		return

	if player.activity_active:
		return

	if target is Door or target is Bed or target is ReadableObject:
		return

	if is_instance_valid(introduction_manager):
		if introduction_manager.day_transition.transition_running:
			return

	if target is DiningTable:
		target.play_eating_activity(player, eating_duration)

	elif target is Stove:
		player.play_timed_activity(
			&"cooking",
			cooking_duration
		)

	else:
		player.play_timed_activity(
			&"interact",
			interaction_duration
		)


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
	if inventory == null or inventory.is_empty():
		return false

	if is_introduction():
		if introduction_manager == null:
			return false

		if not introduction_manager.can_drop_item(inventory):
			return false

	var player := inventory.get_parent() as CharacterBody2D

	if player == null:
		return false

	var drop_position := get_item_drop_position(player)

	if not ItemPlacement.can_drop_at(player, drop_position):
		drop_warning_remaining = drop_warning_duration
		return false

	var drop_z_index := ItemPlacement.get_drop_z_index(
		get_tree(),
		drop_position
	)

	var dropped := inventory.drop_top_item(
		drop_position,
		drop_z_index
	)

	if dropped:
		drop_warning_remaining = 0.0
		play_interaction_animation()

	return dropped


func get_item_drop_position(
	player: CharacterBody2D
) -> Vector2:
	var origin := ItemPlacement.get_player_foot_position(player)

	var facing := (
		get_drop_position() - player.global_position
	).normalized()

	if facing.is_zero_approx():
		facing = Vector2.RIGHT.rotated(global_rotation)

	return origin + facing * drop_distance


func get_drop_position() -> Vector2:
	if drop_point != null:
		return drop_point.global_position

	for child in get_children():
		if child is CollisionShape2D:
			return child.global_position

	return global_position


func _get_closest(areas: Array[Area2D]) -> Area2D:
	var closest: Area2D = null
	var closest_distance: float = INF
	var origin := get_drop_position()

	for area in areas:
		var distance: float = origin.distance_squared_to(
			area.global_position
		)

		if distance < closest_distance:
			closest_distance = distance
			closest = area

	return closest
