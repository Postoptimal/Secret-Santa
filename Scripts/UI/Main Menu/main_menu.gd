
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
@onready var new_game_overlay: CanvasLayer = $Modals/cat_adoption
@onready var settings_overlay: CanvasLayer
#@onready var gameplay_panel: GameplaySettingsPanel = $NewGameOverlay/CenterContainer/GameplaySettingsPanel

# Other menu visuals
@onready var fire_light: PointLight2D = $firelight
var cursor_shapeh: CompressedTexture2D = load("res://Assets/Art/UI Stuff/cursor_hand.png")
var cursor_shapea: CompressedTexture2D = load("res://Assets/Art/UI Stuff/cursor_arrow.png")

# Kethon Meows
var kethon_mewos: Array = [
	load("res://Assets/Audio/SFX/Kethon/meow1.wav"),
	load("res://Assets/Audio/SFX/Kethon/meow2.wav"),
	load("res://Assets/Audio/SFX/Kethon/meow3.wav"),
	load("res://Assets/Audio/SFX/Kethon/meow4.wav"),
	load("res://Assets/Audio/SFX/Kethon/meow5.wav"),
	load("res://Assets/Audio/SFX/Kethon/meoww6.wav"),
	load("res://Assets/Audio/SFX/Kethon/meow7.wav")
]

var kethon_meowing: bool = false

func _ready() -> void:
	# Hardcoded hearth flickering
	# I used the brainrot Taube as the light mask
	var fireTween = create_tween()
	fireTween.set_loops()
	fireTween.tween_property(fire_light,"energy",randf_range(0.5,1.5),0.5)
	fireTween.tween_property(fire_light,"energy",randf_range(0.5,1.0),0.25)
	fireTween.tween_property(fire_light,"energy",randf_range(0.5,1.5),0.45)
	fireTween.tween_property(fire_light,"energy",randf_range(1.00,1.5),0.5)
	fireTween.tween_property(fire_light,"energy",randf_range(0.5,1.5),0.5)
	
	get_tree().paused = false

	var buttons: Array[Button] = [
		new_game_button,
		settings_button,
		credits_button,
		#gameplay_panel.apply_button,
		#gameplay_panel.back_button
	]

	for button in buttons:
		button.mouse_entered.connect(
			_on_button_hovered.bind(button)
		)
		
		button.mouse_exited.connect(
			_on_button_unhovered.bind(button)
		)

	#gameplay_panel.confirmed.connect(
	#	_on_start_game_confirmed
	#)
#
	#gameplay_panel.cancelled.connect(
	#	_on_new_game_cancelled
	#)

	new_game_overlay.hide()

	new_game_button.grab_focus()


func _on_new_game_button_pressed() -> void:
	if SceneManager.is_changing_scene:
		return

	SfxPlayer.play(click_sound)

	#menu_buttons.hide()
	new_game_overlay.show()

	#gameplay_panel.cat_1_name.grab_focus()


func _on_start_game_confirmed() -> void:
	_open_scene(
		new_game_scene,
		new_game_transition_duration,
		new_game_sound
	)


func _on_new_game_cancelled() -> void:
	SfxPlayer.play(click_sound)

	new_game_overlay.hide()
	menu_buttons.show()

	new_game_button.grab_focus()


func _on_settings_button_pressed() -> void:
	$Modals/Settings.visible = true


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


func _on_button_hovered(button: Button) -> void:
	button.offset_transform_rotation = 25.00
	SfxPlayer.play(hover_sound)
	
func _on_button_unhovered(button: Button) -> void:
	button.offset_transform_rotation = 0.00


func _on_interactable_area_mouse_entered() -> void:
	print("Hello")


func _on_node_2d_mouse_entered() -> void:
	Input.set_custom_mouse_cursor(cursor_shapeh)


func _on_node_2d_mouse_exited() -> void:
	Input.set_custom_mouse_cursor(cursor_shapea)


func _on_node_2d_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.is_pressed():
		arbitrate_cat()
		

func arbitrate_cat() -> void:
	if kethon_meowing:
		$CatArbitrator/KethonMeower2.stream = kethon_mewos[randi_range(0,6)]
		$CatArbitrator/KethonMeower2.play()
	else:
		$CatArbitrator/KethonMeower.stream = kethon_mewos[randi_range(0,6)]
		$CatArbitrator/KethonMeower.play()
		kethon_meowing = true
		
func _on_kethon_meower_finished() -> void:
	kethon_meowing = false
