extends CanvasLayer

@export var animation_speed: int = 50
@onready var text_blip: AudioStreamPlayer = $TextBlip
@onready var text_blip_timer: Timer = $TextBlipTimer
@onready var sentence_pause_timer: Timer = $SentencePauseTimer
@onready var textbox: RichTextLabel = %Textbox
@onready var marker: Polygon2D = $PanelContainer/Marker

const NO_SOUND_CHARS :Array[String] = ["!", ".", "...", "-", "?"]

@onready var animate_text := false
@onready var current_visible_characters : int = 0
@onready var index := 0
@onready var current_id :String = ""

func change_line(line: String): # Begins text typing
	current_visible_characters = 0
	textbox.visible_characters = current_visible_characters
	textbox.text = line
	animate_text = true
	text_blip_timer.start()

func _ready():
	show_line("Example1") # test

func show_line(id:String):
	var prose = NovelScript.get_text(id)
	if not prose:
		close_textbox()
		return
	current_id = id
	change_line(prose)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("advance_text"):
		if animate_text:
			skip_text_animation()
		else:
			var next_id = NovelScript.get_next_text(current_id)
			if not next_id:
				close_textbox()
			else:
				show_line(next_id)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if animate_text and sentence_pause_timer.is_stopped(): 
		marker.hide()
		if textbox.visible_ratio < 1:
			textbox.visible_ratio += (1.0/textbox.text.length()) * (animation_speed * delta)
			if textbox.visible_characters > current_visible_characters: #character has appeared since last tick
				current_visible_characters = textbox.visible_characters 
				var current_char = textbox.text[current_visible_characters -1]
				if current_visible_characters < textbox.text.length():
					var next_char = textbox.text[current_visible_characters]
					if NO_SOUND_CHARS.has(current_char) and next_char == " ":
						text_blip_timer.stop()
						sentence_pause_timer.start()
						await sentence_pause_timer.timeout
						text_blip_timer.start()
		else:
			text_blip_timer.stop()
			animate_text = false
			index += 1
			marker.show()

#func _input(event: InputEvent) -> void:
#	if event.is_action_pressed("next_line"):
#		if animate_text:
#			skip_text_animation()
#		else:
#			if index < NovelScript.max_prose_sequence_length:
#				process_current_line()
#			elif line_index >= lines_count and not SIGNALS.is_transitioning and not SIGNALS.choice_active:
#				sequence_index += 1
#				line_index = 0
#				if sequence_index >= sequence_number:
#					await fade_into_black(5.0)
#					var credit_instance = CREDITS.instantiate()
#					add_child(credit_instance)
#					return
#				dialog.hide()

func skip_text_animation():
	textbox.visible_ratio = 1
func _on_text_blip_timer_timeout() -> void:
	text_blip.play_sound()
func close_textbox():
	animate_text = false
	text_blip_timer.stop()
