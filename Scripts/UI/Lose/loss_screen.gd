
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

@export_group("Flickering")
@export var flickerpattern = "mmamammmmammamamaaamammma"
var flicker_index = 0

const DEATH_PROSE: Dictionary = {
	DeathManager.DeathCause.SANITY: "Death_sanity_1",
	DeathManager.DeathCause.FREEZING: "Death_freezing_1",
	DeathManager.DeathCause.STARVATION: "Death_starvation_1"
}

@onready var death_label: Label = $MarginContainer/VBoxContainer/Label
@onready var retry_button: Button = $MarginContainer/VBoxContainer/RetryButton
@onready var main_menu_button: Button = $MarginContainer/VBoxContainer/MainMenuButton

# General death assets
@onready var game_over: TextureRect = $GameOver
@onready var spot_light: TextureRect = $SpotLight

# Starve death assets
@onready var starve_death: Control = $StarveDeath
@onready var sophia_str: TextureRect = $StarveDeath/Sophia
@onready var cat_1: TextureRect = $StarveDeath/Cat1
@onready var cat_2: TextureRect = $StarveDeath/Cat2


# Cold death assets
@onready var freezing_death: Control = $FreezingDeath
@onready var snow: TextureRect = $FreezingDeath/Snow
@onready var sophia_cld: TextureRect = $FreezingDeath/Sophia

# Sanity Death assets
@onready var sanity_death: Control = $SanityDeath
@onready var sophia_snt: TextureRect = $SanityDeath/Sophia


func _ready() -> void:
	
	get_tree().paused = false

	death_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	death_label.text = get_death_message()

	retry_button.mouse_entered.connect(_on_button_hovered)
	main_menu_button.mouse_entered.connect(_on_button_hovered)

	retry_button.grab_focus()


func get_death_message() -> String:
	var cause := GameData.last_death_cause
	var message := get_death_description(cause)
	var prose_id: String = DEATH_PROSE.get(cause, "")

	if prose_id.is_empty():
		return message

	var prose: String = NovelScript.get_text(prose_id)

	if prose.strip_edges().is_empty():
		return message

	return prose + "\n\n" + message


func get_death_description(cause: int) -> String:
	match cause:
		DeathManager.DeathCause.SANITY:
			sanity_death.visible = true
			return sanity_message

		DeathManager.DeathCause.FREEZING:
			freezing_death.visible = true
			return freezing_message

		DeathManager.DeathCause.STARVATION:
			starve_death.visible = true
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


func _on_timer_timeout() -> void:
	var letter = flickerpattern[flicker_index]
	match letter:
		"m":
			spot_light.visible = true
			print("Light")
		"a":
			spot_light.visible = false
			print("Dark")
	flicker_index = (flicker_index + 1) % flickerpattern.length()
			


func _on_starve_death_visibility_changed() -> void:
	var tween_in := create_tween()
	tween_in.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_LINEAR)
	tween_in.tween_property(sophia_str, "modulate:a", 1.0, 1)
	tween_in.tween_property(cat_1, "modulate:a", 1.0, 1)
	tween_in.tween_property(cat_2, "modulate:a", 1.0, 1)
	tween_in.tween_property(game_over, "modulate:a", 1.0, 1)


func _on_freezing_death_visibility_changed() -> void:
	var tween_in := create_tween()
	tween_in.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_LINEAR)
	tween_in.set_parallel()
	tween_in.tween_property(snow, "modulate:a", 1.0, 2)
	tween_in.tween_property(sophia_cld, "modulate:a", 1.0, 2)
	tween_in.tween_property(game_over, "modulate:a", 1.0, 1)


func _on_sanity_death_visibility_changed() -> void:
	var tween_in := create_tween()
	tween_in.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_LINEAR)
	tween_in.tween_property(sophia_snt, "modulate:a", 1.0, 1)
	tween_in.tween_property(game_over, "modulate:a", 1.0, 1)
	
