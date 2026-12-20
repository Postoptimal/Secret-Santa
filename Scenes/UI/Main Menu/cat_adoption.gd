extends CanvasLayer

@onready var cat_namer_01: LineEdit = $"Paper/PaperMarg/PrimaContainer/CatContainer01/CatStats/Government Name/NameEdit"
@onready var cat_namer_02: LineEdit = $"Paper/PaperMarg/PrimaContainer/CatContainer02/CatStats/Government Name/NameEdit"
@onready var sound: AudioStream = preload("res://Assets/Audio/SFX/UI/menu_click.wav")
@onready var tut_butt: Panel = $Paper/PaperMarg/PrimaContainer/HBoxContainer/Panel
@onready var rough_mode_toggle: CheckBox = $Paper/PaperMarg/PrimaContainer/RoughModeToggle
@onready var rough_mode_warning: Label = $Paper/PaperMarg/PrimaContainer/RoughModeWarning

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

	# Keep the adoption form's existing custom tutorial checkbox.
	var style := tut_butt.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	tut_butt.add_theme_stylebox_override("panel", style)
	update_tutorial_checkbox()

	rough_mode_toggle.toggled.connect(_on_rough_mode_toggled)
	visibility_changed.connect(_on_visibility_changed)
	reset_rough_mode()


func _on_panel_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed():
		toggle_tutorial()


func toggle_tutorial() -> void:
	tut_on = not tut_on
	update_tutorial_checkbox()


func update_tutorial_checkbox() -> void:
	var style := tut_butt.get_theme_stylebox("panel") as StyleBoxFlat
	style.bg_color = Color.DIM_GRAY if tut_on else Color.TRANSPARENT


func reset_rough_mode() -> void:
	rough_mode_toggle.set_pressed_no_signal(false)
	rough_mode_warning.hide()


func _on_rough_mode_toggled(enabled: bool) -> void:
	rough_mode_warning.visible = enabled


func _on_visibility_changed() -> void:
	if is_node_ready() and visible:
		reset_rough_mode()


func _on_return_pressed() -> void:
	hide()


func _on_play_pressed() -> void:
	if SceneManager.is_changing_scene:
		return

	GameData.set_cat_names(cat_namer_01.text, cat_namer_02.text)
	GameData.set_tutorials_enabled(tut_on)
	GameBalance.configure_new_game(rough_mode_toggle.button_pressed)

	SfxPlayer.play(sound)
	SceneManager.go("main", 1.0)
