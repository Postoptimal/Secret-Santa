
extends CharacterBody2D
class_name Fisherman

signal arrived(target_position: Vector2)
signal state_changed(state_name: StringName)
signal talked(dialogue_id: String)
signal conversation_started(during_dinner: bool)

@export var textbox: CanvasLayer
@export var dialogue_id: String = ""
@export var talking_enabled: bool = true

@export_group("Introduction")
@export var introduction_manager: IntroductionManager

@export_group("Schedule")
@export var day_manager: DayManager
@export var welcome_spot: Node2D
@export var lake_spot: Node2D
@export var chair_seat: Node2D
@export var wait_for_welcome_talk: bool = true

@export_group("Movement")
@export var walk_speed: float = 40.0
@export var stuck_time: float = 2.0

@export_group("Walk Bob")
@export var bob_height: float = 1.0
@export var bob_speed: float = 14.0

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape_2d: CollisionShape2D = $CollisionShape2D
@onready var navigation_agent_2d: NavigationAgent2D = $NavigationAgent2D
@onready var talk_area: InteractableArea = $TalkArea
@onready var state_engine: StateEngine = $FishermanStateEngine

var arrival_state: StringName = &"idle"
var arrival_position: Vector2
var arrival_snap: bool = false
var arrival_facing: float = 0.0

var waiting_for_welcome: bool = false
var pending_activity: int = -1
var conversation_active: bool = false

var completed_dialogues: Dictionary = {}

var bob_time: float = 0.0


func _ready() -> void:
	navigation_agent_2d.link_reached.connect(_on_link_reached)
	talk_area.interacted.connect(_on_talk_area_interacted)
	state_engine.entered_new_state.connect(_on_entered_new_state)
	talk_area.enabled = talking_enabled

	talk_area.add_to_group(&"day_zero_fisherman")
	talk_area.add_to_group(&"indicator_heart")

	if day_manager != null:
		day_manager.day_started.connect(_on_day_started)
		day_manager.daylight_started.connect(_on_daylight_started)
		day_manager.night_started.connect(_on_night_started)
		_on_day_started.call_deferred(day_manager.current_day)


func _physics_process(delta: float) -> void:
	update_bob(delta)

	if day_manager != null and not day_manager.is_introduction:
		update_regular_talk_availability()


func get_state_name() -> StringName:
	return StringName(String(state_engine.get_current_state_name()).to_lower())


func _on_day_started(_day: int) -> void:
	waiting_for_welcome = false
	pending_activity = -1
	conversation_active = false

	if day_manager.is_introduction:
		completed_dialogues.clear()

		if is_instance_valid(welcome_spot):
			teleport_to(welcome_spot, &"idle")
			talk_area.enabled = talking_enabled
		else:
			set_absent(true)

		return

	var config := day_manager.get_day_config()

	if config == null:
		set_absent(true)
		return

	if day_manager.is_night:
		place_for_activity(config.fisherman_opening_night)
	else:
		place_for_activity(config.fisherman_daytime)

	update_regular_talk_availability()


func _on_daylight_started() -> void:
	var config := day_manager.get_day_config()

	if config == null:
		return

	if waiting_for_welcome:
		pending_activity = config.fisherman_daytime
		return

	walk_to_activity(config.fisherman_daytime)
	update_regular_talk_availability()


func _on_night_started() -> void:
	var config := day_manager.get_day_config()

	if config == null:
		return

	waiting_for_welcome = false
	pending_activity = -1

	walk_to_activity(config.fisherman_night)
	update_regular_talk_availability()


func place_for_activity(activity: int) -> void:
	match activity:
		DayConfig.FishermanActivity.WELCOME:
			teleport_to(welcome_spot, &"idle")
			waiting_for_welcome = wait_for_welcome_talk

		DayConfig.FishermanActivity.FISHING:
			teleport_to(lake_spot, &"fishing")

		DayConfig.FishermanActivity.SITTING:
			teleport_to(chair_seat, &"sitting")

		_:
			set_absent(true)


func walk_to_activity(activity: int) -> void:
	if is_absent() and activity != DayConfig.FishermanActivity.ABSENT:
		place_for_activity(activity)
		return

	match activity:
		DayConfig.FishermanActivity.WELCOME:
			stand_at(welcome_spot)
			waiting_for_welcome = wait_for_welcome_talk

		DayConfig.FishermanActivity.FISHING:
			go_fish(lake_spot)

		DayConfig.FishermanActivity.SITTING:
			sit(chair_seat)

		_:
			set_absent(true)


func finish_welcome() -> void:
	if not waiting_for_welcome:
		return

	waiting_for_welcome = false

	if pending_activity >= 0:
		var activity := pending_activity
		pending_activity = -1
		walk_to_activity(activity)


func go_to(target: Variant, then_state: StringName = &"idle") -> void:
	if is_absent():
		set_absent(false)

	arrival_position = get_target_position(target)
	arrival_state = then_state
	arrival_snap = false
	arrival_facing = 0.0

	talk_area.enabled = false

	state_engine.transition_to_new_state(&"idle")
	navigation_agent_2d.target_position = arrival_position
	state_engine.transition_to_new_state(&"walking")


func stand_at(target: Variant, facing: float = 0.0) -> void:
	go_to(target, &"idle")
	arrival_snap = true
	arrival_facing = facing


func go_fish(spot: Variant, facing: float = 0.0) -> void:
	go_to(spot, &"fishing")
	arrival_snap = true
	arrival_facing = facing


func sit(chair: Variant, facing: float = 0.0) -> void:
	go_to(chair, &"sitting")
	arrival_snap = true
	arrival_facing = facing


func teleport_to(target: Variant, then_state: StringName = &"idle") -> void:
	state_engine.transition_to_new_state(&"idle")
	global_position = get_target_position(target)
	navigation_agent_2d.target_position = global_position
	velocity = Vector2.ZERO
	state_engine.transition_to_new_state(then_state)


func stop() -> void:
	if is_absent():
		return

	navigation_agent_2d.target_position = global_position
	state_engine.transition_to_new_state(&"idle")


func set_absent(value: bool) -> void:
	if value:
		state_engine.transition_to_new_state(&"absent")
	elif is_absent():
		state_engine.transition_to_new_state(&"idle")


func is_absent() -> bool:
	return get_state_name() == &"absent"


func set_dialogue(id: String) -> void:
	dialogue_id = id


func set_talking_enabled(value: bool) -> void:
	talking_enabled = value

	if day_manager != null and not day_manager.is_introduction:
		update_regular_talk_availability()
	elif not is_absent():
		talk_area.enabled = value


func get_regular_dialogue_id() -> String:
	if day_manager == null:
		return ""

	var day: int = day_manager.current_day

	if day < 1 or day > 4:
		return ""

	var current_state := get_state_name()
	var candidate: String = ""

	if current_state == &"fishing" and not day_manager.is_night:
		if not completed_dialogues.has("Fishing_rod_received_1"):
			return "Fishing_rod_received_1"

		if day >= 2:
			candidate = "Fisherman_day_%d_daytime_1" % day

	elif current_state == &"sitting" and day_manager.is_night:
		if day_manager.opening_night_finished:
			candidate = "Fisherman_day_%d_nighttime_1" % day

	if candidate.is_empty():
		return ""

	if completed_dialogues.has(candidate):
		return ""

	return candidate


func update_regular_talk_availability() -> void:
	if not talking_enabled or conversation_active or is_absent():
		talk_area.enabled = false
		return

	dialogue_id = get_regular_dialogue_id()
	talk_area.enabled = not dialogue_id.is_empty()


func talk(during_dinner: bool = false) -> void:
	if is_absent() or conversation_active or not talking_enabled:
		return

	if day_manager != null and day_manager.is_introduction:
		talk_during_introduction()
		return

	await play_regular_dialogue(during_dinner)


func play_regular_dialogue(during_dinner: bool = false) -> void:
	if not is_instance_valid(textbox):
		return

	var current_dialogue := get_regular_dialogue_id()

	if current_dialogue.is_empty():
		return

	if not textbox.call("show_line", current_dialogue):
		return

	conversation_active = true
	talk_area.enabled = false
	conversation_started.emit(during_dinner)

	await textbox.sequence_completed

	completed_dialogues[current_dialogue] = true
	conversation_active = false

	talked.emit(current_dialogue)

	finish_welcome()
	update_regular_talk_availability()


func talk_during_introduction() -> void:
	if not is_instance_valid(introduction_manager):
		return

	if not is_instance_valid(textbox):
		return

	if not introduction_manager.outdoor_encounter_completed:
		await play_outdoor_introduction()
		return

	if not introduction_manager.indoor_encounter_completed:
		if get_state_name() == &"sitting":
			await play_indoor_introduction()


func play_outdoor_introduction() -> void:
	if introduction_manager.outdoor_encounter_completed:
		return

	if not is_instance_valid(chair_seat):
		return

	if not textbox.call("show_line", "Fisherman_1"):
		return

	conversation_active = true
	talk_area.enabled = false
	conversation_started.emit(false)

	await textbox.sequence_completed

	introduction_manager.mark_outdoor_encounter_complete()

	conversation_active = false

	sit(chair_seat)

	talked.emit("Fisherman_1")


func play_indoor_introduction() -> void:
	if introduction_manager.indoor_encounter_completed:
		return

	if get_state_name() != &"sitting":
		return

	if not textbox.call("show_line", "Fisherman_inside_1"):
		return

	conversation_active = true
	talk_area.enabled = false
	conversation_started.emit(false)

	await textbox.sequence_completed

	introduction_manager.indoor_encounter_completed = true
	conversation_active = false

	talked.emit("Fisherman_inside_1")


func finish_walking() -> void:
	velocity = Vector2.ZERO

	if day_manager != null and day_manager.is_introduction:
		if arrival_state == &"sitting":
			if global_position.distance_to(arrival_position) > 24.0:
				push_warning("Branko could not reach ChairSeat during introduction.")
				stop()
				return

	if arrival_snap:
		global_position = arrival_position

	if arrival_facing != 0.0:
		face(arrival_facing)

	state_engine.transition_to_new_state(arrival_state)

	if day_manager != null and day_manager.is_introduction:
		if arrival_state == &"sitting":
			if is_instance_valid(introduction_manager):
				talk_area.enabled = (
					talking_enabled
					and not introduction_manager.indoor_encounter_completed
				)
	else:
		update_regular_talk_availability()

	arrived.emit(arrival_position)


func get_target_position(target: Variant) -> Vector2:
	if target is Node2D:
		return (target as Node2D).global_position

	return target


func face(direction_x: float) -> void:
	if direction_x > 0.0:
		animated_sprite_2d.flip_h = true
	elif direction_x < 0.0:
		animated_sprite_2d.flip_h = false


func update_bob(delta: float) -> void:
	if velocity.length_squared() > 0.0:
		bob_time += delta * bob_speed
		animated_sprite_2d.position.y = -absf(sin(bob_time)) * bob_height
	else:
		bob_time = 0.0
		animated_sprite_2d.position.y = 0.0


func play_animation(animation_name: StringName) -> void:
	if animated_sprite_2d.sprite_frames == null:
		return

	if animated_sprite_2d.sprite_frames.has_animation(animation_name):
		animated_sprite_2d.play(animation_name)


func _on_entered_new_state(state_name: StringName) -> void:
	state_changed.emit(state_name)


func _on_link_reached(details: Dictionary) -> void:
	global_position = details["link_exit_position"]


func _on_talk_area_interacted(_inventory_node: Inventory) -> void:
	talk()
