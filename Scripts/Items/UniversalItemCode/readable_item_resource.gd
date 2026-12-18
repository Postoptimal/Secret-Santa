extends ItemResource
class_name ReadableItemResource

@export_group("Reading")
@export var document_title: String = ""
@export_range(1, 2) var document_columns: int = 1
@export var prose_id: String = ""

@export_group("Additional Prose")
@export var additional_prose_id: String = ""
@export var additional_first_day: int = 1
@export var additional_prose_tint: Color = Color.WHITE


func has_additional_prose(current_day: int) -> bool:
	return not additional_prose_id.is_empty() and current_day >= additional_first_day


func get_prose_ids(current_day: int) -> Array[String]:
	var ids: Array[String] = []
	if not prose_id.is_empty():
		ids.append(prose_id)
	if has_additional_prose(current_day):
		ids.append(additional_prose_id)
	return ids


func get_display_tint(current_day: int) -> Color:
	return additional_prose_tint if has_additional_prose(current_day) else Color.WHITE
