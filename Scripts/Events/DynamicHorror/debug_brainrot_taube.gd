extends HorrorEvent

@export var event_duration: float = 5.0
@export var spawn_offset: Vector2 = Vector2(24, 0)

@export_group("Sound effects")
@export var appearance_sfx: AudioStream
@export var disappearance_sfx: AudioStream

@onready var timer: Timer = $Timer


func _ready() -> void:
	timer.timeout.connect(finish_event)

	hide()


func _on_event_started() -> void:
	if is_instance_valid(player):
		global_position = player.global_position + spawn_offset

	show()

	SfxPlayer.play(appearance_sfx)

	print("[BRAINROT TAUBE] Die Taube ist angekommen.")

	request_narrative(&"brainrot_taube")

	timer.start(event_duration)


func _on_event_finished() -> void:
	timer.stop()

	hide()

	SfxPlayer.play(disappearance_sfx)

	print("[BRAINROT TAUBE] Taube geht schlafen.")
