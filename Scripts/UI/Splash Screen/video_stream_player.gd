extends VideoStreamPlayer

@export var logo_player: VideoStreamPlayer

var regular_logo: VideoStream = preload("uid://bgkcrj18hmoxy")


func _ready() -> void:
	if not finished.is_connected(_on_finished):
		finished.connect(_on_finished)

	logo_player.stream = regular_logo
	logo_player.play()


func _on_finished() -> void:
	var tween := create_tween()

	tween.tween_property(logo_player, "modulate:a", 0.0, 0.8)
	tween.tween_interval(1.0)

	await tween.finished

	SceneManager.go("main_menu", 0.25)
