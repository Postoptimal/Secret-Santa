
extends PanelContainer
class_name GameplaySettingsPanel

signal confirmed
signal cancelled

@export var new_game_mode: bool = false

@onready var title_label: Label = %TitleLabel
@onready var cat_1_name: LineEdit = %Cat1Name
@onready var cat_2_name: LineEdit = %Cat2Name
@onready var tutorial_toggle: CheckButton = %TutorialToggle
@onready var rough_mode_toggle: CheckButton = %RoughModeToggle
@onready var rough_mode_warning: Label = %RoughModeWarning
@onready var apply_button: Button = %ApplyButton
@onready var back_button: Button = %BackButton


func _ready() -> void:
	apply_button.pressed.connect(apply_settings)
	back_button.pressed.connect(cancel_settings)
	rough_mode_toggle.toggled.connect(_on_rough_mode_toggled)

	visibility_changed.connect(_on_visibility_changed)

	configure_presentation()
	load_settings()


func configure_presentation() -> void:
	rough_mode_toggle.visible = new_game_mode
	_on_rough_mode_toggled(rough_mode_toggle.button_pressed)

	if new_game_mode:
		title_label.text = "Before you begin"
		apply_button.text = "Start Game"
	else:
		title_label.text = "Gameplay Settings"
		apply_button.text = "Apply Settings"

	back_button.text = "Back"


func load_settings(reset_difficulty: bool = true) -> void:
	cat_1_name.text = GameData.cat_1_name
	cat_2_name.text = GameData.cat_2_name

	tutorial_toggle.set_pressed_no_signal(
		GameData.tutorials_enabled
	)

	if reset_difficulty:
		rough_mode_toggle.set_pressed_no_signal(false)

	_on_rough_mode_toggled(rough_mode_toggle.button_pressed)


func apply_settings() -> void:
	var first_name := cat_1_name.text
	var second_name := cat_2_name.text
	var tutorials_enabled := tutorial_toggle.button_pressed

	GameData.set_cat_names(first_name, second_name)
	GameData.set_tutorials_enabled(tutorials_enabled)

	if new_game_mode:
		GameBalance.configure_new_game(rough_mode_toggle.button_pressed)

	load_settings(false)
	confirmed.emit()


func cancel_settings() -> void:
	load_settings()
	cancelled.emit()


func _on_visibility_changed() -> void:
	if is_node_ready() and is_visible_in_tree():
		load_settings()


func _on_rough_mode_toggled(enabled: bool) -> void:
	rough_mode_warning.visible = new_game_mode and enabled
