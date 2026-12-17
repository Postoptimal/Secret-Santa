extends CanvasLayer
class_name DayTransition

@export_group("Timing")
@export var fade_to_black_duration := 0.75
@export var title_fade_in_duration := 0.5
@export var subtitle_fade_in_duration := 0.5
@export var title_hold_duration := 1.5
@export var title_fade_out_duration := 0.5
@export var reveal_duration := 1.0

@onready var background: ColorRect = $Background
@onready var date_label: Label = $DateLabel
@onready var subtitle_label: Label = $SubtitleLabel

var owns_pause := false
var transition_running := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	background.color = Color.BLACK
	background.modulate.a = 0.0
	date_label.modulate.a = 0.0
	subtitle_label.modulate.a = 0.0

	hide()


func freeze_game() -> void:
	if not get_tree().paused:
		get_tree().paused = true
		owns_pause = true


func release_game() -> void:
	if owns_pause:
		get_tree().paused = false
		owns_pause = false


func fade_to_black() -> void:
	transition_running = true

	freeze_game()

	background.modulate.a = 0.0
	date_label.modulate.a = 0.0
	subtitle_label.modulate.a = 0.0

	show()

	var tween := create_tween()

	tween.tween_property(
		background,
		"modulate:a",
		1.0,
		fade_to_black_duration
	).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN_OUT
	)

	await tween.finished


func begin_from_black() -> void:
	transition_running = true

	freeze_game()

	background.modulate.a = 1.0
	date_label.modulate.a = 0.0
	subtitle_label.modulate.a = 0.0

	show()


func show_date(day: int) -> void:
	date_label.modulate.a = 0.0
	subtitle_label.modulate.a = 0.0
	subtitle_label.text = ""

	if day == 10:
		return

	date_label.text = _get_date_text(day)

	if day == 13:
		subtitle_label.text = NovelScript.get_text("Ending_1")

	elif day >= 1 and day <= 12:
		var prose_id := "Day_%d_opening_1" % day
		var subtitle: String = NovelScript.get_text(prose_id)

		subtitle_label.text = subtitle

	var tween := create_tween()

	tween.tween_property(
		date_label,
		"modulate:a",
		1.0,
		title_fade_in_duration
	)

	if not subtitle_label.text.is_empty():
		tween.tween_property(
			subtitle_label,
			"modulate:a",
			1.0,
			subtitle_fade_in_duration
		)
	else:
		tween.tween_interval(subtitle_fade_in_duration)

	tween.tween_interval(title_hold_duration)

	tween.tween_property(
		date_label,
		"modulate:a",
		0.0,
		title_fade_out_duration
	)

	tween.parallel().tween_property(
		subtitle_label,
		"modulate:a",
		0.0,
		title_fade_out_duration
	)

	await tween.finished



func reveal(duration_override: float = -1.0) -> void:
	var duration: float = reveal_duration

	if duration_override >= 0.0:
		duration = duration_override

	var tween := create_tween()

	tween.tween_property(
		background,
		"modulate:a",
		0.0,
		duration
	).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN_OUT
	)

	await tween.finished

	hide()

	transition_running = false

	release_game()



func finish_in_black() -> void:
	transition_running = false

	release_game()


func _get_date_text(day: int) -> String:
	if day <= 7:
		return "Day %d: %d December 1931" % [
			day,
			24 + day
		]

	return "Day %d: %d January 1932" % [
		day,
		day - 7
	]


func _exit_tree() -> void:
	release_game()



func show_opening_titles() -> void:
	subtitle_label.modulate.a = 0.0

	var location_text: String = NovelScript.get_text("Opening_location")

	await show_opening_card(location_text)
	await show_opening_card("25 December 1931")


func show_opening_card(text: String) -> void:
	date_label.text = text
	date_label.modulate.a = 0.0

	var tween := create_tween()

	tween.tween_property(
		date_label,
		"modulate:a",
		1.0,
		title_fade_in_duration
	)

	tween.tween_interval(title_hold_duration)

	tween.tween_property(
		date_label,
		"modulate:a",
		0.0,
		title_fade_out_duration
	)

	await tween.finished
