extends Node
class_name DynamicHorrorManager

signal events_selected(events: Array[HorrorEventResource])
signal narrative_requested(event_id: StringName)

@export_group("Gameplay references")
@export var day_manager: DayManager
@export var sanity_manager: SanityManager

@export_group("Event registry")
@export var horror_events: Array[HorrorEventResource] = []

@export_group("Event activation")
@export var player: Node2D
@export var event_parent: Node2D

@export var minimum_activation_delay: float = 3.0
@export var maximum_activation_delay: float = 10.0

var selected_events: Array[HorrorEventResource] = []

var last_evaluated_day: int = -1
var evening_started_day: int = -1

var pending_event: HorrorEventResource
var pending_day: int = -1
var activation_delay_remaining: float = 0.0

var active_event: HorrorEvent


# ==================================================
# INITIALISATION AND DAILY PROGRESSION
# ==================================================

func _ready() -> void:
	day_manager.day_started.connect(_on_day_started)
	day_manager.night_started.connect(_on_night_started)

	events_selected.connect(_on_events_selected)


func _on_day_started(_day: int) -> void:
	cancel_pending_event()
	cancel_active_event()

	selected_events.clear()
	evening_started_day = -1


func _on_night_started() -> void:
	if day_manager.remaining_time <= 0.0:
		return

	evening_started_day = day_manager.current_day

	evaluate_horror_events(&"night_started")


func _process(delta: float) -> void:
	if day_manager.remaining_time <= 0.0:
		cancel_pending_event()
		cancel_active_event()
		return

	if is_instance_valid(active_event):
		if day_manager.timer_running:
			active_event.process_mode = Node.PROCESS_MODE_INHERIT
		else:
			active_event.process_mode = Node.PROCESS_MODE_DISABLED

	if pending_event == null:
		return

	if pending_day != day_manager.current_day:
		cancel_pending_event()
		return

	if not day_manager.is_night:
		cancel_pending_event()
		return

	if not day_manager.timer_running:
		return

	activation_delay_remaining -= delta

	if activation_delay_remaining <= 0.0:
		activate_pending_event()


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
	event.player = player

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
# EVENT SCHEDULING
# ==================================================

func _on_events_selected(
	events: Array[HorrorEventResource]
) -> void:
	if events.is_empty():
		return

	if pending_event != null:
		return

	if is_instance_valid(active_event):
		return

	var definition := events[0]

	if definition.event_type != (
		HorrorEventResource.EventType.TEMPORARY
	):
		return

	pending_event = definition
	pending_day = day_manager.current_day

	activation_delay_remaining = randf_range(
		minimum_activation_delay,
		maximum_activation_delay
	)

	print(
		"[HORROR] Event scheduled: ",
		pending_event.event_name,
		" | Delay: ",
		snappedf(activation_delay_remaining, 0.1),
		" seconds"
	)


# ==================================================
# EVENT ACTIVATION
# ==================================================

func activate_pending_event() -> void:
	if pending_event == null:
		return

	var definition := pending_event

	pending_event = null
	pending_day = -1
	activation_delay_remaining = 0.0

	if not is_event_eligible(definition):
		print(
			"[HORROR] Event no longer eligible: ",
			definition.event_name
		)

		return

	if event_parent == null:
		push_warning("[HORROR] No event parent assigned.")
		return

	var event := create_event_instance(definition)

	if event == null:
		return

	event.event_finished.connect(
		_on_event_finished.bind(event)
	)

	event.event_cancelled.connect(
		_on_event_cancelled.bind(event)
	)

	event.narrative_requested.connect(
		_on_narrative_requested
	)

	active_event = event

	event_parent.add_child(event)

	if not event.start_event():
		print("[HORROR] Event failed to start.")

		active_event = null
		event.queue_free()


func _on_event_finished(
	_event_id: StringName,
	event: HorrorEvent
) -> void:
	if active_event == event:
		active_event = null

	event.queue_free()


func _on_event_cancelled(
	_event_id: StringName,
	event: HorrorEvent
) -> void:
	if active_event == event:
		active_event = null

	event.queue_free()


func _on_narrative_requested(
	narrative_id: StringName
) -> void:
	narrative_requested.emit(narrative_id)


# ==================================================
# EVENT CANCELLATION
# ==================================================

func cancel_pending_event() -> void:
	if pending_event == null:
		return

	print(
		"[HORROR] Pending event cancelled: ",
		pending_event.event_name
	)

	pending_event = null
	pending_day = -1
	activation_delay_remaining = 0.0


func cancel_active_event() -> void:
	if not is_instance_valid(active_event):
		active_event = null
		return

	var event := active_event

	active_event = null

	event.cancel_event()

	event.queue_free()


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

#DW about this.
func debug_spawn_taube() -> void:
	if not OS.is_debug_build():
		return

	var definition: HorrorEventResource

	for registered_event in horror_events:
		if registered_event == null:
			continue

		if registered_event.event_id == &"brainrot_taube":
			definition = registered_event
			break

	if definition == null:
		push_warning("[TAUBE] Keine Taube gefunden.")
		return

	if event_parent == null:
		push_warning("[TAUBE] No event parent assigned.")
		return

	cancel_pending_event()
	cancel_active_event()

	var event := create_event_instance(definition)

	if event == null:
		return

	event.event_finished.connect(
		_on_event_finished.bind(event)
	)

	event.event_cancelled.connect(
		_on_event_cancelled.bind(event)
	)

	event.narrative_requested.connect(
		_on_narrative_requested
	)

	active_event = event

	event_parent.add_child(event)

	print("[TAUBE] NOTFALLMANIFESTATION.")

	if not event.start_event():
		active_event = null
		event.queue_free()
