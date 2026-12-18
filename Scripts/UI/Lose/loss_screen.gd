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

@export_group("Sounds")
@export var button_hover_sound: AudioStream
@export var button_click_sound: AudioStream
@export var death_sound: AudioStream

@export_group("Flickering")
@export var flickerpattern := "mmamammmmammamamaaamammma"

const DEATH_PROSE: Dictionary = {
	DeathManager.DeathCause.SANITY: "Death_sanity_1",
	DeathManager.DeathCause.FREEZING: "Death_freezing_1",
	DeathManager.DeathCause.STARVATION: "Death_starvation_1"
}

@onready var death_label: Label = $MarginContainer/VBoxContainer/Label
@onready var retry_button: Button = $MarginContainer/VBoxContainer/RetryButton
@onready var main_menu_button: Button = $MarginContainer/VBoxContainer/MainMenuButton

@onready var game_over: TextureRect = $GameOver
@onready var spot_light: TextureRect = $SpotLight

@onready var starve_death: Control = $StarveDeath
@onready var sophia_str: TextureRect = $StarveDeath/Sophia
@onready var cat_1: TextureRect = $StarveDeath/Cat1
@onready var cat_2: TextureRect = $StarveDeath/Cat2

@onready var freezing_death: Control = $FreezingDeath
@onready var snow: TextureRect = $FreezingDeath/Snow
@onready var sophia_cld: TextureRect = $FreezingDeath/Sophia

@onready var sanity_death: Control = $SanityDeath
@onready var sophia_snt: TextureRect = $SanityDeath/Sophia

var flicker_index := 0


func _ready() -> void:
	get_tree().paused = false

	death_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	death_label.text = get_death_message()

	retry_button.mouse_entered.connect(_on_button_hovered)
	main_menu_button.mouse_entered.connect(_on_button_hovered)

	_show_death_art(GameData.last_death_cause)

	SfxPlayer.play(death_sound)

	retry_button.grab_focus()


func get_death_message() -> String:
	var cause := GameData.last_death_cause
	var message := get_death_description(cause)
	var prose_id: String = DEATH_PROSE.get(cause, "")
	var prose := NovelScript.get_text(prose_id)

	if prose.strip_edges().is_empty():
		return message

	return prose + "\n\n" + message


func get_death_description(cause: int) -> String:
	match cause:
		DeathManager.DeathCause.SANITY:
			return sanity_message

		DeathManager.DeathCause.FREEZING:
			return freezing_message

		DeathManager.DeathCause.STARVATION:
			return starvation_message

	return fallback_message


func _show_death_art(cause: int) -> void:
	sanity_death.hide()
	freezing_death.hide()
	starve_death.hide()

	match cause:
		DeathManager.DeathCause.SANITY:
			sanity_death.show()

		DeathManager.DeathCause.FREEZING:
			freezing_death.show()

		DeathManager.DeathCause.STARVATION:
			starve_death.show()


func _on_retry_button_pressed() -> void:
	_open_scene(get_retry_level_scene(), retry_loading_duration)


func _on_main_menu_button_pressed() -> void:
	_open_scene(main_menu_scene, menu_loading_duration)


func get_retry_level_scene() -> String:
	var scene := GameData.get_current_level().strip_edges()

	return fallback_level_scene if scene.is_empty() else scene


func _open_scene(scene: String, duration: float) -> void:
	if SceneManager.is_changing_scene:
		return

	SfxPlayer.stop_audio(death_sound, true, 0.3)
	SfxPlayer.play(button_click_sound)

	SceneManager.go(scene, duration)


func _on_button_hovered() -> void:
	SfxPlayer.play(button_hover_sound)


func _on_timer_timeout() -> void:
	if flickerpattern.is_empty():
		return

	match flickerpattern[flicker_index]:
		"m":
			spot_light.show()
		"a":
			spot_light.hide()

	flicker_index = (flicker_index + 1) % flickerpattern.length()


func _fade_death_art(
	panel: Control,
	assets: Array[TextureRect],
	duration: float,
	parallel: bool = false
) -> void:
	if not is_instance_valid(panel) or not panel.visible:
		return

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_LINEAR)
	tween.set_parallel(parallel)

	for asset in assets:
		tween.tween_property(asset, "modulate:a", 1.0, duration)

	tween.tween_property(game_over, "modulate:a", 1.0, 1.0)


func _on_starve_death_visibility_changed() -> void:
	_fade_death_art(
		starve_death,
		[sophia_str, cat_1, cat_2],
		1.0
	)


func _on_freezing_death_visibility_changed() -> void:
	_fade_death_art(
		freezing_death,
		[snow, sophia_cld],
		2.0,
		true
	)


func _on_sanity_death_visibility_changed() -> void:
	_fade_death_art(
		sanity_death,
		[sophia_snt],
		1.0
	)
