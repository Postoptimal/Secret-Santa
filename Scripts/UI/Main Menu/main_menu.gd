extends Control

@export_group("Scenes")
@export var new_game_scene: String = "main"
@export var settings_scene: String = "settings"
@export var credits_scene: String = "credits"

@export_group("Scene Transitions")
@export var new_game_transition_duration: float = 1.0
@export var settings_transition_duration: float = 0.0
@export var credits_transition_duration: float = 1.0

@export_group("Menu Entrance")
@export var darkness_duration: float = 0.2
@export var snow_appearance_duration: float = 1.8
@export var storm_build_duration: float = 3.5
@export var storm_peak_duration: float = 1.0
@export var background_fade_duration: float = 2.5
@export var menu_fade_duration: float = 1.3
@export var storm_settle_duration: float = 2.5

@export_group("Snow")
@export_range(0.0, 1.0) var initial_snow: float = 0.25
@export_range(0.0, 1.0) var peak_snow: float = 1.0
@export_range(0.0, 1.0) var settled_snow: float = 0.4

@export var dark_background_snow_colour: Color = Color.WHITE
@export var light_background_snow_colour: Color = Color(0.25, 0.30, 0.35)

@export_group("UI Sounds")
@export var click_sound: AudioStream
@export var hover_sound: AudioStream
@export var new_game_sound: AudioStream

var menu_ready: bool = false
var snow_material: ShaderMaterial

@onready var background: ColorRect = $Background
@onready var snow: ColorRect = $Snow
@onready var title: Label = $Title
@onready var button_container: VBoxContainer = $VBoxContainer

@onready var artwork: TextureRect = get_node_or_null("Artwork") as TextureRect

@onready var new_game_button: Button = %NewGameButton
@onready var settings_button: Button = %SettingsButton
@onready var credits_button: Button = $VBoxContainer/Load


func _ready() -> void:
	get_tree().paused = false

	var buttons: Array[Button] = [
		new_game_button,
		settings_button,
		credits_button
	]

	for button in buttons:
		button.disabled = true
		button.mouse_entered.connect(_on_button_hovered.bind(button))

	_prepare_entrance()

	await _play_entrance()

	menu_ready = true

	for button in buttons:
		button.disabled = false

	new_game_button.grab_focus()


func _prepare_entrance() -> void:
	background.modulate.a = 0.0
	title.modulate.a = 0.0
	button_container.modulate.a = 0.0

	snow.hide()
	snow.modulate.a = 0.0

	if artwork != null:
		artwork.modulate.a = 0.0

	if snow.material is ShaderMaterial:
		snow_material = snow.material.duplicate() as ShaderMaterial
		snow.material = snow_material

		snow_material.set_shader_parameter("storm", 0.0)
		snow_material.set_shader_parameter(
			"snow_colour", dark_background_snow_colour
		)
	else:
		push_warning("[MENU] Snow ShaderMaterial is missing.")


func _reveal_snow() -> void:
	snow.modulate.a = 1.0
	snow.show()


func _play_entrance() -> void:
	var tween := create_tween()

	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	# 1. Complete darkness.
	tween.tween_interval(darkness_duration)

	if snow_material != null:
		# 2. Gradually introduce the snow.
		tween.tween_callback(_reveal_snow)

		tween.tween_property(
			snow_material,
			"shader_parameter/storm",
			initial_snow,
			snow_appearance_duration
		)

		# 3. Slowly build the snowstorm.
		tween.tween_property(
			snow_material,
			"shader_parameter/storm",
			peak_snow,
			storm_build_duration
		)

		# 4. Remain in the snowstorm.
		tween.tween_interval(storm_peak_duration)

	# 5. White emerges through the storm.
	tween.tween_property(
		background,
		"modulate:a",
		1.0,
		background_fade_duration
	)

	if snow_material != null:
		tween.parallel().tween_property(
			snow_material,
			"shader_parameter/snow_colour",
			light_background_snow_colour,
			background_fade_duration
		)

	# 6. Reveal the title, buttons and artwork.
	tween.tween_property(
		title,
		"modulate:a",
		1.0,
		menu_fade_duration
	)

	tween.parallel().tween_property(
		button_container,
		"modulate:a",
		1.0,
		menu_fade_duration
	)

	if artwork != null:
		tween.parallel().tween_property(
			artwork,
			"modulate:a",
			1.0,
			menu_fade_duration
		)

	# 7. Let the storm gradually settle.
	if snow_material != null:
		tween.tween_property(
			snow_material,
			"shader_parameter/storm",
			settled_snow,
			storm_settle_duration
		)

	await tween.finished


func _on_new_game_button_pressed() -> void:
	_open_scene(new_game_scene, new_game_transition_duration, new_game_sound)


func _on_settings_button_pressed() -> void:
	_open_scene(settings_scene, settings_transition_duration, click_sound)


func _on_load_pressed() -> void:
	_open_scene(credits_scene, credits_transition_duration, click_sound)


func _open_scene(scene: String, duration: float, sound: AudioStream) -> void:
	if not menu_ready or SceneManager.is_changing_scene:
		return

	SfxPlayer.play(sound)
	SceneManager.go(scene, duration)


func _on_button_hovered(button: Button) -> void:
	if not button.disabled:
		SfxPlayer.play(hover_sound)
