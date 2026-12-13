extends Control

@export_group("Scenes")
@export var fallback_level_scene: String = "main"
@export var main_menu_scene: String = "main_menu"

@export_group("Scene Transitions")
@export var retry_loading_duration: float = 1.0
@export var menu_loading_duration: float = 1.0

@export_group("Death Messages")
@export_multiline var sanity_message: String = "Sophia lost her mind."
@export_multiline var freezing_message: String = "Sophia froze to death."
@export_multiline var starvation_message: String = "Sophia starved to death."
@export_multiline var fallback_message: String = "Sophia did not survive the Rauhnächte."

@export_group("UI Sounds")
@export var button_hover_sound: AudioStream
@export var button_click_sound: AudioStream

@onready var death_label: Label = $MarginContainer/VBoxContainer/Label
@onready var retry_button: Button = $MarginContainer/VBoxContainer/RetryButton
@onready var main_menu_button: Button = $MarginContainer/VBoxContainer/MainMenuButton


func _ready() -> void:
	get_tree().paused = false

	death_label.text = get_death_message()

	retry_button.mouse_entered.connect(_on_button_hovered)
	main_menu_button.mouse_entered.connect(_on_button_hovered)

	retry_button.grab_focus()


func get_death_message() -> String:
	match GameData.last_death_cause:
		DeathManager.DeathCause.SANITY:
			return sanity_message

		DeathManager.DeathCause.FREEZING:
			return freezing_message

		DeathManager.DeathCause.STARVATION:
			return starvation_message

	return fallback_message


func _on_retry_button_pressed() -> void:
	_open_scene(get_retry_level_scene(), retry_loading_duration)


func _on_main_menu_button_pressed() -> void:
	_open_scene(main_menu_scene, menu_loading_duration)


func get_retry_level_scene() -> String:
	var scene := GameData.get_current_level().strip_edges()

	if scene.is_empty():
		return fallback_level_scene

	return scene


func _open_scene(scene: String, duration: float) -> void:
	if SceneManager.is_changing_scene:
		return

	SfxPlayer.play(button_click_sound)
	SceneManager.go(scene, duration)


func _on_button_hovered() -> void:
	SfxPlayer.play(button_hover_sound)
