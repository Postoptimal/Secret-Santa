
extends Node

@export var event_day: int = 10

@export_group("Gameplay references")
@export var end_of_day_manager: EndOfDayManager
@export var hearth: Hearth

@export_group("Head")
@export var fisherman_head: FishermanHead
@export var red_light: PointLight2D

@export_group("Cinematic Timing")
@export var bonk_timestamps: Array[float] = [
	0.0, 0.5, 0.75, 0.9, 1.0
]
@export var extinguish_delay: float = 0.4
@export var quick_reveal_duration: float = 0.25

@export_group("Audio")
@export var falling_sound: AudioStream
@export var falling_volume_db: float = -5.0
@export var bonk_volume_increase_db: float = 8.0
@export var impact_sound: AudioStream
@export var impact_volume_db: float = -3.0
@export var humming_audio: AudioStreamPlayer2D

@export_group("Bedroom key")
@export var key_scene: PackedScene
@export var key_resource: ItemResource
@export var key_position: Marker2D

@onready var horror_manager: ScriptedHorrorManager = get_parent()

var event_triggered: bool = false
var head_examined: bool = false


func _ready() -> void:
	horror_manager.day_changed.connect(_on_day_changed)

	fisherman_head.interacted.connect(
		_on_head_examined
	)


func _on_day_changed(day: int) -> void:
	if day != event_day or event_triggered:
		return

	if end_of_day_manager.day_transition.transition_running:
		return

	end_of_day_manager.day_manager.pause_timer()

	call_deferred("play_standalone_cinematic")


func play_standalone_cinematic() -> void:
	var transition := end_of_day_manager.day_transition
	var day_manager := end_of_day_manager.day_manager

	if event_triggered or day_manager.current_day != event_day:
		return

	await transition.fade_to_black()

	end_of_day_manager.return_player_to_bed()
	end_of_day_manager.reset_camera()

	await play_cinematic()

	if not end_of_day_manager.death_manager.is_dead:
		day_manager.resume_timer()


func play_cinematic() -> void:
	var transition := end_of_day_manager.day_transition

	if event_triggered:
		await transition.reveal()
		return

	event_triggered = true

	await play_chimney_bonks()

	if hearth.is_lit():
		hearth.extinguish()
	else:
		SfxPlayer.play(
			hearth.extinguish_sfx,
			false,
			false,
			0.5,
			false,
			hearth.extinguish_volume_db
		)

	await get_tree().create_timer(
		extinguish_delay,
		true
	).timeout

	fisherman_head.reveal()

	if is_instance_valid(red_light):
		red_light.enabled = true

	SfxPlayer.play(
		impact_sound,
		false,
		false,
		0.5,
		false,
		impact_volume_db
	)

	await transition.reveal(quick_reveal_duration)

	if is_instance_valid(humming_audio):
		if humming_audio.stream != null:
			humming_audio.play()


func play_chimney_bonks() -> void:
	var previous_timestamp: float = 0.0

	for i in range(bonk_timestamps.size()):
		var timestamp: float = bonk_timestamps[i]
		var delay: float = maxf(
			timestamp - previous_timestamp,
			0.0
		)

		if delay > 0.0:
			await get_tree().create_timer(
				delay,
				true
			).timeout

		var progress: float = float(i) / maxf(
			float(bonk_timestamps.size() - 1),
			1.0
		)

		var volume: float = lerpf(
			falling_volume_db - bonk_volume_increase_db,
			falling_volume_db,
			progress
		)

		SfxPlayer.play(
			falling_sound,
			false,
			false,
			0.5,
			false,
			volume
		)

		previous_timestamp = timestamp


func spawn_bedroom_key() -> void:
	if key_scene == null or key_resource == null:
		push_warning("[HORROR] Bedroom key not configured.")
		return

	if key_position == null:
		push_warning("[HORROR] Bedroom key position not configured.")
		return

	var spawned := key_scene.instantiate()

	if not spawned is ItemNode:
		spawned.free()
		push_warning("[HORROR] Invalid key scene.")
		return

	var key := spawned as ItemNode

	key.item_resource = key_resource

	key_position.get_parent().add_child(key)
	key.global_position = key_position.global_position

	print("[HORROR] Fisherman's bedroom key is available.")


func _on_head_examined(
	_inventory_node: Inventory
) -> void:
	if not event_triggered or head_examined:
		return

	head_examined = true

	if is_instance_valid(red_light):
		red_light.enabled = false

	fisherman_head.mark_examined()

	spawn_bedroom_key()

	horror_manager.request_narrative(
		&"fisherman_head_examined"
	)

	horror_manager.complete_event(
		&"head_event"
	)
