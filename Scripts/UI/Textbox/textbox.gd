
extends CanvasLayer

signal sequence_completed

@export var animation_speed: int = 50

@onready var text_blip: AudioStreamPlayer = $TextBlip
@onready var text_blip_timer: Timer = $TextBlipTimer
@onready var sentence_pause_timer: Timer = $SentencePauseTimer

@onready var narrative_panel: PanelContainer = $PanelContainer
@onready var textbox: RichTextLabel = %Textbox
@onready var marker: Polygon2D = $PanelContainer/Marker

@onready var document_panel: PanelContainer = $DocumentPanel
@onready var document_title: Label = $DocumentPanel/VBoxContainer/Title
@onready var document_left: RichTextLabel = $DocumentPanel/VBoxContainer/Columns/Left
@onready var document_right: RichTextLabel = $DocumentPanel/VBoxContainer/Columns/Right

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

	if not text_blip_timer.timeout.is_connected(
		_on_text_blip_timer_timeout
	):
		text_blip_timer.timeout.connect(
			_on_text_blip_timer_timeout
		)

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


func show_line(id: String, prose_override: String = "") -> bool:
	if is_open or is_closing:
		return false

	var prose: String = NovelScript.get_text(id)

	if not prose_override.is_empty():
		prose = prose_override

	if prose.strip_edges().is_empty():
		return false

	document_mode = false

	document_panel.hide()
	narrative_panel.show()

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
	if is_open or is_closing:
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

	text_blip_timer.stop()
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
	else:
		document_left.text = "\n\n".join(passages)
		document_right.text = ""
		document_right.hide()

	document_panel.show()

	open_interface()

	document_left.scroll_to_line(0)
	document_right.scroll_to_line(0)

	return true


func change_line(prose: String) -> void:
	text_blip_timer.stop()
	sentence_pause_timer.stop()

	textbox.text = prose
	current_prose = textbox.get_parsed_text()

	current_visible_characters = 0
	character_progress = 0.0

	textbox.visible_characters = 0

	marker.hide()
	animate_text = true

	start_text_blips()


func _input(event: InputEvent) -> void:
	if not is_open:
		return

	if not event.is_action_pressed("advance_text"):
		return

	get_viewport().set_input_as_handled()

	if is_closing or event.is_echo():
		return

	if document_mode:
		close_textbox()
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

	start_text_blips()

	character_progress += animation_speed * delta

	while character_progress >= 1.0:
		character_progress -= 1.0

		current_visible_characters += 1
		textbox.visible_characters = current_visible_characters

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

				text_blip_timer.stop()
				sentence_pause_timer.start()

				return


func advance_line() -> void:
	var next_id: String = NovelScript.get_next_text(current_id)

	if next_id.is_empty():
		close_textbox()
		return

	var prose: String = NovelScript.get_text(next_id)

	if prose.strip_edges().is_empty():
		close_textbox()
		return

	current_id = next_id

	change_line(prose)


func skip_text_animation() -> void:
	finish_text_animation()


func finish_text_animation() -> void:
	animate_text = false

	textbox.visible_characters = -1

	text_blip_timer.stop()
	sentence_pause_timer.stop()

	marker.show()


func start_text_blips() -> void:
	if text_blip.stream == null:
		return

	if text_blip_timer.is_stopped():
		text_blip_timer.start()


func _on_text_blip_timer_timeout() -> void:
	if animate_text and text_blip.stream != null:
		text_blip.play()


func close_textbox() -> void:
	if not is_open or is_closing:
		return

	is_closing = true
	animate_text = false

	text_blip_timer.stop()
	sentence_pause_timer.stop()
	text_blip.stop()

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
	release_pause()
