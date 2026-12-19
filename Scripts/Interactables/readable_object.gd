
extends InteractableArea
class_name ReadableObject

signal first_read

enum PresentationMode {
	DOCUMENT,
	NARRATIVE
}

@export_group("Appearance")
@export var sprite_texture: Texture2D
@export var sprite_offset: Vector2 = Vector2.ZERO
@export var sprite_scale: Vector2 = Vector2.ONE

@export_group("Presentation")
@export var presentation_mode: PresentationMode = PresentationMode.DOCUMENT
@export var read_once: bool = false
@export var disappear_after_reading: bool = false

@export_group("Document")
@export var document_title: String = ""
@export_range(1, 2) var document_columns: int = 1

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


func _ready() -> void:
	super._ready()
	setup_sprite()
	setup_candle_light()
	update_read_light()


func _process(_delta: float) -> void:
	update_read_light()


func setup_sprite() -> void:
	if sprite_texture != null:
		object_sprite.texture = sprite_texture

	object_sprite.position = sprite_offset
	object_sprite.scale = sprite_scale


func setup_candle_light() -> void:
	CandleLight.configure(read_light, candle_colour, candle_radius, candle_energy, candle_offset)


func is_available() -> bool:
	if not enabled or day_manager == null:
		return false

	if prose_id.is_empty():
		return false

	var current_day := day_manager.current_day

	return current_day >= first_day and current_day <= last_day


func can_open_readable() -> bool:
	return (
		is_available()
		and not is_reading
		and not (
			has_been_read
			and (read_once or disappear_after_reading)
		)
	)


func has_unread_prose() -> bool:
	return (
		not has_been_read
		or (
			can_read_additional_prose()
			and not additional_prose_read
		)
	)


func update_read_light() -> void:
	read_light.enabled = (
		can_open_readable()
		and has_unread_prose()
	)


func can_interact(inventory_node: Inventory) -> bool:
	return (
		super.can_interact(inventory_node)
		and can_open_readable()
	)


func _on_interact(_inventory_node: Inventory) -> void:
	open_readable()


func open_readable() -> void:
	if not can_open_readable():
		return

	var narrative = get_tree().current_scene.get_node_or_null(
		"Textbox"
	)

	if narrative == null:
		push_warning("ReadableObject: Textbox not found.")
		return

	var includes_additional_prose := can_read_additional_prose()
	var opened := false

	match presentation_mode:
		PresentationMode.DOCUMENT:
			var prose_ids: Array[String] = [prose_id]

			if includes_additional_prose:
				prose_ids.append(additional_prose_id)

			opened = show_document(narrative, prose_ids)

		PresentationMode.NARRATIVE:
			opened = narrative.show_line(prose_id)

	if not opened:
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

	if disappear_after_reading:
		hide()

	update_read_light()


func show_document(narrative, prose_ids: Array[String]) -> bool:
	return narrative.show_document(
		prose_ids,
		document_title,
		document_columns
	)


func can_read_additional_prose() -> bool:
	if presentation_mode != PresentationMode.DOCUMENT:
		return false

	if day_manager == null or additional_prose_id.is_empty():
		return false

	if day_manager.current_day < additional_first_day:
		return false

	if required_examined_head != null:
		return required_examined_head.has_been_examined

	return true
