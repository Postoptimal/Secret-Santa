extends Node

const SCRIPT_PATH := "res://Resources/Novel/Script_Proses_Sheet1.csv"
const INTERFACE_PATH := "res://Resources/Novel/Interface_Text.csv"

var blocks: Dictionary = {}
var loaded := false


func _ready() -> void:
	load_scripts()


func load_scripts() -> void:
	if loaded:
		return

	loaded = true
	load_csv(SCRIPT_PATH)
	load_csv(INTERFACE_PATH)


func load_csv(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)

	if file == null:
		push_error("Text CSV not found: " + path)
		return

	file.get_csv_line()

	while not file.eof_reached():
		var row := file.get_csv_line()

		if row.size() < 2:
			continue

		var id := row[0].strip_edges()

		if id.is_empty() or blocks.has(id):
			continue

		blocks[id] = row


func get_block(id: String) -> PackedStringArray:
	if id.is_empty():
		return PackedStringArray()

	load_scripts()

	if not blocks.has(id):
		push_warning("Text ID not found: " + id)
		blocks[id] = PackedStringArray()

	return blocks[id]


func open_novel(id: String) -> PackedStringArray:
	return get_block(id).duplicate()


func get_text(id: String) -> String:
	var block := get_block(id)
	return block[1] if block.size() >= 2 else ""


func get_next_text(id: String) -> String:
	var block := get_block(id)
	return block[2].strip_edges() if block.size() >= 3 else ""
