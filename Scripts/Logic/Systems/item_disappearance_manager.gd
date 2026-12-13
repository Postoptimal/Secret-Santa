
extends Node
class_name ItemDisappearanceManager

signal items_disappeared(day: int, item_names: Array[String])

@export var end_of_day_manager: EndOfDayManager
@export var responsibility_manager: ResponsibilityManager
@export var narrative_textbox: CanvasLayer

@export var enabled: bool = true
@export var threatening_disappearance_start_day: int = 5
@export var mundane_disappearance_count: int = 1
@export var threatening_disappearance_count: int = 2
@export var mundane_decorative_items: Array[ItemResource] = []

const MUNDANE_PROSE := "Item_disappearance_1"
const THREATENING_PROSE := "Item_disappearance_2"

var last_evaluated_day := -1
var shown_narratives: Array[String] = []
var pending_prose_id := ""
var pending_narrative_day := -1


func _ready() -> void:
	end_of_day_manager.day_completed.connect(evaluate_disappearances)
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

	if narrative_textbox.call("show_line", pending_prose_id):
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

	if item.is_queued_for_deletion():
		return false

	var instance := item.item_instance

	if instance == null or instance.definition == null:
		return false

	if not instance.has_ever_moved:
		return false

	if responsibility_manager.is_safe_position(item.global_position):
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
		and day.get_world_stats().get_value_of(Stats.GAME_STATE) == Stats.GameState.PLAYING
		and not narrative_textbox.get("is_open")
		and not narrative_textbox.get("is_closing")
	)


func clear_pending_narrative() -> void:
	pending_prose_id = ""
	pending_narrative_day = -1
	set_process(false)
