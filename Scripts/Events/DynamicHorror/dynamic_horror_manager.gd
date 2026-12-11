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

# Retained as the last selection, for compatibility with external callers.
var selected_events: Array[HorrorEventResource] = []
var last_evaluated_day: int = -1
var evening_started_day: int = -1
var pending_event: HorrorEventResource
var pending_day: int = -1
var activation_delay_remaining: float = 0.0
var active_event: HorrorEvent # Temporary event only.
var persistent_events: Dictionary = {} # Event ID -> live HorrorEvent.
var event_history: Dictionary = {}


# Daily progression

func _ready() -> void:
	day_manager.day_started.connect(_on_day_started)
	day_manager.night_started.connect(_on_night_started)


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
	var running: bool = day_manager.timer_running and day_manager.remaining_time > 0.0
	_set_event_processing(active_event, running)
	for event in get_active_persistent_events():
		_set_event_processing(event, running)

	if day_manager.remaining_time <= 0.0:
		cancel_pending_event()
		cancel_active_event()
		return

	if pending_event == null:
		return
	if pending_day != day_manager.current_day or not day_manager.is_night:
		cancel_pending_event()
		return
	if not day_manager.timer_running:
		return

	activation_delay_remaining -= delta
	if activation_delay_remaining <= 0.0:
		activate_pending_event()


func _set_event_processing(event: HorrorEvent, running: bool) -> void:
	if is_instance_valid(event):
		event.process_mode = Node.PROCESS_MODE_INHERIT if running else Node.PROCESS_MODE_DISABLED


# Eligibility

func _horror_allowed() -> bool:
	var day_config := day_manager.get_day_config()
	return day_config != null and day_config.horror_active and day_manager.is_night


func get_eligible_events() -> Array[HorrorEventResource]:
	var eligible_events: Array[HorrorEventResource] = []
	for definition in horror_events:
		if is_event_eligible(definition):
			eligible_events.append(definition)
	return eligible_events


func is_event_eligible(definition: HorrorEventResource) -> bool:
	if definition == null or not definition.enabled:
		return false
	if definition.event_id == &"" or definition.event_scene == null:
		return false
	if not definition.repeatable and has_event_occurred(definition.event_id):
		return false
	if not _has_event_slot(definition):
		return false
	if not _horror_allowed():
		return false

	var day := day_manager.current_day
	if day < definition.minimum_day or day > definition.maximum_day:
		return false
	return meets_sanity_requirement(definition) and meets_event_requirements(definition)


func meets_sanity_requirement(definition: HorrorEventResource) -> bool:
	match sanity_manager.get_sanity_level():
		SanityManager.SanityLevel.MEDIUM:
			return definition.required_sanity == HorrorEventResource.SanityRequirement.MEDIUM
		SanityManager.SanityLevel.LOW:
			return definition.required_sanity != HorrorEventResource.SanityRequirement.CRITICAL
		SanityManager.SanityLevel.CRITICAL:
			return true
	return false


func meets_event_requirements(definition: HorrorEventResource) -> bool:
	# A detached probe must not mutate gameplay state or rely on _ready().
	var event := create_event_instance(definition)
	if event == null:
		return false
	var eligible := event.can_trigger()
	event.free()
	return eligible


# Selection and scheduling

func select_random_events() -> Array[HorrorEventResource]:
	var selection: Array[HorrorEventResource] = []
	var available: Array[HorrorEventResource] = []
	var seen_ids: Dictionary = {}
	for definition in get_eligible_events():
		if not seen_ids.has(definition.event_id):
			seen_ids[definition.event_id] = true
			available.append(definition)

	if available.is_empty():
		return selection
	var event_range := sanity_manager.get_event_range()
	if randi_range(event_range.x, event_range.y) > 0:
		selection.append(available.pick_random() as HorrorEventResource)
	return selection


func evaluate_horror_events(reason: StringName = &"manual") -> void:
	if not _horror_allowed() or day_manager.remaining_time <= 0.0:
		return
	var day := day_manager.current_day
	if evening_started_day != day or last_evaluated_day == day:
		return

	last_evaluated_day = day
	selected_events = select_random_events()
	_print_event_selection("DYNAMIC HORROR EVALUATION", selected_events, reason)
	if not selected_events.is_empty():
		_schedule_event(selected_events[0])
	events_selected.emit(selected_events.duplicate())


func _schedule_event(definition: HorrorEventResource) -> void:
	if pending_event != null or not _has_event_slot(definition):
		return

	pending_event = definition
	pending_day = day_manager.current_day
	activation_delay_remaining = randf_range(minimum_activation_delay, maximum_activation_delay)
	print("[HORROR] Event scheduled: ", definition.event_name,
		" | Delay: ", snappedf(activation_delay_remaining, 0.1), " seconds")


# Event lifecycle

func create_event_instance(definition: HorrorEventResource) -> HorrorEvent:
	if definition == null or definition.event_scene == null:
		return null
	var instance := definition.event_scene.instantiate()
	var event := instance as HorrorEvent
	if event == null:
		if is_instance_valid(instance):
			instance.free()
		push_warning("[HORROR] Invalid event scene: " + str(definition.event_id))
		return null

	event.definition = definition
	event.day_manager = day_manager
	event.sanity_manager = sanity_manager
	event.player = player
	return event


func activate_pending_event() -> void:
	if pending_event == null:
		return
	var definition := pending_event
	clear_pending_event()
	if not is_event_eligible(definition):
		print("[HORROR] Event no longer eligible: ", definition.event_name)
		return
	_activate_event(definition, true)


func _activate_event(definition: HorrorEventResource, track_history: bool) -> void:
	if not is_instance_valid(event_parent):
		push_warning("[HORROR] No event parent assigned.")
		return
	if not _has_event_slot(definition):
		return
	var event := create_event_instance(definition)
	if event == null:
		return

	if track_history:
		event.event_started.connect(record_event.bind(&"started"))
	event.event_finished.connect(_on_event_ended.bind(event, track_history, &"completed"))
	event.event_cancelled.connect(_on_event_ended.bind(event, track_history, &"cancelled"))
	event.narrative_requested.connect(_on_narrative_requested)

	if definition.event_type == HorrorEventResource.EventType.PERSISTENT:
		persistent_events[definition.event_id] = event
	else:
		active_event = event
	event_parent.add_child(event)
	if not event.start_event():
		print("[HORROR] Event failed to start: ", definition.event_name)
		_release_event(event)


func _on_event_ended(event_id: StringName, event: HorrorEvent, track_history: bool, status: StringName) -> void:
	if track_history:
		record_event(event_id, status)
	_release_event(event)


func _release_event(event: HorrorEvent) -> void:
	if active_event == event:
		active_event = null
	if not is_instance_valid(event):
		return
	var event_id := event.definition.event_id
	if persistent_events.get(event_id) == event:
		persistent_events.erase(event_id)
	if not event.is_queued_for_deletion():
		event.queue_free()


func _on_narrative_requested(narrative_id: StringName) -> void:
	narrative_requested.emit(narrative_id)


func clear_pending_event() -> void:
	pending_event = null
	pending_day = -1
	activation_delay_remaining = 0.0


func cancel_pending_event() -> void:
	if pending_event == null:
		return
	print("[HORROR] Pending event cancelled: ", pending_event.event_name)
	clear_pending_event()


func cancel_active_event() -> void:
	if not is_instance_valid(active_event):
		active_event = null
		return
	_cancel_event(active_event)


func _cancel_event(event: HorrorEvent) -> void:
	if not is_instance_valid(event):
		return
	event.cancel_event()
	# Usually the signal has already released it. Handle inactive instances too.
	if is_instance_valid(event) and _event_is_active(event.definition.event_id):
		_release_event(event)


# Persistent events

func _event_is_active(event_id: StringName) -> bool:
	if is_instance_valid(active_event) and active_event.definition.event_id == event_id:
		return true
	return is_instance_valid(persistent_events.get(event_id))


func _has_event_slot(definition: HorrorEventResource) -> bool:
	if _event_is_active(definition.event_id):
		return false
	return definition.event_type == HorrorEventResource.EventType.PERSISTENT or not is_instance_valid(active_event)


func get_active_persistent_events() -> Array[HorrorEvent]:
	var events: Array[HorrorEvent] = []
	for event in persistent_events.values():
		if is_instance_valid(event):
			events.append(event as HorrorEvent)
	return events


func cancel_persistent_event(event_id: StringName) -> void:
	var event := persistent_events.get(event_id) as HorrorEvent
	if is_instance_valid(event):
		_cancel_event(event)
	else:
		persistent_events.erase(event_id)


# Event history

func get_event_history(event_id: StringName) -> Dictionary:
	return event_history.get(event_id, {"started": 0, "completed": 0, "cancelled": 0}).duplicate()


func record_event(event_id: StringName, status: StringName) -> void:
	var history := get_event_history(event_id)
	var key := str(status)
	if not history.has(key):
		push_warning("[HORROR] Invalid history status: " + key)
		return
	history[key] = int(history[key]) + 1
	event_history[event_id] = history
	print("[HORROR HISTORY] ", event_id, " | ", status, ": ", history[key])


func has_event_occurred(event_id: StringName) -> bool:
	return int(get_event_history(event_id)["started"]) > 0


# Debugging

func _print_context() -> void:
	print("Day: ", day_manager.current_day, " | Nighttime: ", day_manager.is_night,
		" | Sanity: ", sanity_manager.get_sanity(),
		" | Level: ", SanityManager.SanityLevel.keys()[sanity_manager.get_sanity_level()])


func _print_event_selection(title: String, events: Array[HorrorEventResource], reason: StringName = &"") -> void:
	print("===== ", title, " =====")
	if reason != &"":
		print("Trigger: ", reason)
	_print_context()
	print("Events selected: ", events.size())
	for definition in events:
		print("- ", definition.event_name)


func print_eligible_events() -> void:
	var eligible := get_eligible_events()
	print("===== DYNAMIC HORROR ELIGIBILITY =====")
	_print_context()
	print("Active persistent events: ", get_active_persistent_events().size())
	for event in get_active_persistent_events():
		print("- Active: ", event.definition.event_name)
	print("Registered events: ", horror_events.size())
	print("Eligible events: ", eligible.size())
	for definition in eligible:
		print("- ", definition.event_name)


func preview_random_selection() -> void:
	_print_event_selection("HORROR SELECTION PREVIEW", select_random_events())


func debug_spawn_taube() -> void:
	if not OS.is_debug_build():
		return
	for definition in horror_events:
		if definition != null and definition.event_id == &"brainrot_taube":
			if not is_instance_valid(event_parent):
				push_warning("[TAUBE] No event parent assigned.")
				return
			if definition.event_type == HorrorEventResource.EventType.PERSISTENT and _event_is_active(definition.event_id):
				print("[TAUBE] Die Taube ist bereits da.")
				return
			cancel_pending_event()
			cancel_active_event()
			print("[TAUBE] NOTFALLMANIFESTATION.")
			_activate_event(definition, false)
			return
	push_warning("[TAUBE] Keine Taube gefunden.")


func print_event_history() -> void:
	print("===== DYNAMIC HORROR HISTORY =====")
	if event_history.is_empty():
		print("Keine Tauben in der Vergangenheit.")
		return
	for event_id in event_history:
		var history := get_event_history(event_id)
		print(event_id, " | Started: ", history["started"],
			" | Completed: ", history["completed"], " | Cancelled: ", history["cancelled"])
