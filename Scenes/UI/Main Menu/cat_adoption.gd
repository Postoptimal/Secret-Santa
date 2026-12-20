extends CanvasLayer

@onready var cat_namer_01 = $"Paper/PaperMarg/PrimaContainer/CatContainer01/CatStats/Government Name/NameEdit"
@onready var cat_namer_02 = $"Paper/PaperMarg/PrimaContainer/CatContainer02/CatStats/Government Name/NameEdit"
@onready var sound = load("res://Assets/Audio/SFX/UI/menu_click.wav")
@onready var tut_butt = $Paper/PaperMarg/PrimaContainer/HBoxContainer/Panel

var tut_on: bool = GameData.tutorials_enabled

func _ready() -> void:
	if GameData.cat_1_name != GameData.DEFAULT_CAT_1_NAME:
		cat_namer_01.text = GameData.cat_1_name
	else:
		cat_namer_01.placeholder_text = "Insert Name"
		
	if GameData.cat_2_name != GameData.DEFAULT_CAT_2_NAME:
		cat_namer_02.text = GameData.cat_2_name
	else:
		cat_namer_02.placeholder_text = "Insert Name"
		
	if tut_on: tut_butt.get_theme_stylebox("panel").bg_color = Color.DIM_GRAY
	else: tut_butt.get_theme_stylebox("panel").bg_color = Color.TRANSPARENT

func _on_panel_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed():
		toggle_tutorial()
		
func toggle_tutorial() -> void:
	tut_on = !tut_on

	if tut_on:
		tut_butt.get_theme_stylebox("panel").bg_color = Color.DIM_GRAY
	else:
		tut_butt.get_theme_stylebox("panel").bg_color = Color.TRANSPARENT


func _on_return_pressed() -> void:
	$".".visible = false

func _on_play_pressed() -> void:

	GameData.cat_1_name = cat_namer_01.text
	GameData.cat_2_name = cat_namer_02.text
	GameData.tutorials_enabled = tut_on
	
	if SceneManager.is_changing_scene: return
	else:
		SfxPlayer.play(sound)
		SceneManager.go("main",1.0)
