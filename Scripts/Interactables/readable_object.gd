
extends InteractableArea
class_name ReadableObject

signal first_read

@export_group("Appearance")
@export var sprite_texture: Texture2D
@export var sprite_offset: Vector2 = Vector2.ZERO
@export var sprite_scale: Vector2 = Vector2.ONE

@export_group("Document")
@export var document_title: String = ""
@export_range(1, 2) var document_columns: int = 1
@export var responsibility_manager: ResponsibilityManager
@export var task_shortcut_enabled: bool = false

@export_group("Narrative")
@export var prose_id: String = ""
@export var day_manager: DayManager
@export var first_day: int = 1
@export var last_day: int = 12

@export_group("Additional Prose")
@export var additional_prose_id: String = ""
@export var additional_first_day: int = 1
@export var required_examined_head: FishermanHead

@export_group("Candle Light")
@export var candle_colour: Color = Color("#FFC17A")
@export var candle_radius: float = 32.0
@export var candle_energy: float = 0.65
@export var candle_offset: Vector2 = Vector2(0, -4)

@onready var object_sprite: Sprite2D = $Sprite2D
@onready var read_light: PointLight2D = $PointLight2D

var has_been_read: bool = false
var additional_prose_read: bool = false
var is_reading: bool = false

var completion_day: int = -1
var completed_today: Array[String] = []
var last_hearth_lit_day: int = -1


func _ready() -> void:
	super._ready()
	setup_sprite()
	setup_candle_light()
	update_read_light()

	set_process_unhandled_input(task_shortcut_enabled)

	if responsibility_manager != null:
		if responsibility_manager.hearth != null:
			responsibility_manager.hearth.hearth_lit.connect(
				_on_hearth_lit
			)

			if responsibility_manager.hearth.is_lit():
				_on_hearth_lit()


func _process(_delta: float) -> void:
	update_read_light()


func _unhandled_input(event: InputEvent) -> void:
	if not task_shortcut_enabled:
		return

	if not event.is_action_pressed("open_tasks", false, true):
		return

	if event.is_echo():
		return

	if get_tree().paused:
		return

	if day_manager == null:
		return

	if day_manager.get_world_stats().get_value_of(
		Stats.GAME_STATE
	) != Stats.GameState.PLAYING:
		return

	if not can_interact(null):
		return

	get_viewport().set_input_as_handled()

	open_readable()


func setup_sprite() -> void:
	if sprite_texture != null:
		object_sprite.texture = sprite_texture

	object_sprite.position = sprite_offset
	object_sprite.scale = sprite_scale


func setup_candle_light() -> void:
	var gradient := Gradient.new()

	gradient.set_color(0, Color("#FFFFFFFF"))
	gradient.set_color(1, Color("#FFFFFF00"))
	gradient.add_point(0.30, Color("#FFFFFFCC"))
	gradient.add_point(0.65, Color("#FFFFFF3B"))

	var texture := GradientTexture2D.new()

	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.gradient = gradient

	read_light.texture = texture
	read_light.texture_scale = candle_radius / 32.0
	read_light.color = candle_colour
	read_light.energy = candle_energy
	read_light.position = candle_offset
	read_light.blend_mode = Light2D.BLEND_MODE_ADD
	read_light.shadow_enabled = false


func update_read_light() -> void:
	if not enabled or day_manager == null:
		read_light.enabled = false
		return

	if is_reading or prose_id.is_empty():
		read_light.enabled = false
		return

	if day_manager.current_day < first_day:
		read_light.enabled = false
		return

	if day_manager.current_day > last_day:
		read_light.enabled = false
		return

	read_light.enabled = (
		not has_been_read
		or (
			can_read_additional_prose()
			and not additional_prose_read
		)
	)


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if day_manager == null:
		return false

	if is_reading or prose_id.is_empty():
		return false

	if day_manager.current_day < first_day:
		return false

	if day_manager.current_day > last_day:
		return false

	return true


func _on_interact(_inventory_node: Inventory) -> void:
	open_readable()


func open_readable() -> void:
	var narrative = get_tree().current_scene.get_node_or_null(
		"Textbox"
	)

	if narrative == null:
		push_warning("ReadableObject: Textbox not found.")
		return

	var prose_ids: Array[String] = [prose_id]
	var includes_additional_prose: bool = can_read_additional_prose()

	if includes_additional_prose:
		prose_ids.append(additional_prose_id)

	if not narrative.show_document(
		prose_ids,
		document_title,
		document_columns,
		get_completed_prose_ids(),
		get_hidden_prose_ids()
	):
		return

	is_reading = true

	if not has_been_read:
		has_been_read = true
		first_read.emit()

	if includes_additional_prose:
		additional_prose_read = true

	update_read_light()

	await narrative.sequence_completed

	is_reading = false
	update_read_light()


func _on_hearth_lit() -> void:
	if day_manager != null:
		last_hearth_lit_day = day_manager.current_day


func remember_completed(id: String) -> void:
	if id not in completed_today:
		completed_today.append(id)


func get_completed_prose_ids() -> Array[String]:
	if responsibility_manager == null or day_manager == null:
		return []

	if completion_day != day_manager.current_day:
		completion_day = day_manager.current_day
		completed_today.clear()

	var checklist: Dictionary = (
		responsibility_manager.get_applicable_checklist()
	)

	if checklist.get("writing", false):
		remember_completed("Responsibility_note_1")

	if checklist.get("eating", false):
		remember_completed("Responsibility_note_2")

	if all_matching_responsibilities_complete(
		checklist,
		"feeding_"
	):
		remember_completed("Responsibility_note_3")

	if checklist.has("heating"):
		if checklist.get("heating", false) \
			or last_hearth_lit_day == day_manager.current_day:
			remember_completed("Responsibility_note_5")

	if has_collected_resource_today(&"fishing_rod"):
		remember_completed("Responsibility_note_8")

	if has_collected_resource_today(&"axe"):
		remember_completed("Responsibility_note_9")

	if all_matching_responsibilities_complete(
		checklist,
		"petting_cat_"
	):
		remember_completed("Responsibility_note_12")

	if checklist.get("petting_branko", false):
		remember_completed("Responsibility_note_13")

	return completed_today


func get_hidden_prose_ids() -> Array[String]:
	var hidden_ids: Array[String] = []

	if responsibility_manager == null:
		return hidden_ids

	var checklist: Dictionary = (
		responsibility_manager.get_applicable_checklist()
	)

	if not has_matching_responsibilities(
		checklist,
		"feeding_"
	):
		hidden_ids.append("Responsibility_note_3")

	if not checklist.has("heating"):
		hidden_ids.append("Responsibility_note_5")

	if not resource_activity_available(&"fishing_rod"):
		hidden_ids.append("Responsibility_note_8")

	if not resource_activity_available(&"axe"):
		hidden_ids.append("Responsibility_note_9")

	if not has_matching_responsibilities(
		checklist,
		"petting_cat_"
	):
		hidden_ids.append("Responsibility_note_12")

	return hidden_ids


func has_matching_responsibilities(
	checklist: Dictionary,
	prefix: String
) -> bool:
	for responsibility in checklist:
		if String(responsibility).begins_with(prefix):
			return true

	return false


func all_matching_responsibilities_complete(
	checklist: Dictionary,
	prefix: String
) -> bool:
	var found := false

	for responsibility in checklist:
		if not String(responsibility).begins_with(prefix):
			continue

		found = true

		if not checklist[responsibility]:
			return false

	return found


func resource_activity_available(
	tool_id: StringName
) -> bool:
	if day_manager == null:
		return false

	var config := day_manager.get_day_config()

	if config == null or config.isolated:
		return false

	for node in get_tree().get_nodes_in_group(
		&"ResourceSource"
	):
		var source := node as ResourceSource

		if source == null:
			continue

		if source.required_item_id != tool_id:
			continue

		if source.enabled and source.is_available():
			return true

	return false


func has_collected_resource_today(
	tool_id: StringName
) -> bool:
	for node in get_tree().get_nodes_in_group(
		&"ResourceSource"
	):
		var source := node as ResourceSource

		if source == null:
			continue

		if source.required_item_id != tool_id:
			continue

		if source.has_generated_today():
			return true

	return false


func can_read_additional_prose() -> bool:
	if day_manager == null:
		return false

	if additional_prose_id.is_empty():
		return false

	if day_manager.current_day < additional_first_day:
		return false

	if required_examined_head != null:
		if not required_examined_head.has_been_examined:
			return false

	return true
