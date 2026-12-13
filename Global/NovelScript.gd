
extends Node

const SCRIPT_PATH := "res://Resources/Novel/Script Proses - Sheet1.csv"


func open_novel(id: String) -> PackedStringArray:
	if id.is_empty():
		return PackedStringArray()

	var file := FileAccess.open(SCRIPT_PATH, FileAccess.READ)

	if file == null:
		push_error("Narrative CSV not found.")
		return PackedStringArray()

	file.get_csv_line()

	while not file.eof_reached():
		var line := file.get_csv_line()

		if line.size() < 2:
			continue

		if line[0].strip_edges() == id:
			return line

	push_warning("Narrative ID not found: " + id)

	return PackedStringArray()


func get_text(id: String) -> String:
	var block := open_novel(id)

	if block.size() < 2:
		return ""

	return block[1]


func get_next_text(id: String) -> String:
	var block := open_novel(id)

	if block.size() < 3:
		return ""

	return block[2].strip_edges()
