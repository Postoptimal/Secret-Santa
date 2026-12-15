
extends HorrorEvent

@export var maximum_typing_duration: float = 6.0

@export_group("Candle Light")
@export var candle_colour: Color = Color("#FFC17A")
@export var candle_radius: float = 32.0
@export var candle_energy: float = 0.65
@export var candle_offset: Vector2 = Vector2(0, -4)
@export var flicker_strength: float = 0.12
@export var flicker_speed: float = 8.0

@onready var typing_audio: AudioStreamPlayer2D = $TypingAudio
@onready var candle_light: PointLight2D = $CandleLight

var room_bounds: CollisionShape2D
var manuscript: ReadableObject

var was_inside_room := false
var typing_started := false
var typing_elapsed := 0.0


func can_trigger() -> bool:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return false

	var tree := player.get_tree()

	var bounds := tree.get_first_node_in_group(
		&"writing_room_bounds"
	) as CollisionShape2D

	var writer := tree.get_first_node_in_group(
		&"horror_typewriter"
	) as Node2D

	var page := tree.get_first_node_in_group(
		&"autonomous_manuscript"
	) as ReadableObject

	return (
		bounds != null
		and bounds.shape is RectangleShape2D
		and writer != null
		and page != null
		and not page.enabled
	)


func _ready() -> void:
	typing_audio.finished.connect(_on_typing_audio_finished)
	setup_candle_light()


func setup_candle_light() -> void:
	var gradient := Gradient.new()

	gradient.set_color(0, Color("#FFFFFFFF"))
	gradient.set_color(1, Color("#FFFFFF00"))
	gradient.add_point(0.30, Color("#FFFFFFCC"))
	gradient.add_point(0.65, Color("#FFFFFF3B"))

	var texture := GradientTexture2D.new()

	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.gradient = gradient

	candle_light.texture = texture
	candle_light.texture_scale = candle_radius / 32.0
	candle_light.color = candle_colour
	candle_light.energy = candle_energy
	candle_light.position = candle_offset
	candle_light.blend_mode = Light2D.BLEND_MODE_ADD
	candle_light.shadow_enabled = false
	candle_light.enabled = false


func _on_event_started() -> void:
	room_bounds = get_tree().get_first_node_in_group(
		&"writing_room_bounds"
	) as CollisionShape2D

	manuscript = get_tree().get_first_node_in_group(
		&"autonomous_manuscript"
	) as ReadableObject

	var writer := get_tree().get_first_node_in_group(
		&"horror_typewriter"
	) as Node2D

	global_position = writer.global_position
	was_inside_room = is_player_inside_room()


func _process(delta: float) -> void:
	if not is_active:
		return

	var inside_room := is_player_inside_room()

	if not typing_started:
		if was_inside_room and not inside_room:
			start_autonomous_typing()

		was_inside_room = inside_room
		return

	if inside_room:
		finish_event()
		return

	typing_elapsed += delta
	update_candle_flicker()

	if typing_elapsed >= maximum_typing_duration:
		finish_event()


func is_player_inside_room() -> bool:
	if not is_instance_valid(room_bounds):
		return false

	if not is_instance_valid(player):
		return false

	var rectangle := room_bounds.shape as RectangleShape2D

	if rectangle == null:
		return false

	var bounds := Rect2(
		-rectangle.size / 2.0,
		rectangle.size
	)

	return bounds.has_point(
		room_bounds.to_local(player.global_position)
	)


func start_autonomous_typing() -> void:
	typing_started = true
	typing_elapsed = 0.0

	candle_light.energy = candle_energy
	candle_light.enabled = true

	if typing_audio.stream != null:
		typing_audio.play()


func update_candle_flicker() -> void:
	var flicker := (
		sin(typing_elapsed * flicker_speed) * 0.6
		+ sin(typing_elapsed * flicker_speed * 2.3) * 0.3
		+ sin(typing_elapsed * flicker_speed * 4.7) * 0.1
	)

	candle_light.energy = maxf(
		0.0,
		candle_energy + flicker * flicker_strength
	)


func _on_typing_audio_finished() -> void:
	if is_active and typing_started:
		if typing_audio.stream != null:
			typing_audio.play()


func _on_event_finished() -> void:
	typing_audio.stop()
	candle_light.enabled = false

	if typing_started and is_instance_valid(manuscript):
		manuscript.enabled = true
		manuscript.show()
		manuscript.update_read_light()

	typing_started = false
