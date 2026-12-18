extends DaySystem
class_name ResponsibilityManager

signal responsibilities_evaluated(day: int, penalty: float, penalties: Dictionary)

@export var typewriter: Typewriter
@export var hunger_manager: HungerManager
@export var hearth: Hearth
@export var bed: Bed
@export var cats: Array[Cat] = []
@export var player_inventory: Inventory
@export var safe_item_zones: Array[CollisionShape2D] = []
@export var sanity_manager: SanityManager
@export var fisherman_head: FishermanHead
@export var head_petting_required_from_day: int = 11

var last_slept_day: int = -1
var last_evaluated_day: int = -1


func _ready() -> void:
	bed.player_slept.connect(_on_player_slept)


func has_slept_today() -> bool:
	return last_slept_day == day_manager.current_day


func is_head_petting_required() -> bool:
	if fisherman_head == null:
		return false

	if day_manager.current_day < head_petting_required_from_day:
		return false

	return fisherman_head.has_been_examined


func get_daily_checklist() -> Dictionary:
	var checklist: Dictionary = {
		"writing": typewriter.has_written_today(),
		"eating": hunger_manager.has_eaten_today(),
		"heating": hearth.is_lit(),
		"sleeping": has_slept_today(),
		"items": has_secured_all_items(),
	}

	for cat in cats:
		var id := String(cat.cat_id)

		checklist["feeding_" + id] = cat.has_eaten_today()
		checklist["petting_" + id] = cat.has_been_petted_today()

	checklist["petting_branko"] = (
		fisherman_head != null
		and fisherman_head.has_been_petted_today()
	)

	return checklist


func _on_player_slept(day: int) -> void:
	last_slept_day = day


func print_daily_checklist() -> void:
	print("===== RESPONSIBILITIES: DAY ", day_manager.current_day, " =====")

	var checklist := get_daily_checklist()
	var exemptions := get_exempt_responsibilities()

	for responsibility in checklist:
		var status: String

		if responsibility in exemptions:
			status = "EXEMPT"
		elif checklist[responsibility]:
			status = "COMPLETE"
		else:
			status = "INCOMPLETE"

		print(responsibility, ": ", status)

	var unsafe_items := get_unsafe_items()

	print("Unsecured items: ", unsafe_items.size())

	for instance in unsafe_items:
		print(
			"Unsecured: ",
			instance.definition.name,
			" | ID: ", instance.get_instance_id()
		)


func is_safe_position(world_position: Vector2) -> bool:
	for zone in safe_item_zones:
		if zone == null:
			continue

		var rectangle := zone.shape as RectangleShape2D

		if rectangle == null:
			continue

		var local_position := zone.to_local(world_position)

		var bounds := Rect2(
			-rectangle.size / 2.0,
			rectangle.size
		)

		if bounds.has_point(local_position):
			return true

	return false


## Only moved, unsecured items are counted; static decorations are ignored.
func is_unsecured_world_item(item: ItemNode) -> bool:
	return (
		item != null
		and not item.is_queued_for_deletion()
		and item.item_instance != null
		and item.item_instance.has_ever_moved
		and not is_safe_position(item.global_position)
	)


func get_unsecured_world_items() -> Array[ItemNode]:
	var items: Array[ItemNode] = []
	for node in get_tree().get_nodes_in_group(&"world_items"):
		var item := node as ItemNode
		if is_unsecured_world_item(item):
			items.append(item)
	return items


func get_unsafe_items() -> Array[ItemInstance]:
	var unsafe_items: Array[ItemInstance] = []

	for item in get_unsecured_world_items():
		unsafe_items.append(item.item_instance)

	if player_inventory != null:
		var player := player_inventory.get_parent() as Node2D
		var held_instance := player_inventory.get_top_instance()

		if player != null and held_instance != null:
			if not is_safe_position(player.global_position):
				unsafe_items.append(held_instance)

	return unsafe_items


func has_secured_all_items() -> bool:
	return get_unsafe_items().is_empty()


func get_exempt_responsibilities() -> Array[String]:
	var exemptions: Array[String] = []

	if not day_manager.get_calendar().is_heating_required(day_manager.current_day):
		exemptions.append("heating")

	for cat in cats:
		if not cat.is_available():
			var id := String(cat.cat_id)

			exemptions.append("feeding_" + id)
			exemptions.append("petting_" + id)

	if not is_head_petting_required():
		exemptions.append("petting_branko")

	return exemptions


func get_applicable_checklist() -> Dictionary:
	var checklist := get_daily_checklist()

	for responsibility in get_exempt_responsibilities():
		checklist.erase(responsibility)

	return checklist


func get_negligence_penalties() -> Dictionary:
	var penalties: Dictionary = {}
	var checklist := get_applicable_checklist()

	for responsibility in checklist:
		if checklist[responsibility]:
			continue

		var config := GameBalance.get_active().responsibilities
		penalties[responsibility] = config.writing_neglect_penalty if responsibility == "writing" else config.negligence_penalty

	return penalties


func get_total_negligence_penalty() -> float:
	return _sum_penalties(get_negligence_penalties())


func _sum_penalties(penalties: Dictionary) -> float:
	var total: float = 0.0

	for penalty in penalties.values():
		total += float(penalty)

	return total


func evaluate_responsibilities() -> void:
	if last_evaluated_day == day_manager.current_day:
		return

	if sanity_manager == null:
		return

	last_evaluated_day = day_manager.current_day

	var penalties := get_negligence_penalties()
	var total_penalty := _sum_penalties(penalties)

	print("===== NEGLIGENCE EVALUATION =====")

	for responsibility in penalties:
		print(responsibility, ": ", penalties[responsibility])

	print("Total sanity penalty: ", total_penalty)

	sanity_manager.change_sanity(total_penalty)

	responsibilities_evaluated.emit(
		last_evaluated_day,
		total_penalty,
		penalties
	)
