extends TutorialDisplay

enum DisplayMode { TUTORIAL, DILIGENCE, NEGLIGENCE, DOMESTIC }

@export_group("Feedback")
@export var feedback_duration := 3.0
@export var negligence_duration := 3.5
@export var fade_duration := 0.35
@export var diligence_colour := Color("#F3D28E")
@export var negligence_colour := Color("#D58C80")

@export_group("Domestic Thoughts")
@export_range(0.0, 15.0, 0.5) var domestic_thought_delay := 3.0
@export_range(1.0, 10.0, 0.5) var domestic_thought_duration := 4.0

const NEGLIGENCE_THRESHOLDS: Array[float] = [
	0.75, 0.50, 0.30, 0.20, 0.10
]

const MAX_NEGLIGENCE_ENDING := 8

const STORAGE_ACTIONS: Dictionary = {
	ItemResource.Category.FOOD: [
		&"store_food", "Tutorial_Store_Food"
	],
	ItemResource.Category.RESOURCE: [
		&"store_firewood", "Tutorial_Store_Firewood"
	],
	ItemResource.Category.NARRATIVE: [
		&"store_literature", "Tutorial_Store_Literature"
	]
}

@onready var introduction_manager: IntroductionManager = get_parent() as IntroductionManager

var inventory: Inventory
var responsibility_note: ResponsibilityNote

var targets_ready := false
var completed: Dictionary = {}
var storage_counts: Dictionary = {}

var sources: Array[ResourceSource] = []
var hearths: Array[Hearth] = []
var stoves: Array[Stove] = []
var tables: Array[DiningTable] = []
var cats: Array[CatInteraction] = []
var storages: Array[Storage] = []
var doors: Array[Door] = []

var feedback_remaining := 0.0
var completed_responsibilities: Dictionary = {}
var feedback_ids := PackedStringArray()

var pending_negligence := PackedStringArray()
var negligence_queue := PackedStringArray()

var display_mode := DisplayMode.TUTORIAL
var domestic_thoughts := DomesticThoughts.new()


func _ready() -> void:
	setup_display(80.0)
	hint_label.modulate.a = 0.0

	domestic_thoughts.delay = domestic_thought_delay
	domestic_thoughts.duration = domestic_thought_duration

	call_deferred("register_targets")


func register_targets() -> void:
	if not is_instance_valid(introduction_manager) or not is_instance_valid(introduction_manager.warmth_manager):
		return

	var player := introduction_manager.warmth_manager.get_parent()

	inventory = player.get_node_or_null(
		"Inventory"
	) as Inventory

	if inventory == null or get_tree().current_scene == null:
		return

	for node in get_tree().current_scene.find_children("*", "", true, false):
		if node is ResourceSource:
			sources.append(node)

			node.resource_generated.connect(
				_on_resource_generated.bind(node)
			)

		elif node is Hearth:
			hearths.append(node)

			node.hearth_lit.connect(
				_complete.bind(&"light_hearth")
			)

		elif node is Stove:
			stoves.append(node)

			node.food_cooked.connect(
				_complete.bind(&"cook_food")
			)

		elif node is DiningTable:
			tables.append(node)

			node.food_eaten.connect(
				func(_food): _complete(&"eat_food")
			)

		elif node is CatInteraction:
			cats.append(node)

			node.cat_fed.connect(
				func(_food): _complete(&"feed_cat")
			)

		elif node is Storage:
			storages.append(node)
			storage_counts[node] = node.get_item_count()

			node.storage_changed.connect(
				_on_storage_changed.bind(node)
			)

		elif node is Door:
			doors.append(node)

			node.door_unlocked.connect(
				_on_door_unlocked.bind(node)
			)

		elif node is HeldItemReader:
			node.document_read.connect(
				func(_item): _complete(&"read_document")
			)

		elif node is ResponsibilityNote:
			responsibility_note = node

	register_responsibility_feedback()

	targets_ready = true


# DISPLAY

func _process(delta: float) -> void:
	if not can_show_info():
		domestic_thoughts.interrupt()
		hint_label.modulate.a = 0.0
		hide()
		return

	# EPILOGUE THOUGHT
	if introduction_manager.day_manager.is_epilogue:
		var epilogue := get_tree().current_scene.get_node_or_null(
			"Systems/EpilogueManager"
		) as EpilogueManager

		var thought := ""

		if is_instance_valid(epilogue) and epilogue.novel_finished:
			thought = NovelScript.get_text(
				"Ending_Leave_Prompt"
			)

		update_display(
			thought,
			DisplayMode.DOMESTIC,
			delta
		)

		return

	# REGULAR THOUGHTS AND TUTORIALS
	var next_mode := DisplayMode.TUTORIAL
	var message := ""

	if is_eating():
		if is_eating_alone():
			message = get_domestic_message(delta, true)

			if not message.is_empty():
				next_mode = DisplayMode.DOMESTIC

	elif not negligence_queue.is_empty():
		next_mode = DisplayMode.NEGLIGENCE
		message = negligence_queue[0]

	elif feedback_remaining > 0.0:
		next_mode = DisplayMode.DILIGENCE
		message = get_feedback_message()

	else:
		message = get_domestic_message(delta)

		if not message.is_empty():
			next_mode = DisplayMode.DOMESTIC
		else:
			message = get_tutorial_message()

	if next_mode in [
		DisplayMode.DILIGENCE,
		DisplayMode.NEGLIGENCE
	]:
		domestic_thoughts.interrupt()

	var displayed := update_display(
		message,
		next_mode,
		delta
	)

	if displayed and next_mode in [
		DisplayMode.DILIGENCE,
		DisplayMode.NEGLIGENCE
	]:
		feedback_remaining = maxf(
			0.0,
			feedback_remaining - delta
		)

		if feedback_remaining == 0.0:
			advance_feedback(next_mode)


func get_domestic_message(
	delta: float,
	force: bool = false
) -> String:
	return domestic_thoughts.get_message(
		introduction_manager.day_manager,
		introduction_manager.warmth_manager,
		delta,
		force
	)


func advance_feedback(mode: DisplayMode) -> void:
	if mode == DisplayMode.NEGLIGENCE:
		negligence_queue.remove_at(0)

		if not negligence_queue.is_empty():
			feedback_remaining = negligence_duration

		elif not feedback_ids.is_empty():
			feedback_remaining = feedback_duration

	else:
		feedback_ids.clear()


func update_display(
	message: String,
	next_mode: DisplayMode,
	delta: float
) -> bool:
	var fade_step := delta / maxf(
		fade_duration,
		0.001
	)

	var changing_message := (
		next_mode == DisplayMode.NEGLIGENCE
		and hint_label.text != message
	)

	if display_mode != next_mode or changing_message:
		if hint_label.modulate.a > 0.0:
			hint_label.modulate.a = move_toward(
				hint_label.modulate.a,
				0.0,
				fade_step
			)

			return false

		display_mode = next_mode

	if message.is_empty():
		hint_label.modulate.a = 0.0
		hide()
		return false

	hint_label.text = message

	hint_label.add_theme_color_override(
		"font_color",
		get_display_colour()
	)

	if next_mode == DisplayMode.TUTORIAL:
		hint_label.modulate.a = 1.0

	else:
		hint_label.modulate.a = move_toward(
			hint_label.modulate.a,
			1.0,
			fade_step
		)

	visible = hint_label.modulate.a > 0.0

	return hint_label.modulate.a >= 1.0


func get_display_colour() -> Color:
	match display_mode:
		DisplayMode.DILIGENCE:
			return diligence_colour

		DisplayMode.NEGLIGENCE:
			return negligence_colour

		DisplayMode.DOMESTIC:
			if introduction_manager.day_manager.is_epilogue:
				return diligence_colour

			return diligence_colour if domestic_thoughts.is_comforting_thought() else negligence_colour

	return font_colour


func get_tutorial_message() -> String:
	if not GameData.tutorials_enabled:
		return ""

	var item := inventory.get_top_item()

	return combine_hints([
		get_hint(item) if item != null else "",
		get_responsibility_hint(),
		introduction_manager.get_pause_tutorial_hint()
	])


func can_show_info() -> bool:
	if not targets_ready or not is_instance_valid(inventory):
		return false

	var day := introduction_manager.day_manager

	if day == null or day.is_introduction:
		return false

	# Day 13 has no running timer, but thoughts
	# should remain available.
	if not day.timer_running and not day.is_epilogue:
		return false

	if get_tree().paused or introduction_manager.day_transition.transition_running:
		return false

	if day.get_world_stats().get_value_of(
		Stats.GAME_STATE
	) != Stats.GameState.PLAYING:
		return false

	return is_eating() or (
		not inventory.get_parent().activity_active
		and inventory.statistic_list.get_value_of("canmove") == true
	)


func is_eating() -> bool:
	if not is_instance_valid(inventory):
		return false

	var player := inventory.get_parent()

	return (
		player.get("activity_active") == true
		and player.get("activity_animation") == &"eating"
	)


func is_eating_alone() -> bool:
	if not is_eating():
		return false

	for table in tables:
		if not is_instance_valid(table):
			continue

		var fisherman = table.get("fisherman")

		if (
			is_instance_valid(fisherman)
			and fisherman.is_visible_in_tree()
			and fisherman.get_state_name() == &"sitting"
		):
			return false

	return true


# RESPONSIBILITY FEEDBACK

func register_responsibility_feedback() -> void:
	if not is_instance_valid(responsibility_note):
		return

	var manager := responsibility_note.responsibility_manager

	if manager == null:
		return

	manager.day_manager.day_started.connect(
		_reset_responsibility_feedback
	)

	manager.responsibilities_evaluated.connect(
		_on_responsibilities_evaluated
	)

	manager.typewriter.writing_performed.connect(
		_on_responsibility_changed
	)

	manager.hunger_manager.player_ate.connect(
		_on_responsibility_changed
	)

	manager.hearth.hearth_lit.connect(
		_on_responsibility_changed
	)

	for cat in manager.cats:
		cat.cat_ate.connect(
			_on_responsibility_changed
		)

		cat.cat_petted.connect(
			_on_responsibility_changed
		)

	if manager.fisherman_head != null:
		manager.fisherman_head.head_petted.connect(
			_on_responsibility_changed
		)


func _reset_responsibility_feedback(_day: int) -> void:
	completed_responsibilities.clear()
	feedback_ids.clear()

	negligence_queue = pending_negligence.duplicate()
	pending_negligence.clear()

	feedback_remaining = (
		negligence_duration
		if not negligence_queue.is_empty()
		else 0.0
	)


func note_diligence(
	text_id: String,
	repeatable: bool = false
) -> void:
	if not repeatable and completed_responsibilities.has(text_id):
		return

	completed_responsibilities[text_id] = true

	if text_id not in feedback_ids:
		feedback_ids.append(text_id)

	if negligence_queue.is_empty():
		feedback_remaining = feedback_duration


func _on_responsibility_changed(_day: int = -1) -> void:
	var day := introduction_manager.day_manager

	if day.is_introduction or day.is_epilogue or not responsibility_note.has_been_read:
		return

	var checklist := responsibility_note.responsibility_manager.get_applicable_checklist()

	var tasks := {
		"Diligence_Writing": checklist.get("writing", false),
		"Diligence_Meals": checklist.get("eating", false),
		"Diligence_Heating": checklist.get("heating", false),
		"Diligence_Feeding_Cats": group_completed(
			checklist,
			"feeding_"
		),
		"Diligence_Comforting_Cats": group_completed(
			checklist,
			"petting_cat_"
		),
		"Diligence_Branko": checklist.get(
			"petting_branko",
			false
		)
	}

	for text_id in tasks:
		if tasks[text_id]:
			note_diligence(text_id)


func group_completed(
	checklist: Dictionary,
	prefix: String
) -> bool:
	var found := false

	for task in checklist:
		if String(task).begins_with(prefix):
			if not checklist[task]:
				return false

			found = true

	return found


func get_feedback_message() -> String:
	var thoughts := PackedStringArray()

	for text_id in feedback_ids:
		thoughts.append(
			NovelScript.get_text(text_id)
		)

	var shortcut := ""

	if GameData.tutorials_enabled:
		shortcut = NovelScript.get_text(
			"Feedback_Check_Responsibilities"
		) % InputSettings.get_tutorial_binding_text(
			"open_tasks"
		)

	return combine_hints([
		" ".join(thoughts),
		shortcut
	])


func _on_responsibilities_evaluated(
	_day: int,
	_penalty: float,
	penalties: Dictionary
) -> void:
	pending_negligence.clear()

	var neglected_ids := PackedStringArray()

	for task in penalties:
		var id := String(task)

		if id.begins_with("feeding_"):
			id = "feeding_cats"

		elif id.begins_with("petting_") and id != "petting_branko":
			id = "petting_cats"

		var text_id := "Negligence_Action_" + id

		if text_id not in neglected_ids and not NovelScript.get_text(text_id).is_empty():
			neglected_ids.append(text_id)

	var starting_severity := get_negligence_severity()

	var template := NovelScript.get_text(
		"Feedback_Negligence_Template"
	)

	for i in range(neglected_ids.size()):
		var severity := mini(
			starting_severity + i,
			MAX_NEGLIGENCE_ENDING
		)

		pending_negligence.append(
			template % [
				NovelScript.get_text(
					neglected_ids[i]
				),
				NovelScript.get_text(
					"Negligence_Ending_%d" % severity
				)
			]
		)


func get_negligence_severity() -> int:
	var sanity_manager := responsibility_note.responsibility_manager.sanity_manager

	if not is_instance_valid(sanity_manager):
		return 0

	var ratio := sanity_manager.get_sanity_ratio()
	var severity := 0

	for threshold in NEGLIGENCE_THRESHOLDS:
		if ratio < threshold:
			severity += 1

	return severity


func get_responsibility_hint() -> String:
	if not is_instance_valid(responsibility_note):
		return ""

	if responsibility_note.needs_discovery_tutorial():
		return NovelScript.get_text(
			"Tutorial_Discover_Responsibilities"
		)

	if responsibility_note.needs_shortcut_tutorial():
		return tutorial_hint(
			"open_tasks",
			"Tutorial_Check_Responsibilities"
		)

	return ""


# ITEM TUTORIALS

func get_hint(item: ItemResource) -> String:
	var actions := PackedStringArray()
	var readable := item as ReadableItemResource

	if readable != null and not is_completed(&"read_document"):
		if not readable.get_prose_ids(
			introduction_manager.day_manager.current_day
		).is_empty():
			return tutorial_hint(
				"read_held_item",
				"Tutorial_Read"
			)

	if not item.item_id.is_empty() and can_use_source(item.item_id):
		match item.item_id:
			&"fishing_rod":
				actions.append(
					NovelScript.get_text(
						"Tutorial_Fishing"
					)
				)

			&"axe":
				actions.append(
					NovelScript.get_text(
						"Tutorial_Woodcutting"
					)
				)

			_:
				actions.append(
					NovelScript.get_text(
						"Tutorial_Use_Item"
					) % item.name
				)

	if item.item_id == &"firewood" and can_hint(&"light_hearth", hearths):
		actions.append(
			NovelScript.get_text(
				"Tutorial_Light_Hearth"
			)
		)

	if item.can_be_cooked and can_hint(&"cook_food", stoves):
		actions.append(
			NovelScript.get_text(
				"Tutorial_Cook"
			)
		)

	if item.edible_by_sophia and can_hint(&"eat_food", tables):
		actions.append(
			NovelScript.get_text(
				"Tutorial_Eat"
			)
		)

	if item.edible_by_cats and can_hint(&"feed_cat", cats):
		actions.append(
			NovelScript.get_text(
				"Tutorial_Feed_Cat"
			)
		)

	if item.category == ItemResource.Category.KEY and not is_completed(key_action(item.item_id)):
		for door in doors:
			if is_instance_valid(door) and door.locked and door.key_id == item.item_id and door.can_interact(inventory):
				actions.append(
					NovelScript.get_text(
						"Tutorial_Unlock_Door"
					)
				)

				break

	var storage_id := storage_action(item.category)

	if not storage_id.is_empty() and can_hint(storage_id, storages):
		actions.append(
			NovelScript.get_text(
				String(
					STORAGE_ACTIONS[item.category][1]
				)
			)
		)

	if actions.is_empty():
		return ""

	return InputSettings.get_tutorial_hint(
		"action_primary",
		" / ".join(actions)
	)


func can_hint(
	action: StringName,
	targets: Array
) -> bool:
	return (
		not is_completed(action)
		and any_can_interact(targets)
	)


func any_can_interact(targets: Array) -> bool:
	for target in targets:
		if is_instance_valid(target) and target.can_interact(inventory):
			return true

	return false


func can_use_source(item_id: StringName) -> bool:
	if is_completed(source_action(item_id)):
		return false

	for source in sources:
		if is_instance_valid(source) and source.required_item_id == item_id and source.can_interact(inventory):
			return true

	return false


func source_action(item_id: StringName) -> StringName:
	return StringName(
		"use_" + String(item_id)
	)


func key_action(item_id: StringName) -> StringName:
	return StringName(
		"unlock_" + String(item_id)
	)


func storage_action(category: ItemResource.Category) -> StringName:
	if STORAGE_ACTIONS.has(category):
		return STORAGE_ACTIONS[category][0]

	return &""


func is_completed(action: StringName) -> bool:
	return completed.get(action, false)


func _complete(action: StringName) -> void:
	if not introduction_manager.day_manager.is_introduction and not action.is_empty():
		completed[action] = true


func _on_resource_generated(
	_item: ItemNode,
	source: ResourceSource
) -> void:
	if source.required_item_id.is_empty():
		return

	_complete(
		source_action(source.required_item_id)
	)

	if not is_instance_valid(responsibility_note) or not responsibility_note.has_been_read:
		return

	match source.required_item_id:
		&"fishing_rod":
			note_diligence(
				"Diligence_Fishing",
				true
			)

		&"axe":
			note_diligence(
				"Diligence_Woodcutting",
				true
			)


func _on_door_unlocked(door: Door) -> void:
	if not door.key_id.is_empty() and inventory.has_item_id(door.key_id):
		_complete(
			key_action(door.key_id)
		)


func _on_storage_changed(storage: Storage) -> void:
	var previous_count: int = storage_counts.get(
		storage,
		0
	)

	var current_count := storage.get_item_count()

	storage_counts[storage] = current_count

	if current_count > previous_count:
		_complete(
			storage_action(storage.accepted_category)
		)
