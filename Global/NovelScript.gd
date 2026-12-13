extends Node

var line: PackedStringArray
var text: String
var next_line:String

func open_novel(id:String):
	var script = FileAccess.open("res://Resources/Novel/Script Proses - Sheet1.csv", FileAccess.READ)
	if not script:
		push_error("Script not found!")
		return PackedStringArray()

	
	while not script.eof_reached():
		line = script.get_csv_line()
		if line[0] == id:
			return line
	push_error("No ID found in script: ", id)
	return PackedStringArray()

func _ready() -> void:
	#print_text("Example1")
	pass

# Call the corresponding prose from the Script CSV file with id
func get_text(id:String):
	var block = open_novel(id)
	if block.size() < 2:
		push_error("Block malformed/wrong format")
		return
	
	if block:
		#text = block[1]
		#print(text+ "current id: "+ block[0])
		#if block.size() >= 3:
		return block[1]
	else:
		print("Block not found")
		return

func get_next_text(id: String):
	var block = open_novel(id)
	if block.size() < 3:
		return
	next_line = block[2]
	if not next_line:
		return
	return next_line

	
	
