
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

@onready var menu_buttons: VBoxContainer = $VBoxContainer
@onready var new_game_overlay: ColorRect = $NewGameOverlay
@onready var gameplay_panel: GameplaySettingsPanel = $NewGameOverlay/CenterContainer/GameplaySettingsPanel


func _ready() -> void:
	get_tree().paused = false
	
	gameplay_panel.tutorial_toggle.pressed.connect(
		func(): SfxPlayer.play(click_sound)
)

	var buttons: Array[Button] = [
		new_game_button,
		settings_button,
		credits_button,
		gameplay_panel.apply_button,
		gameplay_panel.back_button
	]

	for button in buttons:
		button.mouse_entered.connect(
			_on_button_hovered.bind(button)
		)

	gameplay_panel.confirmed.connect(
		_on_start_game_confirmed
	)

	gameplay_panel.cancelled.connect(
		_on_new_game_cancelled
	)

	new_game_overlay.hide()

	new_game_button.grab_focus()


func _on_new_game_button_pressed() -> void:
	if SceneManager.is_changing_scene:
		return

	SfxPlayer.play(new_game_sound)

	menu_buttons.hide()
	new_game_overlay.show()

	gameplay_panel.cat_1_name.grab_focus()


func _on_start_game_confirmed() -> void:
	_open_scene(
		new_game_scene,
		new_game_transition_duration,
		click_sound
	)


func _on_settings_button_pressed() -> void:
	SfxPlayer.play(click_sound)
	$Settings.visible = true

func _on_new_game_cancelled() -> void:
	SfxPlayer.play(click_sound)

	new_game_overlay.hide()
	menu_buttons.show()

	new_game_button.grab_focus()



func _on_load_pressed() -> void:
	_open_scene(
		credits_scene,
		credits_transition_duration,
		click_sound
	)


func _open_scene(
	scene: String,
	duration: float,
	sound: AudioStream
) -> void:
	if SceneManager.is_changing_scene:
		return

	SfxPlayer.play(sound)
	SceneManager.go(scene, duration)


func _on_button_hovered(_button: Button) -> void:
	SfxPlayer.play(hover_sound)
