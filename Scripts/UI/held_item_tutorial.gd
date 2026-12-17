
extends CanvasLayer

@export_group("Appearance")
@export var font_size: int = 14
@export var font_colour: Color = Color("#F2E5CC")
@export var outline_colour: Color = Color("#211A15")
@export var outline_size: int = 4
@export var bottom_margin: float = 12.0

@onready var introduction_manager: IntroductionManager = get_parent() as IntroductionManager

var hint_label: Label
var inventory: Inventory
var responsibility_note: ResponsibilityNote
var targets_ready: bool = false
var completed: Dictionary = {}
var sources: Array[ResourceSource] = []
var hearths: Array[Hearth] = []
var stoves: Array[Stove] = []
var tables: Array[DiningTable] = []
var cats: Array[CatInteraction] = []
var storages: Array[Storage] = []
var doors: Array[Door] = []
var storage_counts: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15

	create_hint_label()
	hide()

	call_deferred("register_targets")


func create_hint_label() -> void:
	hint_label = Label.new()
	add_child(hint_label)

	hint_label.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_WIDE
	)

	hint_label.offset_left = 12.0
	hint_label.offset_right = -12.0
	hint_label.offset_top = -bottom_margin - 80.0
	hint_label.offset_bottom = -bottom_margin

	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	hint_label.add_theme_font_size_override("font_size", font_size)
	hint_label.add_theme_color_override("font_color", font_colour)
	hint_label.add_theme_color_override("font_outline_color", outline_colour)
	hint_label.add_theme_constant_override("outline_size", outline_size)


func register_targets() -> void:
	if not is_instance_valid(introduction_manager):
		return

	if not is_instance_valid(introduction_manager.warmth_manager):
		return

	var player := introduction_manager.warmth_manager.get_parent()

	inventory = player.get_node_or_null("Inventory") as Inventory

	if inventory == null or get_tree().current_scene == null:
		return

	for node in get_tree().current_scene.find_children("*", "", true, false):
		if node is ResourceSource:
			var source := node as ResourceSource
			sources.append(source)
			source.resource_generated.connect(
				_on_resource_generated.bind(source)
			)

		elif node is Hearth:
			var hearth := node as Hearth
			hearths.append(hearth)
			hearth.hearth_lit.connect(
				_complete.bind(&"light_hearth")
			)

		elif node is Stove:
			var stove := node as Stove
			stoves.append(stove)
			stove.food_cooked.connect(
				_complete.bind(&"cook_food")
			)

		elif node is DiningTable:
			var table := node as DiningTable
			tables.append(table)
			table.food_eaten.connect(_on_food_eaten)

		elif node is CatInteraction:
			var cat := node as CatInteraction
			cats.append(cat)
			cat.cat_fed.connect(_on_cat_fed)

		elif node is Storage:
			var storage := node as Storage
			storages.append(storage)

			storage_counts[storage] = storage.get_item_count()

			storage.storage_changed.connect(
				_on_storage_changed.bind(storage)
			)

		elif node is Door:
			var door := node as Door
			doors.append(door)
			door.door_unlocked.connect(
				_on_door_unlocked.bind(door)
			)

		elif node is HeldItemReader:
			var reader := node as HeldItemReader
			reader.document_read.connect(_on_document_read)

		elif node is ResponsibilityNote:
			responsibility_note = node as ResponsibilityNote

	targets_ready = true



func _process(_delta: float) -> void:
	if not can_show_tutorial():
		hide()
		return

	var hints := PackedStringArray()

	var item := inventory.get_top_item()

	if item != null:
		var item_hint := get_hint(item)

		if not item_hint.is_empty():
			hints.append(item_hint)

	var responsibility_hint := get_responsibility_hint()

	if not responsibility_hint.is_empty():
		hints.append(responsibility_hint)

	var pause_hint := introduction_manager.get_pause_tutorial_hint()

	if not pause_hint.is_empty():
		hints.append(pause_hint)

	if hints.is_empty():
		hide()
		return

	var message := "\n".join(hints)

	if hint_label.text != message:
		hint_label.text = message

	show()



func get_responsibility_hint() -> String:
	if not is_instance_valid(responsibility_note):
		return ""

	if responsibility_note.needs_discovery_tutorial():
		return "Check your responsibilities on the table"

	if responsibility_note.needs_shortcut_tutorial():
		return InputSettings.get_tutorial_hint(
			"open_tasks",
			"Review your responsibilities"
		)

	return ""


func can_show_tutorial() -> bool:
	if not GameData.tutorials_enabled:
		return false

	if not targets_ready or not is_instance_valid(inventory):
		return false

	var day_manager := introduction_manager.day_manager

	if day_manager == null or day_manager.is_introduction:
		return false

	if not day_manager.timer_running or get_tree().paused:
		return false

	if introduction_manager.day_transition.transition_running:
		return false

	if day_manager.get_world_stats().get_value_of(
		Stats.GAME_STATE
	) != Stats.GameState.PLAYING:
		return false

	var player := inventory.get_parent()

	if player.get("activity_active") == true:
		return false

	return inventory.statistic_list.get_value_of("canmove") == true


func get_hint(item: ItemResource) -> String:
	var actions := PackedStringArray()

	var readable := item as ReadableItemResource

	if readable != null and not is_completed(&"read_document"):
		if not readable.get_prose_ids(
			introduction_manager.day_manager.current_day
		).is_empty():
			return InputSettings.get_tutorial_hint(
				"read_held_item",
				"Read"
			)

	if not item.item_id.is_empty() and can_use_source(item.item_id):
		match item.item_id:
			&"fishing_rod":
				actions.append("Fish at the lake")
			&"axe":
				actions.append("Chop wood")
			_:
				actions.append("Use " + item.name)

	if item.item_id == &"firewood" and not is_completed(&"light_hearth"):
		for hearth in hearths:
			if is_instance_valid(hearth) and hearth.can_interact(inventory):
				actions.append("Light the hearth")
				break

	if item.can_be_cooked and not is_completed(&"cook_food"):
		for stove in stoves:
			if is_instance_valid(stove) and stove.can_interact(inventory):
				actions.append("Cook at the stove")
				break

	if item.edible_by_sophia and not is_completed(&"eat_food"):
		for table in tables:
			if is_instance_valid(table) and table.can_interact(inventory):
				actions.append("Eat at the table")
				break

	if item.edible_by_cats and not is_completed(&"feed_cat"):
		for cat in cats:
			if is_instance_valid(cat) and cat.can_interact(inventory):
				actions.append("Feed a cat")
				break

	if item.category == ItemResource.Category.KEY and not is_completed(
		key_action(item.item_id)
	):
		for door in doors:
			if is_instance_valid(door) and door.locked and door.key_id == item.item_id:
				if door.can_interact(inventory):
					actions.append("Unlock the matching door")
					break

	var storage_id := storage_action(item.category)

	if not storage_id.is_empty() and not is_completed(storage_id):
		for storage in storages:
			if is_instance_valid(storage) and storage.can_interact(inventory):
				match item.category:
					ItemResource.Category.FOOD:
						actions.append("Store food")
					ItemResource.Category.RESOURCE:
						actions.append("Store firewood")
					ItemResource.Category.NARRATIVE:
						actions.append("Store in the bookcase")
				break

	if actions.is_empty():
		return ""

	return InputSettings.get_tutorial_hint(
		"action_primary",
		" / ".join(actions)
	)


func can_use_source(item_id: StringName) -> bool:
	if is_completed(source_action(item_id)):
		return false

	for source in sources:
		if is_instance_valid(source) and source.required_item_id == item_id:
			if source.can_interact(inventory):
				return true

	return false


func source_action(item_id: StringName) -> StringName:
	return StringName("use_" + String(item_id))


func key_action(item_id: StringName) -> StringName:
	return StringName("unlock_" + String(item_id))


func storage_action(category: ItemResource.Category) -> StringName:
	match category:
		ItemResource.Category.FOOD:
			return &"store_food"
		ItemResource.Category.RESOURCE:
			return &"store_firewood"
		ItemResource.Category.NARRATIVE:
			return &"store_literature"

	return &""


func is_completed(action: StringName) -> bool:
	return completed.get(action, false) == true


func _complete(action: StringName) -> void:
	if introduction_manager.day_manager.is_introduction:
		return

	if not action.is_empty():
		completed[action] = true


func _on_resource_generated(
	_item: ItemNode,
	source: ResourceSource
) -> void:
	if not source.required_item_id.is_empty():
		_complete(source_action(source.required_item_id))


func _on_food_eaten(_food: ItemResource) -> void:
	_complete(&"eat_food")


func _on_cat_fed(_food: ItemResource) -> void:
	_complete(&"feed_cat")


func _on_door_unlocked(door: Door) -> void:
	if not door.key_id.is_empty() and inventory.has_item_id(door.key_id):
		_complete(key_action(door.key_id))


func _on_storage_changed(storage: Storage) -> void:
	var previous_count: int = storage_counts.get(storage, 0)
	var current_count := storage.get_item_count()

	storage_counts[storage] = current_count

	if current_count > previous_count:
		_complete(storage_action(storage.accepted_category))


func _on_document_read(_item: ReadableItemResource) -> void:
	_complete(&"read_document")
