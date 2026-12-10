extends HorrorEvent

@export var event_duration: float = 5.0

@onready var timer: Timer = $Timer


func _ready() -> void:
	timer.timeout.connect(finish_event)

	hide()


func _on_event_started() -> void:
	show()

	print("[BRAINROT TAUBE] ich habe paranoide schizophrenie.")

	request_narrative(&"brainrot_taube")

	timer.start(event_duration)


func _on_event_finished() -> void:
	timer.stop()

	hide()

	print("[BRAINROT TAUBE] slafen gehen.")
