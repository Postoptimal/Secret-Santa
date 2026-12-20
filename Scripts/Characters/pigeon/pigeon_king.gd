extends InteractableArea
class_name PigeonKing

const DEATH_FRAME := 7

@export_group("References")
@export var dining_table: DiningTable
@export var epilogue_manager: EpilogueManager

@export_group("Unlock")
@export_range(1, 10, 1) var required_pigeons := 3

@export_group("Voice")
@export var hallo: AudioStream
@export var ich_habe: AudioStream
@export var schlafen_gehen: AudioStream
@export_range(-80.0, 12.0, 0.5) var voice_volume_db := -10.0
@export var voice_gap := 0.25

@export_group("Secret Ending")
@export var hold_duration := 1.0
@export var zoom_duration := 8.0
@export var ending_zoom := Vector2(1.0, 1.0)
@export var play_ending_music := true

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var pigeons_eaten := 0
var encounter_started := false
var voice_player: AudioStreamPlayer


func _ready() -> void:
	super._ready()
	add_to_group(&"pigeon_king")
	outline_nodes = [sprite]
	enabled = false
	hide()
	sprite.stop()

	voice_player = AudioStreamPlayer.new()
	voice_player.name = "KingVoice"
	voice_player.bus = &"Ghost"
	voice_player.volume_db = voice_volume_db
	add_child(voice_player)

	if is_instance_valid(dining_table):
		dining_table.food_eaten.connect(_on_food_eaten)
	else:
		push_warning("Pigeon King: Dining Table not assigned.")

	update_visibility()


func _process(_delta: float) -> void:
	update_visibility()


func _on_food_eaten(food: ItemResource) -> void:
	if food != null and food.item_id == &"cooked_pigeon":
		pigeons_eaten += 1
		update_visibility()


func can_visit_island() -> bool:
	if not is_instance_valid(dining_table) or encounter_started:
		return false

	if pigeons_eaten < required_pigeons:
		return false

	var day := dining_table.day_manager
	if not is_instance_valid(day) or not day.is_regular_day:
		return false

	var config := day.get_day_config()
	return config != null and config.lake_frozen and not config.isolated


func update_visibility() -> void:
	# Leave the king visible throughout the secret ending.
	if encounter_started:
		return

	var unlocked := can_visit_island()
	if unlocked and not visible:
		sprite.play(&"idle")
	elif not unlocked and visible:
		sprite.stop()

	visible = unlocked
	enabled = unlocked


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node) or not can_visit_island():
		return false

	if inventory_node == null or not is_instance_valid(epilogue_manager):
		return false

	var day := dining_table.day_manager
	return (
		day.timer_running
		and day.game_state == Stats.GameState.PLAYING
		and not epilogue_manager.epilogue_completed
	)


func _on_interact(inventory_node: Inventory) -> void:
	var player = inventory_node.get_parent()
	var sophia_sprite: AnimatedSprite2D = player.animated_sprite_2d
	var frames := sophia_sprite.sprite_frames

	# Validate everything before committing to the ending.
	if not frames.has_animation(&"death") or frames.get_frame_count(&"death") <= DEATH_FRAME:
		push_warning("Pigeon King: Sophia needs at least eight death frames.")
		return

	var clips: Array[AudioStream] = [hallo, ich_habe, schlafen_gehen]
	for clip in clips:
		if clip == null:
			push_warning("Pigeon King: assign all three voice clips.")
			return

	if AudioServer.get_bus_index(&"Ghost") < 0:
		push_warning("Pigeon King: Ghost bus not found.")
		return

	if not player.start_activity(&"idle"):
		return

	if not epilogue_manager.begin_ending(true):
		player.finish_activity()
		return

	encounter_started = true
	enabled = false
	epilogue_manager.clear_dynamic_horror()

	# One player, sequential clips; the Ghost bus supplies the reverb.
	for i in range(clips.size()):
		voice_player.stream = non_looping_clip(clips[i])
		voice_player.play()
		await voice_player.finished

		if i < clips.size() - 1 and voice_gap > 0.0:
			await get_tree().create_timer(voice_gap, false).timeout

	# Stop at exactly the same eighth frame as the rough ritual ending.
	player.activity_animation = &"death"
	sophia_sprite.play(&"death")
	sophia_sprite.set_frame_and_progress(0, 0.0)

	while sophia_sprite.frame < DEATH_FRAME:
		await sophia_sprite.frame_changed

	sophia_sprite.pause()
	await get_tree().process_frame
	sophia_sprite.set_frame_and_progress(DEATH_FRAME, 0.0)

	if play_ending_music:
		epilogue_manager.play_ending_track(
			epilogue_manager.ending_music,
			epilogue_manager.ending_music_volume_db,
			epilogue_manager.ending_music_fade_in
		)

	if not epilogue_manager.prepare_ending_camera():
		SceneManager.go("win_screen", 0.0)
		return

	await get_tree().create_timer(maxf(hold_duration, 0.0), false).timeout

	# Freeze the camera's position and zoom out without panning.
	var camera := epilogue_manager.ending_camera
	var zoom := epilogue_manager.pan_camera_to(
		camera.global_position, ending_zoom, zoom_duration
	)
	await zoom.finished

	var fade := epilogue_manager.start_background_fade()
	if fade != null:
		await fade.finished

	epilogue_manager.show_win_overlay()


func non_looping_clip(clip: AudioStream) -> AudioStream:
	var playback := clip.duplicate() as AudioStream

	if playback is AudioStreamWAV:
		playback.loop_mode = AudioStreamWAV.LOOP_DISABLED
	elif playback is AudioStreamOggVorbis or playback is AudioStreamMP3:
		playback.loop = false

	return playback
