
extends CanvasLayer
class_name NarrativeTextbox

signal sequence_completed

@export var animation_speed: int = 50

@export_group("Typing Audio")
@export var typing_sound: AudioStream
@export var typing_volume_db: float = -22.0
@export_range(1, 10, 1) var characters_per_sound: int = 2

@onready var sentence_pause_timer: Timer = $SentencePauseTimer

@onready var narrative_panel: PanelContainer = $PanelContainer
@onready var textbox: RichTextLabel = %Textbox
@onready var marker: AnimatedSprite2D = $PanelContainer/Marker


@onready var document_panel: PanelContainer = $DocumentPanel
@onready var document_title: Label = $DocumentPanel/VBoxContainer/Title
@onready var document_left: RichTextLabel = $DocumentPanel/VBoxContainer/Columns/Left
@onready var document_right: RichTextLabel = $DocumentPanel/VBoxContainer/Columns/Right
@onready var belonging_hint: Label = $DocumentPanel/VBoxContainer/Hints/BelongingHint

const PAUSE_CHARACTERS: Array[String] = [
	"!", ".", "-", "?"
]

var is_open := false
var is_closing := false
var owns_pause := false
var animate_text := false
var document_mode := false

var current_id: String = ""
var current_prose: String = ""
var current_visible_characters: int = 0
var character_progress: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	document_panel.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT,
		Control.PRESET_MODE_MINSIZE,
		12
	)

	document_left.bbcode_enabled = true
	document_right.bbcode_enabled = true

	marker.hide()
	document_panel.hide()
	hide()


func open_interface() -> void:
	is_open = true

	if not get_tree().paused:
		owns_pause = true
		get_tree().paused = true

	show()


func is_available() -> bool:
	return not is_open and not is_closing


func show_line(id: String, prose_override: String = "") -> bool:
	if not is_available():
		return false

	var prose: String = NovelScript.get_text(id)

	if not prose_override.is_empty():
		prose = prose_override

	if prose.strip_edges().is_empty():
		return false

	document_mode = false

	document_panel.hide()
	
	narrative_panel.show()
	var tween = create_tween()
	tween.tween_property(narrative_panel, "position", Vector2(0.0, 231), 0.5).set_trans(Tween.TRANS_CUBIC)

	open_interface()
	current_id = id
	change_line(prose)

	return true


func show_document(
	prose_ids: Array[String],
	title: String = "",
	columns: int = 1,
	completed_ids: Array[String] = [],
	hidden_ids: Array[String] = []
) -> bool:
	if not is_available():
		return false

	var passages := PackedStringArray()
	var visited_ids: Dictionary = {}

	for start_id in prose_ids:
		var id: String = start_id

		while not id.is_empty():
			if visited_ids.has(id):
				push_warning("Repeated document ID: " + id)
				return false

			visited_ids[id] = true

			var prose: String = NovelScript.get_text(id)

			if prose.strip_edges().is_empty():
				return false

			if id not in hidden_ids:
				prose = prose.replace("[", "[lb]")

				if id in completed_ids:
					prose = "[s]" + prose + "[/s]"

				passages.append(prose)

			id = NovelScript.get_next_text(id)

	if passages.is_empty():
		return false

	document_mode = true
	animate_text = false

	stop_typing_audio()
	sentence_pause_timer.stop()

	narrative_panel.hide()

	document_title.text = title
	document_title.visible = not title.is_empty()

	if columns == 2 and passages.size() > 1:
		var split_index: int = int(passages.size() / 2.0)

		document_left.text = "\n\n".join(
			passages.slice(0, split_index)
		)

		document_right.text = "\n\n".join(
			passages.slice(split_index)
		)

		document_right.show()
		belonging_hint.show()
	else:
		document_left.text = "\n\n".join(passages)
		document_right.text = ""
		document_right.hide()
		belonging_hint.hide()

	document_panel.show()

	open_interface()

	document_left.scroll_to_line(0)
	document_right.scroll_to_line(0)

	return true


func change_line(prose: String) -> void:
	stop_typing_audio()
	sentence_pause_timer.stop()

	textbox.text = prose
	current_prose = textbox.get_parsed_text()

	current_visible_characters = 0
	character_progress = 0.0

	textbox.visible_characters = 0

	marker.hide()
	animate_text = true


func _input(event: InputEvent) -> void:
	if not is_open:
		return

	if not event.is_action_pressed("advance_text"):
		return

	get_viewport().set_input_as_handled()

	if is_closing or event.is_echo():
		return

	if document_mode:
		close_textbox("document")
		return

	if animate_text:
		skip_text_animation()
	else:
		advance_line()


func _process(delta: float) -> void:
	if not is_open or not animate_text:
		return

	if not sentence_pause_timer.is_stopped():
		return

	character_progress += animation_speed * delta

	while character_progress >= 1.0:
		character_progress -= 1.0

		if current_visible_characters >= current_prose.length():
			finish_text_animation()
			return

		current_visible_characters += 1
		textbox.visible_characters = current_visible_characters

		if current_visible_characters % characters_per_sound == 0:
			play_typing_sound()

		if current_visible_characters >= current_prose.length():
			finish_text_animation()
			return

		var current_character := current_prose[
			current_visible_characters - 1
		]

		var next_character := current_prose[
			current_visible_characters
		]

		if PAUSE_CHARACTERS.has(current_character):
			if next_character == " ":
				character_progress = 0.0
				sentence_pause_timer.start()
				return


func play_typing_sound() -> void:
	if typing_sound == null:
		return

	SfxPlayer.play(
		typing_sound,
		false,
		false,
		0.0,
		false,
		typing_volume_db,
		0.0,
		false,
		false
	)


func stop_typing_audio() -> void:
	if typing_sound != null:
		SfxPlayer.stop_audio(typing_sound)


func advance_line() -> void:
	var next_id: String = NovelScript.get_next_text(current_id)

	if next_id.is_empty():
		close_textbox("narrative")
		return

	var prose: String = NovelScript.get_text(next_id)

	if prose.strip_edges().is_empty():
		close_textbox("narrative")
		return

	current_id = next_id

	change_line(prose)


func skip_text_animation() -> void:
	stop_typing_audio()
	finish_text_animation()


func finish_text_animation() -> void:
	animate_text = false

	textbox.visible_characters = -1

	sentence_pause_timer.stop()
	marker.show()


func close_textbox(type:String) -> void:
	if not is_open or is_closing:
		return

	is_closing = true
	animate_text = false

	stop_typing_audio()
	sentence_pause_timer.stop()
	if type == "narrative":
		var tween = create_tween()
		tween.tween_property(narrative_panel, "position", Vector2(0.0, 359), 0.5).set_trans(Tween.TRANS_CUBIC)
		await tween.finished
	marker.hide()
	document_panel.hide()
	hide()

	while true:
		await get_tree().physics_frame
		await get_tree().process_frame

		if not Input.is_action_pressed("advance_text") \
			and not Input.is_action_pressed("action_primary") \
			and not Input.is_action_pressed("action_secondary"):
			break

	current_id = ""
	current_prose = ""

	document_mode = false
	is_open = false
	is_closing = false

	release_pause()

	sequence_completed.emit()


func release_pause() -> void:
	if owns_pause:
		owns_pause = false
		get_tree().paused = false


func _exit_tree() -> void:
	stop_typing_audio()
	release_pause()
