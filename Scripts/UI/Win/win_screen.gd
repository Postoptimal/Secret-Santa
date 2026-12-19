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

@export_group("Title Artwork")
@export var title_texture: Texture2D
@export var title_texture_size := Vector2(300.0, 100.0)

@export_group("Landscape Ending")
@export var landscape_mode: bool = false
@export var title_fade_duration: float = 2.0
@export var menu_reveal_delay: float = 2.0
@export var menu_fade_duration: float = 1.0

@export var manuscript_region: Rect2 = Rect2(
	64, 32, 16, 16
)

@onready var credits_button: Button = (
	$MarginContainer/VBoxContainer/CreditsButton
)

@onready var main_menu_button: Button = (
	$MarginContainer/VBoxContainer/MainMenuButton
)

@onready var title_label: Label = (
	$MarginContainer/VBoxContainer/ManuscriptTitle
)

var title_visual: Control
var menu_ready: bool = false


func _ready() -> void:
	setup_title_artwork()

	credits_button.mouse_entered.connect(
		_on_button_hovered.bind(credits_button)
	)

	main_menu_button.mouse_entered.connect(
		_on_button_hovered.bind(main_menu_button)
	)

	if landscape_mode:
		setup_landscape_ending()
		play_landscape_reveal.call_deferred()

	else:
		menu_ready = true
		get_tree().paused = false
		credits_button.grab_focus()


func setup_title_artwork() -> void:
	title_visual = title_label

	if title_texture == null:
		return

	var artwork := TextureRect.new()

	artwork.name = "EndingTitleArtwork"
	artwork.texture = title_texture

	artwork.expand_mode = (
		TextureRect.EXPAND_IGNORE_SIZE
	)

	artwork.stretch_mode = (
		TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	)

	artwork.custom_minimum_size = title_texture_size

	artwork.size_flags_horizontal = (
		Control.SIZE_SHRINK_CENTER
	)

	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var container := title_label.get_parent()

	container.add_child(artwork)

	container.move_child(
		artwork,
		title_label.get_index() + 1
	)

	title_label.hide()

	title_visual = artwork


func setup_landscape_ending() -> void:
	$ColorRect.hide()

	$MarginContainer/VBoxContainer/CompletedManuscript.hide()
	$MarginContainer/VBoxContainer/ManuscripSubtitle.hide()
	$MarginContainer/VBoxContainer/Label.hide()

	title_label.add_theme_font_size_override(
		"font_size",
		48
	)

	title_label.add_theme_color_override(
		"font_outline_color",
		Color("#211A15")
	)

	title_label.add_theme_constant_override(
		"outline_size",
		6
	)

	title_visual.modulate.a = 0.0

	for button: Button in [
		credits_button,
		main_menu_button
	]:
		button.size_flags_horizontal = (
			Control.SIZE_SHRINK_CENTER
		)

		button.custom_minimum_size.x = 150.0
		button.modulate.a = 0.0

		# Disable all interaction during the reveal.
		button.disabled = true
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE


func play_landscape_reveal() -> void:
	var title_tween := create_tween()

	title_tween.tween_property(
		title_visual,
		"modulate:a",
		1.0,
		maxf(title_fade_duration, 0.01)
	)

	await title_tween.finished

	await get_tree().create_timer(
		maxf(menu_reveal_delay, 0.0)
	).timeout

	var button_tween := create_tween().set_parallel(true)

	for button: Button in [
		credits_button,
		main_menu_button
	]:
		button_tween.tween_property(
			button,
			"modulate:a",
			1.0,
			maxf(menu_fade_duration, 0.01)
		)

	await button_tween.finished

	# Only enable interaction once both buttons
	# are completely visible.
	menu_ready = true

	for button: Button in [
		credits_button,
		main_menu_button
	]:
		button.disabled = false
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_filter = Control.MOUSE_FILTER_STOP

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
	if not menu_ready or SceneManager.is_changing_scene:
		return

	SfxPlayer.play(button_click_sound)

	SceneManager.go(scene, duration)


func _on_button_hovered(button: Button) -> void:
	if not menu_ready or button.disabled:
		return

	SfxPlayer.play(button_hover_sound)
