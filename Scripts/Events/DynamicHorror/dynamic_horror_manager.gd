extends Node
class_name DynamicHorrorManager

@export_group("Gameplay references")
@export var day_manager: DayManager
@export var sanity_manager: SanityManager

@export_group("Event registry")
@export var horror_events: Array[HorrorEventResource] = []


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


func meets_event_requirements(
	definition: HorrorEventResource
) -> bool:
	var event := create_event_instance(definition)

	if event == null:
		return false

	var eligible := event.can_trigger()

	event.free()

	return eligible


func print_eligible_events() -> void:
	var eligible_events := get_eligible_events()

	print("===== DYNAMIC HORROR ELIGIBILITY =====")

	print("Day: ", day_manager.current_day)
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
