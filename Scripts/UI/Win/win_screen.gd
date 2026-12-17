
extends Control

@export_group("Scenes")
@export var main_menu_scene: String = "main_menu"
@export var credits_scene: String = "credits"

@export_group("Scene Transitions")
@export var menu_loading_duration: float = 1.0
@export var credits_loading_duration: float = 1.0

@export_group("UI Sounds")
@export var button_hover_sound: AudioStream
@export var button_click_sound: AudioStream


@export var manuscript_region: Rect2 = Rect2(
	64, 32, 16, 16
)

@onready var credits_button: Button = (
	$MarginContainer/VBoxContainer/CreditsButton
)

@onready var main_menu_button: Button = (
	$MarginContainer/VBoxContainer/MainMenuButton
)



func _ready() -> void:
	get_tree().paused = false


	credits_button.mouse_entered.connect(
		_on_button_hovered
	)

	main_menu_button.mouse_entered.connect(
		_on_button_hovered
	)

	credits_button.grab_focus()

func _on_credits_button_pressed() -> void:
	_open_scene(
		credits_scene,
		credits_loading_duration
	)


func _on_main_menu_button_pressed() -> void:
	_open_scene(
		main_menu_scene,
		menu_loading_duration
	)


func _open_scene(scene: String, duration: float) -> void:
	if SceneManager.is_changing_scene:
		return

	SfxPlayer.play(button_click_sound)

	SceneManager.go(scene, duration)


func _on_button_hovered() -> void:
	SfxPlayer.play(button_hover_sound)
