extends CanvasLayer

@onready var tut_butt = $Paper/PaperMarg/PrimaContainer/HBoxContainer/Panel
var tut_on: bool = false

func _on_button_toggled(toggled_on: bool) -> void:
	pass


func _on_panel_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed():
		toggle_tutorial()
		
func toggle_tutorial() -> void:
	tut_on = !tut_on

	if tut_on:
		tut_butt.get_theme_stylebox("panel").bg_color = Color.DIM_GRAY
	else:
		tut_butt.get_theme_stylebox("panel").bg_color = Color.TRANSPARENT
