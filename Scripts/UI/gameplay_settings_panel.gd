
extends PanelContainer
class_name GameplaySettingsPanel

signal confirmed
signal cancelled

@export var new_game_mode: bool = false

@onready var title_label: Label = %TitleLabel
@onready var cat_1_name: LineEdit = %Cat1Name
@onready var cat_2_name: LineEdit = %Cat2Name
@onready var tutorial_toggle: CheckButton = %TutorialToggle
@onready var apply_button: Button = %ApplyButton
@onready var back_button: Button = %BackButton


func _ready() -> void:
	apply_button.pressed.connect(apply_settings)
	back_button.pressed.connect(cancel_settings)

	visibility_changed.connect(_on_visibility_changed)

	configure_presentation()
	load_settings()


func configure_presentation() -> void:
	if new_game_mode:
		title_label.text = "Before you begin"
		apply_button.text = "Start Game"
	else:
		title_label.text = "Gameplay Settings"
		apply_button.text = "Apply Settings"

	back_button.text = "Back"


func load_settings() -> void:
	cat_1_name.text = GameData.cat_1_name
	cat_2_name.text = GameData.cat_2_name

	tutorial_toggle.set_pressed_no_signal(
		GameData.tutorials_enabled
	)


func apply_settings() -> void:
	var first_name := cat_1_name.text
	var second_name := cat_2_name.text
	var tutorials_enabled := tutorial_toggle.button_pressed

	GameData.set_cat_names(first_name, second_name)
	GameData.set_tutorials_enabled(tutorials_enabled)

	load_settings()

	confirmed.emit()


func cancel_settings() -> void:
	load_settings()
	cancelled.emit()


func _on_visibility_changed() -> void:
	if is_node_ready() and is_visible_in_tree():
		load_settings()
