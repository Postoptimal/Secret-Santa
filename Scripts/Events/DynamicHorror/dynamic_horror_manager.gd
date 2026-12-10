extends Node
class_name DynamicHorrorManager

signal events_selected(events: Array[HorrorEventResource])

@export_group("Gameplay references")
@export var day_manager: DayManager
@export var sanity_manager: SanityManager

@export_group("Event registry")
@export var horror_events: Array[HorrorEventResource] = []

var selected_events: Array[HorrorEventResource] = []
var last_evaluated_day: int = -1
var evening_started_day: int = -1


# ==================================================
# INITIALISATION AND DAILY PROGRESSION
# ==================================================

func _ready() -> void:
	day_manager.day_started.connect(_on_day_started)
	day_manager.night_started.connect(_on_night_started)


func _on_day_started(_day: int) -> void:
	selected_events.clear()
	evening_started_day = -1


func _on_night_started() -> void:
	if day_manager.remaining_time <= 0.0:
		return

	evening_started_day = day_manager.current_day

	evaluate_horror_events(&"night_started")


# ==================================================
# EVENT ELIGIBILITY
# ==================================================

func get_eligible_events() -> Array[HorrorEventResource]:
	var eligible_events: Array[HorrorEventResource] = []

	for definition in horror_events:
		if is_event_eligible(definition):
			eligible_events.append(definition)

	return eligible_events


func is_event_eligible(
	definition: HorrorEventResource
) -> bool:
	if definition == null:
		return false

	if not definition.enabled:
		return false

	if definition.event_id == &"":
		return false

	if definition.event_scene == null:
		return false

	var day_config := day_manager.get_day_config()

	if day_config == null or not day_config.horror_active:
		return false

	if not day_manager.is_night:
		return false

	var current_day := day_manager.current_day

	if current_day < definition.minimum_day:
		return false

	if current_day > definition.maximum_day:
		return false

	if not meets_sanity_requirement(definition):
		return false

	if not meets_event_requirements(definition):
		return false

	return true


func meets_sanity_requirement(
	definition: HorrorEventResource
) -> bool:
	var sanity_level := sanity_manager.get_sanity_level()

	match sanity_level:
		SanityManager.SanityLevel.HIGH:
			return false

		SanityManager.SanityLevel.MEDIUM:
			return definition.required_sanity == (
				HorrorEventResource.SanityRequirement.MEDIUM
			)

		SanityManager.SanityLevel.LOW:
			return definition.required_sanity != (
				HorrorEventResource.SanityRequirement.CRITICAL
			)

		SanityManager.SanityLevel.CRITICAL:
			return true

		SanityManager.SanityLevel.DEPLETED:
			return false

	return false


func meets_event_requirements(
	definition: HorrorEventResource
) -> bool:
	var event := create_event_instance(definition)

	if event == null:
		return false

	var eligible := event.can_trigger()

	event.free()

	return eligible


# ==================================================
# EVENT INSTANTIATION
# ==================================================

func create_event_instance(
	definition: HorrorEventResource
) -> HorrorEvent:
	if definition == null or definition.event_scene == null:
		return null

	var instance := definition.event_scene.instantiate()

	var event := instance as HorrorEvent

	if event == null:
		instance.free()

		push_warning(
			"[HORROR] Invalid event scene: "
			+ str(definition.event_id)
		)

		return null

	event.definition = definition
	event.day_manager = day_manager
	event.sanity_manager = sanity_manager

	return event


# ==================================================
# RANDOM EVENT SELECTION
# ==================================================

func select_random_events() -> Array[HorrorEventResource]:
	var eligible_events := get_eligible_events()

	var available_events: Array[HorrorEventResource] = []
	var registered_ids: Array[StringName] = []
	var selection: Array[HorrorEventResource] = []

	for definition in eligible_events:
		if registered_ids.has(definition.event_id):
			continue

		registered_ids.append(definition.event_id)
		available_events.append(definition)

	if available_events.is_empty():
		return selection

	var event_range := sanity_manager.get_event_range()

	var requested_count := randi_range(
		event_range.x,
		event_range.y
	)

	var selection_count := clampi(
		requested_count,
		0,
		1
	)

	available_events.shuffle()

	for index in range(selection_count):
		selection.append(available_events[index])

	return selection


func evaluate_horror_events(
	reason: StringName = &"manual"
) -> void:
	if not day_manager.is_night:
		return

	if day_manager.remaining_time <= 0.0:
		return

	if evening_started_day != day_manager.current_day:
		return

	var day_config := day_manager.get_day_config()

	if day_config == null or not day_config.horror_active:
		return

	if last_evaluated_day == day_manager.current_day:
		print("[HORROR] Today has already been evaluated.")
		return

	last_evaluated_day = day_manager.current_day

	selected_events = select_random_events()

	print("===== DYNAMIC HORROR EVALUATION =====")
	print("Trigger: ", reason)
	print("Day: ", day_manager.current_day)
	print("Nighttime: ", day_manager.is_night)
	print("Sanity: ", sanity_manager.get_sanity())

	print(
		"Sanity level: ",
		SanityManager.SanityLevel.keys()[
			sanity_manager.get_sanity_level()
		]
	)

	print("Events selected: ", selected_events.size())

	for definition in selected_events:
		print(
			"[HORROR] Event selected: ",
			definition.event_name
		)

	events_selected.emit(selected_events.duplicate())


# ==================================================
# DEBUGGING
# ==================================================

func print_eligible_events() -> void:
	var eligible_events := get_eligible_events()

	print("===== DYNAMIC HORROR ELIGIBILITY =====")

	print("Day: ", day_manager.current_day)
	print("Nighttime: ", day_manager.is_night)
	print("Sanity: ", sanity_manager.get_sanity())

	print(
		"Sanity level: ",
		SanityManager.SanityLevel.keys()[
			sanity_manager.get_sanity_level()
		]
	)

	print("Registered events: ", horror_events.size())
	print("Eligible events: ", eligible_events.size())

	for definition in eligible_events:
		print("- ", definition.event_name)


func preview_random_selection() -> void:
	var preview := select_random_events()

	print("===== HORROR SELECTION PREVIEW =====")
	print("Day: ", day_manager.current_day)
	print("Nighttime: ", day_manager.is_night)
	print("Sanity: ", sanity_manager.get_sanity())
	print("Events selected: ", preview.size())

	for definition in preview:
		print("- ", definition.event_name)
