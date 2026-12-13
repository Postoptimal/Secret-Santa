extends Control

@export_group("Scenes")
@export var new_game_scene: String = "main"
@export var settings_scene: String = "settings"
@export var credits_scene: String = "credits"

@export_group("Scene Transitions")
@export var new_game_transition_duration: float = 1.0
@export var settings_transition_duration: float = 0.0
@export var credits_transition_duration: float = 1.0

@export_group("UI Sounds")
@export var click_sound: AudioStream
@export var hover_sound: AudioStream
@export var new_game_sound: AudioStream

@onready var new_game_button: Button = %NewGameButton
@onready var settings_button: Button = %SettingsButton
@onready var credits_button: Button = $VBoxContainer/Load

# INITIALISATION

func _ready() -> void:
	get_tree().paused = false

	var buttons: Array[Button] = [
		new_game_button,
		settings_button,
		credits_button
	]

	for button in buttons:
		button.mouse_entered.connect(_on_button_hovered.bind(button))

	new_game_button.grab_focus()
		
# MENU NAVIGATION
func _on_new_game_button_pressed() -> void:
	_open_scene(new_game_scene, new_game_transition_duration, new_game_sound)


func _on_settings_button_pressed() -> void:
	$Settings.visible = true


func _on_load_pressed() -> void:
	_open_scene(credits_scene, credits_transition_duration, click_sound)


func _open_scene(scene: String, duration: float, sound: AudioStream) -> void:
	if SceneManager.is_changing_scene:
		return

	SfxPlayer.play(sound)
	SceneManager.go(scene, duration)


func _on_button_hovered(button: Button) -> void:
	SfxPlayer.play(hover_sound)
