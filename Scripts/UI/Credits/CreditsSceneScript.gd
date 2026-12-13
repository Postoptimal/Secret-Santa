extends Control

@export_group("Scene")
@export var target_scene_key: String = "main_menu"
@export var scene_transition_duration: float = 1.0

@export_group("Timing")
@export var delay_after_animation: float = 2.0

@export_group("Input")
@export var skip_action: String = "pause"

var has_started_leaving: bool = false

@onready var anim: AnimationPlayer = $anim
@onready var label: Label = $Label


func _ready() -> void:
	get_tree().paused = false

	label.show()
	label.modulate.a = 1.0

	if not anim.animation_finished.is_connected(_on_anim_animation_finished):
		anim.animation_finished.connect(_on_anim_animation_finished)


func _unhandled_input(event: InputEvent) -> void:
	if has_started_leaving:
		return

	if not event.is_action_pressed(skip_action):
		return

	get_viewport().set_input_as_handled()

	go_to_target_scene()


func _on_anim_animation_finished(_animation_name: StringName) -> void:
	if has_started_leaving:
		return

	if delay_after_animation > 0.0:
		await get_tree().create_timer(delay_after_animation).timeout

	go_to_target_scene()


func go_to_target_scene() -> void:
	if has_started_leaving or SceneManager.is_changing_scene:
		return

	has_started_leaving = true

	SceneManager.go(target_scene_key, scene_transition_duration)
