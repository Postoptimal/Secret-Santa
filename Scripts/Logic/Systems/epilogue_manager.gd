extends DaySequence
class_name EpilogueManager

@export var sanity_manager: SanityManager
@export var dynamic_horror_manager: DynamicHorrorManager
@export var typewriter: Typewriter
@export var cottage_exit: Door
@export var narrative_textbox: NarrativeTextbox

@export_group("Ending Cinematic")
@export var initial_hold_duration: float = 2.0
@export var ending_camera: Camera2D
@export var ending_camera_destination: Marker2D
@export var ending_zoom := Vector2(1.4, 1.4)
@export var pan_duration: float = 18.0
@export var title_delay: float = 4.0
@export var win_screen_scene: PackedScene = preload(
	"res://Scenes/UI/Win/win_screen.tscn"
)

@export_group("Ritual Ending")
@export var ritual_altar: RoughRitualAltar
@export var ritual_hold_duration := 1.0
@export var ritual_zoom_duration := 8.0
@export var ritual_ending_zoom := Vector2(1.0, 1.0)
@export var ritual_music: AudioStream
@export_range(-80.0, 12.0, 0.5) var ritual_music_volume_db := -12.0
@export_range(0.0, 10.0, 0.1) var ritual_music_fade_in := 3.0
@export_range(0.0, 10.0, 0.1) var ritual_music_fade_out := 2.0

@export_group("Background Fade")
@export var background_fade_delay: float = 3.0
@export var background_fade_duration: float = 2.0

@export_group("Ending Music")
@export var ending_music: AudioStream
@export var ending_music_volume_db: float = -12.0
@export var ending_music_fade_in: float = 2.0

var epilogue_started: bool = false
var novel_finished: bool = false
var epilogue_completed: bool = false
var active_ending_music: AudioStream

var background_fade_started: bool = false
var background_fade_rect: ColorRect


func _ready() -> void:
	if is_instance_valid(ritual_altar):
		ritual_altar.play_ritual_music = play_ritual_music_cue
		ritual_altar.ritual_started.connect(_on_ritual_started)
		ritual_altar.ritual_completed.connect(_on_ritual_completed)

	if not is_instance_valid(typewriter):
		typewriter = get_node_or_null(
			"../../World/Items/Typewriter"
		) as Typewriter

	if not is_instance_valid(typewriter):
		push_error("EpilogueManager: Typewriter not found.")
		return

	typewriter.epilogue_novel_finished.connect(
		_on_novel_finished
	)

	if is_instance_valid(cottage_exit):
		cottage_exit.door_used.connect(
			_on_cottage_exit_used
		)
	else:
		push_error(
			"EpilogueManager: Cottage Exit not assigned."
		)

	if is_instance_valid(ending_camera):
		ending_camera.enabled = false


func begin_epilogue() -> void:
	if epilogue_started:
		return

	epilogue_started = true

	day_transition.begin_from_black()

	day_manager.start_epilogue()

	clear_dynamic_horror()
	clear_horror_objects()
	restore_player_condition()
	restrict_survival_interactions()

	if is_instance_valid(cottage_exit):
		cottage_exit.key_id = &""
		cottage_exit.lock()

	SceneMusicManager.stop_music()

	await day_transition.show_date(
		day_manager.current_day
	)

	await day_transition.reveal()

	if is_instance_valid(narrative_textbox):
		narrative_textbox.show_line(
			"Ending_Write_Prompt"
		)


func clear_dynamic_horror() -> void:
	if not is_instance_valid(dynamic_horror_manager):
		return

	dynamic_horror_manager.cancel_transient_events()

	for event in dynamic_horror_manager.get_active_persistent_events():
		if is_instance_valid(event):
			dynamic_horror_manager.cancel_persistent_event(
				event.definition.event_id
			)


func clear_horror_objects() -> void:
	for node in get_tree().get_nodes_in_group(
		&"epilogue_horror"
	):
		if is_instance_valid(node):
			disable_horror_branch(node)


func disable_horror_branch(node: Node) -> void:
	if node is CanvasItem or node is CanvasLayer:
		node.hide()

	if node is InteractableArea:
		node.enabled = false

	if node is Area2D:
		node.set_deferred("monitorable", false)
		node.set_deferred("monitoring", false)

	if node is CollisionShape2D:
		node.set_deferred("disabled", true)

	if node is Light2D:
		node.enabled = false

	if node is AudioStreamPlayer or node is AudioStreamPlayer2D:
		node.stop()

	node.process_mode = Node.PROCESS_MODE_DISABLED

	for child in node.get_children():
		disable_horror_branch(child)


func restore_player_condition() -> void:
	sanity_manager.set_sanity(
		sanity_manager.get_config().maximum_sanity
	)

	warmth_manager.set_warmth(
		warmth_manager.get_config().maximum_warmth
	)


func restrict_survival_interactions() -> void:
	var world := get_tree().current_scene.get_node_or_null(
		"World"
	)

	if world == null:
		return

	for node in world.find_children("*", "", true, false):
		if not node is InteractableArea:
			continue

		if node is Typewriter or node is ResponsibilityNote or node is Door or node is CatInteraction:
			continue

		node.enabled = false


func _on_novel_finished() -> void:
	if not epilogue_started or novel_finished or not day_manager.is_epilogue:
		return

	novel_finished = true

	if is_instance_valid(cottage_exit):
		cottage_exit.locked = false


func _on_cottage_exit_used() -> void:
	if not epilogue_started or not novel_finished or epilogue_completed:
		return

	if not day_manager.is_epilogue:
		return

	if warmth_manager.current_location != WarmthManager.Location.OUTDOORS:
		return

	complete_epilogue()


func complete_epilogue() -> void:
	if not begin_ending(false):
		return

	if not is_instance_valid(ending_camera_destination) or not prepare_ending_camera():
		SceneManager.go("win_screen", 0.0)
		return

	# Preserve the regular ending's original timing.
	await get_tree().create_timer(maxf(initial_hold_duration, 0.0)).timeout
	start_camera_pan()

	await get_tree().create_timer(maxf(title_delay, 0.0)).timeout

	if not show_win_overlay():
		return

	await get_tree().create_timer(maxf(background_fade_delay, 0.0)).timeout
	start_background_fade()


func _on_ritual_started() -> void:
	if day_manager.get_calendar().winter_day_offset <= 0:
		return

	if not day_manager.is_regular_day or epilogue_completed:
		return

	# The final offering interaction commits to the ending.
	# Stop gameplay music, new activities and pause-menu access,
	# without interrupting Sophia's scripted walk or animations.
	day_manager.pause_timer()
	day_manager.game_state = Stats.GameState.WON


func play_ritual_music_cue() -> void:
	if day_manager.get_calendar().winter_day_offset <= 0:
		return

	if not day_manager.is_regular_day or epilogue_completed:
		return

	var track := ritual_music if ritual_music != null else ending_music
	if track == null:
		return

	var volume_db := ritual_music_volume_db if ritual_music != null else ending_music_volume_db
	var fade_duration := maxf(ritual_music_fade_in, 0.0)
	play_ending_track(track, volume_db, fade_duration)

	if fade_duration > 0.0:
		await get_tree().create_timer(fade_duration).timeout
		# MusicPlayer's fade tween may finish after the timer this frame.
		await get_tree().process_frame


func _on_ritual_completed() -> void:
	if day_manager.get_calendar().winter_day_offset <= 0:
		return

	if not day_manager.is_regular_day or not begin_ending(true):
		return

	# The altar emits ritual_completed immediately after the cough finishes.
	fade_to_ending_music()

	if not prepare_ending_camera():
		SceneManager.go("win_screen", 0.0)
		return

	await get_tree().create_timer(maxf(ritual_hold_duration, 0.0)).timeout

	# Leave the detached camera exactly where it is. Zoom only.
	var zoom_out := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	zoom_out.tween_property(
		ending_camera, "zoom", ritual_ending_zoom,
		maxf(ritual_zoom_duration, 0.01)
	)
	await zoom_out.finished

	var fade := start_background_fade()
	if fade != null:
		await fade.finished

	show_win_overlay()


func begin_ending(preserve_activity: bool) -> bool:
	if epilogue_completed:
		return false

	var player = warmth_manager.get_parent()

	if not is_instance_valid(player):
		return false

	epilogue_completed = true
	day_manager.pause_timer()
	day_manager.game_state = Stats.GameState.WON

	player.velocity = Vector2.ZERO

	if not preserve_activity:
		player.start_activity(&"idle")

	player.statistic_list.set_value_of("canmove", false)
	player.set_physics_process(false)

	var inventory_canvas := player.get_node_or_null("InventoryCanvas") as CanvasLayer

	if is_instance_valid(inventory_canvas):
		inventory_canvas.hide()

	if not preserve_activity:
		play_ending_track(
			ending_music, ending_music_volume_db, ending_music_fade_in
		)

	return true


func prepare_ending_camera() -> bool:
	if not is_instance_valid(ending_camera):
		push_error("EpilogueManager: Ending camera missing.")
		return false

	var current_camera := get_viewport().get_camera_2d()

	if not is_instance_valid(current_camera):
		return false

	reset_camera()

	ending_camera.global_position = (
		current_camera.get_screen_center_position()
	)

	ending_camera.zoom = current_camera.zoom
	ending_camera.position_smoothing_enabled = false
	ending_camera.enabled = true
	ending_camera.make_current()
	ending_camera.force_update_scroll()

	return true


func start_camera_pan() -> void:
	pan_camera_to(
		ending_camera_destination.global_position,
		ending_zoom,
		pan_duration
	)


func pan_camera_to(destination: Vector2, zoom: Vector2, seconds: float) -> Tween:
	var duration := maxf(seconds, 0.01)
	var pan := create_tween().set_parallel(true)
	pan.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	pan.tween_property(ending_camera, "global_position", destination, duration)
	pan.tween_property(ending_camera, "zoom", zoom, duration)

	return pan


func start_background_fade() -> Tween:
	if background_fade_started:
		return null

	background_fade_started = true

	var layer := CanvasLayer.new()
	layer.name = "EndingBackgroundFade"
	layer.layer = 69
	add_child(layer)

	background_fade_rect = ColorRect.new()
	background_fade_rect.color = Color.BLACK
	background_fade_rect.modulate.a = 0.0
	background_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(background_fade_rect)

	background_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fade := create_tween()
	fade.tween_property(
		background_fade_rect,
		"modulate:a",
		1.0,
		maxf(background_fade_duration, 0.01)
	)

	return fade


func show_win_overlay() -> bool:
	if win_screen_scene == null:
		SceneManager.go("win_screen", 0.0)
		return false

	var screen := win_screen_scene.instantiate() as Control

	if screen == null:
		push_error(
			"EpilogueManager: Invalid win screen scene."
		)

		SceneManager.go("win_screen", 0.0)
		return false

	screen.set("landscape_mode", true)

	var layer := CanvasLayer.new()

	layer.name = "EndingOverlay"
	layer.layer = 70

	add_child(layer)
	layer.add_child(screen)

	screen.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	return true


func play_ending_track(
	track: AudioStream,
	volume_db: float,
	fade_in: float
) -> void:
	if track == null or active_ending_music != null:
		return

	active_ending_music = track
	MusicPlayer.play(
		track, true, false, fade_in, fade_in > 0.0,
		volume_db, 0.0, false, false
	)


func fade_to_ending_music() -> void:
	if active_ending_music == ending_music:
		return

	if active_ending_music != null:
		var duration := maxf(ritual_music_fade_out, 0.0)
		MusicPlayer.stop_audio(active_ending_music, duration > 0.0, duration)

		if duration > 0.0:
			await get_tree().create_timer(duration).timeout
			# Let MusicPlayer finish its fade tween and stop the old stream.
			await get_tree().process_frame

		# Guarantee that the first track is completely stopped before
		# starting the original ending song.
		MusicPlayer.stop_audio(active_ending_music)
		active_ending_music = null

		await get_tree().process_frame

	play_ending_track(ending_music, ending_music_volume_db, ending_music_fade_in)


func _exit_tree() -> void:
	if active_ending_music != null and is_instance_valid(MusicPlayer):
		MusicPlayer.stop_audio(active_ending_music)
