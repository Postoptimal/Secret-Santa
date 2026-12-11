extends Control

@export_group("Gameplay")
@export var day_manager: DayManager

@export_group("Scenes")
@export var fallback_level_scene: String = "main"
@export var main_menu_scene: String = "main_menu"
@export var retry_transition_duration: float = 1.0
@export var main_menu_transition_duration: float = 1.0

@export_group("UI Sounds")
@export var button_hover_sound: AudioStream
@export var button_click_sound: AudioStream
@export var slider_hover_sound: AudioStream
@export var slider_grab_sound: AudioStream

@export_group("Volume Sliders")
@export_range(0.0, 0.25, 0.01) var slider_visual_edge_padding: float = 0.05
@export var show_slider_percentage_labels: bool = true
@export var percentage_label_min_width: float = 30.0
@export var percentage_label_suffix: String = "%"

var owns_pause: bool = false
var percentage_labels: Dictionary[HSlider, Label] = {}

@onready var master_slider: HSlider = %MasterSlider
@onready var music_slider: HSlider = %MusicSlider
@onready var sfx_slider: HSlider = %SFXSlider
@onready var resume_button: Button = %BackButton


# INITIALISATION

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	hide()

	_setup_slider(master_slider, GameData.set_master_volume)
	_setup_slider(music_slider, GameData.set_music_volume)
	_setup_slider(sfx_slider, GameData.set_sfx_volume)

	for node in find_children("*", "Button", true, false):
		var button := node as Button
		button.mouse_entered.connect(
			_play_ui_sound.bind(button_hover_sound)
		)

	_refresh_volume_sliders()

	if day_manager == null:
		push_warning("[PAUSE] DayManager not assigned.")


# PAUSE CONTROL

func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return

	get_viewport().set_input_as_handled()

	toggle_pause()


func toggle_pause() -> void:
	if SceneManager.is_changing_scene:
		return

	if owns_pause:
		resume_game()
	else:
		pause_game()


func can_pause() -> bool:
	if get_tree().paused or SceneManager.is_changing_scene:
		return false

	if day_manager == null or not day_manager.timer_running:
		return false

	var game_state = day_manager.get_world_stats().get_value_of(
		Stats.GAME_STATE
	)

	return game_state == Stats.GameState.PLAYING


func pause_game() -> void:
	if not can_pause():
		return

	_refresh_volume_sliders()

	owns_pause = true
	get_tree().paused = true

	show()
	resume_button.grab_focus()


func resume_game() -> void:
	if not owns_pause or SceneManager.is_changing_scene:
		return

	owns_pause = false

	hide()
	get_tree().paused = false


func _exit_tree() -> void:
	if owns_pause:
		get_tree().paused = false
		owns_pause = false


# MENU BUTTONS

func _on_back_button_pressed() -> void:
	SfxPlayer.play(button_click_sound)
	resume_game()


func _on_retry_button_pressed() -> void:
	_change_scene(get_retry_scene(), retry_transition_duration, true)


func _on_main_menu_button_pressed() -> void:
	_change_scene(main_menu_scene, main_menu_transition_duration)


func _change_scene(
	scene: String,
	duration: float,
	force_reload: bool = false
) -> void:
	if not owns_pause or SceneManager.is_changing_scene:
		return

	SfxPlayer.play(button_click_sound)

	SceneManager.go(scene, duration, force_reload)


func get_retry_scene() -> String:
	var current_scene := get_tree().current_scene

	if current_scene != null:
		if not current_scene.scene_file_path.is_empty():
			return current_scene.scene_file_path

	return fallback_level_scene


# AUDIO SETTINGS

func _setup_slider(slider: HSlider, setter: Callable) -> void:
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01

	if show_slider_percentage_labels:
		_create_percentage_label(slider)

	slider.value_changed.connect(
		_on_volume_changed.bind(slider, setter)
	)

	slider.mouse_entered.connect(
		_play_ui_sound.bind(slider_hover_sound)
	)

	slider.drag_started.connect(
		_play_ui_sound.bind(slider_grab_sound)
	)


func _refresh_volume_sliders() -> void:
	_set_slider_volume(master_slider, GameData.master_volume)
	_set_slider_volume(music_slider, GameData.music_volume)
	_set_slider_volume(sfx_slider, GameData.sfx_volume)


func _set_slider_volume(slider: HSlider, volume: float) -> void:
	slider.set_value_no_signal(volume_to_slider_value(volume))
	_update_percentage_label(slider)


func _on_volume_changed(
	value: float,
	slider: HSlider,
	setter: Callable
) -> void:
	setter.call(slider_value_to_volume(value))
	_update_percentage_label(slider)


func slider_value_to_volume(value: float) -> float:
	var padding := slider_visual_edge_padding

	return clampf(
		inverse_lerp(padding, 1.0 - padding, value),
		0.0,
		1.0
	)


func volume_to_slider_value(volume: float) -> float:
	var padding := slider_visual_edge_padding

	return lerpf(
		padding,
		1.0 - padding,
		clampf(volume, 0.0, 1.0)
	)


# PERCENTAGE LABELS

func _create_percentage_label(slider: HSlider) -> void:
	var label_name := String(slider.name).replace(
		"Slider", "PercentageLabel"
	)

	var label := slider.get_parent().get_node_or_null(
		label_name
	) as Label

	if label == null:
		label = Label.new()
		label.name = label_name
		slider.get_parent().add_child(label)

	label.custom_minimum_size.x = percentage_label_min_width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	percentage_labels[slider] = label


func _update_percentage_label(slider: HSlider) -> void:
	if not percentage_labels.has(slider):
		return

	var percentage := roundi(
		slider_value_to_volume(slider.value) * 100.0
	)

	percentage_labels[slider].text = (
		str(percentage) + percentage_label_suffix
	)


# UI AUDIO

func _play_ui_sound(sound: AudioStream) -> void:
	if visible:
		SfxPlayer.play(sound)
